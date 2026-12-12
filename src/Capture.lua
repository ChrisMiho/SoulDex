local addonName, ns = ...

local Capture = {}
ns.Capture = Capture

ns.onLoaded = ns.onLoaded or {}
ns.onCatch = ns.onCatch or {}
ns.onBounty = ns.onBounty or {}

local SHARD_ITEM_ID = ns.Shards.ITEM_ID
local DRAIN_SOUL_ID = 1120
local SHADOWBURN_ID = 17877
local FALLBACK_SOUND = 8959
local DEFAULT_LAST_BAG = 4
local SENT_TTL = 30
local SENT_CHECK = 1
local BASELINE_DELAY = 1
local CONTINENT_MAP_TYPE = 2
local CONTINENT_NAMES = { [1414] = "Kalimdor", [1415] = "Eastern Kingdoms" }
local UNKNOWN_SOUL = "Unknown soul"

local DRAIN_SOUL_IDS = { [1120] = true, [8288] = true, [8289] = true, [11675] = true }
local SHADOWBURN_IDS = {
	[17877] = true, [18867] = true, [18868] = true, [18869] = true, [18870] = true, [18871] = true,
}

Capture.UNKNOWN_SOUL = UNKNOWN_SOUL

function Capture.readable(v)
	return not (issecretvalue and issecretvalue(v))
end
local readable = Capture.readable

function Capture.plainString(v)
	return readable(v) and type(v) == "string" and v ~= ""
end
local plainString = Capture.plainString

function Capture.plainNumber(v)
	return readable(v) and type(v) == "number"
end
local plainNumber = Capture.plainNumber

function Capture.readableTable(v)
	return readable(v) and type(v) == "table" and (not canaccesstable or canaccesstable(v))
end
local readableTable = Capture.readableTable

local function unpackOk(ok, ...)
	if ok then
		return ...
	end
end

