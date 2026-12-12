local _, ns = ...

local UIBook = {}
ns.UIBook = UIBook

local ROW_H, LINE_H, BOX_H, BUTTON_H, GAP, PAD = 16, 15, 16, 16, 3, 4
local POST_W, WITHDRAW_W, EDIT_W, SAVE_W, BACK_W = 38, 64, 70, 38, 48
local LIMITS_H = 5 + 2 * ROW_H
local FOOTER_H = 40
local BOTTOM_H = BUTTON_H + 6

local parts = {}
local state = { selected = nil, armed = nil, target = nil, editing = nil, mine = nil, view = nil }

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
	hint:SetPoint("RIGHT", -4, 0)
	hint:SetJustifyH("LEFT")
	hint:SetWordWrap(false)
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

local function typedReason()
	local text = boxText(parts.reason)
	return text:match("%S") and text or nil
end

local function unfocus()
	parts.name:ClearFocus()
	parts.reason:ClearFocus()
	parts.edit:ClearFocus()
end

local function endEdit()
	state.editing = nil
	if parts.edit then
		parts.edit:SetText("")
		parts.edit:ClearFocus()
	end
end

local function posted(bounty)
	state.armed, state.target = nil, nil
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
		parts.name:ClearFocus()
		return false
	end
	posted(ns.BookNet.post(text, typedReason()))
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
	posted(ns.BookNet.postTarget(typedReason()))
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
	parts.edit:SetText(ns.BookView.shownReason(bounty.reason) or "")
	redraw()
	parts.edit:SetFocus()
end

local function saveReason()
	local key = state.editing
	if not key then
		parts.edit:ClearFocus()
		return
	end
	local text = boxText(parts.edit)
	endEdit()
	ns.BookNet.setReason(key, text)
	redraw()
end

local function cancelEdit()
	endEdit()
	redraw()
end

local function selectRow(key)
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
	posted(ns.BookNet.post(row.name, ns.BookView.suggestionReason(row, typedReason()), { class = row.class }))
end

local function buildAdd(right, rightW, h)
	local UI = ns.UI
	local add = CreateFrame("Frame", nil, right)
	add:SetPoint("TOPLEFT", 0, 0)
	add:SetSize(rightW, h)
	parts.add = add
	parts.addHead = UI.newList(add, rightW, ROW_H, ROW_H, false)
	parts.addHead.frame:SetPoint("TOPLEFT", 0, 0)

	local y = ROW_H + 2
	parts.name = newBox(add, rightW - 2 * PAD - POST_W - GAP, ns.BookView.nameHint(nil), ns.BlackBook.NAME_MAX)
	parts.name:SetPoint("TOPLEFT", PAD, -y)
	parts.name:SetScript("OnEnterPressed", postTyped)
	parts.name:SetScript("OnTextChanged", function(self)
		self:showHint()
		if state.target and boxText(self) ~= "" then
			state.target = nil
			redraw()
		end
	end)
	parts.post = UI.button(add, "Post", POST_W, BUTTON_H, post)
	parts.post:SetPoint("TOPRIGHT", -PAD, -y)

	y = y + BOX_H + GAP
	parts.reason = newBox(add, rightW - 2 * PAD, "Reason (optional)", ns.BlackBook.REASON_MAX)
	parts.reason:SetPoint("TOPLEFT", PAD, -y)
	parts.reason:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)

	y = y + BOX_H + GAP + 1
	parts.suggestTop = y
	parts.suggest = UI.newList(add, rightW, h - y, ROW_H, false)
	parts.suggest.frame:SetPoint("TOPLEFT", 0, -y)
end

local function build(parent)
	local UI = ns.UI
	local leftW, rightW, h = UI.FRIENDS_LEFT_W, UI.FRIENDS_RIGHT_W, UI.FRIENDS_H
	parts.h = h

	local left = CreateFrame("Frame", nil, parent)
	left:SetPoint("TOPLEFT", 0, 0)
	left:SetSize(leftW, h)
	parts.list = UI.newList(left, leftW, h - LIMITS_H - 2, ROW_H, false)
	parts.list.frame:SetPoint("TOPLEFT", 0, 0)
	parts.limits = UI.newList(left, leftW, LIMITS_H, ROW_H, false)
	parts.limits.frame:SetPoint("BOTTOMLEFT", 0, 0)

	local right = CreateFrame("Frame", nil, parent)
	right:SetPoint("TOPLEFT", leftW + 5, 0)
	right:SetSize(rightW, h)

	parts.info = UI.newList(right, rightW, h, LINE_H, true)
	parts.info.frame:SetPoint("TOPLEFT", 0, 0)
	parts.footer = UI.newList(right, rightW, FOOTER_H, LINE_H, false)
	parts.footer.frame:SetPoint("BOTTOMLEFT", 0, 0)
	buildAdd(right, rightW, h)

	local top = CreateFrame("Frame", nil, right)
	top:SetPoint("TOPLEFT", 0, 0)
	top:SetSize(rightW, ns.BookView.TOP_H)
	parts.top = top
	parts.back = UI.button(top, "\194\171 Back", BACK_W, BUTTON_H, deselect)
	parts.back:SetPoint("TOPLEFT", PAD, -2)
	top.status = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	top.status:SetPoint("RIGHT", -PAD, 0)
	top.status:SetJustifyH("RIGHT")

	parts.editReason = UI.button(right, "Edit reason", EDIT_W, BUTTON_H, editReason)
	parts.editReason:SetPoint("BOTTOMLEFT", PAD, 2)
	parts.withdraw = UI.button(right, "Withdraw", WITHDRAW_W, BUTTON_H, withdraw)
	parts.withdraw:SetPoint("BOTTOMLEFT", PAD + EDIT_W + GAP, 2)
	parts.edit = newBox(right, rightW - 2 * PAD - SAVE_W - GAP, "Reason (optional)", ns.BlackBook.REASON_MAX)
	parts.edit:SetPoint("BOTTOMLEFT", PAD, 2)
	parts.edit:SetScript("OnEnterPressed", saveReason)
	parts.edit:SetScript("OnEscapePressed", cancelEdit)
	parts.save = UI.button(right, "Save", SAVE_W, BUTTON_H, saveReason)
	parts.save:SetPoint("BOTTOMRIGHT", -PAD, 2)
