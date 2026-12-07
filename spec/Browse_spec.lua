describe("Browse", function()
	local ns, Browse, dex, friend, you

	local function ctx(zone, time)
		return { time = time or 1000, myLevel = 20, zone = zone, group = "Eastern Kingdoms", x = 10, y = 20 }
	end

	local function mob(name, extra)
		local m = { name = name, level = 10, classification = "normal", creatureType = "Beast", family = "Wolf" }
		for k, v in pairs(extra or {}) do
			m[k] = v
		end
		return m
	end

	local function player(name, class)
		return { name = name, realm = "Realm", level = 38, class = class, race = "Orc", guild = "Guildies" }
	end

	local function claim(d, name, zone, times, time, extra)
		for i = 1, times do
			d:recordMob(mob(name, extra), ctx(zone, (time or 1000) + i))
		end
	end

	local function names(rows)
		local out = {}
		for i, row in ipairs(rows) do
			out[i] = row.name
		end
		return out
	end

	before_each(function()
		ns = {
			RaidData = {
				{ key = "MC", name = "Molten Core", instanceID = 409, mobs = {
					{ id = 12118, name = "Lucifron", boss = true },
					{ id = 11671, name = "Core Hound" },
				} },
			},
		}
		LoadAddonFile("src/Raids.lua", ns)
		LoadAddonFile("src/Points.lua", ns)
		LoadAddonFile("src/Dex.lua", ns)
		LoadAddonFile("src/Flavour.lua", ns)
		LoadAddonFile("src/Milestones.lua", ns)
		LoadAddonFile("src/Friends.lua", ns)
		LoadAddonFile("src/View.lua", ns)
		LoadAddonFile("src/Browse.lua", ns)
		Browse = ns.Browse
		dex = ns.Dex.new({})
		friend = ns.Dex.new({})
		you = ns.Dex.new({})
	end)

	describe("sorts", function()
		it("lists the choices per tab", function()
			assert.same({ "name", "count", "recent", "rarity" }, Browse.sorts("Mobs", false))
			assert.same({ "name", "count", "rarity" }, Browse.sorts("Mobs", true))
			assert.equal("count", Browse.sorts("Players", false)[1])
			assert.same({}, Browse.sorts("Raids", false))
		end)
	end)

	describe("filters", function()
		it("lists the choices per tab", function()
			local own = Browse.filters("Mobs", false)
			assert.equal("all", own[1])
			assert.same({ "all", "named", "rare", "rareelite", "elite", "boss", "mastered", "unmastered" }, own)
			assert.same({}, Browse.filters("Players", false))
			assert.same({ "all", "missing", "mine", "shared" }, Browse.filters("Raids", true))
			assert.same({}, Browse.filters("Me", true))
		end)
	end)

	describe("valid", function()
		it("falls back to the first choice", function()
			assert.equal("name", Browse.valid(Browse.sorts("Mobs", true), "recent"))
			assert.equal("name", Browse.valid(Browse.sorts("Mobs", true), 42))
			assert.equal("count", Browse.valid(Browse.sorts("Mobs", true), "count"))
			assert.is_nil(Browse.valid({}, "x"))
		end)
	end)

	describe("step", function()
		it("wraps both ways", function()
			local list = Browse.sorts("Mobs", false)
			assert.equal("name", Browse.step(list, "rarity"))
			assert.equal("rarity", Browse.step(list, "name", true))
			assert.equal("count", Browse.step(list, "name"))
		end)

		it("steps from the first choice for a junk id", function()
			local list = Browse.sorts("Mobs", false)
			assert.equal("count", Browse.step(list, "junk"))
			assert.is_nil(Browse.step({}, "junk"))
		end)
	end)

	describe("fold view", function()
		it("cycles closed, open, then back to the player's own folds", function()
			assert.equal("closed", Browse.nextFoldView(false))
			assert.equal("open", Browse.nextFoldView("closed"))
			assert.is_false(Browse.nextFoldView("open"))
			assert.equal("closed", Browse.nextFoldView(nil))
		end)

		it("folds by the view, else by the saved choice", function()
			local saved = { Kalimdor = true }
			assert.is_true(Browse.folded(false, saved, "Kalimdor"))
			assert.is_false(Browse.folded(false, saved, "Eastern Kingdoms"))
			assert.is_true(Browse.folded("closed", saved, "Eastern Kingdoms"))
			assert.is_false(Browse.folded("open", saved, "Kalimdor"))
			assert.is_false(Browse.folded(false, nil, "Kalimdor"))
		end)
	end)

	describe("label", function()
		it("names every choice", function()
			assert.equal("A\226\128\147Z", Browse.label("name"))
			assert.equal("Most claimed", Browse.label("count"))
			assert.equal("Newest", Browse.label("recent"))
			assert.equal("Rarest", Browse.label("rarity"))
			assert.equal("All", Browse.label("all", false))
			assert.equal("Theirs", Browse.label("all", true))
			assert.equal("Named", Browse.label("named"))
			assert.equal("Rares", Browse.label("rare"))
			assert.equal("Rare elites", Browse.label("rareelite"))
			assert.equal("Elites", Browse.label("elite"))
			assert.equal("Bosses", Browse.label("boss"))
			assert.equal("Mastered", Browse.label("mastered"))
			assert.equal("Not mastered", Browse.label("unmastered"))
			assert.equal("Missing", Browse.label("missing"))
			assert.equal("Only mine", Browse.label("mine"))
			assert.equal("Shared", Browse.label("shared"))
		end)
	end)

	describe("mobs", function()
		it("sums a mob over every place for the All row, without unknown souls", function()
			claim(dex, "Wolf", "Elwynn Forest", 2, 1000)
			claim(dex, "Wolf", "Westfall", 3, 2000)
			dex:recordUnknown(ctx("Elwynn Forest"))
			local rows = Browse.mobs(dex, Browse.ALL)
			assert.equal(1, #rows)
			assert.equal("Wolf", rows[1].name)
			assert.equal(5, rows[1].count)
			assert.equal(2003, rows[1].last)
			assert.is_nil(rows[1].side)
			assert.is_nil(rows[1].unknown)
		end)

		it("gives one place's rows with last, and the unknown row", function()
			claim(dex, "Wolf", "Elwynn Forest", 2, 1000)
			dex:recordUnknown(ctx("Elwynn Forest"))
			local rows = Browse.mobs(dex, "Elwynn Forest")
			assert.equal(2, #rows)
			assert.equal(2, rows[1].count)
			assert.equal(1002, rows[1].last)
			assert.equal("normal", rows[1].classification)
			assert.is_nil(rows[1].side)
			assert.is_true(rows[2].unknown)
		end)

		it("carries mastery stars", function()
			claim(dex, "Wolf", "Elwynn Forest", ns.Points.STAR_STEPS[1])
			claim(dex, "Boar", "Elwynn Forest", 1)
			local rows = Browse.mobs(dex, Browse.ALL)
			table.sort(rows, function(a, b)
				return a.name < b.name
			end)
			assert.is_nil(rows[1].stars)
			assert.is_true(rows[2].stars >= 1)
		end)

		it("marks sides against the viewer's dex", function()
			claim(friend, "Wolf", "Elwynn Forest", 2)
			claim(friend, "Hogger", "Elwynn Forest", 1)
			claim(you, "Wolf", "Westfall", 1)
			claim(you, "Boar", "Elwynn Forest", 4, 1000, { classification = "elite" })
			local rows = Browse.mobs(friend, "Elwynn Forest", you)
			local by = {}
			for _, row in ipairs(rows) do
				by[row.name] = row
			end
			assert.equal("shared", by.Wolf.side)
			assert.equal("missing", by.Hogger.side)
			assert.equal("mine", by.Boar.side)
			assert.equal(4, by.Boar.count)
			assert.equal("elite", by.Boar.classification)
			assert.is_nil(by.Boar.stars)
			assert.equal(3, #rows)
		end)

		it("leaves out a shared mob the friend has not met at that place", function()
			claim(friend, "Wolf", "Elwynn Forest", 2)
			claim(you, "Wolf", "Westfall", 1)
			assert.same({}, Browse.mobs(friend, "Westfall", you))
		end)

		it("adds the viewer's own mobs from anywhere to the All row", function()
			claim(friend, "Wolf", "Elwynn Forest", 1)
			claim(you, "Boar", "Westfall", 2)
			local rows = Browse.mobs(friend, Browse.ALL, you)
			assert.equal(2, #rows)
			local mine
			for _, row in ipairs(rows) do
				if row.side == "mine" then
					mine = row
				end
			end
			assert.equal("Boar", mine.name)
			assert.equal(2, mine.count)
		end)
	end)

	describe("players", function()
		it("filters by class, or gives everyone for All", function()
			dex:recordPlayer(player("Anna", "MAGE"), ctx("Elwynn Forest"))
			dex:recordPlayer(player("Bob", "WARRIOR"), ctx("Elwynn Forest"))
			assert.equal(2, #Browse.players(dex, Browse.ALL))
			local rows = Browse.players(dex, "MAGE")
			assert.equal(1, #rows)
			assert.equal("Anna", rows[1].name)
			assert.equal("Anna-Realm", rows[1].key)
			assert.equal("MAGE", rows[1].class)
			assert.equal(1, rows[1].count)
			assert.is_nil(rows[1].side)
			assert.is_nil(rows[1].stars)
		end)

		it("carries a player's mastery stars, by class and by guild", function()
			dex:recordPlayer(player("Anna", "MAGE"), ctx("Elwynn Forest"))
			dex.db.players["Anna-Realm"].count = 12
			assert.equal(2, Browse.players(dex, "MAGE")[1].stars)
			assert.equal(2, Browse.guildPlayers(dex, Browse.ALL)[1].stars)
		end)

		it("marks sides by key", function()
			friend:recordPlayer(player("Anna", "MAGE"), ctx("Elwynn Forest"))
			friend:recordPlayer(player("Bob", "WARRIOR"), ctx("Elwynn Forest"))
			you:recordPlayer(player("Anna", "MAGE"), ctx("Westfall"))
			you:recordPlayer(player("Cy", "MAGE"), ctx("Westfall"))
			local by = {}
			for _, row in ipairs(Browse.players(friend, Browse.ALL, you)) do
				by[row.key] = row.side
			end
			assert.same({ ["Anna-Realm"] = "shared", ["Bob-Realm"] = "missing", ["Cy-Realm"] = "mine" }, by)
			assert.equal(2, #Browse.players(friend, "MAGE", you))
		end)
	end)

	describe("apply", function()
		local function row(name, extra)
			local r = { name = name, count = 1, classification = "normal" }
			for k, v in pairs(extra or {}) do
				r[k] = v
			end
			return r
		end

		it("keeps each kind under its own choice", function()
			local rows = {
				row("A", { classification = "elite" }), row("B", { classification = "rare" }),
				row("C", { classification = "rareelite" }), row("D", { classification = "worldboss" }),
				row("E"), row("F", { classification = "trivial" }),
			}
			assert.same({ "B" }, names(Browse.apply(rows, "rare", "name")))
			assert.same({ "C" }, names(Browse.apply(rows, "rareelite", "name")))
			assert.same({ "A" }, names(Browse.apply(rows, "elite", "name")))
			assert.same({ "D" }, names(Browse.apply(rows, "boss", "name")))
		end)

		it("keeps named souls: listed names, rares, rare elites and bosses", function()
			ns.NamedData = { "Bellygrub", "Hogger" }
			LoadAddonFile("src/Named.lua", ns)
			local rows = {
				row("Bellygrub"), row("Hogger", { classification = "elite" }), row("Defias Thug"),
				row("Kurmokk", { classification = "rareelite" }), row("Mother Fang", { classification = "rare" }),
				row("Azuregos", { classification = "worldboss" }), row("Murloc", { classification = "elite" }),
			}
			assert.same({ "Azuregos", "Bellygrub", "Hogger", "Kurmokk", "Mother Fang" },
				names(Browse.apply(rows, "named", "name")))
			ns.NamedData, ns.Named = nil, nil
		end)

		it("counts a dungeon boss as a boss and named", function()
			ns.Dungeons = { isBoss = function(entry) return entry.name == "Gilnid" end }
			local rows = {
				row("Gilnid", { mob = { name = "Gilnid" } }), row("Defias Miner", { mob = { name = "Defias Miner" } }),
			}
			assert.same({ "Gilnid" }, names(Browse.apply(rows, "boss", "name")))
			assert.same({ "Gilnid" }, names(Browse.apply(rows, "named", "name")))
			ns.Dungeons = nil
		end)

		it("counts every choice, leaving the Unknown soul out", function()
			local rows = {
				row("A", { classification = "elite", stars = 1 }), row("B", { classification = "rare" }), row("C"),
				{ name = "Unknown soul", count = 4, unknown = true },
			}
			local counts = Browse.filterCounts(rows, Browse.filters("Mobs", false))
			assert.same({ all = 3, named = 1, rare = 1, rareelite = 0, elite = 1, boss = 0, mastered = 1,
				unmastered = 2 }, counts)
		end)

		it("splits mastered and not mastered on stars", function()
			local rows = { row("A", { stars = 2 }), row("B"), row("C", { stars = 1 }) }
			assert.same({ "A", "C" }, names(Browse.apply(rows, "mastered", "name")))
			assert.same({ "B" }, names(Browse.apply(rows, "unmastered", "name")))
		end)

		it("filters by side", function()
			local rows = {
				row("A", { side = "missing" }), row("B", { side = "mine" }), row("C", { side = "shared" }),
			}
			assert.same({ "A" }, names(Browse.apply(rows, "missing", "name")))
			assert.same({ "B" }, names(Browse.apply(rows, "mine", "name")))
			assert.same({ "C" }, names(Browse.apply(rows, "shared", "name")))
		end)

		it("all is the dex on screen: a soul only the viewer has is left out, a raid's roster row is not", function()
			local rows = {
				row("A", { side = "missing" }), row("B", { side = "mine" }), row("C", { side = "shared" }),
				row("D", { side = "mine", known = true }), row("E", { side = "mine", known = false }),
				row("F"),
			}
			assert.same({ "A", "C", "D", "F" }, names(Browse.apply(rows, "all", "name")))
		end)

		it("drops rows without a side under the compare filters", function()
			local rows = { row("A"), row("B") }
			for _, filter in ipairs({ "missing", "mine", "shared" }) do
				assert.same({}, Browse.apply(rows, filter, "name"))
			end
		end)

		it("keeps the unknown row last under All and nowhere else", function()
			local rows = {
				row("Unknown soul", { unknown = true, count = 99 }),
				row("B", { count = 1, last = 5 }), row("A", { count = 2 }),
			}
			for _, sort in ipairs({ "name", "count", "recent", "rarity" }) do
				local out = Browse.apply(rows, "all", sort)
				assert.equal(3, #out)
				assert.is_true(out[3].unknown)
			end
			assert.same({}, Browse.apply(rows, "rare", "name"))
			assert.same({}, Browse.apply(rows, "missing", "name"))
			assert.same({}, Browse.apply(rows, "mastered", "name"))
			assert.same({ "A", "B" }, names(Browse.apply(rows, "unmastered", "name")))
		end)

		it("sorts by count descending, ties by name", function()
			local rows = { row("B", { count = 3 }), row("A", { count = 3 }), row("C", { count = 9 }) }
			assert.same({ "C", "A", "B" }, names(Browse.apply(rows, "all", "count")))
		end)

		it("sorts by name ascending, ties by key", function()
			local rows = { row("B", { key = "b2" }), row("A"), row("B", { key = "b1" }) }
			local out = Browse.apply(rows, "all", "name")
			assert.same({ "A", "B", "B" }, names(out))
			assert.equal("b1", out[2].key)
		end)

		it("sorts newest first with undated rows last", function()
			local rows = { row("A"), row("B", { last = 10 }), row("C", { last = 20 }), row("D", { last = 10 }) }
			assert.same({ "C", "B", "D", "A" }, names(Browse.apply(rows, "all", "recent")))
		end)

		it("sorts rarest first", function()
			local rows = {
				row("N"), row("E", { classification = "elite" }), row("R", { classification = "rare" }),
				row("W", { classification = "worldboss" }), row("X", { classification = "rareelite" }),
			}
			assert.same({ "W", "R", "X", "E", "N" }, names(Browse.apply(rows, "all", "rarity")))
		end)

		it("keeps the given order with no sort and leaves the input alone", function()
			local rows = { row("C"), row("A"), row("B") }
			local out = Browse.apply(rows, "all", nil)
			assert.same({ "C", "A", "B" }, names(out))
			assert.not_equal(rows, out)
			Browse.apply(rows, "all", "name")
			assert.same({ "C", "A", "B" }, names(rows))
		end)
	end)

	describe("counts", function()
		it("counts mobs by name", function()
			claim(friend, "Wolf", "Elwynn Forest", 1)
			claim(friend, "Hogger", "Elwynn Forest", 1)
			claim(you, "Wolf", "Westfall", 1)
			claim(you, "Boar", "Westfall", 1)
			assert.same({ all = 2, missing = 1, mine = 1, shared = 1 }, Browse.counts(friend, you, "Mobs"))
		end)

		it("matches mobs by name and kind, whichever kind each dex met first", function()
			claim(friend, "Defias Pillager", "Westfall", 1, nil, { classification = "elite" })
			claim(friend, "Defias Pillager", "Westfall", 1, nil, { classification = "normal" })
			claim(you, "Defias Pillager", "Westfall", 1, nil, { classification = "normal" })
			assert.same({ all = 2, missing = 1, mine = 0, shared = 1 }, Browse.counts(friend, you, "Mobs"))
			local rows = Browse.mobs(friend, Browse.ALL, you)
			local sides = {}
			for _, row in ipairs(rows) do
				sides[row.classification] = row.side
			end
			assert.same({ elite = "missing", normal = "shared" }, sides)
		end)

		it("counts players by key", function()
			friend:recordPlayer(player("Anna", "MAGE"), ctx("Elwynn Forest"))
			friend:recordPlayer(player("Bob", "MAGE"), ctx("Elwynn Forest"))
			you:recordPlayer(player("Anna", "MAGE"), ctx("Elwynn Forest"))
			assert.same({ all = 2, missing = 1, mine = 0, shared = 1 }, Browse.counts(friend, you, "Players"))
		end)

		it("counts raid creatures by NPC ID", function()
			friend:recordRaid(mob("Lucifron"), ctx("Molten Core"), 409, 12118)
			friend:recordRaid(mob("Core Hound"), ctx("Molten Core"), 409, 11671)
			you:recordRaid(mob("Core Hound"), ctx("Molten Core"), 409, 11671)
			assert.same({ all = 2, missing = 1, mine = 0, shared = 1 }, Browse.counts(friend, you, "Raids"))
		end)

		it("counts nothing for other tabs", function()
			assert.same({ all = 0, missing = 0, mine = 0, shared = 0 }, Browse.counts(friend, you, "Me"))
		end)
	end)

	describe("subset", function()
		local function keys(t)
			local out = {}
			for key in pairs(t) do
				out[#out + 1] = key
			end
			table.sort(out)
			return out
		end

		before_each(function()
			claim(friend, "Wolf", "Elwynn Forest", 1)
			claim(friend, "Hogger", "Elwynn Forest", 1)
			claim(you, "Wolf", "Westfall", 1)
			claim(you, "Boar", "Westfall", 1)
			friend:recordPlayer(player("Anna", "MAGE"), ctx("Elwynn Forest"))
			you:recordPlayer(player("Bob", "ROGUE"), ctx("Westfall"))
		end)

		it("is the dex on screen for all, for other tabs and with nothing to compare with", function()
			assert.equal(friend, Browse.subset(friend, you, "Mobs", "all"))
			assert.equal(friend, Browse.subset(friend, you, "Mobs", nil))
			assert.equal(friend, Browse.subset(friend, you, "Raids", "mine"))
			assert.equal(friend, Browse.subset(friend, nil, "Mobs", "mine"))
		end)

		it("cuts the souls of one side; only mine comes from the viewer's dex, with its zones", function()
			assert.same({ "Hogger" }, keys(Browse.subset(friend, you, "Mobs", "missing").db.mobs))
			assert.same({ "Wolf" }, keys(Browse.subset(friend, you, "Mobs", "shared").db.mobs))
			local mine = Browse.subset(friend, you, "Mobs", "mine")
			assert.same({ "Boar" }, keys(mine.db.mobs))
			assert.equal(1, Browse.size(mine, "Mobs"))
			local zones = {}
			for _, row in ipairs(ns.View.places(mine)) do
				zones[#zones + 1] = row.place
			end
			assert.same({ "Westfall" }, zones)
			assert.equal(1, #keys(Browse.subset(friend, you, "Players", "mine").db.players))
			assert.equal(0, Browse.size(Browse.subset(friend, you, "Players", "shared"), "Players"))
		end)
	end)

	describe("guilds", function()
		it("offers Class and Guild on your own Players tab only", function()
			assert.same({ "class", "guild" }, Browse.groups("Players", false))
			assert.same({}, Browse.groups("Players", true))
			assert.same({}, Browse.groups("Mobs", false))
			assert.equal("Class", Browse.label("class"))
			assert.equal("Guild", Browse.label("guild"))
		end)

		it("lists the players of one guild, of no guild, or of all", function()
			local p1 = player("Anna", "MAGE")
			local p2 = player("Bob", "WARRIOR")
			p2.guild = nil
			local p3 = player("Cy", "ROGUE")
			p3.guild = "Other"
			for _, p in ipairs({ p1, p2, p3 }) do
				dex:recordPlayer(p, ctx("Elwynn Forest"))
			end
			assert.same({ "Anna" }, names(Browse.guildPlayers(dex, "Guildies")))
			assert.same({ "Bob" }, names(Browse.guildPlayers(dex, ns.View.NO_GUILD)))
			assert.equal(3, #Browse.guildPlayers(dex, Browse.ALL))
			local row = Browse.guildPlayers(dex, "Other")[1]
			assert.equal("Cy-Realm", row.key)
			assert.equal("ROGUE", row.class)
			assert.equal(1, row.count)
			assert.is_nil(row.side)
		end)
	end)

	describe("size", function()
		it("counts the mobs with a place and every player; raid souls are not mobs here", function()
			claim(dex, "Wolf", "Elwynn Forest", 2)
			claim(dex, "Kobold", "Westfall", 1)
			dex:recordRaid({ name = "Lucifron", classification = "elite" }, ctx("Molten Core"), 409, 12118)
			dex:recordPlayer(player("Stab", "ROGUE"), ctx("Elwynn Forest"))
			dex.db.mobs.Ghost = { name = "Ghost", places = {} }
			assert.equal(2, Browse.size(dex, "Mobs"))
			assert.equal(#Browse.mobs(dex, Browse.ALL), Browse.size(dex, "Mobs"))
			assert.equal(1, Browse.size(dex, "Players"))
			assert.equal(0, Browse.size(dex, "Raids"))
			assert.equal(0, Browse.size(ns.Dex.new({}), "Mobs"))
		end)
	end)
end)