function Capture.call(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	return unpackOk(pcall(fn, ...))
end
local call = Capture.call

local function log(cat, msg, fields)
	if ns.log then
		ns.log(cat, msg, fields)
	end
end

local function logOn()
	return ns.logOn ~= nil and ns.logOn() == true
end

local function shortGuid(guid)
	return ns.Log and ns.Log.shortGuid(guid) or guid
end

local function who(info)
	if type(info) ~= "table" then
		return info
	end
	local guid = type(info.guid) == "string" and info.guid or nil
	return {
		name = info.name,
		unknown = info.unknown,
		guid = guid and shortGuid(guid),
		npc = guid and Capture.npcIdFromGuid(guid),
		player = info.isPlayer,
		level = info.level,
		class = info.classification,
		pend = type(info.pend) == "table" and info.pend.token or nil,
		pendState = type(info.pend) == "table" and info.pend.state or nil,
		epoch = info.epoch,
	}
end

local function str(v)
	return plainString(v) and v or nil
end

local function num(v)
	return plainNumber(v) and v or nil
end

function Capture.npcIdFromGuid(guid)
	if type(guid) ~= "string" then
		return nil
	end
	local parts = {}
	for part in guid:gmatch("[^-]+") do
		parts[#parts + 1] = part
	end
	if parts[1] ~= "Creature" and parts[1] ~= "Vehicle" then
		return nil
	end
	return tonumber(parts[6])
end

function Capture.openWorld()
	local inside, kind = call(IsInInstance)
	return readable(inside) and not inside and plainString(kind) and kind == "none"
end

function Capture.otherFaction(unit)
	local mine = call(UnitFactionGroup, "player")
	local theirs = call(UnitFactionGroup, unit)
	return plainString(mine) and plainString(theirs) and mine ~= theirs
end

function Capture.isPlayerGuid(guid)
	return type(guid) == "string" and guid:sub(1, 7) == "Player-"
end

function Capture.continentOf(mapID, getInfo)
	local id, steps = mapID, 0
	while id and id ~= 0 and steps < 20 do
		local info = getInfo(id)
		if not info then
			return nil
		end
		if info.mapType == CONTINENT_MAP_TYPE then
			return CONTINENT_NAMES[id] or info.name
		end
		id = info.parentMapID
		steps = steps + 1
	end
	return nil
end

function Capture.groupFor(instanceType, continent)
	if instanceType == "party" then
		return "Dungeons"
	end
	return continent or "Other"
end

function Capture.spellKind(spellID, nameOf, names)
	if DRAIN_SOUL_IDS[spellID] then
		return "drainsoul"
	end
	if SHADOWBURN_IDS[spellID] then
		return "shadowburn"
	end
	local name = nameOf and nameOf(spellID)
	if name == nil then
		return nil
	end
	if names.drainsoul and name == names.drainsoul then
		return "drainsoul"
	end
	if names.shadowburn and name == names.shadowburn then
		return "shadowburn"
	end
	return nil
end

local NORMAL_COLOR = "ffffff"

function Capture.colorFor(info, classColors)
	if info.class then
		return ns.Rarity.classHex(info.class, classColors) or NORMAL_COLOR
	end
	return ns.Rarity.color(info.classification) or NORMAL_COLOR
end

function Capture.recordCatch(dex, cand, ctx, instanceType, instanceID)
	local info = cand.info
	if not info or not info.name or info.unknown then
		return nil
	end
	if info.isPlayer or Capture.isPlayerGuid(cand.guid) then
		return dex:recordPlayer(info, ctx), "player"
	end
	if instanceType == "raid" then
		local npcID = Capture.npcIdFromGuid(cand.guid)
		local raid = instanceID and dex:raidFor(instanceID, ctx.instanceName)
		if raid and not npcID then
			npcID = ns.Raids.idByName(instanceID, info.name)
		end
		if raid and (npcID or raid.tbd) then
			return dex:recordRaid(info, ctx, instanceID, dex:raidSlot(raid, npcID, info.name)), "raid"
		end
	end
	local result = dex:recordMob(info, ctx)
	if result and result.newKind then
		log("rec", "known name, new kind: its own soul", {
			name = info.name, classification = info.classification, key = result.key,
		})
	end
	return result, "mob"
end

function Capture.protect(handler, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok and handler then
		handler(err)
	end
	return ok
end

function Capture.runHooks(hooks, handler, ...)
	for _, fn in ipairs(hooks) do
		Capture.protect(handler, fn, ...)
	end
end

local function errorHandler()
	local handler = call(geterrorhandler)
	if type(handler) ~= "function" then
		handler = function() end
	end
	return function(err)
		log("err", "error", { err = err })
		return handler(err)
	end
end

function Capture.isUnknownName(name)
	return not plainString(name) or (UNKNOWN ~= nil and name == UNKNOWN)
		or (UNKNOWNOBJECT ~= nil and name == UNKNOWNOBJECT)
end
local isUnknownName = Capture.isUnknownName

function Capture.chatFilterAdder()
	local fn = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
	return type(fn) == "function" and fn or nil
end

local function isPlayerOf(unit, guid)
	local isPlayer = call(UnitIsPlayer, unit)
	if readable(isPlayer) and isPlayer ~= nil then
		return isPlayer and true or false
	end
	if guid then
		return Capture.isPlayerGuid(guid)
	end
	return nil
end

function Capture.readDetails(unit)
	local d = {
		level = num(call(UnitLevel, unit)),
		classification = str(call(UnitClassification, unit)),
		creatureType = str(call(UnitCreatureType, unit)),
		family = str(call(UnitCreatureFamily, unit)),
		isPlayer = isPlayerOf(unit, str(call(UnitGUID, unit))),
	}
	if d.level and d.level < 1 then
		d.level = nil
	end
	return d
end

function Capture.readUnit(unit, sentName)
	local guid = str(call(UnitGUID, unit))
	local isPlayer = isPlayerOf(unit, guid)
	local name, realm = call(UnitName, unit)
	if isUnknownName(name) or (sentName ~= nil and not readable(sentName)) then
		return { unknown = true, isPlayer = isPlayer, guid = guid }
	end
	if plainString(sentName) then
		local dashed = plainString(realm) and (name .. "-" .. realm) or name
		local spaced = plainString(realm) and (name .. " " .. realm) or name
		if sentName ~= name and sentName ~= dashed and sentName ~= spaced then
			return { unknown = true, isPlayer = isPlayer, guid = guid }
		end
	end
	local details = Capture.readDetails(unit)
	local info = {
		name = name,
		guid = guid,
		isPlayer = isPlayer,
		level = details.level,
		classification = details.classification,
		creatureType = details.creatureType,
		family = details.family,
	}
	if isPlayer then
		info.name = ns.Friends.fullName(name, str(realm)) or name
		info.realm = str(call(GetRealmName))
		local guild, guildRank = call(GetGuildInfo, unit)
		info.guild = str(guild)
		local _, classToken = call(UnitClass, unit)
		info.class = str(classToken)
		local race, raceToken = call(UnitRace, unit)
		info.race = str(race)
		if ns.Foes then
			Capture.readFoe(unit, info, name, info.guild and guildRank, raceToken)
		end
	end
	return info
end

function Capture.readFoe(unit, info, firstName, guildRank, raceToken)
	local Foes = ns.Foes
	info.guildRank = Foes.text(str(guildRank))
	info.raceToken = Foes.text(str(raceToken))
	info.sex = Foes.sex(num(call(UnitSex, unit)))
	info.faction = Foes.text(str(call(UnitFactionGroup, unit)))
	info.honorLevel = Foes.whole(num(call(UnitHonorLevel, unit)), 999)
	local key, female = Foes.rankKeys(info.honorLevel, info.faction, info.sex)
	if key then
		info.honorTitle = Foes.text(str(female and _G[female])) or Foes.text(str(_G[key]))
	end
	info.title = Foes.title(str(call(UnitPVPName, unit)), info.name, firstName)
	Foes.seen:note(info.guid, info.name, info.realm, info.class)
end

local function mapInfo(id)
	local info = C_Map and call(C_Map.GetMapInfo, id)
	if not readableTable(info) then
		return nil
	end
	return { mapType = num(info.mapType), parentMapID = num(info.parentMapID), name = str(info.name) }
end

function Capture.buildContext()
	local instanceName, instanceType, _, _, _, _, _, instanceID = call(GetInstanceInfo)
	instanceType, instanceID = str(instanceType), num(instanceID)
	local mapID = C_Map and num(call(C_Map.GetBestMapForUnit, "player"))
	local continent = mapID and Capture.continentOf(mapID, mapInfo)
	local zone = str(call(GetRealZoneText)) or str(call(GetZoneText)) or "Unknown"
	local now = time()
	local ctx = {
		time = now,
		day = tonumber(str(call(date, "%Y%j", now))),
		myLevel = num(call(UnitLevel, "player")),
		zone = zone,
		group = Capture.groupFor(instanceType, continent),
		instanceName = str(instanceName),
		instanceType = instanceType,
		instanceID = instanceID,
	}
	if instanceType == "raid" then
		ctx.group = "Raids"
	end
	if instanceType == "none" and mapID then
		local pos = call(C_Map.GetPlayerMapPosition, mapID, "player")
		if readableTable(pos) then
			local x, y = call(pos.GetXY, pos)
			if plainNumber(x) and plainNumber(y) and (x ~= 0 or y ~= 0) then
				ctx.x, ctx.y = x * 100, y * 100
			end
		end
	end
	return ctx, instanceType, instanceID
end

function Capture.itemGuid(bag, slot)
	if not (C_Item and ItemLocation) then
		return nil
	end
	local location = call(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
	if not location then
		return nil
	end
	return str(call(C_Item.GetItemGUID, location))
end

local function lastBag()
	return num(NUM_TOTAL_EQUIPPED_BAG_SLOTS) or num(NUM_BAG_SLOTS) or DEFAULT_LAST_BAG
end

local function shardsIn(bags)
	local guids, unreadable, total = {}, 0, 0
	for _, bag in ipairs(bags) do
		local slots = num(call(C_Container.GetContainerNumSlots, bag)) or 0
		total = total + slots
		for slot = 1, slots do
			local itemID = call(C_Container.GetContainerItemID, bag, slot)
			if not readable(itemID) then
				unreadable = unreadable + 1
			elseif plainNumber(itemID) and itemID == SHARD_ITEM_ID then
				local guid = Capture.itemGuid(bag, slot)
				if guid then
					guids[#guids + 1] = guid
				else
					unreadable = unreadable + 1
				end
			end
		end
	end
	return guids, unreadable, total
end

function Capture.shardGuids()
	local bags = {}
	for bag = 0, lastBag() do
		bags[#bags + 1] = bag
	end
	local guids, unreadable = shardsIn(bags)
	return guids, unreadable
end

local CLASSIC_BANK_BAGS = 7

function Capture.bankBags()
	local last = lastBag()
	local seen, bags = {}, {}
	local function add(bag)
		if plainNumber(bag) and (bag < 0 or bag > last) and not seen[bag] then
			seen[bag] = true
			bags[#bags + 1] = bag
		end
	end
	local index = Enum and Enum.BagIndex
	if readableTable(index) then
		for key, bag in pairs(index) do
			if plainString(key) then
				local lower = key:lower()
				if lower:find("bank", 1, true) and not lower:find("account", 1, true) then
					add(bag)
				end
			end
		end
	end
	if #bags == 0 then
		add(-1)
		for bag = last + 1, last + CLASSIC_BANK_BAGS do
			add(bag)
		end
	end
	table.sort(bags)
	return bags
end

function Capture.bankShardGuids()
	return shardsIn(Capture.bankBags())
end

local function cursorBusy()
	if type(GetCursorInfo) ~= "function" then
		return false
	end
	local ok, what = pcall(GetCursorInfo)
	if not ok then
		return false
	end
	return not readable(what) or what ~= nil
end

local QUEUE_MAX = 10
local QUEUE_TTL = 3600

local function yes(fn, secretIs)
	local v = call(fn)
	if not readable(v) then
		return secretIs
	end
	return v == true
end

local function chatLocked()
	return yes(C_ChatInfo and C_ChatInfo.InChatMessagingLockdown, true) or yes(IsEncounterInProgress, true)
end

Capture.chatLocked = chatLocked

local function flag(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, v = pcall(fn, ...)
	if not ok or not readable(v) then
		return nil
	end
	return v and true or false
end

local function otherThanTarget(unit)
	local exists = flag(UnitExists, unit)
	if not exists then
		return exists
	end
	local same = flag(UnitIsUnit, unit, "target")
	if same == nil then
		return nil
	end
	return not same
end

local function whisperLocked()
	return yes(C_ChatInfo and C_ChatInfo.InChatMessagingLockdown, true)
end

function Capture.askState()
	local name = call(UnitName, "target")
	return {
		nameHidden = not readable(name),
		hasTarget = flag(UnitExists, "target"),
		mouseoverOther = otherThanTarget("mouseover"),
		focusOther = otherThanTarget("focus"),
		chatLocked = whisperLocked(),
		afk = flag(UnitIsAFK, "player"),
		dnd = flag(UnitIsDND, "player"),
	}
end

local function ownName()
	return str(call(GetUnitName, "player", true))
end

local function isOwnName(name)
	local me = ownName()
	if not me or not plainString(name) then
		return false
	end
	return name == me or name:match("^(.*)%-[^%-]*$") == me
end

local function whisperSelf(text)
	local me = ownName()
	local fn = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
	if not me or type(fn) ~= "function" then
		return false
	end
	local hasLast = type(ChatEdit_GetLastTellTarget) == "function"
	local lastTarget, lastType
	if hasLast then
		lastTarget, lastType = call(ChatEdit_GetLastTellTarget)
	end
	local ok = pcall(fn, text, "WHISPER", nil, me)
	if hasLast then
		local nowTarget = call(ChatEdit_GetLastTellTarget)
		if not readable(nowTarget) or not readable(lastTarget) or nowTarget ~= lastTarget then
			call(ChatEdit_SetLastTellTarget, lastTarget, lastType)
		end
	end
	return ok, hasLast and { lastTarget, lastType } or nil
end

local function restoreTell(saved)
	if not saved or type(ChatEdit_GetLastTellTarget) ~= "function" then
		return
	end
	if isOwnName((call(ChatEdit_GetLastTellTarget))) then
		call(ChatEdit_SetLastTellTarget, saved[1], saved[2])
	end
end

local function ownLine(sender, guid)
	local myGuid = str(call(UnitGUID, "player"))
	if myGuid and plainString(guid) and guid == myGuid then
		return true
	end
	return isOwnName(sender)
end

local function ownMarkerLine(msg, sender, guid)
	if not plainString(msg) or not ns.Whisper.isMarker(msg) then
		return false
	end
	return ownLine(sender, guid)
end

local function ownFlaggedLine(sender, guid, lineID)
	if not plainNumber(lineID) or not C_ChatInfo then
		return false
	end
	local censored = call(C_ChatInfo.IsChatLineCensored, lineID)
	if not readable(censored) or censored ~= true then
		return false
	end
	return ownLine(sender, guid)
end

local function send(text)
	local fn = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
	return type(fn) == "function" and (pcall(fn, text, "GUILD"))
end

local function liveQueue(db, now)
	local kept = {}
	if type(db.announceQueue) == "table" then
		for _, item in ipairs(db.announceQueue) do
			if type(item) == "table" and type(item.text) == "string" and type(item.at) == "number"
				and now - item.at <= QUEUE_TTL then
				kept[#kept + 1] = item
			end
		end
	end
	return kept
end

function Capture.flushAnnouncements(db)
	local queue = liveQueue(db, time())
	if not db.settings.announce then
		queue = {}
	elseif #queue > 0 and not chatLocked() and yes(IsInGuild, false) then
		local failed = {}
		for _, item in ipairs(queue) do
			if not send(item.text) then
				failed[#failed + 1] = item
			end
		end
		queue = failed
	end
	db.announceQueue = queue
end

local function announce(db, text)
	local queue = liveQueue(db, time())
	queue[#queue + 1] = { text = text, at = time() }
	while #queue > QUEUE_MAX do
		table.remove(queue, 1)
	end
	db.announceQueue = queue
	Capture.flushAnnouncements(db)
end

local function milestones(db, dex)
	local settings = db.settings
	for _, m in ipairs(ns.Milestones.check(dex, time())) do
		Capture.protect(errorHandler(), function()
			local label = ns.Milestones.label(m)
			ns.Print("Milestone earned: " .. label)
			if m.announce and settings.announce then
				announce(db, ns.Flavour.announce(m.group, m.title, m.news or m.text))
			end
		end)
	end
end

local function catchSound()
	return SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST or FALLBACK_SOUND
end

local LEVEL_UP_SOUND = 888

function Capture.soundFor(result, rank)
	if rank then
		return SOUNDKIT and SOUNDKIT.LEVEL_UP or LEVEL_UP_SOUND
	end
	if result.kind ~= "player" and result.isNew and (result.points or 0) >= ns.Points.BOSS then
		return SOUNDKIT and SOUNDKIT.UI_LEGENDARY_LOOT_TOAST or catchSound()
	end
	return catchSound()
end

function Capture.preloadSound(db)
	if not db.settings.sound or type(StopSound) ~= "function" then
		return
	end
	local willPlay, handle = call(PlaySound, catchSound())
	if readable(willPlay) and willPlay and plainNumber(handle) then
		call(StopSound, handle)
	end
end

function Capture.prepareFor(db, key)
	if key == "popup" and db.settings.popup and ns.Toast then
		ns.Toast.prepare()
	elseif key == "sound" then
		Capture.preloadSound(db)
	end
end

local function rankGained(dex, result)
	local change = result.gained
	if type(change) ~= "number" then
		change = result.points
	end
	if not ns.Ranks or type(change) ~= "number" or change <= 0 then
		return nil
	end
	local score = dex:score()
	return ns.Ranks.gained(score - change, score)
end

local function rankUp(db, rank)
	local place = " (rank " .. rank.index .. " of " .. rank.count .. ")."
	ns.Print("Rank up: you are now |cff9dff3a" .. rank.name .. "|r" .. place)
	if db.settings.announce and rank.index >= ns.Ranks.ANNOUNCE_FROM then
		announce(db, ns.Flavour.announce("Rank", "Rank " .. rank.index .. " of " .. rank.count, rank.name))
	end
end

local BOUNTY_SOUND, BOUNTY_PAID_SOUND = 8459, 878

function Capture.bountySound(role)
	if role == "poster" or role == "witness" then
		return SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE or BOUNTY_PAID_SOUND
	end
	return SOUNDKIT and SOUNDKIT.PVP_THROUGH_QUEUE or BOUNTY_SOUND
end

local function bountyColor(db, bounty, entry)
	if type(entry) == "table" and entry.color then
		return entry.color
	end
	local class = bounty.class
	if not class and ns.BlackBook and ns.BlackBook.dexEntry then
		local known = ns.BlackBook.dexEntry(db, bounty.target)
		class = type(known) == "table" and known.class or nil
	end
	return ns.Rarity.classHex(class, RAID_CLASS_COLORS)
end

local function showBounty(db, dex, role, bounties, result, entry, rank)
	local first = bounties[1]
	local index = dex and ns.Ranks.of(dex:score()).index or 1
	ns.Toast.showBounty({
		role = role, bounties = bounties, me = role == "claimer" and first.claimedBy or nil, result = result,
		color = bountyColor(db, first, entry),
	}, ns.Ranks.emblem(index), index)
	if rank then
		ns.Toast.showRank(rank)
	end
	if logOn() and ns.Toast.state then
		log("pop", "bounty popup shown", ns.Toast.state())
	end
end

local function bountyPopup(db, dex, role, bounties, result, entry, rank, quiet)
	local settings = type(db) == "table" and db.settings
	if type(settings) ~= "table" or type(bounties[1]) ~= "table" then
		return
	end
	log("pop", "bounty popup asked for", {
		on = settings.popup, toast = ns.Toast ~= nil, role = role, target = bounties[1].target, bounties = #bounties,
		isNew = result and result.isNew, rank = rank and rank.name,
	})
	if settings.popup and ns.Toast and ns.Toast.showBounty then
		Capture.protect(errorHandler(), showBounty, db, dex, role, bounties, result, entry, rank)
	end
	if settings.sound and not quiet then
		pcall(PlaySound, Capture.bountySound(role))
		if rank then
			pcall(PlaySound, Capture.soundFor(result, rank))
		end
	end
end

local claiming, loose
local SHOWN_GAP = 10
local shownFor = {}

local function recentPopup(target)
	local clock = GetTime()
	for name, at in pairs(shownFor) do
		if clock - at > SHOWN_GAP then
			shownFor[name] = nil
		end
	end
	return shownFor[target] ~= nil
end

local function mark(target)
	if plainString(target) then
		shownFor[target] = GetTime()
	end
end

function Capture.onBounty(bounty, role, wanted)
	if type(bounty) ~= "table" then
		return
	end
	if role == "witness" then
		if wanted == true and plainString(bounty.target) and not recentPopup(bounty.target) then
			mark(bounty.target)
			bountyPopup(ns.db, ns.dex, role, { bounty })
		end
	elseif role == "poster" then
		local quiet = plainString(bounty.target) and recentPopup(bounty.target)
		mark(bounty.target)
		bountyPopup(ns.db, ns.dex, role, { bounty }, nil, nil, nil, quiet)
	elseif role == "claimer" and claiming then
		claiming.bounties[#claiming.bounties + 1] = bounty
	elseif role == "claimer" then
		if not loose then
			local batch = {}
			loose = batch
			C_Timer.After(0, function()
				loose = nil
				Capture.protect(errorHandler(), bountyPopup, ns.db, ns.dex, "claimer", batch)
			end)
		end
		loose[#loose + 1] = bounty
	end
end

table.insert(ns.onBounty, Capture.onBounty)

local function popup(db, dex, result, entry, rank, claim)
	if claim and #claim.bounties > 0 then
		bountyPopup(db, dex, "claimer", claim.bounties, result, entry, rank)
		return
	end
	local settings = db.settings
	log("pop", "popup asked for", {
		on = settings.popup, toast = ns.Toast ~= nil, name = entry.info and entry.info.name, isNew = result.isNew,
		stars = result.stars, rank = rank and rank.name,
	})
	if settings.popup and ns.Toast then
		local index = ns.Ranks.of(dex:score()).index
		ns.Toast.show(result, entry.info, entry.ctx, entry.color, ns.Ranks.emblem(index), index)
		if rank then
			ns.Toast.showRank(rank)
		end
		if logOn() and ns.Toast.state then
			log("pop", "popup shown", ns.Toast.state())
			C_Timer.After(1, function()
				log("pop", "popup 1 s later", ns.Toast.state())
			end)
		end
	end
	if settings.sound then
		pcall(PlaySound, Capture.soundFor(result, rank))
	end
end

local function afterCatch(db, dex, result, entry)
	local ok, rank = pcall(rankGained, dex, result)
	if not ok then
		rank = nil
	end
	local claim = { bounties = {} }
	local own = result.isNew or result.stars
	if own then
		C_Timer.After(0, function()
			Capture.protect(errorHandler(), popup, db, dex, result, entry, rank, claim)
		end)
	end
	if rank then
		Capture.protect(errorHandler(), rankUp, db, rank)
	end
	if result.stars then
		Capture.protect(errorHandler(), function()
			local stars = result.stars .. (result.stars == 1 and " star" or " stars")
			ns.Print("Mastery: " .. entry.info.name .. " reached |cff9dff3a" .. stars .. "|r (+" .. result.points .. " pts).")
		end)
	end
	Capture.protect(errorHandler(), milestones, db, dex)
	claiming = claim
	Capture.runHooks(ns.onCatch, errorHandler(), result, entry)
	claiming = nil
	if #claim.bounties > 0 and not own then
		C_Timer.After(0, function()
			Capture.protect(errorHandler(), popup, db, dex, result, entry, rank, claim)
		end)
	end
end

function Capture.namedInfo(pend)
	local d = type(pend.details) == "table" and pend.details or {}
	local info = {
		name = pend.name,
		isPlayer = d.isPlayer,
		level = d.level,
		classification = d.classification,
		creatureType = d.creatureType,
		family = d.family,
	}
	if info.isPlayer then
		info.realm = str(call(GetRealmName))
	end
	return info
end

local function copySoul(soul)
	if type(soul) ~= "table" then
		return nil
	end
	local copy = {}
	for k, v in pairs(soul) do
		copy[k] = v
	end
	return copy
end

local function recordUnknown(dex, info, ctx)
	local result = dex:recordUnknown(ctx)
	log("rec", "unknown soul", { zone = ctx.zone, group = ctx.group, type = ctx.instanceType, info = who(info) })
	local soul = { name = UNKNOWN_SOUL, unknown = true, zone = ctx.zone, time = ctx.time }
	return soul, { result = result, entry = { info = info, ctx = ctx, kind = "unknown" } }
end

local function recordNamed(dex, info, ctx, instanceType, instanceID)
	local result, kind = Capture.recordCatch(dex, { guid = info.guid, info = info }, ctx, instanceType, instanceID)
	log("rec", result and "named soul" or "not recorded", {
		info = who(info), kind = kind, zone = ctx.zone, group = ctx.group, type = instanceType, instance = instanceID,
		isNew = result and result.isNew, points = result and result.points, stars = result and result.stars,
	})
	if not result then
		return nil
	end
	local soul = {
		name = info.name,
		color = Capture.colorFor(info, RAID_CLASS_COLORS),
		zone = ctx.zone,
		time = ctx.time,
	}
	return soul, { result = result, entry = { info = info, ctx = ctx, kind = kind, color = soul.color } }
end

function Capture.record(dex, capture)
	local info = capture.info
	local pend = info.unknown and info.pend or nil
	if pend and pend.state == "named" then
		info = Capture.namedInfo(pend)
	end
	local ctx, instanceType, instanceID = Capture.buildContext()
	if pend and pend.state == "waiting" then
		log("rec", "shard held for its name", { pend = pend.token, zone = ctx.zone })
		return nil, nil, { park = true, token = pend.token, ctx = ctx }
	end
	if info.unknown then
		return recordUnknown(dex, info, ctx)
	end
	return recordNamed(dex, info, ctx, instanceType, instanceID)
end

function Capture.recordHeld(dex, pend, ctx)
	if pend.state == "named" then
		local instanceType = type(ctx.instanceType) == "string" and ctx.instanceType or nil
		local instanceID = type(ctx.instanceID) == "number" and ctx.instanceID or nil
		return recordNamed(dex, Capture.namedInfo(pend), ctx, instanceType, instanceID)
	end
	return recordUnknown(dex, { unknown = true }, ctx)
end

function Capture.settleLeftovers(db, dex)
	local byToken = {}
	for _, held in ipairs(ns.Shards.allPending(db.shardSouls)) do
		local token = held.pending.token
		log("rec", "shard held from the last session: Unknown", { shard = shortGuid(held.guid), pend = token })
		local soul = byToken[token]
		if soul ~= nil then
			soul = copySoul(soul) or false
		else
			soul = false
			local ctx = held.pending.ctx
			if type(ctx) == "table" and type(ctx.zone) == "string" and type(ctx.time) == "number" then
				local ok, s = pcall(recordUnknown, dex, { unknown = true }, ctx)
				if ok then
					soul = s
				else
					pcall(errorHandler(), s)
				end
			end
			byToken[token] = soul
		end
		db.shardSouls = ns.Shards.assign(db.shardSouls, held.guid, soul, time())
	end
end

local UNIT_EVENTS = {
	"UNIT_SPELLCAST_SENT",
	"UNIT_SPELLCAST_CHANNEL_START",
	"UNIT_SPELLCAST_CHANNEL_STOP",
	"UNIT_SPELLCAST_SUCCEEDED",
}
local EVENTS = {
	"PLAYER_ENTERING_WORLD",
	"BAG_UPDATE_DELAYED",
	"PLAYER_TARGET_CHANGED",
	"PLAYER_REGEN_ENABLED",
	"CHAT_MSG_WHISPER",
	"BANKFRAME_OPENED",
	"BANKFRAME_CLOSED",
	"MAIL_SHOW",
	"MAIL_CLOSED",
	"TRADE_SHOW",
	"TRADE_CLOSED",
	"MERCHANT_SHOW",
	"MERCHANT_CLOSED",
}
local OPTIONAL_EVENTS = {
	"ADDON_ACTION_BLOCKED",
	"ADDON_ACTION_FORBIDDEN",
	"ADDON_RESTRICTION_STATE_CHANGED",
	"ENCOUNTER_END",
	"ZONE_CHANGED_NEW_AREA",
	"PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
	"PLAYERBANKSLOTS_CHANGED",
}
local MAX_LINES = 32

local SHARD_SOURCES = {
	BANKFRAME_OPENED = "BANKFRAME_CLOSED",
	MAIL_SHOW = "MAIL_CLOSED",
	TRADE_SHOW = "TRADE_CLOSED",
	MERCHANT_SHOW = "MERCHANT_CLOSED",
}

local SOURCE_INTERACTIONS = {
	BANKFRAME_OPENED = { { "Banker", 8 }, { "CharacterBanker", 67 }, { "AccountBanker" } },
	MAIL_SHOW = { { "MailInfo", 17 } },
	TRADE_SHOW = { { "TradePartner", 1 } },
	MERCHANT_SHOW = { { "Merchant", 5 } },
}

function Capture.interactionsOf(openEvent)
	local entries = SOURCE_INTERACTIONS[openEvent]
	if not entries then
		return nil
	end
	local types = Enum and Enum.PlayerInteractionType
	local set = {}
	for _, entry in ipairs(entries) do
		local value = type(types) == "table" and types[entry[1]]
		value = plainNumber(value) and value or entry[2]
		if value then
			set[value] = true
		end
	end
	return set
end

local function interactionOpen(openEvent)
	local manager = C_PlayerInteractionManager
	local kinds = Capture.interactionsOf(openEvent)
	if type(manager) ~= "table" or not kinds then
		return nil
	end
	local answer = false
	for kind in pairs(kinds) do
		local open = flag(manager.IsInteractingWithNpcOfType, kind)
		if open then
			return true
		elseif open == nil then
			answer = nil
		end
	end
	return answer
end

function Capture.register(frame, events, unitEvents)
	local failed = {}
	for _, event in ipairs(events) do
		if not pcall(frame.RegisterEvent, frame, event) then
			failed[#failed + 1] = event
		end
	end
	for _, event in ipairs(unitEvents) do
		local ok
		if frame.RegisterUnitEvent then
			ok = pcall(frame.RegisterUnitEvent, frame, event, "player")
		else
			ok = pcall(frame.RegisterEvent, frame, event)
		end
		if not ok then
			failed[#failed + 1] = event
		end
	end
	return failed
end

function Capture.start(db, dex)
	dex = dex or ns.dex or ns.Dex.new(db)
	ns.dex = dex
	local window = ns.Catch.new()
	local scanned, baselineQueued, scanQueued = false, false, false
	local sourcesOpen = {}
	local sent
	local targetEpoch = 0
	local lastUnreadable = 0
	local names = {
		drainsoul = C_Spell and str(call(C_Spell.GetSpellName, DRAIN_SOUL_ID)),
		shadowburn = C_Spell and str(call(C_Spell.GetSpellName, SHADOWBURN_ID)),
	}
	local function nameOf(id)
		return C_Spell and str(call(C_Spell.GetSpellName, id))
	end

	local function sourceOpen()
		for openEvent in pairs(sourcesOpen) do
			if interactionOpen(openEvent) == false then
				sourcesOpen[openEvent] = nil
			end
		end
		return next(sourcesOpen) ~= nil
	end

	local function windowState()
		if not logOn() then
			return nil
		end
		local now, parts = GetTime(), {}
		for _, c in ipairs(window.captures) do
			local info = c.info or {}
			local name = info.name or (type(info.pend) == "table" and ("pend " .. tostring(info.pend.token))) or "unknown"
			parts[#parts + 1] = string.format("%s:%s:%s:%.1fs", tostring(c.kind), tostring(name),
				c.used and "used" or "free", (c.expires or now) - now)
		end
		return #parts > 0 and table.concat(parts, ", ") or "empty"
	end

	local lastPresent

	local function claimShard(capture, guid)
		local soul, after, park
		local ok, s, a, p = pcall(Capture.record, dex, capture)
		if ok then
			soul, after, park = s, a, p
		else
			pcall(errorHandler(), s)
		end
		if park then
			capture.info.pend.shard = guid
			capture.claim = { pend = capture.info.pend, park = park }
		elseif soul then
			capture.claim = { soul = soul }
		end
		return soul, after, park
	end

	local function saveShard(guid, soul, park, now)
		if park then
			db.shardSouls = ns.Shards.assignPending(db.shardSouls, guid, park.token, park.ctx, now)
		else
			db.shardSouls = ns.Shards.assign(db.shardSouls, guid, soul or false, now)
		end
	end

	local function settleChainShard(held, guid)
		local capture = window:settleChain(held, GetTime())
		local entry = type(db.shardSouls) == "table" and db.shardSouls[guid]
		if not capture or type(entry) ~= "table" or entry.soul ~= false or entry.pending then
			log("shard", "chain-cast shard stays soulless", {
				shard = shortGuid(guid), stillThere = entry ~= nil and entry ~= false, win = windowState(),
			})
			return
		end
		log("shard", "chain-cast shard: the earlier kill's", { shard = shortGuid(guid), info = who(capture.info) })
		local soul, after, park = claimShard(capture, guid)
		saveShard(guid, soul, park, time())
		if after then
			Capture.protect(errorHandler(), afterCatch, db, dex, after.result, after.entry)
		end
	end

	local function scanBags()
		local firstScan = not scanned
		scanned = true
		local now = time()
		local present, unreadable = Capture.shardGuids()
		local source, cursor = sourceOpen(), cursorBusy()
		local quiet = firstScan or source or cursor or unreadable > 0 or lastUnreadable > 0
		local wasUnreadable = lastUnreadable
		lastUnreadable = unreadable
		local map, gained, quietNew = ns.Shards.update(db.shardSouls, present, quiet, now, firstScan)
		if sourcesOpen.BANKFRAME_OPENED then
			local banked, bankUnreadable, bankSlots = Capture.bankShardGuids()
			map = ns.Shards.bank(map, banked, bankUnreadable == 0 and bankSlots > 0, now)
		end
		db.shardSouls = map
		if #gained > 0 or quietNew > 0 or #present ~= lastPresent or unreadable ~= wasUnreadable then
			local windows = {}
			for openEvent in pairs(sourcesOpen) do
				windows[#windows + 1] = openEvent
			end
			log("bag", "scan", {
				present = #present, before = lastPresent, unreadable = unreadable, unreadableBefore = wasUnreadable,
				first = firstScan, source = source, windows = windows, cursor = cursor, quiet = quiet,
				gained = #gained, quietNew = quietNew, win = windowState(),
			})
		end
		lastPresent = #present
		if quietNew > 0 then
			local spent = window:take(GetTime())
			if spent then
				log("shard", "capture spent on a shard that was not named", { info = who(spent.info), quietNew = quietNew })
			end
		end
		local done = {}
		local paired = window:pair(#gained, GetTime())
		if paired then
			log("shard", "new shards: one for each short channel", { shards = #gained })
		end
		for i, guid in ipairs(gained) do
			local soul, after, park
			local capture = paired and paired[i] or window:take(GetTime())
			if capture then
				log("shard", "new shard: capture taken", { shard = shortGuid(guid), info = who(capture.info) })
				soul, after, park = claimShard(capture, guid)
			else
				local owner = window:owner(GetTime())
				local claim = owner and owner.claim
				local chain = not claim and window:chainCast(GetTime())
				log("shard", claim and "new shard: further shard of a claimed capture"
					or chain and "new shard: chain-cast, held to see whose it is"
					or "new shard: no capture, soulless", {
					shard = shortGuid(guid), owner = owner and who(owner.info), pend = claim and claim.pend and claim.pend.token,
					win = windowState(),
				})
				if chain then
					C_Timer.After(ns.Catch.SETTLE, function()
						Capture.protect(errorHandler(), settleChainShard, chain, guid)
					end)
				end
				if claim and claim.pend then
					if claim.pend.state == "waiting" then
						park = claim.park
						claim.pend.extra = claim.pend.extra or {}
						table.insert(claim.pend.extra, guid)
					else
						soul = copySoul(claim.pend.soul)
					end
				elseif claim then
					soul = copySoul(claim.soul)
				end
			end
			db.shardSouls = map
			saveShard(guid, soul, park, now)
			map = db.shardSouls
			if after then
				done[#done + 1] = after
			end
		end
		for _, d in ipairs(done) do
			Capture.protect(errorHandler(), afterCatch, db, dex, d.result, d.entry)
		end
	end

	local function queueScan()
		if not scanned or scanQueued then
			return
		end
		scanQueued = true
		C_Timer.After(0, function()
			scanQueued = false
			Capture.protect(errorHandler(), scanBags)
		end)
	end

	local function onEnterWorld()
		if scanned or baselineQueued then
			return
		end
		baselineQueued = true
		Capture.protect(errorHandler(), Capture.prepareFor, db, "popup")
		Capture.protect(errorHandler(), Capture.prepareFor, db, "sound")
		C_Timer.After(BASELINE_DELAY, function()
			Capture.protect(errorHandler(), scanBags)
		end)
	end

	local function targetInfo(castGUID, kind, now)
		if sent and sent.kind == kind and castGUID and sent.castGUID == castGUID and now - sent.time <= SENT_TTL then
			log("capt", "target from this cast's SENT", { info = who(sent.info), sentName = sent.targetName })
			return sent.info, sent.targetName ~= nil
		end
		local check
		if sent and sent.kind == kind and now - sent.time <= SENT_CHECK then
			if sent.targetHidden then
				log("capt", "SENT name was secret, other cast id: Unknown", { cast = castGUID, sentCast = sent.castGUID })
				return { unknown = true }
			end
			check = sent.targetName
		end
		local info = Capture.readUnit("target", check)
		log("capt", "target read now", {
			info = who(info), check = check, cast = castGUID, sentCast = sent and sent.castGUID,
			sentAge = sent and (now - sent.time), sentKind = sent and sent.kind,
		})
		return info, check ~= nil
	end

	local Whisper = ns.Whisper
	local queue = Whisper.newQueue()
	local whispers = { queue = queue, lines = {}, hidden = {}, sendTimes = {} }

	local function settle(pend)
		local guid = pend.shard
		local held = ns.Shards.pendingOf(db.shardSouls, guid)
		log("wsp", "settle", {
			pend = pend.token, state = pend.state, name = pend.name, shard = guid and shortGuid(guid),
			held = held ~= nil, extra = pend.extra and #pend.extra,
		})
		if not held or held.token ~= pend.token then
			return
		end
		local soul, after
		local ok, s, a = pcall(Capture.recordHeld, dex, pend, held.ctx)
		if ok then
			soul, after = s, a
		else
			pcall(errorHandler(), s)
		end
		db.shardSouls = ns.Shards.assign(db.shardSouls, guid, soul or false, time())
		pend.soul = soul
		for _, extra in ipairs(pend.extra or {}) do
			local other = ns.Shards.pendingOf(db.shardSouls, extra)
			if other and other.token == pend.token then
				db.shardSouls = ns.Shards.assign(db.shardSouls, extra, copySoul(soul) or false, time())
			end
		end
		if after then
			Capture.protect(errorHandler(), afterCatch, db, dex, after.result, after.entry)
		end
	end

	local function finish(token, name)
		local pend = queue:remove(token)
		log("wsp", "finish", { pend = token, name = name, known = pend ~= nil })
		if not pend then
			return
		end
		pend.name = name
		pend.state = name and "named" or "failed"
		restoreTell(pend.lastTell)
		settle(pend)
	end

	whispers.onName = finish

	local ticker
	local sendHeld
	local function expire()
		sendHeld()
		local restricted = whisperLocked() or yes(InCombatLockdown, true)
		for _, pend in ipairs(queue:tick(GetTime(), restricted)) do
			log("wsp", "ask timed out", { pend = pend.token, shard = pend.shard and shortGuid(pend.shard) })
			pend.state = "failed"
			restoreTell(pend.lastTell)
			settle(pend)
		end
		if queue:count() == 0 and ticker then
			call(ticker.Cancel, ticker)
			ticker = nil
		end
	end

	local function startTicker()
		if ticker or not C_Timer or type(C_Timer.NewTicker) ~= "function" then
			return
		end
		ticker = call(C_Timer.NewTicker, 1, function()
			Capture.protect(errorHandler(), expire)
		end)
	end

	local function accept(text, guid)
		if not plainString(text) or not plainString(guid) then
			return
		end
		local token, name = Whisper.parse(text)
		if Whisper.isMarker(text) then
			log("wsp", "reply", { text = text, token = token, name = name, waiting = token and queue:get(token) ~= nil })
		end
		if not token or not queue:get(token) then
			return
		end
		local me = str(call(UnitGUID, "player"))
		if not me or guid ~= me then
			log("wsp", "reply not from the player", { guidReadable = me ~= nil })
			return
		end
		finish(token, name)
	end

	local function ownText(text)
		if not readable(text) or Whisper.isMarker(text) then
			return text
		end
		return "<not SoulDex's>"
	end

	local function keepLine(id)
		local lines = whispers.lines
		lines[#lines + 1] = { id = id, at = GetTime() }
		while #lines > MAX_LINES do
			table.remove(lines, 1)
		end
	end

	local function rereadLines()
		if #whispers.lines == 0 or not C_ChatInfo then
			return
		end
		local now, kept = GetTime(), {}
		for _, line in ipairs(whispers.lines) do
			local text = call(C_ChatInfo.GetChatLineText, line.id)
			local guid = call(C_ChatInfo.GetChatLineSenderGUID, line.id)
			log("wsp", "re-read line", { line = line.id, text = ownText(text), guid = guid })
			if readable(text) and readable(guid) then
				accept(text, guid)
			elseif now - line.at < Whisper.CEILING then
				kept[#kept + 1] = line
			end
		end
		whispers.lines = kept
	end

	local function readFlagged(lineID)
		local function try(step)
			local text = call(C_ChatInfo.GetChatLineText, lineID)
			local guid = call(C_ChatInfo.GetChatLineSenderGUID, lineID)
			log("wsp", "flagged whisper: " .. step, { line = lineID, text = ownText(text), guid = guid })
			if plainString(text) and readable(guid) then
				if Whisper.isMarker(text) then
					accept(text, guid)
				else
					whispers.hidden[lineID] = nil
				end
				return true
			end
			return false
		end
		if try("history") then
			return
		end
		call(C_ChatInfo.UncensorChatLine, lineID)
		if not try("revealed") then
			keepLine(lineID)
		end
	end

	local function hidesFlagged(sender, guid, lineID)
		if not ownFlaggedLine(sender, guid, lineID) then
			return false
		end
		if not whispers.hidden[lineID] and queue:count() == 0 then
			return false
		end
		local text = call(C_ChatInfo.GetChatLineText, lineID)
		return not (plainString(text) and not Whisper.isMarker(text))
	end

	local function sendAsk(token)
		local ok, lastTell = whisperSelf(Whisper.message(token))
		if ok then
			local times = whispers.sendTimes
			times[#times + 1] = GetTime()
			while #times > Whisper.BURST do
				table.remove(times, 1)
			end
		end
		return ok, lastTell
	end

	local function sendWait()
		return Whisper.sendWait(whispers.sendTimes, GetTime())
	end

	local filtered = false
	local blocked = false

	local held = {}
	sendHeld = function()
		if #held == 0 then
			return
		end
		local state, still = nil, {}
		for _, pend in ipairs(held) do
			if pend.state == "waiting" and queue:get(pend.token) == pend then
				state = state or Capture.askState()
				local step = blocked and "fail" or Whisper.lateStep(pend.epoch, targetEpoch, state)
				if step == "send" and sendWait() > 0 then
					step = "wait"
				end
				if step ~= "wait" then
					log("ask", "held ask: " .. step, { pend = pend.token, heldEpoch = pend.epoch, epoch = targetEpoch, state = state })
				end
				if step == "send" then
					local ok, lastTell = sendAsk(pend.token)
					if ok then
						pend.lastTell = lastTell
					else
						finish(pend.token, nil)
					end
				elseif step == "fail" then
					finish(pend.token, nil)
				else
					still[#still + 1] = pend
				end
			end
		end
		held = still
	end

	local function askName(info, castGUID, kind, now)
		if blocked or not filtered then
			log("ask", "not asked: whispers off", { blocked = blocked, filtered = filtered })
			return info
		end
		local state = Capture.askState()
		local noMacros = type(db.settings) == "table" and db.settings.noCastMacros == true
		local later = not Whisper.shouldAsk(state, noMacros)
		local paced = not later and sendWait() > 0
		if later and not Whisper.shouldDefer(state, noMacros) then
			state.noCastMacros = noMacros
			log("ask", "not asked: guard says no", state)
			return info
		end
		local age = sent and sent.kind == kind and now - sent.time
		local thisCast = age and ((castGUID and sent.castGUID == castGUID and age <= SENT_TTL) or age <= SENT_CHECK)
		if thisCast and sent.epoch ~= targetEpoch then
			log("ask", "not asked: target changed since the cast", { sentEpoch = sent.epoch, epoch = targetEpoch })
			return info
		end
		local details = Capture.readDetails("target")
		local pend = { details = details, state = "waiting" }
		local token = queue:add(pend, GetTime())
		if later or paced then
			for _, older in ipairs(held) do
				if older.epoch == targetEpoch and older.shard == nil and older.state == "waiting" then
					finish(older.token, nil)
				end
			end
			pend.epoch = targetEpoch
			held[#held + 1] = pend
			log("ask", paced and "held: too soon after the last asks" or "held until chat unlocks", {
				pend = token, epoch = targetEpoch, state = state, wait = paced and sendWait() or nil,
			})
		else
			local ok, lastTell = sendAsk(token)
			if not ok then
				log("ask", "whisper could not be sent", { pend = token })
				queue:remove(token)
				return info
			end
			log("ask", "whisper sent", { pend = token, epoch = targetEpoch, details = details })
			pend.lastTell = lastTell
		end
		startTicker()
		return { unknown = true, pend = pend, isPlayer = details.isPlayer, guid = info.guid, epoch = targetEpoch }
	end

	local function captureInfo(castGUID, kind, now)
		local info, sentNamedUnit = targetInfo(castGUID, kind, now)
		if info.unknown and not sentNamedUnit then
			info = askName(info, castGUID, kind, now)
		elseif info.unknown then
			log("ask", "not asked: the spell named some other unit (click-cast)")
		end
		return info
	end

	Capture.whispers = whispers

	local function spellOf(isChannelStart, unit, castGUID, spellID)
		if not readable(unit) or not readable(spellID) then
			log("cast", "spell event unreadable", { channelStart = isChannelStart, unit = unit, spell = spellID })
			window:restricted(isChannelStart, GetTime())
			return nil
		end
		if unit ~= "player" or not plainNumber(spellID) then
			return nil
		end
		return Capture.spellKind(spellID, nameOf, names), str(castGUID)
	end

	local handlers = {}

	handlers.UNIT_SPELLCAST_SENT = function(unit, targetName, castGUID, spellID)
		local kind, cast = spellOf(false, unit, castGUID, spellID)
		if kind then
			sent = {
				castGUID = cast,
				kind = kind,
				info = Capture.readUnit("target", targetName),
				targetName = readable(targetName) and str(targetName) or nil,
				targetHidden = not readable(targetName),
				time = GetTime(),
				epoch = targetEpoch,
			}
			log("cast", "SENT", {
				kind = kind, spell = spellID, cast = cast, targetName = targetName, info = who(sent.info), epoch = targetEpoch,
			})
		end
	end

	handlers.UNIT_SPELLCAST_CHANNEL_START = function(unit, castGUID, spellID)
		local kind, cast = spellOf(true, unit, castGUID, spellID)
		if kind == "drainsoul" then
			local now = GetTime()
			local info = captureInfo(cast, kind, now)
			window:startCapture("drainsoul", info, cast, now)
			log("cast", "Drain Soul channel starts", { spell = spellID, cast = cast, info = who(info), win = windowState() })
		end
		queueScan()
	end

	handlers.UNIT_SPELLCAST_CHANNEL_STOP = function(unit, castGUID, spellID)
		local kind, cast = spellOf(false, unit, castGUID, spellID)
		if kind == "drainsoul" then
			window:channelStopped(cast, GetTime())
			log("cast", "Drain Soul channel stops", { cast = cast, win = windowState() })
		end
		queueScan()
	end

	handlers.UNIT_SPELLCAST_SUCCEEDED = function(unit, castGUID, spellID)
		local kind, cast = spellOf(false, unit, castGUID, spellID)
		if kind == "shadowburn" then
			local now = GetTime()
			local info = captureInfo(cast, kind, now)
			window:startCapture("shadowburn", info, cast, now)
			log("cast", "Shadowburn", { spell = spellID, cast = cast, info = who(info), win = windowState() })
		end
		queueScan()
	end

	local function flushAnnouncements()
		Capture.protect(errorHandler(), Capture.flushAnnouncements, db)
	end

	handlers.PLAYER_ENTERING_WORLD = function()
		onEnterWorld()
		flushAnnouncements()
	end
	handlers.BAG_UPDATE_DELAYED = queueScan
	handlers.PLAYER_TARGET_CHANGED = function()
		targetEpoch = targetEpoch + 1
		if logOn() and ns.DebugLog then
			local reads = ns.DebugLog.unitReads("target")
			reads.epoch = targetEpoch
			log("tgt", "target", reads)
		end
	end
	local function reread()
		Capture.protect(errorHandler(), rereadLines)
	end

	local function restrictionsLifted()
		flushAnnouncements()
		Capture.protect(errorHandler(), sendHeld)
		reread()
	end

	handlers.PLAYER_REGEN_ENABLED = function()
		queueScan()
		restrictionsLifted()
	end
	handlers.ADDON_RESTRICTION_STATE_CHANGED = restrictionsLifted
	handlers.ENCOUNTER_END = restrictionsLifted
	handlers.ZONE_CHANGED_NEW_AREA = reread

	local function actionBlocked(blockedAddon, fn)
		log("err", "action blocked", { addon = blockedAddon, fn = fn })
		if blocked or not plainString(blockedAddon) or blockedAddon ~= addonName then
			return
		end
		blocked = true
		local waiting = queue:tick(GetTime() + Whisper.CEILING, true)
		for _, pend in ipairs(waiting) do
			pend.state = "failed"
			restoreTell(pend.lastTell)
			Capture.protect(errorHandler(), settle, pend)
		end
		if ticker then
			call(ticker.Cancel, ticker)
			ticker = nil
		end
		if ns.Print then
			ns.Print("Soul names in dungeons are off for this session: the game blocked SoulDex's whisper.")
		end
	end
	handlers.ADDON_ACTION_BLOCKED = actionBlocked
	handlers.ADDON_ACTION_FORBIDDEN = actionBlocked

	handlers.CHAT_MSG_WHISPER = function(text, sender, _, _, _, _, _, _, _, _, lineID, guid)
		if queue:count() > 0 and not (plainString(text) and Whisper.isMarker(text))
			and ownFlaggedLine(sender, guid, lineID) then
			whispers.hidden[lineID] = true
			readFlagged(lineID)
		elseif readable(text) and readable(guid) then
			accept(text, guid)
		else
			log("wsp", "whisper came in secret", { line = lineID, waiting = queue:count(), text = ownText(text), guid = guid })
			if plainNumber(lineID) and queue:count() > 0 then
				keepLine(lineID)
			end
		end
	end
	for openEvent, closeEvent in pairs(SHARD_SOURCES) do
		handlers[openEvent] = function()
			log("src", "opens", { window = openEvent })
			sourcesOpen[openEvent] = true
			queueScan()
		end
		handlers[closeEvent] = function()
			log("src", "closes", { window = openEvent })
			sourcesOpen[openEvent] = nil
			queueScan()
		end
	end
	handlers.PLAYERBANKSLOTS_CHANGED = queueScan
	handlers.PLAYER_INTERACTION_MANAGER_FRAME_HIDE = function(kind)
		if not plainNumber(kind) then
			return
		end
		for openEvent in pairs(SHARD_SOURCES) do
			local kinds = sourcesOpen[openEvent] and Capture.interactionsOf(openEvent)
			if kinds and kinds[kind] then
				log("src", "closed by interaction hide", { window = openEvent, kind = kind })
				sourcesOpen[openEvent] = nil
				queueScan()
			end
		end
	end

	local frame = CreateFrame("Frame")
	frame:SetScript("OnEvent", function(_, event, ...)
		local fn = handlers[event]
		if fn then
			Capture.protect(errorHandler(), fn, ...)
		end
	end)
	local addFilter = Capture.chatFilterAdder()
	local function hideOwnMarker(_, _, msg, sender, _, _, _, _, _, _, _, _, lineID, guid)
		local ok, hide = pcall(ownMarkerLine, msg, sender, guid)
		if ok and hide then
			return true
		end
		ok, hide = pcall(hidesFlagged, sender, guid, lineID)
		return ok and hide or false
	end
	if addFilter then
		local inWhisper = pcall(addFilter, "CHAT_MSG_WHISPER", hideOwnMarker)
		local inInform = pcall(addFilter, "CHAT_MSG_WHISPER_INFORM", hideOwnMarker)
		filtered = inWhisper and inInform
	end

	local failed = Capture.register(frame, EVENTS, UNIT_EVENTS)
	local optionalFailed = Capture.register(frame, OPTIONAL_EVENTS, {})
	log("sess", "catching started", { filtered = filtered, refused = failed, optionalRefused = optionalFailed })
	if #failed > 0 and ns.Print then
		ns.Print("The game refused some events (" .. table.concat(failed, ", ") .. "); catching may miss souls.")
	end
	return handlers
end

function ns.OnLoaded(db)
	if type(db.settings) == "table" then
		ns.Settings.movePlain(db.settings)
	else
		db.settings = { lookMoved = true }
	end
	db.settings = ns.Settings.normalise(db.settings)
	db.shardSlots = nil
	if type(db.shardSouls) ~= "table" then
		db.shardSouls = {}
	end
	ns.db = db
	Capture.protect(errorHandler(), ns.Whisper.repairNames, db)
	ns.dex = ns.Dex.new(db)
	Capture.protect(errorHandler(), Capture.settleLeftovers, db, ns.dex)
	Capture.protect(function(err)
		if ns.Print then
			ns.Print("Catching could not start: " .. tostring(err))
		end
		errorHandler()(err)
	end, Capture.start, db, ns.dex)
	Capture.runHooks(ns.onLoaded, errorHandler(), db)
end
