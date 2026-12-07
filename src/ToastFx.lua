local _, ns = ...

local ToastFx = {}
ns.ToastFx = ToastFx

ToastFx.ARRIVALS = { "plain", "capture" }
ToastFx.NAMES = { plain = "Plain", capture = "Capture" }

local MOTES = { 0, 2, 3, 5, 7, 9, 12, 16 }
local FLARE_SIZE, FLARE_ALPHA = 0.5, 0.8
local GLOW_GROW = 0.1
local INNER_RISE, INNER_FADE = 0.1, 0.3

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

function ToastFx.capture(rank)
	rank = ToastFx.rank(rank)
	if not rank or rank < 2 then
		return nil
	end
	return {
		kind = "capture",
		rank = rank,
		lights = 4 * rank,
		launch = 0.25,
		spread = 0.05 * rank,
		flightMin = 0.3,
		flightMax = 0.5,
		emblemIn = 0.3,
		glowPeak = 0.7 + 0.05 * rank,
		glowSize = 58 + 6 * rank,
		open = 0.8 + 0.05 * rank,
		openTime = 0.5 - 0.02 * rank,
		edge = 1 + 0.35 * rank,
		embers = 3 * rank,
		innerGlow = rank >= 7,
	}
end

function ToastFx.plan(arrival, rank, showing)
	if showing or ToastFx.arrival(arrival) ~= "capture" then
		return nil
	end
	return ToastFx.capture(rank)
end

function ToastFx.holdStart(plan)
	if not plan then
		return 0.3
	end
	return plan.open + plan.openTime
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
	if rank < 2 then
		zone = 0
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

function ToastFx.lights(plan, random)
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
	return 336 + (46 - 336) * eased, light.y + (27 - light.y) * eased, math.max(0, alpha)
end

function ToastFx.glowAt(plan, first, t)
	first = math.min(first, plan.glowPeak - GLOW_GROW)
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

local function ease(f)
	return 1 - (1 - f) * (1 - f)
end

local function unease(open)
	return 1 - math.sqrt(1 - open)
end

function ToastFx.openAt(plan, t)
	if not plan then
		return 1
	end
	return ease(clamp((t - plan.open) / plan.openTime))
end

function ToastFx.ghostAt(plan, t)
	if t <= 0 or ToastFx.openAt(plan, t) >= 1 then
		return nil
	end
	local grow = math.min(1, t / plan.emblemIn)
	return grow, grow
end

function ToastFx.flareAt(plan, first, t)
	local size, alpha = ToastFx.glowAt(plan, first, t)
	if not size or size <= 0 or alpha <= 0 then
		return nil
	end
	return size * FLARE_SIZE, alpha * FLARE_ALPHA
end

function ToastFx.edgeAt(plan, t)
	local open = ToastFx.openAt(plan, t)
	if open <= 0 or open >= 1 then
		return nil
	end
	return 330 * open, plan.edge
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
	for i = 1, plan.embers do
		local x = 60 + random() * 262
		embers[i] = {
			x = x,
			y = random() * 54,
			dx = -(6 + random() * 20),
			dy = -22 + random() * 30,
			time = 0.5 + random() * 0.6,
			born = plan.open + plan.openTime * unease(x / 330),
		}
	end
	return embers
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
