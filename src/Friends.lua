local _, ns = ...

local Friends = {}
ns.Friends = Friends

local ONLINE_WINDOW = 600
local STALE_AFTER = 30 * 86400

local function lowerCase(s)
	s = s:lower()
	return (s:gsub("\195([\128-\158])", function(b)
		if b == "\151" then
			return nil
		end
		return "\195" .. string.char(b:byte() + 32)
	end))
end

Friends.lower = lowerCase

local function upperFirst(s)
	local lead, second = s:byte(1, 2)
	if lead == 195 and second and second >= 160 and second <= 190 and second ~= 183 then
		return "\195" .. string.char(second - 32) .. s:sub(3)
	end
	return s:sub(1, 1):upper() .. s:sub(2)
end

function Friends.normalise(name)
	if type(name) ~= "string" then
		return nil
	end
	name = name:gsub("%-.*$", "")
	if name == "" then
		return nil
	end
	return (lowerCase(name):gsub("[^ ]+", upperFirst))
end

function Friends.fullName(name, second)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	if type(second) == "string" and second ~= "" then
		return name .. " " .. second
	end
	return name
end

function Friends.tidy(store, me, now)
	local myKey = Friends.normalise(me)
	local oldKeys = {}
	for key in pairs(store) do
		if Friends.normalise(key) ~= key then
			oldKeys[#oldKeys + 1] = key
		end
	end
	for _, key in ipairs(oldKeys) do
		local old, newKey = store[key], Friends.normalise(key)
		store[key] = nil
		if newKey then
			local cur = store[newKey]
			if not cur then
				store[newKey] = old
			else
				cur.added = cur.added or old.added
				if (old.seen or 0) > (cur.seen or 0) then
					cur.seen, cur.summary = old.seen, old.summary or cur.summary
				end
				if old.dex and (old.dexAt or 0) > (cur.dexAt or 0) then
					cur.dex, cur.dexAt, cur.dexSummary = old.dex, old.dexAt, old.dexSummary
				end
			end
		end
	end
	if myKey then
		store[myKey] = nil
	end
	if type(now) == "number" then
		local stale = {}
		for key, entry in pairs(store) do
			if not entry.added and type(entry.seen) == "number" and now - entry.seen > STALE_AFTER then
				stale[#stale + 1] = key
			end
		end
		for _, key in ipairs(stale) do
			store[key] = nil
		end
	end
	return store
end

local function isSeen(entry, now)
	return entry.seen ~= nil and now - entry.seen <= ONLINE_WINDOW
end

function Friends.isOnline(entry, now)
	return entry ~= nil and isSeen(entry, now)
end

local SUMMARY_FIELDS = { "score", "mobs", "players", "raids" }

function Friends.keepDex(store, name, text, now, summary)
	local entry = store[Friends.normalise(name) or ""]
	if not entry or type(text) ~= "string" then
		return false
	end
	local numbers
	if type(summary) == "table" then
		numbers = {}
		for _, k in ipairs(SUMMARY_FIELDS) do
			numbers[k] = summary[k]
		end
	end
	entry.dex, entry.dexAt, entry.dexSummary = text, now, numbers
	return true
end

function Friends.dexCurrent(entry)
	if not entry or type(entry.dex) ~= "string" then
		return false
	end
	local was, now = entry.dexSummary, entry.summary
	if type(was) ~= "table" or type(now) ~= "table" then
		return false
	end
	for _, k in ipairs(SUMMARY_FIELDS) do
		if was[k] == nil or was[k] ~= now[k] then
			return false
		end
	end
	return true
end

function Friends.savedDex(store, name)
	local entry = store[Friends.normalise(name) or ""]
	if entry and type(entry.dex) == "string" then
		return entry.dex, entry.dexAt
	end
	return nil
end

function Friends.dropDex(store, name)
	local entry = store[Friends.normalise(name) or ""]
	if entry then
		entry.dex, entry.dexAt, entry.dexSummary = nil, nil, nil
	end
end

function Friends.add(store, name)
	name = Friends.normalise(name)
	if not name then
		return nil
	end
	store[name] = store[name] or {}
	store[name].added = true
	return name
end

function Friends.remove(store, name, now)
	name = Friends.normalise(name)
	local entry = name and store[name]
	if not entry then
		return
	end
	if entry.added and isSeen(entry, now) then
		entry.added = false
	else
		store[name] = nil
	end
end

function Friends.purge(store, keep)
	local gone = {}
	for name, entry in pairs(store) do
		if not entry.added and not keep[name] then
			gone[#gone + 1] = name
		end
	end
	for _, name in ipairs(gone) do
		store[name] = nil
	end
	return #gone
end

function Friends.notWarlock(class)
	return type(class) == "string" and class ~= "" and class ~= "WARLOCK"
end

function Friends.dropNonWarlocks(store, classes)
	local gone = {}
	for name, class in pairs(classes) do
		if store[name] and Friends.notWarlock(class) then
			gone[#gone + 1] = name
		end
	end
	for _, name in ipairs(gone) do
		store[name] = nil
	end
	return #gone
end

function Friends.merge(store, sender, summary, now, inGroupOrGuild)
	local name = Friends.normalise(sender)
	if not name then
		return nil
	end
	local entry = store[name]
	if not entry then
		if not inGroupOrGuild then
			return nil
		end
		entry = { added = false }
		store[name] = entry
	end
	entry.summary = summary
	entry.seen = now
	return entry
end

function Friends.summaryOf(dex)
	return {
		score = dex:score(),
		mobs = dex:uniqueMobs(),
		players = dex:uniquePlayers(),
		raids = dex:raidsCompleted(),
	}
end

function Friends.me(dex, name)
	return { name = name, summary = Friends.summaryOf(dex) }
end

local function row(name, summary, extra)
	summary = summary or {}
	local r = {
		name = name,
		score = summary.score or 0,
		mobs = summary.mobs or 0,
		players = summary.players or 0,
		raids = summary.raids or 0,
	}
	for k, v in pairs(extra) do
		r[k] = v
	end
	return r
end

Friends.VIEWS = { "all", "mobs", "pvp" }

local VIEW_FIELD = { all = "score", mobs = "mobs", pvp = "players" }

function Friends.view(value)
	for _, id in ipairs(Friends.VIEWS) do
		if id == value then
			return id
		end
	end
	return "all"
end

function Friends.leaderboard(store, me, now, view)
	local field = VIEW_FIELD[Friends.view(view)]
	local rows = {}
	local myName = Friends.normalise(me.name) or me.name or "?"
	rows[1] = row(myName, me.summary, { online = true, isMe = true, added = false })
	for name, entry in pairs(store) do
		if name ~= myName then
			rows[#rows + 1] = row(name, entry.summary, {
				online = isSeen(entry, now),
				isMe = false,
				added = entry.added == true,
				heard = entry.summary ~= nil,
			})
		end
	end
	for _, r in ipairs(rows) do
		r.ranked = r[field]
	end
	table.sort(rows, function(a, b)
		if a.ranked ~= b.ranked then
			return a.ranked > b.ranked
		end
		return a.name < b.name
	end)
	return rows
end
