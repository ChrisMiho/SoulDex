local _, ns = ...

local UIBook = {}
ns.UIBook = UIBook

local ROW_H, LINE_H, BOX_H, BUTTON_H, GAP = 16, 15, 16, 16, 3
local POST_W, WITHDRAW_W = 38, 64
local INFO_H = 110

local parts = {}
local state = { selected = nil, armed = nil, target = nil }

UIBook.parts = parts

local function boxText(box)
	local text = box:GetText()
	if ns.Capture and ns.Capture.plainString(text) then
		return text
	end
	return ""
end

local function redraw()
	if ns.UI then
		ns.UI.refresh()
	end
end

local function newBox(parent, width, hintText, letters)
	local UI = ns.UI
	local box = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
	box:SetSize(width, BOX_H)
	box:SetAutoFocus(false)
	box:SetMaxLetters(letters)
	box:SetFontObject(GameFontHighlightSmall)
	box:SetTextInsets(4, 4, 0, 0)
	UI.backdrop(box, "PANE_BG", "DIVIDER")
	local hint = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hint:SetPoint("LEFT", 4, 0)
	hint:SetText(hintText)
	UI.textColor(hint, "MUTED")
	local function showHint(self)
		ns.UIList.setShown(hint, boxText(self) == "" and not self:HasFocus())
	end
	box:SetScript("OnEscapePressed", function(self)
		self:SetText("")
		self:ClearFocus()
	end)
	box:SetScript("OnEditFocusGained", showHint)
	box:SetScript("OnEditFocusLost", showHint)
	box:SetScript("OnTextChanged", showHint)
	box.hint, box.showHint = hint, showHint
	return box
end

local function reason()
	local text = boxText(parts.reason)
	return text:match("%S") and text or nil
end

local function unfocus()
	parts.name:ClearFocus()
	parts.reason:ClearFocus()
end

local function posted(bounty)
	state.armed, state.target = nil, nil
	if bounty then
		state.selected = ns.BlackBook.key(bounty.poster, bounty.id)
		parts.name:SetText("")
		parts.reason:SetText("")
	end
	unfocus()
	redraw()
end

local function postTyped()
	local text = boxText(parts.name)
	if not text:match("%S") then
		parts.name:ClearFocus()
		return false
	end
	posted(ns.BookNet.post(text, reason()))
	return true
end

local function postTarget()
	local info = ns.BookNet.targetInfo()
	if info and state.target ~= info.name then
		unfocus()
		state.armed, state.target = nil, info.name
		redraw()
		return
	end
	posted(ns.BookNet.postTarget(reason()))
end

local function post()
	if not postTyped() then
		postTarget()
	end
end

local function withdraw()
	unfocus()
	state.armed, state.target = nil, nil
	if state.selected and ns.BookNet.withdraw(state.selected) then
		state.selected = nil
	end
	redraw()
end

local function selectBounty(key)
	unfocus()
	state.selected, state.armed, state.target = key ~= state.selected and key or nil, nil, nil
	redraw()
end

local function clickSuggestion(name)
	unfocus()
	state.target = nil
	if state.armed ~= name then
		state.armed = name
		redraw()
		return
	end
	local row = ns.BookView.suggestion(parts.suggested or {}, name)
	state.armed = nil
	if not row then
		redraw()
		return
	end
	posted(ns.BookNet.post(row.name, reason() or row.reason, { class = row.class }))
end

local function build(parent)
	local UI = ns.UI
	local leftW, rightW, h = UI.FRIENDS_LEFT_W, UI.FRIENDS_RIGHT_W, UI.FRIENDS_H

	local left = CreateFrame("Frame", nil, parent)
	left:SetPoint("TOPLEFT", 0, 0)
	left:SetSize(leftW, h)
	parts.list = UI.newList(left, leftW, h - 2 * (BOX_H + GAP), ROW_H, false)
	parts.list.frame:SetPoint("TOPLEFT", 0, 0)

	parts.name = newBox(left, leftW - POST_W - GAP, "Name...", 48)
	parts.name:SetPoint("BOTTOMLEFT", 0, BOX_H + GAP)
	parts.name:SetScript("OnEnterPressed", postTyped)
	parts.name:SetScript("OnTextChanged", function(self)
		self:showHint()
		if state.target and boxText(self) ~= "" then
			state.target = nil
			redraw()
		end
	end)
	parts.post = UI.button(left, "Post", POST_W, BUTTON_H, post)
	parts.post:SetPoint("BOTTOMRIGHT", 0, BOX_H + GAP)

	parts.reason = newBox(left, leftW, "Reason...", ns.BlackBook.REASON_MAX)
	parts.reason:SetPoint("BOTTOMLEFT", 0, 0)
	parts.reason:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)

	local right = CreateFrame("Frame", nil, parent)
	right:SetPoint("TOPLEFT", leftW + 5, 0)
	right:SetSize(rightW, h)
	parts.info = UI.newList(right, rightW, INFO_H, LINE_H, true)
	parts.info.frame:SetPoint("TOPLEFT", 0, 0)
	parts.withdraw = UI.button(right, "Withdraw", WITHDRAW_W, BUTTON_H, withdraw)
	parts.withdraw:SetPoint("TOPLEFT", 4, -(INFO_H + 2))
	local top = INFO_H + BUTTON_H + 2 * GAP
	parts.suggest = UI.newList(right, rightW, h - top, ROW_H, false)
	parts.suggest.frame:SetPoint("TOPLEFT", 0, -top)
end

function UIBook.reset()
	state.armed, state.target = nil, nil
end

function UIBook.selected()
	return state.selected
end

function UIBook.draw(parent, keepLeft, keepRight)
	local db, BookNet, V = ns.db, ns.BookNet, ns.BookView
	local book = db and db.blackBook
	local me = BookNet and BookNet.me()
	if not (book and me and V) then
		return
	end
	if not parts.list then
		build(parent)
	end
	local bounty = V.pick(book, state.selected)
	state.selected = bounty and ns.BlackBook.key(bounty.poster, bounty.id) or nil
	parts.list:set(V.listRows(book, me, state.selected, db, RAID_CLASS_COLORS), selectBounty, keepLeft)
	local entry = bounty and ns.BlackBook.dexEntry(db, bounty.target) or nil
	local lines = bounty and V.detailLines(bounty, me, entry, nil, RAID_CLASS_COLORS, LOCALIZED_CLASS_NAMES_MALE)
		or V.hunterRows(book, me)
	parts.info:set(lines, nil, keepRight)
	ns.UIList.setShown(parts.withdraw, V.canWithdraw(bounty, me))
	parts.name.hint:SetText(V.nameHint(state.target))
	ns.UI.textColor(parts.name.hint, state.target and "ACCENT" or "MUTED")
	parts.suggested = BookNet.suggestions()
	if state.armed and not V.suggestion(parts.suggested, state.armed) then
		state.armed = nil
	end
	parts.suggest:set(V.suggestionRows(parts.suggested, state.armed, RAID_CLASS_COLORS), clickSuggestion, true)
end
