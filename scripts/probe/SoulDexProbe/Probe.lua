-- SoulDex probe (throwaway, not shipped). Records what this client exposes to addons
-- about the player's spellcasts, the target and the bags, into SoulDexProbeLog
-- (written to SavedVariables on /reload or logout). Every read is protected.
local PREFIX = "|cff9482c9SoulDexProbe|r "
local SHARD = 6265
local MAX_LINES = 3000

SoulDexProbeLog = SoulDexProbeLog or {}

local function isSecret(v)
	if issecretvalue then
		local ok, res = pcall(issecretvalue, v)
		if ok and res then return true end
	end
	if canaccessvalue then
		local ok, res = pcall(canaccessvalue, v)
		if ok and res == false then return true end
	end
	return false
end

local function s(v)
	if isSecret(v) then return "<secret>" end
	local ok, res = pcall(tostring, v)
	return ok and res or "<tostring error>"
end

local function log(msg, echo)
	local line = date("%H:%M:%S") .. string.format(".%03d ", math.floor((GetTime() % 1) * 1000)) .. msg
	local L = SoulDexProbeLog
	L[#L + 1] = line
	while #L > MAX_LINES do table.remove(L, 1) end
	if echo then print(PREFIX .. msg) end
end

local function try(label, fn, ...)
	local res = { pcall(fn, ...) }
	if not res[1] then return label .. "=<error " .. s(res[2]) .. ">" end
	local parts = {}
	for i = 2, math.max(#res, 2) do parts[#parts + 1] = s(res[i]) end
	return label .. "=" .. table.concat(parts, ",")
end

local function spellName(id)
	if C_Spell and C_Spell.GetSpellInfo then
		local ok, info = pcall(C_Spell.GetSpellInfo, id)
		if ok and type(info) == "table" then return s(info.name) end
	end
	if GetSpellInfo then
		local ok, name = pcall(GetSpellInfo, id)
		if ok then return s(name) end
	end
	return "?"
end

local function unitLine(unit)
	return table.concat({
		"unit=" .. unit,
		try("exists", UnitExists, unit),
		try("guid", UnitGUID, unit),
		try("name", UnitName, unit),
		try("dead", UnitIsDead, unit),
		try("level", UnitLevel, unit),
		try("class", UnitClassification, unit),
		try("type", UnitCreatureType, unit),
		try("family", UnitCreatureFamily, unit),
		try("player", UnitIsPlayer, unit),
		try("canAttack", UnitCanAttack, "player", unit),
		-- Identity leads (design spec, "Naming souls in dungeons and raids"):
		try("idSecret", C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret, unit),
		try("creatureID", UnitCreatureID, unit),
		try("nameUnmod", UnitNameUnmodified, unit),
	}, " ")
end

-- Which addon restrictions are on now: Combat, Encounter, ChallengeMode, PvPMatch, Map, Chat.
local RESTRICTIONS = { [0] = "Combat", "Encounter", "ChallengeMode", "PvPMatch", "Map", "Chat" }
local function restrictionLine()
	local parts = {}
	for id = 0, 5 do
		parts[#parts + 1] = try(RESTRICTIONS[id], C_RestrictedActions and C_RestrictedActions.GetAddOnRestrictionState, id)
	end
	parts[#parts + 1] = try("chatLock", C_ChatInfo and C_ChatInfo.InChatMessagingLockdown)
	parts[#parts + 1] = try("encounter", IsEncounterInProgress)
	return "restrictions: " .. table.concat(parts, " ")
end

-- Other places the target's name might be readable: its tooltip and its nameplate.
local function tooltipLine(unit)
	local parts = {}
	local ok, data = pcall(function() return C_TooltipInfo and C_TooltipInfo.GetUnit and C_TooltipInfo.GetUnit(unit) end)
	if not ok then
		parts[#parts + 1] = "tooltipInfo=<error " .. s(data) .. ">"
	elseif type(data) ~= "table" or isSecret(data) then
		parts[#parts + 1] = "tooltipInfo=" .. s(data)
	else
		local line = type(data.lines) == "table" and data.lines[1]
		parts[#parts + 1] = "tooltipInfo.line1=" .. s(type(line) == "table" and line.leftText or line)
		parts[#parts + 1] = "tooltipInfo.guid=" .. s(data.guid)
	end
	parts[#parts + 1] = try("gameTooltipLine1", function()
		GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
		GameTooltip:SetUnit(unit)
		local text = GameTooltipTextLeft1 and GameTooltipTextLeft1:GetText()
		GameTooltip:Hide()
		return text
	end)
	parts[#parts + 1] = try("nameplateText", function()
		local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
		local frame = plate and plate.UnitFrame
		return frame and frame.name and frame.name:GetText()
	end)
	return "names(" .. unit .. "): " .. table.concat(parts, " ")
end

-- Context clues around the player: where they stand, and the encounter's boss units.
-- Comparing units (UnitIsUnit) needs no names, so "the target is boss1" may be readable
-- where the target's name is not.
local function sceneLine()
	local parts = {
		try("subzone", GetSubZoneText),
		try("minimapZone", GetMinimapZoneText),
		try("zone", GetRealZoneText),
		try("instance", GetInstanceInfo),
	}
	for i = 1, 5 do
		local unit = "boss" .. i
		local ok, exists = pcall(UnitExists, unit)
		if ok and not isSecret(exists) and exists then
			parts[#parts + 1] = unit .. "{" .. table.concat({
				try("isTarget", UnitIsUnit, unit, "target"),
				try("name", UnitName, unit),
				try("class", UnitClassification, unit),
				try("level", UnitLevel, unit),
				try("dead", UnitIsDead, unit),
			}, " ") .. "}"
		elseif not ok or isSecret(exists) then
			parts[#parts + 1] = unit .. "=" .. s(exists)
		end
	end
	parts[#parts + 1] = try("nameplates", function()
		return C_NamePlate and C_NamePlate.GetNamePlates and #C_NamePlate.GetNamePlates()
	end)
	return "scene: " .. table.concat(parts, " ")
end

-- Asks the game for the target's name the way SoulDex does (a whisper to yourself with
-- %t), tagged so the reply can be told apart in the log. The line shows in chat: this is
-- a probe. Never sent while chat is locked (that raises a red error).
local function askTarget(tag)
	local locked = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
	if isSecret(locked) or locked then
		log("ask(" .. tag .. "): chat locked, not sent | " .. unitLine("target"), true)
		return
	end
	local me = GetUnitName and GetUnitName("player", true)
	local fn = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
	local ok, err = pcall(fn, "SDXP:" .. tag .. ":%t", "WHISPER", nil, me)
	log("ask(" .. tag .. "): sent=" .. s(ok) .. " " .. s(err) .. " | " .. unitLine("target"), true)
end

local function shardSlots()
	local out, n = {}, 0
	local numSlots = C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
	local itemID = C_Container and C_Container.GetContainerItemID or GetContainerItemID
	if not numSlots or not itemID then return nil, "no container API" end
	for bag = 0, 4 do
		local okN, count = pcall(numSlots, bag)
		for slot = 1, (okN and tonumber(count) or 0) do
			local ok, id = pcall(itemID, bag, slot)
			if ok and id == SHARD then
				n = n + 1
				out[#out + 1] = bag .. ":" .. slot
			end
		end
	end
	return out, n
end

local lastShards
local function bagCheck(reason)
	local slots, n = shardSlots()
	if not slots then
		log("bags(" .. reason .. "): " .. s(n), true)
		return
	end
	if lastShards ~= n then
		log(string.format("bags(%s): shards %s -> %d [%s] | %s | %s", reason, s(lastShards), n,
			table.concat(slots, " "), unitLine("target"), sceneLine()), lastShards ~= nil)
		lastShards = n
	end
end

local function apiReport()
	local names = {
		"C_Container", "GetContainerNumSlots", "GetSpellInfo", "C_Spell", "issecretvalue", "canaccessvalue",
		"CombatLogGetCurrentEventInfo", "GetPlayerInfoByGUID", "C_Map", "GetInstanceInfo", "UnitChannelInfo",
		"UnitCastingInfo", "C_UnitAuras", "UnitAura", "UnitDebuff", "C_TooltipInfo", "TooltipDataProcessor",
		"C_Timer", "GetRealZoneText", "C_ChatInfo",
	}
	local parts = {}
	for _, n in ipairs(names) do parts[#parts + 1] = n .. "=" .. type(_G[n]) end
	log("api: " .. table.concat(parts, " "), true)
	log("spells: 1120=" .. spellName(1120) .. " 17877=" .. spellName(17877)
		.. " shardItem=" .. try("GetItemInfo", GetItemInfo, SHARD), true)
	log("build: " .. try("GetBuildInfo", GetBuildInfo), false)
end

-- PvP leads: what a player's soul card could show, and who killed you.
-- pvpLine: every read SoulDex makes for the richer player card, on any unit.
local function pvpLine(unit)
	local guid
	pcall(function() guid = UnitGUID(unit) end)
	return "pvp(" .. unit .. "): " .. table.concat({
		try("name", UnitName, unit),
		try("guid", UnitGUID, unit),
		try("sex", UnitSex, unit),
		try("race", UnitRace, unit),
		try("faction", UnitFactionGroup, unit),
		try("pvpName", UnitPVPName, unit),
		try("honorLevel", UnitHonorLevel, unit),
		try("guild", GetGuildInfo, unit),
		try("ffa", UnitIsPVPFreeForAll, unit),
		try("rankTitle", function()
			local level, faction = UnitHonorLevel(unit), UnitFactionGroup(unit)
			if isSecret(level) or isSecret(faction) or type(level) ~= "number" then return "<unreadable>" end
			return _G["PVP_RANK_" .. (4 + level) .. (faction == "Alliance" and "_1" or "_0")]
		end),
		try("infoByGUID", function()
			if isSecret(guid) or type(guid) ~= "string" then return "<no guid>" end
			return GetPlayerInfoByGUID(guid)
		end),
		try("idSecret", C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret, unit),
	}, " ")
end

-- recapLine: the game's own death recap, the way SoulDex reads it. Row 1 is the killing
-- blow. Is the link id readable, is each field readable, is sourceName the full name?
local RECAP_FIELDS = {
	"timestamp", "event", "sourceGUID", "sourceName", "sourceFlags", "destGUID", "spellId", "amount", "overkill",
	"hideCaster", "currentHP",
}
local function recapLine(tag)
	local parts = { "recap(" .. tag .. "):", try("playerGuid", UnitGUID, "player"), try("serverTime", GetServerTime),
		try("dead", UnitIsDeadOrGhost, "player") }
	if type(C_DeathRecap) ~= "table" then
		parts[#parts + 1] = "C_DeathRecap=" .. type(C_DeathRecap)
		return table.concat(parts, " ")
	end
	parts[#parts + 1] = try("link", C_DeathRecap.GetRecapLink)
	parts[#parts + 1] = try("has", C_DeathRecap.HasRecapEvents)
	local ok, events = pcall(C_DeathRecap.GetRecapEvents)
	if not ok or isSecret(events) or type(events) ~= "table" then
		parts[#parts + 1] = "events=" .. s(events)
		return table.concat(parts, " ")
	end
	parts[#parts + 1] = try("rows", function() return #events end)
	for i = 1, 3 do
		local okRow, row = pcall(function() return events[i] end)
		if not okRow or isSecret(row) or type(row) ~= "table" then
			parts[#parts + 1] = "row" .. i .. "=" .. s(row)
		else
			local fields = {}
			for _, f in ipairs(RECAP_FIELDS) do
				fields[#fields + 1] = try(f, function() return row[f] end)
			end
			fields[#fields + 1] = try("sourceInfo", function()
				local guid = row.sourceGUID
				if isSecret(guid) or type(guid) ~= "string" then return "<no guid>" end
				return GetPlayerInfoByGUID(guid)
			end)
			parts[#parts + 1] = "row" .. i .. "{" .. table.concat(fields, " ") .. "}"
		end
	end
	return table.concat(parts, " ")
end

local SPELL_EVENTS = {
	"UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_SUCCEEDED",
	"UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_START",
	"UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE",
}
local OTHER_EVENTS = {
	"PLAYER_TARGET_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
	"PLAYER_REGEN_DISABLED", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "CHAT_MSG_LOOT",
	"ITEM_PUSH", "UNIT_DIED", "PLAYER_DEAD", "UI_ERROR_MESSAGE", "CHAT_MSG_COMBAT_XP_GAIN",
	"CHAT_MSG_COMBAT_HONOR_GAIN", "PLAYER_XP_UPDATE", "PLAYER_ALIVE", "PLAYER_UNGHOST",
	-- Leads for naming souls in dungeons and raids: is any of these readable there?
	"ENCOUNTER_START", "ENCOUNTER_END", "BOSS_KILL", "PARTY_KILL", "ADDON_RESTRICTION_STATE_CHANGED",
	"CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_EMOTE", "CHAT_MSG_MONSTER_SAY", "CHAT_MSG_RAID_BOSS_EMOTE",
	"CHAT_MSG_WHISPER", "LOOT_OPENED", "INSTANCE_ENCOUNTER_ENGAGE_UNIT",
	-- Shard-source windows SoulDex goes quiet for: does each close event fire on this client?
	"BANKFRAME_OPENED", "BANKFRAME_CLOSED", "MAIL_SHOW", "MAIL_CLOSED", "TRADE_SHOW", "TRADE_CLOSED",
	"MERCHANT_SHOW", "MERCHANT_CLOSED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
	"PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
}
local WINDOW_EVENTS = {
	BANKFRAME_OPENED = true, BANKFRAME_CLOSED = true, MAIL_SHOW = true, MAIL_CLOSED = true,
	TRADE_SHOW = true, TRADE_CLOSED = true, MERCHANT_SHOW = true, MERCHANT_CLOSED = true,
	PLAYER_INTERACTION_MANAGER_FRAME_SHOW = true, PLAYER_INTERACTION_MANAGER_FRAME_HIDE = true,
}

local meterProbe

local frame = CreateFrame("Frame")
for _, ev in ipairs(SPELL_EVENTS) do
	local ok, err = pcall(frame.RegisterUnitEvent, frame, ev, "player")
	if not ok then log("register " .. ev .. " failed: " .. s(err), true) end
end
for _, ev in ipairs(OTHER_EVENTS) do
	local ok, err = pcall(frame.RegisterEvent, frame, ev)
	if not ok then log("register " .. ev .. " failed: " .. s(err), true) end
end

local function argsLine(...)
	local parts = {}
	for i = 1, select("#", ...) do parts[#parts + 1] = "[" .. i .. "]=" .. s((select(i, ...))) end
	return table.concat(parts, " ")
end

frame:SetScript("OnEvent", function(_, event, ...)
	local ok, err = pcall(function(...)
		if event == "BAG_UPDATE_DELAYED" then
			bagCheck("BAG_UPDATE_DELAYED")
		elseif event == "PLAYER_ENTERING_WORLD" then
			apiReport()
			C_Timer.After(1, function() bagCheck("login") end)
		elseif event:find("^UNIT_SPELLCAST") then
			local spellID = select(event == "UNIT_SPELLCAST_SENT" and 4 or 3, ...)
			local nm = isSecret(spellID) and "<secret>" or spellName(spellID)
			log(event .. " " .. argsLine(...) .. " spell=" .. nm .. " " .. try("channel", UnitChannelInfo, "player")
				.. " | " .. unitLine("target"))
		elseif event == "PLAYER_TARGET_CHANGED" then
			log(event .. " | " .. unitLine("target"))
		elseif WINDOW_EVENTS[event] then
			log(event .. " " .. argsLine(...), true)
		elseif event == "CHAT_MSG_WHISPER" then
			-- Only the probe's own replies: never log anyone's real whispers.
			local text = ...
			if isSecret(text) then
				log("CHAT_MSG_WHISPER <secret text>")
			elseif type(text) == "string" and text:find("^SDXP:") then
				log("reply: " .. text, true)
			end
		elseif event == "ENCOUNTER_START" or event == "ENCOUNTER_END" or event == "BOSS_KILL" then
			log(event .. " " .. argsLine(...) .. " | " .. unitLine("target") .. " | " .. sceneLine()
				.. " | " .. restrictionLine(), true)
			if event ~= "ENCOUNTER_START" then
				-- The boss is dead and probably still your target. Can its name be asked
				-- for once the chat lock lifts? Tried now, then 1 s and 3 s later.
				askTarget(event .. "+0")
				C_Timer.After(1, function() askTarget(event .. "+1") end)
				C_Timer.After(3, function() askTarget(event .. "+3") end)
			end
		elseif event == "PLAYER_REGEN_ENABLED" then
			-- The game's own damage meter keeps secrets for a while after combat: read it
			-- now and at three delays.
			log(event .. " | " .. unitLine("target"))
			meterProbe("regen+0")
			for _, delay in ipairs({ 1, 3, 6 }) do
				C_Timer.After(delay, function() meterProbe("regen+" .. delay) end)
			end
		elseif event == "PLAYER_DEAD" then
			-- The recap can lag behind the death: read it now and at the delays SoulDex uses.
			log(event .. " " .. argsLine(...) .. " | " .. pvpLine("target"), true)
			log(recapLine("+0"), true)
			for _, delay in ipairs({ 0.3, 1, 2, 4 }) do
				C_Timer.After(delay, function() log(recapLine("+" .. delay), true) end)
			end
		elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
			log(event .. " " .. recapLine(event))
		elseif event == "PARTY_KILL" then
			-- Your own killing blows: are both GUIDs readable, and does the target's GUID give a name?
			local _, victim = ...
			log(event .. " " .. argsLine(...) .. " " .. try("playerGuid", UnitGUID, "player") .. " "
				.. try("victimInfo", function()
					if isSecret(victim) or type(victim) ~= "string" then return "<no guid>" end
					return GetPlayerInfoByGUID(victim)
				end) .. " | " .. pvpLine("target"), true)
		elseif event == "CHAT_MSG_COMBAT_HONOR_GAIN" then
			log(event .. " " .. argsLine(...) .. " format=" .. s(COMBATLOG_HONORGAIN) .. " noRank="
				.. s(COMBATLOG_HONORGAIN_NO_RANK) .. " | " .. pvpLine("target"), true)
		elseif event == "LOOT_OPENED" then
			log(event .. " " .. argsLine(...) .. " " .. try("lootSource1", GetLootSourceInfo, 1)
				.. " | " .. unitLine("target"))
		else
			log(event .. " " .. argsLine(...) .. " | " .. unitLine("target"),
				event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN")
		end
	end, ...)
	if not ok then log("handler error in " .. event .. ": " .. s(err), true) end
end)

-- Hover probe: when a unit tooltip is built, what can be read about the unit? Logs the
-- tooltip's own data (every plain field, the first three lines), what the tooltip says
-- its unit is, its first line of text, and the mouseover unit. One line every 2 seconds
-- at most, nothing in chat. Never calls SetUnit here: that would rebuild the tooltip.
local function fieldsOf(tbl)
	if isSecret(tbl) then return "<secret>" end
	if type(tbl) ~= "table" then return s(tbl) end
	local parts = {}
	local ok = pcall(function()
		for k, v in pairs(tbl) do
			if isSecret(v) or type(v) ~= "table" then
				parts[#parts + 1] = s(k) .. "=" .. s(v)
			end
		end
	end)
	if not ok then parts[#parts + 1] = "<pairs error>" end
	table.sort(parts)
	return "{" .. table.concat(parts, " ") .. "}"
end

-- Meter probe: the game's own damage meter (C_DamageMeter, what Details reads here).
-- Does it name the creatures hit by Drain Soul or Shadowburn, and when is that readable?
-- Two views of the current fight: "enemy damage taken" (each enemy, then who hit it with
-- what) and the player's own "damage done" (each spell, then whom it hit).
local METER_SPELLS = { [1120] = true, [17877] = true }
local MAX_SOURCES, MAX_SPELLS = 8, 10

local function deepFields(tbl)
	local out = fieldsOf(tbl)
	if isSecret(tbl) or type(tbl) ~= "table" then return out end
	pcall(function()
		for k, v in pairs(tbl) do
			if not isSecret(v) and type(v) == "table" and k ~= "combatSources" and k ~= "combatSpells" then
				out = out .. " " .. s(k) .. "=" .. fieldsOf(v)
				for k2, v2 in pairs(v) do
					if not isSecret(v2) and type(v2) == "table" then
						out = out .. " " .. s(k) .. "." .. s(k2) .. "=" .. fieldsOf(v2)
					end
				end
			end
		end
	end)
	return out
end

local function meterSpells(tag, label, sessionType, meterType, source, onlyMine)
	local guid, creatureID
	pcall(function() guid, creatureID = source.sourceGUID, source.sourceCreatureID end)
	local ok, detail = pcall(C_DamageMeter.GetCombatSessionSourceFromType, sessionType, meterType, guid, creatureID)
	if not ok or isSecret(detail) or type(detail) ~= "table" then
		log("meter(" .. tag .. ") " .. label .. " spells=" .. s(detail))
		return
	end
	local spells = detail.combatSpells
	if isSecret(spells) or type(spells) ~= "table" then
		log("meter(" .. tag .. ") " .. label .. " detail=" .. deepFields(detail) .. " combatSpells=" .. s(spells))
		return
	end
	local shown = 0
	for i = 1, #spells do
		local spell = spells[i]
		local id
		pcall(function() id = spell.spellID end)
		local mine = not isSecret(id) and METER_SPELLS[id]
		if mine or (not onlyMine and shown < MAX_SPELLS) or (isSecret(id) and shown < MAX_SPELLS) then
			shown = shown + 1
			log("meter(" .. tag .. ") " .. label .. " spell" .. i .. (mine and " SOULSPELL " or " ") .. deepFields(spell))
		end
	end
	log("meter(" .. tag .. ") " .. label .. " spells=" .. #spells .. " logged=" .. shown)
end

local function meterView(tag, viewName, sessionType, meterType, localOnly)
	local ok, session = pcall(C_DamageMeter.GetCombatSessionFromType, sessionType, meterType)
	if not ok or isSecret(session) or type(session) ~= "table" then
		log("meter(" .. tag .. ") " .. viewName .. " session=" .. s(session))
		return
	end
	local sources = session.combatSources
	if isSecret(sources) or type(sources) ~= "table" then
		log("meter(" .. tag .. ") " .. viewName .. " session=" .. fieldsOf(session) .. " combatSources=" .. s(sources))
		return
	end
	log("meter(" .. tag .. ") " .. viewName .. " session=" .. fieldsOf(session) .. " sources=" .. #sources)
	local shown = 0
	for i = 1, #sources do
		local source = sources[i]
		local isLocal
		pcall(function() isLocal = source.isLocalPlayer end)
		local wanted = not localOnly or isSecret(isLocal) or isLocal
		if wanted and shown < MAX_SOURCES then
			shown = shown + 1
			local label = viewName .. " source" .. i
			log("meter(" .. tag .. ") " .. label .. " " .. deepFields(source))
			meterSpells(tag, label, sessionType, meterType, source, not localOnly)
		end
	end
end

meterProbe = function(tag)
	if type(C_DamageMeter) ~= "table" then
		log("meter(" .. tag .. "): C_DamageMeter=" .. type(C_DamageMeter), true)
		return
	end
	local types, sessions = Enum and Enum.DamageMeterType, Enum and Enum.DamageMeterSessionType
	if type(types) ~= "table" or type(sessions) ~= "table" then
		log("meter(" .. tag .. "): enums missing " .. type(types) .. " " .. type(sessions), true)
		return
	end
	log("meter(" .. tag .. "): " .. try("available", C_DamageMeter.IsDamageMeterAvailable) .. " "
		.. try("sessions", function() return #C_DamageMeter.GetAvailableCombatSessions() end) .. " "
		.. try("instance", GetInstanceInfo) .. " | " .. restrictionLine(), tag == "manual")
	local ok, err = pcall(function()
		meterView(tag, "enemyTaken", sessions.Current, types.EnemyDamageTaken, false)
		meterView(tag, "myDamage", sessions.Current, types.DamageDone, true)
	end)
	if not ok then log("meter(" .. tag .. ") error: " .. s(err), true) end
end

local lastHover = 0
local function hoverProbe(tip, data)
	local now = GetTime()
	if now - lastHover < 2 then return end
	lastHover = now
	local parts = { "data=" .. fieldsOf(data) }
	if type(data) == "table" and not isSecret(data) then
		local lines = data.lines
		if type(lines) == "table" and not isSecret(lines) then
			parts[#parts + 1] = try("lineCount", function() return #lines end)
			for i = 1, 3 do
				if lines[i] ~= nil then parts[#parts + 1] = "line" .. i .. "=" .. fieldsOf(lines[i]) end
			end
		else
			parts[#parts + 1] = "lines=" .. s(lines)
		end
	end
	parts[#parts + 1] = try("tipGetUnit", function() return tip:GetUnit() end)
	parts[#parts + 1] = try("tipLine1", function()
		local fs = tip.TextLeft1 or _G[tip:GetName() .. "TextLeft1"]
		return fs and fs:GetText()
	end)
	parts[#parts + 1] = try("tipInfo", function()
		local info = tip:GetPrimaryTooltipInfo()
		return info and info.getterName, info and info.getterArgs and info.getterArgs[1]
	end)
	parts[#parts + 1] = try("isTarget", UnitIsUnit, "mouseover", "target")
	parts[#parts + 1] = try("nameplateText", function()
		local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("mouseover")
		local frame = plate and plate.UnitFrame
		return frame and frame.name and frame.name:GetText()
	end)
	log("hover: " .. table.concat(parts, " ") .. " | " .. unitLine("mouseover") .. " | "
		.. try("instance", GetInstanceInfo))
end

local function hoverHook(tip, data)
	local ok, err = pcall(hoverProbe, tip, data)
	if not ok then log("hover probe error: " .. s(err)) end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit ~= nil then
	local ok, err = pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit, hoverHook)
	log("hover probe: TooltipDataProcessor hook " .. s(ok) .. " " .. s(err))
elseif GameTooltip then
	local ok, err = pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", hoverHook)
	log("hover probe: OnTooltipSetUnit hook " .. s(ok) .. " " .. s(err))
end

SLASH_SOULDEXPROBE1 = "/sdprobe"
SlashCmdList["SOULDEXPROBE"] = function(msg)
	if msg == "clear" then
		wipe(SoulDexProbeLog)
		print(PREFIX .. "log cleared")
	elseif msg == "pvp" then
		-- Target (or hover) an enemy player, in the world and in a battleground.
		log(pvpLine("target"), true)
		log(pvpLine("mouseover"), true)
		log(pvpLine("player"), true)
		log(recapLine("manual"), true)
	elseif msg == "meter" then
		-- The game's damage meter for the current (or last) fight, read right now.
		meterProbe("manual")
	elseif msg == "recap" then
		log(recapLine("manual"), true)
	elseif msg == "target" then
		-- Everything known about the target right now (alive or dead), and one ask.
		log(unitLine("target"), true)
		log(tooltipLine("target"), true)
		log(sceneLine(), true)
		log(restrictionLine(), true)
		askTarget("manual")
	else
		apiReport()
		bagCheck("manual")
		print(PREFIX .. #SoulDexProbeLog .. " lines logged. /reload to save them to disk.")
	end
end

log("---- probe loaded ----", true)
