local addonName, ns = ...

local UI = {}
ns.UI = UI

local F = ns.UIFormat
local C = F.COLORS

local WIDTH, HEIGHT = 380, 300
local PAD = 7
local TITLE_H, TAB_H = 20, 18
local TOOLBAR_H = 20
local LEFT_W = 124
local BODY_W = WIDTH - 2 * PAD
local BODY_H = HEIGHT - 2 * PAD - TITLE_H - TAB_H - 10 - TOOLBAR_H
local RIGHT_X = LEFT_W + 5
local PANE_X = LEFT_W + 3
local LEFT_ROW_H, RIGHT_ROW_H = 16, 17
local FULL_ROW_H = 16

UI.TABS = { "Me", "Mobs", "Players", "Raids", "Milestones", "Friends" }

local FRIENDS_LEFT_W = 164
local FRIENDS_RIGHT_X = FRIENDS_LEFT_W + 5

UI.FRIENDS_LEFT_W, UI.FRIENDS_RIGHT_W, UI.FRIENDS_H = FRIENDS_LEFT_W, BODY_W - FRIENDS_RIGHT_X, BODY_H

local TILE_H, TILE_GAP = 30, 3

local SORT_W, SHOW_W, TOOL_GAP = 98, 104, 3
local MENU_ROW_H = 16
local BANNER_H = 14
local CHIP_H = 18
local BODY_Y = PAD + TITLE_H + 6 + TOOLBAR_H
local VIEW_W = 48
local MODE_W = { board = 74, book = 70 }
local BOOK_VIEWS = { "wanted", "mine" }
local BOOK_W = { wanted = 64, mine = 100 }
local HANDLE_W = 7

local KIND_TAB = { mob = "Mobs", player = "Players", raid = "Raids" }

local L = ns.UIList
UI.textColor, UI.fill, UI.backdrop, UI.newList, UI.button = L.textColor, L.fill, L.backdrop, L.new, L.button
local setShown = L.setShown

local state = {
	tab = "Mobs",
	dex = nil,
	owner = nil,
	savedAt = nil,
	compare = nil,
	sel = {},
	msOpen = {},
	detail = nil,
	friendsBuilder = nil,
	search = "",
	filter = nil,
	group = nil,
	foldView = false,
	filterCounts = nil,
}

local frame, titleLeft, titleRight, divider, myDexButton, banner, bodyFrame, chipBar
local searchBox, searchHint, sortButton, showButton, groupButton, showMenu
local splitHandle, splitDrag
local appliedSplit = LEFT_W
local chip, rankFill, emblem
local leftList, rightList, fullList, pane
local meBox, crest, tiles, recordList
local friendsBox, friendsLeft, friendsRight, friendsNote, bookBox
local tabButtons = {}
local viewButtons = {}
local modeButtons = {}
local bookButtons = {}
local chips = {}

local function paintChip(button)
	UI.backdrop(button, button.on and "DIVIDER" or "TAB_BG", button.on and "BORDER" or "BUTTON_EDGE")
	UI.textColor(button.label, button.color or (button.on and "WHITE" or "TITLE"))
end

local function paintViewButton(button)
	UI.backdrop(button, button.on and "DIVIDER" or "TAB_BG", button.on and "BORDER" or "BUTTON_EDGE")
	UI.textColor(button.label, button.on and "WHITE" or "TITLE")
end

local function dexNow()
	return state.dex or ns.dex
end

local function other()
	if state.owner then
		return state.compare
	end
	return nil
end

local function isTab(name)
	for _, tab in ipairs(UI.TABS) do
		if tab == name then
			return true
		end
	end
	return false
end

local function isCollection(tab)
	return tab == "Mobs" or tab == "Players" or tab == "Raids"
end

local function activeSearch()
	local text = state.search:match("^%s*(.-)%s*$")
	if #text >= ns.View.FIND_MIN then
		return text
	end
	return nil
end

local function clearSearch()
	state.search = ""
	if searchBox then
		searchBox:SetText("")
		searchBox:ClearFocus()
	end
end

local function unfocusSearch()
	if searchBox then
		searchBox:ClearFocus()
	end
end

local function sortFor(tab, browsing)
	local w = ns.db and ns.db.window
	local saved = w and type(w.sort) == "table" and w.sort[tab] or nil
	return ns.Browse.valid(ns.Browse.sorts(tab, browsing), saved)
end

local function meViewNow()
	local w = ns.db and ns.db.window
	return ns.View.meView(w and w.meView)
end

local function friendsViewNow()
	local w = ns.db and ns.db.window
	return ns.View.friendsView(w and w.friendsView)
end

local function bookNow()
	local w = ns.db and ns.db.window
	return ns.UIBook ~= nil and state.tab == "Friends" and w ~= nil and w.friendsMode == "book"
end

local function splitNow()
	if splitDrag then
		return splitDrag.split
	end
	local w = ns.db and ns.db.window
	return ns.Settings.split(w and w.split)
end

local function applySplit(width)
	if width == appliedSplit or not leftList then
		return
	end
	appliedSplit = width
	leftList:setWidth(width)
	rightList:setWidth(BODY_W - (width + 5))
	rightList.frame:ClearAllPoints()
	rightList.frame:SetPoint("TOPLEFT", width + 5, 0)
end

local function placeDivider(split)
	divider:ClearAllPoints()
	divider:SetPoint("TOPLEFT", split + 2, 0)
	divider:SetPoint("BOTTOMLEFT", split + 2, 0)
	splitHandle:ClearAllPoints()
	splitHandle:SetPoint("TOPLEFT", split + 2 - math.floor(HANDLE_W / 2), 0)
	splitHandle:SetPoint("BOTTOMLEFT", split + 2 - math.floor(HANDLE_W / 2), 0)
end

local function detailCard(tab, value, fromSearch)
	local dex, View = dexNow(), ns.View
	local card
	if tab == "Mobs" then
		local place = state.sel.Mobs
		local whole = fromSearch or place == ns.Browse.ALL
		local d = View.mobDetail(dex, value, not whole and place or nil, whole)
		card = d and F.mobCard(d)
	elseif tab == "Players" then
		local d = View.playerDetail(dex, value)
		card = d and F.playerCard(d, nil, RAID_CLASS_COLORS, LOCALIZED_CLASS_NAMES_MALE)
	elseif tab == "Raids" then
		local d = View.raidDetail(dex, value)
		card = d and F.mobCard(d)
	end
	if card and not card.icon then
		card.icon = ns.Ranks.of(dex:score()).emblem
		card.ownArt = true
	end
	return card
