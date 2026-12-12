local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })

local STUBBED = {
	"CreateFrame", "time", "issecretvalue", "UnitAffectingCombat", "InCombatLockdown", "UnitIsPlayer",
	"UnitCanAttack", "UnitFactionGroup", "UnitIsUnit", "UnitName", "UnitGUID", "UnitLevel", "UnitClassification",
	"UnitCreatureType", "UnitCreatureFamily", "UnitClass", "UnitRace", "GetGuildInfo", "GetRealmName",
	"UnitIsDeadOrGhost", "COMBATLOG_HONORGAIN", "UNKNOWN", "UNKNOWNOBJECT", "UnitSex", "UnitHonorLevel",
	"UnitPVPName", "COMBATLOG_HONORGAIN_NO_RANK", "PVP_RANK_7_0", "PVP_RANK_7_0_FEMALE", "C_Timer", "GetServerTime",
	"C_DeathRecap", "IsInInstance",
}

describe("FightWatch", function()
	local saved, world, ns, frame, handlers, db, logs, timers

	local function enemy(extra)
		local t = {
			name = "Stab", faction = "Horde", combat = true, attackable = true, player = true,
			targetsMe = false, dead = false, guid = "Player-1-0001", sex = 3, honor = 3, pvpName = "Sergeant Stab",
			guildRank = "Officer", raceToken = "Orc",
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
		world = {
			epoch = 5000, inCombat = true, target = enemy(), myGuid = "Player-1-ME", server = 1800000000, dead = false,
		}
		timers = {}
		_G.C_Timer = {
			After = function(_, fn)
				timers[#timers + 1] = fn
			end,
		}
		_G.GetServerTime = function() return world.server end
		_G.IsInInstance = function()
			if world.instance then
				return true, world.instance
			end
			return false, "none"
		end
		_G.C_DeathRecap = {
			GetRecapLink = function()
				return world.recap and world.recap.link
			end,
			GetRecapEvents = function()
				if world.recap then
					return world.recap.events
				end
				return {}
			end,
		}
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
		_G.UnitGUID = function(unit)
			if unit == "player" then
				return world.myGuid
			end
			return world.target and world.target.guid
		end
		_G.UnitSex = function() return world.target and world.target.sex end
		_G.UnitHonorLevel = function() return world.target and world.target.honor end
		_G.UnitPVPName = function() return world.target and world.target.pvpName end
		_G.COMBATLOG_HONORGAIN_NO_RANK = "%s dies (Honorable Kill). You gain %d Honor."
		_G.PVP_RANK_7_0 = "Sergeant"
		_G.PVP_RANK_7_0_FEMALE = "Sergeant (f)"
		_G.UnitLevel = function() return 40 end
		_G.UnitClassification = function() return "normal" end
		_G.UnitCreatureType = function() return "Humanoid" end
		_G.UnitCreatureFamily = function() return nil end
		_G.UnitClass = function() return "Rogue", "ROGUE" end
		_G.UnitRace = function() return "Orc", world.target and world.target.raceToken end
		_G.GetGuildInfo = function() return "Knives", world.target and world.target.guildRank end
		_G.GetRealmName = function() return "Forever" end
		_G.UnitIsDeadOrGhost = function(unit)
			if unit == "player" then
				return world.dead
			end
			return world.target and world.target.dead
		end
		_G.COMBATLOG_HONORGAIN = "%s dies, honorable kill Rank: %s (Estimated Honor Points: %d)"
		_G.UNKNOWN = "Unknown"
		_G.UNKNOWNOBJECT = "Unknown"

		ns = {}
		for _, f in ipairs({ "Points", "Friends", "Shards", "Catch", "Whisper", "Fights", "Foes" }) do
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

	describe("the richer soul card", function()
		it("reads sex, race token, faction, guild rank, honour rank and PvP title with the soul", function()
			local info = ns.Capture.readUnit("target")
			assert.equal(3, info.sex)
			assert.equal("Orc", info.raceToken)
			assert.equal("Horde", info.faction)
			assert.equal("Knives", info.guild)
			assert.equal("Officer", info.guildRank)
			assert.equal(3, info.honorLevel)
			assert.equal("Sergeant (f)", info.honorTitle)
			assert.equal("Sergeant", info.title)
			assert.equal("Stab", ns.Foes.seen:find("Player-1-0001").name)
		end)

		it("uses the plain rank title for a male or unknown sex", function()
			world.target.sex = 2
			assert.equal("Sergeant", ns.Capture.readUnit("target").honorTitle)
			world.target.sex = 1
			local info = ns.Capture.readUnit("target")
			assert.is_nil(info.sex)
			assert.equal("Sergeant", info.honorTitle)
		end)

		it("leaves out every field that is secret", function()
			world.target.sex, world.target.faction, world.target.honor = SECRET, SECRET, SECRET
			world.target.pvpName, world.target.guildRank, world.target.raceToken = SECRET, SECRET, SECRET
			local info = ns.Capture.readUnit("target")
			assert.equal("Stab", info.name)
			for _, field in ipairs({ "sex", "raceToken", "faction", "guildRank", "honorLevel", "honorTitle", "title" }) do
				assert.is_nil(info[field])
			end
		end)

		it("gives no rank title without a readable faction", function()
			world.target.faction = SECRET
			local info = ns.Capture.readUnit("target")
			assert.equal(3, info.honorLevel)
			assert.is_nil(info.honorTitle)
		end)

		it("skips what the client does not have", function()
			_G.UnitSex, _G.UnitHonorLevel, _G.UnitPVPName = nil, nil, nil
			local info = ns.Capture.readUnit("target")
			assert.equal("Stab", info.name)
			assert.equal("Horde", info.faction)
			assert.is_nil(info.sex)
			assert.is_nil(info.honorLevel)
			assert.is_nil(info.title)
		end)

		it("has no title when the PvP name is the bare name, and no guild rank without a guild", function()
			world.target.pvpName = "Stab"
			_G.GetGuildInfo = function() return nil, "Officer" end
			local info = ns.Capture.readUnit("target")
			assert.is_nil(info.title)
			assert.is_nil(info.guildRank)
		end)

		it("remembers nobody whose name is hidden", function()
			world.target.name = SECRET
			ns.Capture.readUnit("target")
			assert.is_nil(ns.Foes.seen:find("Player-1-0001"))
		end)
	end)

	describe("killing blows", function()
		it("counts your own killing blow on a sharded player", function()
			db.players["Stab-Forever"] = { name = "Stab", count = 1 }
			fire("PLAYER_REGEN_DISABLED")
			fire("PARTY_KILL", "Player-1-ME", "Player-1-0001")
			assert.equal(1, db.players["Stab-Forever"].blows)
			assert.equal("dex", lastLog("killing blow").kept)
		end)

		it("holds one for an unsharded player until the soul is claimed", function()
			fire("PLAYER_REGEN_DISABLED")
			fire("PARTY_KILL", "Player-1-ME", "Player-1-0001")
			assert.equal(1, db.pendingFights["Stab-Forever"].blows)
			world.epoch = 5020
			fire("PLAYER_REGEN_ENABLED")
			db.players["Stab-Forever"] = { name = "Stab", count = 1 }
			ns.FightWatch.claimed({ isNew = true }, { kind = "player", info = { name = "Stab", realm = "Forever" } })
			assert.equal(1, db.players["Stab-Forever"].blows)
			assert.equal(1, db.players["Stab-Forever"].fights)
		end)

		it("counts nothing for someone else's blow, a creature, or a player SoulDex never read", function()
			fire("PLAYER_REGEN_DISABLED")
			fire("PARTY_KILL", "Player-1-OTHER", "Player-1-0001")
			fire("PARTY_KILL", "Player-1-ME", "Creature-0-1-2-3-4-5")
			fire("PARTY_KILL", "Player-1-ME", "Player-1-0999")
			assert.same({}, db.pendingFights)
			assert.is_not_nil(lastLog("killing blow: player never read"))
		end)

		it("counts nothing when a GUID is secret", function()
			fire("PLAYER_REGEN_DISABLED")
			fire("PARTY_KILL", "Player-1-ME", SECRET)
			fire("PARTY_KILL", SECRET, "Player-1-0001")
			world.myGuid = SECRET
			fire("PARTY_KILL", "Player-1-ME", "Player-1-0001")
			assert.same({}, db.pendingFights)
			assert.is_not_nil(lastLog("killing blow unread"))
		end)
	end)

	describe("the honor line's rank", function()
		it("keeps the victim's rank title on a sharded player", function()
			db.players["Stab-Forever"] = { name = "Stab", count = 1 }
			fire("CHAT_MSG_COMBAT_HONOR_GAIN", "Stab dies, honorable kill Rank: Scout (Estimated Honor Points: 9)")
			assert.equal("Scout", db.players["Stab-Forever"].killRank)
		end)

		it("reads the line without a rank too, and keeps the rank already known", function()
			db.players["Stab-Forever"] = { name = "Stab", count = 1, killRank = "Scout" }
			fire("PLAYER_REGEN_DISABLED")
			fire("CHAT_MSG_COMBAT_HONOR_GAIN", "Stab dies (Honorable Kill). You gain 9 Honor.")
			assert.equal("live", lastLog("honor kill").how)
			assert.equal("Scout", db.players["Stab-Forever"].killRank)
		end)

		it("saves no rank for a player without a soul", function()
			fire("CHAT_MSG_COMBAT_HONOR_GAIN", "Stab dies, honorable kill Rank: Scout (Estimated Honor Points: 9)")
			assert.is_nil(db.players["Stab-Forever"])
			assert.is_nil(next(db.pendingFights))
		end)

		it("finds a two-part name the line writes with a dash", function()
			db.players["Stab Knives-Forever"] = { name = "Stab Knives", count = 1 }
			fire("CHAT_MSG_COMBAT_HONOR_GAIN", "Stab-Knives dies, honorable kill Rank: Scout (Estimated Honor Points: 9)")
			assert.equal("Stab Knives-Forever", lastLog("honor kill").who)
			assert.equal("Scout", db.players["Stab Knives-Forever"].killRank)
		end)

		it("logs the text and the formats of a line it cannot read", function()
			local text = "Stab Knives dies, honorable kill Rank: Scout (Estimated Honor Points: 9)"
			fire("CHAT_MSG_COMBAT_HONOR_GAIN", text)
			local line = lastLog("honor kill unread")
			assert.equal(text, line.text)
			assert.same({ _G.COMBATLOG_HONORGAIN, _G.COMBATLOG_HONORGAIN_NO_RANK }, line.formats)
		end)

		it("cuts a long unread line short in the log", function()
			fire("CHAT_MSG_COMBAT_HONOR_GAIN", string.rep("x", 500))
			assert.equal(200, #lastLog("honor kill unread").text)
		end)
	end)

	describe("who killed you", function()
		local function blow(extra)
			local row = {
				timestamp = world.server, sourceGUID = "Player-1-0001", sourceName = "Stab", sourceFlags = 1352,
				overkill = 3, hideCaster = false,
			}
			for k, v in pairs(extra or {}) do
				row[k] = v
			end
			return row
		end

		local function die(id, events)
			world.dead = true
			world.recap = { link = id and ("|cffffffff|Hdeath:" .. id .. "|h[You died.]|h|r") or nil, events = events }
			timers = {}
			fire("PLAYER_DEAD")
		end

		local function tick()
			local fn = table.remove(timers, 1)
			if fn then
				fn()
			end
			return fn ~= nil
		end

		local function revive()
			world.dead = false
			fire("PLAYER_UNGHOST")
		end

		it("remembers a killer it has read, outside the dex", function()
			fire("PLAYER_TARGET_CHANGED")
			die(5, { blow() })
			assert.is_nil(next(db.killers))
			assert.is_true(tick())
			assert.same({ name = "Stab", class = "ROGUE", count = 1, last = 5000 }, db.killers["Stab-Forever"])
			assert.is_nil(db.players["Stab-Forever"])
			local read = lastLog("recap read")
			assert.equal("Stab-Forever", read.decision)
			assert.equal("named", read.why)
			assert.equal(1, read.try)
			assert.equal("remembered", lastLog("killed by").kept)
			assert.is_false(tick())
		end)

		it("counts the death on a sharded player's card, beside the lost fight and never added to it", function()
			LoadAddonFile("src/BlackBook.lua", ns)
			db.players["Stab-Forever"] = { name = "Stab", count = 1 }
			fire("PLAYER_REGEN_DISABLED")
			die(5, { blow() })
			tick()
			world.epoch = 5010
			fire("PLAYER_REGEN_ENABLED")
			local entry = db.players["Stab-Forever"]
			assert.equal(1, entry.deaths)
			assert.equal(5000, entry.died)
			assert.equal(1, entry.losses)
			assert.same({}, db.killers)
			assert.equal("killed you \195\1511", ns.BlackBook.beaten(db)[1].reason)
		end)

		it("tries again while the recap lags, then gives up and names nobody", function()
			fire("PLAYER_TARGET_CHANGED")
			die(nil, {})
			local tries = 0
			while tick() do
				tries = tries + 1
			end
			assert.equal(#ns.FightWatch.RETRIES, tries)
			assert.equal("no recap", lastLog("recap read").why)
			assert.equal("nobody", lastLog("recap read").decision)
			assert.is_nil(next(db.killers))
		end)

		it("names the killer when the recap arrives on a later try", function()
			fire("PLAYER_TARGET_CHANGED")
			die(nil, {})
			tick()
			world.recap = { link = "|Hdeath:6|h", events = { blow() } }
			tick()
			assert.equal(1, db.killers["Stab-Forever"].count)
			assert.equal(2, lastLog("recap read").try)
			assert.is_false(tick())
		end)

		it("never blames the recap of an earlier death", function()
			fire("PLAYER_TARGET_CHANGED")
			die(5, { blow() })
			tick()
			revive()
			die(5, { blow() })
			while tick() do
			end
			assert.equal(1, db.killers["Stab-Forever"].count)
			assert.equal("stale recap", lastLog("recap read").why)
		end)

		it("never blames a recap that was already there when SoulDex loaded", function()
			world.recap = { link = "|Hdeath:5|h", events = { blow({ timestamp = 77 }) } }
			for _, hook in ipairs(ns.onLoaded) do
				hook(db)
			end
			assert.equal(5, lastLog("recap baseline").id)
			fire("PLAYER_TARGET_CHANGED")
			die(5, { blow({ timestamp = 77 }) })
			while tick() do
			end
			assert.is_nil(next(db.killers))
		end)

		it("knows an old recap by its killing blow, not by its newest row", function()
			local graze = blow({ timestamp = 90, overkill = -1, sourceGUID = "Creature-0-1-2-3-4-5" })
			local old = { graze, blow({ timestamp = 77 }) }
			world.recap = { events = old }
			for _, hook in ipairs(ns.onLoaded) do
				hook(db)
			end
			assert.equal(77, lastLog("recap baseline").stamp)
			fire("PLAYER_TARGET_CHANGED")
			die(nil, old)
			while tick() do
			end
			assert.equal("stale recap", lastLog("recap read").why)
			assert.is_nil(next(db.killers))
		end)

		it("names the killer when the recap is stamped by the PC's clock, minutes off the server's", function()
			fire("PLAYER_TARGET_CHANGED")
			world.epoch = world.server - 400
			die(5, { blow({ timestamp = world.epoch - 1 }) })
			tick()
			assert.equal("named", lastLog("recap read").why)
			assert.equal(1, db.killers["Stab-Forever"].count)
		end)

		it("takes a recap that shows up after it gave up as old news at the next death", function()
			fire("PLAYER_TARGET_CHANGED")
			die(nil, {})
			while tick() do
			end
			world.recap = { link = "|Hdeath:6|h", events = { blow({ timestamp = 77 }) } }
			revive()
			assert.equal(6, lastLog("recap baseline").id)
			die(6, { blow({ timestamp = 77 }) })
			while tick() do
			end
			assert.is_nil(next(db.killers))
		end)

		it("names nobody when anything it needs is secret", function()
			fire("PLAYER_TARGET_CHANGED")
			for _, events in ipairs({
				{ blow({ sourceGUID = SECRET }) }, { blow({ sourceFlags = SECRET }) }, { blow({ hideCaster = SECRET }) },
				{ SECRET }, SECRET,
			}) do
				revive()
				world.recapId = (world.recapId or 10) + 1
				die(world.recapId, events)
				while tick() do
				end
				assert.equal("nobody", lastLog("recap read").decision)
			end
			revive()
			world.myGuid = SECRET
			world.server = world.server + 5
			die(40, { blow() })
			while tick() do
			end
			assert.equal("own GUID unreadable", lastLog("recap read").why)
			assert.is_nil(next(db.killers))
		end)

		it("logs which fields of the killing blow were secret", function()
			fire("PLAYER_TARGET_CHANGED")
			die(5, { blow({ sourceGUID = SECRET, sourceName = SECRET }) })
			tick()
			assert.equal("sourceGUID,sourceName", lastLog("recap read").secret)
			assert.equal("source unreadable", lastLog("recap read").why)
			assert.is_true(lastLog("recap read").again)
		end)

		it("names nobody for a creature, or when you are not dead after all", function()
			fire("PLAYER_TARGET_CHANGED")
			die(5, { blow({ sourceGUID = "Creature-0-1-2-3-4-5", sourceFlags = 2632 }) })
			assert.is_true(tick())
			assert.equal("not a player", lastLog("recap read").why)
			assert.is_false(tick())
			revive()
			world.recap = { link = "|Hdeath:9|h", events = { blow() } }
			timers = {}
			fire("PLAYER_DEAD")
			assert.is_not_nil(lastLog("death skipped: not dead"))
			assert.is_false(tick())
			assert.is_nil(next(db.killers))
		end)

		it("counts a killer it only reads afterwards, from a nameplate, the mouse or a target", function()
			world.target = nil
			die(5, { blow() })
			tick()
			assert.equal("killer never read", lastLog("recap read").why)
			assert.is_nil(next(db.killers))
			revive()
			world.target = enemy()
			world.epoch = 5100
			fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
			assert.same({ name = "Stab", class = "ROGUE", count = 1, last = 5000 }, db.killers["Stab-Forever"])
			assert.equal("read later", lastLog("killed by").how)
			fire("UPDATE_MOUSEOVER_UNIT")
			assert.equal(1, db.killers["Stab-Forever"].count)
		end)

		it("an unreadable IsInInstance is not open world", function()
			local C = ns.Capture
			assert.is_true(C.openWorld())
			for _, answer in ipairs({
				{ SECRET, "none" }, { false, SECRET }, { true, "pvp" }, { true, "none" }, { false, "arena" }, { false },
			}) do
				_G.IsInInstance = function() return answer[1], answer[2] end
				assert.is_false(C.openWorld())
			end
			_G.IsInInstance = function() error("blocked") end
			assert.is_false(C.openWorld())
			_G.IsInInstance = nil
			assert.is_false(C.openWorld())
		end)

		describe("the killed hook", function()
			local killed

			before_each(function()
				killed = {}
				table.insert(ns.onKilled, function(killer, at, open)
					killed[#killed + 1] = { name = killer.name, key = killer.key, at = at, open = open }
				end)
			end)

			it("runs with the killer, the time and an open-world death", function()
				fire("PLAYER_TARGET_CHANGED")
				die(5, { blow() })
				tick()
				assert.same({ { name = "Stab", key = "Stab-Forever", at = 5000, open = true } }, killed)
			end)

			it("says a death in an instance was not in the open world", function()
				world.instance = "pvp"
				fire("PLAYER_TARGET_CHANGED")
				die(5, { blow() })
				tick()
				assert.same({ { name = "Stab", key = "Stab-Forever", at = 5000, open = false } }, killed)
			end)

			it("a battleground death named after leaving keeps the instance it happened in", function()
				world.instance = "pvp"
				world.target = nil
				die(5, { blow() })
				tick()
				assert.same({}, killed)
				revive()
				world.instance = nil
				world.target = enemy()
				fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
				assert.same({ { name = "Stab", key = "Stab-Forever", at = 5000, open = false } }, killed)
			end)

			it("an open-world death named later stays open world", function()
				world.target = nil
				die(5, { blow() })
				tick()
				revive()
				world.instance = "party"
				world.target = enemy()
				fire("UPDATE_MOUSEOVER_UNIT")
				assert.same({ { name = "Stab", key = "Stab-Forever", at = 5000, open = true } }, killed)
			end)

			it("does not run when nobody is named, and a failing hook is logged", function()
				fire("PLAYER_TARGET_CHANGED")
				die(nil, {})
				while tick() do
				end
				assert.same({}, killed)
				table.insert(ns.onKilled, 1, function() error("boom") end)
				revive()
				die(6, { blow({ timestamp = world.server + 1 }) })
				tick()
				assert.equal(1, #killed)
				assert.equal("onKilled", lastLog("error").event)
			end)
		end)

		describe("the seen hook", function()
			local seen

			before_each(function()
				seen = {}
				table.insert(ns.onSeen, function(row, unit)
					seen[#seen + 1] = { name = row.name, unit = unit }
				end)
			end)

			it("runs with the noted row and the unit for a target, a mouseover and a nameplate", function()
				fire("PLAYER_TARGET_CHANGED")
				fire("UPDATE_MOUSEOVER_UNIT")
				fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
				assert.same({
					{ name = "Stab", unit = "target" }, { name = "Stab", unit = "mouseover" },
					{ name = "Stab", unit = "nameplate2" },
				}, seen)
			end)

			it("does not run for a unit that could not be read", function()
				world.target.name = SECRET
				ns.FightWatch.see("target", 5000)
				world.target.name = "Stab"
				world.target.player = false
				ns.FightWatch.see("target", 5000)
				assert.same({}, seen)
			end)

			it("a failing hook is logged and the others still run", function()
				table.insert(ns.onSeen, 1, function() error("boom") end)
				ns.FightWatch.see("target", 5000)
				assert.equal(1, #seen)
				assert.equal("onSeen", lastLog("error").event)
				assert.equal("Stab", ns.FightWatch.see("target", 5000).name)
			end)
		end)

		it("forgets an unread killer after ten minutes", function()
			world.target = nil
			die(5, { blow() })
			tick()
			revive()
			world.target = enemy()
			world.epoch = 5601
			fire("UPDATE_MOUSEOVER_UNIT")
			assert.is_nil(next(db.killers))
		end)

		it("reads nobody from a unit whose name or GUID is hidden", function()
			world.target.guid = SECRET
			assert.is_nil(ns.FightWatch.see("target", 5000))
			world.target.guid = "Player-1-0001"
			world.target.name = SECRET
			assert.is_nil(ns.FightWatch.see("target", 5000))
			assert.is_nil(ns.FightWatch.see(SECRET, 5000))
			world.target.name = "Stab"
			world.target.player = false
			assert.is_nil(ns.FightWatch.see("target", 5000))
			assert.equal(0, ns.Foes.seen.n)
		end)

		it("hands remembered deaths to the soul when it is claimed", function()
			fire("PLAYER_TARGET_CHANGED")
			die(5, { blow() })
			tick()
			db.players["Stab-Forever"] = { name = "Stab", count = 1 }
			ns.FightWatch.claimed({ isNew = true }, { kind = "player", info = { name = "Stab", realm = "Forever" } })
			assert.equal(1, db.players["Stab-Forever"].deaths)
			assert.same({}, db.killers)
		end)

		it("makes one try at once on a client without timers, and survives one without a recap", function()
			_G.C_Timer = nil
			fire("PLAYER_TARGET_CHANGED")
			die(5, { blow() })
			assert.equal(1, db.killers["Stab-Forever"].count)
			revive()
			_G.C_DeathRecap = nil
			world.dead = true
			fire("PLAYER_DEAD")
			assert.equal("no recap", lastLog("recap read").why)
			assert.is_false(lastLog("recap read").api)
		end)
	end)
end)
