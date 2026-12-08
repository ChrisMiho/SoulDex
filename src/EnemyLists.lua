local _, ns = ...

local EnemyLists = {}
ns.EnemyLists = EnemyLists

EnemyLists.CAP = 200
EnemyLists.CACHE = 30
EnemyLists.LISTED = 1
EnemyLists.KILLED = 2

local TIMES = "\195\151"

local function tbl(v)
	return type(v) == "table" and v or nil
end

local function stamp(v)
	return type(v) == "number" and v == v and v > 0 and v < math.huge and v or nil
end

local function words(v)
	return type(v) == "string" and v:match("%S") and v or nil
end

local function whole(v)
	return type(v) == "number" and v >= 1 and v < math.huge and math.floor(v) or nil
end

local function capped(rows)
	table.sort(rows, function(a, b)
		if a.weight ~= b.weight then
			return a.weight > b.weight
		elseif (a.when or 0) ~= (b.when or 0) then
			return (a.when or 0) > (b.when or 0)
		end
		return a.name < b.name
	end)
	for i = #rows, EnemyLists.CAP + 1, -1 do
		rows[i] = nil
	end
	return rows
end

function EnemyLists.spyName(key)
	if type(key) ~= "string" then
		return nil
	end
	return ns.BlackBook.cleanName((key:gsub("%-", " ", 1)))
end

local function bare(realm)
	return (realm:gsub("[%s%-]", ""))
end

function EnemyLists.listName(name, realm)
	if type(name) ~= "string" then
		return nil
	end
	local head, tail = name:match("^(.-)%-(.*)$")
	if head then
		if type(realm) ~= "string" or realm == "" or bare(tail) ~= bare(realm) then
			return nil
		end
		name = head
	end
	return ns.BlackBook.cleanName(name)
end

function EnemyLists.spyReason(reason)
	reason = tbl(reason)
	if not reason then
		return nil
	end
	local keys = {}
	for key in pairs(reason) do
		if type(key) == "string" then
			keys[#keys + 1] = key
		end
	end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local v = reason[key]
		local text = words(v) or (tbl(v) and words(v.text)) or nil
		if text then
			return text
		end
	end
	for _, key in ipairs(keys) do
		if reason[key] and words(key) then
			return key
		end
	end
	return nil
end

function EnemyLists.spy(db)
	local rows = {}
	db = tbl(db)
	if not db then
		return rows
	end
	local players = tbl(db.PlayerData) or {}
	for key, added in pairs(tbl(db.KOSData) or {}) do
		local name = added and EnemyLists.spyName(key)
		local data = tbl(players[key]) or {}
		if name and data.isEnemy ~= false then
			local text = EnemyLists.spyReason(data.reason)
			rows[#rows + 1] = {
				name = name, class = data.class, reason = text and ("Spy KoS: " .. text) or "Spy: Kill on Sight",
				when = stamp(added) or stamp(data.time), source = "spy", weight = EnemyLists.LISTED,
			}
		end
	end
	for key, data in pairs(players) do
		local n = tbl(data) and data.isEnemy ~= false and whole(data.loses)
		local name = n and EnemyLists.spyName(key)
		if name then
			rows[#rows + 1] = {
				name = name, class = data.class, reason = "Spy: killed you " .. TIMES .. n, when = stamp(data.time),
				source = "spy", weight = EnemyLists.KILLED,
			}
		end
	end
	return capped(rows)
end

function EnemyLists.naughty(db, realm)
	local rows = {}
	local lists = tbl(db) and tbl(db.lists)
	for _, entry in pairs(lists and tbl(lists.naughty) or {}) do
		local name = tbl(entry) and entry.isEnemy == true and EnemyLists.listName(entry.name, realm)
		if name then
			local note = words(entry.note)
			rows[#rows + 1] = {
				name = name, class = entry.classFile, reason = note and ("Naughty: " .. note) or "Naughty or Nice list",
				when = stamp(entry.added), source = "naughty", weight = EnemyLists.LISTED,
			}
		end
	end
	return capped(rows)
end

function EnemyLists.killOnSight(db, realm)
	local rows = {}
	for _, scope in pairs(tbl(db) and tbl(db.scopes) or {}) do
		for _, entry in pairs(tbl(scope) and tbl(scope.entries) or {}) do
			local name = tbl(entry) and EnemyLists.listName(entry.name, realm)
			if name then
				local text = words(entry.reason)
				rows[#rows + 1] = {
					name = name, class = entry.class, reason = text and ("KoS: " .. text) or "Kill on Sight list",
					when = stamp(entry.at), source = "kos", weight = EnemyLists.LISTED,
				}
			end
		end
	end
	return capped(rows)
end

local ADDONS = {
	{
		id = "spy", read = EnemyLists.spy,
		get = function()
			return SpyPerCharDB
		end,
	},
	{
		id = "naughty", read = EnemyLists.naughty,
		get = function()
			return NaughtyOrNiceDB
		end,
	},
	{
		id = "kos", read = EnemyLists.killOnSight,
		get = function()
			return KillOnSightDB
		end,
	},
}

local cache = {}

function EnemyLists.rows(id, now)
	for _, addon in ipairs(ADDONS) do
		if addon.id == id then
			local have = cache[id]
			if have and type(now) == "number" and now >= have.at and now - have.at < EnemyLists.CACHE then
				return have.rows
			end
			local ok, rows = pcall(function()
				local db = addon.get()
				if type(db) ~= "table" then
					return {}
				end
				local realm = GetRealmName and GetRealmName()
				if ns.Capture and not ns.Capture.plainString(realm) then
					realm = nil
				end
				return addon.read(db, realm)
			end)
			rows = ok and type(rows) == "table" and rows or {}
			cache[id] = { at = type(now) == "number" and now or 0, rows = rows }
			if ns.log and (not have or #have.rows ~= #rows) then
				ns.log("book", "enemy list read", { addon = id, rows = #rows, ok = ok })
			end
			return rows
		end
	end
	return {}
end

function EnemyLists.reset()
	cache = {}
end

if ns.BlackBook then
	for _, addon in ipairs(ADDONS) do
		ns.BlackBook.addSource(function()
			return EnemyLists.rows(addon.id, time())
		end)
	end
end
