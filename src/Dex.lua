local _, ns = ...

local Dex = {}
ns.Dex = Dex

local methods = {}
local meta = { __index = methods }

Dex.KIND = "#"

function Dex.mobKey(mobs, name, classification)
	local entry = mobs[name]
	if entry == nil or type(classification) ~= "string" or entry.classification == nil
		or entry.classification == classification then
		return name
	end
	return name .. Dex.KIND .. classification
end

function Dex.mobName(key, entry)
	return type(entry) == "table" and entry.name or key
end

local function text(v)
	return type(v) == "string" and v ~= "" and #v <= 48 and not v:find("[%c|]") and v or nil
end

local function whole(v)
	return type(v) == "number" and v >= 1 and v < 1000000000 and v == math.floor(v) and v or nil
end

local function stamp(v)
	return type(v) == "number" and v == v and v > 0 and v < math.huge and v or nil
end

local PLAYER_EXTRA = {
	sex = function(v)
		return (v == 2 or v == 3) and v or nil
	end,
	raceToken = text, faction = text, guildRank = text, honorLevel = whole, honorTitle = text, title = text,
}

local PLAYER_KEPT = { killRank = text, deaths = whole, died = stamp }

function Dex.new(db)
	for _, key in ipairs({ "mobs", "places", "players", "raids", "milestones", "unknown", "instances" }) do
		if type(db[key]) ~= "table" then
			db[key] = {}
		end
	end
	for _, key in ipairs({ "mobs", "players", "raids", "unknown" }) do
		for id, entry in pairs(db[key]) do
			if type(entry) ~= "table" then
				db[key][id] = nil
			elseif key == "mobs" or key == "players" then
				if type(entry.places) ~= "table" then
					entry.places = {}
				end
				for zone, place in pairs(entry.places) do
					if type(place) ~= "table" then
						entry.places[zone] = nil
					elseif type(place.count) ~= "number" then
						place.count = 0
					end
				end
				if key == "players" then
					if type(entry.count) ~= "number" then
						entry.count = 0
					end
					for _, fields in ipairs({ PLAYER_EXTRA, PLAYER_KEPT }) do
						for field, clean in pairs(fields) do
							entry[field] = clean(entry[field])
						end
					end
				end
			elseif type(entry.count) ~= "number" then
				entry.count = 0
			end
		end
	end
	for key, instanceID in pairs(db.instances) do
		ns.Raids.learn(key, instanceID)
	end
	local dex = setmetatable({ db = db }, meta)
	dex:unseal()
	return dex
end

local function mergeRaid(into, from)
	into.count = (into.count or 0) + (from.count or 0)
	if from.first and (not into.first or from.first < into.first) then
		into.first, into.myLevel = from.first, from.myLevel or into.myLevel
	end
	if from.last and (not into.last or from.last > into.last) then
		into.last = from.last
	end
	for _, field in ipairs({ "classification", "creatureType", "family" }) do
		into[field] = into[field] or from[field]
	end
	for _, field in ipairs({ "minLevel", "maxLevel" }) do
		if from[field] then
			local pick = field == "minLevel" and math.min or math.max
			into[field] = into[field] and pick(into[field], from[field]) or from[field]
		end
	end
	into.points = math.max(into.points or 0, from.points or 0)
end

local function sealedKey(raid, name)
	return raid.key .. ":" .. name
end

function methods:raidSlot(raid, npcID, name)
	if not raid.tbd then
		return npcID
	end
	local raids = self.db.raids
	local key = sealedKey(raid, name)
	if npcID then
		local sealed = raids[key]
		if sealed then
			if raids[npcID] then
				mergeRaid(raids[npcID], sealed)
			else
				raids[npcID] = sealed
			end
			raids[key] = nil
			self:changed()
		end
		return npcID
	end
	for id, entry in pairs(raids) do
		if type(id) == "number" and entry.instanceID == raid.instanceID and entry.name == name then
			return id
		end
	end
	return key
end

