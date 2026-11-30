local _, ns = ...

-- Pure module: the capture window. A Drain Soul channel (or a Shadowburn cast) opens
-- a capture holding the target's details, read while it was alive; a new Soul Shard
-- that appears while a capture is live belongs to that target. No WoW API; time is
-- passed in as `now` (seconds).
--
-- A capture: { kind = "drainsoul"|"shadowburn", info = <target info>, castGUID,
--              started, expires, used, claim, stopped }
-- stopped: a Drain Soul whose channel is known to have ended.
-- claim is set by the caller once the capture's first shard is recorded: what any further
-- shard of the same capture gets (see owner).
-- info is the target's details, or { unknown = true, isPlayer = bool|nil } when the
-- name was hidden. info.guid (the target's GUID, when readable) tells targets apart;
-- where the GUID is hidden, info.epoch does: the caller's count of target changes when
-- the capture was read, set only when the spell is known to have gone to the target.

local Catch = {}
ns.Catch = Catch

Catch.STOP_GRACE = 3 -- seconds a shard may lag behind the end of the channel
Catch.MAX_LIFE = 20 -- a channel lasts at most 15 s; no capture outlives this
Catch.SHADOWBURN = 5 -- seconds Shadowburn's target has to die
-- Chain-casting (see chainCast): a channel this young can't have dropped a shard on a
-- damage tick yet (the first comes about 3 s in), and a target that dies has its channel
-- stopped well within SETTLE seconds of its shard (logged: up to 1.5 s).
Catch.NEW_CHANNEL = 1.5
Catch.SETTLE = 2.5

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

local function sameTarget(a, b)
	if a.guid ~= nil or b.guid ~= nil then
		return a.guid == b.guid
	end
	return a.epoch ~= nil and a.epoch == b.epoch
end

-- A hidden-name capture with no whisper out for its name: it can only ever record an
-- Unknown soul.
local function plainUnknown(c)
	return c.info.unknown == true and c.info.pend == nil
end

-- kind: "drainsoul" or "shadowburn"; info: the target (see above); castGUID may be nil.
function Window:startCapture(kind, info, castGUID, now)
	prune(self, now)
	local kept = {}
	for _, c in ipairs(self.captures) do
		if not sameTarget(c.info, info) then
			-- Only one channel runs at a time: an older one whose stop we missed ends now.
			-- A Shadowburn is no channel: its target keeps its own time to die.
			if c.kind == "drainsoul" then
				capAt(c, now + Catch.STOP_GRACE)
				c.stopped = true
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

-- The Drain Soul channel ended (target died, or the cast was broken). A nil castGUID on
-- either side matches.
function Window:channelStopped(castGUID, now)
	for _, c in ipairs(self.captures) do
		if c.kind == "drainsoul" and (castGUID == nil or c.castGUID == nil or c.castGUID == castGUID) then
			capAt(c, now + Catch.STOP_GRACE)
			c.stopped = true
		end
	end
end

-- A spell event whose unit or spell could not be read. A channel start we can't read may
-- be a new Drain Soul on an unknown target: drop everything. Anything else: end soon.
function Window:restricted(isChannelStart, now)
	if isChannelStart then
		self.captures = {}
		return
	end
	for _, c in ipairs(self.captures) do
		capAt(c, now + Catch.STOP_GRACE)
	end
end

-- The one live, unused capture, or nil. Two live unused captures on different targets
-- are ambiguous, so neither is returned (never a wrong name). The exception: captures
-- that can all only record an Unknown soul give the same result whichever is picked, so
-- the newest is returned.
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

-- Like current, but hands the capture out once: its first shard records the catch, and
-- any further one goes through owner. Unknown captures picked from several are all spent:
-- together they stood for one kill.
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

-- The capture a further shard belongs to: WoW: Forever's Drain Soul can drop a shard on a
-- damage tick as well as at the kill, so a capture whose first shard was claimed owns any
-- more that come while it is live. Only while it is the one live capture: beside another
-- target's capture, an extra shard could be either's (never a wrong name).
function Window:owner(now)
	prune(self, now)
	local c = self.captures[1]
	if #self.captures == 1 and c.used and c.claim ~= nil then
		return c
	end
	return nil
end

-- Chain-casting: a target dies and the next Drain Soul begins at once, so the dead one's
-- shard lands just after the new channel started, beside two captures (ambiguous for
-- current). It can't be the new target's tick shard (the channel is younger than
-- NEW_CHANNEL), and it isn't the new target's kill shard if that channel is still running
-- SETTLE seconds later (settleChain). Returns the pair to settle then, or nil when this
-- isn't that case: exactly two live unused captures, the older a Drain Soul whose channel
-- stopped, the newer a Drain Soul still channelling and at most NEW_CHANNEL old.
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

-- SETTLE seconds after chainCast: the earlier capture, now spent, when the new channel is
-- still running (its target was alive, so the shard was the earlier kill's); else nil
-- (the shard stays soulless, never a wrong name).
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
