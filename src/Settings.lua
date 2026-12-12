local _, ns = ...

local Settings = {}
ns.Settings = Settings

Settings.DEFAULTS = {
	popup = true, sound = true, announce = true, greeting = true,
	unitTooltip = true, popupScale = 1, theme = "soulshard", noCastMacros = false,
	arrival = "capture", motes = true, bookChat = true, bookAuto = true,
	bookNear = true,
}

Settings.SCALE_MIN, Settings.SCALE_MAX, Settings.SCALE_STEP, Settings.SCALE_DEFAULT = 0.6, 1.6, 0.1, 1

function Settings.scale(value)
	local text, percent = nil, false
	if type(value) == "string" then
		text = value:match("^%s*(.-)%s*%%%s*$")
		percent = text ~= nil
		text = text or value
	end
	local n = tonumber(text or value)
	if not n or n ~= n or n <= 0 then
		return nil
	end
	if percent or n > 10 then
		n = n / 100
	end
	n = math.floor(n * 20 + 0.5) / 20
	return math.max(Settings.SCALE_MIN, math.min(Settings.SCALE_MAX, n))
end

function Settings.dragScale(from, w, h, dx, dy)
	if type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then
		return from
	end
	return Settings.scale(math.max(0.01, from * (1 + (dx / w + dy / h) / 2))) or from
end

Settings.SPLIT_MIN, Settings.SPLIT_MAX, Settings.SPLIT_DEFAULT = 124, 200, 124

function Settings.split(value)
	if type(value) ~= "number" or value ~= value then
		return Settings.SPLIT_DEFAULT
	end
	return math.max(Settings.SPLIT_MIN, math.min(Settings.SPLIT_MAX, math.floor(value + 0.5)))
end

function Settings.percent(scale)
	return math.floor(scale * 100 + 0.5) .. "%"
end

function Settings.normalise(t)
	local result = {}
	for key, default in pairs(Settings.DEFAULTS) do
		local value = nil
		if type(t) == "table" then
			value = t[key]
		end
		if type(default) == "number" then
			result[key] = Settings.scale(value) or default
		elseif key == "arrival" then
			local known = ns.ToastFx and ns.ToastFx.arrival(value)
			if known == "plain" and value ~= "plain" then
				known = nil
			end
			result[key] = known or default
		elseif type(default) == "string" then
			result[key] = ns.Themes and ns.Themes.id(value) or default
		elseif type(value) == "boolean" then
			result[key] = value
		else
			result[key] = default
		end
	end
	if type(t) == "table" and t.lookMoved == true then
		result.lookMoved = true
	end
	return result
end

function Settings.movePlain(t)
	if type(t) ~= "table" then
		return false
	end
	local moved = false
	if t.lookMoved ~= true then
		if t.arrival == "plain" then
			t.arrival, t.motes = "capture", true
			moved = true
		end
		t.lookMoved = true
	end
	return moved
end

function Settings.minimap(t)
	if type(t) ~= "table" then
		return {}
	end
	if t.hide ~= true then
		t.hide = nil
	end
	local pos = t.minimapPos
	if type(pos) ~= "number" or pos ~= pos or pos == math.huge or pos == -math.huge then
		t.minimapPos = nil
	else
		t.minimapPos = pos % 360
	end
	return t
end

local BARE = { options = true, help = true, version = true, reset = true, test = true, log = true, bounty = true }
local WITH_ARG = {
	add = true, remove = true, find = true, scale = true, log = true, test = true, bounty = true,
}

function Settings.parseCommand(msg)
	msg = (msg or ""):match("^%s*(.-)%s*$")
	if msg == "" then
		return "toggle"
	end
	local word, rest = msg:match("^(%S+)%s*(.*)$")
	word = word:lower()
	if BARE[word] and rest == "" then
		return word
	end
	if WITH_ARG[word] and rest ~= "" then
		return word, rest
	end
	return "help"
end
