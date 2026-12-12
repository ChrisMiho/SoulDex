local _, ns = ...

local V = {}
ns.BookView = V

local F = ns.UIFormat
local C = F.COLORS
local B = ns.BlackBook

local DOT = " \194\183 "
local TIMES = "\195\151"

function V.posted(b)
	return "Bounty posted: the soul of " .. b.target .. "."
end

function V.withdrawn(b)
	return "Bounty withdrawn: " .. b.target .. " walks free."
end

function V.reasonChanged(b)
	return "Bounty reason changed: " .. b.target .. "."
end

function V.autoAdded(b)
	return "Black Book: " .. b.target .. " killed you. Added."
end

function V.refused(why, target)
	if why == "self" then
		return "You can't put a bounty on yourself."
	elseif why == "duplicate" then
		return "You already have a bounty on " .. tostring(target) .. "."
	elseif why == "limit" then
		return "Your Black Book is full: " .. B.MAX_OPEN .. " open bounties. Withdraw one first."
	end
	return "That isn't a character name."
end

function V.friendPosted(bounties)
	local first = bounties[1]
	if not first then
		return nil
	end
	if #bounties == 1 then
		return first.poster .. " wants the soul of " .. first.target .. ". It's in the Black Book."
	end
	return first.poster .. " added " .. #bounties .. " names to the Black Book."
end

function V.role(b, me)
	if b.claimedBy == me then
		return "claimer"
	elseif b.poster == me then
		return "poster"
	end
	return "witness"
end

function V.claimedLine(b, role)
	local text = "Bounty claimed: " .. b.claimedBy .. " took the soul of " .. b.target
	if role == "poster" then
		return text .. ", as you asked."
	end
	return text .. "."
end

function V.friendsClaimed(bounties)
	return #bounties .. " of " .. bounties[1].poster .. "'s bounties were claimed."
end

