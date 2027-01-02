local _, ns = ...

local ToastFx = {}
ns.ToastFx = ToastFx

ToastFx.ARRIVALS = { "plain", "capture", "reel", "trace", "vortex", "circle" }
ToastFx.NAMES = {
	plain = "Plain",
	capture = "Capture",
	reel = "Cast and reel",
	trace = "Trace and pull",
	vortex = "Vortex",
	circle = "Circle and dive",
}

local MOTES = { 1, 2, 3, 5, 7, 9, 12, 16 }
local FLARE_SIZE, FLARE_ALPHA = 0.5, 0.8
local GLOW_GROW = 0.1
local INNER_RISE, INNER_FADE = 0.1, 0.3
local WIDTH = 330
local EMBLEM_X, EMBLEM_Y = 31, 27
local TILE = 54
local RING_TIME, RING_FROM, RING_TO, RING_ALPHA = 0.7, 30, 260, 0.9
local WASH_TIME, WASH_RISE = 0.6, 0.12
local SPARK_PEAK, SPARK_ALPHA = 0.15, 0.95
local HOLD = 4
local SEAL_SETTLE, SEAL_BEAT = 0.6, 1.6
local BOUNTY_RANK = 8
local SOUL_COUNT = { 3, 3, 3, 4, 4, 5, 5, 6 }
local SOUL_IN, SOUL_OUT = 0.06, 0.05
local BOUNTY = {
	claimer = {
		lights = 24, spread = 0.3, stamp = 0.9, glowSize = 96, edge = 3.8, embers = 12, flare = 110,
		rest = 0.5, pulse = 0.15, washPeak = 0.34, washTime = 1.8, hold = 5.5, echo = 0.18, rain = 28, inner = true,
	},
	poster = {
		lights = 8, spread = 0.1, stamp = 0.7, glowSize = 70, edge = 2.4, embers = 6, flare = 70,
		rest = 0.35, pulse = 0, washPeak = 0.18, washTime = 0.8, hold = HOLD,
	},
}

function ToastFx.arrival(value)
	if type(value) == "string" and ToastFx.NAMES[value] then
		return value
	end
	return "plain"
end

function ToastFx.name(id)
	return ToastFx.NAMES[ToastFx.arrival(id)]
end

function ToastFx.next(id, by)
	id = ToastFx.arrival(id)
	local count = #ToastFx.ARRIVALS
	local index = 1
	for i, arrival in ipairs(ToastFx.ARRIVALS) do
		if arrival == id then
			index = i
		end
	end
	return ToastFx.ARRIVALS[(index - 1 + (by or 1)) % count + 1]
end

function ToastFx.rank(value)
	local number = tonumber(value)
	if type(value) ~= "number" and type(value) ~= "string" then
		return nil
	end
	if not number or number ~= math.floor(number) or number < 1 or number > 8 then
		return nil
	end
	return number
end

local function newPlan(kind, rank, fields)
	rank = ToastFx.rank(rank)
	if not rank then
		return nil
	end
	local plan = fields(rank)
	plan.kind = kind
	plan.rank = rank
	plan.innerGlow = plan.innerGlow or false
	plan.done = plan.done or plan.open + plan.openTime
	return plan
end

local function pullBack(plan, rank, gap)
	plan.back = plan.open + plan.openTime + gap
	plan.hit = plan.back + 0.44
	plan.done = plan.hit
	plan.sparks[2] = { x = EMBLEM_X, y = EMBLEM_Y, at = plan.hit, time = 0.55, size = 44 + 12 * rank }
	if rank >= 5 then
		plan.ring = { at = plan.hit }
	end
	return plan
end

function ToastFx.capture(rank)
	return newPlan("capture", rank, function(r)
		return {
			lights = 4 * r,
			launch = 0.25,
			spread = 0.05 * r,
			flightMin = 0.3,
			flightMax = 0.5,
			emblemIn = 0.3,
			glowPeak = 0.7 + 0.05 * r,
			glowSize = 58 + 6 * r,
			open = 0.8 + 0.05 * r,
			openTime = 0.5 - 0.02 * r,
			edge = 1 + 0.35 * r,
			embers = 3 * r,
			innerGlow = r >= 7,
		}
	end)
end

