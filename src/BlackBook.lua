local _, ns = ...

local BlackBook = {}
ns.BlackBook = BlackBook

BlackBook.EPOCH = 1767225600
BlackBook.MAX_OPEN = 15
BlackBook.MAX_AUTO = 180
BlackBook.MAX_TROPHIES = 100
BlackBook.REASON_MAX = 40
BlackBook.NAME_MAX = 48
BlackBook.SHARE_CLAIMED = 14 * 86400
BlackBook.FRESH = 600
BlackBook.AHEAD = 600
BlackBook.MAX_ID = 999999999
BlackBook.MAX_SUGGESTIONS = 50
BlackBook.OWN = 3
BlackBook.RACE_MAX = 32

local TIMES = "\195\151"

function BlackBook.key(poster, id)
	return poster .. ":" .. id
end

function BlackBook.cleanName(text)
	if type(text) ~= "string" then
		return nil
	end
	text = text:gsub("%-.*$", ""):match("^%s*(.-)%s*$"):gsub(" +", " ")
	if text == "" or #text > BlackBook.NAME_MAX or not text:match("^[%a\128-\255 ]+$") then
		return nil
	end
	local _, spaces = text:gsub(" ", "")
	if spaces > 1 then
		return nil
	end
	return ns.Friends.normalise(text)
end

local cleanName = BlackBook.cleanName

local function cleanText(text, max)
	if type(text) ~= "string" then
		return nil
	end
	text = text:gsub("[\t\n\r]", " "):gsub("[%z\1-\31\127|{}]", ""):gsub(" +", " "):match("^ *(.-) *$")
	if #text > max then
		local cut = max
		while cut > 0 and text:byte(cut + 1) >= 128 and text:byte(cut + 1) < 192 do
			cut = cut - 1
		end
		text = text:sub(1, cut):match("^(.-) *$")
	end
	if text == "" then
		return nil
	end
	return text
end

function BlackBook.cleanReason(text)
	return cleanText(text, BlackBook.REASON_MAX)
end

local function stamp(v)
	return type(v) == "number" and v == v and v > 0 and v < math.huge and v or nil
end

local function validId(v)
	return type(v) == "number" and v >= 1 and v <= BlackBook.MAX_ID and v == math.floor(v)
end

local function validClass(v)
	return type(v) == "string" and v:match("^%u+$") ~= nil and v or nil
end

local function validRace(v)
	if type(v) ~= "string" or #v > BlackBook.RACE_MAX then
		return nil
	end
	if v:match("^[%a\128-\255 ]+$") and not v:match("^ ") and not v:match(" $") and not v:match("  ") then
		return v
	end
	return nil
end

local DETAILS = { "class", "level", "race", "guild", "kills", "last", "auto" }

function BlackBook.cleanDetails(t)
	local out = {}
	if type(t) ~= "table" then
		return out
	end
	out.class = validClass(t.class)
	local level = t.level
	if type(level) == "number" and level >= 1 and level <= 255 and level == math.floor(level) then
		out.level = level
	end
	out.race = validRace(t.race)
	out.guild = cleanText(t.guild, BlackBook.NAME_MAX)
	local kills = t.kills
	if type(kills) == "number" and kills >= 1 and kills < math.huge and kills == math.floor(kills) then
		out.kills = kills
	end
	out.last = stamp(t.last)
	if t.auto == true then
		out.auto = true
	end
	return out
end

local function cleanRow(row, poster)
	if type(row) ~= "table" or not validId(row.id) then
		return nil
	end
	local target, posted = cleanName(row.target), stamp(row.posted)
	poster = cleanName(poster or row.poster)
	if not (target and posted and poster) then
		return nil
	end
	local out = {
		id = row.id, target = target, poster = poster, posted = posted,
		reason = BlackBook.cleanReason(row.reason),
	}
	for field, value in pairs(BlackBook.cleanDetails(row)) do
		out[field] = value
	end
	if row.claimedBy ~= nil or row.claimedAt ~= nil then
		local by, at = cleanName(row.claimedBy), stamp(row.claimedAt)
		if not (by and at and at > posted) then
			return nil
		end
		out.claimedBy, out.claimedAt = by, at
	end
	if row.told == true then
		out.told = true
	end
	return out
end

local FIELDS = {
	"id", "target", "poster", "posted", "reason", "class", "level", "race", "guild", "kills", "last", "auto",
	"claimedBy", "claimedAt", "told",
}

