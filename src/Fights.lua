local _, ns = ...

local Fights = {}
ns.Fights = Fights

Fights.TTL = 86400
Fights.CAP = 100
Fights.LINGER = 10

local COUNTS = { "fights", "wins", "losses", "blows" }
Fights.RANK_MAX = 48

local methods = {}
local meta = { __index = methods }

function Fights.key(name, realm)
	return name .. "-" .. (realm or "")
end

local function count(v)
	if type(v) == "number" and v >= 0 and v == v and v < math.huge then
		return math.floor(v)
	end
	return nil
end

local function stamp(v)
	return type(v) == "number" and v == v and v > 0 and v < math.huge and v or nil
end

local function add(target, source)
	for _, field in ipairs(COUNTS) do
		local n = count(source[field]) or 0
		if n > 0 then
			target[field] = (count(target[field]) or 0) + n
		end
	end
	local fought = stamp(source.fought) or stamp(source.last)
	if fought and (stamp(target.fought) or 0) < fought then
		target.fought = fought
	end
end

local function size(t)
	local n = 0
	for _ in pairs(t) do
		n = n + 1
	end
	return n
end

function Fights.purge(db, now)
	local pending = db.pendingFights
	local players = type(db.players) == "table" and db.players or {}
	local merged, expired, dropped = 0, 0, 0
	for key, p in pairs(pending) do
		local entry = players[key]
		if type(entry) == "table" then
			add(entry, p)
			pending[key] = nil
			merged = merged + 1
		elseif type(now) == "number" and (now - p.last > Fights.TTL or p.last > now + Fights.TTL) then
			pending[key] = nil
			expired = expired + 1
		end
	end
	while size(pending) > Fights.CAP do
		local oldestKey, oldest
		for key, p in pairs(pending) do
			if not oldest or p.last < oldest or (p.last == oldest and key < oldestKey) then
				oldestKey, oldest = key, p.last
			end
		end
		pending[oldestKey] = nil
		dropped = dropped + 1
	end
	return { merged = merged, expired = expired, dropped = dropped, pending = size(pending) }
end

function Fights.normalise(db, now)
	if type(db.pendingFights) ~= "table" then
		db.pendingFights = {}
	end
	local pending = db.pendingFights
	for key, p in pairs(pending) do
		if type(key) ~= "string" or type(p) ~= "table" or not stamp(p.last) or not count(p.fights) then
			pending[key] = nil
		else
			for _, field in ipairs({ "wins", "losses", "blows" }) do
				p[field] = count(p[field])
			end
			p.first = stamp(p.first)
		end
	end
	for _, entry in pairs(type(db.players) == "table" and db.players or {}) do
		if type(entry) == "table" then
			for _, field in ipairs(COUNTS) do
				entry[field] = count(entry[field])
			end
			entry.fought = stamp(entry.fought)
		end
	end
	return Fights.purge(db, now)
end

function Fights.new(db)
	if type(db.pendingFights) ~= "table" then
		db.pendingFights = {}
	end
	return setmetatable({ db = db, live = {}, closed = {} }, meta)
end

function methods:recordFor(key)
	local entry = type(self.db.players) == "table" and self.db.players[key]
	if type(entry) == "table" then
		return entry, "dex"
	end
	local p = self.db.pendingFights[key]
	if p then
		return p, "pending"
	end
	return nil
end

function methods:engage(info, now)
	local key = Fights.key(info.name, info.realm)
	local fight = self.live[key]
	local isNew = fight == nil
	if isNew then
		fight = { key = key, name = info.name, start = now }
		self.live[key] = fight
	end
	fight.last = now
	return fight, isNew
end

function methods:isLive(key)
	return self.live[key] ~= nil
end

function methods:liveCount()
	return size(self.live)
end

function methods:enemyDied(key, now)
	local fight = self.live[key]
	if fight then
		if fight.won then
			return nil
		end
		fight.won = true
		return "live"
	end
	local closed = self.closed[key]
	if closed and not closed.won and not closed.lost and now - closed.at <= Fights.LINGER then
		closed.won = true
		local record = self:recordFor(key)
		if record then
			record.wins = (count(record.wins) or 0) + 1
		end
		return "late"
	end
	return nil
end

