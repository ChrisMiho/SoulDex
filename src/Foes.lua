local _, ns = ...

local Foes = {}
ns.Foes = Foes

Foes.SEEN_CAP = 500
Foes.TEXT_MAX = 48
Foes.RANKS = 14

function Foes.text(v)
	if type(v) ~= "string" then
		return nil
	end
	v = v:gsub("[%z\1-\31\127|]", ""):gsub(" +", " "):match("^ *(.-) *$")
	if v == "" or #v > Foes.TEXT_MAX then
		return nil
	end
	return v
end

function Foes.whole(v, max)
	if type(v) == "number" and v >= 1 and v == math.floor(v) and v <= (max or 999999999) then
		return v
	end
	return nil
end

function Foes.sex(v)
	return (v == 2 or v == 3) and v or nil
end

function Foes.rankKeys(level, faction, sex)
	if not Foes.whole(level, Foes.RANKS) then
		return nil
	end
	local side
	if faction == "Alliance" then
		side = "_1"
	elseif faction == "Horde" then
		side = "_0"
	else
		return nil
	end
	local key = "PVP_RANK_" .. (4 + level) .. side
	return key, sex == 3 and (key .. "_FEMALE") or nil
end

local function trimmed(text)
	return Foes.text((text:gsub("^[%s,]+", ""):gsub("[%s,]+$", "")))
end

