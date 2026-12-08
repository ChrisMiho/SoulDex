local STUBBED = { "SpyPerCharDB", "NaughtyOrNiceDB", "KillOnSightDB", "time", "GetRealmName" }

describe("EnemyLists", function()
	local ns, E, B, saved, logs

	local function byName(rows)
		local out = {}
		for _, row in ipairs(rows) do
			out[#out + 1] = row.name .. " | " .. row.reason .. " | " .. tostring(row.when) .. " | " .. tostring(row.class)
		end
		table.sort(out)
		return out
	end

	before_each(function()
		saved = {}
		for _, k in ipairs(STUBBED) do
			saved[k] = _G[k]
		end
		_G.SpyPerCharDB, _G.NaughtyOrNiceDB, _G.KillOnSightDB = nil, nil, nil
		_G.time = function() return 1000 end
		_G.GetRealmName = function() return "My Realm" end
		ns = {}
		LoadAddonFile("src/Friends.lua", ns)
		LoadAddonFile("src/BlackBook.lua", ns)
		LoadAddonFile("src/EnemyLists.lua", ns)
		E, B = ns.EnemyLists, ns.BlackBook
		logs = {}
		ns.log = function(cat, msg, fields)
			logs[#logs + 1] = { cat = cat, msg = msg, fields = fields }
		end
	end)

	after_each(function()
		for _, k in ipairs(STUBBED) do
			_G[k] = saved[k]
		end
	end)

	describe("Spy", function()
		local function spy()
			return {
				KOSData = { ["Stab-Knives"] = 500, ["Gank"] = 700, ["bad name 9"] = 600, ["Friend-Ly"] = 650, [7] = 1 },
				PlayerData = {
					["Stab-Knives"] = {
						class = "ROGUE", level = 40, kos = true, loses = 3, time = 900,
						reason = { ["Other"] = "camped my corpse", ["Ganker"] = true },
					},
					["Gank"] = { class = "MAGE", reason = { ["Zerg"] = { text = "five on one" } } },
					["Loser-Ville"] = { class = "WARRIOR", loses = 2, time = 800 },
					["Friend-Ly"] = { isEnemy = false, loses = 4, time = 990 },
					["Calm"] = { loses = 0, wins = 9, time = 990 },
					["Odd"] = "junk",
					["Text"] = { loses = "many" },
				},
			}
		end

		it("turns its dashed two-part names into SoulDex's spelling", function()
			assert.equal("Stab Knives", E.spyName("stab-knives"))
			assert.equal("Gank", E.spyName("Gank"))
			assert.equal("Stab Knives", E.spyName("Stab-Knives-Realm"))
			assert.is_nil(E.spyName("St4b"))
			assert.is_nil(E.spyName(7))
		end)

		it("reads the Kill on Sight list with its reason, and the players who killed you", function()
			assert.same({
				"Gank | Spy KoS: five on one | 700 | MAGE",
				"Loser Ville | Spy: killed you \195\1512 | 800 | WARRIOR",
				"Stab Knives | Spy KoS: camped my corpse | 500 | ROGUE",
				"Stab Knives | Spy: killed you \195\1513 | 900 | ROGUE",
			}, byName(E.spy(spy())))
		end)

		it("says only Kill on Sight when there is no reason, and falls back to the player's last-seen time", function()
			local rows = E.spy({ KOSData = { ["Gank"] = true }, PlayerData = { ["Gank"] = { time = 400, reason = {} } } })
			assert.same({ "Gank | Spy: Kill on Sight | 400 | nil" }, byName(rows))
			rows = E.spy({ KOSData = { ["Gank"] = 300 } })
			assert.same({ "Gank | Spy: Kill on Sight | 300 | nil" }, byName(rows))
		end)

		it("picks one reason text the same way every time", function()
			assert.equal("b", E.spyReason({ ["Zed"] = true, ["Alpha"] = "b" }))
			assert.equal("z", E.spyReason({ ["Zed"] = "z", ["Alpha"] = true }))
			assert.equal("Alpha", E.spyReason({ ["Zed"] = true, ["Alpha"] = true }))
			assert.equal("t", E.spyReason({ ["Alpha"] = { text = "t" } }))
			assert.is_nil(E.spyReason({ ["Alpha"] = false, [3] = "x" }))
			assert.is_nil(E.spyReason("camper"))
		end)

		it("survives any shape", function()
			for _, db in ipairs({ {}, { KOSData = "x", PlayerData = 7 }, { KOSData = { a = {} }, PlayerData = { a = 1 } } }) do
				assert.is_table(E.spy(db))
			end
			assert.same({}, E.spy(nil))
			assert.same({}, E.spy("junk"))
		end)

		it("keeps the 200 strongest, newest rows", function()
			local db = { KOSData = {}, PlayerData = {} }
			for i = 0, 259 do
				local name = "Foe" .. string.char(97 + i % 26) .. string.char(97 + math.floor(i / 26))
				db.KOSData[name] = 1000 + i
			end
			db.PlayerData["Killer"] = { loses = 1, time = 5 }
			local rows = E.spy(db)
			assert.equal(E.CAP, #rows)
			assert.equal("Killer", rows[1].name)
			assert.equal(1259, rows[2].when)
		end)
	end)

	describe("Naughty or Nice", function()
		it("reads enemies on the naughty list by their own name field", function()
			local rows = E.naughty({ lists = {
				naughty = {
					k1 = { name = "Stab Knives", classFile = "ROGUE", isEnemy = true, note = "ninja", added = 50 },
					k2 = { name = "Gank", isEnemy = true },
					k3 = { name = "Friendly", isEnemy = false, note = "rude" },
					k4 = { name = "Unknown", note = "who" },
					k5 = { name = "B4d", isEnemy = true },
					k6 = "junk",
				},
				nice = { k7 = { name = "Nice", isEnemy = true } },
			} })
			assert.same({
				"Gank | Naughty or Nice list | nil | nil",
				"Stab Knives | Naughty: ninja | 50 | ROGUE",
			}, byName(rows))
		end)

		it("never cuts a dashed name down to another player's: only your own realm is dropped", function()
			local rows = E.naughty({ lists = { naughty = {
				k1 = { name = "Stab-Knives", isEnemy = true },
				k2 = { name = "Gank-Other Realm", isEnemy = true },
				k3 = { name = "Lurk-MyRealm", isEnemy = true },
				k4 = { name = "Camp-My Realm", isEnemy = true },
				k5 = { name = "Rat-", isEnemy = true },
			} } }, "My Realm")
			assert.same({
				"Camp | Naughty or Nice list | nil | nil",
				"Lurk | Naughty or Nice list | nil | nil",
			}, byName(rows))
			assert.same({}, E.naughty({ lists = { naughty = { k1 = { name = "Lurk-MyRealm", isEnemy = true } } } }))
		end)

		it("survives any shape", function()
			assert.same({}, E.naughty(nil))
			assert.same({}, E.naughty({ lists = 7 }))
			assert.same({}, E.naughty({ lists = { naughty = "x" } }))
		end)
	end)

	describe("Kill on Sight", function()
		it("reads every scope's entries by their own name field", function()
			local rows = E.killOnSight({ scopes = {
				a = { entries = {
					["Player-1-01"] = { name = "Stab Knives", class = "ROGUE", kills = 2, reason = "camper", at = 70 },
					["Player-1-02"] = { name = "Gank" },
					["Player-1-03"] = { name = 9 },
					["Player-1-04"] = "junk",
				}, removed = {} },
				b = { entries = { ["Player-1-05"] = { name = "Lurk", class = "DRUID", at = 90, reason = 7 } } },
				c = "junk",
				d = { entries = "junk" },
			} })
			assert.same({
				"Gank | Kill on Sight list | nil | nil",
				"Lurk | Kill on Sight list | 90 | DRUID",
				"Stab Knives | KoS: camper | 70 | ROGUE",
			}, byName(rows))
		end)

		it("never cuts a dashed name down to another player's: only your own realm is dropped", function()
			local rows = E.killOnSight({ scopes = { a = { entries = {
				["Player-1-01"] = { name = "Stab-Knives" },
				["Player-1-02"] = { name = "Lurk-MyRealm" },
			} } } }, "My Realm")
			assert.same({ "Lurk | Kill on Sight list | nil | nil" }, byName(rows))
		end)

		it("survives any shape", function()
			assert.same({}, E.killOnSight(nil))
			assert.same({}, E.killOnSight({ scopes = 7 }))
		end)
	end)

	describe("as Black Book suggestions", function()
		local book

		before_each(function()
			book = B.normalise({})
		end)

		it("suggests nothing when none of the addons is installed", function()
			assert.same({}, B.suggestions(book, "Fel", { db = {} }))
		end)

		it("reads the other addons' tables only when suggestions are built", function()
			assert.same({}, B.suggestions(book, "Fel", { db = {} }))
			E.reset()
			_G.SpyPerCharDB = { KOSData = { ["Stab-Knives"] = 500 } }
			_G.NaughtyOrNiceDB = { lists = { naughty = { k = { name = "Gank", isEnemy = true, added = 600 } } } }
			_G.KillOnSightDB = { scopes = { s = { entries = { g = { name = "Lurk", at = 700 } } } } }
			local rows = B.suggestions(book, "Fel", { db = {} })
			assert.same({ "Lurk", "Gank", "Stab Knives" }, { rows[1].name, rows[2].name, rows[3].name })
			assert.equal("Spy: Kill on Sight", rows[3].reason)
		end)

		it("drops your own realm from a listed name and skips a name from any other", function()
			_G.NaughtyOrNiceDB = { lists = { naughty = {
				a = { name = "Gank-MyRealm", isEnemy = true, added = 600 },
				b = { name = "Camp-Elsewhere", isEnemy = true, added = 700 },
			} } }
			_G.KillOnSightDB = { scopes = { s = { entries = { g = { name = "Lurk-My Realm", at = 500 } } } } }
			local rows = B.suggestions(book, "Fel", { db = {} })
			assert.same({ "Gank", "Lurk" }, { rows[1].name, rows[2].name })
			assert.equal(2, #rows)
			E.reset()
			_G.GetRealmName = function() return nil end
			assert.same({}, B.suggestions(book, "Fel", { db = {} }))
		end)

		it("shows a name once: your own killer first, then Spy's, then a list", function()
			_G.SpyPerCharDB = {
				KOSData = { ["Stab-Knives"] = 9000, ["Gank"] = 100 },
				PlayerData = { ["Gank"] = { loses = 2, time = 50, class = "MAGE" } },
			}
			_G.KillOnSightDB = { scopes = { s = { entries = { g = { name = "Stab Knives", at = 9500, class = "ROGUE" } } } } }
			local db = { killers = { ["Stab Knives-Forever"] = { name = "Stab Knives", count = 1, last = 10 } } }
			local rows = B.suggestions(book, "Fel", { db = db })
			assert.equal(2, #rows)
			assert.equal("Stab Knives", rows[1].name)
			assert.equal("killed you \195\1511", rows[1].reason)
			assert.equal("ROGUE", rows[1].class)
			assert.equal("Gank", rows[2].name)
			assert.equal("Spy: killed you \195\1512", rows[2].reason)
		end)

		it("never suggests yourself or a name with an open bounty, and never writes to the other addon", function()
			_G.SpyPerCharDB = { KOSData = { ["Fel"] = 1, ["Taken"] = 2, ["Free"] = 3 } }
			B.post(book, "Bob", "Taken", 500)
			local rows = B.suggestions(book, "Fel", { db = {} })
			assert.equal(1, #rows)
			assert.equal("Free", rows[1].name)
			assert.same({ KOSData = { ["Fel"] = 1, ["Taken"] = 2, ["Free"] = 3 } }, _G.SpyPerCharDB)
		end)

		it("survives a table that fails when read", function()
			_G.SpyPerCharDB = setmetatable({}, { __index = function() error("no") end })
			_G.KillOnSightDB = { scopes = { s = { entries = { g = { name = "Lurk", at = 700 } } } } }
			local rows = B.suggestions(book, "Fel", { db = {} })
			assert.equal(1, #rows)
			assert.equal("Lurk", rows[1].name)
		end)

		it("walks another addon's table at most once every 30 seconds", function()
			_G.SpyPerCharDB = { KOSData = { ["Gank"] = 100 } }
			assert.equal(1, #E.rows("spy", 1000))
			_G.SpyPerCharDB.KOSData["Lurk"] = 200
			assert.equal(1, #E.rows("spy", 1000 + E.CACHE - 1))
			assert.equal(2, #E.rows("spy", 1000 + E.CACHE))
			assert.equal(2, #E.rows("spy", 10))
			assert.same({}, E.rows("nobody", 1000))
			assert.equal("enemy list read", logs[1].msg)
			assert.equal(2, #logs)
		end)
	end)
end)
