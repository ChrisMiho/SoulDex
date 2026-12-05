-- Generates src/NamedData.lua: the names of uniquely named creatures, for the
-- Mobs tab's "Named" filter. Rares and bosses are left out: the game's
-- classification already marks them.
--
-- Usage:  luajit scripts/gen_named.lua <classicNpcDB.lua> <classicQuestDB.lua> <classicItemDB.lua>
--
-- Source: Questie tag v11.38.0, Database/Classic/ (GPL-3). Only NPC names,
-- ranks, spawn counts, factions and subtitles, and quest kill and drop
-- objectives are read. The source files are untrusted code: scripts/npcdb.lua
-- reads them as text and never executes them.
--
-- A creature is a candidate when it has a spawn, a level, a name no other NPC
-- in the database has, at most MAX_SPAWNS spawn points, is not friendly to both
-- factions, and is normal or elite (rank 0 or 1). A candidate is named when any
-- of these hold:
--   * it has a subtitle ("<Warlord of the Blackrock Clan>"),
--   * its name has " the " or quotes ("Ruklar the Trapper", "Ol' Sooty"),
--   * its first word is a title ("Lord", "Foreman", ...),
--   * its last word ends at most two NPC names and, for a name of more than one
--     word, its first word starts at most two ("Bellygrub", "Abigail Sawyer";
--     not "Defias Convict"),
--   * a quest asks for its death (creature or kill-credit objective), or for an
--     item that only it, or it and one other NPC, drop; with the same first-word
--     rule (not "Anvilrage Officer").
-- EXCLUDED holds the false hits seen in review, with reasons.
--
-- NPC fields: 1 name, 4 minLevel, 6 rank, 7 spawns {[areaID] = {{x, y}, ...}},
--   13 friendlyToFaction ("A" / "H" / "AH" / nil), 14 subName.
-- Quest field 10 objectives: [1] {{npcID, text}, ...}, [3] {{itemID, text}, ...},
--   [5] {{{npcID, ...}, baseNpcID, text}, ...}.
-- Item field 2 npcDrops {npcID, ...}.

local DATE = "2026-12-05"
local SOURCE = "Questie v11.38.0, Database/Classic/ (npc, quest and item databases)"
local MAX_SPAWNS = 6

local npcdb = dofile("scripts/npcdb.lua")

local TITLES = {}
for word in ([[Lord Lady Baron Baroness Chieftain Overlord Foreman Captain King Queen Prince
	Princess Old Commander General Warlord High Archmage Grand Sergeant Lieutenant Elder Brother
	Sister Mother Father Master Count Duke Magistrate Marshal Highlord Warchief Boss Chief Emperor
	Tinkerer Instructor Apothecary Inquisitor Watcher Cavalier Fleet First Taskmaster Overseer
	Warder Clutchmother Matriarch Patriarch Admiral Shadowmage Necromancer Dame Sir Deathlord]]):gmatch("%S+") do
	TITLES[word] = true
end

local SKIP = { "Trigger", "Dummy", "Bunny", "Spawner", "Invisible", "Credit", "Marker", "DND", "Visual",
	"[", "(", "GM", "Target", "Controller", "Generator", "Totem", "Spawn Point", "Waypoint" }

-- Generic creatures the rules above pick up. Names, not ids: a name is what a
-- soul is saved under.
local EXCLUDED = {
	["Bloodhound"] = "a generic hound",
	["Blighthound"] = "a generic hound",
	["Corruptor"] = "a generic demon",
	["Dreadlord"] = "a generic demon",
	["Mechano-Tank"] = "a generic mechanical",
	["Doomwarder"] = "a generic demon",
	["Dog"] = "a generic dog",
	["Tesla Coil"] = "an object creature",
	["Mobile Alert System"] = "an object creature",
	["Firesworn"] = "a generic add",
	["Flamewaker"] = "a generic raid add",
}

local function q(s)
	return string.format("%q", s)
end

local npcPath, questPath, itemPath = arg[1], arg[2], arg[3]
assert(npcPath and questPath and itemPath,
	"usage: luajit scripts/gen_named.lua <classicNpcDB.lua> <classicQuestDB.lua> <classicItemDB.lua>")
local npcs = npcdb.loadNpcs(npcPath)
local quests = npcdb.loadTable(questPath, "questData")
local items = npcdb.loadTable(itemPath, "itemData")

