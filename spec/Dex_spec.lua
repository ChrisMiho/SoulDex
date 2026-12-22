describe("Dex", function()
	local ns, db, dex

	local function ctx(zone, extra)
		local c = { time = 1000, myLevel = 20, zone = zone or "Elwynn Forest", group = "Eastern Kingdoms", x = 10, y = 20 }
		for k, v in pairs(extra or {}) do
			c[k] = v
		end
		return c
	end

	local function mob(name, extra)
		local m = { name = name, level = 10, classification = "normal", creatureType = "Beast", family = "Wolf" }
		for k, v in pairs(extra or {}) do
			m[k] = v
		end
		return m
	end

	before_each(function()
		ns = {
			RaidData = {
				{
					key = "MC",
					name = "Molten Core",
					instanceID = 409,
					mobs = {
						{ id = 12118, name = "Lucifron", boss = true },
						{ id = 11671, name = "Core Hound" },
						{ id = 11672, name = "Core Rager" },
					},
				},
				{ key = "BD", name = "The Barrow Deeps", tbd = true, mobs = {} },
			},
		}
		LoadAddonFile("src/Raids.lua", ns)
		ns.DungeonData = {
			{
				key = "BRD",
				name = "Blackrock Depths",
				zone = "Blackrock Depths",
				instanceID = 230,
				bosses = { { id = 9025, name = "Lord Roccor" } },
			},
		}
		LoadAddonFile("src/Dungeons.lua", ns)
		ns.Dungeons.reset()
		LoadAddonFile("src/Points.lua", ns)
		LoadAddonFile("src/Dex.lua", ns)
		db = {}
		dex = ns.Dex.new(db)
	end)

	it("creates the missing subtables", function()
		for _, k in ipairs({ "mobs", "places", "players", "raids", "milestones" }) do
			assert.equal("table", type(db[k]))
		end
	end)

	it("records a new mob", function()
		local r = dex:recordMob(mob("Wolf"), ctx())
		assert.is_true(r.isNew)
		assert.equal(1, r.points)
		assert.equal(1, r.total)
		assert.equal("mob", r.kind)
		assert.equal(1, dex:uniqueMobs())
		assert.equal(1, dex:score())
		assert.equal("Eastern Kingdoms", db.places["Elwynn Forest"].group)
		assert.equal("Wolf", db.mobs.Wolf.family)
		assert.equal(1000, db.mobs.Wolf.first)
	end)

	it("scores nothing for a repeat catch", function()
		dex:recordMob(mob("Wolf"), ctx())
		local r = dex:recordMob(mob("Wolf"), ctx(nil, { time = 2000 }))
		assert.is_false(r.isNew)
		assert.equal(0, r.points)
		assert.equal(1, r.total)
		local place = db.mobs.Wolf.places["Elwynn Forest"]
		assert.equal(2, place.count)
		assert.equal(1000, place.first)
		assert.equal(2000, place.last)
		assert.equal(1000, db.mobs.Wolf.first)
		assert.equal(1, dex:score())
	end)

	it("is quiet about a new place for a known mob", function()
		dex:recordMob(mob("Wolf"), ctx())
		local r = dex:recordMob(mob("Wolf"), ctx("Westfall"))
		assert.is_false(r.isNew)
		assert.equal(0, r.points)
		assert.equal(1, r.total)
		assert.equal(1, dex:uniqueMobs())
		assert.equal("Eastern Kingdoms", db.places.Westfall.group)
	end)

	it("total is the dex's unique soul count after the catch, across zones and kinds", function()
		dex:recordMob(mob("Wolf"), ctx())
		dex:recordMob(mob("Boar"), ctx())
		dex:recordMob(mob("Kobold"), ctx("Westfall"))
		assert.equal(4, dex:recordMob(mob("Murloc"), ctx()).total)
		assert.equal(4, dex:recordMob(mob("Wolf"), ctx("Westfall")).total)
		assert.equal(5, dex:recordPlayer({ name = "Bob", realm = "Realm" }, ctx()).total)
		assert.equal(6, dex:recordRaid(mob("Lucifron"), ctx("Molten Core"), 409, 12118).total)
		assert.equal(6, dex:uniqueSouls())
	end)

	it("replaces damaged subtables", function()
		local bad = { mobs = true, places = "x", players = 3, raids = {}, milestones = false }
		local d = ns.Dex.new(bad)
		assert.equal("table", type(bad.mobs))
		assert.equal("table", type(bad.places))
		assert.equal("table", type(bad.players))
		assert.equal("table", type(bad.milestones))
		assert.equal(0, d:uniqueMobs())
	end)

	it("widens the level range", function()
		dex:recordMob(mob("Wolf", { level = 10 }), ctx())
		dex:recordMob(mob("Wolf", { level = 12 }), ctx())
		assert.equal(10, db.mobs.Wolf.minLevel)
		assert.equal(12, db.mobs.Wolf.maxLevel)
		assert.equal(1, dex:uniqueMobs())
	end)

	it("scores elites as 5", function()
		local r = dex:recordMob(mob("Ogre", { classification = "elite" }), ctx())
		assert.equal(5, r.points)
		assert.equal(5, db.mobs.Ogre.points)
	end)

	it("gives the score change of a catch, a points top-up included", function()
		local r = dex:recordMob({ name = "Scarlet Chaplain", level = 10 }, ctx())
		assert.equal(dex:score(), r.gained)
		local before = dex:score()
		local elite = mob("Scarlet Chaplain", { classification = "elite" })
		r = dex:recordMob(elite, ctx(nil, { time = 2000 }))
		assert.equal(0, r.points)
		assert.equal(dex:score() - before, r.gained)
		assert.equal(ns.Points.forMob("elite") - ns.Points.forMob(nil), r.gained)
	end)

	it("fills a soul's missing details on a later catch and never overwrites them", function()
		dex:recordMob({ name = "Scarlet Chaplain", level = 10 }, ctx())
		local entry = db.mobs["Scarlet Chaplain"]
		assert.is_nil(entry.classification)
		assert.equal(ns.Points.forMob(nil), entry.points)

		local elite = mob("Scarlet Chaplain", { classification = "elite", creatureType = "Humanoid", family = "Zealot" })
		dex:recordMob(elite, ctx(nil, { time = 2000 }))
		assert.equal("elite", entry.classification)
		assert.equal("Humanoid", entry.creatureType)
		assert.equal("Zealot", entry.family)
		assert.equal(ns.Points.forMob("elite"), entry.points)
		assert.equal(ns.Points.mobWorth(entry), dex:score())

		local normal = mob("Scarlet Chaplain", { classification = "normal", creatureType = "Beast", family = "Wolf" })
		dex:recordMob(normal, ctx(nil, { time = 3000 }))
		assert.equal("elite", entry.classification)
		assert.equal("Humanoid", entry.creatureType)
		assert.equal("Zealot", entry.family)
		assert.equal(ns.Points.forMob("elite"), entry.points)
	end)

	it("keeps each kind of a name as its own soul", function()
		local first = dex:recordMob(mob("Defias Pillager"), ctx("Westfall"))
		local elite = dex:recordMob(mob("Defias Pillager", { classification = "elite" }), ctx("The Deadmines"))
		assert.is_true(first.isNew)
		assert.is_true(elite.isNew)
		assert.is_true(elite.newKind)
		assert.equal(ns.Points.forMob("elite"), elite.points)
		assert.equal("Defias Pillager#elite", elite.key)
		assert.equal("normal", db.mobs["Defias Pillager"].classification)
		assert.equal("elite", db.mobs["Defias Pillager#elite"].classification)
		assert.equal("Defias Pillager", db.mobs["Defias Pillager#elite"].name)
		assert.equal(2, dex:uniqueMobs())
		local again = dex:recordMob(mob("Defias Pillager", { classification = "elite" }), ctx("The Deadmines"))
		assert.is_false(again.isNew)
		assert.is_nil(again.newKind)
		assert.equal(2, db.mobs["Defias Pillager#elite"].places["The Deadmines"].count)
		assert.equal(1, db.mobs["Defias Pillager"].places.Westfall.count)
	end)

	it("files a claim of unread kind under the name's first soul", function()
		dex:recordMob(mob("Defias Pillager", { classification = "elite" }), ctx())
		dex:recordMob({ name = "Defias Pillager", level = 10 }, ctx())
		assert.equal(2, db.mobs["Defias Pillager"].places["Elwynn Forest"].count)
		assert.equal(1, dex:uniqueMobs())
	end)

	it("mobCaught counts one kind when the kind is known, every kind when not", function()
		dex:recordMob(mob("Defias Pillager"), ctx())
		dex:recordMob(mob("Defias Pillager", { classification = "elite" }), ctx())
		dex:recordMob(mob("Defias Pillager", { classification = "elite" }), ctx())
		assert.equal(1, dex:mobCaught("Defias Pillager", nil, "normal"))
		assert.equal(2, dex:mobCaught("Defias Pillager", nil, "elite"))
		assert.equal(3, dex:mobCaught("Defias Pillager"))
		assert.is_nil(dex:mobCaught("Defias Pillager", nil, "rare"))
	end)

	it("mobKey files a name's first soul under the bare name", function()
		local mobs = {}
		assert.equal("Wolf", ns.Dex.mobKey(mobs, "Wolf", "normal"))
		mobs.Wolf = { name = "Wolf", classification = "normal" }
		assert.equal("Wolf", ns.Dex.mobKey(mobs, "Wolf", "normal"))
		assert.equal("Wolf#elite", ns.Dex.mobKey(mobs, "Wolf", "elite"))
		assert.equal("Wolf", ns.Dex.mobKey(mobs, "Wolf", nil))
		mobs.Bear = { name = "Bear" }
		assert.equal("Bear", ns.Dex.mobKey(mobs, "Bear", "elite"))
	end)

	it("records a player", function()
		local info = { name = "Bob", realm = "Realm", class = "MAGE", race = "Human", guild = "Guild", level = 30 }
		local r = dex:recordPlayer(info, ctx())
		assert.is_true(r.isNew)
		assert.equal(10, r.points)
		assert.equal("player", r.kind)
		assert.equal(1, dex:uniquePlayers())
		info.level = 31
		r = dex:recordPlayer(info, ctx(nil, { time = 3000 }))
		assert.is_false(r.isNew)
		assert.equal(0, r.points)
		local p = db.players["Bob-Realm"]
		assert.equal(2, p.count)
		assert.equal(30, p.firstLevel)
		assert.equal(31, p.lastLevel)
		assert.equal(3000, p.last)
		assert.equal(2, p.places["Elwynn Forest"].count)
		dex:recordPlayer(info, ctx("Westfall"))
		assert.equal(1, p.places.Westfall.count)
		assert.equal(1, dex:uniquePlayers())
		assert.equal(10, dex:score())
	end)

	it("keeps class, race, guild and level when a repeat catch lacks them", function()
		local full = { name = "Bob", realm = "Realm", class = "MAGE", race = "Human", guild = "Guild", level = 30 }
		dex:recordPlayer(full, ctx())
		dex:recordPlayer({ name = "Bob", realm = "Realm" }, ctx(nil, { time = 3000 }))
		local p = db.players["Bob-Realm"]
		assert.equal("MAGE", p.class)
		assert.equal("Human", p.race)
		assert.equal("Guild", p.guild)
		assert.equal(30, p.lastLevel)
		assert.equal(2, p.count)
		full.guild, full.level = "Other", 31
		dex:recordPlayer(full, ctx())
		assert.equal("Other", p.guild)
		assert.equal(31, p.lastLevel)
	end)

	it("uniqueMobs skips entries without a name", function()
		db.raids[1] = { instanceID = 409, count = 1, points = 1 }
		db.raids[2] = { name = "Zed", instanceID = 409, count = 1, points = 1 }
		local ok, n = pcall(dex.uniqueMobs, dex)
		assert.is_true(ok)
		assert.equal(1, n)
	end)

	it("records a raid mob", function()
		local r = dex:recordRaid(mob("Lucifron", { classification = "elite" }), ctx("Molten Core"), 409, 12118)
		assert.is_true(r.isNew)
		assert.equal(25, r.points)
		assert.equal("raid", r.kind)
		local caught, total = dex:raidProgress(409)
		assert.equal(1, caught)
		assert.equal(3, total)
		assert.is_true(db.raids[12118].known)
		assert.equal("elite", db.raids[12118].classification)
		assert.equal("Beast", db.raids[12118].creatureType)
		assert.equal(10, db.raids[12118].minLevel)
		local r2 = dex:recordRaid(mob("Lucifron", { level = 12 }), ctx("Molten Core"), 409, 12118)
		assert.is_false(r2.isNew)
		assert.equal(25, r2.points)
		assert.equal(50, dex:score())
		assert.equal(2, db.raids[12118].count)
		assert.equal(12, db.raids[12118].maxLevel)
	end)

	describe("claiming a soul again", function()
		local DAY = 86400
		local function at(t, zone)
			return ctx(zone, { time = t })
		end

		it("earns a mob mastery stars at 5, 10, 25 and on, each worth points once", function()
			local paid = {}
			local last
			for i = 1, 10 do
				last = dex:recordMob(mob("Wolf"), at(1000 + i))
				paid[i] = last.points
			end
			assert.same({ 1, 0, 0, 0, 2, 0, 0, 0, 0, 3 }, paid)
			assert.equal(2, last.stars)
			assert.equal(10, last.count)
			assert.equal(1 + 5, dex:score())
			for _ = 11, 25 do
				last = dex:recordMob(mob("Wolf"), at(2000, "Westfall"))
			end
			assert.equal(3, last.stars)
			local stars, count, from, to = dex:stars(db.mobs.Wolf)
			assert.same({ 3, 25, 25, 50 }, { stars, count, from, to })
			assert.equal(3, dex:masteryStars())
		end)

		it("pays claims 1 to 4 nothing and claim 5 two points with one star", function()
			local r
			for i = 1, 5 do
				r = dex:recordMob(mob("Wolf"), at(1000 + i))
				if i > 1 and i < 5 then
					assert.equal(0, r.points)
					assert.is_nil(r.stars)
				end
			end
			assert.equal(2, r.points)
			assert.equal(1, r.stars)
		end)

		it("multiplies star points by five for an elite", function()
			for i = 1, 10 do
				dex:recordMob(mob("Hogger", { classification = "elite" }), at(1000 + i))
			end
			assert.equal(5 + 25, dex:score())
		end)

		it("credits claims made before the update: stars come from the saved counts", function()
			db.mobs.Boar = {
				name = "Boar", classification = "normal", points = 1,
				places = { A = { count = 600 }, B = { count = 450 } },
			}
			assert.equal(15, (dex:stars(db.mobs.Boar)))
			assert.equal(1 + 500, dex:score())
			db.raids[12118] = { name = "Lucifron", instanceID = 409, count = 5, points = 25 }
			dex:changed()
			assert.equal(501 + 125 + 10, dex:score())
			assert.equal(1, (dex:stars(db.raids[12118])))
			db.players["Bob-R"] = { name = "Bob", count = 10, points = 10, bonus = 3 }
			dex:changed()
			assert.equal(636 + 13 + 25, dex:score())
			assert.equal(2, (dex:stars(db.players["Bob-R"])))
		end)

		it("pays a rare +10 on a later day and stars it", function()
			local rare = mob("Mor'Ladim", { classification = "rare" })
			assert.equal(10, dex:recordMob(rare, at(DAY * 10 + 5)).points)
			assert.equal(0, dex:recordMob(rare, at(DAY * 10 + 500)).points)
			assert.equal(10, dex:recordMob(rare, at(DAY * 11 + 5)).points)
			assert.equal(0, dex:recordMob(rare, at(DAY * 11 + 90)).points)
			assert.equal(20, dex:recordMob(rare, at(DAY * 14)).points)
			assert.equal(10 + 20 + 10, dex:score())
			assert.equal(1, (dex:stars(db.mobs["Mor'Ladim"])))
		end)

		it("pays a player again 3 points, once a day for each player", function()
			local bob = { name = "Bob", realm = "Forever", level = 30 }
			local cid = { name = "Cid", realm = "Forever", level = 30 }
			assert.equal(10, dex:recordPlayer(bob, at(DAY * 10)).points)
			assert.equal(0, dex:recordPlayer(bob, at(DAY * 10 + 60)).points)
			assert.equal(10, dex:recordPlayer(cid, at(DAY * 10 + 70)).points)
			assert.equal(3, dex:recordPlayer(bob, at(DAY * 11)).points)
			assert.equal(3, dex:recordPlayer(cid, at(DAY * 11 + 1)).points)
			assert.equal(26, dex:score())
			assert.equal(0, dex:recordPlayer(bob, at(DAY * 9)).points)
		end)

		it("stars a player on every claim counted, five times over", function()
			local bob = { name = "Bob", realm = "Forever", level = 30 }
			local paid, last = {}, nil
			for i = 1, 10 do
				last = dex:recordPlayer(bob, at(DAY * 10 + i))
				paid[i] = last.points
			end
			assert.same({ 10, 0, 0, 0, 10, 0, 0, 0, 0, 15 }, paid)
			assert.equal(2, last.stars)
			assert.equal(10 + 25, dex:score())
			assert.equal(2, (dex:stars(db.players["Bob-Forever"])))
			assert.equal(2, dex:masteryStars())
			assert.equal(0, dex:masteryStars("mobs"))
		end)

		it("stars raid trash and raid bosses", function()
			for i = 1, 10 do
				dex:recordRaid(mob("Core Hound", { classification = "elite" }), at(1000 + i, "Molten Core"), 409, 11671)
			end
			assert.equal(2, (dex:stars(db.raids[11671])))
			assert.equal(5 + 25, dex:score())
			local paid, last = {}, nil
			for i = 1, 5 do
				last = dex:recordRaid(mob("Lucifron", { classification = "worldboss" }), at(2000 + i, "Molten Core"), 409, 12118)
				paid[i] = last.points
			end
			assert.same({ 25, 25, 25, 25, 35 }, paid)
			assert.equal(1, last.stars)
			assert.equal(1, (dex:stars(db.raids[12118])))
			assert.equal(30 + 125 + 10, dex:score())
			assert.equal(3, dex:masteryStars("mobs"))
		end)

		it("takes a friend's dex at face value", function()
			local theirs = ns.Dex.new({
				flat = true,
				mobs = { Wolf = { name = "Wolf", classification = "normal", points = 31, places = { A = { count = 1000 } } } },
				raids = { [5] = { name = "X", instanceID = 409, count = 3, points = 75 } },
				players = { ["Bob-R"] = { name = "Bob", count = 9, points = 14 } },
			})
			assert.equal(31 + 75 + 14, theirs:score())
			assert.equal(15, (theirs:stars(theirs.db.mobs.Wolf)))
			assert.equal(0, (theirs:stars(theirs.db.raids[5])))
			assert.equal(1, (theirs:stars(theirs.db.players["Bob-R"])))
		end)

		it("keeps a friend's dungeon boss at face value", function()
			local theirs = ns.Dex.new({
				flat = true,
				mobs = {
					["Lord Roccor"] = {
						name = "Lord Roccor", classification = "elite", points = 5,
						places = { ["Blackrock Depths"] = { count = 10 } },
					},
				},
			})
			assert.equal(5, theirs:score())
		end)

		it("pays a dungeon boss 15, then +10 on a later day", function()
			local roccor = mob("Lord Roccor", { classification = "elite" })
			local first = dex:recordMob(roccor, at(DAY * 10, "Blackrock Depths"))
			assert.equal(15, first.points)
			assert.is_true(first.dungeonBoss)
			assert.equal(0, dex:recordMob(roccor, at(DAY * 10 + 60, "Blackrock Depths")).points)
			assert.equal(10, dex:recordMob(roccor, at(DAY * 11, "Blackrock Depths")).points)
			assert.equal(0, dex:recordMob(roccor, at(DAY * 9, "Blackrock Depths")).points)
		end)

		it("scores a dungeon boss the game marks as a world boss as a dungeon boss", function()
			local boss = mob("Lord Roccor", { classification = "worldboss" })
			local first = dex:recordMob(boss, at(DAY * 10, "Blackrock Depths"))
			assert.equal(15, first.points)
			assert.is_true(first.dungeonBoss)
			assert.equal(0, dex:recordMob(boss, at(DAY * 10 + 60, "Blackrock Depths")).points)
			assert.equal(10, dex:recordMob(boss, at(DAY * 11, "Blackrock Depths")).points)
		end)

		it("rescores an old world-boss dungeon boss saved at 25", function()
			db.mobs["Lord Roccor"] = {
				name = "Lord Roccor", classification = "worldboss", points = 25,
				places = { ["Blackrock Depths"] = { count = 3 } },
			}
			assert.equal(15, dex:score())
		end)

		it("keeps an old rare's two earned bonuses", function()
			db.mobs.Hawk = {
				name = "Hawk", classification = "rare", points = 10, bonus = 4,
				places = { Elwynn = { count = 1 } },
			}
			assert.equal(10 + 4 + 0, ns.Points.mobWorth(db.mobs.Hawk))
			db.mobs.Hawk.places.Elwynn.count = 5
			assert.equal(10 + 4 + ns.Points.starPoints(1, 5), ns.Points.mobWorth(db.mobs.Hawk))
		end)

		it("scores the same name outside its dungeon as a plain elite", function()
			local r = dex:recordMob(mob("Lord Roccor", { classification = "elite" }), at(1000, "Searing Gorge"))
			assert.equal(5, r.points)
			assert.is_nil(r.dungeonBoss)
		end)

		it("rescores an old saved dungeon boss", function()
			db.mobs["Lord Roccor"] = {
				name = "Lord Roccor", classification = "elite", points = 5,
				places = { ["Blackrock Depths"] = { count = 10 } },
			}
			assert.equal(15 + 25, dex:score())
		end)

		it("keeps 15 for a dungeon boss first claimed with no classification", function()
			local hidden = mob("Lord Roccor")
			hidden.classification = nil
			local first = dex:recordMob(hidden, at(1000, "Blackrock Depths"))
			assert.equal(15, first.points)
			local before = dex:score()
			dex:recordMob(mob("Lord Roccor", { classification = "elite" }), at(1001, "Blackrock Depths"))
			assert.is_true(db.mobs["Lord Roccor"].points >= 15)
			assert.is_true(dex:score() >= before)
		end)
	end)

	describe("the rescore notice", function()
		it("is taken once for a dex that holds claims", function()
			dex:recordMob(mob("Wolf"), ctx())
			db.scoring = nil
			assert.is_true(dex:takeRescoreNotice())
			assert.is_false(dex:takeRescoreNotice())
			assert.equal(3, db.scoring)
		end)

		it("is not shown for a new empty dex", function()
			assert.is_false(dex:takeRescoreNotice())
			assert.equal(3, db.scoring)
		end)
	end)

	it("a new raid slot whose name is already a mob gives no total (no repeated Soul #N)", function()
		dex:recordMob(mob("Lucifron"), ctx())
		local r = dex:recordRaid(mob("Lucifron", { classification = "elite" }), ctx("Molten Core"), 409, 12118)
		assert.is_true(r.isNew)
		assert.is_nil(r.total)
		assert.equal(1, dex:uniqueSouls())
		local fresh = dex:recordRaid(mob("Gehennas", { classification = "elite" }), ctx("Molten Core"), 409, 12259)
		assert.equal(2, fresh.total)
	end)

	it("fills raid details missing from an older saved entry on the next catch", function()
		db.raids[12118] = { name = "Lucifron", instanceID = 409, count = 1, points = 25, known = true }
		dex:recordRaid(mob("Lucifron", { classification = "worldboss", creatureType = "Demon", family = nil }),
			ctx("Molten Core"), 409, 12118)
		assert.equal("worldboss", db.raids[12118].classification)
		assert.equal("Demon", db.raids[12118].creatureType)
		assert.equal(10, db.raids[12118].minLevel)
	end)

	it("records an unknown raid npc without counting it in progress", function()
		local r = dex:recordRaid(mob("Mystery", { classification = "elite" }), ctx("Molten Core"), 409, 99999)
		assert.is_true(r.isNew)
		assert.equal(5, r.points)
		assert.is_false(db.raids[99999].known)
		local caught, total = dex:raidProgress(409)
		assert.equal(0, caught)
		assert.equal(3, total)
	end)

	it("counts raid mobs as unique mobs once per name", function()
		dex:recordMob(mob("Core Hound"), ctx())
		dex:recordRaid(mob("Core Hound"), ctx("Molten Core"), 409, 11671)
		assert.equal(1, dex:uniqueMobs())
		dex:recordRaid(mob("Core Rager"), ctx("Molten Core"), 409, 11672)
		assert.equal(2, dex:uniqueMobs())
	end)

	it("counts completed raids", function()
		assert.equal(0, dex:raidsCompleted())
		dex:recordRaid(mob("Lucifron"), ctx("Molten Core"), 409, 12118)
		dex:recordRaid(mob("Core Hound"), ctx("Molten Core"), 409, 11671)
		assert.equal(0, dex:raidsCompleted())
		dex:recordRaid(mob("Core Rager"), ctx("Molten Core"), 409, 11672)
		assert.equal(1, dex:raidsCompleted())
	end)

	it("sums every collection into the score", function()
		dex:recordMob(mob("Wolf"), ctx())
		dex:recordMob(mob("Ogre", { classification = "elite" }), ctx())
		dex:recordPlayer({ name = "Bob", realm = "R", class = "MAGE", race = "Human", level = 5 }, ctx())
		dex:recordRaid(mob("Lucifron"), ctx("Molten Core"), 409, 12118)
		assert.equal(1 + 5 + 10 + 25, dex:score())
	end)

	describe("recordUnknown", function()
		it("creates db.unknown", function()
			assert.equal("table", type(db.unknown))
		end)

		it("counts unknown souls per zone with no points and no unique mob", function()
			local r = dex:recordUnknown(ctx("Westfall", { time = 1000 }))
			assert.same({ isNew = false, points = 0, kind = "unknown" }, r)
			dex:recordUnknown(ctx("Westfall", { time = 2000 }))
			dex:recordUnknown(ctx())
			assert.same({ count = 2, first = 1000, last = 2000, group = "Eastern Kingdoms" }, db.unknown.Westfall)
			assert.equal(1, db.unknown["Elwynn Forest"].count)
			assert.equal(0, dex:uniqueMobs())
			assert.equal(0, dex:uniquePlayers())
			assert.equal(0, dex:score())
			assert.same({}, db.mobs)
		end)

		it("notes the place like a mob catch does", function()
			dex:recordUnknown(ctx("Westfall"))
			assert.equal("Eastern Kingdoms", db.places.Westfall.group)
		end)

		it("keeps working on a dex that never had db.unknown", function()
			local old = { mobs = {}, places = {}, players = {}, raids = {}, milestones = {} }
			local d = ns.Dex.new(old)
			d:recordUnknown(ctx())
			assert.equal(1, old.unknown["Elwynn Forest"].count)
		end)
	end)

	it("keeps today's count and the best day so far", function()
		local DAY = 86400
		for i = 1, 3 do
			dex:recordMob(mob("Wolf" .. i), ctx(nil, { time = DAY * 5 + i, day = 2026005 }))
		end
		dex:recordPlayer({ name = "Bob", realm = "R", level = 9 }, ctx(nil, { time = DAY * 5 + 50, day = 2026005 }))
		assert.same({ day = 2026005, count = 4, time = DAY * 5 + 1 }, db.today)
		assert.equal(4, db.best.count)
		dex:recordUnknown(ctx(nil, { time = DAY * 6 + 1, day = 2026006 }))
		assert.equal(1, db.today.count)
		assert.equal(2026006, db.today.day)
		assert.equal(4, db.best.count)
		assert.equal(2026005, db.best.day)
	end)

	it("counts one local day across UTC midnight", function()
		local midnight = 86400 * 20425
		dex:recordMob(mob("Wolf"), ctx(nil, { time = midnight - 3600, day = 2026336 }))
		dex:recordMob(mob("Boar"), ctx(nil, { time = midnight + 3600, day = 2026336 }))
		assert.equal(2, db.today.count)
		assert.equal(2, db.best.count)
	end)

	it("starts a new local day at local midnight, inside one UTC day", function()
		local base = 86400 * 20425 + 3600
		dex:recordMob(mob("Wolf"), ctx(nil, { time = base, day = 2026336 }))
		dex:recordMob(mob("Boar"), ctx(nil, { time = base + 7200, day = 2026337 }))
		assert.same({ day = 2026337, count = 1, time = base + 7200 }, db.today)
		assert.equal(1, db.best.count)
	end)

	it("carries on from a saved UTC day after the update without losing the best", function()
		db.today = { day = 20425, count = 7, time = 1 }
		db.best = { day = 20425, count = 7, time = 1 }
		dex:recordMob(mob("Wolf"), ctx(nil, { time = 86400 * 20425 + 10, day = 2026336 }))
		assert.same({ day = 2026336, count = 1, time = 86400 * 20425 + 10 }, db.today)
		assert.same({ day = 20425, count = 7, time = 1 }, db.best)
	end)

	it("counts nothing for the day without a readable local day", function()
		dex:recordMob(mob("Wolf"), ctx(nil, { time = 5000 }))
		assert.is_nil(db.today)
		assert.is_nil(db.best)
		assert.equal(1, db.mobs.Wolf.places["Elwynn Forest"].count)
	end)

	describe("totals kept between changes", function()
		local function totals(d)
			local caught, total = d:raidProgress(409)
			return {
				score = d:score(), mobs = d:uniqueMobs(), players = d:uniquePlayers(), souls = d:uniqueSouls(),
				stars = d:masteryStars(), mobStars = d:masteryStars("mobs"), raids = d:raidsCompleted(),
				caught = caught, total = total, dungeons = d:dungeonProgress(),
			}
		end

		local function matchesRecount()
			assert.same(totals(ns.Dex.new(db)), totals(dex))
		end

		it("are worked out once until the dex changes", function()
			dex:recordMob(mob("Wolf"), ctx())
			dex:recordMob(mob("Ogre", { classification = "elite" }), ctx())
			local worth, calls = ns.Points.mobWorth, 0
			ns.Points.mobWorth = function(...)
				calls = calls + 1
				return worth(...)
			end
			dex:score()
			local once = calls
			dex:score()
			dex:score()
			assert.equal(once, calls)
			dex:recordMob(mob("Wolf"), ctx())
			calls = 0
			local score = dex:score()
			assert.equal(0, calls)
			assert.equal(ns.Dex.new(db):score(), score)
			dex:changed()
			calls = 0
			dex:score()
			assert.equal(once, calls)
		end)

		it("match a recount after every kind of claim", function()
			matchesRecount()
			dex:recordMob(mob("Wolf"), ctx())
			matchesRecount()
			for i = 1, 5 do
				dex:recordMob(mob("Wolf"), ctx(nil, { time = 1000 + i }))
			end
			matchesRecount()
			dex:recordMob(mob("Rare Cat", { classification = "rare" }), ctx())
			dex:recordMob(mob("Rare Cat", { classification = "rare" }), ctx(nil, { time = 1000 + 86400 }))
			matchesRecount()
			dex:recordMob(mob("Wolf", { classification = "elite" }), ctx())
			matchesRecount()
			dex:recordMob({ name = "Bare" }, ctx())
			dex:recordMob(mob("Bare"), ctx())
			matchesRecount()
			dex:recordPlayer({ name = "Bob", realm = "R", class = "MAGE" }, ctx())
			dex:recordPlayer({ name = "Bob", realm = "R", class = "MAGE" }, ctx(nil, { time = 1000 + 86400 }))
			matchesRecount()
			dex:recordRaid(mob("Lucifron"), ctx("Molten Core"), 409, 12118)
			dex:recordRaid(mob("Core Hound"), ctx("Molten Core"), 409, 11671)
			dex:recordRaid(mob("Core Rager"), ctx("Molten Core"), 409, 11672)
			dex:recordRaid(mob("Core Rager"), ctx("Molten Core"), 409, 11672)
			matchesRecount()
			dex:recordMob(mob("Wolf"), ctx("Westfall"))
			matchesRecount()
			dex:recordMob(mob("Lord Roccor", { classification = "elite" }), ctx())
			matchesRecount()
			dex:recordMob(mob("Lord Roccor", { classification = "elite" }), ctx("Blackrock Depths"))
			matchesRecount()
			dex:recordUnknown(ctx())
			matchesRecount()
		end)

		it("follow a raid learned after they were counted", function()
			ns.Raids.byKey("BD").mobs = { { id = 900, name = "Barrow Lord", boss = true } }
			assert.same({ 0, 0 }, { dex:raidProgress(3001) })
			assert.equal(0, dex:raidsCompleted())
			ns.Raids.learn("BD", 3001)
			assert.same({ 0, 1 }, { dex:raidProgress(3001) })
		end)

		it("follow dungeon data reset after they were counted", function()
			local data = ns.DungeonData
			ns.DungeonData = {}
			ns.Dungeons.reset()
			dex:recordMob(mob("Lord Roccor", { classification = "elite" }), ctx("Blackrock Depths"))
			local elite = dex:score()
			ns.DungeonData = data
			ns.Dungeons.reset()
			assert.are_not.equal(elite, dex:score())
			matchesRecount()
		end)

		it("follow souls moved out of a sealed raid", function()
			db.raids["BD:Crypt Rat"] = { name = "Crypt Rat", instanceID = 3001, count = 1, points = 5, known = false }
			dex:changed()
			local before = dex:score()
			local bd = ns.Raids.byKey("BD")
			bd.tbd, bd.instanceID = nil, 3001
			bd.mobs = { { id = 901, name = "Crypt Rat", boss = true } }
			assert.equal(1, dex:unseal())
			assert.are_not.equal(before, dex:score())
			matchesRecount()
		end)
	end)

	describe("raidFor", function()
		it("returns a listed raid by id", function()
			assert.equal("MC", dex:raidFor(409, "anything").key)
		end)
		it("learns a TBD raid by name and saves the id", function()
			assert.equal("BD", dex:raidFor(3001, "The Barrow Deeps").key)
			assert.same({ BD = 3001 }, db.instances)
			assert.equal("BD", dex:raidFor(3001, nil).key)
		end)
		it("learns nothing without a usable name or id", function()
			assert.is_nil(dex:raidFor(3001, nil))
			assert.is_nil(dex:raidFor(3001, "Odd Keep"))
			assert.is_nil(dex:raidFor(nil, "The Barrow Deeps"))
			assert.same({}, db.instances)
		end)
		it("keeps what an unlisted creature gives under the learned raid", function()
			dex:raidFor(3001, "The Barrow Deeps")
			local r = dex:recordRaid({ name = "Barrow Thing", classification = "elite" }, { time = 100 }, 3001, 555)
			assert.is_true(r.isNew)
			assert.is_false(db.raids[555].known)
			assert.equal(3001, db.raids[555].instanceID)
		end)
	end)

	describe("saved instance ids", function()
		it("are applied on load", function()
			ns.Dex.new({ instances = { BD = 3001 } })
			assert.equal("BD", ns.Raids.byInstance(3001).key)
		end)
		it("are ignored when damaged or colliding", function()
			assert.has_no.errors(function()
				ns.Dex.new({ instances = { BD = 409, nope = 5, [7] = "x" } })
				ns.Dex.new({ instances = "broken" })
			end)
			assert.is_nil(ns.Raids.byKey("BD").instanceID)
			assert.equal("MC", ns.Raids.byInstance(409).key)
		end)
	end)

	describe("souls kept by name in a TBD raid", function()
		local function ship()
			local bd = ns.Raids.byKey("BD")
			bd.tbd, bd.instanceID = nil, 3001
			bd.mobs = {
				{ id = 900, name = "Barrow Lord", boss = true },
				{ id = 901, name = "Crypt Rat" },
				{ id = 902, name = "Twin" },
				{ id = 903, name = "Twin" },
			}
		end
		local function sealed(name, extra)
			local e = { name = name, instanceID = 3001, count = 2, first = 50, last = 60, myLevel = 60,
				points = 5, known = false, classification = "elite", minLevel = 61, maxLevel = 61 }
			for k, v in pairs(extra or {}) do
				e[k] = v
			end
			return e
		end

		it("stay keyed by name while the roster is sealed", function()
			local saved = { instances = { BD = 3001 }, raids = { ["BD:Crypt Rat"] = sealed("Crypt Rat") } }
			ns.Dex.new(saved)
			assert.is_not_nil(saved.raids["BD:Crypt Rat"])
		end)
		it("move to their NPC id once the roster ships, a boss topped up to boss points", function()
			ship()
			local saved = { raids = {
				["BD:Crypt Rat"] = sealed("Crypt Rat"),
				["BD:Barrow Lord"] = sealed("Barrow Lord"),
			} }
			local d = ns.Dex.new(saved)
			assert.is_nil(saved.raids["BD:Crypt Rat"])
			assert.equal("Crypt Rat", saved.raids[901].name)
			assert.is_true(saved.raids[901].known)
			assert.equal(ns.Points.BOSS, saved.raids[900].points)
			assert.equal(2, d:raidProgress(3001))
		end)
		it("merge into a soul already saved under the NPC id", function()
			ship()
			local saved = { raids = {
				["BD:Crypt Rat"] = sealed("Crypt Rat"),
				[901] = { name = "Crypt Rat", instanceID = 3001, count = 3, first = 70, last = 90, points = 1,
					known = true, minLevel = 60, maxLevel = 60 },
			} }
			ns.Dex.new(saved)
			assert.is_nil(saved.raids["BD:Crypt Rat"])
			local e = saved.raids[901]
			assert.equal(5, e.count)
			assert.equal(50, e.first)
			assert.equal(90, e.last)
			assert.equal(5, e.points)
			assert.equal(60, e.minLevel)
			assert.equal(61, e.maxLevel)
			assert.equal("elite", e.classification)
		end)
		it("stay by name when the roster lacks the name or lists it twice", function()
			ship()
			local saved = { raids = { ["BD:Twin"] = sealed("Twin"), ["BD:Stranger"] = sealed("Stranger") } }
			ns.Dex.new(saved)
			assert.is_not_nil(saved.raids["BD:Twin"])
			assert.is_not_nil(saved.raids["BD:Stranger"])
		end)
	end)

	describe("review fixes", function()
		it("a claim dated before today does not wind today's count back", function()
			local DAY = 86400
			for _ = 1, 5 do
				dex:recordMob(mob("Wolf"), ctx(nil, { time = 10 * DAY + 100, day = 10 }))
			end
			assert.equal(5, db.today.count)
			dex:recordUnknown(ctx(nil, { time = 10 * DAY - 50, day = 9 }))
			assert.equal(10, db.today.day)
			assert.equal(5, db.today.count)
			dex:recordMob(mob("Wolf"), ctx(nil, { time = 10 * DAY + 200, day = 10 }))
			assert.equal(6, db.today.count)
		end)

		it("filling in a classification never lowers a soul's worth", function()
			local hidden = mob("Stalker", { classification = false })
			hidden.classification = nil
			for _ = 1, 250 do
				dex:recordMob(hidden, ctx())
			end
			local before = dex:score()
			local r = dex:recordMob(mob("Stalker", { classification = "rare" }), ctx())
			assert.is_true(dex:score() >= before)
			assert.is_true(r.gained >= 0)
		end)

		it("still fills in a classification that raises the worth", function()
			local hidden = mob("Brute")
			hidden.classification = nil
			dex:recordMob(hidden, ctx())
			dex:recordMob(mob("Brute", { classification = "elite" }), ctx())
			assert.equal("elite", db.mobs.Brute.classification)
			assert.equal(5, db.mobs.Brute.points)
		end)

		it("drops and mends damaged saved entries on load", function()
			local damaged = {
				mobs = { Bad = true, NoPlaces = { name = "NoPlaces", points = 1 },
					BadPlace = { name = "BadPlace", points = 1, places = { Zone = "x", Other = {} } } },
				players = { ["Bob-"] = "junk", ["Ann-"] = { name = "Ann", points = 10 } },
				raids = { [1] = 7, [2] = { name = "Thing", points = 1 } },
				unknown = { Zone = false },
				today = { day = 1 },
			}
			local d
			assert.has_no.errors(function()
				d = ns.Dex.new(damaged)
				d:score()
				d:uniqueSouls()
				d:recordMob(mob("NoPlaces"), ctx())
				d:recordMob(mob("BadPlace"), ctx("Other"))
				d:recordPlayer({ name = "Ann" }, ctx())
				d:recordUnknown(ctx("Zone"))
			end)
			assert.is_nil(damaged.mobs.Bad)
			assert.is_nil(damaged.players["Bob-"])
			assert.is_nil(damaged.raids[1])
			assert.equal(1, damaged.mobs.BadPlace.places.Other.count)
			assert.equal(1, damaged.players["Ann-"].count)
		end)
	end)

	describe("times caught (unit tooltips)", function()
		it("is nil for a soul never caught", function()
			assert.is_nil(dex:mobCaught("Wolf"))
			assert.is_nil(dex:mobCaught("Lucifron", 12118))
			assert.is_nil(dex:playerCaught("Ann", "Realm"))
		end)

		it("counts a mob by name, over every place", function()
			dex:recordMob(mob("Wolf"), ctx())
			dex:recordMob(mob("Wolf"), ctx("Westfall"))
			assert.equal(2, dex:mobCaught("Wolf"))
			assert.equal(2, dex:mobCaught("Wolf", 299))
		end)

		it("counts a raid creature by its NPC ID, then by name", function()
			dex:recordRaid(mob("Lucifron", { classification = "elite" }), ctx(), 409, 12118)
			assert.equal(1, dex:mobCaught("Lucifron", 12118))
			assert.equal(1, dex:mobCaught("Lucifron", 99999))
			assert.equal(1, dex:mobCaught("Lucifron"))
			assert.is_nil(dex:mobCaught("Core Hound", 11671))
		end)

		it("counts a player by name-realm", function()
			dex:recordPlayer({ name = "Ann", realm = "Realm" }, ctx())
			dex:recordPlayer({ name = "Ann", realm = "Realm" }, ctx())
			assert.equal(2, dex:playerCaught("Ann", "Realm"))
			assert.is_nil(dex:playerCaught("Ann", "Other"))
		end)

		it("ignores non-string names", function()
			assert.is_nil(dex:mobCaught(nil))
			assert.is_nil(dex:playerCaught(nil, "Realm"))
		end)
	end)

	describe("a player's richer record", function()
		local function stab(extra)
			local info = { name = "Stab", realm = "Realm", class = "ROGUE", race = "Orc", guild = "Knives", level = 40 }
			for k, v in pairs(extra or {}) do
				info[k] = v
			end
			return info
		end

		it("saves what was read with the claim", function()
			dex:recordPlayer(stab({
				sex = 3, raceToken = "Orc", faction = "Horde", guildRank = "Officer", honorLevel = 5,
				honorTitle = "First Sergeant", title = "the Insane",
			}), ctx())
			local entry = db.players["Stab-Realm"]
			assert.equal(3, entry.sex)
			assert.equal("Orc", entry.raceToken)
			assert.equal("Horde", entry.faction)
			assert.equal("Officer", entry.guildRank)
			assert.equal(5, entry.honorLevel)
			assert.equal("First Sergeant", entry.honorTitle)
			assert.equal("the Insane", entry.title)
		end)

		it("keeps a known value when a later claim could not read it", function()
			local full = stab({ sex = 2, faction = "Horde", guildRank = "Officer", honorLevel = 5, honorTitle = "X" })
			dex:recordPlayer(full, ctx())
			dex:recordPlayer(stab(), ctx(nil, { time = 3000 }))
			local entry = db.players["Stab-Realm"]
			assert.equal(2, entry.sex)
			assert.equal("Horde", entry.faction)
			assert.equal("Officer", entry.guildRank)
			assert.equal(5, entry.honorLevel)
			assert.equal("X", entry.honorTitle)
		end)

		it("takes the latest readable value", function()
			dex:recordPlayer(stab({ honorLevel = 5, honorTitle = "Old", guildRank = "Member" }), ctx())
			dex:recordPlayer(stab({ honorLevel = 6, honorTitle = "New", guildRank = "Officer" }), ctx(nil, { time = 3000 }))
			local entry = db.players["Stab-Realm"]
			assert.equal(6, entry.honorLevel)
			assert.equal("New", entry.honorTitle)
			assert.equal("Officer", entry.guildRank)
		end)

		it("drops a rank that belongs to an older guild or honour level", function()
			dex:recordPlayer(stab({ honorLevel = 5, honorTitle = "Old", guildRank = "Member" }), ctx())
			dex:recordPlayer(stab({ honorLevel = 6, guild = "Daggers" }), ctx(nil, { time = 3000 }))
			local entry = db.players["Stab-Realm"]
			assert.equal(6, entry.honorLevel)
			assert.is_nil(entry.honorTitle)
			assert.equal("Daggers", entry.guild)
			assert.is_nil(entry.guildRank)
		end)

		it("never saves a value of the wrong type", function()
			local bad = stab({ sex = 1, raceToken = 7, faction = "", honorLevel = 2.5, title = "a|b", guildRank = {} })
			dex:recordPlayer(bad, ctx())
			local entry = db.players["Stab-Realm"]
			for _, field in ipairs({ "sex", "raceToken", "faction", "honorLevel", "title", "guildRank" }) do
				assert.is_nil(entry[field])
			end
		end)

		it("cleans damaged values on load and leaves old saves alone", function()
			db.players["Old-Realm"] = { name = "Old", count = 2, places = {} }
			db.players["Bad-Realm"] = {
				name = "Bad", count = 1, places = {}, sex = "female", honorLevel = -1, title = 5, deaths = "many",
				died = -5, killRank = {}, faction = "Horde",
			}
			ns.Dex.new(db)
			assert.same({ name = "Old", count = 2, places = {} }, db.players["Old-Realm"])
			assert.same({ name = "Bad", count = 1, places = {}, faction = "Horde" }, db.players["Bad-Realm"])
		end)
	end)
end)