end

local function showRight(panel)
	local setShown = ns.UIList.setShown
	local editing = state.editing ~= nil
	local mine = state.mine ~= nil
	setShown(parts.add, panel == "add")
	parts.info:show(panel ~= "add")
	parts.footer:show(panel ~= "player")
	setShown(parts.top, panel == "player")
	setShown(parts.back, panel == "player")
	parts.info.frame:ClearAllPoints()
	parts.info.frame:SetPoint("TOPLEFT", 0, panel == "player" and -ns.BookView.TOP_H or 0)
	setShown(parts.editReason, mine and not editing)
	setShown(parts.withdraw, mine and not editing)
	setShown(parts.edit, mine and editing)
	setShown(parts.save, mine and editing)
end

local function drawWanted(book, me, db, keepLeft, keepRight, footerH)
	local B, V = ns.BlackBook, ns.BookView
	local targets = V.targets(book, me, db)
	local picked = V.pick(book, state.selected, me, db, targets)
	if not picked then
		state.selected = nil
	end
	local mine = picked and picked.mine
	state.mine = mine and B.key(mine.poster, mine.id) or nil
	if state.editing and state.editing ~= state.mine then
		endEdit()
	end
	parts.list:set(V.wantedRows(book, me, state.selected, db, RAID_CLASS_COLORS, targets), selectRow, keepLeft)
	parts.name.hint:SetText(V.nameHint(state.target))
	ns.UI.textColor(parts.name.hint, state.target and "ACCENT" or "MUTED")
	if picked then
		showRight("player")
		local status, statusColor = V.status(picked)
		parts.top.status:SetText(status)
		ns.UI.textColor(parts.top.status, statusColor)
		parts.info:setHeight(parts.h - V.TOP_H - (state.mine and BOTTOM_H or 0))
		local entry = B.dexEntry(db, picked.target)
		parts.info:set(V.playerLines(picked, me, entry, nil, RAID_CLASS_COLORS, LOCALIZED_CLASS_NAMES_MALE), nil, keepRight)
		return
	end
	showRight("add")
	parts.addHead:set({ V.addHeader() })
	parts.suggested = ns.BookNet.suggestions()
	if state.armed and not V.suggestion(parts.suggested, state.armed) then
		state.armed = nil
	end
	parts.suggest:setHeight(parts.h - parts.suggestTop - footerH - 2)
	parts.suggest:set(V.suggestionRows(parts.suggested, state.armed, RAID_CLASS_COLORS), clickSuggestion, true)
end

local function drawMine(book, me, db, keepLeft, keepRight, footerH)
	local B, V = ns.BlackBook, ns.BookView
	local dex = B.dexEntries(db)
	local claims = V.claims(book, dex)
	local claim = V.claim(book, state.selected, claims)
	if not claim then
		state.selected = nil
	end
	state.mine = nil
	endEdit()
	parts.list:set(V.mineRows(book, me, state.selected, claims, RAID_CLASS_COLORS), selectRow, keepLeft)
	showRight("story")
	parts.info:setHeight(parts.h - footerH - 2)
	local lines = { V.pickNote() }
	if claim then
		lines = V.storyLines(claim, me, dex[claim.target], nil, RAID_CLASS_COLORS, LOCALIZED_CLASS_NAMES_MALE)
	end
	parts.info:set(lines, nil, keepRight)
end

function UIBook.reset()
	state.armed, state.target = nil, nil
	endEdit()
end

function UIBook.selected()
	return state.selected
end

function UIBook.claimCount()
	local db, BookNet, V = ns.db, ns.BookNet, ns.BookView
	local book = db and db.blackBook
	local me = BookNet and BookNet.me()
	if not (book and me and V) then
		return 0
	end
	return V.mineCount(book, me)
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
	local view = V.view(type(db.window) == "table" and db.window.bookView)
	if view ~= state.view then
		state.view, state.selected, state.armed, state.target = view, nil, nil, nil
		endEdit()
	end
	parts.limits:set(V.limitRows(book, me))
	parts.footer:set({ V.footer() })
	local footerH = math.min(parts.footer.contentH, FOOTER_H)
	parts.footer:setHeight(footerH)
	if view == "mine" then
		drawMine(book, me, db, keepLeft, keepRight, footerH)
	else
		drawWanted(book, me, db, keepLeft, keepRight, footerH)
	end
end
