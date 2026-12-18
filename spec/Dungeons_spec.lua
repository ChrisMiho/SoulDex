describe("Dungeons", function()
	local ns, Dungeons

	before_each(function()
		ns = {
			DungeonData = {
				{
					key = "BRD",
					name = "Blackrock Depths",
					zone = "Blackrock Depths",
					instanceID = 230,
					bosses = {
						{ id = 9025, name = "Lord Roccor" },
						{ id = 9019, name = "Emperor Dagran Thaurissan" },
					},
				},
				{
					key = "TW",
					name = "Twin Dungeon",
					zone = "Twin Dungeon",
					instanceID = 1,
					bosses = { { id = 1, name = "Twin" }, { id = 2, name = "Twin" } },
				},
			},
		}
		LoadAddonFile("src/Dungeons.lua", ns)
		Dungeons = ns.Dungeons
		Dungeons.reset()
	end)

	it("knows a boss in its dungeon", function()
		assert.is_true(Dungeons.bossIn("Blackrock Depths", "Lord Roccor"))
	end)
	it("matches odd case and spaces", function()
		assert.is_true(Dungeons.bossIn("Blackrock Depths", "  lord roccor "))
		assert.is_true(Dungeons.bossIn("blackrock depths", "LORD ROCCOR"))
	end)
	it("knows a listed dungeon's zone", function()
		assert.is_true(Dungeons.isZone("Blackrock Depths"))
		assert.is_true(Dungeons.isZone(" blackrock depths "))
		assert.is_false(Dungeons.isZone("Searing Gorge"))
		assert.is_false(Dungeons.isZone(nil))
		assert.is_false(Dungeons.isZone(5))
	end)
	it("knows a Forever dungeon's zone, which has no bosses or progress row", function()
		ns.ForeverDungeonZones = { "Krol'dok Stronghold" }
		Dungeons.reset()
		assert.is_true(Dungeons.isZone("Krol'dok Stronghold"))
		assert.is_true(Dungeons.isZone("krol'dok stronghold"))
		assert.is_false(Dungeons.bossIn("Krol'dok Stronghold", "Krol'dok Stronghold"))
		assert.equal(2, #Dungeons.progress({}))
	end)
	it("rejects a boss name outside its dungeon", function()
		assert.is_false(Dungeons.bossIn("Searing Gorge", "Lord Roccor"))
	end)
	it("rejects a non-boss in the dungeon", function()
		assert.is_false(Dungeons.bossIn("Blackrock Depths", "Dark Iron Guard"))
	end)
	it("rejects a name the dungeon lists twice", function()
		assert.is_false(Dungeons.bossIn("Twin Dungeon", "Twin"))
	end)
	it("rejects missing or non-string arguments", function()
		assert.is_false(Dungeons.bossIn(nil, "Lord Roccor"))
		assert.is_false(Dungeons.bossIn("Blackrock Depths", nil))
		assert.is_false(Dungeons.bossIn({}, "Lord Roccor"))
		assert.is_false(Dungeons.bossIn("Blackrock Depths", {}))
	end)
	it("scores an entry by its places", function()
		local entry = { name = "Lord Roccor", places = { ["Blackrock Depths"] = { count = 1 } } }
		assert.is_true(Dungeons.isBoss(entry))
		entry.places = { ["Searing Gorge"] = { count = 1 } }
		assert.is_false(Dungeons.isBoss(entry))
		assert.is_false(Dungeons.isBoss({ name = "Lord Roccor" }))
	end)
	it("rebuilds its index after a reset", function()
		assert.is_false(Dungeons.bossIn("Searing Gorge", "Lord Roccor"))
		ns.DungeonData = { { zone = "Searing Gorge", bosses = { { id = 1, name = "Lord Roccor" } } } }
		assert.is_false(Dungeons.bossIn("Searing Gorge", "Lord Roccor"))
		Dungeons.reset()
		assert.is_true(Dungeons.bossIn("Searing Gorge", "Lord Roccor"))
	end)

	it("answers the same after a reset", function()
		local first = Dungeons.bossIn("  Blackrock DEPTHS ", "lord roccor")
		assert.is_true(first)
		assert.is_true(Dungeons.bossIn("  Blackrock DEPTHS ", "lord roccor"))
		Dungeons.reset()
		assert.is_true(Dungeons.bossIn("  Blackrock DEPTHS ", "lord roccor"))
		assert.is_false(Dungeons.bossIn("Blackrock Depths", "Twin"))
		ns.DungeonData = {}
		Dungeons.reset()
		assert.is_false(Dungeons.bossIn("Blackrock Depths", "Lord Roccor"))
	end)
end)
