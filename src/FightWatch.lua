local _, ns = ...

local FightWatch = {}
ns.FightWatch = FightWatch

ns.onLoaded = ns.onLoaded or {}
ns.onCatch = ns.onCatch or {}

local EVENTS = {
	"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "PLAYER_DEAD", "PLAYER_LOGOUT",
	"CHAT_MSG_COMBAT_HONOR_GAIN", "PARTY_KILL",
}
local TARGET_EVENTS = { "UNIT_HEALTH", "UNIT_FLAGS" }
local PLAYER_EVENTS = { "UNIT_SPELLCAST_SUCCEEDED" }

local fights, targetKey

local function log(msg, fields)
	if ns.log then
		ns.log("pvp", msg, fields)
	end
end

local function C()
	return ns.Capture
end

local function yes(fn, ...)
	local v = C().call(fn, ...)
	return C().readable(v) and v ~= nil and v ~= false
end

local function inCombat()
	return yes(UnitAffectingCombat, "player") or yes(InCombatLockdown)
end

local function sameFaction()
	local mine = C().call(UnitFactionGroup, "player")
	local theirs = C().call(UnitFactionGroup, "target")
	return C().plainString(mine) and C().plainString(theirs) and mine == theirs
end

local function known(key)
	local db = ns.db
	return fights:isLive(key) or fights.closed[key] ~= nil
		or (db and type(db.players) == "table" and db.players[key] ~= nil)
		or (db and type(db.pendingFights) == "table" and db.pendingFights[key] ~= nil)
end

function FightWatch.check(now, why)
	if not fights or not inCombat() then
		return nil
	end
	if not yes(UnitIsPlayer, "target") or not yes(UnitCanAttack, "player", "target") then
		return nil
	end
	if sameFaction() then
		log("skip: same faction (duel?)", { why = why })
		return nil
	end
	local fighting = yes(UnitAffectingCombat, "target") or yes(UnitIsUnit, "targettarget", "player")
	if not fighting then
		log("skip: enemy not in combat", { why = why })
		return nil
	end
	local info = C().readUnit("target")
	if info.unknown or not info.isPlayer then
		log("skip: name hidden", { why = why })
		return nil
	end
	local fight, isNew = fights:engage(info, now)
	targetKey = fight.key
	if isNew then
		local entry = ns.db and ns.db.players and ns.db.players[fight.key]
		log("fight starts", { who = fight.key, why = why, sharded = entry ~= nil, live = fights:liveCount() })
	end
	return fight.key
end

function FightWatch.targetDied(now, why)
	if not fights or not targetKey then
		return nil
	end
	local dead = C().call(UnitIsDeadOrGhost, "target")
	if not (C().readable(dead) and dead) then
		return nil
	end
	local how = fights:enemyDied(targetKey, now)
	if how then
		log("enemy died", { who = targetKey, how = how, why = why })
	end
	return how
end

