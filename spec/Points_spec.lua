describe("Points", function()
	local Points, ns

	local function roccor(extra)
		local e = { name = "Lord Roccor", classification = "elite", points = 5, count = 10,
			places = { ["Blackrock Depths"] = { count = 10 } } }
		for k, v in pairs(extra or {}) do
			e[k] = v
		end
		return e
	end

	before_each(function()
		ns = {
			DungeonData = {
				{
					key = "BRD",
					name = "Blackrock Depths",
					zone = "Blackrock Depths",
					instanceID = 230,
					bosses = { { id = 9025, name = "Lord Roccor" } },
				},
			},
		}
		LoadAddonFile("src/Dungeons.lua", ns)
		ns.Dungeons.reset()
		Points = LoadAddonFile("src/Points.lua", ns).Points
	end)

	it("scores normal, minus and unknown mobs as 1", function()
		assert.equal(1, Points.forMob("normal"))
		assert.equal(1, Points.forMob("minus"))
		assert.equal(1, Points.forMob(nil))
	end)

	it("scores elites as 5", function()
		assert.equal(5, Points.forMob("elite"))
	end)

	it("scores rares and rare elites as 10", function()
		assert.equal(10, Points.forMob("rare"))
		assert.equal(10, Points.forMob("rareelite"))
	end)

	it("scores world bosses as 25", function()
		assert.equal(25, Points.forMob("worldboss"))
	end)

	it("scores raid bosses as 25 whatever their classification", function()
		assert.equal(25, Points.forMob("elite", true))
	end)

	it("scores dungeon bosses as 15", function()
		assert.equal(15, Points.forMob("elite", false, true))
		assert.equal(15, Points.forMob("rare", false, true))
		assert.equal(15, Points.forMob(nil, false, true))
		assert.equal(15, Points.forMob("worldboss", false, true))
		assert.equal(25, Points.forMob("elite", true, true))
	end)

	it("scores players as 10", function()
		assert.equal(10, Points.PLAYER)
	end)

	describe("repeat claims", function()
		it("counts stars at the seven steps, then one every 100", function()
			local want = { [0] = 0, [4] = 0, [5] = 1, [9] = 1, [10] = 2, [25] = 3, [50] = 4, [100] = 5, [150] = 6,
				[200] = 7, [299] = 7, [300] = 8, [400] = 9, [500] = 10, [599] = 10, [600] = 11, [700] = 12,
				[750] = 12, [1000] = 15, [2999] = 34, [3000] = 35 }
			for count, stars in pairs(want) do
				assert.equal(stars, Points.stars(count), count)
			end
		end)

		it("knows where the current star began and the next comes", function()
			assert.same({ 0, 5 }, { Points.starSpan(0) })
			assert.same({ 5, 10 }, { Points.starSpan(7) })
			assert.same({ 150, 200 }, { Points.starSpan(199) })
			assert.same({ 200, 300 }, { Points.starSpan(200) })
			assert.same({ 500, 600 }, { Points.starSpan(599) })
			assert.same({ 900, 1000 }, { Points.starSpan(999) })
			assert.same({ 1000, 1100 }, { Points.starSpan(1000) })
		end)

		it("adds up star points, times the weight", function()
			local want = { [0] = 0, [1] = 2, [2] = 5, [3] = 13, [4] = 25, [5] = 50, [7] = 100, [8] = 150,
				[10] = 250, [12] = 350, [15] = 500 }
			for stars, points in pairs(want) do
				assert.equal(points, Points.starPoints(stars), stars)
			end
			assert.equal(10, Points.starPoints(1, 5))
			assert.equal(1750, Points.starPoints(12, 5))
			assert.equal(250, Points.starPoints(9, 5) - Points.starPoints(8, 5))
		end)

		it("weighs stars by the kind of soul", function()
			assert.equal(1, Points.starWeight({ classification = "normal" }))
			assert.equal(1, Points.starWeight({ classification = "minus" }))
			assert.equal(1, Points.starWeight({}))
			assert.equal(5, Points.starWeight({ classification = "elite" }))
			assert.equal(5, Points.starWeight({ classification = "rare" }))
			assert.equal(5, Points.starWeight({ classification = "rareelite" }))
			assert.equal(5, Points.starWeight(roccor({ classification = "normal" })))
			assert.equal(5, Points.starWeight({ classification = "worldboss", points = 25 }))
			assert.equal(5, Points.starWeight({ classification = "elite", points = 25 }))
			assert.equal(5, Points.PLAYER_STAR_WEIGHT)
		end)

		it("picks the rule by the kind of soul", function()
			assert.equal("mastery", Points.rule({ classification = "normal", points = 1 }))
			assert.equal("mastery", Points.rule({ classification = "elite", points = 5 }))
			assert.equal("mastery", Points.rule({ points = 1 }))
			assert.equal("daily", Points.rule({ classification = "rare", points = 10 }))
			assert.equal("daily", Points.rule({ classification = "rareelite", points = 10 }))
			assert.equal("boss", Points.rule({ classification = "worldboss", points = 25 }))
			assert.equal("boss", Points.rule({ classification = "elite", points = 25 }))
			assert.equal("mastery", Points.rule({ classification = "elite", points = 65 }, true))
			assert.equal("daily", Points.rule(roccor()))
			assert.equal("daily", Points.rule(roccor({ classification = "worldboss", points = 25 })))
			assert.equal("boss", Points.rule(roccor({ classification = "worldboss", points = 25 }), true))
		end)

		it("raises a dungeon boss to 15 unless flat", function()
			assert.is_true(Points.isDungeonBoss(roccor()))
			assert.equal(15, Points.base(roccor()))
			assert.equal(5, Points.base(roccor(), true))
			assert.equal(10, Points.base({ classification = "rare", points = 10 }))
		end)

		it("treats nothing as a dungeon boss without the dungeon module", function()
			ns.Dungeons = nil
			assert.is_false(Points.isDungeonBoss(roccor()))
			assert.equal(5, Points.base(roccor()))
		end)

		it("values a soul by its rule", function()
			assert.equal(40, Points.mobWorth(roccor()))
			assert.equal(24, Points.mobWorth({ classification = "rare", points = 10, bonus = 4, count = 5 }))
			assert.equal(501, Points.mobWorth({ classification = "normal", points = 1, count = 1000 }))
			assert.equal(2505, Points.mobWorth({ classification = "elite", points = 5, count = 1000 }))
			assert.equal(30, Points.mobWorth(roccor({ places = { ["Searing Gorge"] = { count = 10 } } })))
		end)

		it("values a boss at 25 a claim plus its stars", function()
			assert.equal(100, Points.mobWorth({ classification = "worldboss", points = 25, count = 4 }))
			assert.equal(135, Points.mobWorth({ classification = "elite", points = 25, count = 5 }))
		end)

		it("values a player with its daily bonus and its stars", function()
			assert.equal(16, Points.playerWorth({ points = 10, bonus = 6, count = 4 }))
			assert.equal(41, Points.playerWorth({ points = 10, bonus = 6, count = 10 }))
		end)

		it("pays a boss 25 on every claim and its star gain on top", function()
			local e = { classification = "elite", points = 25, count = 4 }
			local gain, stars = Points.again(e, 3)
			assert.equal(25, gain)
			assert.is_nil(stars)
			e.count = 5
			gain, stars = Points.again(e, 4)
			assert.equal(35, gain)
			assert.equal(1, stars)
		end)

		it("pays a player's star gain, with the daily 3 when it is due", function()
			local e = { points = 10, count = 5 }
			local gain, stars = Points.again(e, 4, 10 * 86400, 10 * 86400 + 5, true)
			assert.equal(10, gain)
			assert.equal(1, stars)
			e = { points = 10, count = 10 }
			gain, stars = Points.again(e, 9, 10 * 86400, 11 * 86400, true)
			assert.equal(18, gain)
			assert.equal(2, stars)
		end)

		it("takes the dungeon answer as an argument", function()
			local e = roccor()
			assert.equal(15, Points.base(e, nil, true))
			assert.equal(5, Points.base(e, nil, false))
			assert.equal("daily", Points.rule(e, nil, true))
			assert.equal("mastery", Points.rule(e, nil, false))
			assert.equal(5, Points.starWeight(e, true))
			assert.equal(5, Points.starWeight({ classification = "normal" }, true))
			assert.equal(1, Points.starWeight({ classification = "normal" }, false))
		end)

		it("pays a daily bonus on a later day", function()
			local e = { classification = "rare", points = 10, count = 3 }
			assert.equal(10, Points.again(e, 2, 10 * 86400, 11 * 86400))
			assert.equal(10, e.bonus)
			assert.equal(0, Points.again(e, 2, 11 * 86400, 11 * 86400 + 5))
			assert.equal(0, Points.again(e, 2, 11 * 86400, 10 * 86400))
		end)

		it("adds the star gain to the daily bonus", function()
			local e = { classification = "rare", points = 10, count = 5 }
			local gain, stars = Points.again(e, 4, 10 * 86400, 11 * 86400)
			assert.equal(20, gain)
			assert.equal(1, stars)
		end)

		it("pays a player 3 on a later day", function()
			local e = { points = 10, count = 2 }
			assert.equal(3, Points.again(e, 1, 10 * 86400, 11 * 86400, true))
		end)

		it("pays the star gain of an elite", function()
			local e = { classification = "elite", points = 5, count = 10 }
			local gain, stars = Points.again(e, 9)
			assert.equal(15, gain)
			assert.equal(2, stars)
		end)

		it("counts claims per place or from one count", function()
			assert.equal(7, Points.count({ places = { A = { count = 3 }, B = { count = 4 } } }))
			assert.equal(5, Points.count({ count = 5, places = { A = { count = 1 } } }))
			assert.equal(0, Points.count({}))
		end)
	end)
end)