function methods:playerDied()
	local only, n = nil, 0
	for key in pairs(self.live) do
		only, n = key, n + 1
	end
	if n == 1 then
		self.live[only].lost = true
		return only, n
	end
	return nil, n
end

function methods:commit(fight, now)
	local db = self.db
	local record, where = self:recordFor(fight.key)
	if not record then
		record = { name = fight.name, first = fight.start, fights = 0 }
		db.pendingFights[fight.key] = record
		where = "pending"
	end
	record.fights = (count(record.fights) or 0) + 1
	if fight.won then
		record.wins = (count(record.wins) or 0) + 1
	end
	if fight.lost then
		record.losses = (count(record.losses) or 0) + 1
	end
	if where == "dex" then
		record.fought = now
	else
		record.last = now
	end
	return where
end

function methods:close(now)
	local out = {}
	for key, fight in pairs(self.live) do
		local where = self:commit(fight, now)
		self.closed[key] = { at = now, won = fight.won, lost = fight.lost }
		out[#out + 1] = {
			key = key, where = where, won = fight.won or nil, lost = fight.lost or nil,
			seconds = now - (fight.start or now),
		}
	end
	self.live = {}
	for key, closed in pairs(self.closed) do
		if now - closed.at > Fights.LINGER then
			self.closed[key] = nil
		end
	end
	table.sort(out, function(a, b)
		return a.key < b.key
	end)
	local purged = #out > 0 and Fights.purge(self.db, now) or nil
	return out, purged
end

function methods:blow(key, name, now)
	local record, where = self:recordFor(key)
	if not record then
		record = { name = name, first = now, fights = 0, last = now }
		self.db.pendingFights[key] = record
		where = "pending"
	end
	record.blows = (count(record.blows) or 0) + 1
	if where == "pending" and (stamp(record.last) or 0) < now then
		record.last = now
	end
	return where, record.blows
end

function methods:claimed(key)
	local entry = type(self.db.players) == "table" and self.db.players[key]
	local p = self.db.pendingFights[key]
	if type(entry) ~= "table" or not p then
		return nil
	end
	add(entry, p)
	self.db.pendingFights[key] = nil
	return p
end

local function honorParts(text, format)
	if type(text) ~= "string" or type(format) ~= "string" then
		return nil
	end
	local at = format:find("%s", 1, true)
	if not at or format:find("%", 1, true) < at then
		return nil
	end
	local rest = format:sub(at + 2)
	local after = rest:match("^[^%%]*")
	if after == "" then
		return nil
	end
	local before = format:sub(1, at - 1)
	if text:sub(1, #before) ~= before then
		return nil
	end
	local stop = text:find(after, #before + 1, true)
	if not stop then
		return nil
	end
	local name = text:sub(#before + 1, stop - 1)
	if name == "" or name:find("[%s%p]") and not name:find("^[^%s]+%-[^%s]+$") then
		return nil
	end
	return name, stop + #after, rest:sub(#after + 1)
end

function Fights.honorName(text, format)
	return (honorParts(text, format))
end

function Fights.honorRank(text, format)
	local name, from, rest = honorParts(text, format)
	if not name or rest:sub(1, 2) ~= "%s" then
		return nil
	end
	local after = rest:sub(3):match("^[^%%]*")
	if after == "" then
		return nil
	end
	local stop = text:find(after, from, true)
	if not stop then
		return nil
	end
	local rank = text:sub(from, stop - 1)
	if rank == "" or #rank > Fights.RANK_MAX or rank:find("[%c|]") then
		return nil
	end
	return rank
end

function Fights.honorKill(text, formats)
	for _, format in ipairs(formats) do
		local name = Fights.honorName(text, format)
		if name then
			return name, Fights.honorRank(text, format)
		end
	end
	return nil
end

function Fights.spaced(name)
	if type(name) ~= "string" or not name:find("-", 1, true) then
		return nil
	end
	return (name:gsub("%-", " ", 1))
end

function Fights.summary(entry)
	local fights = type(entry) == "table" and count(entry.fights)
	if not fights or fights < 1 then
		return nil
	end
	return {
		fights = fights, wins = count(entry.wins) or 0, losses = count(entry.losses) or 0, fought = stamp(entry.fought),
	}
end