end

local function closeDetail(instant)
	state.detail = nil
	if pane then
		pane:close(instant)
	end
end

local function openDetail(value)
	unfocusSearch()
	local tab, search = state.tab, nil
	if type(value) == "table" then
		tab, search = KIND_TAB[value.kind], activeSearch()
		value = value.id
		if not tab or not search then
			return
		end
	end
	local card = detailCard(tab, value, search ~= nil)
	if not card then
		return
	end
	state.detail = { tab = tab, value = value, search = search }
	pane:open(card)
end

local draw

local function groupNow()
	local Browse = ns.Browse
	return Browse.valid(Browse.groups(state.tab, state.owner ~= nil), state.group)
end

local function log(msg, fields)
	if ns.log then
		ns.log("ui", msg, fields)
	end
end

local function savedFolds()
	local w = ns.db and ns.db.window
	if not w then
		return {}
	end
	if type(w.folds) ~= "table" then
		w.folds = {}
	end
	return w.folds
end

local function isFolded(group)
	return ns.Browse.folded(state.foldView, savedFolds(), group)
end

local function toggleFold(group)
	local folds = savedFolds()
	if state.foldView then
		for _, row in ipairs(ns.View.places(dexNow())) do
			if row.header then
				folds[row.header] = state.foldView == "closed" or nil
			end
		end
		state.foldView = false
	end
	folds[group] = not folds[group] or nil
	log("fold", { group = group, folded = folds[group] == true })
	draw("refresh")
end

local function selectLeft(value)
	if type(value) == "table" then
		if value.fold then
			toggleFold(value.fold)
		end
		return
	end
	if state.tab == "Mobs" and value == ns.Browse.ALL and state.sel.Mobs == ns.Browse.ALL
		and activeSearch() == nil then
		state.foldView = ns.Browse.nextFoldView(state.foldView)
		log("all zones step", { view = state.foldView or "yours" })
		draw("refresh")
		return
	end
	local key = state.tab
	if key == "Players" and groupNow() == "guild" then
		key = "PlayersGuild"
	end
	state.sel[key] = value
	clearSearch()
	closeDetail(true)
	draw("select")
end

local function labelTab(button)
	button.label:SetText(F.tabLabel(button.tab, state.owner))
	button:SetSize(math.max(34, math.ceil(button.label:GetStringWidth() or 0) + 14), TAB_H - 2)
end

local function styleTabs()
	local browsing = state.owner ~= nil
	for _, button in ipairs(tabButtons) do
		local on = button.tab == state.tab
		local edge = on and "BORDER" or "DIVIDER"
		if browsing then
			edge = on and F.BROWSE or F.BROWSE_DIM
		end
		UI.backdrop(button, on and "DIVIDER" or "TAB_BG", edge)
		labelTab(button)
		UI.textColor(button.label, on and "WHITE" or "TEXT")
		UI.fill(button.underline, browsing and F.BROWSE or "ACCENT")
		setShown(button.underline, on)
	end
	frame:SetHeight(browsing and HEIGHT + BANNER_H + CHIP_H or HEIGHT)
	bodyFrame:ClearAllPoints()
	bodyFrame:SetPoint("TOPLEFT", PAD, -(BODY_Y + (browsing and CHIP_H or 0)))
	UI.backdrop(frame, "BG", browsing and F.BROWSE or "BORDER", 0.97)
	setShown(banner, browsing)
	if browsing then
		banner:SetText(F.browseBanner(state.owner))
	end
end

local function pickOrAll(rows, field, current)
	if F.pick(rows, field, nil) == nil then
		return nil
	end
	if current ~= nil and F.pick(rows, field, current) == current then
		return current
	end
	return ns.Browse.ALL
end

local function drawChips(counts, filter)
	setShown(chipBar, counts ~= nil)
	if not counts then
		return
	end
	local x = 0
	for i, item in ipairs(F.compareChips(counts)) do
		local button = chips[i]
		button.id, button.color, button.on = item.id, item.color or false, item.id == filter
		button.label:SetText(item.text)
		local width = math.ceil(button.label:GetStringWidth() or 0) + 16
		button:SetWidth(width)
		button:ClearAllPoints()
		button:SetPoint("LEFT", x, 0)
		x = x + width + TOOL_GAP
		paintChip(button)
	end
end

