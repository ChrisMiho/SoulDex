local _, ns = ...

local Catch = {}
ns.Catch = Catch

Catch.STOP_GRACE = 3
Catch.MAX_LIFE = 20
Catch.SHADOWBURN = 5
Catch.NEW_CHANNEL = 1.5
Catch.SETTLE = 2.5
Catch.ONE_SHARD = 2.5

local Window = {}
Window.__index = Window

function Catch.new()
	return setmetatable({ captures = {} }, Window)
end

local function live(c, now)
	return now <= c.expires and now <= c.started + Catch.MAX_LIFE
end

local function prune(self, now)
	local kept = {}
	for _, c in ipairs(self.captures) do
		if live(c, now) then
			kept[#kept + 1] = c
		end
	end
	self.captures = kept
end

local function capAt(c, t)
	if t < c.expires then
		c.expires = t
	end
end

local function stop(c, now)
	capAt(c, now + Catch.STOP_GRACE)
	if not c.stopped then
		c.stopped = true
		c.stoppedAt = now
	end
end

local function sameTarget(a, b)
	if a.guid ~= nil or b.guid ~= nil then
		return a.guid == b.guid
	end
	return a.epoch ~= nil and a.epoch == b.epoch
end

local function plainUnknown(c)
	return c.info.unknown == true and c.info.pend == nil
end

function Window:startCapture(kind, info, castGUID, now)
	prune(self, now)
	local kept = {}
	for _, c in ipairs(self.captures) do
		if not sameTarget(c.info, info) then
			if c.kind == "drainsoul" then
				stop(c, now)
			end
			kept[#kept + 1] = c
		end
	end
	local expires = now + Catch.MAX_LIFE
	if kind == "shadowburn" then
		expires = now + Catch.SHADOWBURN + Catch.STOP_GRACE
	end
	kept[#kept + 1] = { kind = kind, info = info, castGUID = castGUID, started = now, expires = expires }
	self.captures = kept
end

function Window:channelStopped(castGUID, now)
	for _, c in ipairs(self.captures) do
		if c.kind == "drainsoul" and (castGUID == nil or c.castGUID == nil or c.castGUID == castGUID) then
			stop(c, now)
		end
	end
end

function Window:restricted(isChannelStart, now)
	if isChannelStart then
		self.captures = {}
		return
	end
	for _, c in ipairs(self.captures) do
		capAt(c, now + Catch.STOP_GRACE)
	end
end

function Window:current(now)
	prune(self, now)
	local found, several, allUnknown = nil, false, true
	for _, c in ipairs(self.captures) do
		if not c.used then
			several = found ~= nil
			found = c
			allUnknown = allUnknown and plainUnknown(c)
		end
	end
	if several and not allUnknown then
		return nil
	end
	return found
end

function Window:take(now)
	local c = self:current(now)
	if c then
		for _, other in ipairs(self.captures) do
			if not other.used and plainUnknown(other) and plainUnknown(c) then
				other.used = true
			end
		end
		c.used = true
	end
	return c
end

function Window:owner(now)
	prune(self, now)
	local c = self.captures[1]
	if #self.captures == 1 and c.used and c.claim ~= nil then
		return c
	end
	return nil
end

function Window:chainCast(now)
	prune(self, now)
	local free = {}
	for _, c in ipairs(self.captures) do
		if not c.used then
			free[#free + 1] = c
		end
	end
	if #free ~= 2 then
		return nil
	end
	local old, new = free[1], free[2]
	if old.kind ~= "drainsoul" or not old.stopped or new.kind ~= "drainsoul" or new.stopped
		or now - new.started > Catch.NEW_CHANNEL or new.started < old.started then
		return nil
	end
	return { old = old, new = new, at = now }
end

function Window.settleChain(_, held, now)
	if type(held) ~= "table" or held.old.used or held.new.used or held.new.stopped then
		return nil
	end
	if now < held.at + Catch.SETTLE or not live(held.new, now) then
		return nil
	end
	held.old.used = true
	return held.old
end

function Window:pair(count, now)
	prune(self, now)
	local free = {}
	for _, c in ipairs(self.captures) do
		if c.used or c.kind ~= "drainsoul" or not c.stopped or c.stoppedAt - c.started >= Catch.ONE_SHARD then
			return nil
		end
		free[#free + 1] = c
	end
	if count < 2 or #free ~= count then
		return nil
	end
	for _, c in ipairs(free) do
		c.used = true
	end
	return free
end
