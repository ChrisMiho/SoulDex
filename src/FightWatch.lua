local _, ns = ...

local FightWatch = {}
ns.FightWatch = FightWatch

ns.onLoaded = ns.onLoaded or {}
ns.onCatch = ns.onCatch or {}
ns.onKilled = ns.onKilled or {}
ns.onSeen = ns.onSeen or {}

local EVENTS = {
	"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "PLAYER_DEAD", "PLAYER_LOGOUT",
	"CHAT_MSG_COMBAT_HONOR_GAIN", "PARTY_KILL", "PLAYER_ALIVE", "PLAYER_UNGHOST", "UPDATE_MOUSEOVER_UNIT",
	"NAME_PLATE_UNIT_ADDED",
}
local RETRIES = { 0.3, 1, 2, 4 }
local RECAP_FIELDS = {
	"timestamp", "event", "sourceGUID", "sourceName", "sourceFlags", "destGUID", "spellId", "amount", "overkill",
	"hideCaster", "currentHP",
}
local PLAIN = { string = true, number = true, boolean = true }
local UNNAMED_TTL = 600
local UNNAMED_MAX = 5
local UNREAD_MAX = 200

FightWatch.RETRIES = RETRIES
local TARGET_EVENTS = { "UNIT_HEALTH", "UNIT_FLAGS" }
local PLAYER_EVENTS = { "UNIT_SPELLCAST_SUCCEEDED" }

local fights, targetKey
local death, deathSeq, prev, unnamed = nil, 0, { unknown = true }, {}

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
		log("honor kill unread", { text = text:sub(1, UNREAD_MAX), formats = formats })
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

local function clock()
	local now = C().call(GetServerTime)
	return C().plainNumber(now) and now or time()
end

function FightWatch.readRecap()
	local api = C_DeathRecap
	if type(api) ~= "table" then
		return nil
	end
	local out = { rows = {} }
	local link = C().call(api.GetRecapLink)
	if C().plainString(link) then
		out.id = tonumber(link:match("death:(%d+)"))
	end
	local events = C().call(api.GetRecapEvents)
	if not C().readableTable(events) then
		out.unreadable = true
		return out
	end
	for i = 1, ns.Foes.RECAP_ROWS do
		local event = events[i]
		if not C().readable(event) then
			out.rows[i] = { hidden = true }
		elseif event == nil then
			break
		elseif not C().readableTable(event) then
			out.rows[i] = { hidden = true }
		else
			local row = {}
			for _, field in ipairs(RECAP_FIELDS) do
				local v = event[field]
				if not C().readable(v) then
					row.secret = row.secret or {}
					row.secret[field] = true
				elseif PLAIN[type(v)] then
					row[field] = v
				end
			end
			out.rows[i] = row
		end
	end
	return out
end

local function recapNow()
	local ok, recap = pcall(FightWatch.readRecap)
	return ok and recap or nil
end

local function baseline(why)
	local recap = recapNow()
	if not recap then
		prev = {}
	elseif recap.unreadable then
		prev = { unknown = true }
	else
		local at = ns.Foes.killingRow(recap)
		local row = at and recap.rows[at] or nil
		local stamp = type(row) == "table" and row.timestamp or nil
		prev = { id = recap.id, stamp = type(stamp) == "number" and stamp or nil }
		if (not at or (type(row) == "table" and row.secret and row.secret.timestamp)) and not recap.id then
			prev = { unknown = true }
		end
	end
	log("recap baseline", { why = why, id = prev.id, stamp = prev.stamp, unknown = prev.unknown })
end

local function hookFailed(err)
	log("error", { event = "onKilled", err = err })
end

local function seenHookFailed(err)
	log("error", { event = "onSeen", err = err })
end

local function killedBy(killer, now, how, open)
	local where, n = ns.Foes.died(ns.db, killer.key, killer.name, killer.class, now)
	log("killed by", { who = killer.key, kept = where or "nothing", deaths = n, how = how, openWorld = open })
	if where then
		C().runHooks(ns.onKilled, hookFailed, killer, now, open == true)
	end
	return where
end

local function settle(now)
	local seen = ns.Foes.seen
	for i = #unnamed, 1, -1 do
		local u = unnamed[i]
		local row = seen:find(u.guid)
		if now - u.at > UNNAMED_TTL or now < u.at then
			table.remove(unnamed, i)
		elseif row then
			table.remove(unnamed, i)
			killedBy({ key = ns.Fights.key(row.name, row.realm), name = row.name, class = row.class }, u.at, "read later",
				u.open)
		end
	end
end