local function drawLists(dex, keepLeft, keepRight)
	local View, Browse, tab = ns.View, ns.Browse, state.tab
	local browsing, them = state.owner ~= nil, other()
	local comparing = browsing and them ~= nil
	local filter = Browse.valid(Browse.filters(tab, browsing), state.filter)
	if browsing and not comparing then
		filter = "all"
	end
	local sort = sortFor(tab, browsing)
	local search = activeSearch()
	local function filtered(rows, all)
		if #rows == 0 and (all == nil or #all > 0) then
			return { comparing and F.compareEmpty(filter) or F.emptyNote() }
		end
		return rows
	end
	local shown = Browse.subset(dex, them, tab, filter)
	local leftRows, rightRows
	if tab == "Mobs" then
		local places = View.places(shown)
		local place = pickOrAll(places, "place", state.sel.Mobs)
		state.sel.Mobs = place
		leftRows = F.placeRows(places, place, Browse.size(shown, "Mobs"), isFolded)
		if not place then
			rightRows = { comparing and F.compareEmpty(filter) or F.note("No souls claimed yet. Go drain something.") }
		elseif not search then
			local rows = Browse.mobs(dex, place, them)
			if not browsing then
				state.filterCounts = Browse.filterCounts(rows, Browse.filters(tab, browsing))
			end
			rightRows = filtered(F.mobRows(Browse.apply(rows, filter, sort)))
		end
	elseif tab == "Players" and groupNow() == "guild" then
		local guilds = View.guilds(dex)
		local guild = pickOrAll(guilds, "guild", state.sel.PlayersGuild)
		state.sel.PlayersGuild = guild
		leftRows = F.guildRows(guilds, guild, Browse.size(dex, "Players"))
		if not guild then
			rightRows = { F.note("No player souls yet.") }
		elseif not search then
			rightRows = filtered(F.playerRows(Browse.apply(Browse.guildPlayers(dex, guild), "all", sort),
				RAID_CLASS_COLORS))
		end
	elseif tab == "Players" then
		local classes = View.classes(shown)
		local class = pickOrAll(classes, "class", state.sel.Players)
		state.sel.Players = class
		leftRows = F.classRows(classes, class, RAID_CLASS_COLORS, LOCALIZED_CLASS_NAMES_MALE,
			Browse.size(shown, "Players"))
		if not class then
			rightRows = { comparing and F.compareEmpty(filter) or F.note("No player souls yet.") }
		elseif not search then
			rightRows = filtered(F.playerRows(Browse.apply(Browse.players(dex, class, them), filter, sort)))
		end
	else
		local raids = View.raids(dex)
		local key = F.pick(raids, "key", state.sel.Raids)
		state.sel.Raids = key
		leftRows = F.raidRows(raids, key)
		local raid = key and ns.Raids.byKey(key)
		if not raid then
			rightRows = { F.note("No raid data.") }
		elseif not search then
			local all = View.raidMobs(dex, raid.instanceID, them)
			rightRows = filtered(F.raidMobRows(Browse.apply(all, filter, nil)), all)
			if raid.tbd then
				table.insert(rightRows, 1, F.tbdNote(raid))
			end
		end
	end
	if search then
		rightRows = F.findRows(View.find(dex, search), LOCALIZED_CLASS_NAMES_MALE)
		if #rightRows == 0 then
			rightRows = { F.emptyNote(search) }
		end
	end
	drawChips(comparing and not search and Browse.counts(dex, them, tab) or nil, filter)
	leftList:set(leftRows, selectLeft, keepLeft)
	rightList:set(rightRows, openDetail, keepRight)
end