local sample = npcs[60]
assert(sample and sample[1] == "Ruklar the Trapper" and sample[4] == 8 and sample[7] and sample[7][12],
	"unexpected npc field order")
local bellygrub = npcs[345]
assert(bellygrub and bellygrub[1] == "Bellygrub", "unexpected npc ids")

local nameCount, lastWord, firstWord = {}, {}, {}
for _, rec in pairs(npcs) do
	local name = rec[1]
	if type(name) == "string" and name:find("%S") then
		nameCount[name] = (nameCount[name] or 0) + 1
		local last = name:match("(%S+)%s*$")
		lastWord[last] = (lastWord[last] or 0) + 1
		local first = name:match("^%s*(%S+)")
		firstWord[first] = (firstWord[first] or 0) + 1
	end
end

local function spawnCount(rec)
	local n = 0
	if type(rec[7]) == "table" then
		for _, coords in pairs(rec[7]) do
			n = n + (type(coords) == "table" and #coords or 0)
		end
	end
	return n
end

local hunted = {}
local function hunt(id)
	if type(id) == "number" then
		hunted[id] = true
	end
end
for _, quest in pairs(quests) do
	local objectives = quest[10]
	if type(objectives) == "table" then
		for _, o in ipairs(objectives[1] or {}) do
			hunt(o[1])
		end
		for _, o in ipairs(objectives[5] or {}) do
			for _, id in ipairs(type(o[1]) == "table" and o[1] or {}) do
				hunt(id)
			end
			hunt(o[2])
		end
		for _, o in ipairs(objectives[3] or {}) do
			local item = items[o[1]]
			local drops = item and item[2]
			if type(drops) == "table" and #drops >= 1 and #drops <= 2 then
				for _, id in ipairs(drops) do
					hunt(id)
				end
			end
		end
	end
end

local function skipped(name)
	for _, word in ipairs(SKIP) do
		if name:find(word, 1, true) then
			return true
		end
	end
	return false
end

local why = { subtitle = 0, the = 0, title = 0, word = 0, quest = 0 }
local function reason(id, rec)
	local name = rec[1]
	local first = name:match("^(%S+)")
	if type(rec[14]) == "string" and rec[14] ~= "" then
		return "subtitle"
	elseif name:find(" the ", 1, true) or name:find("\"", 1, true) or name:find("' ", 1, true) then
		return "the"
	elseif TITLES[first] and name:find(" ", 1, true) then
		return "title"
	elseif (lastWord[name:match("(%S+)%s*$")] or 0) <= 2
		and (not name:find(" ", 1, true) or (firstWord[first] or 0) <= 2) then
		return "word"
	elseif hunted[id] and (not name:find(" ", 1, true) or (firstWord[first] or 0) <= 2) then
		return "quest"
	end
end

local names, excludedSeen = {}, {}
for id, rec in pairs(npcs) do
	local name = rec[1]
	local spawns = spawnCount(rec)
	if type(name) == "string" and nameCount[name] == 1 and type(rec[4]) == "number" and rec[4] >= 1
		and spawns >= 1 and spawns <= MAX_SPAWNS and rec[13] ~= "AH"
		and (rec[6] == 0 or rec[6] == 1 or rec[6] == nil) and not skipped(name) then
		local r = reason(id, rec)
		if r then
			if EXCLUDED[name] then
				excludedSeen[name] = true
			else
				names[#names + 1] = name
				why[r] = why[r] + 1
			end
		end
	end
end
for name in pairs(EXCLUDED) do
	assert(excludedSeen[name], "excluded name never matched, drop it: " .. name)
end
table.sort(names)

local out = {}
local function w(s)
	out[#out + 1] = s
end
w("-- Uniquely named creatures (normal and elite), for the Named filter: names only.")
w("-- Source: " .. SOURCE .. " (GPL-3). Date: " .. DATE .. ".")
w("-- Generated by scripts/gen_named.lua \226\128\148 do not edit by hand.")
w("local _, ns = ...")
w("")
w("ns.NamedData = {")
for _, name in ipairs(names) do
	w("\t" .. q(name) .. ",")
end
w("}")
w("")

local f = assert(io.open("src/NamedData.lua", "wb"))
f:write(table.concat(out, "\n"))
f:close()

print(("named=%d subtitle=%d the=%d title=%d word=%d quest=%d"):format(
	#names, why.subtitle, why.the, why.title, why.word, why.quest))
