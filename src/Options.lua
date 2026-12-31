local _, ns = ...

local Options = {}
ns.Options = Options

Options.ITEMS = {
	{ key = "popup", label = "New-soul popup" },
	{ key = "sound", label = "New-soul sound" },
	{ key = "announce", label = "Guild announcements" },
	{ key = "greeting", label = "Login message in chat" },
	{ key = "unitTooltip", label = "\"Soul collected\" on tooltips" },
	{ key = "bookChat", label = "Black Book messages in chat" },
	{ key = "bookAuto", label = "Add players who kill me to the Black Book" },
	{ key = "bookNear", label = "Black Book alert when a listed player is near" },
	{
		key = "minimap", label = "Minimap button",
		get = function()
			return ns.MinimapButton ~= nil and ns.MinimapButton.on()
		end,
		set = function(value)
			if ns.MinimapButton then
				ns.MinimapButton.setOn(value)
			end
		end,
	},
	{
		key = "noCastMacros", label = "I don't use mouseover macros",
		tip = {
			"Fewer Unknown souls in dungeons and raids.",
			"Tick it if you cast Drain Soul and Shadowburn only at your target: souls get their names "
				.. "even while your mouse rests on another mob.",
		},
		warn = "Using mouseover or focus macros? Leave it off, or a soul could get your target's name.",
	},
	{
		key = "log", label = "Diagnostic log",
		get = function()
			return ns.DebugLog ~= nil and ns.DebugLog.isOn()
		end,
		set = function(value)
			if ns.DebugLog then
				ns.DebugLog.setOn(value)
			end
		end,
		tip = {
			"Helps track down a soul that came out Unknown or wrong.",
			"Keeps a record of your catches in your saved variables. Nothing is shown in chat.",
			"Turn it on to help test; /souldex log says where the file is saved.",
		},
	},
}

local HELP_ICON = "Interface\\common\\help-i"
local HELP_SIZE = 18

local function addHelp(owner, label, item, atEdge)
	local help = CreateFrame("Frame", nil, owner)
	help:SetSize(HELP_SIZE, HELP_SIZE)
	if atEdge then
		help:SetPoint("RIGHT", owner, "RIGHT", 0, 0)
	else
		help:SetPoint("LEFT", label, "RIGHT", 1, 0)
	end
	help:EnableMouse(true)
	local icon = help:CreateTexture(nil, "OVERLAY")
	icon:SetAllPoints()
	if icon:SetTexture(HELP_ICON) == false then
		icon:Hide()
		local mark = help:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		mark:SetPoint("CENTER")
		mark:SetText("?")
	end
	help:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(item.label, 1, 1, 1)
		for _, line in ipairs(item.tip) do
			GameTooltip:AddLine(line, nil, nil, nil, true)
		end
		if item.warn then
			GameTooltip:AddLine(item.warn, 1, 0.55, 0.2, true)
		end
		GameTooltip:Show()
	end)
	help:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
end

Options.TABS = { "Game", "Look" }

Options.LOOK_ITEMS = {
	{ key = "motes", label = "Drifting motes" },
}

Options.SIZES = {
	{
		key = "window",
		label = "Window",
		get = function()
			return ns.UI.scale()
		end,
		set = function(scale)
			ns.UI.setScale(scale)
		end,
	},
	{
		key = "popup",
		label = "Popup",
		get = function()
			local settings = ns.db and ns.db.settings
			return ns.Settings.scale(settings and settings.popupScale) or ns.Settings.SCALE_DEFAULT
		end,
		set = function(scale, preview)
			if not (ns.db and ns.db.settings) then
				return
			end
			ns.db.settings.popupScale = scale
			if ns.Toast then
				ns.Toast.rescale()
				if preview then
					Options.testPopup(true)
				end
			end
		end,
	},
}

local WIDTH = 200
local ROW_H = 24
local TOP = 24
local TAB_H = 22
local TAB_BUTTON_H = 20
local SECTION_GAP = 4
local THEME_H = 26
local THEME_VALUE_W = 84
local HEAD_H = 20
local SIZE_ROW = 22
local HINT_H = 26
local HINT_GAP = 4
local BUTTON_GAP, BUTTON_H = 4, 18
local GAME_H = #Options.ITEMS * ROW_H + SECTION_GAP + BUTTON_H
local LOOK_H = THEME_H + HEAD_H + SIZE_ROW + #Options.LOOK_ITEMS * ROW_H + HINT_H
	+ HEAD_H + #Options.SIZES * SIZE_ROW + BUTTON_GAP + BUTTON_H