local function drawMe(dex, keepScroll)
	local card
	if state.owner then
		card = ns.View.meCard(dex, false, nil, 0, meViewNow())
	else
		card = ns.View.meCard(dex, ns.db and ns.db.friends, ns.Net and ns.Net.me(dex), time(), meViewNow())
	end
	local rank = ns.Ranks.of(dex:score())
	crest.icon:SetTexture(rank.emblem)
	crest.rank:SetText(rank.name)
	crest.place:SetText("RANK " .. rank.index .. " OF " .. rank.count)
	crest.score:SetText(ns.View.thousands(rank.score) .. " pts")
	if rank.nextName then
		crest.next:SetText(ns.View.thousands(rank.toNext) .. " pts to |cff" .. C.ACCENT .. rank.nextName .. "|r")
	else
		crest.next:SetText("The highest rank")
	end
	local fill = L.barWidth(rank.progress, LEFT_W - 16)
	setShown(crest.fill, fill ~= nil)
	if fill then
		crest.fill:SetWidth(fill)
	end
	for i, tile in ipairs(tiles) do
		local data = card.tiles[i]
		setShown(tile, data ~= nil)
		if data then
			local value = tostring(data.value or F.DASH)
			tile.value:SetText(data.star and (value .. " " .. F.MARKS.ACCENT_STAR) or value)
			UI.textColor(tile.value, data.color or "WHITE")
			tile.label:SetText(data.label:upper())
		end
	end
	local rows = { { text = "RECORDS", color = C.HEADER, header = true } }
	for _, line in ipairs(F.recordLines(card.records, time(), nil, RAID_CLASS_COLORS, LOCALIZED_CLASS_NAMES_MALE)) do
		rows[#rows + 1] = line
	end
	recordList:set(rows, nil, keepScroll)
end

local function toggleMilestones(value)
	local group = type(value) == "string" and value:match("^group:(.+)$")
	if group then
		state.msOpen[group] = not state.msOpen[group] or nil
		draw("refresh")
	end
end

local function drawFriends(keepLeft, keepRight)
	if bookNow() then
		ns.UIBook.draw(bookBox, keepLeft, keepRight)
		return
	end
	local builder = state.friendsBuilder
	setShown(friendsNote, builder == nil)
	if builder then
		builder(friendsLeft, friendsRight)
	end
end

local function drawToolbar()
	local Browse, tab, browsing = ns.Browse, state.tab, state.owner ~= nil
	local searching = activeSearch() ~= nil
	setShown(searchBox, isCollection(tab))
	local view = tab == "Friends" and friendsViewNow() or meViewNow()
	local book = bookNow()
	local hasViews = tab == "Me" or (tab == "Friends" and not book)
	for _, button in ipairs(viewButtons) do
		setShown(button, hasViews and (tab == "Friends" or ns.View.meView(button.view) == button.view))
		button.on = button.view == view
		paintViewButton(button)
	end
	for _, button in ipairs(modeButtons) do
		setShown(button, tab == "Friends" and ns.UIBook ~= nil)
		button.on = (button.mode == "book") == book
		paintViewButton(button)
	end
	local bookView = book and ns.BookView and ns.BookView.view(ns.db.window.bookView)
	for _, button in ipairs(bookButtons) do
		setShown(button, bookView)
		if bookView then
			button.on = button.bookView == bookView
			if button.bookView == "mine" then
				button.label:SetText(ns.BookView.claimsLabel(ns.UIBook.claimCount()))
			end
			paintViewButton(button)
		end
	end
	local filters = Browse.filters(tab, browsing)
	local showSort = #Browse.sorts(tab, browsing) > 0 and not searching
	local showFilter = #filters > 0 and not searching and not browsing
	setShown(searchHint, state.search == "")
	setShown(sortButton, showSort)
	setShown(showButton, showFilter)
	if not showFilter and showMenu then
		showMenu:Hide()
	end
	local groups = Browse.groups(tab, browsing)
	local showGroup = #groups > 0 and not searching
	setShown(groupButton, showGroup)
	if showGroup then
		groupButton.label:SetText(F.toolLabel("group", Browse.valid(groups, state.group)))
	end
	if showSort then
		sortButton.label:SetText(F.toolLabel("sort", sortFor(tab, browsing), browsing))
	end
	if showFilter then
		showButton.label:SetText(F.toolLabel("show", Browse.valid(filters, state.filter), browsing))
	end
	local edge = (showFilter and showButton) or (showGroup and groupButton) or nil
	sortButton:ClearAllPoints()
	if edge then
		sortButton:SetPoint("RIGHT", edge, "LEFT", -TOOL_GAP, 0)
	else
		sortButton:SetPoint("RIGHT", 0, 0)
	end
	if showSort then
		edge = sortButton
	end
	searchBox:ClearAllPoints()
	searchBox:SetPoint("TOPLEFT", 0, 0)
	if edge then
		searchBox:SetPoint("BOTTOMRIGHT", edge, "BOTTOMLEFT", -TOOL_GAP, 0)
	else
		searchBox:SetPoint("BOTTOMRIGHT", 0, 0)
	end
end

draw = function(action)
	local dex = dexNow()
	if not frame or not dex then
		return
	end
	local tab = state.tab
	local keepLeft, keepRight = F.keepScroll(action)
	local left, right = ns.View.header(dex, bookNow() and "Black Book" or tab)
	titleLeft:ClearAllPoints()
	if state.owner then
		left = F.browseTitle(state.owner, state.savedAt, time())
		titleLeft:SetPoint("LEFT", myDexButton, "RIGHT", 5, 0)
	else
		titleLeft:SetPoint("LEFT", TITLE_H, 0)
	end
	titleLeft:SetPoint("RIGHT", chip, "LEFT", -6, 0)
	local rank = ns.Ranks.of(dex:score())
	chip.label:SetText(rank.name)
	emblem:SetTexture(rank.emblem)
	chip:SetWidth(math.ceil(chip.label:GetStringWidth() or 0) + 12)
	local fill = L.barWidth(rank.progress, BODY_W)
	setShown(rankFill, fill ~= nil)
	if fill then
		rankFill:SetWidth(fill)
	end
	setShown(myDexButton, state.owner ~= nil)
	titleLeft:SetText(left)
	titleRight:SetText(right)
	styleTabs()

	local collection = isCollection(tab)
	drawToolbar()
	leftList:show(collection)
	rightList:show(collection)
	fullList:show(tab == "Milestones")
	setShown(meBox, tab == "Me")
	setShown(divider, tab ~= "Milestones")
	local split = LEFT_W
	if collection then
		split = splitNow()
		applySplit(split)
	elseif tab == "Friends" then
		split = FRIENDS_LEFT_W
	end
	setShown(splitHandle, collection)
	placeDivider(split)
	setShown(friendsBox, tab == "Friends" and not bookNow())
	setShown(bookBox, bookNow())

	setShown(chipBar, false)
	if collection then
		drawLists(dex, keepLeft, keepRight)
	elseif tab == "Me" then
		drawMe(dex, keepRight)
	elseif tab == "Milestones" then
		local rows = F.milestoneGroups(ns.Milestones.list(dex), ns.Milestones.GROUPS, state.msOpen)
		fullList:set(rows, toggleMilestones, keepRight)
	else
		drawFriends(keepLeft, keepRight)
	end

	local detail = state.detail
	if detail then
		local keep
		if detail.search then
			keep = detail.search == activeSearch()
		else
			keep = detail.tab == tab
		end
		local card = keep and detailCard(detail.tab, detail.value, detail.search ~= nil)
		if card then
			pane:setCard(card, true)
		else
			closeDetail(true)
		end
	end
end

local function savePosition()
	local db = ns.db
	local point, _, relPoint, x, y = frame:GetPoint(1)
	if db and db.window and point then
		db.window.point, db.window.relPoint, db.window.x, db.window.y = point, relPoint, x, y
	end
end

local function savedScale()
	local w = ns.db and ns.db.window
	return ns.Settings.scale(w and w.scale) or ns.Settings.SCALE_DEFAULT
end

local function placeWindow()
	local w = ns.db and ns.db.window or {}
	local scale = savedScale()
	frame:SetScale(scale)
	frame:ClearAllPoints()
	if w.point then
		frame:SetPoint(w.point, UIParent, w.relPoint or w.point, w.x or 0, w.y or 0)
	else
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, 60 / scale)
	end
end

local function buildGrip()
	local grip = CreateFrame("Button", nil, frame)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -2, 2)
	grip:SetFrameLevel(frame:GetFrameLevel() + 10)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	local drag
	local function follow()
		local x, y = GetCursorPosition()
		local eff = drag.eff
		local scale = ns.Settings.dragScale(drag.scale, WIDTH * eff, HEIGHT * eff, x - drag.x, drag.y - y)
		if scale ~= frame:GetScale() then
			frame:SetScale(scale)
			frame:ClearAllPoints()
			frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", drag.left * drag.scale / scale, drag.top * drag.scale / scale)
		end
	end
	grip:SetScript("OnMouseDown", function()
		local left, top = frame:GetLeft(), frame:GetTop()
		if not left or not top then
			return
		end
		local x, y = GetCursorPosition()
		drag = { x = x, y = y, left = left, top = top, scale = frame:GetScale(), eff = frame:GetEffectiveScale() }
		grip:SetScript("OnUpdate", follow)
	end)
	grip:SetScript("OnMouseUp", function()
		if not drag then
			return
		end
		grip:SetScript("OnUpdate", nil)
		drag = nil
		local w = ns.db and ns.db.window
		if w then
			w.scale = ns.Settings.scale(frame:GetScale())
		end
		savePosition()
	end)
	grip:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Drag to resize")
		GameTooltip:Show()
	end)
	grip:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
end

local function textButton(parent, text, size)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(size, size)
	button.label = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	button.label:SetPoint("CENTER")
	button.label:SetText(text)
	UI.textColor(button.label, "TITLE")
	button:SetScript("OnEnter", function(self)
		UI.textColor(self.label, "WHITE")
	end)
	button:SetScript("OnLeave", function(self)
		UI.textColor(self.label, "TITLE")
	end)
	return button
end
UI.textButton = textButton