function ToastFx.reel(rank)
	return newPlan("reel", rank, function(r)
		local open, openTime = 0.2, 0.5 - 0.015 * r
		local plan = {
			lights = math.max(1, 1 + 2 * (r - 2)),
			emblemIn = 0.2,
			tile = TILE,
			open = open,
			openTime = openTime,
			edge = 1 + 0.35 * r,
			embers = 2 * r,
			sparks = { { x = 322, y = EMBLEM_Y, at = open + openTime - 0.05, time = 0.4, size = 20 + 7 * r } },
		}
		pullBack(plan, r, 0.03)
		if r >= 7 then
			plan.wash = { at = plan.hit, peak = r == 8 and 0.28 or 0.16 }
		end
		return plan
	end)
end

function ToastFx.trace(rank)
	return newPlan("trace", rank, function(r)
		local open, openTime = 0.2, 0.62 - 0.02 * r
		return pullBack({
			lights = math.max(1, 1 + 2 * (r - 2)),
			emblemIn = 0.2,
			tile = TILE,
			linear = true,
			open = open,
			openTime = openTime,
			embers = 0,
			innerGlow = r >= 7,
			tracer = { length = (0.08 + 0.03 * r) * 303, time = openTime },
			sparks = { { x = 322, y = EMBLEM_Y, at = open + openTime - 0.03, time = 0.4, size = 22 + 8 * r } },
		}, r, 0.05)
	end)
end

function ToastFx.vortex(rank)
	return newPlan("vortex", rank, function(r)
		local open = 0.8 + 0.03 * r
		local sparks = {}
		if r >= 4 then
			sparks[1] = { x = EMBLEM_X, y = EMBLEM_Y, at = open - 0.1, time = 0.55, size = 36 + 10 * r }
		end
		local arcs = 2
		if r >= 7 then
			arcs = 4
		elseif r >= 5 then
			arcs = 3
		end
		return {
			lights = 3 * r,
			emblemIn = 0.45,
			open = open,
			openTime = 0.5 - 0.015 * r,
			edge = 1 + 0.35 * r,
			embers = 2 * r,
			sparks = sparks,
			arcs = arcs,
			turn = 3.1 - 0.3 * r,
			arcAlpha = 0.3 + 0.085 * r,
		}
	end)
end

function ToastFx.circle(rank)
	return newPlan("circle", rank, function(r)
		local dive, diveTime = 1.15 + 0.06 * r, 0.3
		local hit = dive + diveTime
		local plan = {
			lights = 0,
			souls = SOUL_COUNT[r],
			launch = 0.2,
			spread = 0.45,
			join = 0.5,
			orbit = 21,
			spin = 5.2,
			dive = dive,
			diveTime = diveTime,
			diveSpin = 7,
			emblemIn = 0.3,
			glowFrom = 0.7,
			glowPeak = hit,
			glowSize = 62 + 6 * r,
			open = hit + 0.05,
			openTime = 0.5 - 0.02 * r,
			edge = 1 + 0.35 * r,
			embers = 2 * r,
			innerGlow = r >= 7,
			sparks = { { x = EMBLEM_X, y = EMBLEM_Y, at = hit, time = 0.55, size = 44 + 12 * r } },
		}
		if r >= 5 then
			plan.ring = { at = hit }
		end
		return plan
	end)
end

function ToastFx.bounty(role)
	local b = BOUNTY[role] or BOUNTY.claimer
	return newPlan("bounty", BOUNTY_RANK, function()
		local stamp = b.stamp
		local plan = {
			lights = b.lights,
			launch = 0.15,
			spread = b.spread,
			flightMin = 0.3,
			flightMax = 0.45,
			emblemIn = 0.25,
			glowPeak = stamp - 0.05,
			glowSize = b.glowSize,
			open = stamp + 0.05,
			openTime = 0.4,
			edge = b.edge,
			embers = b.embers,
			innerGlow = b.inner == true,
			seal = { at = stamp, drop = 0.16, from = 3, size = 46, rest = b.rest, pulse = b.pulse },
			sparks = { { x = EMBLEM_X, y = EMBLEM_Y, at = stamp, time = 0.55, size = b.flare } },
			ring = { at = stamp },
			wash = { at = stamp, peak = b.washPeak, time = b.washTime },
			hold = b.hold,
		}
		plan.done = plan.open + plan.openTime
		if b.echo then
			plan.echo = { at = stamp + b.echo, time = 0.9 }
		end
		if b.rain then
			plan.rain = { count = b.rain, from = plan.done, over = b.hold - 0.5 }
		end
		return plan
	end)