function BlackBook.normalise(book)
	if type(book) ~= "table" then
		book = {}
	end
	if type(book.list) ~= "table" then
		book.list = {}
	end
	local bad = {}
	for key, row in pairs(book.list) do
		local clean = cleanRow(row)
		if clean and key == BlackBook.key(clean.poster, clean.id) then
			for field in pairs(row) do
				row[field] = nil
			end
			for _, field in ipairs(FIELDS) do
				row[field] = clean[field]
			end
		else
			bad[#bad + 1] = key
		end
	end
	for _, key in ipairs(bad) do
		book.list[key] = nil
	end
	return book
end

local function sorted(book, keep, before)
	local out = {}
	for _, b in pairs(book.list) do
		if keep(b) then
			out[#out + 1] = b
		end
	end
	table.sort(out, before)
	return out
end

local function byNewest(field)
	return function(a, b)
		if a[field] ~= b[field] then
			return a[field] > b[field]
		elseif a.target ~= b.target then
			return a.target < b.target
		elseif a.poster ~= b.poster then
			return a.poster < b.poster
		end
		return a.id > b.id
	end
end

function BlackBook.open(book)
	return sorted(book, function(b)
		return b.claimedBy == nil
	end, byNewest("posted"))
end

function BlackBook.claimed(book)
	return sorted(book, function(b)
		return b.claimedBy ~= nil
	end, byNewest("claimedAt"))
end

function BlackBook.openFor(book, target)
	target = cleanName(target)
	if not target then
		return {}
	end
	return sorted(book, function(b)
		return b.claimedBy == nil and b.target == target
	end, function(a, b)
		if a.posted ~= b.posted then
			return a.posted < b.posted
		end
		return a.poster < b.poster
	end)
end

function BlackBook.hasOpen(book, target)
	for _, b in pairs(book.list) do
		if b.claimedBy == nil and b.target == target then
			return true
		end
	end
	return false
end

local function countOpen(book, poster, auto)
	local n = 0
	for _, b in pairs(book.list) do
		if b.poster == poster and b.claimedBy == nil and (b.auto == true) == auto then
			n = n + 1
		end
	end
	return n
end

function BlackBook.openCount(book, poster)
	return countOpen(book, poster, false)
end

function BlackBook.autoCount(book, poster)
	return countOpen(book, poster, true)
end

local function ownOpen(book, me, target)
	local found, last = nil, 0
	for _, b in pairs(book.list) do
		if b.poster == me then
			if b.claimedBy == nil and b.target == target and (not found or b.id < found.id) then
				found = b
			end
			last = math.max(last, b.id)
		end
	end
	return found, last
end

local function nextId(now, last)
	local id = math.max(1, math.floor(now) - BlackBook.EPOCH, last + 1)
	if id > BlackBook.MAX_ID then
		return nil
	end
	return id
end

local function newRow(book, me, target, id, now, reason, details)
	local bounty = {
		id = id, target = target, poster = me, posted = now,
		reason = BlackBook.cleanReason(reason),
	}
	for field, value in pairs(BlackBook.cleanDetails(details)) do
		bounty[field] = value
	end
	book.list[BlackBook.key(me, id)] = bounty
	return bounty
end

function BlackBook.post(book, me, target, now, reason, details)
	me, target = cleanName(me), cleanName(target)
	if not (me and target and stamp(now)) then
		return nil, "name"
	end
	if target == me then
		return nil, "self"
	end
	local found, last = ownOpen(book, me, target)
	if found then
		return nil, "duplicate"
	end
	if BlackBook.openCount(book, me) >= BlackBook.MAX_OPEN then
		return nil, "limit"
	end
	local id = nextId(now, last)
	if not id then
		return nil, "limit"
	end
	local d = BlackBook.cleanDetails(details)
	d.auto = nil
	return newRow(book, me, target, id, now, reason, d)
end

function BlackBook.wanted(book)
	local byTarget = {}
	for _, b in pairs(book.list) do
		if b.claimedBy == nil and type(b.kills) == "number" and b.kills >= 1 then
			local t = byTarget[b.target]
			if not t then
				t = {}
				byTarget[b.target] = t
			end
			t[b.poster] = math.max(t[b.poster] or 0, b.kills)
		end
	end
	local out = {}
	for target, posters in pairs(byTarget) do
		local n, kills = 0, 0
		for _, k in pairs(posters) do
			n, kills = n + 1, kills + k
		end
		out[target] = { posters = n, kills = kills }
	end
	return out
end

function BlackBook.isWanted(book, target)
	local w = BlackBook.wanted(book)[target]
	return w ~= nil and w.posters >= 2
end

local function droppable(book, me)
	local wanted = BlackBook.wanted(book)
	local pick
	for _, b in pairs(book.list) do
		local w = wanted[b.target]
		if b.poster == me and b.claimedBy == nil and b.auto == true and not (w and w.posters >= 2) then
			local kills, last = b.kills or 0, b.last or b.posted
			if not pick then
				pick = b
			else
				local pk, pl = pick.kills or 0, pick.last or pick.posted
				if kills < pk or (kills == pk and (last < pl or (last == pl and b.id < pick.id))) then
					pick = b
				end
			end
		end
	end
	return pick
end

function BlackBook.killed(book, me, target, now, details)
	me, target = cleanName(me), cleanName(target)
	if not (me and target and stamp(now)) or target == me then
		return nil, "name"
	end
	local found, last = ownOpen(book, me, target)
	if found then
		found.kills = (found.kills or 0) + 1
		found.last = now
		return found, "bumped"
	end
	local id = nextId(now, last)
	if not id then
		return nil, "full"
	end
	local dropped
	if BlackBook.autoCount(book, me) >= BlackBook.MAX_AUTO then
		dropped = droppable(book, me)
		if not dropped then
			return nil, "full"
		end
		book.list[BlackBook.key(me, dropped.id)] = nil
	end
	local d = BlackBook.cleanDetails(details)
	d.auto, d.kills, d.last = true, math.max(1, d.kills or 0), now
	return newRow(book, me, target, id, now, nil, d), "added", dropped
end

local function remembered(db)
	local names, seen = {}, {}
	if type(db) ~= "table" then
		return names
	end
	for _, field in ipairs({ "players", "killers" }) do
		for _, entry in pairs(type(db[field]) == "table" and db[field] or {}) do
			local name = type(entry) == "table" and cleanName(entry.name)
			if name and not seen[name] then
				seen[name] = true
				names[#names + 1] = name
			end
		end
	end
	return names
end

local function killerClass(db, target)
	for _, entry in pairs(type(db.killers) == "table" and db.killers or {}) do
		if type(entry) == "table" and cleanName(entry.name) == target and validClass(entry.class) then
			return entry.class
		end
	end
	return nil
end

function BlackBook.backfill(book, me, db, now)
	me = cleanName(me)
	if not (me and stamp(now) and type(db) == "table") then
		return 0, 0
	end
	local updated = 0
	for _, b in ipairs(BlackBook.openRows(book, me)) do
		local n, last = BlackBook.killsOn(db, b.target)
		if n >= 1 then
			local kills = math.max(b.kills or 0, n)
			local latest = (b.last and last) and math.max(b.last, last) or b.last or last
			if kills ~= b.kills or latest ~= b.last then
				b.kills, b.last = kills, latest
				updated = updated + 1
			end
		end
	end
	local todo = {}
	for _, name in ipairs(remembered(db)) do
		if name ~= me and not ownOpen(book, me, name) then
			local n, last = BlackBook.killsOn(db, name)
			if n >= 1 then
				todo[#todo + 1] = { name = name, kills = n, last = last }
			end
		end
	end
	table.sort(todo, function(a, b)
		if a.kills ~= b.kills then
			return a.kills > b.kills
		elseif (a.last or 0) ~= (b.last or 0) then
			return (a.last or 0) > (b.last or 0)
		end
		return a.name < b.name
	end)
	local added, room = 0, BlackBook.MAX_AUTO - BlackBook.autoCount(book, me)
	for _, t in ipairs(todo) do
		if added >= room then
			break
		end
		local _, last = ownOpen(book, me, t.name)
		local id = nextId(now, last)
		if not id then
			break
		end
		local entry = BlackBook.dexEntry(db, t.name) or {}
		newRow(book, me, t.name, id, now, nil, {
			class = entry.class or killerClass(db, t.name), level = entry.lastLevel, race = entry.race,
			guild = entry.guild, kills = t.kills, last = t.last, auto = true,
		})
		added = added + 1
	end
	return added, updated
end

local FILLABLE = { "class", "level", "race", "guild" }

function BlackBook.fill(book, me, target, details)
	me, target = cleanName(me), cleanName(target)
	if not (me and target) then
		return nil
	end
	local found = ownOpen(book, me, target)
	if not found then
		return nil
	end
	local clean = BlackBook.cleanDetails(details)
	local changed = false
	for _, field in ipairs(FILLABLE) do
		if found[field] == nil and clean[field] ~= nil then
			found[field] = clean[field]
			changed = true
		end
	end
	return changed and found or nil
end

function BlackBook.withdraw(book, me, key)
	local b = book.list[key]
	if not b or b.poster ~= me or b.claimedBy ~= nil then
		return nil
	end
	book.list[key] = nil
	return b
end

function BlackBook.setReason(book, me, key, reason)
	local b = book.list[key]
	if not b or b.poster ~= me or b.claimedBy ~= nil then
		return nil
	end
	reason = BlackBook.cleanReason(reason)
	if reason == b.reason then
		return nil
	end
	b.reason = reason
	return b
end

function BlackBook.claim(book, target, claimer, now)
	claimer = cleanName(claimer)
	local out = {}
	if not (claimer and stamp(now)) then
		return out
	end
	for _, b in ipairs(BlackBook.openFor(book, target)) do
		if b.posted < now then
			b.claimedBy, b.claimedAt = claimer, now
			out[#out + 1] = b
		end
	end
	return out
end

function BlackBook.ahead(row, now)
	if type(now) ~= "number" or type(row) ~= "table" then
		return false
	end
	local limit = now + BlackBook.AHEAD
	return (type(row.posted) == "number" and row.posted > limit)
		or (type(row.claimedAt) == "number" and row.claimedAt > limit)
end

local function earlier(at, by, b)
	return at < b.claimedAt or (at == b.claimedAt and by < b.claimedBy)
end

function BlackBook.applyClaim(book, claim, allowNew)
	local c = cleanRow(claim)
	if not c or not c.claimedBy then
		return nil
	end
	local key = BlackBook.key(c.poster, c.id)
	local b = book.list[key]
	if not b then
		if not allowNew then
			return nil
		end
		c.told = nil
		for _, field in ipairs(DETAILS) do
			c[field] = nil
		end
		book.list[key] = c
		return "claimed", c, false
	end
	if b.target ~= c.target or c.claimedAt <= b.posted then
		return nil
	end
	if b.claimedBy == nil then
		b.claimedBy, b.claimedAt = c.claimedBy, c.claimedAt
		return "claimed", b, true
	end
	if earlier(c.claimedAt, c.claimedBy, b) then
		b.claimedBy, b.claimedAt = c.claimedBy, c.claimedAt
		return "earlier", b, false
	end
	return "known", b, false
end

function BlackBook.mergeBook(book, poster, rows, now)
	poster = cleanName(poster)
	if not poster or type(rows) ~= "table" then
		return nil
	end
	local result = { added = {}, claimed = {}, stale = {}, withdrawn = 0, ignored = 0, replaced = 0, updated = 0 }
	local clean, seen = {}, {}
	for _, row in ipairs(rows) do
		local c = cleanRow(row, poster)
		if c and not seen[c.id] then
			seen[c.id] = true
			c.told = nil
			if BlackBook.ahead(c, now) then
				result.ignored = result.ignored + 1
			else
				clean[#clean + 1] = c
			end
		end
	end
	table.sort(clean, function(a, b)
		return a.id < b.id
	end)
	local trophies = {}
	for _, c in ipairs(clean) do
		if c.claimedBy ~= nil then
			trophies[#trophies + 1] = c
		end
	end
	table.sort(trophies, function(a, b)
		if a.claimedAt ~= b.claimedAt then
			return a.claimedAt > b.claimedAt
		end
		return a.id > b.id
	end)
	local late = {}
	for i = BlackBook.MAX_TROPHIES + 1, #trophies do
		late[trophies[i]] = true
	end
	local listed, open, auto = {}, 0, 0
	for _, c in ipairs(clean) do
		local accepted = not late[c]
		if c.claimedBy == nil and c.auto then
			auto = auto + 1
			accepted = auto <= BlackBook.MAX_AUTO
		elseif c.claimedBy == nil then
			open = open + 1
			accepted = open <= BlackBook.MAX_OPEN
		end
		if accepted then
			listed[c.id] = c
		else
			result.ignored = result.ignored + 1
		end
	end
	local gone = {}
	for key, b in pairs(book.list) do
		if b.poster == poster and b.claimedBy == nil and not listed[b.id] then
			gone[#gone + 1] = key
		end
	end
	for _, key in ipairs(gone) do
		book.list[key] = nil
	end
	result.withdrawn = #gone
	for _, c in ipairs(clean) do
		if listed[c.id] == c then
			local key = BlackBook.key(poster, c.id)
			local b = book.list[key]
			if b and b.claimedBy == nil and b.target == c.target and b.posted == c.posted then
				local changed = b.reason ~= c.reason
				b.reason = c.reason
				for _, field in ipairs(DETAILS) do
					changed = changed or b[field] ~= c[field]
					b[field] = c[field]
				end
				if changed then
					result.updated = result.updated + 1
				end
			end
			if not b then
				book.list[key] = c
				if c.claimedBy then
					result.claimed[#result.claimed + 1] = { bounty = c, wasOpen = false }
				else
					result.added[#result.added + 1] = c
				end
			elseif b.target ~= c.target or b.posted ~= c.posted then
				book.list[key] = c
				result.replaced = result.replaced + 1
				if c.claimedBy == nil then
					result.added[#result.added + 1] = c
				else
					if b.claimedBy == c.claimedBy and b.claimedAt == c.claimedAt then
						c.told = b.told
					end
					result.claimed[#result.claimed + 1] = { bounty = c, wasOpen = false }
				end
			elseif c.claimedBy == nil then
				if b.claimedBy ~= nil then
					result.stale[#result.stale + 1] = b
				end
			else
				local how, _, wasOpen = BlackBook.applyClaim(book, c)
				if how == "claimed" then
					result.claimed[#result.claimed + 1] = { bounty = b, wasOpen = wasOpen }
				elseif how == "known" and (b.claimedBy ~= c.claimedBy or b.claimedAt ~= c.claimedAt) then
					result.stale[#result.stale + 1] = b
				end
			end
		end
	end
	return result
end

function BlackBook.openRows(book, poster)
	return sorted(book, function(b)
		return b.poster == poster and b.claimedBy == nil
	end, function(a, b)
		return a.id < b.id
	end)
end

function BlackBook.mergeRow(book, poster, row, now)
	poster = cleanName(poster)
	local c = poster and cleanRow(row, poster)
	if not c or c.claimedBy ~= nil or BlackBook.ahead(c, now) then
		return nil
	end
	c.told = nil
	local key = BlackBook.key(poster, c.id)
	local b = book.list[key]
	if b and b.target == c.target and b.posted == c.posted then
		if b.claimedBy ~= nil then
			return "stale", b
		end
		local changed = b.reason ~= c.reason
		b.reason = c.reason
		for _, field in ipairs(DETAILS) do
			changed = changed or b[field] ~= c[field]
			b[field] = c[field]
		end
		return changed and "updated" or "same", b
	end
	local auto = c.auto == true
	local open = countOpen(book, poster, auto)
	if b and b.claimedBy == nil and (b.auto == true) == auto then
		open = open - 1
	end
	if open >= (auto and BlackBook.MAX_AUTO or BlackBook.MAX_OPEN) then
		return nil
	end
	book.list[key] = c
	return "added", c
end

function BlackBook.removeRow(book, poster, id)
	poster = cleanName(poster)
	local key = poster and validId(id) and BlackBook.key(poster, id)
	local b = key and book.list[key]
	if not b or b.claimedBy ~= nil then
		return nil
	end
	book.list[key] = nil
	return b
end

function BlackBook.ownRows(book, me, now)
	return sorted(book, function(b)
		return b.poster == me and (b.claimedBy == nil or now - b.claimedAt <= BlackBook.SHARE_CLAIMED)
	end, function(a, b)
		return a.id < b.id
	end)
end

function BlackBook.retain(book, me)
	local trophies = BlackBook.claimed(book)
	local extra = #trophies - BlackBook.MAX_TROPHIES
	if extra <= 0 then
		return 0
	end
	local dropped = 0
	for _, mine in ipairs({ false, true }) do
		for i = #trophies, 1, -1 do
			local b = trophies[i]
			if dropped < extra and (b.claimedBy == me) == mine then
				book.list[BlackBook.key(b.poster, b.id)] = nil
				dropped = dropped + 1
			end
		end
	end
	return dropped
end

function BlackBook.dropStrangers(book, me, friends)
	local gone = {}
	for key, b in pairs(book.list) do
		if b.claimedBy == nil and b.poster ~= me and not friends[b.poster] then
			gone[#gone + 1] = key
		end
	end
	for _, key in ipairs(gone) do
		book.list[key] = nil
	end
	return #gone
end

function BlackBook.dexEntry(db, target)
	local best
	for _, entry in pairs(type(db) == "table" and type(db.players) == "table" and db.players or {}) do
		if type(entry) == "table" and cleanName(entry.name) == target then
			if not best or (tonumber(entry.count) or 0) > (tonumber(best.count) or 0) then
				best = entry
			end
		end
	end
	return best
end

local function losses(v)
	return type(v) == "number" and v >= 1 and v < math.huge and math.floor(v) or nil
end

function BlackBook.killsOn(db, target)
	local n, last = 0, nil
	local function add(t, field, whenField)
		for _, entry in pairs(type(t) == "table" and t or {}) do
			if type(entry) == "table" and cleanName(entry.name) == target then
				local count = losses(entry[field])
				if count then
					n = n + count
					local when = stamp(entry[whenField])
					if when and (not last or when > last) then
						last = when
					end
				end
			end
		end
	end
	if type(db) == "table" then
		add(db.players, "deaths", "died")
		add(db.killers, "count", "last")
	end
	return n, last
end

function BlackBook.beaten(db)
	local byKey, keys = {}, {}
	local function add(t, counts, whens)
		for key, entry in pairs(type(t) == "table" and t or {}) do
			if type(entry) == "table" and type(entry.name) == "string" then
				local n, when = 0, 0
				for _, field in ipairs(counts) do
					n = math.max(n, losses(entry[field]) or 0)
				end
				for _, field in ipairs(whens) do
					when = math.max(when, stamp(entry[field]) or 0)
				end
				if n > 0 then
					local have = byKey[key]
					if not have then
						have = { name = entry.name, n = 0, when = 0 }
						byKey[key] = have
						keys[#keys + 1] = key
					end
					have.n = math.max(have.n, n)
					have.when = math.max(have.when, when)
					have.class = have.class or validClass(entry.class)
				end
			end
		end
	end
	if type(db) == "table" then
		add(db.players, { "deaths", "losses" }, { "died", "fought" })
		add(db.pendingFights, { "losses" }, { "last" })
		add(db.killers, { "count" }, { "last" })
	end
	local rows = {}
	for _, key in ipairs(keys) do
		local have = byKey[key]
		rows[#rows + 1] = {
			name = have.name, class = have.class, reason = "killed you " .. TIMES .. have.n,
			when = have.when > 0 and have.when or nil, source = "fights", weight = BlackBook.OWN,
		}
	end
	return rows
end

local function weight(v)
	return type(v) == "number" and v == v and v > 0 and v < math.huge and v or 0
end

function BlackBook.merge(rows, book, me)
	local byName = {}
	for _, row in ipairs(type(rows) == "table" and rows or {}) do
		local name = type(row) == "table" and cleanName(row.name)
		if name and name ~= me and #BlackBook.openFor(book, name) == 0 then
			local when, heavy = stamp(row.when), weight(row.weight)
			local have = byName[name]
			if not have or heavy > have.weight or (heavy == have.weight and (when or 0) > (have.when or 0)) then
				byName[name] = {
					name = name, class = validClass(row.class) or (have and have.class) or nil,
					reason = BlackBook.cleanReason(row.reason),
					when = when, source = type(row.source) == "string" and row.source or nil, weight = heavy,
				}
			elseif not have.class then
				have.class = validClass(row.class)
			end
		end
	end
	local out = {}
	for _, row in pairs(byName) do
		out[#out + 1] = row
	end
	table.sort(out, function(a, b)
		if a.weight ~= b.weight then
			return a.weight > b.weight
		elseif (a.when or 0) ~= (b.when or 0) then
			return (a.when or 0) > (b.when or 0)
		end
		return a.name < b.name
	end)
	for i = #out, BlackBook.MAX_SUGGESTIONS + 1, -1 do
		out[i] = nil
	end
	return out
end

local sources = {}

function BlackBook.addSource(fn)
	if type(fn) == "function" then
		sources[#sources + 1] = fn
	end
end

function BlackBook.suggestions(book, me, ctx)
	local rows = {}
	for _, fn in ipairs(sources) do
		local ok, found = pcall(fn, ctx)
		if ok and type(found) == "table" then
			for _, row in ipairs(found) do
				rows[#rows + 1] = row
			end
		end
	end
	return BlackBook.merge(rows, book, me)
end

BlackBook.addSource(function(ctx)
	return BlackBook.beaten(type(ctx) == "table" and ctx.db or nil)
end)