local function buildTitle()
	local bar = CreateFrame("Frame", nil, frame)
	bar:SetPoint("TOPLEFT", PAD, -PAD)
	bar:SetPoint("TOPRIGHT", -PAD, -PAD)
	bar:SetHeight(TITLE_H)
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function()
		frame:StartMoving()
	end)
	bar:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		savePosition()
	end)

	emblem = bar:CreateTexture(nil, "ARTWORK")
	emblem:SetSize(TITLE_H - 4, TITLE_H - 4)
	emblem:SetPoint("LEFT", 1, 0)

	local close = textButton(bar, "\195\151", 14)
	close:SetPoint("RIGHT", 0, 1)
	close:SetScript("OnClick", function()
		frame:Hide()
	end)

	local gear = CreateFrame("Button", nil, bar)
	gear:SetSize(12, 12)
	gear:SetPoint("RIGHT", close, "LEFT", -3, 0)
	gear.icon = gear:CreateTexture(nil, "ARTWORK")
	gear.icon:SetAllPoints()
	gear.icon:SetTexture("Interface\\AddOns\\" .. addonName .. "\\art\\gear.tga")
	L.tint(gear.icon, "HEADER")
	gear:SetScript("OnClick", function()
		if ns.Options then
			ns.Options.toggle()
		end
	end)
	gear:SetScript("OnEnter", function(self)
		L.tint(self.icon, "WHITE")
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Options")
		GameTooltip:Show()
	end)
	gear:SetScript("OnLeave", function(self)
		L.tint(self.icon, "HEADER")
		GameTooltip:Hide()
	end)

	titleRight = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	titleRight:SetPoint("RIGHT", gear, "LEFT", -6, 0)
	UI.textColor(titleRight, "TEXT")
	chip = CreateFrame("Frame", nil, bar, "BackdropTemplate")
	chip:SetSize(60, 14)
	chip:SetPoint("RIGHT", titleRight, "LEFT", -6, 0)
	UI.backdrop(chip, "CHIP_BG", "CHIP_EDGE")
	chip.label = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	chip.label:SetPoint("CENTER", 0, 0)
	UI.textColor(chip.label, "ACCENT")
	myDexButton = UI.button(bar, "\194\171 Friends", 60, 14, function()
		state.tab = "Friends"
		if ns.db and ns.db.window then
			ns.db.window.tab = "Friends"
		end
		UI.showDex(nil, nil)
	end)
	myDexButton:SetPoint("LEFT", 0, 0)
	myDexButton:Hide()

	titleLeft = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	titleLeft:SetPoint("LEFT", TITLE_H, 0)
	titleLeft:SetPoint("RIGHT", chip, "LEFT", -6, 0)
	titleLeft:SetJustifyH("LEFT")
	titleLeft:SetWordWrap(false)
	UI.textColor(titleLeft, "TITLE")

	local track = frame:CreateTexture(nil, "BORDER")
	track:SetHeight(2)
	track:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -1)
	track:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -1)
	UI.fill(track, "TRACK")
	rankFill = frame:CreateTexture(nil, "ARTWORK")
	rankFill:SetHeight(2)
	rankFill:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -1)
	UI.fill(rankFill, "ACCENT")
end

local function typedSearch(box)
	local text = box:GetText()
	if ns.Capture and ns.Capture.plainString(text) then
		return text
	end
	return ""
end

local function stepSort(back)
	unfocusSearch()
	local tab, w = state.tab, ns.db and ns.db.window
	local list = ns.Browse.sorts(tab, state.owner ~= nil)
	if #list == 0 or not w then
		return
	end
	if type(w.sort) ~= "table" then
		w.sort = {}
	end
	w.sort[tab] = ns.Browse.step(list, w.sort[tab], back)
	draw("select")
end

local function pickFilter(id)
	state.filter = id
	if showMenu then
		showMenu:Hide()
	end
	closeDetail(true)
	draw("select")
	log("show", { filter = id, place = state.sel.Mobs, counts = state.filterCounts })
end

local function stepFilter(back)
	unfocusSearch()
	local list = ns.Browse.filters(state.tab, state.owner ~= nil)
	if #list == 0 then
		return
	end
	pickFilter(ns.Browse.step(list, state.filter, back))
end