end

local BUILDERS = {
	capture = ToastFx.capture,
	reel = ToastFx.reel,
	trace = ToastFx.trace,
	vortex = ToastFx.vortex,
	circle = ToastFx.circle,
}

function ToastFx.plan(arrival, rank, showing)
	local build = BUILDERS[ToastFx.arrival(arrival)]
	if showing or not build then
		return nil
	end
	return build(rank)
end

function ToastFx.holdStart(plan)
	if not plan then
		return 0.3
	end
	return plan.done
end

function ToastFx.holdTime(plan)
	return plan and plan.hold or HOLD
end

function ToastFx.motes(rank)
	rank = ToastFx.rank(rank)
	if not rank then
		return 0, 0
	end
	local zone = 1
	if rank < 4 then
		zone = 1 / 3
	end
	return MOTES[rank], zone
end

local function clamp(value)
	if value < 0 then
		return 0
	end
	if value > 1 then
		return 1
	end
	return value
end

local function side(random)
	if random() < 0.5 then
		return -1
	end
	return 1
end

local function captureLights(plan, random)
	local lights = {}
	for i = 1, plan.lights do
		lights[i] = {
			start = plan.launch + random() * plan.spread,
			time = plan.flightMin + random() * (plan.flightMax - plan.flightMin),
			y = -2 + random() * 58,
			length = 30 + random() * (14 + 9 * plan.rank),
			width = 1 + random() * 0.25 * plan.rank,
		}
	end
	return lights
end

local function soulLights(plan, random)
	local r = plan.rank
	local lights = {
		{
			start = plan.back,
			time = 0.45,
			x0 = 324,
			inside = true,
			y = EMBLEM_Y,
			x1 = 34,
			y1 = EMBLEM_Y,
			bend = 12 * side(random),
			length = 40 + 9 * r,
			width = 2 + 0.35 * r,
		},
	}
	for i = 2, plan.lights do
		lights[i] = {
			start = plan.back + random() * 0.15,
			time = 0.35 + random() * 0.15,
			x0 = WIDTH,
			inside = true,
			y = 4 + random() * 46,
			length = 20 + random() * (10 + 5 * r),
			width = 1,
		}
	end
	return lights
end

local function vortexLights(plan, random)
	local r = plan.rank
	local lights = {}
	for i = 1, plan.lights do
		local time = 0.35 + random() * 0.15
		local spread = math.max(0, plan.open - 0.1 - time - 0.25)
		lights[i] = {
			start = 0.25 + random() * spread,
			time = time,
			y = 2 + random() * 50,
			bend = (16 + random() * 4) * side(random),
			length = 26 + random() * (14 + 7 * r),
			width = 1 + random() * 0.2 * r,
		}
	end
	return lights
end

local LIGHTS = {
	capture = captureLights,
	reel = soulLights,
	trace = soulLights,
	vortex = vortexLights,
	bounty = captureLights,
	circle = function()
		return {}
	end,
}

function ToastFx.lights(plan, random)
	return LIGHTS[plan.kind](plan, random)
end

function ToastFx.souls(plan, random)
	local souls = {}
	for i = 1, plan.souls or 0 do
		souls[i] = {
			index = i,
			start = plan.launch + (i - 1) / plan.souls * plan.spread,
			x0 = 348 + random() * 24,
			y0 = 4 + random() * 46,
			bend = (8 + random() * 8) * side(random),
		}
	end
	return souls
end

function ToastFx.soulAt(plan, soul, t)
	local land = plan.dive + plan.diveTime
	if t < soul.start or t > land then
		return nil
	end
	local u = clamp((t - plan.dive) / plan.diveTime)
	local radius = plan.orbit * (1 - u) * (1 - u)
	local angle = -(plan.spin * t + plan.diveSpin * u * u) + (soul.index - 1) * 2 * math.pi / plan.souls
	local slotX = EMBLEM_X + radius * math.cos(angle)
	local slotY = EMBLEM_Y + radius * math.sin(angle)
	local q = clamp((t - soul.start) / plan.join)
	local e = q * q * (3 - 2 * q)
	local x = soul.x0 + (slotX - soul.x0) * e
	local y = soul.y0 + (slotY - soul.y0) * e + soul.bend * math.sin(math.pi * q) * (1 - e)
	local alpha = math.min(1, (t - soul.start) / SOUL_IN, (land - t) / SOUL_OUT)
	return x, y, math.sin(angle) * e, alpha
