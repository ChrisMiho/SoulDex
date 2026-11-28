local _, ns = ...

-- Pure module: the diagnostic log (spec 6.7). Lines of text kept in a saved table, newest
-- last, for working out after a play session why a soul came out Unknown or a tooltip
-- showed no count. Every value is turned into text here, and a secret value never is:
-- the caller passes isReadable (false for a secret) and canIterate (whether a table may
-- be read), so the log can be handed the game's raw answers. No WoW API.

local Log = {}
ns.Log = Log

Log.MAX_LINES = 15000 -- lines kept; the oldest go first
Log.TRIM = 1000 -- lines dropped at once, so a full log is not rebuilt on every line
Log.MAX_TEXT = 120 -- characters kept of one string value
Log.MAX_FIELDS = 16 -- entries shown of one table value
Log.MAX_NOTE = 200 -- characters kept of a player's note

local function always()
	return true
end

-- Text for one value: "<secret>" for a secret, strings quoted with control characters
-- written as \<byte>, numbers with at most three decimals, tables one level deep.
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

-- "key=value key=value", keys sorted; "" for no fields.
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

-- The time at the front of a line: the clock ("21:04:11") and the game's uptime in
-- seconds with milliseconds, which orders lines within a second.
function Log.stamp(clock, uptime)
	return tostring(clock) .. " " .. string.format("%.3f", tonumber(uptime) or 0)
end

-- One line: "<stamp> <cat> <msg> <fields>".
function Log.line(stamp, cat, msg, fieldText)
	local line = stamp .. " " .. cat .. " " .. msg
	if fieldText and fieldText ~= "" then
		line = line .. " " .. fieldText
	end
	return line
end

-- Adds line to lines (in place); past MAX_LINES only the newest MAX_LINES - TRIM stay.
-- Returns lines.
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

-- The saved log made whole: { enabled = true|false|nil, lines = { <string>... } }.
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

-- Whether the log is on: the player's choice when they made one, else on for alpha,
-- unbuilt ("dev") and untagged test builds ("v1.7.0-21-g8f60850") only.
function Log.enabled(saved, version)
	if type(saved) == "table" and type(saved.enabled) == "boolean" then
		return saved.enabled
	end
	if type(version) ~= "string" then
		return false
	end
	return version == "dev" or version:find("alpha", 1, true) ~= nil or version:find("%-g%x+$") ~= nil
end

-- "/souldex log <arg>": "status" (no arg), "on", "off", "clear", or "mark" plus the note.
-- Anything else is "help".
function Log.parse(arg)
	arg = (arg or ""):match("^%s*(.-)%s*$")
	if arg == "" then
		return "status"
	end
	local word, rest = arg:match("^(%S+)%s*(.*)$")
	word = word:lower()
	if (word == "on" or word == "off" or word == "clear") and rest == "" then
		return word
	end
	if word == "mark" then
		return "mark", rest:sub(1, Log.MAX_NOTE)
	end
	return "help"
end

-- Lets a key through at most once every `seconds` (for lines that would repeat on every
-- frame, like a tooltip held over a unit).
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

-- The short form of an item or unit GUID: its last two parts, enough to tell shards apart.
function Log.shortGuid(guid)
	if type(guid) ~= "string" then
		return guid
	end
	return guid:match("([^-]+%-[^-]+)$") or guid
end