local HEIGHT = TOP + TAB_H + math.max(GAME_H, LOOK_H) + 8
local DIM = 0.35
local HINT_TEXT = "Grows with your rank."
local HINT_ITEM = { label = "Arrival", tip = { "/souldex test 8 shows the top rank." } }
local panel
local tabs
local sets = {}

local function sync()
	local settings = ns.db and ns.db.settings or {}
	local S = ns.Settings
	local initiate = ns.dex ~= nil and ns.Ranks.of(ns.dex:score()).index == 1
	for _, set in ipairs(sets) do
		for i, item in ipairs(Options.ITEMS) do
			if item.get then
				set.checks[i]:SetChecked(item.get() == true)
			else
				set.checks[i]:SetChecked(settings[item.key] == true)
			end
		end
		for i, item in ipairs(Options.LOOK_ITEMS) do
			set.looks[i]:SetChecked(settings[item.key] == true)
		end
		set.theme:SetText(ns.Themes.name(settings.theme))
		set.arrival:SetText(ns.ToastFx.name(settings.arrival))
		ns.UIList.setShown(set.hint, initiate)
		local changed = false
		for i, size in ipairs(Options.SIZES) do
			local scale = size.get()
			local stepper = set.steppers[i]
			stepper.value:SetText(S.percent(scale))
			stepper.minus:SetAlpha(scale <= S.SCALE_MIN and DIM or 1)
			stepper.plus:SetAlpha(scale >= S.SCALE_MAX and DIM or 1)
			changed = changed or scale ~= S.SCALE_DEFAULT
		end
		ns.UIList.setShown(set.reset, changed)
	end
end

function Options.refresh()
	if #sets > 0 then
		sync()
	end
end

local function step(size, by)
	return function()
		local S = ns.Settings
		local scale = S.scale(size.get() + by * S.SCALE_STEP)
		if scale ~= size.get() then
			size.set(scale, true)
			sync()
		end
	end
end

function Options.stepTheme(by)
	local settings = ns.db and ns.db.settings
	if not settings then
		return
	end
	ns.UI.setTheme(ns.Themes.next(settings.theme, by))
	Options.testPopup(true)
	sync()
end

function Options.stepArrival(by)
	local settings = ns.db and ns.db.settings
	if not settings then
		return
	end
	settings.arrival = ns.ToastFx.next(settings.arrival, by)
	Options.testPopup(true)
	sync()
end

function Options.testPopup(quiet, rank)
	local dex = ns.dex
	if not (dex and ns.Toast and ns.Ranks and ns.Rarity) then
		return
	end
	local info = { name = "Hogger", classification = "elite" }
	local result = { isNew = true, points = 5, total = dex:uniqueSouls() + 1, kind = "mob" }
	local index = rank or ns.Ranks.of(dex:score()).index
	ns.Toast.show(result, info, { zone = "Elwynn Forest" }, ns.Rarity.color("elite"), ns.Ranks.emblem(index), index, true)
	if not quiet and ns.db and ns.db.settings.sound and ns.Capture then
		pcall(PlaySound, ns.Capture.soundFor(result))
	end
end

function Options.testBounty(quiet)
	local dex = ns.dex
	if not (dex and ns.Toast and ns.Toast.showBounty and ns.Ranks and ns.Rarity) then
		return
	end
	local index = ns.Ranks.of(dex:score()).index
	ns.Toast.showBounty({
		role = "claimer", me = "you", color = ns.Rarity.classHex("ROGUE", RAID_CLASS_COLORS),
		result = { isNew = true, points = 10, total = dex:uniqueSouls() + 1, kind = "player" },
		bounties = { { target = "Stabby", poster = "Morwen", claimedBy = "you" } },
	}, ns.Ranks.emblem(index), index)
	if not quiet and ns.db and ns.db.settings.sound and ns.Capture and ns.Capture.bountySound then
		pcall(PlaySound, ns.Capture.bountySound("claimer"))
	end