function V.youClaimed(bounties, me)
	local posters = {}
	for _, b in ipairs(bounties) do
		if b.poster ~= me then
			posters[#posters + 1] = b.poster
		end
	end
	table.sort(posters)
	local text = "Bounty claimed: you took the soul of " .. bounties[1].target
	if #posters == 0 then
		return text .. ", your own bounty."
	elseif #posters == 1 then
		return text .. ", wanted by " .. posters[1] .. "."
	elseif #posters == 2 then
		return text .. ", wanted by " .. posters[1] .. " and " .. posters[2] .. "."
	end
	return text .. ", wanted by " .. #posters .. " warlocks."
end

function V.tooltipLine(bounties, me, wanted)
	if #bounties == 0 then
		return nil
	end
	if wanted then
		return "Black Book: Most Wanted"
	end
	local who = bounties[1].poster
	for _, b in ipairs(bounties) do
		if b.poster == me then
			who = "you"
		end
	end
	local text = "Black Book: bounty posted by " .. who
	if #bounties > 1 then
		text = text .. " +" .. (#bounties - 1)
	end
	return text
end

local function who(name, me)
	return name == me and "you" or name
end

function V.reasonText(b, me)
	if b.reason then
		return b.reason
	elseif b.kills then
		return "killed " .. who(b.poster, me) .. " " .. TIMES .. b.kills
	end
	return nil
end

local function classOf(b, entry)
	return b.class or (entry and entry.class) or nil
end

function V.nameHint(target)
	if type(target) == "string" and target ~= "" then
		return "Post " .. target .. "? Click again"
	end
	return "Name..."
end

function V.countText(manual, auto)
	return manual .. " / " .. B.MAX_OPEN .. DOT .. (auto or 0) .. " / " .. B.MAX_AUTO
end

local function newestFirst(a, b)
	if a.posted ~= b.posted then
		return a.posted > b.posted
	elseif a.poster ~= b.poster then
		return a.poster < b.poster
	end
	return a.id > b.id
end

local function targetOrder(a, b)
	if a.wanted ~= b.wanted then
		return a.wanted
	end
	if a.wanted then
		if a.killers ~= b.killers then
			return a.killers > b.killers
		elseif a.kills ~= b.kills then
			return a.kills > b.kills
		end
	end
	if a.newest ~= b.newest then
		return a.newest > b.newest
	end
	return a.target < b.target
end

function V.targets(book, me, db)
	local byTarget, list = {}, {}
	for _, b in ipairs(B.open(book)) do
		local g = byTarget[b.target]
		if not g then
			g = { target = b.target, rows = {}, posters = 0, kills = 0, killers = 0, wanted = false, newest = b.posted }
			byTarget[b.target] = g
			list[#list + 1] = g
		end
		g.rows[#g.rows + 1] = b
		if b.poster == me and (not g.mine or b.id < g.mine.id) then
			g.mine = b
		end
		g.newest = math.max(g.newest, b.posted)
	end
	local wanted, dex = B.wanted(book), nil
	for _, g in ipairs(list) do
		table.sort(g.rows, newestFirst)
		local seen = {}
		for _, b in ipairs(g.rows) do
			if not seen[b.poster] then
				seen[b.poster] = true
				g.posters = g.posters + 1
			end
			g.class = g.class or b.class
		end
		if not g.class then
			dex = dex or B.dexEntries(db)
			local entry = dex[g.target]
			g.class = entry and entry.class ~= "" and entry.class or nil
		end
		local w = wanted[g.target]
		if w then
			g.killers, g.kills, g.wanted = w.posters, w.kills, B.isMostWanted(w.posters)
		end
	end
	table.sort(list, targetOrder)
	return list
end

function V.pick(book, selected, me, db, targets)
	if type(selected) ~= "string" then
		return nil
	end
	if selected:find(":", 1, true) then
		local b = book.list[selected]
		return b and b.claimedBy ~= nil and b or nil
	end
	for _, g in ipairs(targets or V.targets(book, me, db)) do
		if g.target == selected then
			return g
		end
	end
	return nil
end

function V.hunters(book)
	local byName, list = {}, {}
	for _, b in ipairs(B.claimed(book)) do
		local row = byName[b.claimedBy]
		if not row then
			row = { name = b.claimedBy, count = 0, last = 0 }
			byName[b.claimedBy] = row
			list[#list + 1] = row
		end
		row.count = row.count + 1
		row.last = math.max(row.last, tonumber(b.claimedAt) or 0)
	end
	table.sort(list, function(x, y)
		if x.count ~= y.count then
			return x.count > y.count
		end
		if x.last ~= y.last then
			return x.last > y.last
		end
		return x.name < y.name
	end)
	return list
end

function V.hunterLines(book, name, me, fmt)
	local souls = {}
	for _, b in ipairs(B.claimed(book)) do
		if b.claimedBy == name then
			souls[#souls + 1] = b
		end
	end
	local lines = {
		{ text = name, color = name == me and C.ACCENT or C.WHITE, big = true },
		{ hr = true },
		{ text = "Bounties claimed", color = C.MUTED, right = TIMES .. #souls, rightColor = C.ACCENT },
	}
	for _, b in ipairs(souls) do
		lines[#lines + 1] = { text = b.target, color = C.TEXT, right = F.dateText(b.claimedAt, fmt), rightColor = C.MUTED }
	end
	return lines
end

V.LATEST = 5

function V.summaryRows(book, me, db, fmt, targets)
	local claimed = B.claimed(book)
	targets = targets or V.targets(book, me, db)
	local wanted = 0
	for _, g in ipairs(targets) do
		if g.wanted then
			wanted = wanted + 1
		end
	end
	local rows = {
		{ text = "Open bounties", color = C.MUTED, right = tostring(#targets), rightColor = C.TEXT },
		{ text = "Most Wanted", color = C.MUTED, right = tostring(wanted), rightColor = C.ACCENT },
		{ text = "Bounties claimed", color = C.MUTED, right = tostring(#claimed), rightColor = C.TEXT },
	}
	if #claimed == 0 then
		rows[4] = F.note("No bounty claimed yet. The first name crossed out could be yours.")
		rows[5] = F.note("Name an enemy. Whoever takes their soul with a Soul Shard claims the bounty.")
		return rows
	end
	rows[4] = { text = "LATEST CLAIMS", color = C.HEADER, header = true }
	for i = 1, math.min(V.LATEST, #claimed) do
		local b = claimed[i]
		rows[#rows + 1] = {
			text = b.target, color = C.TEXT,
			right = F.join({ who(b.claimedBy, me), F.dateText(b.claimedAt, fmt) }, DOT, 2),
			rightColor = b.claimedBy == me and C.ACCENT or C.MUTED,
		}
	end
	return rows
end

local function rightText(g, me)
	if g.wanted then
		return "Most Wanted", C.ACCENT
	elseif g.mine then
		return "yours", C.ACCENT
	elseif g.posters == 1 then
		return who(g.rows[1].poster, me), C.MUTED
	end
	return g.posters .. " warlocks", C.MUTED
end

function V.listRows(book, me, selected, db, classColors, targets)
	local claimed = B.claimed(book)
	targets = targets or V.targets(book, me, db)
	local rows = { {
		text = "OPEN", color = C.HEADER, header = true,
		right = V.countText(B.openCount(book, me), B.autoCount(book, me)),
	} }
	if #targets == 0 and #claimed == 0 then
		rows[2] = F.note("No names in the Black Book yet. Someone out there has it coming.")
		return rows
	end
	if #targets == 0 then
		rows[2] = { text = "No open bounties.", color = C.MUTED }
	end
	for _, g in ipairs(targets) do
		local right, rightColor = rightText(g, me)
		rows[#rows + 1] = {
			text = g.target,
			color = F.classHex(g.class, classColors) or C.TEXT,
			right = right,
			rightColor = rightColor,
			value = g.target,
			selected = g.target == selected,
		}
	end
	if #claimed > 0 then
		rows[#rows + 1] = { text = "CLAIMED", color = C.HEADER, header = true, right = tostring(#claimed) }
	end
	for _, b in ipairs(claimed) do
		local key = B.key(b.poster, b.id)
		rows[#rows + 1] = {
			text = b.target,
			color = C.DIM,
			right = who(b.claimedBy, me),
			rightColor = b.claimedBy == me and C.ACCENT or C.MUTED,
			value = key,
			selected = key == selected,
		}
	end
	return rows
end

local function aboutLine(d, entry, classNames)
	local from = entry or {}
	local classToken = d.class or (from.class ~= "" and from.class or nil)
	local class = classToken and F.className(classToken, classNames) or nil
	local levelNumber = d.level or from.lastLevel
	local level = levelNumber and ("Lv " .. levelNumber) or nil
	local race = d.race or (from.race ~= "" and from.race or nil)
	local about = F.join({ level, race, class }, " ", 3)
	local guildName = d.guild or from.guild
	local guild = guildName and guildName ~= "" and ("<" .. guildName .. ">") or nil
	if about or guild then
		return { text = about or F.DASH, color = C.TEXT, right = guild or "", rightColor = C.MUTED }
	end
	return nil
end

local function dexLine(entry)
	local count = entry and tonumber(entry.count) or 0
	return {
		text = "In your dex", color = C.MUTED,
		right = count > 0 and (TIMES .. count) or "not yet", rightColor = count > 0 and C.GOOD or C.DIM,
	}
end

function V.detailLines(b, me, entry, fmt, classColors, classNames)
	local open = b.claimedBy == nil
	local lines = {
		{
			text = b.target, color = F.classHex(classOf(b, entry), classColors) or C.WHITE, big = true,
			right = open and "open" or "claimed", rightColor = open and C.ACCENT or C.DIM,
		},
		{ hr = true },
	}
	lines[#lines + 1] = aboutLine(b, entry, classNames)
	lines[#lines + 1] = {
		text = "Posted by", color = C.MUTED,
		right = F.join({ who(b.poster, me), F.dateText(b.posted, fmt) }, DOT, 2), rightColor = C.TEXT,
	}
	local reason = V.reasonText(b, me)
	if reason then
		lines[#lines + 1] = { text = reason, color = C.FLAVOUR, wrap = true }
	end
	if b.reason and b.kills then
		lines[#lines + 1] = {
			text = "Killed " .. who(b.poster, me), color = C.MUTED, right = TIMES .. b.kills, rightColor = C.TEXT,
		}
	end
	if not open then
		lines[#lines + 1] = {
			text = "Claimed by", color = C.MUTED,
			right = F.join({ who(b.claimedBy, me), F.dateText(b.claimedAt, fmt) }, DOT, 2), rightColor = C.ACCENT,
		}
	end
	lines[#lines + 1] = dexLine(entry)
	return lines
end

local ABOUT = { "level", "race", "guild" }

function V.groupLines(g, me, entry, fmt, classColors, classNames)
	local classToken = g.class or (entry and entry.class) or nil
	local lines = {
		{
			text = g.target, color = F.classHex(classToken, classColors) or C.WHITE, big = true,
			right = g.wanted and "Most Wanted" or "open", rightColor = C.ACCENT,
		},
		{ hr = true },
	}
	local d = { class = g.class }
	for _, field in ipairs(ABOUT) do
		for _, b in ipairs(g.rows) do
			if d[field] == nil and b[field] ~= nil then
				d[field] = b[field]
			end
		end
	end
	lines[#lines + 1] = aboutLine(d, entry, classNames)
	if g.wanted then
		lines[#lines + 1] = { text = "killed " .. g.killers .. " warlocks " .. TIMES .. g.kills, color = C.ACCENT }
	end
	for _, b in ipairs(g.rows) do
		local line = { text = F.join({ who(b.poster, me), F.dateText(b.posted, fmt) }, DOT, 2), color = C.TEXT }
		if b.kills then
			line.right, line.rightColor = "killed " .. TIMES .. b.kills, C.MUTED
		end
		lines[#lines + 1] = line
		if b.reason then
			lines[#lines + 1] = { text = b.reason, color = C.FLAVOUR, wrap = true }
		end
	end
	lines[#lines + 1] = dexLine(entry)
	return lines
end

function V.nearLine(g, me)
	local head = "Black Book: " .. g.target .. " is near. "
	if g.wanted then
		return head .. "Killed " .. g.killers .. " warlocks " .. TIMES .. g.kills .. "."
	end
	if g.mine and g.mine.kills then
		return head .. "Killed you " .. TIMES .. g.mine.kills .. "."
	end
	local other
	for _, b in ipairs(g.rows) do
		if b.kills and b.poster ~= me then
			return head .. "Killed " .. b.poster .. " " .. TIMES .. b.kills .. "."
		end
		if not other and b.poster ~= me then
			other = b.poster
		end
	end
	if other then
		return head .. "Wanted by " .. other .. "."
	end
	return head .. "Your bounty."
end

function V.suggestion(rows, name)
	for _, row in ipairs(rows) do
		if row.name == name then
			return row
		end
	end
	return nil
end

V.REASON_SHOWN = 22

function V.shortReason(text)
	if type(text) ~= "string" then
		return ""
	end
	local chars = {}
	for char in text:gmatch("[^\128-\191][\128-\191]*") do
		chars[#chars + 1] = char
	end
	if #chars <= V.REASON_SHOWN then
		return text
	end
	return (table.concat(chars, "", 1, V.REASON_SHOWN - 1):gsub(" +$", "")) .. "\226\128\166"
end

function V.suggestionRows(rows, armed, classColors)
	local out = { { text = "SUGGESTIONS", color = C.HEADER, header = true } }
	if #rows == 0 then
		out[2] = F.note("Nobody has killed you lately. As if mortals could.")
		return out
	end
	for _, row in ipairs(rows) do
		if row.name == armed then
			out[#out + 1] = {
				text = "Post a bounty on " .. row.name .. "?", color = C.ACCENT, right = "click again",
				rightColor = C.ACCENT, value = row.name, selected = true,
			}
		else
			out[#out + 1] = {
				text = row.name, color = F.classHex(row.class, classColors) or C.TEXT, right = V.shortReason(row.reason),
				rightColor = C.MUTED, value = row.name,
			}
		end
	end
	return out
end
