local _, ns = ...

local F = {}
ns.UIFormat = F

local C = {}
F.COLORS = C

F.DASH = ns.View.DASH
local TIMES = ns.View.TIMES
local DOT = " \194\183 "

local STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0|t"
local SKULL = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:0|t"
local SKULL_DIM = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:0:0:0:0:64:64:0:64:0:64:120:85:65|t"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t"
F.MARKS = { STAR = STAR, SKULL = SKULL, SKULL_DIM = SKULL_DIM, CHECK = CHECK }

local function accentStar(hex)
	return "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0:0:0:0:64:64:0:64:0:64:"
		.. tonumber(hex:sub(1, 2), 16) .. ":" .. tonumber(hex:sub(3, 4), 16) .. ":" .. tonumber(hex:sub(5, 6), 16) .. "|t"
end

function F.applyTheme(id)
	local Themes = ns.Themes
	id = Themes.id(id)
	for slot, hex in pairs(Themes.palette(id)) do
		C[slot] = hex
	end
	C.ELITE, C.RARE, C.BOSS = ns.Rarity.ELITE, ns.Rarity.RARE, ns.Rarity.BOSS
	F.MARKS.ACCENT_STAR = accentStar(C.ACCENT)
	Themes.current = id
	return id
end
F.applyTheme(ns.Themes.DEFAULT)

function F.masteryCount(stars, count)
	local text = F.countText(count)
	if stars and stars > 0 then
		return stars .. F.MARKS.ACCENT_STAR .. " " .. (text or "")
	end
	return text
end

local R = ns.Rarity
local STYLES = {
	elite = { color = R.color("elite"), mark = STAR, label = R.label("elite") },
	rareelite = { color = R.color("rareelite"), mark = STAR, label = R.label("rareelite") },
	rare = { color = R.color("rare"), label = R.label("rare") },
	worldboss = { color = R.color("worldboss"), mark = SKULL, label = R.label("worldboss") },
}

function F.hexRGB(hex)
	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

