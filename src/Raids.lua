local _, ns = ...

local Raids = {}
ns.Raids = Raids
Raids.rev = 0

function Raids.list()
	return ns.RaidData
end

function Raids.byInstance(instanceID)
	if instanceID == nil then
		return nil
	end
	for _, raid in ipairs(ns.RaidData) do
		if raid.instanceID == instanceID then
			return raid
		end
	end
	return nil
end

function Raids.byKey(key)
	for _, raid in ipairs(ns.RaidData) do
		if raid.key == key then
			return raid
		end
	end
	return nil
end

local function normalName(name)
	name = name:lower():gsub("^%s+", ""):gsub("%s+$", "")
	return (name:gsub("^the%s+", ""))
end

function Raids.byName(name)
	if type(name) ~= "string" then
		return nil
	end
	local wanted = normalName(name)
	if wanted == "" then
		return nil
	end
	for _, raid in ipairs(ns.RaidData) do
		if raid.instanceID == nil and normalName(raid.name) == wanted then
			return raid
		end
	end
	return nil
end

function Raids.learn(key, instanceID)
	local raid = Raids.byKey(key)
	if not raid or type(instanceID) ~= "number" then
		return false
	end
	if raid.instanceID ~= nil then
		return raid.instanceID == instanceID
	end
	if Raids.byInstance(instanceID) then
		return false
	end
	raid.instanceID = instanceID
	Raids.rev = Raids.rev + 1
	return true
end

function Raids.completable()
	local list = {}
	for _, raid in ipairs(ns.RaidData) do
		if not raid.tbd then
			list[#list + 1] = raid
		end
	end
	return list
end

function Raids.idByName(instanceID, name)
	local raid = Raids.byInstance(instanceID)
	if not raid or type(name) ~= "string" then
		return nil
	end
	local wanted = name:lower():match("^%s*(.-)%s*$")
	local found
	for _, mob in ipairs(raid.mobs) do
		if type(mob.name) == "string" and mob.name:lower() == wanted then
			if found then
				return nil
			end
			found = mob.id
		end
	end
	return found
end

function Raids.find(instanceID, npcID)
	local raid = Raids.byInstance(instanceID)
	if not raid then
		return nil, nil
	end
	for _, mob in ipairs(raid.mobs) do
		if mob.id == npcID then
			return raid, mob
		end
	end
	return raid, nil
end
