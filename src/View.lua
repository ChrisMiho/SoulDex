local _, ns = ...

local View = {}
ns.View = View

View.DASH = "\226\128\148"
View.TIMES = "\195\151"

local GROUP_FIRST = { "Eastern Kingdoms", "Kalimdor" }
local GROUP_LAST = "Dungeons"
local GROUP_RAIDS = "Raids"
local GROUP_FALLBACK = "Other"

local function groupRank(group)
	for i, name in ipairs(GROUP_FIRST) do
		if group == name then
			return i
		end
	end
	if group == GROUP_RAIDS then
		return 999
	end
	if group == GROUP_LAST then
		return 1000
	end
	return 100
end

local function groupBefore(a, b)
	local ra, rb = groupRank(a), groupRank(b)
	if ra ~= rb then
		return ra < rb
	end
	return a < b
end

function View.places(dex)
	local db = dex.db
	local counts = {}
	for _, mob in pairs(db.mobs) do
		for zone in pairs(mob.places or {}) do
			counts[zone] = (counts[zone] or 0) + 1
		end
	end
	for zone in pairs(db.unknown or {}) do
		counts[zone] = counts[zone] or 0
	end

	local groups, names = {}, {}
	for zone, count in pairs(counts) do
		local info = db.places[zone] or (db.unknown and db.unknown[zone])
		local group = info and info.group or GROUP_FALLBACK
		if ns.Dungeons and ns.Dungeons.isZone(zone) then
			group = GROUP_LAST
		end
		if not groups[group] then
			groups[group] = {}
			names[#names + 1] = group
		end
		groups[group][#groups[group] + 1] = { place = zone, count = count }
	end
	table.sort(names, groupBefore)

	local rows = {}
	for _, group in ipairs(names) do
		rows[#rows + 1] = { header = group }
		table.sort(groups[group], function(a, b)
			return a.place < b.place
		end)
		for _, row in ipairs(groups[group]) do
			rows[#rows + 1] = row
		end
	end
	return rows
end

function View.starCount(dex, entry)
	local stars = dex:stars(entry)
	return stars and stars > 0 and stars or nil
end
local starCount = View.starCount

function View.mobsAt(dex, place)
	local rows = {}
	for key, mob in pairs(dex.db.mobs) do
		local record = mob.places and mob.places[place]
		if record then
			rows[#rows + 1] = {
				name = mob.name or key,
				key = key,
				count = record.count,
				classification = mob.classification,
				stars = starCount(dex, mob),
			}
		end
	end
	table.sort(rows, function(a, b)
		if a.name ~= b.name then
			return a.name < b.name
		end
		return a.key < b.key
	end)
	local unknown = dex.db.unknown and dex.db.unknown[place]
	if unknown then
		rows[#rows + 1] = { name = "Unknown soul", count = unknown.count, unknown = true }
	end
	return rows
end

function View.classes(dex)
	local counts = {}
	for _, player in pairs(dex.db.players) do
		local class = player.class or "UNKNOWN"
		counts[class] = (counts[class] or 0) + 1
	end
	local rows = {}
	for class, count in pairs(counts) do
		rows[#rows + 1] = { class = class, count = count }
	end
	table.sort(rows, function(a, b)
		if a.count ~= b.count then
			return a.count > b.count
		end
		return a.class < b.class
	end)
	return rows
end

View.NO_GUILD = "~none"

function View.guilds(dex)
	local counts, none = {}, 0
	for _, player in pairs(dex.db.players) do
		local guild = player.guild
		if guild == nil or guild == "" then
			none = none + 1
		else
			counts[guild] = (counts[guild] or 0) + 1
		end
	end
	local rows = {}
	for guild, count in pairs(counts) do
		rows[#rows + 1] = { guild = guild, count = count }
	end
	table.sort(rows, function(a, b)
		if a.count ~= b.count then
			return a.count > b.count
		end
		return a.guild < b.guild
	end)
	if none > 0 then
		rows[#rows + 1] = { guild = View.NO_GUILD, count = none }
	end
	return rows
end

local function claimedIn(dex, instanceID)
	local n, bosses = 0, 0
	if instanceID ~= nil then
		for _, entry in pairs(dex.db.raids) do
			if entry.instanceID == instanceID then
				n = n + 1
				if entry.classification == "worldboss" then
					bosses = bosses + 1
				end
			end
		end
	end
	return n, bosses
end

local function sealedTotal(raid, caught, bosses)
	if type(raid.bossCount) ~= "number" then
		return 0
	end
	return math.max(raid.bossCount, bosses) + caught - bosses
end

function View.raids(dex)
	local rows = {}
	for _, raid in ipairs(ns.Raids.list()) do
		local caught, total = dex:raidProgress(raid.instanceID)
		local tbd = raid.tbd == true
		if tbd then
			local bosses
			caught, bosses = claimedIn(dex, raid.instanceID)
			total = sealedTotal(raid, caught, bosses)
		end
		rows[#rows + 1] = {
			key = raid.key,
			instanceID = raid.instanceID,
			name = raid.name,
			caught = caught,
			total = total,
			done = not tbd and total > 0 and caught == total,
			tbd = tbd,
		}
	end
	return rows
end

function View.raidMobs(dex, instanceID, other)
	local raid = ns.Raids.byInstance(instanceID)
	if not raid then
		return {}
	end
	local db = dex.db
	local function isNew(npcID)
		return other ~= nil and other.db.raids[npcID] == nil
	end

	local function theirs(npcID)
		local entry = other and other.db.raids[npcID]
		return entry and entry.instanceID == instanceID and entry or nil
	end
	local function side(npcID, caught)
		if not other then
			return nil
		end
		if caught then
			return other.db.raids[npcID] == nil and "missing" or "shared"
		end
		return theirs(npcID) and "mine" or nil
	end

	local rows, listed = {}, {}
	for _, mob in ipairs(raid.mobs) do
		listed[mob.id] = true
		local entry = db.raids[mob.id]
		if entry and entry.instanceID ~= instanceID then
			entry = nil
		end
		local mine = not entry and theirs(mob.id) or nil
		rows[#rows + 1] = {
			npcID = mob.id,
			name = (entry or mine) and mob.name or nil,
			boss = mob.boss == true,
			count = entry and entry.count or mine and mine.count or nil,
			stars = entry and starCount(dex, entry) or nil,
			caught = entry ~= nil,
			known = true,
			highlight = entry ~= nil and isNew(mob.id),
			side = side(mob.id, entry ~= nil),
		}
	end

	local extra = {}
	for npcID, entry in pairs(db.raids) do
		if entry.instanceID == instanceID and not listed[npcID] then
			extra[#extra + 1] = {
				npcID = npcID,
				name = entry.name,
				boss = false,
				count = entry.count,
				stars = starCount(dex, entry),
				caught = true,
				known = false,
				highlight = isNew(npcID),
				side = side(npcID, true),
			}
		end
	end
	for npcID, entry in pairs(other and other.db.raids or {}) do
		if entry.instanceID == instanceID and entry.name and not listed[npcID] and db.raids[npcID] == nil then
			extra[#extra + 1] = {
				npcID = npcID,
				name = entry.name,
				boss = false,
				count = entry.count,
				stars = nil,
				caught = false,
				known = false,
				highlight = false,
				side = "mine",
			}
		end
	end
	table.sort(extra, function(a, b)
		local an, bn = a.name or "", b.name or ""
		if an ~= bn then
			return an < bn
		end
		return a.npcID < b.npcID
	end)
	for _, row in ipairs(extra) do
		rows[#rows + 1] = row
	end
	return rows
end

local function levelText(min, max)
	if not min then
		return nil
	end
	if not max or max == min then
		return "Lv " .. min
	end
	return "Lv " .. min .. "\226\128\147" .. max
end

local function typeText(creatureType, family)
	local parts = {}
	if creatureType and creatureType ~= "" then
		parts[#parts + 1] = creatureType
	end
	if family and family ~= "" then
		parts[#parts + 1] = family
	end
	return table.concat(parts, " \194\183 ")
end

local function firstPlace(mob)
	local best, bestFirst
	for zone, record in pairs(mob.places or {}) do
		local first = record.first or math.huge
		if not best or first < bestFirst or (first == bestFirst and zone < best) then
			best, bestFirst = zone, first
		end
	end
	return best
end

local function mostClaimed(mob)
	local zones, best, bestCount, total = 0, nil, -1, 0
	for zone, place in pairs(mob.places or {}) do
		local count = place.count or 0
		zones, total = zones + 1, total + count
		if count > bestCount or (count == bestCount and zone < best) then
			best, bestCount = zone, count
		end
	end
	local where = best
	if best and zones > 1 then
		where = best .. " +" .. (zones - 1)
	end
	return best, where, total
end

local function mastery(dex, entry)
	local stars, count, from, to = dex:stars(entry)
	if not stars then
		return nil
	end
	return { stars = stars, count = count, from = from, to = to }
end

function View.mobDetail(dex, name, place, whole)
	local mob = dex.db.mobs[name]
	if not mob then
		return nil
	end
	local firstZone = firstPlace(mob)
	local count, first, last, shown, firstRecord
	if whole then
		local best, where, total = mostClaimed(mob)
		place, shown, count = best, where, total
		for _, r in pairs(mob.places or {}) do
			if r.first and (not first or r.first < first) then
				first, firstRecord = r.first, r
			end
			if r.last and (not last or r.last > last) then
				last = r.last
			end
		end
	else
		place = place or firstZone
	end
	local record = mob.places and mob.places[place]
	if not record then
		return nil
	end
	local myLevel, x, y = record.myLevel, record.x, record.y
	if whole then
		myLevel, x, y = (firstRecord or record).myLevel, nil, nil
	else
		shown, count, first, last = place, record.count, record.first, record.last
	end
	return {
		name = mob.name or name,
		classification = mob.classification,
		levelText = levelText(mob.minLevel, mob.maxLevel),
		typeText = typeText(mob.creatureType, mob.family),
		creatureType = mob.creatureType,
		flavour = ns.Flavour.line(mob.name or name, mob.creatureType, mob.family, firstZone),
		place = shown,
		count = count,
		first = first,
		last = last,
		myLevel = myLevel,
		x = x,
		y = y,
		points = dex:worth(mob),
		mastery = mastery(dex, mob),
	}
end

local SEX = { [2] = "Male", [3] = "Female" }

local function known(v)
	return type(v) == "string" and v ~= "" and v or nil
end

local function times(v)
	return type(v) == "number" and v >= 1 and math.floor(v) or nil
end

function View.playerDetail(dex, key)
	local player = dex.db.players[key]
	if not player then
		return nil
	end
	local parts = {}
	if player.lastLevel then
		parts[#parts + 1] = "Lv " .. player.lastLevel
	end
	if player.race and player.race ~= "" then
		parts[#parts + 1] = SEX[player.sex]
		parts[#parts + 1] = player.race
	end

	local places = {}
	for zone, record in pairs(player.places or {}) do
		places[#places + 1] = { zone = zone, x = record.x, y = record.y, count = record.count }
	end
	table.sort(places, function(a, b)
		if a.count ~= b.count then
			return a.count > b.count
		end
		return a.zone < b.zone
	end)

	return {
		name = player.name,
		class = player.class,
		levelRace = table.concat(parts, " "),
		guild = player.guild,
		count = player.count,
		first = player.first,
		firstLevel = player.firstLevel,
		last = player.last,
		lastLevel = player.lastLevel,
		points = dex:worth(player, true),
		mastery = mastery(dex, player),
		places = places,
		fights = ns.Fights and ns.Fights.summary(player) or nil,
		rankTitle = known(player.honorTitle) or known(player.killRank),
		rankLevel = known(player.honorTitle) and times(player.honorLevel)
			or (not known(player.killRank) and times(player.honorLevel)) or nil,
		title = known(player.title),
		guildRank = known(player.guild) and known(player.guildRank),
		blows = times(player.blows),
		deaths = times(player.deaths),
	}
end

function View.raidDetail(dex, npcID)
	local entry = dex.db.raids[npcID]
	if not entry then
		return nil
	end
	local raid = ns.Raids.byInstance(entry.instanceID)
	local zone = raid and raid.name or nil
	return {
		name = entry.name,
		classification = entry.classification,
		levelText = levelText(entry.minLevel, entry.maxLevel),
		typeText = typeText(entry.creatureType, entry.family),
		creatureType = entry.creatureType,
		flavour = ns.Flavour.line(entry.name, entry.creatureType, entry.family, zone),
		place = zone,
		count = entry.count,
		first = entry.first,
		last = entry.last,
		myLevel = entry.myLevel,
		x = nil,
		y = nil,
		points = dex:worth(entry),
		mastery = mastery(dex, entry),
	}
end

local function thousands(n)
	local text = tostring(math.floor(n))
	local formatted
	repeat
		formatted, n = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		text = formatted
	until n == 0
	return text
end

View.thousands = thousands

local DASH, TIMES = View.DASH, View.TIMES

local function topOf(counts)
	local best, bestCount
	for key, count in pairs(counts) do
		if not best or count > bestCount or (count == bestCount and key < best) then
			best, bestCount = key, count
		end
	end
	return best, bestCount
end

local function countedText(name, count)
	if not name then
		return DASH
	end
	return name .. " " .. TIMES .. count
end

function View.me(dex, friendsStore, me, now)
	local db = dex.db
	local souls, unknown = 0, 0
	local mobCounts, zoneCounts = {}, {}
	local function bump(zone, n)
		zoneCounts[zone] = (zoneCounts[zone] or 0) + n
	end
	for name, mob in pairs(db.mobs) do
		local total = 0
		for zone, record in pairs(mob.places or {}) do
			total = total + record.count
			bump(zone, record.count)
		end
		if total > 0 then
			local shown = mob.name or name
			mobCounts[shown] = (mobCounts[shown] or 0) + total
		end
		souls = souls + total
	end
	for _, player in pairs(db.players) do
		souls = souls + (player.count or 0)
		for zone, record in pairs(player.places or {}) do
			bump(zone, record.count)
		end
	end
	for _, raid in pairs(db.raids) do
		souls = souls + (raid.count or 0)
	end
	for zone, entry in pairs(db.unknown or {}) do
		unknown = unknown + entry.count
		bump(zone, entry.count)
	end
	souls = souls + unknown

	local zones = 0
	for _, n in pairs(zoneCounts) do
		if n > 0 then
			zones = zones + 1
		end
	end
	local mobName, mobCount = topOf(mobCounts)
	local zoneName, zoneCount = topOf(zoneCounts)

	local rank = DASH
	if friendsStore and me and ns.Friends then
		local heard = {}
		for name, entry in pairs(friendsStore) do
			if entry.summary then
				heard[name] = entry
			end
		end
		local rows = ns.Friends.leaderboard(heard, me, now)
		if #rows > 1 then
			for i, r in ipairs(rows) do
				if r.isMe then
					rank = "#" .. i .. " of " .. #rows
				end
			end
		end
	end

	local lines = {
		{ label = "Unique mobs", value = tostring(dex:uniqueMobs()) },
		{ label = "Players", value = tostring(dex:uniquePlayers()) },
		{ label = "Raids completed", value = tostring(dex:raidsCompleted()) },
		{ label = "Mastery stars", value = thousands(dex:masteryStars()), color = "ACCENT" },
		{ label = "Souls taken", value = thousands(souls) },
		{ label = "Zones visited", value = tostring(zones) },
		{ label = "Most claimed", value = countedText(mobName, mobCount) },
		{ label = "Top zone", value = countedText(zoneName, zoneCount) },
	}
	if unknown > 0 then
		lines[#lines + 1] = { label = "Unknown souls", value = tostring(unknown) }
	end
	if friendsStore ~= false then
		lines[#lines + 1] = { label = "Friends rank", value = rank }
	end
	return lines
end

local RARITY_ORDER = { elite = 1, rare = 2, rareelite = 2, worldboss = 3 }

View.ME_VIEWS = { "all", "mobs", "pvp" }
View.FRIENDS_VIEWS = { "all", "mobs", "pvp", "bounties" }
View.VIEW_LABELS = { all = "All", mobs = "Mobs", pvp = "PvP", bounties = "Bounties" }

local function viewIn(views, value)
	for _, id in ipairs(views) do
		if id == value then
			return id
		end
	end
	return "all"
end

function View.meView(value)
	return viewIn(View.ME_VIEWS, value)
end

function View.friendsView(value)
	return viewIn(View.FRIENDS_VIEWS, value)
end

local function bottomOf(counts)
	local best, bestCount, n
	n = 0
	for key, count in pairs(counts) do
		n = n + 1
		if not best or count < bestCount or (count == bestCount and key < best) then
			best, bestCount = key, count
		end
	end
	if n < 2 then
		return nil
	end
	return best, bestCount
end

local function add(counts, key, n)
	if key and n > 0 then
		counts[key] = (counts[key] or 0) + n
	end
end

local function size(t)
	local n = 0
	for _ in pairs(t) do
		n = n + 1
	end
	return n
end

local function rarerOf(rarest, name, entry, flat)
	local order = ns.Points.rule(entry, flat) == "boss" and 3 or RARITY_ORDER[entry.classification] or 0
	local first = entry.first or math.huge
	if rarest and not (order > rarest.order or (order == rarest.order and first < rarest.first)) then
		return rarest
	end
	return { name = name, order = order, first = first,
		classification = order == 3 and "worldboss" or entry.classification }
end

local function newerOf(latest, name, entry, class)
	if entry.last and (not latest or entry.last > latest.time) then
		return { name = name, time = entry.last, class = class, classification = entry.classification }
	end
	return latest
end

local function mobCard(dex)
	local db = dex.db
	local souls, special = 0, 0
	local mobCounts, zoneCounts, typeCounts = {}, {}, {}
	local rarest, latest
	local function see(name, entry, count)
		souls = souls + count
		add(typeCounts, entry.creatureType, count)
		rarest = rarerOf(rarest, name, entry, db.flat)
		latest = newerOf(latest, name, entry)
		if ns.Points.rule(entry, db.flat) == "boss" or RARITY_ORDER[entry.classification] then
			special = special + 1
		end
	end
	for key, mob in pairs(db.mobs) do
		local total = 0
		for zone, record in pairs(mob.places or {}) do
			total = total + record.count
			add(zoneCounts, zone, record.count)
		end
		add(mobCounts, mob.name or key, total)
		see(mob.name or key, mob, total)
	end
	for _, entry in pairs(db.raids) do
		if entry.name then
			see(entry.name, entry, entry.count or 0)
		end
	end
	local topType, topTypeCount = topOf(typeCounts)
	local lowType, lowTypeCount = bottomOf(typeCounts)
	return {
		tiles = {
			{ label = "Unique mobs", value = tostring(dex:uniqueMobs()) },
			{ label = "Mastery", value = thousands(dex:masteryStars("mobs")), color = "ACCENT", star = true },
			{ label = "Raids", value = dex:raidsCompleted() .. " / " .. #ns.Raids.completable() },
			{ label = "Mob souls", value = thousands(souls) },
			{ label = "Zones", value = tostring(size(zoneCounts)) },
			{ label = "Rare & elite", value = tostring(special) },
		},
		records = {
			{ label = "Most claimed", text = countedText(topOf(mobCounts)) },
			{ label = "Top creature type", text = countedText(topType, topTypeCount) },
			{ label = "Rarest creature type", text = countedText(lowType, lowTypeCount) },
			{ label = "Hunting ground", text = countedText(topOf(zoneCounts)) },
			{ label = "Rarest trophy", name = rarest and rarest.name, classification = rarest and rarest.classification },
			{ label = "Latest mob", name = latest and latest.name, time = latest and latest.time,
				classification = latest and latest.classification },
		},
	}
end

local function pvpCard(dex, browsing)
	local souls = 0
	local classCounts, raceCounts, guildCounts, zoneCounts = {}, {}, {}, {}
	local nemesis, latest
	local rival, beaten, foe
	local function most(best, name, n, class)
		if n and n > 0 and (not best or n > best.count or (n == best.count and name < best.name)) then
			return { name = name, count = n, class = class }
		end
		return best
	end
	for key, player in pairs(dex.db.players) do
		local name, count = player.name or key, player.count or 0
		local fought = ns.Fights and ns.Fights.summary(player)
		if fought then
			rival = most(rival, name, fought.fights, player.class)
			beaten = most(beaten, name, fought.wins, player.class)
			foe = most(foe, name, fought.losses, player.class)
		end
		souls = souls + count
		add(classCounts, player.class, count)
		add(raceCounts, player.race, count)
		add(guildCounts, player.guild, count)
		for zone, record in pairs(player.places or {}) do
			add(zoneCounts, zone, record.count)
		end
		latest = newerOf(latest, name, player, player.class)
		if not nemesis or count > nemesis.count or (count == nemesis.count and name < nemesis.name) then
			nemesis = { name = name, count = count, class = player.class }
		end
	end
	local function classRecord(label, class, count)
		return { label = label, class = class, count = count, isClass = class ~= nil or nil }
	end
	local function foughtRecord(label, best)
		return { label = label, name = best and best.name, count = best and best.count, class = best and best.class }
	end
	local unsent = browsing and DASH or nil
	return {
		tiles = {
			{ label = "Players", value = tostring(dex:uniquePlayers()) },
			{ label = "Player souls", value = thousands(souls) },
			{ label = "Classes", value = tostring(size(classCounts)) },
			{ label = "Races", value = tostring(size(raceCounts)) },
			{ label = "Guilds", value = unsent or tostring(size(guildCounts)) },
			{ label = "PvP zones", value = unsent or tostring(size(zoneCounts)) },
		},
		records = {
			{ label = "Nemesis", name = nemesis and nemesis.name, count = nemesis and nemesis.count,
				class = nemesis and nemesis.class },
			classRecord("Most claimed class", topOf(classCounts)),
			classRecord("Least claimed class", bottomOf(classCounts)),
			{ label = "Most claimed race", text = countedText(topOf(raceCounts)) },
			{ label = "Most claimed guild", text = countedText(topOf(guildCounts)) },
			{ label = "PvP ground", text = countedText(topOf(zoneCounts)) },
			{ label = "Latest player", name = latest and latest.name, time = latest and latest.time,
				class = latest and latest.class },
			foughtRecord("Rival", rival),
			foughtRecord("Most beaten", beaten),
			foughtRecord("Toughest foe", foe),
		},
	}
end

function View.meCard(dex, friendsStore, me, now, view)
	view = View.meView(view)
	if view == "mobs" then
		return mobCard(dex)
	elseif view == "pvp" then
		return pvpCard(dex, friendsStore == false)
	end
	local db = dex.db
	local value = {}
	for _, line in ipairs(View.me(dex, friendsStore, me, now)) do
		value[line.label] = line.value
	end
	local tiles = {
		{ label = "Unique mobs", value = value["Unique mobs"] },
		{ label = "Players", value = value["Players"] },
		{ label = "Raids", value = value["Raids completed"] .. " / " .. #ns.Raids.completable() },
		{ label = "Mastery", value = value["Mastery stars"], color = "ACCENT", star = true },
		{ label = "Souls taken", value = value["Souls taken"] },
	}
	if friendsStore == false then
		tiles[6] = { label = "Zones", value = value["Zones visited"] }
	else
		tiles[6] = { label = "Among friends", value = value["Friends rank"] }
	end

	local nemesis, rarest, latest
	for name, mob in pairs(db.mobs) do
		latest = newerOf(latest, mob.name or name, mob)
		rarest = rarerOf(rarest, mob.name or name, mob, db.flat)
	end
	for _, entry in pairs(db.raids) do
		if entry.name then
			latest = newerOf(latest, entry.name, entry)
			rarest = rarerOf(rarest, entry.name, entry, db.flat)
		end
	end
	for key, player in pairs(db.players) do
		local name = player.name or key
		latest = newerOf(latest, name, player, player.class)
		local count = player.count or 0
		if not nemesis or count > nemesis.count or (count == nemesis.count and name < nemesis.name) then
			nemesis = { name = name, count = count, class = player.class }
		end
	end

	local records = {
		{ label = "Most claimed", text = value["Most claimed"] },
		{ label = "Nemesis", name = nemesis and nemesis.name, count = nemesis and nemesis.count,
			class = nemesis and nemesis.class },
		{ label = "Hunting ground", text = value["Top zone"] },
		{ label = "Rarest trophy", name = rarest and rarest.name, classification = rarest and rarest.classification },
		{ label = "Latest", name = latest and latest.name, time = latest and latest.time,
			class = latest and latest.class, classification = latest and latest.classification },
	}
	local best = db.best
	if type(best) == "table" and (best.count or 0) > 0 then
		records[#records + 1] = { label = "Best day", souls = best.count, time = best.time }
	else
		records[#records + 1] = { label = "Best day" }
	end
	if friendsStore ~= false then
		records[#records + 1] = { label = "Zones hunted", text = value["Zones visited"] }
	end
	if value["Unknown souls"] then
		records[#records + 1] = { label = "Unknown souls", text = value["Unknown souls"] }
	end
	return { tiles = tiles, records = records }
end

function View.header(dex, tab)
	local left = "SoulDex \194\183 " .. tab
	local pts = thousands(dex:score()) .. " pts"
	local sep = " \194\183 "
	local right
	if tab == "Mobs" then
		right = thousands(dex:uniqueMobs()) .. sep .. pts
	elseif tab == "Players" then
		right = thousands(dex:uniquePlayers()) .. sep .. pts
	elseif tab == "Raids" then
		local caught, total = 0, 0
		for _, raid in ipairs(ns.Raids.list()) do
			local c, t = dex:raidProgress(raid.instanceID)
			caught, total = caught + c, total + t
		end
		right = caught .. "/" .. total .. sep .. pts
	elseif tab == "Milestones" then
		local earned, total = 0, 0
		for _, item in ipairs(ns.Milestones.list(dex)) do
			total = total + 1
			if item.earned then
				earned = earned + 1
			end
		end
		right = earned .. "/" .. total .. sep .. pts
	else
		right = pts
	end
	return left, right
end

View.FIND_MIN = 2
View.FIND_LIMIT = 8

function View.find(dex, text)
	local lower = ns.Friends and ns.Friends.lower or string.lower
	local needle = type(text) == "string" and lower(text):match("^%s*(.-)%s*$") or ""
	if #needle < View.FIND_MIN then
		return {}
	end
	local db, out = dex.db, {}
	local function matches(name)
		return type(name) == "string" and lower(name):find(needle, 1, true) ~= nil
	end
	for key, mob in pairs(db.mobs) do
		local name = mob.name or key
		if matches(name) then
			local _, where, total = mostClaimed(mob)
			out[#out + 1] = { name = name, kind = "mob", count = total, where = where, value = key,
				classification = mob.classification }
		end
	end
	for key, entry in pairs(db.players) do
		if matches(entry.name) then
			out[#out + 1] = { name = entry.name, kind = "player", count = entry.count or 0, where = entry.class,
				value = key }
		end
	end
	for npcID, entry in pairs(db.raids) do
		if matches(entry.name) then
			local raid = ns.Raids.byInstance(entry.instanceID)
			out[#out + 1] = { name = entry.name, kind = "raid", count = entry.count or 0, where = raid and raid.name,
				value = npcID }
		end
	end
	table.sort(out, function(a, b)
		local aFirst, bFirst = lower(a.name):find(needle, 1, true) == 1, lower(b.name):find(needle, 1, true) == 1
		if aFirst ~= bFirst then
			return aFirst
		end
		if a.name ~= b.name then
			return a.name < b.name
		end
		return a.kind < b.kind
	end)
	return out
end

function View.findLines(dex, text, classNames)
	local needle = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
	if #needle < View.FIND_MIN then
		return { "Give at least " .. View.FIND_MIN .. " letters to search for." }
	end
	local found = View.find(dex, needle)
	if #found == 0 then
		return { "No soul matching \"" .. needle .. "\" in your dex." }
	end
	local lines = { #found .. (#found == 1 and " soul" or " souls") .. " matching \"" .. needle .. "\":" }
	for i = 1, math.min(#found, View.FIND_LIMIT) do
		local row = found[i]
		local where = row.where
		if row.kind == "player" then
			where = where and (classNames and classNames[where] or where) or "player"
		end
		local line = "  " .. row.name .. " " .. TIMES .. thousands(row.count)
		if where then
			line = line .. " \194\183 " .. where
		end
		lines[#lines + 1] = line
	end
	if #found > View.FIND_LIMIT then
		lines[#lines + 1] = "  ...and " .. (#found - View.FIND_LIMIT) .. " more. Narrow it down."
	end
	return lines
end