local function before(pvpName, name)
	local rest = pvpName:sub(1, -#name - 1)
	if #name < #pvpName and pvpName:sub(-#name) == name and rest:match("[%s,]$") then
		return rest
	end
	return nil
end

local function after(pvpName, name)
	local rest = pvpName:sub(#name + 1)
	if #name < #pvpName and pvpName:sub(1, #name) == name and rest:match("^[%s,]") then
		return rest
	end
	return nil
end

function Foes.title(pvpName, fullName, firstName)
	if type(pvpName) ~= "string" or type(fullName) ~= "string" or fullName == "" then
		return nil
	end
	if pvpName == fullName or pvpName == firstName then
		return nil
	end
	local names = { fullName }
	if type(firstName) == "string" and firstName ~= "" then
		names[2] = firstName
	end
	for _, cut in ipairs({ before, after }) do
		for _, name in ipairs(names) do
			local rest = cut(pvpName, name)
			if rest then
				return trimmed(rest)
			end
		end
	end
	return nil
end

local seenMethods = {}
local seenMeta = { __index = seenMethods }

function Foes.newSeen(cap)
	return setmetatable({ list = {}, n = 0, seq = 0, cap = cap or Foes.SEEN_CAP }, seenMeta)
end

function seenMethods:note(guid, name, realm, class)
	if type(guid) ~= "string" or guid:sub(1, 7) ~= "Player-" or type(name) ~= "string" or name == "" then
		return nil
	end
	self.seq = self.seq + 1
	local row = self.list[guid]
	if not row then
		row = {}
		self.list[guid] = row
		self.n = self.n + 1
	end
	row.name, row.seq = name, self.seq
	row.realm = type(realm) == "string" and realm or row.realm
	row.class = type(class) == "string" and class or row.class
	while self.n > self.cap do
		local oldest, at
		for key, r in pairs(self.list) do
			if not at or r.seq < at then
				oldest, at = key, r.seq
			end
		end
		self.list[oldest] = nil
		self.n = self.n - 1
	end
	return row
end

function seenMethods:find(guid)
	if type(guid) ~= "string" then
		return nil
	end
	return self.list[guid]
end

Foes.seen = Foes.newSeen()

Foes.KILLERS_CAP = 50
Foes.KILLERS_TTL = 30 * 86400
Foes.RECAP_WINDOW = 30
Foes.RECAP_ROWS = 5
Foes.EPOCH_LIKE = 1000000000

local PLAYER_BIT, HOSTILE_BIT = 1024, 64

local RETRY = {
	["no recap"] = true, ["stale recap"] = true, ["old recap"] = true, ["row unreadable"] = true,
	["cannot date the recap"] = true, ["source unreadable"] = true, ["flags unreadable"] = true,
}

function Foes.retry(reason)
	return RETRY[reason] == true
end

local function hasBit(flags, bit)
	return math.floor(flags / bit) % 2 == 1
end

local function number(v)
	return type(v) == "number" and v == v and v > -math.huge and v < math.huge and v or nil
end

local function hid(row, field)
	return type(row.secret) == "table" and row.secret[field] == true
end

function Foes.killingRow(recap)
	for i, row in ipairs(recap.rows) do
		if type(row) ~= "table" or row.hidden or hid(row, "overkill") then
			return nil, i
		end
		if number(row.overkill) and row.overkill > 0 then
			return i
		end
	end
	return 1
end

local function near(died, stamp)
	for _, at in ipairs(type(died) == "table" and died or { died }) do
		if number(at) and math.abs(at - stamp) <= Foes.RECAP_WINDOW then
			return true
		end
	end
	return false
end

function Foes.decide(recap, seen, prev, died, me)
	local detail = {}
	if type(recap) ~= "table" or type(recap.rows) ~= "table" or #recap.rows == 0 then
		return nil, "no recap", detail
	end
	prev = type(prev) == "table" and prev or { unknown = true }
	detail.id = Foes.whole(recap.id)
	local at, blocked = Foes.killingRow(recap)
	detail.row = at or blocked
	local row = at and recap.rows[at]
	if type(row) ~= "table" or row.hidden then
		return nil, "row unreadable", detail
	end
	local stamp = number(row.timestamp)
	detail.stamp = stamp
	if (detail.id and detail.id == prev.id) or (stamp and stamp == prev.stamp) then
		return nil, "stale recap", detail
	end
	if stamp and stamp > Foes.EPOCH_LIKE then
		if not near(died, stamp) then
			return nil, "old recap", detail
		end
	elseif prev.unknown or not (detail.id or stamp) then
		return nil, "cannot date the recap", detail
	end
	if row.hideCaster == true or hid(row, "hideCaster") then
		return nil, "caster hidden", detail
	end
	local guid = row.sourceGUID
	if type(guid) ~= "string" then
		return nil, hid(row, "sourceGUID") and "source unreadable" or "no source", detail
	end
	if guid:sub(1, 7) ~= "Player-" then
		return nil, "not a player", detail
	end
	local flags = number(row.sourceFlags)
	if not flags or flags < 0 then
		return nil, "flags unreadable", detail
	end
	if not (hasBit(flags, PLAYER_BIT) and hasBit(flags, HOSTILE_BIT)) then
		return nil, "not a hostile player", detail
	end
	if type(me) ~= "string" or me == "" then
		return nil, "own GUID unreadable", detail
	end
	if guid == me then
		return nil, "yourself", detail
	end
	detail.guid = guid
	local known = type(seen) == "table" and seen:find(guid) or nil
	if not known then
		return nil, "killer never read", detail
	end
	return {
		guid = guid, name = known.name, realm = known.realm, class = known.class,
		key = known.name .. "-" .. (known.realm or ""),
	}, "named", detail
end

local function stampOf(v)
	return type(v) == "number" and v == v and v > 0 and v < math.huge and v or nil
end

local function named(v)
	return v ~= nil and Foes.text(v) == v
end

local function fold(entry, count, last)
	entry.deaths = (Foes.whole(entry.deaths) or 0) + count
	if last and (stampOf(entry.died) or 0) < last then
		entry.died = last
	end
end

function Foes.normaliseKillers(db, now)
	if type(db.killers) ~= "table" then
		db.killers = {}
	end
	local killers = db.killers
	local players = type(db.players) == "table" and db.players or {}
	local kept = {}
	for key, row in pairs(killers) do
		local ok = type(key) == "string" and type(row) == "table" and named(row.name)
			and Foes.whole(row.count) and stampOf(row.last)
		if not ok then
			killers[key] = nil
		elseif type(players[key]) == "table" then
			fold(players[key], row.count, row.last)
			killers[key] = nil
		elseif type(now) == "number" and (now - row.last > Foes.KILLERS_TTL or row.last > now + Foes.KILLERS_TTL) then
			killers[key] = nil
		else
			row.class = type(row.class) == "string" and row.class:match("^%u+$") and row.class or nil
			kept[#kept + 1] = key
		end
	end
	table.sort(kept, function(a, b)
		if killers[a].last ~= killers[b].last then
			return killers[a].last > killers[b].last
		end
		return a < b
	end)
	for i = Foes.KILLERS_CAP + 1, #kept do
		killers[kept[i]] = nil
	end
	return math.min(#kept, Foes.KILLERS_CAP)
end

function Foes.died(db, key, name, class, now)
	if type(key) ~= "string" or not named(name) or not stampOf(now) then
		return nil
	end
	local entry = type(db.players) == "table" and db.players[key]
	if type(entry) == "table" then
		fold(entry, 1, now)
		return "dex", entry.deaths
	end
	if type(db.killers) ~= "table" then
		db.killers = {}
	end
	local row = db.killers[key]
	if type(row) ~= "table" then
		row = { name = name, count = 0 }
		db.killers[key] = row
	end
	row.count = (Foes.whole(row.count) or 0) + 1
	row.last = now
	row.class = type(class) == "string" and class:match("^%u+$") and class or row.class
	Foes.normaliseKillers(db, now)
	return "remembered", row.count
end

function Foes.claimed(db, key)
	local entry = type(db.players) == "table" and db.players[key]
	local row = type(db.killers) == "table" and db.killers[key]
	if type(entry) ~= "table" or type(row) ~= "table" then
		return nil
	end
	db.killers[key] = nil
	local count = Foes.whole(row.count)
	if not count then
		return nil
	end
	fold(entry, count, stampOf(row.last))
	return count
end
