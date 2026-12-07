local _, ns = ...

local Options = {}
ns.Options = Options

Options.ITEMS = {
	{ key = "popup", label = "New-soul popup" },
	{ key = "sound", label = "New-soul sound" },
	{ key = "announce", label = "Guild announcements" },
	{ key = "greeting", label = "Login message in chat" },
	{ key = "unitTooltip", label = "\"Soul collected\" on tooltips" },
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

local function addHelp(check, label, item)
	local help = CreateFrame("Frame", nil, check)
	help:SetSize(18, 18)
	help:SetPoint("LEFT", label, "RIGHT", 1, 0)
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
local SIZE_GAP = 4
local THEME_H = 26
local THEME_VALUE_W = 70
local SIZE_HEAD, SIZE_ROW = 20, 22
local BUTTON_GAP, BUTTON_H = 4, 18
local FILL_H = #Options.ITEMS * ROW_H + SIZE_GAP + THEME_H
	+ SIZE_HEAD + #Options.SIZES * SIZE_ROW + BUTTON_GAP + BUTTON_H
local HEIGHT = TOP + FILL_H + 8
local DIM = 0.35
local panel
local sets = {}

local function sync()
	local settings = ns.db and ns.db.settings or {}
	local S = ns.Settings
	for _, set in ipairs(sets) do
		for i, item in ipairs(Options.ITEMS) do
			if item.get then
				set.checks[i]:SetChecked(item.get() == true)
			else
				set.checks[i]:SetChecked(settings[item.key] == true)
			end
		end
		set.theme:SetText(ns.Themes.name(settings.theme))
		local changed = false
		for i, size in ipairs(Options.SIZES) do
			local scale = size.get()
			local stepper = set.steppers[i]
			stepper.value:SetText(S.percent(scale))
			stepper.minus:SetAlpha(scale <= S.SCALE_MIN and DIM or 1)
			stepper.plus:SetAlpha(scale >= S.SCALE_MAX and DIM or 1)
			changed = changed or scale ~= S.SCALE_DEFAULT
		end
		if changed then
			set.reset:Show()
		else
			set.reset:Hide()
		end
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

function Options.testPopup(quiet, rank)
	local dex = ns.dex
	if not (dex and ns.Toast and ns.Ranks and ns.Rarity) then
		return
	end
	local info = { name = "Hogger", classification = "elite" }
	local result = { isNew = true, points = 5, total = dex:uniqueSouls() + 1, kind = "mob" }
	local index = rank or ns.Ranks.of(dex:score()).index
	ns.Toast.show(result, info, { zone = "Elwynn Forest" }, ns.Rarity.color("elite"), ns.Ranks.emblem(index), index)
	if not quiet and ns.db and ns.db.settings.sound and ns.Capture then
		pcall(PlaySound, ns.Capture.soundFor(result))
	end
end

local function fill(parent, left, top, width)
	local UI = ns.UI
	local set = { checks = {}, steppers = {} }
	for i, item in ipairs(Options.ITEMS) do
		local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
		check:SetSize(22, 22)
		check:SetPoint("TOPLEFT", left, top - (i - 1) * ROW_H)
		check:SetHitRectInsets(0, -(width - 34), 0, 0)
		local label = check:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		label:SetPoint("LEFT", check, "RIGHT", 2, 0)
		label:SetText(item.label)
		UI.textColor(label, "TEXT")
		if item.tip then
			addHelp(check, label, item)
		end
		check:SetScript("OnClick", function(self)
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
		set.checks[i] = check
	end

	local right = left + width - 2
	local y = top - #Options.ITEMS * ROW_H - SIZE_GAP
	local themeRule = parent:CreateTexture(nil, "ARTWORK")
	themeRule:SetSize(width, 1)
	themeRule:SetPoint("TOPLEFT", left, y)
	UI.fill(themeRule, "DIVIDER")
	local themeLabel = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	themeLabel:SetPoint("TOPLEFT", left + 6, y - 8)
	themeLabel:SetText("Theme")
	UI.textColor(themeLabel, "TEXT")
	local nextTheme = UI.button(parent, ">", 18, 16, function()
		Options.stepTheme(1)
	end)
	nextTheme:SetPoint("TOPLEFT", right - 18, y - 5)
	local themeName = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	themeName:SetPoint("RIGHT", nextTheme, "LEFT", -4, 0)
	themeName:SetWidth(THEME_VALUE_W)
	themeName:SetJustifyH("CENTER")
	UI.textColor(themeName, "WHITE")
	local previousTheme = UI.button(parent, "<", 18, 16, function()
		Options.stepTheme(-1)
	end)
	previousTheme:SetPoint("RIGHT", themeName, "LEFT", -4, 0)
	set.theme = themeName

	y = y - THEME_H
	local rule = parent:CreateTexture(nil, "ARTWORK")
	rule:SetSize(width, 1)
	rule:SetPoint("TOPLEFT", left, y)
	UI.fill(rule, "DIVIDER")
	local head = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	head:SetPoint("TOPLEFT", left + 6, y - 7)
	head:SetText("SIZE")
	head:SetTextHeight(8)
	UI.textColor(head, "HEADER")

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

	for i, size in ipairs(Options.SIZES) do
		local rowY = y - SIZE_HEAD - (i - 1) * SIZE_ROW
		local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		label:SetPoint("TOPLEFT", left + 6, rowY - 3)
		label:SetText(size.label)
		UI.textColor(label, "TEXT")
		local plus = UI.button(parent, "+", 18, 16, step(size, 1))
		plus:SetPoint("TOPLEFT", right - 18, rowY)
		local value = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		value:SetPoint("RIGHT", plus, "LEFT", -4, 0)
		value:SetWidth(36)
		value:SetJustifyH("CENTER")
		UI.textColor(value, "WHITE")
		local minus = UI.button(parent, "-", 18, 16, step(size, -1))
		minus:SetPoint("RIGHT", value, "LEFT", -4, 0)
		set.steppers[i] = { minus = minus, plus = plus, value = value }
	end

	y = y - SIZE_HEAD - #Options.SIZES * SIZE_ROW - BUTTON_GAP
	local half = math.floor((width - 16) / 2)
	local test = UI.button(parent, "Test popup", half, BUTTON_H, function()
		Options.testPopup()
	end)
	test:SetPoint("TOPLEFT", left + 4, y)
	local resetWindow = UI.button(parent, "Reset window", half, BUTTON_H, function()
		UI.resetWindow()
		sync()
	end)
	resetWindow:SetPoint("LEFT", test, "RIGHT", 4, 0)

	sets[#sets + 1] = set
	return set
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

	fill(panel, 6, -TOP, WIDTH - 12)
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
	fill(page, 12, -56, 240)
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
