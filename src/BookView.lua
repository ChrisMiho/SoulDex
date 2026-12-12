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

function V.tooltipLine(bounties, me)
	if #bounties == 0 then
		return nil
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

function V.countText(n)
	return n .. " / " .. B.MAX_OPEN
end

function V.pick(book, selected)
	return selected and book.list[selected] or nil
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

function V.hunterRows(book, me)
	local hunters = V.hunters(book)
	local rows = { { text = "BOUNTY HUNTERS", color = C.HEADER, header = true } }
	if #hunters == 0 then
		rows[2] = F.note("No bounty claimed yet. The first name crossed out could be yours.")
		rows[3] = F.note("Name an enemy. Whoever takes their soul with a Soul Shard claims the bounty.")
		return rows
	end
	for i, h in ipairs(hunters) do
		local mine = h.name == me
		rows[#rows + 1] = {
			text = i .. ". " .. who(h.name, me), color = mine and C.ACCENT or C.TEXT,
			right = TIMES .. h.count, rightColor = mine and C.ACCENT or C.MUTED,
		}
	end
	return rows
end

function V.listRows(book, me, selected, db, classColors)
	local open, claimed = B.open(book), B.claimed(book)
	local rows = { { text = "OPEN", color = C.HEADER, header = true, right = V.countText(B.openCount(book, me)) } }
	if #open == 0 and #claimed == 0 then
		rows[2] = F.note("No names in the Black Book yet. Someone out there has it coming.")
		return rows
	end
	if #open == 0 then
		rows[2] = { text = "No open bounties.", color = C.MUTED }
	end
	for _, b in ipairs(open) do
		local key = B.key(b.poster, b.id)
		local mine = b.poster == me
		rows[#rows + 1] = {
			text = b.target,
			color = F.classHex(classOf(b, B.dexEntry(db, b.target)), classColors) or C.TEXT,
			right = mine and "yours" or b.poster,
			rightColor = mine and C.ACCENT or C.MUTED,
			value = key,
			selected = key == selected,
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

function V.canWithdraw(b, me)
	return b ~= nil and b.poster == me and b.claimedBy == nil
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
	local from = entry or {}
	local classToken = classOf(b, entry)
	local class = classToken and classToken ~= "" and F.className(classToken, classNames) or nil
	local levelNumber = b.level or from.lastLevel
	local level = levelNumber and ("Lv " .. levelNumber) or nil
	local race = b.race or (from.race ~= "" and from.race or nil)
	local about = F.join({ level, race, class }, " ", 3)
	local guildName = b.guild or from.guild
	local guild = guildName and guildName ~= "" and ("<" .. guildName .. ">") or nil
	if about or guild then
		lines[#lines + 1] = { text = about or F.DASH, color = C.TEXT, right = guild or "", rightColor = C.MUTED }
	end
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
	local count = entry and tonumber(entry.count) or 0
	lines[#lines + 1] = {
		text = "In your dex", color = C.MUTED,
		right = count > 0 and (TIMES .. count) or "not yet", rightColor = count > 0 and C.GOOD or C.DIM,
	}
	return lines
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
