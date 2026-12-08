local _, ns = ...

local Shards = {}
ns.Shards = Shards

Shards.ITEM_ID = 6265
Shards.FORGET_AFTER = 30 * 86400

local function valid(entry)
	if type(entry) ~= "table" or not (entry.soul == false or type(entry.soul) == "table") then
		return false
	end
	if entry.seen ~= nil and type(entry.seen) ~= "number" then
		return false
	end
	local pending = entry.pending
	return pending == nil or (type(pending) == "table" and type(pending.token) == "string")
end

Shards.FORGET_SOULLESS_AFTER = 86400
Shards.MAX_ABSENT = 400

local function tidy(map, isPresent, now)
	local absent = {}
	for guid, entry in pairs(map) do
		local age = valid(entry) and now - (entry.seen or 0)
		local banked = age and entry.banked == true
		if not age or (age > Shards.FORGET_AFTER and not banked) then
			map[guid] = nil
		elseif not isPresent[guid] and not entry.pending and not banked then
			if entry.soul == false and age > Shards.FORGET_SOULLESS_AFTER then
				map[guid] = nil
			else
				absent[#absent + 1] = { guid = guid, seen = entry.seen or 0 }
			end
		end
	end
	if #absent > Shards.MAX_ABSENT then
		table.sort(absent, function(a, b)
			if a.seen ~= b.seen then
				return a.seen > b.seen
			end
			return tostring(a.guid) < tostring(b.guid)
		end)
		for i = Shards.MAX_ABSENT + 1, #absent do
			map[absent[i].guid] = nil
		end
	end
end

function Shards.update(map, present, baseline, now, prune)
	local gained, seenNow, quietNew = {}, {}, 0
	for _, guid in ipairs(present) do
		seenNow[guid] = true
	end
	if prune then
		tidy(map, seenNow, now)
	end
	for guid in pairs(seenNow) do
		local entry = map[guid]
		if valid(entry) then
			entry.seen = now
			entry.banked = nil
		elseif baseline then
			map[guid] = { soul = false, seen = now }
			quietNew = quietNew + 1
		else
			map[guid] = nil
			gained[#gained + 1] = guid
		end
	end
	table.sort(gained)
	return map, gained, quietNew
end

function Shards.bank(map, guids, complete, now)
	local inBank = {}
	for _, guid in ipairs(guids) do
		inBank[guid] = true
		local entry = map[guid]
		if valid(entry) then
			entry.banked = true
			entry.seen = now
		end
	end
	if complete then
		for guid, entry in pairs(map) do
			if type(entry) == "table" and entry.banked and not inBank[guid] then
				entry.banked = nil
			end
		end
	end
	return map
end

function Shards.assign(map, guid, soulOrFalse, now)
	map[guid] = { soul = soulOrFalse, seen = now }
	return map
end

function Shards.soulOf(map, guid)
	if type(map) ~= "table" or guid == nil then
		return nil
	end
	local entry = map[guid]
	if type(entry) == "table" and type(entry.soul) == "table" then
		return entry.soul
	end
	return nil
end

function Shards.assignPending(map, guid, token, ctx, now)
	map[guid] = { soul = false, pending = { token = token, ctx = ctx }, seen = now }
	return map
end

function Shards.pendingOf(map, guid)
	if type(map) ~= "table" or guid == nil then
		return nil
	end
	local entry = map[guid]
	if type(entry) == "table" and type(entry.pending) == "table" then
		return entry.pending
	end
	return nil
end

function Shards.allPending(map)
	local out = {}
	for guid, entry in pairs(map) do
		if type(entry) == "table" and type(entry.pending) == "table" then
			out[#out + 1] = { guid = guid, pending = entry.pending }
		end
	end
	table.sort(out, function(a, b)
		return a.guid < b.guid
	end)
	return out
end
