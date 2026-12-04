local _, ns = ...

local Points = {}
ns.Points = Points

Points.PLAYER = 10

local BY_CLASSIFICATION = {
	normal = 1,
	minus = 1,
	elite = 5,
	rare = 10,
	rareelite = 10,
	worldboss = 25,
}

local RAID_BOSS = 25

local DUNGEON_BOSS = 15

function Points.forMob(classification, isRaidBoss, isDungeonBoss)
	if isRaidBoss then
		return RAID_BOSS
	end
	local points = BY_CLASSIFICATION[classification] or 1
	if isDungeonBoss and points < DUNGEON_BOSS then
		return DUNGEON_BOSS
	end
	return points
end

Points.BOSS = RAID_BOSS
Points.DUNGEON_BOSS = DUNGEON_BOSS
Points.DAILY = 10
Points.DAILY_PLAYER = 3
Points.SCORING = 2

Points.STAR_STEPS = { 5, 10, 25, 50, 100, 150, 200, 300, 400, 500, 750, 1000 }
Points.STAR_EVERY = 250
local STAR_POINTS = { 2, 3, 8, 12, 25, 25, 25, 50, 50, 50, 125, 125 }
local STAR_POINTS_AFTER = 125

function Points.isDungeonBoss(entry)
	return ns.Dungeons ~= nil and ns.Dungeons.isBoss(entry) == true
end

local function dungeonFlag(entry, known)
	if known ~= nil then
		return known
	end
	return Points.isDungeonBoss(entry)
end

function Points.base(entry, flat, dungeon)
	local points = entry.points or 0
	if not flat and points < DUNGEON_BOSS and dungeonFlag(entry, dungeon) then
		return DUNGEON_BOSS
	end
	return points
end

function Points.rule(entry, flat, dungeon)
	local c = entry.classification
	if c == "worldboss" or (not flat and (entry.points or 0) >= RAID_BOSS) then
		return "boss"
	elseif c == "rare" or c == "rareelite" or dungeonFlag(entry, dungeon) then
		return "daily"
	end
	return "mastery"
end

function Points.starWeight(entry, dungeon)
	local c = entry.classification
	if c == "elite" or c == "rare" or c == "rareelite" or dungeonFlag(entry, dungeon) then
		return 5
	end
	return 1
end

function Points.stars(count)
	local steps = Points.STAR_STEPS
	local n = 0
	for i, step in ipairs(steps) do
		if count >= step then
			n = i
		end
	end
	if n == #steps then
		n = n + math.floor((count - steps[n]) / Points.STAR_EVERY)
	end
	return n
end

function Points.starSpan(count)
	local steps = Points.STAR_STEPS
	local last = steps[#steps]
	if count >= last then
		local from = last + math.floor((count - last) / Points.STAR_EVERY) * Points.STAR_EVERY
		return from, from + Points.STAR_EVERY
	end
	local from = 0
	for _, step in ipairs(steps) do
		if count < step then
			return from, step
		end
		from = step
	end
end

function Points.starPoints(stars, weight)
	local total = 0
	for i = 1, stars do
		total = total + (STAR_POINTS[i] or STAR_POINTS_AFTER)
	end
	return total * (weight or 1)
end

function Points.day(t)
	return math.floor((t or 0) / 86400)
end

function Points.count(entry)
	if type(entry.places) == "table" and entry.count == nil then
		local n = 0
		for _, place in pairs(entry.places) do
			n = n + (place.count or 0)
		end
		return n
	end
	return entry.count or 0
end

function Points.mobWorth(entry)
	local dungeon = Points.isDungeonBoss(entry)
	local base = Points.base(entry, nil, dungeon)
	local rule = Points.rule(entry, nil, dungeon)
	if rule == "boss" then
		return base * math.max(1, Points.count(entry))
	end
	local stars = Points.starPoints(Points.stars(Points.count(entry)), Points.starWeight(entry, dungeon))
	if rule == "daily" then
		return base + (entry.bonus or 0) + stars
	end
	return base + stars
end

function Points.playerWorth(entry)
	return (entry.points or 0) + (entry.bonus or 0)
end

function Points.again(entry, before, prevLast, now, isPlayer)
	local dungeon = false
	if not isPlayer then
		dungeon = Points.isDungeonBoss(entry)
	end
	local rule = isPlayer and "daily" or Points.rule(entry, nil, dungeon)
	if rule == "boss" then
		return Points.base(entry, nil, dungeon)
	end
	local gain = 0
	if rule == "daily" and prevLast and now and Points.day(now) > Points.day(prevLast) then
		gain = isPlayer and Points.DAILY_PLAYER or Points.DAILY
		entry.bonus = (entry.bonus or 0) + gain
	end
	if isPlayer then
		return gain
	end
	local was, is = Points.stars(before), Points.stars(Points.count(entry))
	if is > was then
		local weight = Points.starWeight(entry, dungeon)
		return gain + Points.starPoints(is, weight) - Points.starPoints(was, weight), is
	end
	return gain
end
