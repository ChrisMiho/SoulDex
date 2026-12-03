local _, ns = ...

ns.RaidData = ns.RaidData or {}

local RAIDS = {
	{ key = "BD", name = "The Barrow Deeps", bossCount = 8, tbd = true, mobs = {} },
	{ key = "Hyjal", name = "Hyjal Summit", bossCount = 13, tbd = true, mobs = {} },
}

for i, raid in ipairs(RAIDS) do
	table.insert(ns.RaidData, i, raid)
end
