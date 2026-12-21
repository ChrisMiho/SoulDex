local _, ns = ...

ns.RaidData = ns.RaidData or {}

local RAIDS = {
	{ key = "BD", name = "The Barrow Deeps", instanceID = 3052, bossCount = 9, tbd = true, mobs = {} },
	{ key = "Hyjal", name = "Hyjal Summit", instanceID = 2981, bossCount = 12, tbd = true, mobs = {} },
}

ns.ForeverDungeonZones = { "Alcaz Prison", "City of Dalaran", "Krol'dok Stronghold" }

for i, raid in ipairs(RAIDS) do
	table.insert(ns.RaidData, i, raid)
end
