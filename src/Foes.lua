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

local function without(text, at, stop)
	local rest = (text:sub(1, at - 1) .. " " .. text:sub(stop + 1)):gsub("^[%s,]+", ""):gsub("[%s,]+$", "")
	return Foes.text(rest)
end

function Foes.title(pvpName, fullName, firstName)
	if type(pvpName) ~= "string" or type(fullName) ~= "string" or fullName == "" then
		return nil
	end
	if pvpName == fullName or pvpName == firstName then
		return nil
	end
	local at, stop = pvpName:find(fullName, 1, true)
	if not at and type(firstName) == "string" and firstName ~= "" then
		at, stop = pvpName:find(firstName, 1, true)
	end
	if not at then
		return nil
	end
	return without(pvpName, at, stop)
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
