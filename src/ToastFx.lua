local _, ns = ...

local ToastFx = {}
ns.ToastFx = ToastFx

ToastFx.ARRIVALS = { "plain", "capture" }
ToastFx.NAMES = { plain = "Plain", capture = "Capture" }

local MOTES = { 0, 2, 3, 5, 7, 9, 12, 16 }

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