end

function ToastFx.heading(x0, y0, x1, y1)
	return math.atan2(y0 - y1, x1 - x0)
end

function ToastFx.firstArrival(lights)
	local first
	for _, light in ipairs(lights) do
		local arrival = light.start + light.time
		if not first or arrival < first then
			first = arrival
		end
	end
	return first or 0
end

function ToastFx.lightAt(light, t)
	if t < light.start or t > light.start + light.time then
		return nil
	end
	local p = clamp((t - light.start) / light.time)
	local eased = p * p
	local alpha = math.min(1, p / 0.12, (1 - p) / 0.12)
	local x0, x1, y1 = light.x0 or 336, light.x1 or 46, light.y1 or 27
	local y = light.y + (y1 - light.y) * eased + (light.bend or 0) * math.sin(math.pi * eased)
	local x = x0 + (x1 - x0) * eased
	local length = light.length
	if light.inside then
		length = math.min(length, WIDTH - x)
		if length < 1 then
			return nil
		end
	end
	return x, y, math.max(0, alpha), length
end

function ToastFx.glowAt(plan, first, t)
	if not plan.glowSize then
		return nil
	end
	first = plan.glowFrom or math.min(first, plan.glowPeak - GLOW_GROW)
	if t < first or t > plan.open + 0.15 then
		return nil
	end
	if t < plan.glowPeak then
		local grow = 1
		if plan.glowPeak > first then
			grow = clamp((t - first) / (plan.glowPeak - first))
		end
		return plan.glowSize * (0.4 + 0.6 * grow), grow
	end
	if t <= plan.open then
		return plan.glowSize, 1
	end
	local left = clamp(1 - (t - plan.open) / 0.15)
	return plan.glowSize * left, left
end

local function ease(plan, f)
	if plan.linear then
		return f
	end
	return 1 - (1 - f) * (1 - f)
end

local function unease(plan, open)
	if plan.linear then
		return open
	end
	return 1 - math.sqrt(1 - open)
end

local function revealFrom(plan)
	return plan.tile or 0
end

function ToastFx.openAt(plan, t)
	if not plan then
		return 1
	end
	return ease(plan, clamp((t - plan.open) / plan.openTime))
end

function ToastFx.alphaAt(plan, t)
	if not plan or not plan.tile then
		return 1
	end
	return math.min(1, t / plan.emblemIn)
end

function ToastFx.revealAt(plan, t)
	local open = ToastFx.openAt(plan, t)
	if not plan then
		return WIDTH
	end
	if not plan.tile and open <= 0 then
		return nil
	end
	local from = revealFrom(plan)
	return from + (WIDTH - from) * open
end

function ToastFx.ghostAt(plan, t)
	if not plan or plan.tile or t <= 0 or ToastFx.openAt(plan, t) >= 1 then
		return nil
	end
	local grow = math.min(1, t / plan.emblemIn)
	return grow, grow
end

function ToastFx.flareAt(plan, first, t)
	if plan.glowFrom then
		return nil
	end
	local size, alpha = ToastFx.glowAt(plan, first, t)
	if not size or size <= 0 or alpha <= 0 then
		return nil
	end
	return size * FLARE_SIZE, alpha * FLARE_ALPHA
end

function ToastFx.edgeAt(plan, t)
	if not plan or not plan.edge then
		return nil
	end
	local open = ToastFx.openAt(plan, t)
	if open <= 0 or open >= 1 then
		return nil
	end
	return ToastFx.revealAt(plan, t), plan.edge
end

function ToastFx.innerAt(plan, t)
	local since = t - ToastFx.holdStart(plan)
	if not plan.innerGlow or since < 0 or since > INNER_RISE + INNER_FADE then
		return nil
	end
	if since < INNER_RISE then
		return since / INNER_RISE
	end
	return math.max(0, 1 - (since - INNER_RISE) / INNER_FADE)
end