function FightWatch.see(unit, now)
	if not fights or not C().plainString(unit) then
		return nil
	end
	local guid = C().call(UnitGUID, unit)
	if not C().plainString(guid) or not C().isPlayerGuid(guid) or not yes(UnitIsPlayer, unit) then
		return nil
	end
	local name, rest = C().call(UnitName, unit)
	if C().isUnknownName(name) then
		return nil
	end
	local realm = C().call(GetRealmName)
	local _, class = C().call(UnitClass, unit)
	local row = ns.Foes.seen:note(
		guid, ns.Friends.fullName(name, C().plainString(rest) and rest or nil) or name,
		C().plainString(realm) and realm or nil, C().plainString(class) and class or nil
	)
	if #unnamed > 0 then
		settle(now)
	end
	C().runHooks(ns.onSeen, seenHookFailed, row, unit)
	return row
end

local function secretFields(row)
	local out = {}
	for field in pairs(type(row) == "table" and type(row.secret) == "table" and row.secret or {}) do
		out[#out + 1] = field
	end
	table.sort(out)
	return table.concat(out, ",")
end

local schedule

function FightWatch.recap(seq, try)
	if not death or death.seq ~= seq or death.done then
		return nil
	end
	local recap = recapNow()
	local me = C().call(UnitGUID, "player")
	me = C().plainString(me) and me or nil
	local killer, reason, detail = ns.Foes.decide(recap, ns.Foes.seen, prev, death.died, me)
	local row = recap and detail.row and recap.rows[detail.row] or nil
	local again = not killer and ns.Foes.retry(reason) and try < #RETRIES
	log("recap read", {
		try = try, api = recap ~= nil, tableUnreadable = recap and recap.unreadable or nil, id = detail.id,
		rows = recap and #recap.rows or 0, row = detail.row, stamp = detail.stamp,
		died = death.died[1], diedLocal = death.died[2],
		rowHidden = type(row) == "table" and row.hidden or nil, secret = secretFields(row),
		source = detail.guid and ns.Log and ns.Log.shortGuid(detail.guid) or detail.guid,
		flags = type(row) == "table" and row.sourceFlags or nil, overkill = type(row) == "table" and row.overkill or nil,
		decision = killer and killer.key or "nobody", why = reason, again = again,
	})
	if again then
		schedule(seq, try + 1)
		return nil, reason
	end
	death.done = true
	if recap and not recap.unreadable and (detail.id or detail.stamp) and reason ~= "stale recap" then
		prev = { id = detail.id, stamp = detail.stamp }
	end
	if killer then
		killedBy(killer, death.at, "recap", death.open)
	elseif reason == "killer never read" and detail.guid then
		unnamed[#unnamed + 1] = { guid = detail.guid, at = death.at, open = death.open }
		while #unnamed > UNNAMED_MAX do
			table.remove(unnamed, 1)
		end
	end
	return killer, reason
end

schedule = function(seq, try)
	local after = C_Timer and C_Timer.After
	local function run()
		C().protect(function(err)
			log("error", { event = "recap", err = err })
		end, FightWatch.recap, seq, try)
	end
	if type(after) ~= "function" then
		try = #RETRIES
		run()
	elseif not pcall(after, RETRIES[try] - (RETRIES[try - 1] or 0), run) then
		log("recap timer refused", { try = try })
	end
end

function FightWatch.death(now)
	if not fights then
		return nil
	end
	if not yes(UnitIsDeadOrGhost, "player") then
		log("death skipped: not dead", {})
		return nil
	end
	deathSeq = deathSeq + 1
	death = { seq = deathSeq, died = { clock(), time() }, at = now, open = C().openWorld() }
	schedule(deathSeq, 1)
	return deathSeq
end

function FightWatch.revived(why)
	if not fights or (death and not death.done) then
		return nil
	end
	local dead = C().call(UnitIsDeadOrGhost, "player")
	if not C().readable(dead) or dead then
		return nil
	end
	baseline(why)
	return prev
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
	local deaths = ns.Foes.claimed(ns.db, ns.Fights.key(info.name, info.realm))
	if deaths then
		log("remembered deaths kept with the soul", { who = ns.Fights.key(info.name, info.realm), deaths = deaths })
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
	death, deathSeq, unnamed = nil, 0, {}
	purged.killers = ns.Foes.normaliseKillers(db, time())
	log("fight tracking started", purged)
	baseline("start")
	local handlers = {}
	handlers.PLAYER_REGEN_DISABLED = function()
		FightWatch.check(time(), "combat")
	end
	handlers.PLAYER_TARGET_CHANGED = function()
		targetKey = nil
		FightWatch.see("target", time())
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
		FightWatch.death(time())
	end
	handlers.PLAYER_ALIVE = function()
		FightWatch.revived("alive")
	end
	handlers.PLAYER_UNGHOST = function()
		FightWatch.revived("unghost")
	end
	handlers.UPDATE_MOUSEOVER_UNIT = function()
		FightWatch.see("mouseover", time())
	end
	handlers.NAME_PLATE_UNIT_ADDED = function(unit)
		FightWatch.see(unit, time())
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
