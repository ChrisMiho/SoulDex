-- Questie NPC database loader shared by the data generators.
--
-- Usage:  local npcdb = dofile("scripts/npcdb.lua")
--         local npcs = npcdb.loadNpcs(path)
--
-- The source file is untrusted code. It is never executed: it is read as
-- text, each NPC record line is loaded on its own with an empty environment.

local npcdb = {}

function npcdb.readAll(path)
	local f = assert(io.open(path, "rb"))
	local s = f:read("*a")
	f:close()
	return s
end

-- Parse a `<field> = [[return { ... }]]` long string line by line.
-- (LuaJIT refuses to load the whole table: too many constants in one chunk.)
function npcdb.loadTable(path, field)
	local src = npcdb.readAll(path)
	local body = src:match("QuestieDB%." .. field .. " = %[%[return {\n(.-)\n}%]%]")
	assert(body, "could not find " .. field .. " in " .. path)
	local rows = {}
	for line in body:gmatch("[^\n]+") do
		local id, rest = line:match("^%[(%d+)%] = (.*),$")
		assert(id, "unexpected line: " .. line:sub(1, 80))
		local chunk = assert(loadstring("return " .. rest))
		setfenv(chunk, {})
		rows[tonumber(id)] = chunk()
	end
	return rows
end

function npcdb.loadNpcs(path)
	return npcdb.loadTable(path, "npcData")
end

return npcdb