function ToastFx.embers(plan, random)
	local embers = {}
	local from = revealFrom(plan)
	for i = 1, plan.embers do
		local x = 60 + random() * 262
		embers[i] = {
			x = x,
			y = random() * 54,
			dx = -(6 + random() * 20),
			dy = -22 + random() * 30,
			time = 0.5 + random() * 0.6,
			born = plan.open + plan.openTime * unease(plan, (x - from) / (WIDTH - from)),
		}
	end
	local rain = plan.rain
	for _ = 1, rain and rain.count or 0 do
		embers[#embers + 1] = {
			x = 8 + random() * 314,
			y = -4,
			dx = -6 + random() * 12,
			dy = 40 + random() * 24,
			time = 0.9 + random() * 0.6,
			born = rain.from + random() * rain.over,
		}
	end
	return embers
end

function ToastFx.sparkAt(plan, index, t)
	local spark = plan.sparks and plan.sparks[index]
	if not spark or t < spark.at or t > spark.at + spark.time then
		return nil
	end
	local p = clamp((t - spark.at) / spark.time)
	local alpha
	if p < SPARK_PEAK then
		alpha = SPARK_ALPHA * p / SPARK_PEAK
	else
		alpha = SPARK_ALPHA * (1 - p) / (1 - SPARK_PEAK)
	end
	return spark.x, spark.y, spark.size * (0.2 + 0.8 * p), alpha
end

function ToastFx.ringAt(plan, t, index)
	local ring = plan.ring
	if index == 2 then
		ring = plan.echo
	end
	local time = ring and ring.time or RING_TIME
	if not ring or t < ring.at or t > ring.at + time then
		return nil
	end
	local p = clamp((t - ring.at) / time)
	return RING_FROM + (RING_TO - RING_FROM) * p, RING_ALPHA * (1 - p)
end

function ToastFx.washAt(plan, t)
	local wash = plan.wash
	local time = wash and wash.time or WASH_TIME
	if not wash or t < wash.at or t > wash.at + time then
		return nil
	end
	local p = clamp((t - wash.at) / time)
	if p < WASH_RISE then
		return wash.peak * p / WASH_RISE
	end
	return wash.peak * (1 - p) / (1 - WASH_RISE)
end

function ToastFx.sealAt(plan, t)
	local seal = plan.seal
	local from = seal and seal.at - seal.drop
	if not seal or t < from then
		return nil
	end
	if t < seal.at then
		local p = clamp((t - from) / seal.drop)
		return seal.size * (seal.from + (1 - seal.from) * p * p), p
	end
	local since = t - seal.at
	local settle = clamp(since / SEAL_SETTLE)
	local beat = seal.pulse * settle * math.sin(2 * math.pi * since / SEAL_BEAT)
	return seal.size, clamp(1 + (seal.rest - 1) * settle + beat)
end

function ToastFx.tracerAt(plan, t)
	local tracer = plan.tracer
	if not tracer or t < plan.open or t > plan.open + tracer.time then
		return nil
	end
	local p = clamp((t - plan.open) / tracer.time)
	local u = (WIDTH - TILE + tracer.length) * p
	local head = TILE + math.min(WIDTH - TILE, u)
	local length = head - (TILE + math.max(0, u - tracer.length))
	if length < 1 then
		return nil
	end
	return head, length, 1
end

function ToastFx.arcsAt(plan, t)
	if not plan.arcs or t < 0 then
		return nil
	end
	return plan.arcs, -2 * math.pi * t / plan.turn, plan.arcAlpha * math.min(1, t / plan.emblemIn)
end

function ToastFx.emberAt(ember, t)
	if t < ember.born or t > ember.born + ember.time then
		return nil
	end
	local p = clamp((t - ember.born) / ember.time)
	return ember.x + ember.dx * p, ember.y + ember.dy * p, 1 - p
end

function ToastFx.moteList(rank, random)
	local count, zone = ToastFx.motes(rank)
	local motes = {}
	for i = 1, count do
		local time = 4 + random() * 3
		motes[i] = {
			x = random() * 330 * zone,
			size = 1.5 + random() * 1.5,
			time = time,
			offset = random() * time,
			drift = (random() * 2 - 1) * 12,
			alpha = 0.4 + random() * 0.35,
		}
	end
	return motes
end

function ToastFx.moteAt(mote, t)
	local p = ((t + mote.offset) / mote.time) % 1
	local fade
	if p < 0.2 then
		fade = p / 0.2
	else
		fade = (1 - p) / 0.8
	end
	return mote.x + mote.drift * p, 59 - 66 * p, mote.alpha * fade
end
