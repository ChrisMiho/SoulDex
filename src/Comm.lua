local _, ns = ...

local Comm = {}
ns.Comm = Comm

Comm.PREFIX = "SoulDex"
Comm.VERSION = 1
Comm.MAX_DEX_BYTES = 2000000

local TAB = "\t"

local function split(str, sep)
	local out, from = {}, 1
	while true do
		local i = str:find(sep, from, true)
		if not i then
			out[#out + 1] = str:sub(from)
			return out
		end
		out[#out + 1] = str:sub(from, i - 1)
		from = i + #sep
	end
end

local WHOLE = 255
local PIECE = WHOLE - 1
local FIRST, NEXT, LAST = "\001", "\002", "\003"

local function midLetter(str, i)
	local b = str:byte(i)
	return b ~= nil and b >= 128 and b < 192
end

function Comm.pieces(str)
	if type(str) ~= "string" or (#str <= WHOLE and not str:match("^[\001-\009]")) then
		return nil
	end
	local out, from = {}, 1
	while from <= #str do
		local to = math.min(#str, from + PIECE - 1)
		local cut = to
		while cut > from and cut < #str and midLetter(str, cut + 1) do
			cut = cut - 1
		end
		if cut == from and to > from then
			cut = to
		end
		out[#out + 1] = str:sub(from, cut)
		from = cut + 1
	end
	if #out == 1 then
		out[2] = ""
	end
	for i, piece in ipairs(out) do
		local mark = i == 1 and FIRST or (i == #out and LAST or NEXT)
		out[i] = mark .. piece
	end
	return out
end

local function clean(value)
	if value == nil then
		return ""
	end
	return (tostring(value):gsub("[\t\n\r|]", ""))
end

local MAX_INT = 999999999

local function int(n)
	n = tonumber(n) or 0
	if n ~= n or n < 0 then
		n = 0
	elseif n > MAX_INT then
		n = MAX_INT
	end
	return string.format("%d", math.floor(n))
end

local function parseInt(s)
	if type(s) ~= "string" or not s:match("^%d+$") or #s > 9 then
		return nil
	end
	return tonumber(s)
end

local function nilIfEmpty(s)
	if s == "" then
		return nil
	end
	return s
end

local function text(s)
	return nilIfEmpty(clean(s))
end

local function versionOk(field)
	return parseInt(field) == Comm.VERSION
end

function Comm.encodeSummary(s)
	return table.concat({ "S", int(Comm.VERSION), int(s.score), int(s.mobs), int(s.players), int(s.raids) }, TAB)
end

function Comm.decodeSummary(str)
	if type(str) ~= "string" then
		return nil
	end
	local f = split(str, TAB)
	if #f ~= 6 or f[1] ~= "S" or not versionOk(f[2]) then
		return nil
	end
	local score, mobs, players, raids = parseInt(f[3]), parseInt(f[4]), parseInt(f[5]), parseInt(f[6])
	if not (score and mobs and players and raids) then
		return nil
	end
	return { score = score, mobs = mobs, players = players, raids = raids }
end

function Comm.encodeRequest(kind)
	if kind ~= "Q" and kind ~= "R" and kind ~= "A" then
		return nil
	end
	return kind .. TAB .. int(Comm.VERSION)
end

function Comm.encodeComing(bytes)
	if type(bytes) ~= "number" or bytes ~= bytes or bytes < 0 or bytes > Comm.MAX_DEX_BYTES then
		return nil
	end
	return table.concat({ "W", int(Comm.VERSION), int(bytes) }, TAB)
end

function Comm.encodeVersion(version)
	if not ns.Version or not ns.Version.parse(version) then
		return nil
	end
	return table.concat({ "V", int(Comm.VERSION), version }, TAB)
end

local function sortedKeys(t)
	local keys = {}
	for k in pairs(t) do
		keys[#keys + 1] = k
	end
	table.sort(keys, function(a, b)
		if type(a) == type(b) then
			return a < b
		end
		return tostring(a) < tostring(b)
	end)
	return keys
end

function Comm.encodeDex(db)
	local lines = { "D" .. TAB .. int(Comm.VERSION) }
	local places = db.places or {}
	local mobs = db.mobs or {}
	for _, key in ipairs(sortedKeys(mobs)) do
		local m = mobs[key]
		local name = type(m) == "table" and clean(m.name or key) or ""
		if name ~= "" then
			local head = {
				"M", name, clean(m.classification), clean(m.creatureType), clean(m.family),
				int(m.minLevel), int(m.maxLevel), int(ns.Points.mobWorth(m)),
			}
			local zones = sortedKeys(m.places or {})
			if #zones == 0 then
				zones = { false }
			end
			for _, zone in ipairs(zones) do
				local line = { unpack(head) }
				if zone then
					line[#line + 1] = clean(zone)
					line[#line + 1] = clean((places[zone] or {}).group)
					line[#line + 1] = int(m.places[zone].count)
				else
					line[#line + 1] = ""
					line[#line + 1] = ""
					line[#line + 1] = "0"
				end
				lines[#lines + 1] = table.concat(line, TAB)
			end
		end
	end
	local players = db.players or {}
	for _, key in ipairs(sortedKeys(players)) do
		local p = players[key]
		local id, name = clean(key), type(p) == "table" and clean(p.name) or ""
		if id ~= "" and name ~= "" then
			lines[#lines + 1] = table.concat({
				"P", id, name, clean(p.class), clean(p.race), int(p.count), int(ns.Points.playerWorth(p)),
			}, TAB)
		end
	end
	local raids = db.raids or {}
	for _, id in ipairs(sortedKeys(raids)) do
		local r = raids[id]
		local name = type(r) == "table" and clean(r.name) or ""
		if name ~= "" and tonumber(id) then
			lines[#lines + 1] = table.concat({
				"X", int(id), int(r.instanceID), name, int(r.count), int(ns.Points.mobWorth(r)), r.known and "1" or "0",
			}, TAB)
		end
	end
	return table.concat(lines, "\n")
end

local function decodeMob(f, db)
	if #f ~= 11 then
		return false
	end
	local minLevel, maxLevel, points, count = parseInt(f[6]), parseInt(f[7]), parseInt(f[8]), parseInt(f[11])
	local name = text(f[2])
	if not name or not (minLevel and maxLevel and points and count) then
		return false
	end
	local classification = text(f[3])
	local key = ns.Dex.mobKey(db.mobs, name, classification)
	local entry = db.mobs[key]
	if not entry then
		entry = {
			name = name,
			classification = classification,
			creatureType = text(f[4]),
			family = text(f[5]),
			minLevel = minLevel ~= 0 and minLevel or nil,
			maxLevel = maxLevel ~= 0 and maxLevel or nil,
			points = points,
			places = {},
		}
		db.mobs[key] = entry
	end
	local zone = text(f[9])
	if zone then
		entry.places[zone] = { count = count }
		if not db.places[zone] then
			db.places[zone] = { group = text(f[10]) }
		end
	end
	return true
end

local function decodePlayer(f, db)
	if #f ~= 7 then
		return false
	end
	local count, points = parseInt(f[6]), parseInt(f[7])
	local key, name = text(f[2]), text(f[3])
	if not key or not name or not (count and points) then
		return false
	end
	db.players[key] = {
		name = name,
		class = text(f[4]),
		race = text(f[5]),
		count = count,
		points = points,
		places = {},
	}
	return true
end

local function decodeRaid(f, db)
	if #f ~= 7 then
		return false
	end
	local npcID, instanceID, count, points = parseInt(f[2]), parseInt(f[3]), parseInt(f[5]), parseInt(f[6])
	local name = text(f[4])
	if not name or not (npcID and instanceID and count and points) or (f[7] ~= "0" and f[7] ~= "1") then
		return false
	end
	db.raids[npcID] = {
		name = name,
		instanceID = instanceID,
		count = count,
		points = points,
		known = f[7] == "1",
	}
	return true
end

local decoders = { M = decodeMob, P = decodePlayer, X = decodeRaid }

function Comm.decodeDex(str)
	if type(str) ~= "string" then
		return nil
	end
	local lines = split(str, "\n")
	local head = split(lines[1], TAB)
	if #head ~= 2 or head[1] ~= "D" or not versionOk(head[2]) then
		return nil
	end
	local db = { mobs = {}, places = {}, players = {}, raids = {}, flat = true }
	for i = 2, #lines do
		local f = split(lines[i], TAB)
		local decode = decoders[f[1]]
		if not decode or not decode(f, db) then
			return nil
		end
	end
	return db
end

Comm.EPOCH = 1767225600

local function exact(n)
	if type(n) ~= "number" or n ~= n or n < 1 or n > MAX_INT or n ~= math.floor(n) then
		return nil
	end
	return string.format("%d", n)
end

local function wireTime(t)
	return type(t) == "number" and exact(t - Comm.EPOCH) or nil
end

local function readTime(s)
	local n = parseInt(s)
	if not n or n < 1 then
		return nil
	end
	return n + Comm.EPOCH
end

local function readId(s)
	local n = parseInt(s)
	return n and n >= 1 and n or nil
end

local function name(v)
	return type(v) == "string" and text(v) or nil
end

local function count(n)
	if type(n) ~= "number" or n ~= n or n < 1 or n ~= math.floor(n) then
		return "0"
	end
	return string.format("%d", math.min(n, MAX_INT))
end

local function bookLine(row)
	if type(row) ~= "table" then
		return nil
	end
	local id, target, posted = exact(row.id), name(row.target), wireTime(row.posted)
	if not (id and target and posted) then
		return nil
	end
	local claimer, claimedAt = "", "0"
	if row.claimedBy ~= nil or row.claimedAt ~= nil then
		claimer, claimedAt = name(row.claimedBy), wireTime(row.claimedAt)
		if not (claimer and claimedAt) then
			return nil
		end
	end
	local reason = type(row.reason) == "string" and clean(row.reason) or ""
	return table.concat({
		id, target, posted, reason, claimer, claimedAt,
		name(row.class) or "", count(row.level), name(row.race) or "", name(row.guild) or "",
		row.auto == true and "1" or "0", count(row.kills), wireTime(row.last) or "0",
	}, TAB)
end

Comm.bookLine = bookLine

function Comm.encodeBook(rows)
	local lines = { "B" .. TAB .. int(Comm.VERSION) }
	for _, row in ipairs(rows) do
		lines[#lines + 1] = bookLine(row)
	end
	return table.concat(lines, "\n")
end

local function readRow(f, from, fields)
	local id, target, posted = readId(f[from]), text(f[from + 1]), readTime(f[from + 2])
	if not (id and target and posted) then
		return nil
	end
	local row = { id = id, target = target, posted = posted, reason = text(f[from + 3]) }
	if fields == 13 then
		local level, kills, last = parseInt(f[from + 7]), parseInt(f[from + 11]), parseInt(f[from + 12])
		local auto = f[from + 10]
		if not (level and kills and last) or (auto ~= "0" and auto ~= "1") then
			return nil
		end
		row.class, row.race, row.guild = text(f[from + 6]), text(f[from + 8]), text(f[from + 9])
		row.level = level > 0 and level or nil
		row.kills = kills > 0 and kills or nil
		row.last = last > 0 and last + Comm.EPOCH or nil
		row.auto = auto == "1" or nil
	end
	if f[from + 4] ~= "" or f[from + 5] ~= "0" then
		row.claimedBy, row.claimedAt = text(f[from + 4]), readTime(f[from + 5])
		if not (row.claimedBy and row.claimedAt) then
			return nil
		end
	end
	return row
end

function Comm.decodeBook(str)
	if type(str) ~= "string" then
		return nil
	end
	local lines = split(str, "\n")
	local head = split(lines[1], TAB)
	if #head ~= 2 or head[1] ~= "B" or not versionOk(head[2]) then
		return nil
	end
	local rows = {}
	for i = 2, #lines do
		local f = split(lines[i], TAB)
		if #f ~= 6 and #f ~= 13 then
			return nil
		end
		local row = readRow(f, 1, #f)
		if not row then
			return nil
		end
		rows[#rows + 1] = row
	end
	return rows
end

function Comm.brokenLetters(str)
	if type(str) ~= "string" then
		return 0
	end
	local broken, i, n = 0, 1, #str
	while i <= n do
		local b = str:byte(i)
		if b < 128 then
			i = i + 1
		elseif b < 194 or b > 244 then
			broken = broken + 1
			i = i + 1
		else
			local need = b >= 240 and 3 or (b >= 224 and 2 or 1)
			local got = 0
			while got < need and midLetter(str, i + got + 1) do
				got = got + 1
			end
			if got < need then
				broken = broken + 1
			end
			i = i + got + 1
		end
	end
	return broken
end

function Comm.whyUnreadable(str)
	if type(str) ~= "string" then
		return nil
	end
	local kind = str:sub(1, 1)
	if (kind ~= "D" and kind ~= "B") or Comm.decode(str) then
		return nil
	end
	local lines = split(str, "\n")
	local function at(i, f)
		return { line = i, lines = #lines, record = f[1]:sub(1, 1), fields = #f, broken = Comm.brokenLetters(lines[i]) }
	end
	local head = split(lines[1], TAB)
	if #head ~= 2 or head[1] ~= kind or not versionOk(head[2]) then
		return at(1, head)
	end
	local db = { mobs = {}, places = {}, players = {}, raids = {}, flat = true }
	for i = 2, #lines do
		local f = split(lines[i], TAB)
		local ok
		if kind == "D" then
			local decode = decoders[f[1]]
			ok = decode and decode(f, db)
		else
			ok = (#f == 6 or #f == 13) and readRow(f, 1, #f)
		end
		if not ok then
			return at(i, f)
		end
	end
	return { line = 0, lines = #lines, broken = Comm.brokenLetters(str) }
end

function Comm.encodeRow(row)
	local line = bookLine(row)
	return line and ("U" .. TAB .. int(Comm.VERSION) .. TAB .. line) or nil
end

local function decodeRow(str)
	if str:find("\n", 1, true) then
		return nil
	end
	local f = split(str, TAB)
	if #f ~= 15 or f[1] ~= "U" or not versionOk(f[2]) then
		return nil
	end
	return readRow(f, 3, 13)
end

function Comm.encodeGone(id)
	local wire = exact(id)
	return wire and table.concat({ "X", int(Comm.VERSION), wire }, TAB) or nil
end

function Comm.encodeHash(rows, sum)
	return table.concat({ "H", int(Comm.VERSION), int(rows), int(sum) }, TAB)
end

local HASH_MOD = 999999937

local function lineHash(line)
	local s = 0
	for i = 1, #line do
		s = (s + line:byte(i) * ((i % 251) + 1)) % HASH_MOD
	end
	return s
end

function Comm.bookHash(rows)
	local n, sum = 0, 0
	for _, row in ipairs(type(rows) == "table" and rows or {}) do
		local line = type(row) == "table" and row.claimedBy == nil and bookLine(row)
		if line then
			n = n + 1
			sum = (sum + lineHash(line)) % HASH_MOD
		end
	end
	return n, sum
end

function Comm.encodeClaim(claim)
	if type(claim) ~= "table" then
		return nil
	end
	local id, poster, target = exact(claim.id), name(claim.poster), name(claim.target)
	local posted, claimer, claimedAt = wireTime(claim.posted), name(claim.claimedBy), wireTime(claim.claimedAt)
	if not (id and poster and target and posted and claimer and claimedAt) then
		return nil
	end
	return table.concat({ "C", int(Comm.VERSION), id, poster, target, posted, claimer, claimedAt }, TAB)
end

function Comm.decodeClaim(str)
	if type(str) ~= "string" then
		return nil
	end
	local f = split(str, TAB)
	if #f ~= 8 or f[1] ~= "C" or not versionOk(f[2]) then
		return nil
	end
	local claim = {
		id = readId(f[3]), poster = text(f[4]), target = text(f[5]), posted = readTime(f[6]),
		claimedBy = text(f[7]), claimedAt = readTime(f[8]),
	}
	if not (claim.id and claim.poster and claim.target and claim.posted and claim.claimedBy and claim.claimedAt) then
		return nil
	end
	return claim
end

function Comm.decode(str)
	if type(str) ~= "string" then
		return nil
	end
	local kind = str:sub(1, 1)
	if kind == "S" then
		local s = Comm.decodeSummary(str)
		if s then
			return "S", s
		end
	elseif kind == "Q" or kind == "R" or kind == "A" then
		local f = split(str, TAB)
		if #f == 2 and f[1] == kind and versionOk(f[2]) then
			return kind, true
		end
	elseif kind == "D" then
		local db = Comm.decodeDex(str)
		if db then
			return "D", db
		end
	elseif kind == "W" then
		local f = split(str, TAB)
		local bytes = #f == 3 and f[1] == "W" and versionOk(f[2]) and parseInt(f[3])
		if bytes and bytes <= Comm.MAX_DEX_BYTES then
			return "W", bytes
		end
	elseif kind == "V" then
		local f = split(str, TAB)
		if #f == 3 and f[1] == "V" and versionOk(f[2]) and ns.Version and ns.Version.parse(f[3]) then
			return "V", f[3]
		end
	elseif kind == "B" then
		local rows = Comm.decodeBook(str)
		if rows then
			return "B", rows
		end
	elseif kind == "C" then
		local claim = Comm.decodeClaim(str)
		if claim then
			return "C", claim
		end
	elseif kind == "U" then
		local row = decodeRow(str)
		if row then
			return "U", row
		end
	elseif kind == "X" then
		local f = split(str, TAB)
		local id = #f == 3 and f[1] == "X" and versionOk(f[2]) and readId(f[3])
		if id then
			return "X", id
		end
	elseif kind == "H" then
		local f = split(str, TAB)
		local n, sum = parseInt(f[3]), parseInt(f[4])
		if #f == 4 and f[1] == "H" and versionOk(f[2]) and n and sum then
			return "H", { count = n, sum = sum }
		end
	end
	return nil
end
