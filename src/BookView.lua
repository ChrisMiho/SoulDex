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

V.TOP_H = 20
V.GAP_H = 6
V.NAME_SHOWN = 12

function V.cut(text, max)
	if type(text) ~= "string" then
		return ""
	end
	local chars = {}
	for char in text:gmatch("[^\128-\191][\128-\191]*") do
		chars[#chars + 1] = char
	end
	if #chars <= max then
		return text
	end
	return (table.concat(chars, "", 1, max - 1):gsub(" +$", "")) .. "\226\128\166"
end

local function shortName(text)
	return V.cut(text, V.NAME_SHOWN)
end

local LEADERBOARD = "Everyone's claims are ranked on Leaderboard \226\128\186 Bounties."
local SEPARATORS = { "-", "\226\128\147", ":", "," }

function V.view(value)
	return value == "mine" and "mine" or "wanted"
end

function V.claimsLabel(n)
	if type(n) == "number" and n > 0 then
		return "My claims" .. DOT .. n
	end
	return "My claims"
end

function V.footer()
	return F.note(LEADERBOARD)
end

function V.addHeader()
	return { text = "ADD A BOUNTY", color = C.HEADER, header = true }
end

function V.pickNote()
	return F.note("Pick one to see its story.")
end

function V.hunterNote(any)
	if any then
		return F.note("Pick a warlock to see the souls they took.")
	end
	return F.note("Nothing to show until a bounty is claimed.")
end

function V.shownReason(text)
	if type(text) ~= "string" then
		return nil
	end
	local rest = text:match("^killed you " .. TIMES .. "%d+(.*)$")
	if rest then
		rest = rest:match("^ *(.-)$")
		for _, sep in ipairs(SEPARATORS) do
			if rest:sub(1, #sep) == sep then
				rest = rest:sub(#sep + 1)
				break
			end
		end
		text = rest:match("^%s*(.-)%s*$")
	end
	if text == "" then
		return nil
	end
	return text
end

function V.suggestionReason(row, typed)
	if typed then
		return typed
	end
	if type(row) == "table" and row.source ~= "fights" then
		return row.reason
	end
	return nil
end

function V.nameHint(target)
	if type(target) == "string" and target ~= "" then
		return "Post " .. target .. "? Click again"
	end
	return "Name, or empty to use your target"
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

local function dexClass(dex, target)
	local entry = dex[target]
	return entry and entry.class ~= "" and entry.class or nil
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
			g.class = dexClass(dex, g.target)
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
	for _, g in ipairs(targets or V.targets(book, me, db)) do
		if g.target == selected then
			return g
		end
	end
	return nil
end

local function claimKey(b)
	return b.target .. "/" .. b.claimedBy .. "/" .. b.claimedAt
end

function V.claims(book, db)
	local byKey, list = {}, {}
	for _, b in ipairs(B.claimed(book)) do
		local key = claimKey(b)
		local c = byKey[key]
		if not c then
			c = { key = key, target = b.target, claimer = b.claimedBy, at = b.claimedAt, rows = {} }
			byKey[key] = c
			list[#list + 1] = c
		end
		c.rows[#c.rows + 1] = b
		c.class = c.class or b.class
	end
	local dex
	for _, c in ipairs(list) do
		table.sort(c.rows, newestFirst)
		if not c.class and db then
			dex = dex or B.dexEntries(db)
			c.class = dexClass(dex, c.target)
		end
	end
	return list
end

function V.claim(book, key, db, list)
	if type(key) ~= "string" then
		return nil
	end
	local trophy = book.list[key]
	if trophy then
		if trophy.claimedBy == nil then
			return nil
		end
		key = claimKey(trophy)
	end
	for _, c in ipairs(list or V.claims(book, db)) do
		if c.key == key then
			return c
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

function V.hunterLines(book, name, me, db, fmt, classColors)
	local count = 0
	for _, b in ipairs(B.claimed(book)) do
		if b.claimedBy == name then
			count = count + 1
		end
	end
	local lines = {
		{ text = name, color = name == me and C.ACCENT or C.WHITE, big = true },
		{ text = count == 1 and "1 bounty claimed" or (count .. " bounties claimed"), color = C.MUTED },
		{ hr = true },
		{ text = "SOULS TAKEN", color = C.HEADER, header = true, right = "click one for its story" },
	}
	for _, c in ipairs(V.claims(book, db)) do
		if c.claimer == name then
			lines[#lines + 1] = {
				text = c.target, color = F.classHex(c.class, classColors) or C.TEXT,
				right = F.dateText(c.at, fmt), rightColor = C.MUTED, value = c.key,
			}
		end
	end
	return lines
end

local function rightText(g, me)
	if g.wanted then
		return "Most Wanted", C.ACCENT
	elseif g.mine then
		return "yours", C.ACCENT
	elseif g.posters == 1 then
		return shortName(who(g.rows[1].poster, me)), C.MUTED
	end
	return g.posters .. " warlocks", C.MUTED
end

function V.wantedRows(book, me, selected, db, classColors, targets)
	targets = targets or V.targets(book, me, db)
	local n = #targets
	local rows = { {
		text = "WANTED", color = C.HEADER, header = true, right = n == 1 and "1 player" or (n .. " players"),
	} }
	if n == 0 then
		rows[2] = F.note("No names in the Black Book yet. Someone out there has it coming.")
		return rows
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
	return rows
end

function V.limitRows(book, me)
	return {
		{ hr = true },
		{
			text = "Posted by you", color = C.MUTED,
			right = B.openCount(book, me) .. " of " .. B.MAX_OPEN, rightColor = C.MUTED,
		},
		{
			text = "Added automatically", color = C.MUTED,
			right = B.autoCount(book, me) .. " of " .. B.MAX_AUTO, rightColor = C.MUTED,
		},
	}
end

function V.mine(book, me)
	local posted, claimed = {}, {}
	for _, b in ipairs(B.claimed(book)) do
		if b.poster == me then
			posted[#posted + 1] = b
		elseif b.claimedBy == me then
			claimed[#claimed + 1] = b
		end
	end
	return posted, claimed
end

function V.mineCount(book, me)
	local posted, claimed = V.mine(book, me)
	return #posted + #claimed
end

function V.mineRows(book, me, selected, db, classColors)
	local posted, claimed = V.mine(book, me)
	if #posted + #claimed == 0 then
		return { F.note("None of your bounties has been claimed yet, and you have claimed none.") }
	end
	local dex
	local function row(b, right, rightColor)
		local class = b.class
		if not class and db then
			dex = dex or B.dexEntries(db)
			class = dexClass(dex, b.target)
		end
		local key = B.key(b.poster, b.id)
		return {
			text = b.target, color = F.classHex(class, classColors) or C.TEXT,
			right = right, rightColor = rightColor, value = key, selected = key == selected,
		}
	end
	local rows = { { text = "BOUNTIES YOU POSTED", color = C.HEADER, header = true, right = #posted .. " claimed" } }
	for _, b in ipairs(posted) do
		rows[#rows + 1] = row(b, shortName(who(b.claimedBy, me)), b.claimedBy == me and C.ACCENT or C.MUTED)
	end
	rows[#rows + 1] = { text = "", height = V.GAP_H }
	rows[#rows + 1] = { text = "BOUNTIES YOU CLAIMED", color = C.HEADER, header = true, right = tostring(#claimed) }
	for _, b in ipairs(claimed) do
		rows[#rows + 1] = row(b, "for " .. shortName(b.poster), C.MUTED)
	end
	return rows
end

local function aboutLine(d, entry, classNames)
	local from = entry or {}
	local classToken = d.class or (from.class ~= "" and from.class or nil)
	local class = classToken and F.className(classToken, classNames) or nil
	local levelNumber = d.level or from.lastLevel
	local level = levelNumber and ("Level " .. levelNumber) or nil
	local race = d.race or (from.race ~= "" and from.race or nil)
	local guildName = d.guild or from.guild
	local guild = guildName and guildName ~= "" and ("<" .. guildName .. ">") or nil
	local text = F.join({ F.join({ level, race, class }, " ", 3), guild }, DOT, 2)
	if text then
		return { text = text, color = C.MUTED, wrap = true }
	end
	return nil
end

local ABOUT = { "level", "race", "guild" }

local function details(rows, class)
	local d = { class = class }
	for _, field in ipairs(ABOUT) do
		for _, b in ipairs(rows) do
			if d[field] == nil and b[field] ~= nil then
				d[field] = b[field]
			end
		end
	end
	return d
end

local function dexLine(entry)
	local count = entry and tonumber(entry.count) or 0
	return {
		text = "In your dex", color = C.MUTED,
		right = count > 0 and (TIMES .. count) or "not yet", rightColor = count > 0 and C.GOOD or C.DIM,
	}
end

local function topLine(right, rightColor)
	return { text = "", right = right, rightColor = rightColor, height = V.TOP_H, header = true }
end

local function posterLines(lines, rows, me, fmt)
	for _, b in ipairs(rows) do
		local mine = b.poster == me
		local line = { text = F.join({ mine and "You" or b.poster, F.dateText(b.posted, fmt) }, DOT, 2), color = C.TEXT }
		if b.kills then
			line.right, line.rightColor = (mine and "killed you " or "killed ") .. TIMES .. b.kills, C.MUTED
		end
		lines[#lines + 1] = line
		local reason = V.shownReason(b.reason)
		if reason then
			lines[#lines + 1] = { text = reason, color = C.FLAVOUR, wrap = true }
		end
	end
end

function V.playerLines(g, me, entry, fmt, classColors, classNames)
	local classToken = g.class or (entry and entry.class) or nil
	local lines = {
		topLine(g.wanted and "Most Wanted" or "open", C.ACCENT),
		{ text = g.target, color = F.classHex(classToken, classColors) or C.WHITE, big = true },
	}
	lines[#lines + 1] = aboutLine(details(g.rows, g.class), entry, classNames)
	if g.wanted then
		lines[#lines + 1] = { text = "Killed " .. g.killers .. " warlocks, " .. g.kills .. " times in all", color = C.MUTED }
	end
	lines[#lines + 1] = { hr = true }
	lines[#lines + 1] = { text = "WANTED BY", color = C.HEADER, header = true }
	posterLines(lines, g.rows, me, fmt)
	lines[#lines + 1] = { hr = true }
	lines[#lines + 1] = dexLine(entry)
	return lines
end

function V.storyLines(c, me, entry, fmt, classColors, classNames, back)
	local classToken = c.class or (entry and entry.class) or nil
	local name = { text = c.target, color = F.classHex(classToken, classColors) or C.WHITE, big = true }
	local lines = {}
	if back then
		lines[1] = topLine("claimed", C.DIM)
	else
		name.right, name.rightColor = "claimed", C.DIM
	end
	lines[#lines + 1] = name
	lines[#lines + 1] = aboutLine(details(c.rows, c.class), entry, classNames)
	lines[#lines + 1] = { hr = true }
	lines[#lines + 1] = { text = "CLAIMED BY", color = C.HEADER, header = true }
	local mine = c.claimer == me
	lines[#lines + 1] = {
		text = mine and "You" or c.claimer, color = mine and C.ACCENT or C.TEXT,
		right = F.dateText(c.at, fmt), rightColor = C.MUTED,
	}
	lines[#lines + 1] = { hr = true }
	lines[#lines + 1] = { text = "WAS WANTED BY", color = C.HEADER, header = true }
	posterLines(lines, c.rows, me, fmt)
	lines[#lines + 1] = { hr = true }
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
	return V.cut(text, V.REASON_SHOWN)
end

function V.suggestionRows(rows, armed, classColors)
	local out = {
		F.note("Whoever takes their soul with a Soul Shard claims the bounty."),
		{ hr = true },
		{ text = "SUGGESTIONS", color = C.HEADER, header = true, right = "click twice to post" },
	}
	if #rows == 0 then
		out[4] = F.note("Nobody has killed you lately. As if mortals could.")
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