local function toggleShowMenu()
	unfocusSearch()
	local list = ns.Browse.filters(state.tab, state.owner ~= nil)
	if #list == 0 then
		return
	end
	if not showMenu then
		showMenu = CreateFrame("Frame", nil, frame, "BackdropTemplate")
		showMenu:SetSize(SHOW_W + 26, MENU_ROW_H + 4)
		showMenu:SetPoint("TOPRIGHT", showButton, "BOTTOMRIGHT", 0, -2)
		showMenu:SetFrameStrata("DIALOG")
		UI.backdrop(showMenu, "TAB_BG", "BUTTON_EDGE")
		showMenu.list = UI.newList(showMenu, SHOW_W + 22, MENU_ROW_H, MENU_ROW_H, false)
		showMenu.list.frame:SetPoint("TOPLEFT", 2, -2)
	elseif showMenu:IsShown() then
		showMenu:Hide()
		return
	end
	local current = ns.Browse.valid(list, state.filter)
	local rows = F.showMenuRows(list, current, state.filterCounts)
	showMenu:SetHeight(#rows * MENU_ROW_H + 4)
	showMenu.list.frame:SetHeight(#rows * MENU_ROW_H)
	showMenu.list.height = #rows * MENU_ROW_H
	showMenu.list:set(rows, pickFilter)
	showMenu:Show()
end

local function stepGroup(back)
	unfocusSearch()
	local list = ns.Browse.groups(state.tab, state.owner ~= nil)
	if #list == 0 then
		return
	end
	state.group = ns.Browse.step(list, state.group, back)
	closeDetail(true)
	draw("select")
end

local function buildToolbar()
	local bar = CreateFrame("Frame", nil, frame)
	bar:SetPoint("TOPLEFT", PAD, -(PAD + TITLE_H + 5))
	bar:SetSize(BODY_W, 16)

	searchBox = CreateFrame("EditBox", nil, bar, "BackdropTemplate")
	searchBox:SetAutoFocus(false)
	searchBox:SetMaxLetters(40)
	searchBox:SetFontObject(GameFontHighlightSmall)
	searchBox:SetTextInsets(4, 4, 0, 0)
	UI.backdrop(searchBox, "TAB_BG", "BUTTON_EDGE")
	searchHint = searchBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	searchHint:SetPoint("LEFT", 4, 0)
	searchHint:SetText("Search all souls")
	UI.textColor(searchHint, "MUTED")
	searchBox:SetScript("OnTextChanged", function(self)
		local text = typedSearch(self)
		if text ~= state.search then
			UI.setSearch(text)
		end
	end)
	searchBox:SetScript("OnEscapePressed", function(self)
		self:SetText("")
		self:ClearFocus()
		if state.search ~= "" then
			UI.setSearch("")
		end
	end)
	searchBox:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)

	showButton = UI.button(bar, "Show:", SHOW_W, 16, function(_, button)
		if button == "RightButton" then
			stepFilter(true)
		else
			toggleShowMenu()
		end
	end)
	showButton:SetPoint("RIGHT", 0, 0)
	groupButton = UI.button(bar, "Group:", SHOW_W, 16, function(_, button)
		stepGroup(button == "RightButton")
	end)
	groupButton:SetPoint("RIGHT", 0, 0)
	sortButton = UI.button(bar, "Sort:", SORT_W, 16, function(_, button)
		stepSort(button == "RightButton")
	end)
	for _, button in ipairs({ showButton, groupButton, sortButton }) do
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	end

	for i, id in ipairs(ns.View.FRIENDS_VIEWS) do
		local button = UI.button(bar, ns.View.VIEW_LABELS[id], VIEW_W, 16, function()
			if state.tab == "Friends" then
				UI.setFriendsView(id)
			else
				UI.setMeView(id)
			end
		end)
		button.view = id
		button:SetPoint("LEFT", (i - 1) * (VIEW_W + TOOL_GAP), 0)
		button:SetScript("OnLeave", paintViewButton)
		button:Hide()
		viewButtons[i] = button
	end

	local x = 0
	for i, id in ipairs(BOOK_VIEWS) do
		local button = UI.button(bar, id == "mine" and "My claims" or "Wanted", BOOK_W[id], 16, function()
			UI.setBookView(id)
		end)
		button.bookView = id
		button:SetPoint("LEFT", x, 0)
		button:SetScript("OnLeave", paintViewButton)
		button:Hide()
		bookButtons[i] = button
		x = x + BOOK_W[id] + TOOL_GAP
	end

	local previous
	for i, mode in ipairs({ "book", "board" }) do
		local button = UI.button(bar, mode == "book" and "Black Book" or "Leaderboard", MODE_W[mode], 16, function()
			UI.setFriendsMode(mode)
		end)
		button.mode = mode
		if previous then
			button:SetPoint("RIGHT", previous, "LEFT", -TOOL_GAP, 0)
		else
			button:SetPoint("RIGHT", 0, 0)
		end
		button:SetScript("OnLeave", paintViewButton)
		button:Hide()
		modeButtons[i] = button
		previous = button
	end
end

local function buildSplitHandle(body)
	splitHandle = CreateFrame("Button", nil, body)
	splitHandle:SetWidth(HANDLE_W)
	splitHandle:SetFrameLevel(body:GetFrameLevel() + 10)
	splitHandle:EnableMouse(true)
	local function follow()
		local x = GetCursorPosition()
		local width = ns.Settings.split(splitDrag.start + (x - splitDrag.x) / splitDrag.eff)
		if width ~= splitDrag.split then
			splitDrag.split = width
			applySplit(width)
			placeDivider(width)
		end
	end
	local function stop()
		if not splitDrag then
			return
		end
		splitHandle:SetScript("OnUpdate", nil)
		local width = splitDrag.split
		splitDrag = nil
		local w = ns.db and ns.db.window
		if w then
			w.split = width
		end
		if frame:IsShown() then
			draw("refresh")
		end
	end
	splitHandle:SetScript("OnMouseDown", function()
		unfocusSearch()
		local x = GetCursorPosition()
		local start = splitNow()
		splitDrag = { x = x, start = start, split = start, eff = frame:GetEffectiveScale() or 1 }
		splitHandle:SetScript("OnUpdate", follow)
	end)
	splitHandle:SetScript("OnMouseUp", stop)
	splitHandle:SetScript("OnHide", stop)
	splitHandle:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Drag to resize columns")
		GameTooltip:Show()
	end)
	splitHandle:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
end

local function buildMe(body)
	meBox = CreateFrame("Frame", nil, body)
	meBox:SetAllPoints()

	crest = CreateFrame("Frame", nil, meBox)
	crest:SetPoint("TOPLEFT", 0, 0)
	crest:SetSize(LEFT_W, BODY_H)
	crest.icon = crest:CreateTexture(nil, "ARTWORK")
	crest.icon:SetSize(52, 52)
	crest.icon:SetPoint("TOP", 0, -8)
	crest.rank = crest:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	crest.rank:SetPoint("TOP", crest.icon, "BOTTOM", 0, -6)
	UI.textColor(crest.rank, "ACCENT")
	crest.place = crest:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	crest.place:SetPoint("TOP", crest.rank, "BOTTOM", 0, -2)
	crest.place:SetTextHeight(8)
	UI.textColor(crest.place, "HEADER")
	crest.score = crest:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	crest.score:SetPoint("TOP", crest.place, "BOTTOM", 0, -8)
	UI.textColor(crest.score, "WHITE")
	local track = crest:CreateTexture(nil, "BORDER")
	track:SetSize(LEFT_W - 16, 4)
	track:SetPoint("TOP", crest.score, "BOTTOM", 0, -7)
	UI.fill(track, "TRACK")
	crest.fill = crest:CreateTexture(nil, "ARTWORK")
	crest.fill:SetHeight(4)
	crest.fill:SetPoint("LEFT", track, "LEFT", 0, 0)
	UI.fill(crest.fill, "GOOD")
	crest.next = crest:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	crest.next:SetPoint("TOP", track, "BOTTOM", 0, -5)
	crest.next:SetWidth(LEFT_W - 8)
	UI.textColor(crest.next, "MUTED")

	local rightW = BODY_W - RIGHT_X
	local tileW = (rightW - 2 * TILE_GAP) / 3
	tiles = {}
	for i = 1, 6 do
		local tile = CreateFrame("Frame", nil, meBox, "BackdropTemplate")
		local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
		tile:SetSize(tileW, TILE_H)
		tile:SetPoint("TOPLEFT", RIGHT_X + col * (tileW + TILE_GAP), -2 - row * (TILE_H + TILE_GAP))
		UI.backdrop(tile, "TILE_BG", "TILE_EDGE")
		tile.value = tile:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		tile.value:SetPoint("TOP", 0, -4)
		tile.label = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		tile.label:SetPoint("BOTTOM", 0, 3)
		tile.label:SetTextHeight(7.5)
		UI.textColor(tile.label, "HEADER")
		tiles[i] = tile
	end
	local top = 2 + 2 * (TILE_H + TILE_GAP) + 2
	recordList = UI.newList(meBox, rightW, BODY_H - top, LEFT_ROW_H, true)
	recordList.frame:SetPoint("TOPLEFT", RIGHT_X, -top)
	meBox:Hide()
