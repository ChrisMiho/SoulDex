local _, ns = ...

local Log = {}
ns.Log = Log

Log.MAX_LINES = 15000
Log.TRIM = 1000
Log.MAX_TEXT = 120
Log.MAX_FIELDS = 16
Log.MAX_NOTE = 200

local function always()
	return true
end

function Log.value(v, isReadable, canIterate, depth)
	isReadable, canIterate, depth = isReadable or always, canIterate or always, depth or 0
	if not isReadable(v) then
		return "<secret>"
	end
	local t = type(v)
	if t == "nil" or t == "boolean" then
		return tostring(v)
	elseif t == "number" then
		if v == math.floor(v) then
			return string.format("%d", v)
		end
		return (string.format("%.3f", v):gsub("0+$", ""))
	elseif t == "string" then
		if #v > Log.MAX_TEXT then
			v = v:sub(1, Log.MAX_TEXT) .. "..."
		end
		return '"' .. v:gsub("%c", function(c)
			return "\\" .. c:byte()
		end) .. '"'
	elseif t == "table" then
		if not canIterate(v) then
			return "<locked table>"
		end
		if depth >= 2 then
			return "{...}"
		end
		local keys = {}
		for k in pairs(v) do
			if isReadable(k) then
				keys[#keys + 1] = k
			end
		end
		table.sort(keys, function(a, b)
			return tostring(a) < tostring(b)
		end)
		local parts = {}
		for i, k in ipairs(keys) do
			if i > Log.MAX_FIELDS then
				parts[#parts + 1] = "..."
				break
			end
			local value = Log.value(v[k], isReadable, canIterate, depth + 1)
			parts[#parts + 1] = type(k) == "number" and value or (tostring(k) .. "=" .. value)
		end
		return "{" .. table.concat(parts, " ") .. "}"
	end
	return "<" .. t .. ">"
end

function Log.fields(fields, isReadable, canIterate)
	if type(fields) ~= "table" then
		return ""
	end
	local keys = {}
	for k in pairs(fields) do
		keys[#keys + 1] = tostring(k)
	end
	table.sort(keys)
	local parts = {}
	for _, k in ipairs(keys) do
		parts[#parts + 1] = k .. "=" .. Log.value(fields[k], isReadable, canIterate, 1)
	end
	return table.concat(parts, " ")
end

function Log.stamp(clock, uptime)
	return tostring(clock) .. " " .. string.format("%.3f", tonumber(uptime) or 0)
end

function Log.line(stamp, cat, msg, fieldText)
	local line = stamp .. " " .. cat .. " " .. msg
	if fieldText and fieldText ~= "" then
		line = line .. " " .. fieldText
	end
	return line
end

function Log.push(lines, line)
	lines[#lines + 1] = line
	if #lines > Log.MAX_LINES then
		local kept, from = {}, #lines - (Log.MAX_LINES - Log.TRIM) + 1
		for i = from, #lines do
			kept[#kept + 1] = lines[i]
		end
		for i = #lines, 1, -1 do
			lines[i] = nil
		end
		for i, l in ipairs(kept) do
			lines[i] = l
		end
	end
	return lines
end

function Log.normalise(saved)
	if type(saved) ~= "table" then
		saved = {}
	end
	if type(saved.lines) ~= "table" then
		saved.lines = {}
	end
	local clean = {}
	for _, l in ipairs(saved.lines) do
		if type(l) == "string" then
			clean[#clean + 1] = l
		end
	end
	saved.lines = clean
	if type(saved.enabled) ~= "boolean" then
		saved.enabled = nil
	end
	return saved
end

function Log.enabled(saved, version)
	if type(saved) == "table" and type(saved.enabled) == "boolean" then
		return saved.enabled
	end
	if type(version) ~= "string" then
		return false
	end
	return version == "dev" or version:find("alpha", 1, true) ~= nil or version:find("%-g%x+$") ~= nil
end

function Log.parse(arg)
	arg = (arg or ""):match("^%s*(.-)%s*$")
	if arg == "" then
		return "status"
	end
	local word, rest = arg:match("^(%S+)%s*(.*)$")
	word = word:lower()
	if (word == "on" or word == "off" or word == "clear" or word == "perf") and rest == "" then
		return word
	end
	if word == "mark" then
		return "mark", rest:sub(1, Log.MAX_NOTE)
	end
	return "help"
end

function Log.timeIt(clock, fn, runs)
	local start = clock()
	for _ = 1, runs do
		fn()
	end
	return (clock() - start) / runs
end

function Log.newThrottle(seconds)
	local last = {}
	return function(key, now)
		local at = last[key]
		if at and now - at < seconds then
			return false
		end
		last[key] = now
		return true
	end
end

function Log.shortGuid(guid)
	if type(guid) ~= "string" then
		return guid
	end
	return guid:match("([^-]+%-[^-]+)$") or guid
end
