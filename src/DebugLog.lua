-- The diagnostic log's game side (spec 6.7): the saved table (SoulDexLog, per character),
-- ns.log for every module to write to, "/souldex log", and lines for what happens around
-- a catch that SoulDex itself does not act on (zone, encounter, combat, target, XP).
-- Values go to ns.log raw: ns.Log turns each into text, and a secret one into "<secret>".
local _, ns = ...

local DebugLog = {}
ns.DebugLog = DebugLog

local Log = ns.Log
local saved -- SoulDexLog, once the saved variables are loaded
local early = {} -- lines from before then
local on = true -- decided at load; until then lines are kept in case it is on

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

-- fn(...) in protected mode; nothing when fn is missing or errors.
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

-- Whether lines are being kept (callers skip costly reads when not).
function ns.logOn()
	return on
end

-- Adds a line: cat (a short word), msg (literal text), fields (a table of raw values).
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

-- The raw reads of a unit that decide whether it can be named and counted.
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

-- What the dex holds that bears on Unknown souls: counted once a session, after loading.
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

-- Called with SoulDexLog when the saved variables are in (before the dex loads); returns
-- the table to keep as SoulDexLog.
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

-- Whether the log is keeping lines.
function DebugLog.isOn()
	return on == true
end

-- Turns the log on or off and remembers the choice (the options switch and
-- "/souldex log on|off"). Logged before off and after on, so the log shows both.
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
}

-- "/souldex log ..." (see Log.parse).
function DebugLog.command(arg)
	if not saved then
		ns.Print("SoulDex is still loading.")
		return
	end
	local action, note = Log.parse(arg)
	if action == "on" or action == "off" then
		DebugLog.setOn(action == "on")
		if ns.Options and ns.Options.refresh then
			pcall(ns.Options.refresh) -- the options switch follows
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

-- Events SoulDex does not act on, logged only. Each registered on its own: a client
-- without one keeps the rest.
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
