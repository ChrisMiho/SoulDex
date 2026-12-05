describe("Source", function()
	local GENERATED = { ["src/RaidData.lua"] = true, ["src/DungeonData.lua"] = true,
		["src/NamedData.lua"] = true }

	local function read(path)
		local file = assert(io.open(path, "rb"))
		local data = file:read("*a")
		file:close()
		return data
	end

	local function tocFiles()
		local out = {}
		for line in read("SoulDex.toc"):gmatch("[^\r\n]+") do
			local path = line:match("^(src\\[%w_]+%.lua)%s*$")
			if path then
				out[#out + 1] = (path:gsub("\\", "/"))
			end
		end
		return out
	end

	local function specFiles()
		local out = {}
		for _, command in ipairs({ "ls spec 2>/dev/null", "dir /b spec 2>nul" }) do
			local pipe = io.popen(command)
			if pipe then
				for name in pipe:lines() do
					if name:match("^[%w_]+%.lua$") then
						out[#out + 1] = "spec/" .. name
					end
				end
				pipe:close()
			end
			if #out > 0 then
				return out
			end
		end
		return out
	end

	local function longClose(src, at)
		local eq = src:match("^%[(=*)%[", at)
		if not eq then
			return nil
		end
		local _, finish = src:find("]" .. eq .. "]", at + #eq + 2, true)
		return finish or #src
	end

	local function comments(src)
		local found, i, n = {}, 1, #src
		while i <= n do
			local c = src:sub(i, i)
			if src:sub(i, i + 1) == "--" then
				local finish = longClose(src, i + 2) or (src:find("\n", i, true) or n + 1) - 1
				local text = src:sub(i, finish)
				if not text:gsub("^%-%-[%[=]*%s*", ""):find("^luacheck:") then
					local _, lines = src:sub(1, i):gsub("\n", "")
					found[#found + 1] = (lines + 1) .. ": " .. text:sub(1, 60)
				end
				i = finish + 1
			elseif c == '"' or c == "'" then
				local j = i + 1
				while j <= n and src:sub(j, j) ~= c and src:sub(j, j) ~= "\n" do
					j = j + (src:sub(j, j) == "\\" and 2 or 1)
				end
				i = j + 1
			elseif c == "[" then
				i = (longClose(src, i) or i) + 1
			else
				i = i + 1
			end
		end
		return found
	end

	it("lists every src file in the .toc", function()
		assert.is_true(#tocFiles() > 20)
	end)

	it("has no comments in Lua code (the why lives in docs/technical.md)", function()
		local files = tocFiles()
		local specs = specFiles()
		assert.is_true(#specs > 20, "could not list spec/")
		for _, path in ipairs(specs) do
			files[#files + 1] = path
		end
		for _, path in ipairs(files) do
			if not GENERATED[path] then
				local found = comments(read(path))
				assert.equal(0, #found, path .. " has comments:\n" .. table.concat(found, "\n"))
			end
		end
	end)

	it("finds comments but not comment-like strings", function()
		local found = comments(table.concat({
			'local a = "-- not a comment"',
			"local b = [[ -- nor this ]]",
			"local c = 1 -- this one",
			"--[==[ and",
			"this ]==]",
			"-- luacheck: ignore",
		}, "\n"))
		assert.equal(2, #found)
		assert.equal("3: -- this one", found[1])
		assert.equal("4: --[==[ and\nthis ]==]", found[2])
	end)
end)
