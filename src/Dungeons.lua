local _, ns = ...

local Dungeons = {}
ns.Dungeons = Dungeons

local index
local normals = {}

local function normal(name)
	local n = normals[name]
	if n == nil then
		n = name:lower():match("^%s*(.-)%s*$")
		normals[name] = n
	end
	return n
end

local function build()
	index = {}
	for _, dungeon in ipairs(ns.DungeonData or {}) do
		if type(dungeon.zone) == "string" then
			local key = normal(dungeon.zone)
			local names = index[key] or {}
			index[key] = names
			for _, boss in ipairs(dungeon.bosses or {}) do
				if type(boss.name) == "string" then
					local n = normal(boss.name)
					names[n] = (names[n] or 0) + 1
				end
			end
		end
	end
end

function Dungeons.reset()
	index = nil
	normals = {}
end

function Dungeons.bossIn(zone, name)
	if type(zone) ~= "string" or type(name) ~= "string" then
		return false
	end
	if not index then
		build()
	end
	local names = index[normal(zone)]
	return names ~= nil and names[normal(name)] == 1
end

function Dungeons.isBoss(entry)
	if type(entry) ~= "table" or type(entry.places) ~= "table" then
		return false
	end
	for zone in pairs(entry.places) do
		if Dungeons.bossIn(zone, entry.name) then
			return true
		end
	end
	return false
end
