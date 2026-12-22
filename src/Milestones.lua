local _, ns = ...

local Milestones = {}
ns.Milestones = Milestones

local MOB_STEPS = { 10, 50, 100, 250, 500, 1000 }
local PLAYER_STEPS = { 1, 10, 25, 50, 100, 250, 500, 1000 }
local MASTERY_STEPS = { 10, 50, 100, 250, 500, 1000 }
local MOB_TITLES = {
	[10] = "First Harvest",
	[50] = "Soul Collector",
	[100] = "A Hundred Voices",
	[250] = "Shard Hoarder",
	[500] = "Soul Baron",
	[1000] = "A Thousand Souls",
}
local PLAYER_TITLES = {
	[1] = "First Blood",
	[10] = "Headhunter",
	[25] = "Menace",
	[50] = "Dreaded",
	[100] = "Nemesis",
	[250] = "Soul Reaver",
	[500] = "Bane of Heroes",
	[1000] = "A Thousand Screams",
}
local MASTERY_TITLES = {
	[10] = "Practised Hand",
	[50] = "Star Gatherer",
	[100] = "Constellation",
	[250] = "Master of Souls",
	[500] = "Grand Master",
	[1000] = "A Thousand Stars",
}
local MASTERY_ANNOUNCE_FROM = 100
local MOB_ANNOUNCE_FROM = 100
local PLAYER_ANNOUNCE_FROM = 25

Milestones.GROUPS = { "Mobs", "Players", "Mastery", "Dungeons", "Raids" }
Milestones.SET = 2

local function definitions(dex)
	local defs = {}
	local group
	local function add(id, title, text, announce, progress, goal, news)
		defs[#defs + 1] = {
			id = id, title = title, text = text, announce = announce, progress = progress, goal = goal,
			group = group, news = news,
		}
	end
	group = "Mobs"

	local mobs = dex:uniqueMobs()
	for _, n in ipairs(MOB_STEPS) do
		add("mobs_" .. n, MOB_TITLES[n], n .. " unique mobs", n >= MOB_ANNOUNCE_FROM, mobs, n,
			n .. " different souls claimed")
	end

	group = "Players"
	local players = dex:uniquePlayers()
	for _, n in ipairs(PLAYER_STEPS) do
		local text = n == 1 and "First player soul" or (n .. " player souls")
		add("players_" .. n, PLAYER_TITLES[n], text, n >= PLAYER_ANNOUNCE_FROM, players, n,
			n .. " player souls claimed")
	end

	group = "Mastery"
	local stars = dex:masteryStars()
	for _, n in ipairs(MASTERY_STEPS) do
		add("mastery_" .. n, MASTERY_TITLES[n], n .. " mastery stars", n >= MASTERY_ANNOUNCE_FROM, stars, n,
			n .. " mastery stars earned")
	end

	if ns.Dungeons then
		group = "Dungeons"
		local dungeons = dex.dungeonProgress and dex:dungeonProgress() or ns.Dungeons.progress(dex.db.mobs)
		local done = 0
		for _, dungeon in ipairs(dungeons) do
			add("dungeon_" .. dungeon.key, dungeon.name .. " Conquered", "every boss", false, dungeon.caught, dungeon.total)
			if dungeon.total > 0 and dungeon.caught >= dungeon.total then
				done = done + 1
			end
		end
		add("dungeons_all", "Dungeon Master", "every dungeon conquered", true, done, #dungeons,
			"every boss in every dungeon claimed")
	end

	group = "Raids"
	local raids = ns.Raids.completable()
	for _, raid in ipairs(raids) do
		local caught, total = dex:raidProgress(raid.instanceID)
		add("raid_" .. raid.key, raid.name .. " Drained", "every soul", true, caught, total,
			"every soul inside claimed")
	end
	add("raids_all", "Raid Reaper", "every raid drained", true, dex:raidsCompleted(), #raids,
		"every raid drained")
	return defs
end

local function reached(def)
	return def.goal > 0 and def.progress >= def.goal
end

function Milestones.label(m)
	if m.title and m.title ~= "" then
		return m.title .. " (" .. m.text .. ")"
	end
	return m.text
end

function Milestones.list(dex)
	local items = {}
	for i, def in ipairs(definitions(dex)) do
		items[i] = {
			id = def.id,
			group = def.group,
			title = def.title,
			text = def.text,
			earned = dex.db.milestones[def.id],
			progress = def.progress,
			goal = def.goal,
		}
	end
	return items
end

function Milestones.backfill(dex, now)
	local db = dex.db
	if db.milestoneSet == Milestones.SET then
		return 0
	end
	db.milestoneSet = Milestones.SET
	local earned = db.milestones
	local n = 0
	for _, def in ipairs(definitions(dex)) do
		if not earned[def.id] and reached(def) then
			earned[def.id] = now
			n = n + 1
		end
	end
	return n
end

function Milestones.check(dex, now)
	local earned = dex.db.milestones
	local newly = {}
	for _, def in ipairs(definitions(dex)) do
		if not earned[def.id] and reached(def) then
			earned[def.id] = now
			newly[#newly + 1] = {
				id = def.id, title = def.title, text = def.text, announce = def.announce,
				group = def.group, news = def.news,
			}
		end
	end
	return newly
end
