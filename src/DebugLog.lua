local _, ns = ...

local DebugLog = {}
ns.DebugLog = DebugLog

local Log = ns.Log
local saved
local early = {}
local on = true

local function isReadable(v)
	return not (issecretvalue and issecretvalue(v))
end

local function canIterate(t)
	if not canaccesstable then
		return true
	end
	local ok, yes = pcall(canaccesstable, t)
	return ok and isReadable(yes) and yes == true
end

local function call(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local result = { pcall(fn, ...) }
	if not result[1] then
		return nil
	end
	return unpack(result, 2, table.maxn(result))
end

local function stamp()
	return Log.stamp(call(date, "%H:%M:%S") or "?", call(GetTime) or 0)
end

function ns.logOn()
	return on
end

function ns.log(cat, msg, fields)
	if not on then
		return
	end
	local ok, line = pcall(function()
		return Log.line(stamp(), cat, msg, Log.fields(fields, isReadable, canIterate))
	end)
	if not ok then
		line = tostring(cat) .. " " .. tostring(msg) .. " <could not write: " .. tostring(line) .. ">"
	end
	Log.push(saved and saved.lines or early, line)
end
local log = ns.log

function DebugLog.unitReads(unit)
	local name, second = call(UnitName, unit)
	local guid = call(UnitGUID, unit)
	local reads = {
		exists = call(UnitExists, unit),
		name = name,
		second = second,
		guid = guid,
		player = call(UnitIsPlayer, unit),
		level = call(UnitLevel, unit),
		class = call(UnitClassification, unit),
		type = call(UnitCreatureType, unit),
		dead = call(UnitIsDead, unit),
		enemy = call(UnitCanAttack, "player", unit),
	}
	if C_Secrets then
		reads.idSecret = call(C_Secrets.ShouldUnitIdentityBeSecret, unit)
	end
	if isReadable(guid) and type(guid) == "string" and ns.Capture then
		reads.npc = ns.Capture.npcIdFromGuid(guid)
	end
	return reads
end

local function instanceReads()
	local name, kind, difficulty, difficultyName, _, _, _, id = call(GetInstanceInfo)
	return {
		instance = name,
		type = kind,
		difficulty = difficulty,
		difficultyName = difficultyName,
		id = id,
		zone = call(GetRealZoneText),
		subzone = call(GetSubZoneText),
		map = C_Map and call(C_Map.GetBestMapForUnit, "player"),
	}
end

function DebugLog.summary(db)
	if not on or type(db) ~= "table" then
		return
	end
	local shards, soulless, pending, unknownSouls = 0, 0, 0, 0
	for _, entry in pairs(type(db.shardSouls) == "table" and db.shardSouls or {}) do
		shards = shards + 1
		if type(entry) == "table" then
			if entry.pending then
				pending = pending + 1
			elseif entry.soul == false then
				soulless = soulless + 1
			elseif type(entry.soul) == "table" and entry.soul.unknown then
				unknownSouls = unknownSouls + 1
			end
		end
	end
	local unknownByZone = {}
	for zone, entry in pairs(type(db.unknown) == "table" and db.unknown or {}) do
		if type(entry) == "table" then
			unknownByZone[zone] = entry.count
		end
	end
	local mobs = 0
	for _ in pairs(type(db.mobs) == "table" and db.mobs or {}) do
		mobs = mobs + 1
	end
	log("sess", "dex", {
		shards = shards, soulless = soulless, pending = pending, unknownShards = unknownSouls, mobs = mobs,
	})
	log("sess", "unknown by zone", unknownByZone)
end

function DebugLog.load(sv)
	saved = Log.normalise(sv)
	on = Log.enabled(saved, ns.version)
	if on then
		for _, line in ipairs(early) do
			Log.push(saved.lines, line)
		end
		local version, build, _, interface = call(GetBuildInfo)
		log("sess", "---- session start ----", {
			addon = ns.version, client = version, build = build, interface = interface,
			locale = call(GetLocale), char = call(UnitName, "player"), realm = call(GetRealmName),
			level = call(UnitLevel, "player"), lines = #saved.lines,
		})
	end
	early = {}
	return saved
end

function DebugLog.isOn()
	return on == true
end

function DebugLog.setOn(value)
	if not saved then
		return
	end
	local action = value and "on" or "off"
	log("sess", "log switched " .. action .. " by the player")
	saved.enabled = value and true or false
	on = saved.enabled
	log("sess", "log switched " .. action .. " by the player")
end

local HELP = {
	"/souldex log - is the diagnostic log on, and how long is it",
	"/souldex log on | off - keep it or stop (also in the options; alpha builds keep it unless you turn it off)",
	"/souldex log mark <note> - put a note in it, like \"that last soul was wrong\"",
	"/souldex log clear - empty it",
	"/souldex log perf - how long a claim's totals take, and SoulDex's memory",
}

local PERF_RUNS = 5

local function entries(t)
	local n = 0
	for _ in pairs(type(t) == "table" and t or {}) do
		n = n + 1
	end
	return n
end

local function perf()
	local dex = ns.dex
	if not (dex and dex.changed and type(debugprofilestop) == "function") then
		ns.Print("SoulDex is still loading.")
		return
	end
	local function claim()
		dex:changed()
		dex:uniqueSouls()
		dex:score()
		if ns.Milestones then
			ns.Milestones.list(dex)
		end
		if ns.Friends and ns.Friends.summaryOf then
			ns.Friends.summaryOf(dex)
		end
		dex:score()
	end
	local garbage = collectgarbage("count")
	local ms = Log.timeIt(debugprofilestop, claim, PERF_RUNS)
	garbage = math.max(0, (collectgarbage("count") - garbage) / PERF_RUNS)
	call(UpdateAddOnMemoryUsage)
	local memory = call(C_AddOns and C_AddOns.GetAddOnMemoryUsage or GetAddOnMemoryUsage, "SoulDex")
	local db = dex.db
	ns.Print(string.format("A claim's totals take %.2f ms and leave %d KB of garbage, over %d mobs, %d raid souls"
		.. " and %d players.", ms, math.floor(garbage + 0.5), entries(db.mobs), entries(db.raids), entries(db.players)))
	if type(memory) == "number" and isReadable(memory) then
		ns.Print(string.format("SoulDex holds %d KB of memory.", math.floor(memory + 0.5)))
	end
end

function DebugLog.command(arg)
	if not saved then
		ns.Print("SoulDex is still loading.")
		return
	end
	local action, note = Log.parse(arg)
	if action == "on" or action == "off" then
		DebugLog.setOn(action == "on")
		if ns.Options and ns.Options.refresh then
			pcall(ns.Options.refresh)
		end
		ns.Print("Diagnostic log " .. action .. ".")
	elseif action == "clear" then
		saved.lines = {}
		log("sess", "log cleared by the player")
		ns.Print("Diagnostic log cleared.")
	elseif action == "mark" then
		if not on then
			ns.Print("The diagnostic log is off: /souldex log on to keep one.")
			return
		end
		log("MARK", note ~= "" and note or "(no note)", instanceReads())
		ns.Print("Noted in the diagnostic log.")
	elseif action == "perf" then
		perf()
	elseif action == "status" then
		ns.Print("Diagnostic log " .. (on and "on" or "off") .. ", " .. #saved.lines .. " lines. It is saved"
			.. " when you log out or /reload, in WTF\\Account\\<account>\\<realm>\\<character>"
			.. "\\SavedVariables\\SoulDex.lua.")
	else
		for _, line in ipairs(HELP) do
			ns.Print(line)
		end
	end
end

local handlers = {}

handlers.PLAYER_ENTERING_WORLD = function(isLogin, isReload)
	local reads = instanceReads()
	reads.login, reads.reload = isLogin, isReload
	log("zone", "entering world", reads)
end
handlers.ZONE_CHANGED_NEW_AREA = function()
	log("zone", "new area", instanceReads())
end
handlers.ENCOUNTER_START = function(id, name, difficulty, size)
	log("enc", "start", { id = id, name = name, difficulty = difficulty, size = size })
end
handlers.ENCOUNTER_END = function(id, name, difficulty, size, success)
	log("enc", "end", { id = id, name = name, difficulty = difficulty, size = size, success = success })
end
handlers.BOSS_KILL = function(id, name)
	log("enc", "boss kill", { id = id, name = name })
end
handlers.PLAYER_REGEN_DISABLED = function()
	log("fight", "combat starts")
end
handlers.PLAYER_REGEN_ENABLED = function()
	log("fight", "combat ends")
end
handlers.CHAT_MSG_COMBAT_XP_GAIN = function(text)
	log("xp", "gain", { text = text })
end
handlers.ADDON_RESTRICTION_STATE_CHANGED = function(...)
	log("lock", "restriction state", { args = { ... } })
end

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, ...)
	local fn = on and handlers[event]
	if fn then
		pcall(fn, ...)
	end
end)
for event in pairs(handlers) do
	pcall(frame.RegisterEvent, frame, event)
end