end

local function buildBody()
	local body = CreateFrame("Frame", nil, frame)
	bodyFrame = body
	body:SetPoint("TOPLEFT", PAD, -BODY_Y)
	body:SetSize(BODY_W, BODY_H)
	if body.SetClipsChildren then
		body:SetClipsChildren(true)
	end

	leftList = UI.newList(body, LEFT_W, BODY_H, LEFT_ROW_H, false)
	leftList.frame:SetPoint("TOPLEFT", 0, 0)
	rightList = UI.newList(body, BODY_W - RIGHT_X, BODY_H, RIGHT_ROW_H, true)
	rightList.frame:SetPoint("TOPLEFT", RIGHT_X, 0)
	fullList = UI.newList(body, BODY_W, BODY_H, FULL_ROW_H, true)
	fullList.frame:SetPoint("TOPLEFT", 0, 0)

	divider = body:CreateTexture(nil, "ARTWORK")
	divider:SetWidth(1)
	divider:SetPoint("TOPLEFT", LEFT_W + 2, 0)
	divider:SetPoint("BOTTOMLEFT", LEFT_W + 2, 0)
	UI.fill(divider, "DIVIDER")
	buildSplitHandle(body)

	friendsBox = CreateFrame("Frame", nil, body)
	friendsBox:SetAllPoints()
	friendsLeft = CreateFrame("Frame", nil, friendsBox)
	friendsLeft:SetPoint("TOPLEFT", 0, 0)
	friendsLeft:SetSize(FRIENDS_LEFT_W, BODY_H)
	friendsRight = CreateFrame("Frame", nil, friendsBox)
	friendsRight:SetPoint("TOPLEFT", FRIENDS_RIGHT_X, 0)
	friendsRight:SetSize(BODY_W - FRIENDS_RIGHT_X, BODY_H)
	friendsNote = friendsBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	friendsNote:SetPoint("CENTER")
	friendsNote:SetText("Friends arrive soon")
	UI.textColor(friendsNote, "MUTED")
	bookBox = CreateFrame("Frame", nil, body)
	bookBox:SetAllPoints()
	bookBox:Hide()

	buildMe(body)

	pane = ns.UIDetail.create(body, PANE_X, BODY_W - PANE_X, BODY_H, function()
		state.detail = nil
	end)

	chipBar = CreateFrame("Frame", nil, frame)
	chipBar:SetPoint("TOPLEFT", PAD, -BODY_Y)
	chipBar:SetSize(BODY_W, CHIP_H - 2)
	for i = 1, 4 do
		local button = UI.button(chipBar, "", 40, CHIP_H - 2, function(self)
			UI.setFilter(self.id)
		end)
		button:SetScript("OnLeave", paintChip)
		chips[i] = button
	end
	chipBar:Hide()
end

local function buildTabs()
	local previous
	for i, name in ipairs(UI.TABS) do
		local button = CreateFrame("Button", nil, frame, "BackdropTemplate")
		button.tab = name
		button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		button.label:SetPoint("CENTER", 0, 0)
		button.underline = button:CreateTexture(nil, "OVERLAY")
		button.underline:SetHeight(2)
		button.underline:SetPoint("BOTTOMLEFT", 3, 0)
		button.underline:SetPoint("BOTTOMRIGHT", -3, 0)
		UI.fill(button.underline, "ACCENT")
		labelTab(button)
		if previous then
			button:SetPoint("LEFT", previous, "RIGHT", 2, 0)
		else
			button:SetPoint("BOTTOMLEFT", PAD, PAD)
		end
		button:SetScript("OnClick", function(self)
			UI.selectTab(self.tab)
		end)
		tabButtons[i] = button
		previous = button
	end
	banner = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	banner:SetPoint("BOTTOMLEFT", PAD + 2, PAD + TAB_H + 1)
	banner:SetPoint("RIGHT", -PAD, 0)
	banner:SetJustifyH("LEFT")
	banner:SetWordWrap(false)
	UI.textColor(banner, F.BROWSE)
	banner:Hide()
end

local function build()
	frame = CreateFrame("Frame", "SoulDexFrame", UIParent, "BackdropTemplate")
	frame:SetSize(WIDTH, HEIGHT)
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	UI.backdrop(frame, "BG", "BORDER", 0.97)
	local shade = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
	shade:SetPoint("TOPLEFT", 1, -1)
	shade:SetPoint("BOTTOMRIGHT", -1, 1)
	L.gradient(shade, "VERTICAL", "SHADE_BOTTOM", 0.97, "SHADE_TOP", 0.97)
	placeWindow()
	buildGrip()
	table.insert(UISpecialFrames, "SoulDexFrame")
	buildTitle()
	buildToolbar()
	buildBody()
	buildTabs()
	frame:SetScript("OnHide", function()
		closeDetail(true)
		clearSearch()
		if ns.UIBook then
			ns.UIBook.reset()
		end
		state.filter, state.group, state.foldView = nil, nil, false
		if showMenu then
			showMenu:Hide()
		end
		state.dex, state.owner, state.compare, state.savedAt = nil, nil, nil, nil
	end)
	frame:Hide()
