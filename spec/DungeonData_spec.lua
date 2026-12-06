describe("DungeonData", function()
	local ns, Dungeons

	before_each(function()
		ns = LoadAddonFile("src/DungeonData.lua")
		LoadAddonFile("src/Dungeons.lua", ns)
		Dungeons = ns.Dungeons
		Dungeons.reset()
	end)

	local function find(zone, name)
		for _, dungeon in ipairs(ns.DungeonData) do
			if dungeon.zone == zone then
				for _, boss in ipairs(dungeon.bosses) do
					if boss.name == name then
						return boss
					end
				end
			end
		end
		return nil
	end

	it("gives every dungeon a zone, an instance and bosses", function()
		assert.is_true(#ns.DungeonData > 0)
		for _, dungeon in ipairs(ns.DungeonData) do
			assert.is_string(dungeon.zone, tostring(dungeon.key))
			assert.is_number(dungeon.instanceID, tostring(dungeon.key))
			assert.is_true(#dungeon.bosses > 0, tostring(dungeon.key))
			for _, boss in ipairs(dungeon.bosses) do
				assert.is_number(boss.id)
				assert.is_string(boss.name)
			end
		end
	end)

	it("never lists a name twice in one dungeon", function()
		for _, dungeon in ipairs(ns.DungeonData) do
			local seen = {}
			for _, boss in ipairs(dungeon.bosses) do
				assert.is_nil(seen[boss.name], dungeon.key .. ": " .. boss.name)
				seen[boss.name] = true
			end
		end
	end)

	it("knows the end bosses", function()
		assert.is_table(find("The Deadmines", "Edwin VanCleef"))
		assert.is_table(find("Blackrock Depths", "Emperor Dagran Thaurissan"))
		assert.is_table(find("Blackrock Spire", "General Drakkisath"))
		assert.is_table(find("Scholomance", "Darkmaster Gandling"))
	end)

	it("matches the end bosses through Dungeons.bossIn", function()
		assert.is_true(Dungeons.bossIn("The Deadmines", "Edwin VanCleef"))
		assert.is_true(Dungeons.bossIn("Blackrock Depths", "Emperor Dagran Thaurissan"))
		assert.is_true(Dungeons.bossIn("Blackrock Spire", "General Drakkisath"))
		assert.is_true(Dungeons.bossIn("Scholomance", "Darkmaster Gandling"))
	end)

	it("keeps the hand-listed bosses", function()
		assert.is_true(Dungeons.bossIn("Blackrock Spire", "Lord Valthalak"))
		assert.is_true(Dungeons.bossIn("Blackrock Depths", "Hate'rel"))
		assert.is_true(Dungeons.bossIn("The Stockade", "Hamhock"))
	end)

	it("leaves out the non-boss entries and adds the missing bosses", function()
		for _, dungeon in ipairs(ns.DungeonData) do
			for _, boss in ipairs(dungeon.bosses) do
				assert.is_not.equal("Atiesh", boss.name)
				assert.is_not.equal("Knot Thimblejack", boss.name)
			end
		end
		assert.is_table(find("Dire Maul", "Lord Hel'nurath"))
		assert.is_table(find("Blackrock Depths", "Malgen Longspear"))
		assert.is_true(Dungeons.bossIn("Dire Maul", "Lord Hel'nurath"))
		assert.is_true(Dungeons.bossIn("Blackrock Depths", "Malgen Longspear"))
	end)

	it("leaves out the excluded creatures", function()
		assert.is_false(Dungeons.bossIn("Blackrock Depths", "Lokhtos Darkbargainer"))
		assert.is_nil(find("Blackrock Depths", "Lokhtos Darkbargainer"))
	end)
end)