end

local function untracked(obj)
	return obj
end

local function addSwitch(parent, left, y, width, item, track, onClick)
	local check = track(CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate"))
	check:SetSize(22, 22)
	check:SetPoint("TOPLEFT", left, y)
	check:SetHitRectInsets(0, -(width - 34), 0, 0)
	local label = check:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	label:SetPoint("LEFT", check, "RIGHT", 2, 0)
	label:SetText(item.label)
	local room = width - 34
	local wide = label:GetStringWidth()
	if type(wide) == "number" and wide > room then
		label:SetWidth(room)
		label:SetJustifyH("LEFT")
		label:SetWordWrap(true)
	end
	ns.UI.textColor(label, "TEXT")
	check.label = label
	if item.tip then
		addHelp(check, label, item)
	end
	check:SetScript("OnClick", onClick)
	return check
end

local function addHeading(parent, left, y, width, text, track)
	local rule = track(parent:CreateTexture(nil, "ARTWORK"))
	rule:SetSize(width, 1)
	rule:SetPoint("TOPLEFT", left, y)
	ns.UI.fill(rule, "DIVIDER")
	local head = track(parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
	head:SetPoint("TOPLEFT", left + 6, y - 7)
	head:SetText(text)
	head:SetTextHeight(8)
	ns.UI.textColor(head, "HEADER")
end

local function addPicker(parent, left, y, width, label, onStep, track)
	local UI = ns.UI
	local right = left + width - 2
	local text = track(parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
	text:SetPoint("TOPLEFT", left + 6, y - 3)
	text:SetText(label)
	UI.textColor(text, "TEXT")
	local nextButton = track(UI.button(parent, ">", 18, 16, function()
		onStep(1)
	end))
	nextButton:SetPoint("TOPLEFT", right - 18, y)
	local name = track(parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
	name:SetPoint("RIGHT", nextButton, "LEFT", -4, 0)
	name:SetWidth(THEME_VALUE_W)
	name:SetJustifyH("CENTER")
	UI.textColor(name, "WHITE")
	local previousButton = track(UI.button(parent, "<", 18, 16, function()
		onStep(-1)
	end))
	previousButton:SetPoint("RIGHT", name, "LEFT", -4, 0)
	return name
end

local function fillGame(parent, set, left, top, width, track)
	local UI = ns.UI
	for i, item in ipairs(Options.ITEMS) do
		set.checks[i] = addSwitch(parent, left, top - (i - 1) * ROW_H, width, item, track, function(self)
			if item.set then
				item.set(self:GetChecked() and true or false)
				sync()
			elseif ns.db and ns.db.settings then
				ns.db.settings[item.key] = self:GetChecked() and true or false
				if ns.db.settings[item.key] and ns.Capture then
					pcall(ns.Capture.prepareFor, ns.db, item.key)
				end
				sync()
			end
		end)
	end
	local y = top - #Options.ITEMS * ROW_H - SECTION_GAP
	local resetWindow = track(UI.button(parent, "Reset window", width - 8, BUTTON_H, function()
		UI.resetWindow()
		sync()
	end))
	resetWindow:SetPoint("TOPLEFT", left + 4, y)
end

local function fillLook(parent, set, left, top, width, track)
	local UI = ns.UI
	local right = left + width - 2
	local y = top

	local themeRule = track(parent:CreateTexture(nil, "ARTWORK"))
	themeRule:SetSize(width, 1)
	themeRule:SetPoint("TOPLEFT", left, y)
	UI.fill(themeRule, "DIVIDER")
	set.theme = addPicker(parent, left, y - 5, width, "Theme", Options.stepTheme, track)

	y = y - THEME_H
	addHeading(parent, left, y, width, "POPUP", track)
	y = y - HEAD_H
	set.arrival = addPicker(parent, left, y, width, "Arrival", Options.stepArrival, track)
	y = y - SIZE_ROW

	set.looks = {}
	for i, item in ipairs(Options.LOOK_ITEMS) do
		set.looks[i] = addSwitch(parent, left, y - (i - 1) * ROW_H, width, item, track, function(self)
			if ns.db and ns.db.settings then
				ns.db.settings[item.key] = self:GetChecked() and true or false
				Options.testPopup(true)
				sync()
			end
		end)
	end
	y = y - #Options.LOOK_ITEMS * ROW_H

	local hint = CreateFrame("Frame", nil, parent)
	hint:SetSize(width, HINT_H)
	hint:SetPoint("TOPLEFT", left, y)
	hint.hint = hint:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hint.hint:SetPoint("LEFT", 6, 0)
	hint.hint:SetWidth(width - 6 - HELP_SIZE - HINT_GAP)
	hint.hint:SetJustifyH("LEFT")
	hint.hint:SetWordWrap(true)
	hint.hint:SetText(HINT_TEXT)
	UI.textColor(hint.hint, "MUTED")
	addHelp(hint, hint.hint, HINT_ITEM, true)
	set.hint = hint
	y = y - HINT_H

	addHeading(parent, left, y, width, "SIZE", track)
	local reset = CreateFrame("Button", nil, parent)
	reset:SetSize(36, 14)
	reset:SetPoint("TOPLEFT", right - 36, y - 4)
	reset.label = reset:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	reset.label:SetPoint("RIGHT", 0, 0)
	reset.label:SetText("Reset")
	UI.textColor(reset.label, "MUTED")
	reset:SetScript("OnEnter", function(self)
		UI.textColor(self.label, "WHITE")
	end)
	reset:SetScript("OnLeave", function(self)
		UI.textColor(self.label, "MUTED")
	end)
	reset:SetScript("OnClick", function()
		for _, size in ipairs(Options.SIZES) do
			if size.get() ~= ns.Settings.SCALE_DEFAULT then
				size.set(ns.Settings.SCALE_DEFAULT, false)
			end
		end
		sync()
	end)
	set.reset = reset

	set.steppers = {}
	for i, size in ipairs(Options.SIZES) do
		local rowY = y - HEAD_H - (i - 1) * SIZE_ROW
		local label = track(parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
		label:SetPoint("TOPLEFT", left + 6, rowY - 3)
		label:SetText(size.label)
		UI.textColor(label, "TEXT")
		local plus = track(UI.button(parent, "+", 18, 16, step(size, 1)))
		plus:SetPoint("TOPLEFT", right - 18, rowY)
		local value = track(parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
		value:SetPoint("RIGHT", plus, "LEFT", -4, 0)
		value:SetWidth(36)
		value:SetJustifyH("CENTER")
		UI.textColor(value, "WHITE")
		local minus = track(UI.button(parent, "-", 18, 16, step(size, -1)))
		minus:SetPoint("RIGHT", value, "LEFT", -4, 0)
		set.steppers[i] = { minus = minus, plus = plus, value = value }
	end

	y = y - HEAD_H - #Options.SIZES * SIZE_ROW - BUTTON_GAP
	local half = (width - 8 - BUTTON_GAP) / 2
	local test = track(UI.button(parent, "Test popup", half, BUTTON_H, function()
		Options.testPopup()
	end))
	test:SetPoint("TOPLEFT", left + 4, y)
	local bounty = track(UI.button(parent, "Test bounty", half, BUTTON_H, function()
		Options.testBounty()
	end))
	bounty:SetPoint("TOPLEFT", left + 4 + half + BUTTON_GAP, y)
end

local function newSet()
	local set = { checks = {}, steppers = {}, looks = {} }
	sets[#sets + 1] = set
	return set
end

local function styleTab(tab, on)
	local UI = ns.UI
	UI.backdrop(tab.button, on and "TAB_ON_BG" or "TAB_BG", on and "TAB_ON_EDGE" or "DIVIDER")
	UI.textColor(tab.button.label, on and "TAB_ON_TEXT" or "TAB_TEXT")
	UI.fill(tab.button.underline, "ACCENT")
	ns.UIList.setShown(tab.button.underline, on)
end

function Options.selectTab(name)
	if not tabs or not tabs[name] then
		return
	end
	for tabName, tab in pairs(tabs) do
		local on = tabName == name
		styleTab(tab, on)
		ns.UIList.setShown(tab.holder, on)
		for _, obj in ipairs(tab.members) do
			ns.UIList.setShown(obj, on)
		end
	end
end

local function build()
	local UI = ns.UI
	panel = CreateFrame("Frame", "SoulDexOptionsFrame", UIParent, "BackdropTemplate")
	panel:SetSize(WIDTH, HEIGHT)
	panel:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
	panel:SetFrameStrata("DIALOG")
	panel:SetToplevel(true)
	panel:SetMovable(true)
	panel:SetClampedToScreen(true)
	panel:EnableMouse(true)
	panel:RegisterForDrag("LeftButton")
	panel:SetScript("OnDragStart", panel.StartMoving)
	panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
	UI.backdrop(panel, "BG", "BORDER", 0.97)
	table.insert(UISpecialFrames, "SoulDexOptionsFrame")

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOPLEFT", 8, -6)
	title:SetText("SoulDex Options")
	UI.textColor(title, "TITLE")
	local close = UI.textButton(panel, "\195\151", 14)
	close:SetPoint("TOPRIGHT", -4, -4)
	close:SetScript("OnClick", function()
		panel:Hide()
	end)
	local rule = panel:CreateTexture(nil, "ARTWORK")
	rule:SetHeight(1)
	rule:SetPoint("TOPLEFT", 6, -22)
	rule:SetPoint("TOPRIGHT", -6, -22)
	UI.fill(rule, "DIVIDER")

	local set = newSet()
	local tabWidth = math.floor((WIDTH - 12 - 2) / 2)
	tabs = {}
	local previous
	for _, name in ipairs(Options.TABS) do
		local button = CreateFrame("Button", nil, panel, "BackdropTemplate")
		button:SetSize(tabWidth, TAB_BUTTON_H)
		if previous then
			button:SetPoint("LEFT", previous, "RIGHT", 2, 0)
		else
			button:SetPoint("TOPLEFT", 6, -(TOP + 2))
		end
		button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		button.label:SetPoint("CENTER", 0, 0)
		button.label:SetText(name)
		button.underline = button:CreateTexture(nil, "OVERLAY")
		button.underline:SetHeight(2)
		button.underline:SetPoint("BOTTOMLEFT", 3, 0)
		button.underline:SetPoint("BOTTOMRIGHT", -3, 0)
		button:SetScript("OnClick", function()
			Options.selectTab(name)
		end)
		local holder = CreateFrame("Frame", nil, panel)
		holder:SetAllPoints(panel)
		local tab = { button = button, holder = holder, members = {} }
		tabs[name] = tab
		previous = button
	end
	local function trackIn(tab)
		return function(obj)
			tab.members[#tab.members + 1] = obj
			return obj
		end
	end
	local top = -(TOP + TAB_H)
	fillGame(tabs.Game.holder, set, 6, top, WIDTH - 12, trackIn(tabs.Game))
	fillLook(tabs.Look.holder, set, 6, top, WIDTH - 12, trackIn(tabs.Look))
	Options.selectTab("Game")
	panel:SetScript("OnShow", sync)
	panel:Hide()
end

function Options.toggle()
	if not ns.db then
		return
	end
	if not panel then
		build()
	end
	if panel:IsShown() then
		panel:Hide()
	else
		panel:Show()
		sync()
	end
end

function Options.register()
	local api = Settings
	if type(api) ~= "table" or type(api.RegisterCanvasLayoutCategory) ~= "function"
		or type(api.RegisterAddOnCategory) ~= "function" then
		return false
	end
	local page = CreateFrame("Frame", "SoulDexSettingsPanel", UIParent)
	page:Hide()
	local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("SoulDex")
	local note = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	note:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
	note:SetText("Their souls. Your collection. Type /souldex or /dex to open the window.")
	local set = newSet()
	local y = -56
	addHeading(page, 12, y, 240, "GAME", untracked)
	fillGame(page, set, 12, y - HEAD_H, 240, untracked)
	y = y - HEAD_H - GAME_H - SECTION_GAP
	addHeading(page, 12, y, 240, "LOOK", untracked)
	fillLook(page, set, 12, y - HEAD_H, 240, untracked)
	page:SetScript("OnShow", sync)
	local ok, category = pcall(api.RegisterCanvasLayoutCategory, page, "SoulDex")
	if not ok or category == nil then
		return false
	end
	return (pcall(api.RegisterAddOnCategory, category))
end

ns.onLoaded = ns.onLoaded or {}
table.insert(ns.onLoaded, function()
	pcall(Options.register)
end)