end

local function ready()
	if ns.db and dexNow() then
		return true
	end
	ns.Print("SoulDex is still loading.")
	return false
end

function UI.toggle()
	if not ready() then
		return
	end
	if not frame then
		build()
	end
	if frame:IsShown() then
		frame:Hide()
	else
		frame:Show()
		draw("open")
	end
end

function UI.showDex(dex, ownerName, savedAt)
	local again = frame ~= nil and frame:IsShown() and ownerName ~= nil and ownerName == state.owner
	state.dex = dex
	state.owner = ownerName
	state.savedAt = ownerName and savedAt or nil
	if not ownerName then
		state.compare = nil
	end
	if not ready() then
		return
	end
	if not frame then
		build()
	end
	if again then
		draw("refresh")
		return
	end
	closeDetail(true)
	clearSearch()
	state.filter, state.group = nil, nil
	frame:Show()
	draw("open")
end

function UI.refresh()
	if frame and frame:IsShown() then
		draw("refresh")
	end
end

function UI.setScale(value)
	local scale = ns.Settings.scale(value)
	local w = ns.db and ns.db.window
	if scale and w then
		local old = savedScale()
		if type(w.x) == "number" and type(w.y) == "number" then
			w.x, w.y = w.x * old / scale, w.y * old / scale
		end
		w.scale = scale
		if frame then
			placeWindow()
		end
	end
	return savedScale()
end

function UI.scale()
	return savedScale()
end

function UI.resetWindow()
	local w = ns.db and ns.db.window
	if not w then
		return
	end
	w.point, w.relPoint, w.x, w.y, w.scale, w.split = nil, nil, nil, nil, nil, nil
	if frame then
		placeWindow()
		applySplit(ns.Settings.SPLIT_DEFAULT)
		UI.refresh()
	end
end

function UI.setTheme(id)
	id = F.applyTheme(id)
	if ns.db and ns.db.settings then
		ns.db.settings.theme = id
	end
	L.repaint()
	UI.refresh()
	return id
end

function UI.isShown()
	return frame ~= nil and frame:IsShown() and true or false
end

function UI.currentTab()
	return state.tab
end

function UI.isBrowsing()
	return state.owner ~= nil
end

function UI.owner()
	return state.owner
end

function UI.setCompare(otherDex)
	state.compare = otherDex
	UI.refresh()
end

function UI.setFriendsTab(builderFn)
	state.friendsBuilder = builderFn
	UI.refresh()
end

function UI.selectTab(name)
	if not isTab(name) then
		return
	end
	state.tab = name
	if ns.db and ns.db.window then
		ns.db.window.tab = name
	end
	clearSearch()
	closeDetail(true)
	if ns.UIBook then
		ns.UIBook.reset()
	end
	if frame and frame:IsShown() then
		draw("tab")
	end
end

function UI.setSearch(text)
	state.search = type(text) == "string" and text or ""
	if searchBox and typedSearch(searchBox) ~= state.search then
		searchBox:SetText(state.search)
	end
	closeDetail(true)
	local action = "select"
	if activeSearch() and not isCollection(state.tab) then
		state.tab = "Mobs"
		action = "tab"
		if ns.db and ns.db.window then
			ns.db.window.tab = "Mobs"
		end
	end
	if frame and frame:IsShown() then
		draw(action)
	end
end

function UI.search()
	return state.search
end

function UI.setFilter(id)
	unfocusSearch()
	state.filter = ns.Browse.valid(ns.Browse.filters(state.tab, state.owner ~= nil), id)
	closeDetail(true)
	if frame and frame:IsShown() then
		draw("select")
	end
end

function UI.setMeView(view)
	if ns.db and ns.db.window then
		ns.db.window.meView = ns.View.meView(view)
	end
	if frame and frame:IsShown() then
		draw("select")
	end
end

function UI.meView()
	return meViewNow()
end

function UI.setFriendsView(view)
	if ns.db and ns.db.window then
		ns.db.window.friendsView = ns.View.friendsView(view)
	end
	if frame and frame:IsShown() then
		draw("select")
	end
end

function UI.friendsView()
	return friendsViewNow()
end

function UI.setFriendsMode(mode)
	if ns.db and ns.db.window then
		ns.db.window.friendsMode = mode == "book" and "book" or nil
	end
	if ns.UIBook then
		ns.UIBook.reset()
	end
	if frame and frame:IsShown() then
		draw("tab")
	end
end

function UI.setBookView(view)
	if ns.db and ns.db.window then
		ns.db.window.bookView = view == "mine" and "mine" or nil
	end
	if ns.UIBook then
		ns.UIBook.reset()
	end
	if frame and frame:IsShown() then
		draw("tab")
	end
end

function UI.friendsMode()
	return bookNow() and "book" or "board"
end

function UI.showBook()
	if not ready() then
		return
	end
	state.tab = "Friends"
	ns.db.window = type(ns.db.window) == "table" and ns.db.window or {}
	ns.db.window.tab, ns.db.window.friendsMode, ns.db.window.bookView = "Friends", "book", nil
	state.dex, state.owner, state.compare, state.savedAt = nil, nil, nil, nil
	state.filter, state.group = nil, nil
	if not frame then
		build()
	end
	clearSearch()
	closeDetail(true)
	if ns.UIBook then
		ns.UIBook.reset()
	end
	if not frame:IsShown() then
		frame:Show()
	end
	draw("tab")
end

function UI.openDetail(value)
	if frame and frame:IsShown() then
		openDetail(value)
	end
end

ns.onLoaded = ns.onLoaded or {}
ns.onCatch = ns.onCatch or {}

table.insert(ns.onLoaded, function(db)
	F.applyTheme(type(db.settings) == "table" and db.settings.theme)
	db.window = type(db.window) == "table" and db.window or {}
	if isTab(db.window.tab) then
		state.tab = db.window.tab
	end
	if db.window.friendsMode ~= "book" then
		db.window.friendsMode = nil
	end
	if db.window.bookView ~= "mine" then
		db.window.bookView = nil
	end
end)

table.insert(ns.onCatch, function()
	if not state.owner then
		UI.refresh()
	end
end)
