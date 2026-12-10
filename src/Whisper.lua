local _, ns = ...

local Whisper = {}
ns.Whisper = Whisper

Whisper.MARKER = "SDX1"
Whisper.TIMEOUT = 60
Whisper.CEILING = 600
Whisper.MAX_NAME = 64
Whisper.BURST = 2
Whisper.WINDOW = 10

local PREFIX = Whisper.MARKER .. ":"

function Whisper.message(token)
	return PREFIX .. token .. ":%t"
end

function Whisper.isMarker(text)
	return type(text) == "string" and text:sub(1, #PREFIX) == PREFIX
end

local function validName(name)
	return name ~= ""
		and #name <= Whisper.MAX_NAME
		and name ~= "%t"
		and not name:find("[:|%c{}]")
end

function Whisper.stripMarkers(name)
	return (name:gsub("{[^{}]*}", ""):match("^%s*(.-)%s*$"))
end

function Whisper.parse(text)
	if not Whisper.isMarker(text) then
		return nil, nil
	end
	local token, rest = text:match("^" .. PREFIX .. "([^:]+):(.*)$")
	if not token then
		return nil, nil
	end
	rest = Whisper.stripMarkers(rest)
	if validName(rest) then
		return token, rest
	end
	return token, nil
end

local function mergeMob(into, from)
	for _, field in ipairs({ "classification", "creatureType", "family" }) do
		if into[field] == nil then
			into[field] = from[field]
		end
	end
	local function lower(a, b)
		return (a and b) and math.min(a, b) or a or b
	end
	local function higher(a, b)
		return (a and b) and math.max(a, b) or a or b
	end
	into.points = higher(into.points, from.points)
	into.first, into.last = lower(into.first, from.first), higher(into.last, from.last)
	into.minLevel, into.maxLevel = lower(into.minLevel, from.minLevel), higher(into.maxLevel, from.maxLevel)
	if from.bonus then
		into.bonus = (into.bonus or 0) + from.bonus
	end
	if type(into.places) ~= "table" then
		into.places = {}
	end
	for zone, p in pairs(type(from.places) == "table" and from.places or {}) do
		local q = into.places[zone]
		if type(q) ~= "table" or type(p) ~= "table" then
			into.places[zone] = q or p
		else
			q.count = (q.count or 0) + (p.count or 0)
			q.first, q.last = lower(q.first, p.first), higher(q.last, p.last)
		end
	end
end

function Whisper.repairNames(db)
	local fixed = 0
	local function clean(name)
		if type(name) == "string" and name:find("{", 1, true) then
			local stripped = Whisper.stripMarkers(name)
			if stripped ~= name and validName(stripped) then
				return stripped
			end
		end
	end
	if type(db.mobs) == "table" then
		local renames = {}
		for key, entry in pairs(db.mobs) do
			local name = type(entry) == "table" and clean(key)
			if name then
				renames[key] = name
			end
		end
		for key, name in pairs(renames) do
			local entry = db.mobs[key]
			db.mobs[key] = nil
			entry.name = name
			if type(db.mobs[name]) == "table" then
				mergeMob(db.mobs[name], entry)
			else
				db.mobs[name] = entry
			end
			fixed = fixed + 1
		end
	end
	if type(db.raids) == "table" then
		for _, entry in pairs(db.raids) do
			local name = type(entry) == "table" and clean(entry.name)
			if name then
				entry.name = name
				fixed = fixed + 1
			end
		end
	end
	if type(db.shardSouls) == "table" then
		for _, entry in pairs(db.shardSouls) do
			local soul = type(entry) == "table" and entry.soul
			local name = type(soul) == "table" and clean(soul.name)
			if name then
				soul.name = name
				fixed = fixed + 1
			end
		end
	end
	return fixed
end

local function onTarget(s, noCastMacros)
	return noCastMacros == true or (s.mouseoverOther == false and s.focusOther == false)
end

function Whisper.shouldAsk(s, noCastMacros)
	return s.nameHidden == true
		and s.hasTarget == true
		and onTarget(s, noCastMacros)
		and s.chatLocked == false
		and s.afk == false
		and s.dnd == false
end

function Whisper.shouldDefer(s, noCastMacros)
	return s.nameHidden == true
		and s.hasTarget == true
		and onTarget(s, noCastMacros)
		and s.chatLocked == true
		and s.afk ~= true
		and s.dnd ~= true
end

function Whisper.lateStep(heldEpoch, epochNow, s)
	if heldEpoch == nil or heldEpoch ~= epochNow or s.hasTarget ~= true then
		return "fail"
	end
	if s.chatLocked ~= false or s.afk ~= false or s.dnd ~= false then
		return "wait"
	end
	return "send"
end

function Whisper.sendWait(times, now)
	local oldest = times[#times - Whisper.BURST + 1]
	if not oldest then
		return 0
	end
	return math.max(0, oldest + Whisper.WINDOW - now)
end

local Queue = {}
Queue.__index = Queue

function Whisper.newQueue()
	return setmetatable({ entries = {}, n = 0 }, Queue)
end

function Queue:add(pend, now)
	self.n = self.n + 1
	local token = string.format("%05x%x", math.floor((now or 0) * 1000) % 0x100000, self.n)
	pend.token = token
	self.entries[token] = { pend = pend, sentAt = now, waited = 0, last = now, seq = self.n }
	return token
end

function Queue:get(token)
	local e = self.entries[token]
	return e and e.pend or nil
end

function Queue:remove(token)
	local e = self.entries[token]
	if not e then
		return nil
	end
	self.entries[token] = nil
	return e.pend
end

function Queue:count()
	local n = 0
	for _ in pairs(self.entries) do
		n = n + 1
	end
	return n
end

function Queue:tick(now, restricted)
	local gone = {}
	for token, e in pairs(self.entries) do
		if not restricted then
			e.waited = e.waited + (now - e.last)
		end
		e.last = now
		if e.waited >= Whisper.TIMEOUT or now - e.sentAt >= Whisper.CEILING then
			gone[#gone + 1] = e
			self.entries[token] = nil
		end
	end
	table.sort(gone, function(a, b)
		return a.seq < b.seq
	end)
	local expired = {}
	for i, e in ipairs(gone) do
		expired[i] = e.pend
	end
	return expired
end