function F.join(parts, sep, n)
	local kept = {}
	for i = 1, n or #parts do
		local part = parts[i]
		if part ~= nil and part ~= "" then
			kept[#kept + 1] = tostring(part)
		end
	end
	if #kept == 0 then
		return nil
	end
	return table.concat(kept, sep)
end

function F.coordsText(x, y)
	if type(x) ~= "number" or type(y) ~= "number" then
		return nil
	end
	return string.format("%.1f, %.1f", x, y)
end

function F.dateText(t, fmt)
	if type(t) ~= "number" then
		return nil
	end
	fmt = fmt or date
	return (fmt("%d %b %y", t):gsub("^0", ""))
end

function F.countText(count)
	if count == nil then
		return nil
	end
	return TIMES .. count
end

function F.titleCase(text)
	return text:sub(1, 1):upper() .. text:sub(2):lower()
end

function F.className(class, classNames)
	return classNames and classNames[class] or F.titleCase(class)
end

F.classHex = ns.Rarity.classHex

function F.pick(rows, field, current)
	local first
	for _, row in ipairs(rows) do
		local value = row[field]
		if value ~= nil then
			if value == current then
				return current
			end
			first = first or value
		end
	end
	return first
end

local KEEP = { select = { true, false }, refresh = { true, true } }

function F.keepScroll(action)
	local keep = KEEP[action]
	if not keep then
		return false, false
	end
	return keep[1], keep[2]
end

function F.note(text)
	return { text = text, color = C.MUTED, wrap = true }
end

F.MINE = "ffb84d"

F.BROWSE, F.BROWSE_DIM = "5fb4ff", "2f5a80"

function F.browseBanner(owner)
	return "Browsing " .. owner .. "'s dex \194\183 pick a tab"
end

F.TAB_NAME_MAX = 10

function F.tabLabel(tab, owner)
	local first = tab == "Me" and owner and owner:match("^[^%s%-]+")
	if not first then
		return tab
	end
	local chars = {}
	for char in first:gmatch("[^\128-\191][\128-\191]*") do
		chars[#chars + 1] = char
	end
	if #chars <= F.TAB_NAME_MAX then
		return first
	end
	return table.concat(chars, "", 1, F.TAB_NAME_MAX - 1) .. "\226\128\166"
end

F.TAB_PAD, F.TAB_MIN_PAD, F.TAB_MIN_W = 14, 6, 34

function F.tabWidths(labels, room, gap)
	local widths
	for pad = F.TAB_PAD, F.TAB_MIN_PAD, -1 do
		widths = {}
		local total = gap * math.max(0, #labels - 1)
		for i, label in ipairs(labels) do
			widths[i] = math.max(F.TAB_MIN_W - (F.TAB_PAD - pad), math.ceil(label) + pad)
			total = total + widths[i]
		end
		if total <= room then
			return widths
		end
	end
	return widths
end

local function allRow(text, total, selected)
	return { text = text, right = tostring(total), value = ns.Browse.ALL, selected = selected == ns.Browse.ALL }
end

local function sideStyle(row, color, value)
	if row.side == "missing" or row.highlight then
		return C.GOOD, value
	elseif row.side == "mine" then
		return F.MINE, nil
	end
	return color, value
end

function F.placeRows(rows, selected, total, folded)
	local out = {}
	if #rows > 0 then
		out[1] = allRow("All zones", total, selected)
	end
	local hidden = false
	for _, row in ipairs(rows) do
		if row.header then
			hidden = folded ~= nil and folded(row.header) == true
			out[#out + 1] = {
				text = (hidden and "+ " or "- ") .. row.header:upper(),
				color = C.HEADER,
				header = true,
				value = { fold = row.header },
			}
		elseif not hidden then
			out[#out + 1] = {
				text = row.place,
				right = tostring(row.count),
				value = row.place,
				selected = row.place == selected,
			}
		end
	end
	return out
end

function F.showMenuRows(filters, current, counts)
	local out = {}
	for _, id in ipairs(filters) do
		out[#out + 1] = {
			text = ns.Browse.label(id),
			right = counts and counts[id] and tostring(counts[id]) or nil,
			value = id,
			selected = id == current,
		}
	end
	return out
end

function F.mobRows(rows)
	local out = {}
	for _, row in ipairs(rows) do
		if row.unknown then
			out[#out + 1] = { text = row.name, color = C.MUTED, right = F.countText(row.count) }
		else
			local style = STYLES[row.classification]
			local text = row.name
			if style and style.mark then
				text = text .. " " .. style.mark
			end
			local color, value = sideStyle(row, (style and style.color) or C.TEXT, row.key or row.name)
			out[#out + 1] = {
				text = text,
				color = color,
				right = F.masteryCount(row.stars, row.count),
				stripe = style and style.color or C.DIVIDER,
				value = value,
			}
		end
	end
	return out
end

function F.classRows(rows, selected, classColors, classNames, total)
	local out = {}
	if #rows > 0 then
		out[1] = allRow("All classes", total, selected)
	end
	for _, row in ipairs(rows) do
		local name = F.className(row.class, classNames)
		out[#out + 1] = {
			text = name,
			color = F.classHex(row.class, classColors) or C.TEXT,
			right = tostring(row.count),
			value = row.class,
			selected = row.class == selected,
		}
	end
	return out
end

function F.guildRows(rows, selected, total)
	local out = {}
	if #rows > 0 then
		out[1] = allRow("All guilds", total, selected)
	end
	for _, row in ipairs(rows) do
		local none = row.guild == ns.View.NO_GUILD
		out[#out + 1] = {
			text = none and "No guild" or row.guild,
			color = none and C.MUTED or C.TEXT,
			right = tostring(row.count),
			value = row.guild,
			selected = row.guild == selected,
		}
	end
	return out
end

function F.playerRows(rows, classColors)
	local out = {}
	for _, row in ipairs(rows) do
		local color, value = sideStyle(row, (classColors and F.classHex(row.class, classColors)) or C.TEXT, row.key)
		out[#out + 1] = {
			text = row.name or row.key,
			color = color,
			right = F.masteryCount(row.stars, row.count),
			value = value,
		}
	end
	return out
end

function F.raidRows(rows, selected)
	local out = {}
	for _, row in ipairs(rows) do
		local right = row.done and CHECK or (row.caught .. "/" .. row.total)
		if row.tbd and row.total == 0 then
			right = row.caught == 0 and "TBD" or (row.caught .. " / ?")
		end
		out[#out + 1] = {
			text = row.name,
			right = right,
			rightColor = (row.tbd and C.MUTED) or (row.done and C.GOOD) or nil,
			bar = (not row.done and row.total > 0) and (row.caught / row.total) or nil,
			value = row.key,
			selected = row.key == selected,
		}
	end
	return out
end

function F.findRows(found, classNames)
	local out = {}
	for _, row in ipairs(found) do
		local where = row.where
		if row.kind == "player" then
			where = row.where and F.className(row.where, classNames) or "player"
		end
		local style = row.kind == "mob" and STYLES[row.classification] or nil
		out[#out + 1] = {
			text = (style and style.mark) and (row.name .. " " .. style.mark) or row.name,
			color = style and style.color or nil,
			right = F.join({ where, F.countText(row.count) }, " ", 2),
			value = { kind = row.kind, id = row.value },
		}
	end
	return out
end

function F.compareChips(counts)
	return {
		{ id = "all", text = "Theirs " .. counts.all },
		{ id = "missing", text = "Missing " .. counts.missing, color = C.GOOD },
		{ id = "mine", text = "Only mine " .. counts.mine, color = F.MINE },
		{ id = "shared", text = "Shared " .. counts.shared },
	}
end

local COMPARE_EMPTY = {
	all = "Nothing claimed here yet.",
	missing = "Nothing here that you're missing.",
	mine = "Nothing here that only you have.",
	shared = "You share no souls here yet.",
}

function F.compareEmpty(filter)
	return F.note(COMPARE_EMPTY[filter] or COMPARE_EMPTY.all)
end

function F.toolLabel(kind, id, browsing)
	if kind == "sort" then
		return "Sort: " .. ns.Browse.label(id)
	end
	if kind == "group" then
		return "Group: " .. ns.Browse.label(id)
	end
	return "Show: " .. ns.Browse.label(id, browsing)
end

function F.emptyNote(search)
	if search and search ~= "" then
		return F.note('No soul matching "' .. search:gsub("|", "||") .. '".')
	end
	return F.note("Nothing here matches.")
end

function F.tbdNote(raid)
	if raid.bossCount then
		return F.note("Roster still sealed: " .. raid.bossCount
			.. " bosses wait inside. Every soul you claim here is kept.")
	end
	return F.note("Roster still sealed. Every soul you claim here is kept.")
end

function F.raidMobRows(rows)
	local out = {}
	for _, row in ipairs(rows) do
		if row.caught or row.side == "mine" then
			local color, value = sideStyle(row, (row.boss and C.BOSS) or C.TEXT, row.npcID)
			out[#out + 1] = {
				text = row.boss and (row.name .. " " .. SKULL) or row.name,
				color = color,
				right = F.masteryCount(row.stars, row.count),
				stripe = row.boss and C.BOSS or C.DIVIDER,
				value = value,
			}
		else
			out[#out + 1] = {
				text = row.boss and ("? ? ? " .. SKULL_DIM) or "? ? ?",
				color = C.UNKNOWN,
			}
		end
	end
	return out
end

function F.milestoneRows(items, fmt)
	local out = {}
	for _, item in ipairs(items) do
		local goal = item.title and (DOT .. item.text) or item.text
		if item.earned then
			out[#out + 1] = {
				text = item.title and ("|cff" .. C.ACCENT .. item.title .. "|r" .. goal) or goal,
				color = item.title and C.MUTED or C.WHITE,
				right = F.dateText(item.earned, fmt) or "",
			}
		else
			local progress = math.min(item.progress, item.goal)
			out[#out + 1] = {
				text = (item.title or "") .. goal,
				color = C.DIM,
				right = progress .. "/" .. item.goal,
				rightColor = C.DIM,
				bar = item.goal > 0 and (progress / item.goal) or nil,
			}
		end
	end
	return out
end

local ICONS = "Interface\\Icons\\"
local TYPE_ICONS = {
	Beast = "Ability_Hunter_BeastTaming",
	Humanoid = "Ability_Rogue_Disguise",
	Undead = "Spell_Shadow_RaiseDead",
	Demon = "Spell_Shadow_SummonImp",
	Elemental = "Spell_Fire_Elemental_Totem",
	Dragonkin = "INV_Misc_Head_Dragon_01",
	Giant = "Spell_Nature_Earthquake",
	Mechanical = "INV_Gizmo_01",
	Critter = "Spell_Nature_Polymorph",
}
F.PLAYER_ICON = ICONS .. "Ability_DualWield"
F.CARD_STARS = 12

function F.typeIcon(creatureType)
	local icon = creatureType and TYPE_ICONS[creatureType]
	return icon and (ICONS .. icon) or nil
end

local function cell(label, value)
	return { label = label, value = value or F.DASH }
end

local function starRow(m)
	if not m then
		return nil
	end
	local total = F.CARD_STARS
	return {
		lit = math.min(m.stars, total),
		total = total,
		extra = m.stars > total and (m.stars - total) or nil,
		text = m.count .. " / " .. m.to .. " to next star",
		bar = (m.count - m.from) / (m.to - m.from),
	}
end

function F.mobCard(d, fmt)
	local style = STYLES[d.classification]
	local sub = F.join({ style and style.label, F.join({ d.levelText, d.typeText }, " ", 2) }, DOT, 2)
	local you = d.myLevel and ("Lv " .. d.myLevel) or nil
	return {
		title = d.name or F.DASH,
		color = style and style.color or C.WHITE,
		sub = sub,
		badge = d.points and (d.points .. " pts") or nil,
		quote = d.flavour ~= "" and d.flavour or nil,
		icon = F.typeIcon(d.creatureType),
		stars = starRow(d.mastery),
		cells = {
			cell("Claimed", F.countText(d.count)),
			cell("First", F.join({ F.dateText(d.first, fmt), you }, DOT, 2)),
			cell("Where", F.coordsText(d.x, d.y) or d.place),
			cell("Last", F.dateText(d.last, fmt)),
		},
		lines = {},
	}
end

function F.fightsText(f)
	return F.countText(f.fights) .. "  " .. f.wins .. " won" .. DOT .. f.losses .. " lost"
end

function F.playerCard(d, fmt, classColors, classNames)
	local className = d.class and d.class ~= "" and F.className(d.class, classNames) or nil
	local firstLv = d.firstLevel and ("Lv " .. d.firstLevel) or nil
	local lastLv = d.lastLevel and ("Lv " .. d.lastLevel) or nil
	local lines = {}
	local function line(label, value)
		if value then
			lines[#lines + 1] = { text = label, color = C.HEADER, right = value }
		end
	end
	line("Rank", F.join({ d.rankTitle, d.rankLevel and ("rank " .. d.rankLevel) }, DOT, 2))
	line("Title", d.title ~= d.rankTitle and d.title or nil)
	line("Guild rank", d.guildRank)
	line("Fights", d.fights and F.fightsText(d.fights))
	line("Killing blows", F.countText(d.blows))
	line("Killed you", F.countText(d.deaths))
	for _, p in ipairs(d.places or {}) do
		lines[#lines + 1] = {
			text = p.zone,
			color = C.TEXT,
			right = F.join({ F.coordsText(p.x, p.y), F.countText(p.count) }, "  ", 2) or "",
		}
	end
	return {
		title = d.name or F.DASH,
		color = F.classHex(d.class, classColors) or C.WHITE,
		sub = F.join({ d.levelRace, className }, " ", 2),
		badge = d.points and (d.points .. " pts") or nil,
		icon = F.PLAYER_ICON,
		stars = starRow(d.mastery),
		cells = {
			cell("Sharded", F.countText(d.count)),
			cell("Guild", d.guild and d.guild ~= "" and ("<" .. d.guild .. ">") or nil),
			cell("First", F.join({ F.dateText(d.first, fmt), firstLv }, DOT, 2)),
			cell("Last", F.join({ F.dateText(d.last, fmt), lastLv }, DOT, 2)),
		},
		lines = lines,
	}
end

local DARK_STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0:0:0:0:64:64:0:64:0:64:60:48:84|t"
function F.starText(stars)
	local text = string.rep(F.MARKS.ACCENT_STAR, stars.lit) .. string.rep(DARK_STAR, stars.total - stars.lit)
	if stars.extra then
		text = text .. " +" .. stars.extra
	end
	return text
end

function F.milestoneGroups(items, groups, expanded, fmt)
	local out = {}
	for _, group in ipairs(groups) do
		local earned, open = {}, {}
		for _, item in ipairs(items) do
			if item.group == group then
				local list = item.earned and earned or open
				list[#list + 1] = item
			end
		end
		if #earned + #open > 0 then
			out[#out + 1] = {
				text = group:upper(),
				color = C.HEADER,
				header = true,
				right = #earned .. " of " .. (#earned + #open),
				rightColor = C.HEADER,
			}
			for _, row in ipairs(F.milestoneRows(open, fmt)) do
				row.text = "  " .. row.text
				out[#out + 1] = row
			end
			if #earned > 0 then
				local shown = expanded and expanded[group]
				out[#out + 1] = {
					text = CHECK .. " " .. #earned .. " earned",
					color = C.ACCENT,
					right = shown and "hide" or "show",
					rightColor = C.MUTED,
					value = "group:" .. group,
				}
				if shown then
					table.sort(earned, function(a, b)
						return a.earned > b.earned
					end)
					for _, row in ipairs(F.milestoneRows(earned, fmt)) do
						row.text = "  " .. row.text
						out[#out + 1] = row
					end
				end
			end
		end
	end
	return out
end

function F.whenText(t, now, fmt)
	if type(t) ~= "number" then
		return nil
	end
	if type(now) == "number" then
		fmt = fmt or date
		local day = fmt("%Y%j", t)
		if day == fmt("%Y%j", now) then
			return "today"
		end
		local hour = tonumber(fmt("%H", now)) or 0
		if day == fmt("%Y%j", now - (hour + 12) * 3600) then
			return "yesterday"
		end
	end
	return F.dateText(t, fmt)
end

function F.browseTitle(owner, savedAt, now, fmt)
	local when = F.whenText(savedAt, now, fmt)
	if not when then
		return owner
	end
	return (owner:match("^%S+") or owner) .. " \194\183 saved " .. when
end

function F.recordLines(records, now, fmt, classColors, classNames)
	local out = {}
	for i, r in ipairs(records) do
		local value, color = r.text, C.TEXT
		local name = r.name
		if r.isClass and r.class then
			name = F.className(r.class, classNames)
		end
		if r.souls then
			value = F.join({ r.souls .. " souls", F.dateText(r.time, fmt) }, DOT, 2)
		elseif name then
			value = name
			if r.count then
				value = value .. " " .. F.countText(r.count)
			end
			if r.time then
				value = F.join({ value, F.whenText(r.time, now, fmt) }, DOT, 2)
			end
			color = F.classHex(r.class, classColors) or (STYLES[r.classification] or {}).color or C.TEXT
		end
		out[i] = { text = r.label, color = C.MUTED, right = value or F.DASH, rightColor = color }
	end
	return out
end