function FightWatch.honor(text, now)
	if not fights or not C().plainString(text) then
		return nil
	end
	local formats = {}
	for _, format in ipairs({ COMBATLOG_HONORGAIN, COMBATLOG_HONORGAIN_NO_RANK }) do
		if C().plainString(format) then
			formats[#formats + 1] = format
		end
	end
	local name, rank = ns.Fights.honorKill(text, formats)
	if not name then
		log("honor kill unread", {})
		return nil
	end
	local realm = C().call(GetRealmName)
	realm = C().plainString(realm) and realm or nil
	local key = ns.Fights.key(name, realm)
	local spaced = ns.Fights.spaced(name)
	if spaced and not known(key) and known(ns.Fights.key(spaced, realm)) then
		key = ns.Fights.key(spaced, realm)
	end
	local how = fights:enemyDied(key, now)
	local entry = ns.db and type(ns.db.players) == "table" and ns.db.players[key]
	if rank and type(entry) == "table" then
		entry.killRank = rank
	end
	log("honor kill", { who = key, how = how or "not fought", rank = rank, sharded = type(entry) == "table" })
	return how
end

function FightWatch.partyKill(attacker, target, now)
	if not fights then
		return nil
	end
	if not (C().plainString(attacker) and C().plainString(target)) then
		log("killing blow unread", {})
		return nil
	end
	local mine = C().call(UnitGUID, "player")
	if not C().plainString(mine) or attacker ~= mine or not C().isPlayerGuid(target) then
		return nil
	end
	local seen = ns.Foes and ns.Foes.seen:find(target)
	if not seen then
		log("killing blow: player never read", {})
		return nil
	end
	local key = ns.Fights.key(seen.name, seen.realm)
	local where, n = fights:blow(key, seen.name, now)
	log("killing blow", { who = key, kept = where, blows = n })
	return where
end

function FightWatch.died()
	if not fights then
		return nil
	end
	local key, n = fights:playerDied()
	log("you died", { to = key or "nobody named", live = n })
	return key
end

function FightWatch.close(now, why)
	if not fights then
		return nil
	end
	local out, purged = fights:close(now)
	for _, f in ipairs(out) do
		log("fight ends", { who = f.key, kept = f.where, won = f.won, lost = f.lost, seconds = f.seconds, why = why })
	end
	if purged and (purged.expired > 0 or purged.dropped > 0 or purged.merged > 0) then
		log("pending purged", purged)
	end
	return out
end

function FightWatch.claimed(result, entry)
	if not fights or type(entry) ~= "table" or entry.kind ~= "player" or type(entry.info) ~= "table" then
		return nil
	end
	local info = entry.info
	if type(info.name) ~= "string" then
		return nil
	end
	local moved = fights:claimed(ns.Fights.key(info.name, info.realm))
	if moved then
		log("pending fights kept with the soul", {
			who = ns.Fights.key(info.name, info.realm), fights = moved.fights, wins = moved.wins, losses = moved.losses,
			isNew = type(result) == "table" and result.isNew or nil,
		})
	end
	return moved
end

function FightWatch.start(db)
	local purged = ns.Fights.normalise(db, time())
	fights = ns.Fights.new(db)
	targetKey = nil
	log("fight tracking started", purged)
	local handlers = {}
	handlers.PLAYER_REGEN_DISABLED = function()
		FightWatch.check(time(), "combat")
	end
	handlers.PLAYER_TARGET_CHANGED = function()
		targetKey = nil
		FightWatch.check(time(), "target")
	end
	handlers.UNIT_SPELLCAST_SUCCEEDED = function()
		FightWatch.check(time(), "cast")
	end
	local function health()
		FightWatch.targetDied(time(), "health")
	end
	handlers.UNIT_HEALTH = health
	handlers.UNIT_FLAGS = health
	handlers.CHAT_MSG_COMBAT_HONOR_GAIN = function(text)
		FightWatch.honor(text, time())
	end
	handlers.PARTY_KILL = function(attacker, target)
		FightWatch.partyKill(attacker, target, time())
	end
	handlers.PLAYER_DEAD = function()
		FightWatch.died()
	end
	handlers.PLAYER_REGEN_ENABLED = function()
		FightWatch.targetDied(time(), "combat ends")
		FightWatch.close(time(), "combat ends")
	end
	handlers.PLAYER_LOGOUT = function()
		FightWatch.close(time(), "logout")
	end
	local frame = CreateFrame("Frame")
	frame:SetScript("OnEvent", function(_, event, ...)
		local fn = handlers[event]
		if fn then
			C().protect(function(err)
				log("error", { event = event, err = err })
			end, fn, ...)
		end
	end)
	local refused = C().register(frame, EVENTS, PLAYER_EVENTS)
	for _, event in ipairs(TARGET_EVENTS) do
		local ok = frame.RegisterUnitEvent and pcall(frame.RegisterUnitEvent, frame, event, "target")
		if not ok then
			refused[#refused + 1] = event
		end
	end
	if #refused > 0 then
		log("events refused", { refused = refused })
	end
	return handlers
end

table.insert(ns.onLoaded, function(db)
	FightWatch.start(db)
end)

table.insert(ns.onCatch, FightWatch.claimed)