function methods:unseal()
	local raids = self.db.raids
	local moves = {}
	for key, entry in pairs(raids) do
		if type(key) == "string" then
			local raid = ns.Raids.byInstance(entry.instanceID)
			local npcID = raid and not raid.tbd and ns.Raids.idByName(entry.instanceID, entry.name)
			if npcID then
				moves[#moves + 1] = { key = key, npcID = npcID }
			end
		end
	end
	for _, move in ipairs(moves) do
		local entry = raids[move.key]
		local _, known = ns.Raids.find(entry.instanceID, move.npcID)
		entry.points = math.max(entry.points or 0, ns.Points.forMob(entry.classification, known.boss == true))
		entry.known = true
		if raids[move.npcID] then
			mergeRaid(raids[move.npcID], entry)
		else
			raids[move.npcID] = entry
		end
		raids[move.key] = nil
	end
	if #moves > 0 then
		self:changed()
	end
	return #moves
end

local function notePlace(db, ctx)
	if ctx.zone and not db.places[ctx.zone] then
		db.places[ctx.zone] = { group = ctx.group }
	end
end

local function noteDay(db, ctx)
	local now, day = ctx.time, ctx.day
	if type(now) ~= "number" or type(day) ~= "number" then
		return
	end
	local today = db.today
	if type(today) == "table" and type(today.day) == "number" and day < today.day then
		return
	end
	if type(today) ~= "table" or today.day ~= day or type(today.count) ~= "number" then
		today = { day = day, count = 0, time = now }
		db.today = today
	end
	today.count = today.count + 1
	local best = db.best
	if type(best) ~= "table" or today.count > (best.count or 0) then
		db.best = { day = day, count = today.count, time = today.time }
	end
end

local function noteLevel(entry, level)
	if level then
		if not entry.minLevel or level < entry.minLevel then
			entry.minLevel = level
		end
		if not entry.maxLevel or level > entry.maxLevel then
			entry.maxLevel = level
		end
	end
end

local function current(self)
	local cache = self.cache
	local raids = ns.Raids.rev or 0
	local dungeons = ns.Dungeons and ns.Dungeons.rev or 0
	if not cache or cache.raids ~= raids or cache.dungeons ~= dungeons then
		cache = { raids = raids, dungeons = dungeons, progress = {} }
		self.cache = cache
	end
	return cache
end

function methods:changed()
	self.cache = nil
end

local function adjust(self, entry, isPlayer, worthBefore, starsBefore, keep)
	local cache = self.cache
	if not cache or cache ~= current(self) then
		return
	end
	if cache.score ~= nil then
		cache.score = cache.score + self:worth(entry, isPlayer) - worthBefore
	end
	local stars = isPlayer and "playerStars" or "mobStars"
	if cache[stars] ~= nil then
		cache[stars] = cache[stars] + (self:stars(entry) or 0) - starsBefore
	end
	for _, field in ipairs({ "mobs", "players", "dungeonRows" }) do
		if not keep[field] then
			cache[field] = nil
		end
	end
end

function methods:recordMob(info, ctx)
	local db = self.db
	notePlace(db, ctx)
	noteDay(db, ctx)
	local key = Dex.mobKey(db.mobs, info.name, info.classification)
	local entry = db.mobs[key]
	local isNew = entry == nil
	local points, stars = 0, nil
	local dungeonBoss = ns.Dungeons ~= nil and ns.Dungeons.bossIn(ctx.zone, info.name) or false
	local before = entry and ns.Points.count(entry) or 0
	local worthBefore = entry and self:worth(entry) or 0
	local starsBefore = entry and self:stars(entry) or 0
	local prevLast = entry and entry.last
	if isNew then
		points = ns.Points.forMob(info.classification, false, dungeonBoss)
		entry = {
			name = info.name,
			minLevel = info.level,
			maxLevel = info.level,
			classification = info.classification,
			creatureType = info.creatureType,
			family = info.family,
			points = points,
			first = ctx.time,
			places = {},
		}
		db.mobs[key] = entry
	end
	if not isNew then
		for _, field in ipairs({ "classification", "creatureType", "family" }) do
			if entry[field] == nil and type(info[field]) == "string" then
				local worth, had = self:worth(entry), entry.points
				entry[field] = info[field]
				if field == "classification" then
					entry.points = math.max(entry.points or 0, ns.Points.forMob(info.classification, false, dungeonBoss))
					if self:worth(entry) < worth then
						entry.classification, entry.points = nil, had
					end
				end
			end
		end
	end
	entry.last = ctx.time
	noteLevel(entry, info.level)
	local place = entry.places[ctx.zone]
	local newPlace = place == nil
	if newPlace then
		place = { count = 0, first = ctx.time, myLevel = ctx.myLevel, x = ctx.x, y = ctx.y }
		entry.places[ctx.zone] = place
	end
	place.count = place.count + 1
	place.last = ctx.time
	if not isNew then
		points, stars = ns.Points.again(entry, before, prevLast, ctx.time)
	end
	adjust(self, entry, false, worthBefore, starsBefore, {
		mobs = not isNew, players = true, dungeonRows = not (isNew or newPlace or dungeonBoss),
	})
	return {
		isNew = isNew, points = points, total = self:uniqueSouls(), kind = "mob",
		stars = stars, count = before + 1, gained = self:worth(entry) - worthBefore,
		dungeonBoss = dungeonBoss or nil, key = key, newKind = (isNew and key ~= info.name) or nil,
	}
end

function methods:recordPlayer(info, ctx)
	local db = self.db
	notePlace(db, ctx)
	noteDay(db, ctx)
	local key = info.name .. "-" .. (info.realm or "")
	local entry = db.players[key]
	local isNew = entry == nil
	local points, stars = 0, nil
	local prevLast = entry and entry.last
	local worthBefore = entry and self:worth(entry, true) or 0
	local starsBefore = entry and self:stars(entry) or 0
	if isNew then
		points = ns.Points.PLAYER
		entry = {
			name = info.name,
			realm = info.realm,
			firstLevel = info.level,
			count = 0,
			first = ctx.time,
			points = points,
			places = {},
		}
		db.players[key] = entry
	end
	entry.class = info.class or entry.class
	entry.race = info.race or entry.race
	if info.guild and info.guild ~= entry.guild then
		entry.guildRank = nil
	end
	entry.guild = info.guild or entry.guild
	if info.honorLevel and info.honorLevel ~= entry.honorLevel then
		entry.honorTitle = nil
	end
	for field, clean in pairs(PLAYER_EXTRA) do
		local v = clean(info[field])
		if v ~= nil then
			entry[field] = v
		end
	end
	entry.lastLevel = info.level or entry.lastLevel
	entry.count = entry.count + 1
	entry.last = ctx.time
	local place = entry.places[ctx.zone]
	if not place then
		place = { count = 0, x = ctx.x, y = ctx.y }
		entry.places[ctx.zone] = place
	end
	place.count = place.count + 1
	if not isNew then
		points, stars = ns.Points.again(entry, entry.count - 1, prevLast, ctx.time, true)
	end
	adjust(self, entry, true, worthBefore, starsBefore, { mobs = true, players = not isNew, dungeonRows = true })
	return {
		isNew = isNew, points = points, total = self:uniqueSouls(), kind = "player", stars = stars, count = entry.count,
	}
end

function methods:raidFor(instanceID, instanceName)
	local raid = ns.Raids.byInstance(instanceID)
	if raid then
		return raid
	end
	raid = ns.Raids.byName(instanceName)
	if raid and ns.Raids.learn(raid.key, instanceID) then
		self.db.instances[raid.key] = instanceID
		return raid
	end
	return nil
end

function methods:recordRaid(info, ctx, instanceID, npcID)
	local db = self.db
	noteDay(db, ctx)
	local _, known = ns.Raids.find(instanceID, npcID)
	local entry = db.raids[npcID]
	local isNew = entry == nil
	local points, stars = 0, nil
	local before
	local prevLast = entry and entry.last
	if isNew then
		before = self:uniqueSouls()
		points = ns.Points.forMob(info.classification, known ~= nil and known.boss == true)
		entry = {
			name = info.name,
			instanceID = instanceID,
			count = 0,
			first = ctx.time,
			myLevel = ctx.myLevel,
			points = points,
			known = known ~= nil,
		}
		db.raids[npcID] = entry
	end
	entry.classification = entry.classification or info.classification
	entry.creatureType = entry.creatureType or info.creatureType
	entry.family = entry.family or info.family
	noteLevel(entry, info.level)
	entry.count = entry.count + 1
	entry.last = ctx.time
	if not isNew then
		points, stars = ns.Points.again(entry, entry.count - 1, prevLast, ctx.time)
	end
	self:changed()
	local total = self:uniqueSouls()
	if total == before then
		total = nil
	end
	return { isNew = isNew, points = points, total = total, kind = "raid", stars = stars, count = entry.count }
end

function methods:recordUnknown(ctx)
	local db = self.db
	notePlace(db, ctx)
	noteDay(db, ctx)
	local entry = db.unknown[ctx.zone]
	if not entry then
		entry = { count = 0, first = ctx.time, group = ctx.group }
		db.unknown[ctx.zone] = entry
	end
	entry.count = entry.count + 1
	entry.last = ctx.time
	return { isNew = false, points = 0, kind = "unknown" }
end

function methods:mobCaught(name, npcID, classification)
	local db = self.db
	local raid = npcID and db.raids[npcID]
	if raid then
		return raid.count
	end
	if type(name) ~= "string" then
		return nil
	end
	if type(classification) == "string" then
		local entry = db.mobs[Dex.mobKey(db.mobs, name, classification)]
		if entry and (entry.classification == nil or entry.classification == classification) then
			return ns.Points.count(entry)
		end
	else
		local total
		for key, entry in pairs(db.mobs) do
			if Dex.mobName(key, entry) == name then
				total = (total or 0) + ns.Points.count(entry)
			end
		end
		if total then
			return total
		end
	end
	for _, r in pairs(db.raids) do
		if r.name == name then
			return r.count
		end
	end
	return nil
end

function methods:playerCaught(name, realm)
	if type(name) ~= "string" then
		return nil
	end
	local entry = self.db.players[name .. "-" .. (realm or "")]
	return entry and entry.count or nil
end

function methods:uniqueMobs()
	local cache = current(self)
	if cache.mobs == nil then
		local mobs, kinds, n = self.db.mobs, {}, 0
		for key, entry in pairs(mobs) do
			local name = Dex.mobName(key, entry)
			if name ~= key then
				kinds[name] = true
			end
			n = n + 1
		end
		local counted = {}
		for _, entry in pairs(self.db.raids) do
			local name = entry.name
			local bare = name and mobs[name]
			if name and not (bare and Dex.mobName(name, bare) == name) and not kinds[name] and not counted[name] then
				counted[name] = true
				n = n + 1
			end
		end
		cache.mobs = n
	end
	return cache.mobs
end

function methods:uniquePlayers()
	local cache = current(self)
	if cache.players == nil then
		local n = 0
		for _ in pairs(self.db.players) do
			n = n + 1
		end
		cache.players = n
	end
	return cache.players
end

function methods:uniqueSouls()
	return self:uniqueMobs() + self:uniquePlayers()
end

function methods:worth(entry, isPlayer)
	if self.db.flat then
		return entry.points or 0
	elseif isPlayer then
		return ns.Points.playerWorth(entry)
	end
	return ns.Points.mobWorth(entry)
end

function methods:score()
	local cache = current(self)
	if cache.score == nil then
		local db = self.db
		local total = 0
		for _, entry in pairs(db.mobs) do
			total = total + self:worth(entry)
		end
		for _, entry in pairs(db.raids) do
			total = total + self:worth(entry)
		end
		for _, entry in pairs(db.players) do
			total = total + self:worth(entry, true)
		end
		cache.score = total
	end
	return cache.score
end

function methods.stars(_, entry)
	local count = ns.Points.count(entry)
	local from, to = ns.Points.starSpan(count)
	return ns.Points.stars(count), count, from, to
end

function methods:takeRescoreNotice()
	local db = self.db
	local holds = next(db.mobs) ~= nil or next(db.raids) ~= nil or next(db.players) ~= nil
	local due = holds and db.scoring ~= ns.Points.SCORING
	db.scoring = ns.Points.SCORING
	return due
end

local function starsIn(self, collection)
	local n = 0
	for _, entry in pairs(collection) do
		n = n + (self:stars(entry) or 0)
	end
	return n
end

function methods:masteryStars(kind)
	local cache = current(self)
	if cache.mobStars == nil then
		cache.mobStars = starsIn(self, self.db.mobs) + starsIn(self, self.db.raids)
		cache.playerStars = starsIn(self, self.db.players)
	end
	if kind == "mobs" then
		return cache.mobStars
	end
	return cache.mobStars + cache.playerStars
end

function methods:raidProgress(instanceID)
	local raid = ns.Raids.byInstance(instanceID)
	if not raid then
		return 0, 0
	end
	local cache = current(self)
	local caught = cache.progress[instanceID]
	if caught == nil then
		caught = 0
		for _, mob in ipairs(raid.mobs) do
			local entry = self.db.raids[mob.id]
			if entry and entry.instanceID == instanceID then
				caught = caught + 1
			end
		end
		cache.progress[instanceID] = caught
	end
	return caught, #raid.mobs
end

function methods:raidsCompleted()
	local cache = current(self)
	if cache.raidsDone == nil then
		local n = 0
		for _, raid in ipairs(ns.Raids.list()) do
			local caught, total = self:raidProgress(raid.instanceID)
			if total > 0 and caught == total then
				n = n + 1
			end
		end
		cache.raidsDone = n
	end
	return cache.raidsDone
end

function methods:dungeonProgress()
	local cache = current(self)
	if cache.dungeonRows == nil then
		cache.dungeonRows = ns.Dungeons and ns.Dungeons.progress(self.db.mobs) or {}
	end
	return cache.dungeonRows
end
