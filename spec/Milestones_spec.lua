describe("Milestones", function()
	local ns, db, dex

	local function ctx()
		return { time = 1000, myLevel = 20, zone = "Elwynn Forest", group = "Eastern Kingdoms" }
	end

	local function mob(name)
		return { name = name, level = 10, classification = "normal" }
	end

	local function addMobs(n)
		for i = 1, n do
			dex:recordMob(mob("Mob" .. i), ctx())
		end
	end

	local function addPlayers(n)
		for i = 1, n do
			dex:recordPlayer({ name = "P" .. i, realm = "R", level = 5 }, ctx())
		end
	end

	local function byId(items)
		local out = {}
		for _, item in ipairs(items) do
			out[item.id] = item
		end
		return out
	end

	before_each(function()
		ns = {
			RaidData = {
				{ key = "BD", name = "The Barrow Deeps", tbd = true, mobs = {} },
				{
					key = "MC",
					name = "Molten Core",
					instanceID = 409,
					mobs = { { id = 12118, name = "Lucifron", boss = true }, { id = 11671, name = "Core Hound" } },
				},
				{ key = "EMPTY", name = "Empty Raid", instanceID = 1, mobs = {} },
			},
			DungeonData = {
				{
					key = "BRD", name = "Blackrock Depths", zone = "Blackrock Depths", instanceID = 230,
					bosses = { { id = 9025, name = "Lord Roccor" }, { id = 9016, name = "Bael'Gar" } },
				},
				{
					key = "DM", name = "The Deadmines", zone = "The Deadmines", instanceID = 36,
					bosses = { { id = 639, name = "Edwin VanCleef" } },
				},
			},
		}
		LoadAddonFile("src/Dungeons.lua", ns)
		ns.Dungeons.reset()
		LoadAddonFile("src/Raids.lua", ns)
		LoadAddonFile("src/Points.lua", ns)
		LoadAddonFile("src/Dex.lua", ns)
		LoadAddonFile("src/Milestones.lua", ns)
		db = {}
		dex = ns.Dex.new(db)
	end)

	it("earns nothing on an empty dex, even for a raid with no known mobs", function()
		assert.same({}, ns.Milestones.check(dex, 5))
		assert.is_nil(db.milestones.raid_EMPTY)
		assert.is_nil(db.milestones.raids_all)
	end)

	it("earns mobs_10 quietly, once", function()
		addMobs(10)
		local got = ns.Milestones.check(dex, 5)
		assert.equal(1, #got)
		assert.equal("mobs_10", got[1].id)
		assert.equal("10 unique mobs", got[1].text)
		assert.equal("First Harvest", got[1].title)
		assert.equal("First Harvest (10 unique mobs)", ns.Milestones.label(got[1]))
		assert.equal("Big one", ns.Milestones.label({ text = "Big one" }))
		assert.is_false(got[1].announce)
		assert.equal(5, db.milestones.mobs_10)
		assert.same({}, ns.Milestones.check(dex, 6))
		assert.equal(5, db.milestones.mobs_10)
	end)

	it("names every milestone", function()
		for _, item in ipairs(ns.Milestones.list(dex)) do
			assert.equal("string", type(item.title), item.id)
			assert.is_true(#item.title > 0, item.id)
			assert.is_truthy(({ Mobs = true, Players = true, Mastery = true, Dungeons = true, Raids = true })[item.group],
				item.id)
		end
		assert.same({ "Mobs", "Players", "Mastery", "Dungeons", "Raids" }, ns.Milestones.GROUPS)
	end)

	it("takes players as far as mobs, to 1000", function()
		local items = byId(ns.Milestones.list(dex))
		assert.equal("250 player souls", items.players_250.text)
		assert.equal(500, items.players_500.goal)
		assert.equal(1000, items.players_1000.goal)
		addPlayers(250)
		local got = byId(ns.Milestones.check(dex, 5))
		assert.is_true(got.players_250.announce)
		assert.equal("Players", got.players_250.group)
		assert.equal("250 player souls claimed", got.players_250.news)
		assert.is_nil(got.players_500)
	end)

	it("earns mastery milestones from every star, players' included, and announces from 100", function()
		db.mobs.Boar = { name = "Boar", classification = "normal", points = 1, places = { A = { count = 1000 } } }
		db.players["Bob-R"] = { name = "Bob", count = 5, points = 10 }
		local items = byId(ns.Milestones.list(dex))
		assert.equal(16, items.mastery_10.progress)
		assert.equal("10 mastery stars", items.mastery_10.text)
		local got = byId(ns.Milestones.check(dex, 5))
		assert.is_false(got.mastery_10.announce)
		assert.is_nil(got.mastery_50)
		db.mobs.Wolf = { name = "Wolf", classification = "normal", points = 1, places = { A = { count = 9000 } } }
		dex:changed()
		got = byId(ns.Milestones.check(dex, 6))
		assert.is_false(got.mastery_50.announce)
		assert.is_true(got.mastery_100.announce)
		assert.equal("Mastery", got.mastery_100.group)
		assert.equal("100 mastery stars earned", got.mastery_100.news)
		assert.equal(1000, items.mastery_1000.goal)
	end)

	it("earns a dungeon when every boss was claimed inside it", function()
		local function inside(zone)
			local c = ctx()
			c.zone = zone
			return c
		end
		dex:recordMob(mob("Lord Roccor"), inside("Blackrock Depths"))
		dex:recordMob(mob("Bael'Gar"), ctx())
		local items = byId(ns.Milestones.list(dex))
		assert.equal(1, items.dungeon_BRD.progress)
		assert.equal(2, items.dungeon_BRD.goal)
		assert.equal("every boss", items.dungeon_BRD.text)
		assert.equal(2, items.dungeons_all.goal)
		assert.is_nil(byId(ns.Milestones.check(dex, 5)).dungeon_BRD)
		dex:recordMob(mob("Bael'Gar"), inside("Blackrock Depths"))
		local got = byId(ns.Milestones.check(dex, 6))
		assert.equal("Blackrock Depths Conquered", got.dungeon_BRD.title)
		assert.is_false(got.dungeon_BRD.announce)
		assert.is_nil(got.dungeons_all)
		dex:recordMob(mob("Edwin VanCleef"), inside("The Deadmines"))
		got = byId(ns.Milestones.check(dex, 7))
		assert.equal("Dungeon Master", got.dungeons_all.title)
		assert.equal("every dungeon conquered", got.dungeons_all.text)
		assert.is_true(got.dungeons_all.announce)
		assert.equal("Dungeons", got.dungeons_all.group)
		assert.equal("every boss in every dungeon claimed", got.dungeons_all.news)
	end)

	it("has no dungeon milestones without the dungeon module", function()
		ns.Dungeons = nil
		local items = byId(ns.Milestones.list(dex))
		assert.is_nil(items.dungeon_BRD)
		assert.is_nil(items.dungeons_all)
	end)

	describe("milestones added by an update", function()
		it("are marked quietly when already reached, once", function()
			db.mobs.Boar = { name = "Boar", classification = "normal", points = 1, places = { A = { count = 1000 } } }
			db.milestoneSet = nil
			assert.equal(1, ns.Milestones.backfill(dex, 50))
			assert.equal(50, db.milestones.mastery_10)
			assert.equal(ns.Milestones.SET, db.milestoneSet)
			assert.same({}, ns.Milestones.check(dex, 60))
			assert.equal(0, ns.Milestones.backfill(dex, 70))
		end)

		it("leaves a later milestone to be earned aloud", function()
			assert.equal(0, ns.Milestones.backfill(dex, 50))
			addMobs(10)
			assert.equal(0, ns.Milestones.backfill(dex, 60))
			assert.equal(1, #ns.Milestones.check(dex, 70))
		end)
	end)

	it("returns several milestones crossed at once and announces from 100", function()
		addMobs(100)
		local got = byId(ns.Milestones.check(dex, 5))
		assert.is_truthy(got.mobs_50)
		assert.is_false(got.mobs_50.announce)
		assert.is_true(got.mobs_100.announce)
		assert.equal("Mobs", got.mobs_100.group)
		assert.equal("100 different souls claimed", got.mobs_100.news)
		assert.is_nil(got.mobs_250)
	end)

	it("announces players from 25", function()
		addPlayers(1)
		local got = ns.Milestones.check(dex, 5)
		assert.equal("players_1", got[1].id)
		assert.equal("First player soul", got[1].text)
		assert.equal("First Blood", got[1].title)
		assert.is_false(got[1].announce)
		addPlayers(25)
		got = byId(ns.Milestones.check(dex, 6))
		assert.equal("10 player souls", got.players_10.text)
		assert.is_false(got.players_10.announce)
		assert.is_true(got.players_25.announce)
	end)

	it("earns a raid but not raids_all", function()
		dex:recordRaid(mob("Lucifron"), ctx(), 409, 12118)
		dex:recordRaid(mob("Core Hound"), ctx(), 409, 11671)
		local got = byId(ns.Milestones.check(dex, 5))
		assert.equal("Molten Core Drained", got.raid_MC.title)
		assert.equal("every soul", got.raid_MC.text)
		assert.is_true(got.raid_MC.announce)
		assert.equal("Raids", got.raid_MC.group)
		assert.equal("every soul inside claimed", got.raid_MC.news)
		assert.is_nil(got.raid_EMPTY)
		assert.is_nil(got.raids_all)
	end)

	it("leaves TBD raids out of the raid milestones", function()
		local ids = {}
		for _, item in ipairs(ns.Milestones.list(dex)) do
			ids[item.id] = item
		end
		assert.is_nil(ids.raid_BD)
		assert.equal(2, ids.raids_all.goal)
	end)

	it("earns raids_all when every raid in the list is complete", function()
		ns.RaidData[3] = nil
		dex:recordRaid(mob("Lucifron"), ctx(), 409, 12118)
		dex:recordRaid(mob("Core Hound"), ctx(), 409, 11671)
		local got = byId(ns.Milestones.check(dex, 5))
		assert.equal("Raid Reaper", got.raids_all.title)
		assert.is_true(got.raids_all.announce)
		assert.equal("every raid drained", got.raids_all.news)
	end)

	it("lists unearned items with progress and goal", function()
		addMobs(3)
		dex:recordRaid(mob("Lucifron"), ctx(), 409, 12118)
		local items = byId(ns.Milestones.list(dex))
		assert.is_nil(items.mobs_10.earned)
		assert.equal(4, items.mobs_10.progress)
		assert.equal(10, items.mobs_10.goal)
		assert.equal(1, items.raid_MC.progress)
		assert.equal(2, items.raid_MC.goal)
		assert.equal(0, items.raids_all.progress)
		assert.equal(2, items.raids_all.goal)
		addMobs(10)
		ns.Milestones.check(dex, 7)
		assert.equal(7, byId(ns.Milestones.list(dex)).mobs_10.earned)
	end)
end)
