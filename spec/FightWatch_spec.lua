local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })

local STUBBED = {
	"CreateFrame", "time", "issecretvalue", "UnitAffectingCombat", "InCombatLockdown", "UnitIsPlayer",
	"UnitCanAttack", "UnitFactionGroup", "UnitIsUnit", "UnitName", "UnitGUID", "UnitLevel", "UnitClassification",
	"UnitCreatureType", "UnitCreatureFamily", "UnitClass", "UnitRace", "GetGuildInfo", "GetRealmName",
	"UnitIsDeadOrGhost", "COMBATLOG_HONORGAIN", "UNKNOWN", "UNKNOWNOBJECT",
}

describe("FightWatch", function()
	local saved, world, ns, frame, handlers, db, logs

	local function enemy(extra)
		local t = {
			name = "Stab", faction = "Horde", combat = true, attackable = true, player = true,
			targetsMe = false, dead = false, guid = "Player-1-0001",
		}
		for k, v in pairs(extra or {}) do
			t[k] = v
		end
		return t
	end

	local function fire(event, ...)
		frame.onEvent(nil, event, ...)
	end

	local function lastLog(msg)
		for i = #logs, 1, -1 do
			if logs[i].msg == msg then
				return logs[i].fields
			end
		end
		return nil
	end

	before_each(function()
		saved = {}
		for _, k in ipairs(STUBBED) do
			saved[k] = _G[k]
		end
		world = { epoch = 5000, inCombat = true, target = enemy() }
		_G.CreateFrame = function()
			frame = { events = {}, unitEvents = {} }
			function frame.RegisterEvent(f, event)
				f.events[event] = true
			end
			function frame.RegisterUnitEvent(f, event, unit)
				f.unitEvents[event] = unit
			end
			function frame.SetScript(f, _, fn)
				f.onEvent = fn
			end
			return frame
		end
		_G.time = function() return world.epoch end
		_G.issecretvalue = function(v) return rawequal(v, SECRET) end
		_G.InCombatLockdown = function() return world.inCombat end
		_G.UnitAffectingCombat = function(unit)
			if unit == "player" then
				return world.inCombat
			end
			return world.target and world.target.combat
		end
		_G.UnitIsPlayer = function() return world.target and world.target.player end
		_G.UnitCanAttack = function() return world.target and world.target.attackable end
		_G.UnitFactionGroup = function(unit)
			if unit == "player" then
				return "Alliance"
			end
			return world.target and world.target.faction
		end
		_G.UnitIsUnit = function(a, b)
			return a == "targettarget" and b == "player" and world.target ~= nil and world.target.targetsMe
		end
		_G.UnitName = function() return world.target and world.target.name end
		_G.UnitGUID = function() return world.target and world.target.guid end
		_G.UnitLevel = function() return 40 end
		_G.UnitClassification = function() return "normal" end
		_G.UnitCreatureType = function() return "Humanoid" end
		_G.UnitCreatureFamily = function() return nil end
		_G.UnitClass = function() return "Rogue", "ROGUE" end
		_G.UnitRace = function() return "Orc" end
		_G.GetGuildInfo = function() return "Knives" end
		_G.GetRealmName = function() return "Forever" end
		_G.UnitIsDeadOrGhost = function() return world.target and world.target.dead end
		_G.COMBATLOG_HONORGAIN = "%s dies, honorable kill Rank: %s (Estimated Honor Points: %d)"
		_G.UNKNOWN = "Unknown"
		_G.UNKNOWNOBJECT = "Unknown"

		ns = {}
		for _, f in ipairs({ "Points", "Friends", "Shards", "Catch", "Whisper", "Fights" }) do
			LoadAddonFile("src/" .. f .. ".lua", ns)
		end
		LoadAddonFile("src/Capture.lua", ns)
		LoadAddonFile("src/FightWatch.lua", ns)
		logs = {}
		ns.log = function(cat, msg, fields)
			logs[#logs + 1] = { cat = cat, msg = msg, fields = fields }
		end
		db = { players = {} }
		ns.db = db
		for _, hook in ipairs(ns.onLoaded) do
			hook(db)
		end
		handlers = frame.events
	end)

	after_each(function()
		for _, k in ipairs(STUBBED) do
			_G[k] = saved[k]
		end
	end)

	it("registers its events, the target's health on the target only", function()
		assert.is_true(handlers.PLAYER_REGEN_DISABLED)
		assert.is_true(handlers.PLAYER_DEAD)
		assert.is_true(handlers.CHAT_MSG_COMBAT_HONOR_GAIN)
		assert.equal("target", frame.unitEvents.UNIT_HEALTH)
		assert.equal("player", frame.unitEvents.UNIT_SPELLCAST_SUCCEEDED)
		assert.same({}, db.pendingFights)
	end)

	it("hooks claims", function()
		local found = false
		for _, fn in ipairs(ns.onCatch) do
			found = found or fn == ns.FightWatch.claimed
		end
		assert.is_true(found)
	end)

	it("keeps a fight with an unsharded player as pending, then hands it to the claimed soul", function()
		fire("PLAYER_REGEN_DISABLED")
		assert.equal("Stab-Forever", lastLog("fight starts").who)
		world.target.dead = true
		fire("UNIT_HEALTH", "target")
		world.epoch = 5020
		fire("PLAYER_REGEN_ENABLED")
		assert.same({ name = "Stab", first = 5000, fights = 1, wins = 1, last = 5020 }, db.pendingFights["Stab-Forever"])
		assert.is_nil(db.players["Stab-Forever"])

		db.players["Stab-Forever"] = { name = "Stab", count = 1 }
		ns.FightWatch.claimed({ isNew = true }, { kind = "player", info = { name = "Stab", realm = "Forever" } })
		assert.equal(1, db.players["Stab-Forever"].fights)
		assert.equal(1, db.players["Stab-Forever"].wins)
		assert.is_nil(db.pendingFights["Stab-Forever"])
	end)

	it("counts straight onto a sharded player's entry", function()
		db.players["Stab-Forever"] = { name = "Stab", count = 2 }
		fire("PLAYER_REGEN_DISABLED")
		fire("PLAYER_DEAD")
		assert.equal("Stab-Forever", lastLog("you died").to)
		world.epoch = 5010
		fire("PLAYER_REGEN_ENABLED")
		local entry = db.players["Stab-Forever"]
		assert.equal(1, entry.fights)
		assert.equal(1, entry.losses)
		assert.equal(5010, entry.fought)
	end)

	it("counts an honor kill just after the fight as a win", function()
		db.players["Stab-Forever"] = { name = "Stab", count = 1 }
		fire("PLAYER_REGEN_DISABLED")
		world.target = nil
		fire("PLAYER_TARGET_CHANGED")
		world.epoch = 5005
		fire("PLAYER_REGEN_ENABLED")
		world.epoch = 5007
		fire("CHAT_MSG_COMBAT_HONOR_GAIN", "Stab dies, honorable kill Rank: Scout (Estimated Honor Points: 9)")
		assert.equal("late", lastLog("honor kill").how)
		assert.equal(1, db.players["Stab-Forever"].wins)
	end)

	it("does nothing outside combat", function()
		world.inCombat = false
		fire("PLAYER_TARGET_CHANGED")
		fire("PLAYER_REGEN_ENABLED")
		assert.same({}, db.pendingFights)
	end)

	it("does nothing when the enemy is idle and not targeting you", function()
		world.target.combat = false
		fire("PLAYER_REGEN_DISABLED")
		assert.is_not_nil(lastLog("skip: enemy not in combat"))
		world.target.targetsMe = true
		fire("UNIT_SPELLCAST_SUCCEEDED", "player")
		assert.is_not_nil(lastLog("fight starts"))
	end)

	it("does nothing for your own faction or a friendly", function()
		world.target.faction = "Alliance"
		fire("PLAYER_REGEN_DISABLED")
		assert.is_not_nil(lastLog("skip: same faction (duel?)"))
		world.target.faction = "Horde"
		world.target.attackable = false
		fire("PLAYER_TARGET_CHANGED")
		fire("PLAYER_REGEN_ENABLED")
		assert.same({}, db.pendingFights)
	end)

	it("takes the safe side on secret values", function()
		world.target.name = SECRET
		fire("PLAYER_REGEN_DISABLED")
		assert.is_not_nil(lastLog("skip: name hidden"))
		world.target.name = "Stab"
		world.target.attackable = SECRET
		fire("PLAYER_TARGET_CHANGED")
		world.target.attackable = true
		fire("PLAYER_TARGET_CHANGED")
		world.target.dead = SECRET
		fire("UNIT_HEALTH", "target")
		fire("PLAYER_REGEN_ENABLED")
		assert.same({ name = "Stab", first = 5000, fights = 1, last = 5000 }, db.pendingFights["Stab-Forever"])
	end)

	it("saves open fights at logout", function()
		fire("PLAYER_REGEN_DISABLED")
		fire("PLAYER_LOGOUT")
		assert.equal(1, db.pendingFights["Stab-Forever"].fights)
		assert.equal("logout", lastLog("fight ends").why)
	end)

	it("ignores claims of mobs", function()
		assert.is_nil(ns.FightWatch.claimed({}, { kind = "mob", info = { name = "Boar" } }))
	end)
end)
