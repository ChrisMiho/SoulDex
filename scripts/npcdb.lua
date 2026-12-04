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

-- Parse the `npcData = [[return { ... }]]` long string line by line.
-- (LuaJIT refuses to load the whole table: too many constants in one chunk.)
function npcdb.loadNpcs(path)
	local src = npcdb.readAll(path)
	local body = src:match("QuestieDB%.npcData = %[%[return {\n(.-)\n}%]%]")
	assert(body, "could not find npcData in " .. path)
	local npcs = {}
	for line in body:gmatch("[^\n]+") do
		local id, rest = line:match("^%[(%d+)%] = (.*),$")
		assert(id, "unexpected line: " .. line:sub(1, 80))
		local chunk = assert(loadstring("return " .. rest))
		setfenv(chunk, {})
		npcs[tonumber(id)] = chunk()
	end
	return npcs
end

return npcdb
