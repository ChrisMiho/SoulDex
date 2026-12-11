describe("Flavour", function()
	local Flavour

	before_each(function()
		Flavour = LoadAddonFile("src/Flavour.lua").Flavour
	end)

	it("is deterministic", function()
		local a = Flavour.line("Young Wolf", "Beast", "Wolf", "Elwynn Forest")
		local b = Flavour.line("Young Wolf", "Beast", "Wolf", "Elwynn Forest")
		assert.equal(a, b)
	end)

	it("mentions the zone", function()
		local line = Flavour.line("Young Wolf", "Beast", "Wolf", "Elwynn Forest")
		assert.truthy(line:find("Elwynn Forest", 1, true))
	end)

	it("uses the family's own lines when it has some", function()
		for _, name in ipairs({ "Grey Hunter", "Ragged Timber", "Shadowhide Gnoll", "Old Blackfang" }) do
			assert.are_not.equal(
				Flavour.line(name, "Beast", nil, "Elwynn Forest"),
				Flavour.line(name, "Beast", "Wolf", "Elwynn Forest"),
				name
			)
		end
	end)

	local function clean(line)
		assert.is_string(line)
		assert.is_true(#line > 0)
		assert.is_nil(line:find("nil", 1, true))
		assert.is_nil(line:find("{", 1, true))
		assert.is_nil(line:find("}", 1, true))
	end

	it("copes with a missing family and type", function()
		clean(Flavour.line("Young Wolf", nil, nil, "Elwynn Forest"))
		clean(Flavour.line("Young Wolf", "Beast", nil, "Elwynn Forest"))
		clean(Flavour.line("Young Wolf", nil, "Wolf", "Elwynn Forest"))
		clean(Flavour.line("Young Wolf", "Beast", "Wolf", nil))
		clean(Flavour.line("Mystery", "Weird New Type", nil, nil))
	end)

	it("has clean lines for every creature type", function()
		local types = { "Beast", "Humanoid", "Undead", "Demon", "Elemental", "Dragonkin", "Giant", "Mechanical",
			"Critter", "Not specified" }
		for _, t in ipairs(types) do
			for i = 1, 20 do
				clean(Flavour.line("Mob" .. i, t, "Fam", "Zone"))
				clean(Flavour.line("Mob" .. i, t, nil, nil))
			end
		end
	end)

	it("uses family lines for known families, and the type's lines otherwise", function()
		local families = { "Wolf", "Spider", "Boar", "Cat", "Bear", "Raptor", "Crocolisk", "Bat", "Owl", "Gorilla",
			"Hyena", "Scorpid", "Turtle", "Carrion Bird", "Tallstrider", "Crab" }
		local beastLines = {}
		for i = 1, 40 do
			beastLines[Flavour.line("Mob" .. i, "Beast", "Some Odd Family", "Zone")] = true
		end
		for _, family in ipairs(families) do
			for i = 1, 10 do
				local line = Flavour.line("Mob" .. i, "Beast", family, "Zone")
				clean(line)
				assert.is_nil(beastLines[line], family .. " used a generic Beast line: " .. line)
			end
		end
	end)

	it("varies between names of the same type", function()
		local seen, count = {}, 0
		for i = 1, 20 do
			local line = Flavour.line("Name" .. i, "Beast", "Wolf", "Elwynn Forest")
			if not seen[line] then
				seen[line] = true
				count = count + 1
			end
		end
		assert.is_true(count >= 2)
	end)

	describe("announce", function()
		local function tailOf(kind, line, head)
			assert.equal(1, line:find(head .. " ", 1, true))
			local tail = line:sub(#head + 2)
			for _, t in ipairs(Flavour.GUILD_TAILS[kind]) do
				if t == tail then
					return tail
				end
			end
			return nil
		end

		it("reads tag, title, news, then one tail of its kind, the same each time", function()
			local line = Flavour.announce("Players", "Menace", "25 player souls claimed")
			assert.truthy(tailOf("Players", line, "[SoulDex] Menace: 25 player souls claimed."))
			assert.equal(line, Flavour.announce("Players", "Menace", "25 player souls claimed"))
			local rank = Flavour.announce("Rank", "Rank 5 of 8", "Reaper")
			assert.truthy(tailOf("Rank", rank, "[SoulDex] Rank 5 of 8: Reaper."))
		end)

		it("has tails for every kind of news, each a full sentence", function()
			for _, kind in ipairs({ "Mobs", "Players", "Mastery", "Dungeons", "Raids", "Rank" }) do
				local tails = Flavour.GUILD_TAILS[kind]
				assert.is_true(#tails >= 4, kind)
				for _, t in ipairs(tails) do
					assert.truthy(t:find("^%u.*[%.\"]$"), t)
					assert.is_nil(t:find("!", 1, true), t)
				end
			end
		end)

		it("uses more than one tail across messages", function()
			local seen, count = {}, 0
			for n = 1, 20 do
				local news = n * 100 .. " different souls claimed"
				local line = Flavour.announce("Mobs", "Collector", news)
				local tail = tailOf("Mobs", line, "[SoulDex] Collector: " .. news .. ".")
				assert.truthy(tail)
				if not seen[tail] then
					seen[tail], count = true, count + 1
				end
			end
			assert.is_true(count >= 3)
		end)

		it("leaves the tail off news of no known kind or too long for guild chat", function()
			assert.equal("[SoulDex] Big one.", Flavour.announce(nil, nil, "Big one"))
			assert.equal("[SoulDex] Big one.", Flavour.announce("Other", "", "Big one"))
			local long = string.rep("x", 240)
			assert.equal("[SoulDex] " .. long .. ".", Flavour.announce("Mobs", nil, long))
		end)

		it("says nothing without news", function()
			assert.is_nil(Flavour.announce("Mobs", "Title", nil))
			assert.is_nil(Flavour.announce("Mobs", "Title", ""))
		end)
	end)
end)
