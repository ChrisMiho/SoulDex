describe("Art", function()
	local ns = LoadAddonFile("src/Ranks.lua", LoadAddonFile("src/Themes.lua"))

	local function paths()
		local out = {}
		for _, theme in ipairs(ns.Themes.LIST) do
			for index in ipairs(ns.Ranks.LIST) do
				out[#out + 1] = "art/" .. ns.Themes.emblemDir(theme.id):gsub("\\", "/") .. "rank" .. index .. ".tga"
			end
		end
		return out
	end

	local function bytes(path)
		local file = io.open(path, "rb")
		if not file then
			return nil
		end
		local data = file:read("*a")
		file:close()
		return data
	end

	it("has a 64x64 32-bit uncompressed TGA for every rank in every theme", function()
		for _, path in ipairs(paths()) do
			local data = bytes(path)
			assert.is_truthy(data, path .. " is missing")
			assert.equal(0, data:byte(1), path .. ": no id field")
			assert.equal(2, data:byte(3), path .. ": uncompressed true colour")
			assert.equal(64, data:byte(13) + data:byte(14) * 256, path .. ": width")
			assert.equal(64, data:byte(15) + data:byte(16) * 256, path .. ": height")
			assert.equal(32, data:byte(17), path .. ": bits per pixel")
			assert.is_true(#data >= 18 + 64 * 64 * 4, path .. ": pixel data")
		end
	end)

	it("has a transparent corner and something drawn", function()
		for _, path in ipairs(paths()) do
			local data = bytes(path)
			assert.equal(0, data:byte(18 + 4), path .. ": first pixel's alpha")
			local drawn = false
			for pixel = 0, 64 * 64 - 1 do
				if data:byte(18 + pixel * 4 + 4) > 0 then
					drawn = true
					break
				end
			end
			assert.is_true(drawn, path .. " is empty")
		end
	end)

	it("has a 64x64 32-bit cog for the options button, white so the theme can tint it", function()
		local data = bytes("art/gear.tga")
		assert.is_truthy(data, "art/gear.tga is missing")
		assert.equal(2, data:byte(3))
		assert.equal(64, data:byte(13) + data:byte(14) * 256)
		assert.equal(64, data:byte(15) + data:byte(16) * 256)
		assert.equal(32, data:byte(17))
		assert.equal(0, data:byte(18 + 4), "first pixel's alpha")
		local drawn = 0
		for pixel = 0, 64 * 64 - 1 do
			local at = 18 + pixel * 4
			if data:byte(at + 4) == 255 then
				drawn = drawn + 1
				assert.same({ 255, 255, 255 }, { data:byte(at + 1, at + 3) })
			end
		end
		assert.is_true(drawn > 500)
	end)

	it("has 64x64 32-bit white effect textures", function()
		for _, name in ipairs({ "glow", "light", "edge", "ring", "arc", "seal", "skull" }) do
			local path = "art/fx/" .. name .. ".tga"
			local data = bytes(path)
			assert.is_truthy(data, path .. " is missing")
			assert.equal(2, data:byte(3))
			assert.equal(64, data:byte(13) + data:byte(14) * 256)
			assert.equal(64, data:byte(15) + data:byte(16) * 256)
			assert.equal(32, data:byte(17))
			assert.equal(0, data:byte(18 + 4), path .. ": first pixel's alpha")
			local drawn = 0
			for pixel = 0, 64 * 64 - 1 do
				local at = 18 + pixel * 4
				if data:byte(at + 4) > 0 then
					drawn = drawn + 1
					assert.same({ 255, 255, 255 }, { data:byte(at + 1, at + 3) }, path)
				end
			end
			assert.is_true(drawn > 100, path .. " is empty")
		end
	end)

	it("draws the skull facing right: a solid head, two eye holes and a nose notch at the front", function()
		local data = bytes("art/fx/skull.tga")
		assert.is_truthy(data, "art/fx/skull.tga is missing")
		local function alphaAt(column, row)
			return data:byte(18 + (row * 64 + column) * 4 + 4)
		end
		assert.is_true(alphaAt(12, 32) > 200, "back of the head")
		assert.is_true(alphaAt(50, 24) > 200 and alphaAt(50, 40) > 200, "jaw")
		assert.equal(0, alphaAt(35, 23), "one eye")
		assert.equal(0, alphaAt(35, 40), "the other eye")
		assert.is_true(alphaAt(51, 32) < 40, "nose notch")
		assert.equal(0, alphaAt(60, 32), "in front of the face")
		assert.equal(0, alphaAt(32, 2), "above the head")
	end)

	it("draws the ring, the arc and the seal as outlines round an empty centre", function()
		for _, name in ipairs({ "ring", "arc", "seal" }) do
			local path = "art/fx/" .. name .. ".tga"
			local data = bytes(path)
			assert.is_truthy(data, path .. " is missing")
			local topFirst = math.floor(data:byte(18) / 32) % 2 == 1
			local function alphaAt(column, row)
				local stored = topFirst and row or (63 - row)
				return data:byte(18 + (stored * 64 + column) * 4 + 4)
			end
			assert.equal(0, alphaAt(32, 32), path .. ": centre")
			assert.equal(0, alphaAt(31, 31), path .. ": centre")
			if name == "arc" then
				for row = 32, 63 do
					for column = 0, 63 do
						assert.equal(0, alphaAt(column, row), path .. ": bottom half " .. column .. "," .. row)
					end
				end
				assert.is_true(alphaAt(32, 4) > 200 or alphaAt(31, 4) > 200, path .. ": top of the circle")
			end
			if name == "seal" then
				assert.is_true(alphaAt(32, 4) > 200 or alphaAt(31, 4) > 200, path .. ": top of the outer circle")
				assert.is_true(alphaAt(32, 9) > 150 or alphaAt(31, 9) > 150, path .. ": top of the inner circle")
				assert.is_true(alphaAt(32, 13) > 150 or alphaAt(31, 13) > 150, path .. ": the top thorn")
				for row = 23, 40 do
					for column = 23, 40 do
						assert.equal(0, alphaAt(column, row), path .. ": centre " .. column .. "," .. row)
					end
				end
			end
		end
	end)

	it("names the game's Soul Shard icon nowhere in the addon", function()
		for line in io.lines("SoulDex.toc") do
			local path = line:match("^(src\\.+%.lua)%s*$")
			if path then
				path = path:gsub("\\", "/")
				assert.is_nil(bytes(path):find("Gem_Amethyst", 1, true), path)
			end
		end
	end)

	it("has no art for ranks that don't exist", function()
		assert.is_nil(bytes("art/rank" .. (#ns.Ranks.LIST + 1) .. ".tga"))
	end)
end)
