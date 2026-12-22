local _, ns = ...

local Dungeons = {}
ns.Dungeons = Dungeons
Dungeons.rev = 0

local index
local zones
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
	zones = {}
	for _, zone in ipairs(ns.ForeverDungeonZones or {}) do
		if type(zone) == "string" then
			zones[normal(zone)] = true
		end
	end
	for _, dungeon in ipairs(ns.DungeonData or {}) do
		if type(dungeon.zone) == "string" then
			local key = normal(dungeon.zone)
			zones[key] = true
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
	Dungeons.rev = Dungeons.rev + 1
	index = nil
	zones = nil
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

function Dungeons.isZone(zone)
	if type(zone) ~= "string" then
		return false
	end
	if not index then
		build()
	end
	return zones[normal(zone)] == true
end

function Dungeons.progress(mobs)
	if not index then
		build()
	end
	local claimed = {}
	for _, entry in pairs(mobs or {}) do
		if type(entry) == "table" and type(entry.name) == "string" and type(entry.places) == "table" then
			for zone in pairs(entry.places) do
				if Dungeons.bossIn(zone, entry.name) then
					local key = normal(zone)
					claimed[key] = claimed[key] or {}
					claimed[key][normal(entry.name)] = true
				end
			end
		end
	end
	local rows = {}
	for _, dungeon in ipairs(ns.DungeonData or {}) do
		if type(dungeon.zone) == "string" then
			local key = normal(dungeon.zone)
			local caught, total = 0, 0
			for name, times in pairs(index[key] or {}) do
				if times == 1 then
					total = total + 1
					if claimed[key] and claimed[key][name] then
						caught = caught + 1
					end
				end
			end
			rows[#rows + 1] = { key = dungeon.key, name = dungeon.name, caught = caught, total = total }
		end
	end
	return rows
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
