local _, ns = ...

local UIBook = {}
ns.UIBook = UIBook

local ROW_H, LINE_H, BOX_H, BUTTON_H, GAP = 16, 15, 16, 16, 3
local POST_W, WITHDRAW_W, REASON_W = 38, 64, 48
local INFO_H = 110
local CLOSE_W = 16

local parts = {}
local state = { selected = nil, armed = nil, target = nil, editing = nil, mine = nil }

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

local function endEdit()
	if state.editing then
		state.editing = nil
		parts.reason:SetText("")
	end
end

local function posted(bounty)
	state.armed, state.target, state.editing = nil, nil, nil
	if bounty then
		state.selected = bounty.target
		parts.name:SetText("")
		parts.reason:SetText("")
	end
	unfocus()
	redraw()
end

local function postTyped()
	local text = boxText(parts.name)
	if not text:match("%S") then
		endEdit()
		parts.name:ClearFocus()
		return false
	end
	local typed = reason()
	endEdit()
	posted(ns.BookNet.post(text, typed))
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
	endEdit()
	unfocus()
	state.armed, state.target = nil, nil
	if state.mine then
		ns.BookNet.withdraw(state.mine)
	end
	redraw()
end

local function editReason()
	local bounty = state.mine and ns.db.blackBook.list[state.mine]
	if not bounty then
		return
	end
	unfocus()
	state.armed, state.target, state.editing = nil, nil, state.mine
	parts.reason:SetText(bounty.reason or "")
	parts.reason:SetFocus()
	redraw()
end

local function reasonEntered(self)
	local key = state.editing
	if not key then
		self:ClearFocus()
		return
	end
	local text = boxText(self)
	state.editing = nil
	self:SetText("")
	self:ClearFocus()
	ns.BookNet.setReason(key, text)
	redraw()
end

local function reasonEscaped(self)
	state.editing = nil
	self:SetText("")
	self:ClearFocus()
end

local function selectBounty(key)
	endEdit()
	unfocus()
	state.selected, state.armed, state.target = key ~= state.selected and key or nil, nil, nil
	redraw()
end

local function deselect()
	endEdit()
	unfocus()
	state.selected, state.armed, state.target = nil, nil, nil
	redraw()
end

local function clickSuggestion(name)
	endEdit()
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
	parts.name:SetScript("OnEditFocusGained", function(self)
		self:showHint()
		endEdit()
	end)
	parts.name:SetScript("OnEscapePressed", function(self)
		self:SetText("")
		self:ClearFocus()
		endEdit()
	end)
	parts.post = UI.button(left, "Post", POST_W, BUTTON_H, post)
	parts.post:SetPoint("BOTTOMRIGHT", 0, BOX_H + GAP)

	parts.reason = newBox(left, leftW, "Reason (optional)...", ns.BlackBook.REASON_MAX)
	parts.reason:SetPoint("BOTTOMLEFT", 0, 0)
	parts.reason:SetScript("OnEnterPressed", reasonEntered)
	parts.reason:SetScript("OnEscapePressed", reasonEscaped)

	local right = CreateFrame("Frame", nil, parent)
	right:SetPoint("TOPLEFT", leftW + 5, 0)
	right:SetSize(rightW, h)
	parts.info = UI.newList(right, rightW, INFO_H, LINE_H, true)
	parts.info.frame:SetPoint("TOPLEFT", 0, 0)
	parts.close = UI.textButton(right, "\195\151", CLOSE_W)
	parts.close:SetPoint("TOPRIGHT", 0, 0)
	parts.close:SetFrameLevel(right:GetFrameLevel() + 10)
	parts.close:SetScript("OnClick", deselect)
	parts.close:Hide()
	parts.withdraw = UI.button(right, "Withdraw", WITHDRAW_W, BUTTON_H, withdraw)
	parts.withdraw:SetPoint("TOPLEFT", 4, -(INFO_H + 2))
	parts.edit = UI.button(right, "Reason", REASON_W, BUTTON_H, editReason)
	parts.edit:SetPoint("TOPLEFT", 4 + WITHDRAW_W + GAP, -(INFO_H + 2))
	local top = INFO_H + BUTTON_H + 2 * GAP
	parts.suggest = UI.newList(right, rightW, h - top, ROW_H, false)
	parts.suggest.frame:SetPoint("TOPLEFT", 0, -top)
end

function UIBook.reset()
	state.armed, state.target = nil, nil
	if parts.reason then
		endEdit()
	end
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
	local B = ns.BlackBook
	local targets = V.targets(book, me, db)
	local picked = V.pick(book, state.selected, me, db, targets)
	if not picked then
		state.selected = nil
	end
	local mine = picked and picked.rows and picked.mine
	state.mine = mine and B.key(mine.poster, mine.id) or nil
	parts.list:set(V.listRows(book, me, state.selected, db, RAID_CLASS_COLORS, targets), selectBounty, keepLeft)
	local lines
	if picked then
		local entry = B.dexEntry(db, picked.target)
		local view = picked.rows and V.groupLines or V.detailLines
		lines = view(picked, me, entry, nil, RAID_CLASS_COLORS, LOCALIZED_CLASS_NAMES_MALE)
		lines[1].inset = CLOSE_W + 4
	else
		lines = V.summaryRows(book, me, db, nil, targets)
	end
	parts.info:set(lines, nil, keepRight)
	ns.UIList.setShown(parts.close, picked ~= nil)
	if state.editing and state.editing ~= state.mine then
		endEdit()
	end
	ns.UIList.setShown(parts.withdraw, state.mine ~= nil)
	ns.UIList.setShown(parts.edit, state.mine ~= nil)
	parts.name.hint:SetText(V.nameHint(state.target))
	ns.UI.textColor(parts.name.hint, state.target and "ACCENT" or "MUTED")
	parts.suggested = BookNet.suggestions()
	if state.armed and not V.suggestion(parts.suggested, state.armed) then
		state.armed = nil
	end
	parts.suggest:set(V.suggestionRows(parts.suggested, state.armed, RAID_CLASS_COLORS), clickSuggestion, true)
end
