describe("UI", function()
	local STUBBED = {
		"CreateFrame", "UIParent", "UISpecialFrames", "GameFontNormal", "GameFontHighlightSmall",
		"RAID_CLASS_COLORS", "SoulDexFrame", "SoulDexOptionsFrame", "date", "UnitName", "time", "LibStub",
		"Settings", "SoulDexSettingsPanel",
		"StaticPopupDialogs", "StaticPopup_Show", "IsInGuild", "GetCursorPosition", "GameTooltip",
	}
	local saved, created, ns

	local Stub = {}
	local methods = {
		Show = function(self) self.shown = true end,
		Hide = function(self) self.shown = false end,
		IsShown = function(self) return self.shown end,
		SetScript = function(self, name, fn) self.scripts[name] = fn end,
		SetText = function(self, text) self.text = text end,
		GetText = function(self) return self.text end,
		SetSize = function(self, w, h) self.w, self.h = w, h end,
		SetWidth = function(self, w) self.w = w end,
		SetHeight = function(self, h) self.h = h end,
		SetBackdropBorderColor = function(self, r, g, b) self.edge = { r, g, b } end,
		SetScale = function(self, scale) self.scale = scale end,
		SetAlpha = function(self, alpha) self.alpha = alpha end,
		SetPoint = function(self, ...) self.point = { ... } end,
		SetChecked = function(self, value) self.checked = value end,
		GetChecked = function(self) return self.checked end,
		GetStringWidth = function() return 30 end,
		GetStringHeight = function() return 24 end,
		GetFrameLevel = function() return 1 end,
		GetPoint = function() return "TOPLEFT", nil, "BOTTOMLEFT", 100, 500 end,
		SetVerticalScroll = function(self, y) self.vscroll = y end,
	}
	Stub.__index = function(_, key)
		return methods[key] or function() end
	end
	local function stub(kind)
		local s = setmetatable({ kind = kind, shown = true, scripts = {} }, Stub)
		s.CreateTexture = function() return stub("Texture") end
		s.CreateFontString = function() return stub("FontString") end
		return s
	end

	local function find(kind, pred)
		for _, f in ipairs(created) do
			if f.kind == kind and pred(f) then
				return f
			end
		end
	end

	before_each(function()
		saved = {}
		for _, name in ipairs(STUBBED) do
			saved[name] = _G[name]
		end
		created = {}
		_G.CreateFrame = function(kind, name, parent)
			local f = stub(kind)
			f.parent = parent
			created[#created + 1] = f
			if name then
				_G[name] = f
			end
			return f
		end
		_G.UIParent = stub("Frame")
		_G.UISpecialFrames = {}
		_G.GameFontNormal, _G.GameFontHighlightSmall = {}, {}
		_G.RAID_CLASS_COLORS = { ROGUE = { r = 1, g = 0.96, b = 0.41 } }
		_G.date = os.date
		_G.time = function() return 5000 end

		ns = {
			RaidData = {
				{ key = "BD", name = "The Barrow Deeps", bossCount = 8, tbd = true, mobs = {} },
				{
					key = "MC",
					name = "Molten Core",
					instanceID = 409,
					mobs = { { id = 12118, name = "Lucifron", boss = true }, { id = 11671, name = "Core Hound" } },
				},
			},
			Print = function() end,
		}
		for _, file in ipairs({
			"Themes", "ToastFx", "Settings", "Raids", "Points", "Rarity", "Ranks", "Flavour", "Dex", "Milestones", "View",
			"Browse", "UIFormat", "UIList", "UI", "UIDetail", "Options",
		}) do
			LoadAddonFile("src/" .. file .. ".lua", ns)
		end
	end)

	after_each(function()
		for _, name in ipairs(STUBBED) do
			_G[name] = saved[name]
		end
	end)

	local function loadDb()
		local db = { settings = ns.Settings.normalise(nil), window = { tab = "Players" } }
		ns.db = db
		ns.dex = ns.Dex.new(db)
		for _, fn in ipairs(ns.onLoaded) do
			fn(db)
		end
		local ctx = { time = 1000, myLevel = 20, zone = "Elwynn Forest", group = "Eastern Kingdoms", x = 1, y = 2 }
		ns.dex:recordMob({ name = "Hogger", level = 11, classification = "elite" }, ctx)
		ns.dex:recordPlayer({ name = "Stab", realm = "R", level = 38, class = "ROGUE", race = "Orc" }, ctx)
		ns.dex:recordRaid({ name = "Lucifron", classification = "elite" }, ctx, 409, 12118)
		return db
	end

	it("loads and exposes its API", function()
		for _, fn in ipairs({ "toggle", "showDex", "refresh", "setFriendsTab", "setCompare", "selectTab" }) do
			assert.equal("function", type(ns.UI[fn]), fn)
		end
		assert.equal("function", type(ns.Options.toggle))
		assert.equal("function", type(ns.UIList.new))
		assert.is_nil(ns.UIList.barWidth(nil, 100))
		assert.is_nil(ns.UIList.barWidth(0, 100))
		assert.equal(1, ns.UIList.barWidth(0.001, 100))
		assert.equal(50, ns.UIList.barWidth(0.5, 100))
		assert.equal(100, ns.UIList.barWidth(3, 100))
		assert.equal(2, #ns.onLoaded)
		assert.equal(1, #ns.onCatch)
	end)

	it("does nothing but print before the saved variables load", function()
		local printed
		ns.Print = function(text) printed = text end
		ns.UI.toggle()
		assert.is_truthy(printed)
		assert.is_nil(_G.SoulDexFrame)
	end)

	it("opens, draws every tab and detail, and closes", function()
		local db = loadDb()
		ns.UI.toggle()
		local frame = _G.SoulDexFrame
		assert.is_true(frame.shown)
		assert.same({ "SoulDexFrame" }, _G.UISpecialFrames)

		ns.UI.openDetail("Stab-R")
		for _, tab in ipairs({ "Me", "Mobs", "Raids", "Milestones", "Friends", "Players" }) do
			ns.UI.selectTab(tab)
			assert.equal(tab, db.window.tab)
		end
		ns.UI.selectTab("Mobs")
		ns.UI.openDetail("Hogger")
		ns.UI.selectTab("Raids")
		ns.UI.openDetail(12118)
		ns.onCatch[1]({}, {})

		ns.UI.toggle()
		assert.is_false(frame.shown)
	end)

	it("selects a TBD raid with no instance id and shows its note; other raids still list", function()
		loadDb()
		local F, View = ns.UIFormat, ns.View
		local selected, noted, notes, listedFor = nil, nil, {}, nil
		local raidRows, tbdNote, note, raidMobs = F.raidRows, F.tbdNote, F.note, View.raidMobs
		F.raidRows = function(rows, sel)
			selected = sel
			return raidRows(rows, sel)
		end
		F.tbdNote = function(raid)
			noted = raid
			return tbdNote(raid)
		end
		F.note = function(text)
			notes[text] = true
			return note(text)
		end
		View.raidMobs = function(dex, instanceID, other)
			listedFor = instanceID
			return raidMobs(dex, instanceID, other)
		end
		ns.UI.toggle()
		ns.UI.selectTab("Raids")
		assert.equal("BD", selected)
		assert.equal("BD", noted.key)
		assert.is_nil(notes["No raid data."])
		assert.is_truthy(find("Button", function(f) return f.value == "BD" end))

		noted = nil
		local row = find("Button", function(f) return f.value == "MC" end)
		row.scripts.OnClick(row)
		assert.equal("MC", selected)
		assert.equal(409, listedFor)
		assert.is_nil(noted)
		ns.UI.openDetail(12118)
	end)

	it("draws the Me tab on an empty dex and on a populated one", function()
		local db = loadDb()
		ns.dex = ns.Dex.new({})
		ns.UI.toggle()
		ns.UI.selectTab("Me")
		assert.equal("Me", db.window.tab)
		local function rowWith(text)
			return find("Button", function(f)
				local left = rawget(f, "left")
				return left and left.text == text
			end)
		end
		local function textShown(text)
			return find("Frame", function(f)
				for _, key in ipairs({ "rank", "place", "label", "value" }) do
					local fs = rawget(f, key)
					if fs and fs.text == text then
						return true
					end
				end
				return false
			end)
		end
		assert.is_truthy(rowWith("RECORDS"))
		assert.is_truthy(rowWith("Most claimed"))
		assert.is_truthy(textShown("Initiate"))
		assert.is_truthy(textShown("RANK 1 OF 8"))
		assert.is_truthy(textShown("SOULS TAKEN"))
		assert.is_truthy(textShown("AMONG FRIENDS"))
		assert.is_nil(rowWith("Unknown souls"))
		ns.dex = ns.Dex.new(db)
		ns.dex:recordUnknown({ time = 5, zone = "Elwynn Forest", group = "Eastern Kingdoms" })
		ns.onCatch[1]({}, {})
		assert.is_truthy(rowWith("Unknown souls"))
		assert.is_truthy(rowWith("Zones hunted"))
		ns.UI.showDex(ns.Dex.new({}), "Ann")
		assert.equal("Me", ns.UI.currentTab())
		assert.is_nil(textShown("AMONG FRIENDS"))
		assert.is_truthy(textShown("ZONES"))
	end)

	it("the Me tab has three views; the choice is saved and shown", function()
		local db = loadDb()
		ns.UI.toggle()
		ns.UI.selectTab("Me")
		local function viewButton(text)
			return find("Button", function(f)
				local label = rawget(f, "label")
				return rawget(f, "view") and label and label.text == text
			end)
		end
		local function tileShown(text)
			return find("Frame", function(f)
				local label = rawget(f, "label")
				return f.shown and rawget(f, "value") and label and label.text == text
			end)
		end
		local all, mobs, pvp = viewButton("All"), viewButton("Mobs"), viewButton("PvP")
		assert.is_true(all.shown and mobs.shown and pvp.shown)
		assert.is_true(all.on)
		assert.is_truthy(tileShown("SOULS TAKEN"))

		pvp.scripts.OnClick(pvp)
		assert.equal("pvp", db.window.meView)
		assert.equal("pvp", ns.UI.meView())
		assert.is_true(pvp.on)
		assert.is_falsy(all.on)
		assert.is_truthy(tileShown("PLAYER SOULS"))
		assert.is_nil(tileShown("SOULS TAKEN"))

		mobs.scripts.OnClick(mobs)
		assert.is_truthy(tileShown("MOB SOULS"))
		ns.UI.setMeView("junk")
		assert.equal("all", db.window.meView)

		db.window.meView = 42
		ns.UI.refresh()
		assert.equal("all", ns.UI.meView())

		ns.UI.selectTab("Mobs")
		assert.is_false(all.shown)
	end)

	it("browsing a friend: a taller, blue-edged window with a banner; your own dex puts it back", function()
		loadDb()
		local F = ns.UIFormat
		local named = {}
		local browseBanner = F.browseBanner
		F.browseBanner = function(owner)
			named[#named + 1] = owner
			return browseBanner(owner)
		end
		ns.UI.toggle()
		local frame = _G.SoulDexFrame
		local own = frame.edge
		assert.equal(300, frame.h)
		assert.equal(0, #named)

		ns.UI.showDex(ns.Dex.new({}), "Ann Bell")
		assert.equal(332, frame.h)
		assert.same({ F.hexRGB(F.BROWSE) }, frame.edge)
		assert.equal("Ann Bell", named[#named])
		local tab = find("Button", function(f) return rawget(f, "tab") == "Raids" end)
		assert.same({ F.hexRGB(F.BROWSE_DIM) }, tab.edge)
		local me = find("Button", function(f) return rawget(f, "tab") == "Me" end)
		assert.equal("Ann", me.label.text)

		ns.UI.showDex(nil, nil)
		assert.equal("Me", me.label.text)
		assert.equal(300, frame.h)
		assert.same(own, frame.edge)
		assert.are_not.same({ F.hexRGB(F.BROWSE_DIM) }, tab.edge)
	end)

	it("the search box shows on Mobs, Players and Raids only", function()
		loadDb()
		ns.UI.toggle()
		local box = find("EditBox", function() return true end)
		for tab, shown in pairs({ Me = false, Mobs = true, Players = true, Raids = true, Milestones = false,
			Friends = false }) do
			ns.UI.selectTab(tab)
			assert.equal(shown, box.shown, tab)
		end
	end)

	it("keeps the left list's scroll on selection and both on a catch; a tab switch resets", function()
		local db = loadDb()
		db.window.tab = "Mobs"
		for _, fn in ipairs(ns.onLoaded) do
			fn(db)
		end
		for i = 1, 20 do
			local ctx = { time = 1000, zone = string.format("Zone %02d", i), group = "Kalimdor" }
			ns.dex:recordMob({ name = "Mob " .. i }, ctx)
			ns.dex:recordMob({ name = "Other " .. i }, { time = 1000, zone = "Zone 20", group = "Kalimdor" })
		end
		ns.UI.toggle()
		local scrolls = {}
		for _, f in ipairs(created) do
			if f.kind == "ScrollFrame" then
				scrolls[#scrolls + 1] = f
			end
		end
		local left, right = scrolls[1], scrolls[2]
		left.scripts.OnMouseWheel(left, -3)
		right.scripts.OnMouseWheel(right, -1)
		assert.is_true(left.vscroll > 0)
		local leftScroll = left.vscroll

		local row = find("Button", function(f) return f.value == "Zone 20" end)
		row.scripts.OnClick(row)
		assert.equal(leftScroll, left.vscroll)
		assert.equal(0, right.vscroll)

		right.scripts.OnMouseWheel(right, -1)
		local rightScroll = right.vscroll
		assert.is_true(rightScroll > 0)
		ns.onCatch[1]({}, {})
		assert.equal(leftScroll, left.vscroll)
		assert.equal(rightScroll, right.vscroll)

		ns.UI.selectTab("Players")
		assert.equal(0, left.vscroll)
		assert.equal(0, right.vscroll)
	end)

	it("hands the Friends tab to a registered builder", function()
		loadDb()
		local got
		ns.UI.setFriendsTab(function(left, right) got = { left, right } end)
		ns.UI.toggle()
		ns.UI.selectTab("Friends")
		assert.is_table(got[1])
		assert.is_table(got[2])
	end)

	it("zooms the window by dragging its corner, keeping the top-left corner in place", function()
		local db = loadDb()
		ns.UI.toggle()
		local frame = _G.SoulDexFrame
		frame.scale = 1
		frame.GetScale = function(self) return self.scale end
		frame.GetEffectiveScale = function(self) return self.scale end
		frame.GetLeft = function() return 100 end
		frame.GetTop = function() return 600 end
		local grip
		for _, f in ipairs(created) do
			if not grip and f.kind == "Button" and f.scripts.OnMouseDown then
				grip = f
			end
		end
		local cursor = { 500, 300 }
		_G.GetCursorPosition = function() return cursor[1], cursor[2] end
		grip.scripts.OnMouseDown(grip)
		cursor = { 538, 270 }
		grip.scripts.OnUpdate(grip)
		assert.equal(1.1, frame.scale)
		assert.same({ "TOPLEFT", _G.UIParent, "BOTTOMLEFT", 100 / 1.1, 600 / 1.1 }, frame.point)
		grip.scripts.OnMouseUp(grip)
		assert.equal(1.1, db.window.scale)
		assert.is_nil(grip.scripts.OnUpdate)
		assert.equal(1.1, ns.UI.scale())
	end)

	it("browses another dex and back", function()
		loadDb()
		local friend = ns.Dex.new({})
		friend:recordMob({ name = "Wolf" }, { time = 5, zone = "Durotar", group = "Kalimdor" })
		ns.UI.showDex(friend, "Pal")
		ns.UI.setCompare(ns.dex)
		ns.UI.selectTab("Mobs")
		ns.UI.openDetail("Wolf")
		assert.is_true(ns.UI.isBrowsing())
		ns.UI.showDex(nil, nil)
		assert.is_false(ns.UI.isBrowsing())
	end)

	it("shows '« Friends' while browsing; it goes back to the Friends list on your own dex", function()
		loadDb()
		local friend = ns.Dex.new({})
		ns.UI.showDex(friend, "Pal")
		ns.UI.selectTab("Mobs")
		local button = find("Button", function(f)
			local label = rawget(f, "label")
			return label and label.text == "\194\171 Friends"
		end)
		assert.is_true(button.shown)
		button.scripts.OnClick(button)
		assert.is_false(ns.UI.isBrowsing())
		assert.is_false(button.shown)
		assert.equal("Friends", ns.UI.currentTab())

		ns.UI.showDex(friend, "Pal")
		local frame = _G.SoulDexFrame
		frame:Hide()
		frame.scripts.OnHide(frame)
		assert.is_false(ns.UI.isBrowsing())
	end)

	it("draws the Friends tab: leaderboard, add box and remove", function()
		_G.UnitName = function() return "Fel" end
		_G.time = function() return 5000 end
		_G.LibStub = nil
		local popup
		_G.StaticPopupDialogs = {}
		_G.StaticPopup_Show = function(name) popup = name end
		_G.IsInGuild = function() return false end
		for _, file in ipairs({ "Comm", "Friends", "Shards", "Capture", "Net" }) do
			LoadAddonFile("src/" .. file .. ".lua", ns)
		end
		local db = loadDb()
		db.friends.Ann = { added = true, seen = 4990, summary = { score = 99, mobs = 1, players = 0, raids = 0 } }
		ns.UI.toggle()
		ns.UI.selectTab("Friends")
		local function rowWith(text)
			return find("Button", function(f)
				local left = rawget(f, "left")
				return left and left.text == text
			end)
		end
		assert.is_truthy(rowWith("1. Ann"))
		assert.is_truthy(rowWith("2. Fel (you)"))

		local box
		for _, f in ipairs(created) do
			if f.kind == "EditBox" then
				box = f
			end
		end
		box.GetText = function() return "bob" end
		box.scripts.OnEnterPressed(box)
		assert.is_true(db.friends.Bob.added)

		local row = find("Button", function(f) return f.value == "Ann" end)
		row.scripts.OnClick(row)
		assert.is_truthy(rowWith("Raids completed"))
		local function shownCrosses()
			local out = {}
			for _, f in ipairs(created) do
				local label = rawget(f, "label")
				if label and label.text == "\195\151" and f.shown then
					out[f] = true
				end
			end
			return out
		end
		local tip = {}
		local savedTooltip = _G.GameTooltip
		_G.GameTooltip = {
			SetOwner = function() end,
			SetText = function(_, text) tip.name = text end,
			Show = function() tip.shown = true end,
			Hide = function() tip.shown = false end,
		}
		local before = shownCrosses()
		row.scripts.OnEnter(row)
		assert.equal("Ann", tip.name)
		assert.is_true(tip.shown)
		local remove
		for f in pairs(shownCrosses()) do
			if not before[f] then
				assert.is_nil(remove)
				remove = f
			end
		end
		row.IsMouseOver = function() return true end
		ns.UI.refresh()
		assert.is_true(remove.shown)
		row.IsMouseOver = nil
		row.scripts.OnLeave(row)
		assert.is_false(tip.shown)
		_G.GameTooltip = savedTooltip
		remove.scripts.OnClick(remove)
		assert.is_false(db.friends.Ann.added)

		local cleanUp = find("Button", function(f)
			local label = rawget(f, "label")
			return label and label.text == "Clean up"
		end)
		cleanUp.scripts.OnClick(cleanUp)
		assert.equal("SOULDEX_CLEANUP", popup)
		assert.is_not_nil(db.friends.Ann)
		_G.StaticPopupDialogs[popup].OnAccept()
		assert.is_nil(db.friends.Ann)
		assert.is_true(db.friends.Bob.added)
	end)

	it("the Friends tab has three leaderboard views; the choice is saved apart from the Me tab's", function()
		_G.UnitName = function() return "Fel" end
		_G.time = function() return 5000 end
		_G.LibStub = nil
		_G.StaticPopupDialogs = {}
		_G.StaticPopup_Show = function() end
		_G.IsInGuild = function() return false end
		for _, file in ipairs({ "Comm", "Friends", "Shards", "Capture", "Net" }) do
			LoadAddonFile("src/" .. file .. ".lua", ns)
		end
		local db = loadDb()
		db.friends.Ann = { added = true, seen = 4990, summary = { score = 9999, mobs = 0, players = 5, raids = 0 } }
		db.friends.Bob = { added = true, seen = 4990, summary = { score = 1, mobs = 7, players = 0, raids = 0 } }
		ns.UI.toggle()
		ns.UI.selectTab("Friends")
		local function viewButton(text)
			return find("Button", function(f)
				local label = rawget(f, "label")
				return rawget(f, "view") and label and label.text == text
			end)
		end
		local function rowRight(text)
			local row = find("Button", function(f)
				local left = rawget(f, "left")
				return f.shown and left and left.text == text
			end)
			return row and row.right.text
		end
		local all, mobs, pvp = viewButton("All"), viewButton("Mobs"), viewButton("PvP")
		assert.is_true(all.shown and mobs.shown and pvp.shown)
		assert.is_true(all.on)
		assert.equal("all", ns.UI.friendsView())
		assert.equal("9,999", rowRight("1. Ann"))
		assert.is_truthy(rowRight("2. Fel (you)"))
		assert.equal("1", rowRight("3. Bob"))

		mobs.scripts.OnClick(mobs)
		assert.equal("mobs", db.window.friendsView)
		assert.is_nil(db.window.meView)
		assert.is_true(mobs.on)
		assert.is_falsy(all.on)
		assert.equal("7", rowRight("1. Bob"))
		assert.equal(tostring(ns.dex:uniqueMobs()), rowRight("2. Fel (you)"))
		assert.equal("0", rowRight("3. Ann"))

		pvp.scripts.OnClick(pvp)
		assert.equal("pvp", ns.UI.friendsView())
		assert.equal("5", rowRight("1. Ann"))
		assert.equal("1", rowRight("2. Fel (you)"))
		assert.equal("0", rowRight("3. Bob"))

		ns.UI.selectTab("Me")
		assert.is_true(all.on)
		assert.is_falsy(pvp.on)
		assert.equal("all", ns.UI.meView())
		ns.UI.selectTab("Friends")
		assert.is_true(pvp.on)

		ns.UI.setFriendsView("junk")
		assert.equal("all", db.window.friendsView)
		db.window.friendsView = 42
		ns.UI.refresh()
		assert.equal("all", ns.UI.friendsView())
		assert.equal("9,999", rowRight("1. Ann"))

		ns.UI.selectTab("Milestones")
		assert.is_false(all.shown)
	end)

	it("the Friends tab has a Bounties view; the Me tab never shows or saves it", function()
		_G.UnitName = function() return "Fel" end
		_G.time = function() return 5000 end
		_G.LibStub = nil
		_G.StaticPopupDialogs = {}
		_G.StaticPopup_Show = function() end
		_G.IsInGuild = function() return false end
		for _, file in ipairs({ "Comm", "Friends", "Shards", "Capture", "Net", "BlackBook", "BookView", "UIBook" }) do
			LoadAddonFile("src/" .. file .. ".lua", ns)
		end
		local db = loadDb()
		db.friends.Ann = { added = true, seen = 4990, summary = { score = 9999, mobs = 0, players = 5, raids = 0 } }
		local B = ns.BlackBook
		db.blackBook = B.normalise(nil)
		for _, name in ipairs({ "One", "Two", "Three" }) do
			B.post(db.blackBook, "Bob", name, 100)
		end
		B.claim(db.blackBook, "One", "Zed", 200)
		B.claim(db.blackBook, "Two", "Zed", 86400 * 3)
		B.claim(db.blackBook, "Three", "Fel", 300)
		ns.UI.toggle()
		ns.UI.selectTab("Friends")
		local function labelled(text, viewOnly)
			return find("Button", function(f)
				local label = rawget(f, "label")
				return (not viewOnly or rawget(f, "view")) and label and label.text == text
			end)
		end
		local function rowWith(text)
			return find("Button", function(f)
				local left = rawget(f, "left")
				return f.shown and left and left.text == text
			end)
		end
		local bounties = labelled("Bounties", true)
		local cleanUp = labelled("Clean up")
		local addBox = find("EditBox", function(f) return f.parent == cleanUp.parent end)
		local hunterList = find("ScrollFrame", function(f) return f.parent == cleanUp.parent end)
		local top = find("Frame", function(f) return rawget(f, "status") ~= nil end)
		local info = find("ScrollFrame", function(f) return f.parent == top.parent end)
		assert.equal(ns.UI.FRIENDS_H - 20, hunterList.h)
		assert.equal("bounties", bounties.view)
		assert.is_true(bounties.shown)
		assert.is_nil(labelled("Leaderboard"))
		assert.is_falsy(bounties.on)
		assert.is_truthy(rowWith("1. Ann"))
		assert.is_true(cleanUp.shown and addBox.shown)

		bounties.scripts.OnClick(bounties)
		assert.equal("bounties", db.window.friendsView)
		assert.equal("bounties", ns.UI.friendsView())
		assert.is_nil(db.window.meView)
		assert.is_true(bounties.on)
		assert.is_falsy((rowWith("1. Ann")))
		assert.equal("3 claimed", rowWith("BOUNTY HUNTERS").right.text)
		assert.equal("\195\1512", rowWith("1. Zed").right.text)
		assert.equal("\195\1511", rowWith("2. Fel (you)").right.text)
		assert.is_truthy(rowWith("Pick a warlock to see the souls they took."))
		assert.is_falsy((rowWith("SOULS TAKEN")))
		assert.is_false(labelled("Browse dex").shown)
		assert.is_false(cleanUp.shown)
		assert.is_false(addBox.shown)
		assert.equal(ns.UI.FRIENDS_H, hunterList.h)
		assert.is_false(top.shown)

		local zed = rowWith("1. Zed")
		zed.scripts.OnClick(zed)
		assert.is_truthy(rowWith("2 bounties claimed"))
		assert.equal("click one for its story", rowWith("SOULS TAKEN").right.text)
		assert.equal(ns.UIFormat.dateText(86400 * 3), rowWith("Two").right.text)
		assert.is_truthy(rowWith("One"))
		local back = find("Button", function(f)
			local label = rawget(f, "label")
			return label and label.text == "\194\171 Zed"
		end)
		assert.is_true(back == nil or not back.shown)

		local two = rowWith("Two")
		two.scripts.OnClick(two)
		assert.is_falsy((rowWith("SOULS TAKEN")))
		assert.is_truthy(rowWith("CLAIMED BY"))
		assert.equal(ns.UIFormat.dateText(86400 * 3), rowWith("Zed").right.text)
		assert.is_truthy(rowWith("WAS WANTED BY"))
		assert.is_truthy(rowWith("Bob \194\183 " .. ns.UIFormat.dateText(100)))
		assert.is_true(top.shown)
		assert.equal("claimed", top.status.text)
		assert.same({ "TOPLEFT", 0, -20 }, info.point)
		assert.is_nil(find("Button", function(f)
			local left, right = rawget(f, "left"), rawget(f, "right")
			return f.shown and left and left.text == "" and right and right.text == "claimed"
		end))
		back = find("Button", function(f)
			local label = rawget(f, "label")
			return label and label.text == "\194\171 Zed"
		end)
		assert.is_true(back.shown)
		local reads, entries = 0, B.dexEntries
		B.dexEntries = function(...) reads = reads + 1 return entries(...) end
		ns.UI.refresh()
		B.dexEntries = entries
		assert.equal(1, reads)
		back.scripts.OnClick(back)
		assert.is_false(top.shown)
		assert.same({ "TOPLEFT", 0, 0 }, info.point)
		assert.is_truthy(rowWith("SOULS TAKEN"))
		assert.is_truthy(rowWith("Two"))

		local fel = rowWith("2. Fel (you)")
		fel.scripts.OnClick(fel)
		assert.is_truthy(rowWith("Three"))
		assert.is_falsy((rowWith("Two")))
		local crosses = 0
		fel.scripts.OnEnter(fel)
		for _, f in ipairs(created) do
			local label = rawget(f, "label")
			if label and label.text == "\195\151" and f.shown and f.parent == fel then
				crosses = crosses + 1
			end
		end
		assert.equal(0, crosses)

		ns.UI.selectTab("Me")
		assert.is_false(bounties.shown)
		assert.equal("all", ns.UI.meView())
		ns.UI.setMeView("bounties")
		assert.equal("all", db.window.meView)
		ns.UI.selectTab("Friends")
		assert.is_true(bounties.on)

		db.blackBook = B.normalise(nil)
		ns.UI.refresh()
		assert.equal("0 claimed", rowWith("BOUNTY HUNTERS").right.text)
		assert.is_truthy(rowWith("No bounty claimed yet. The first name crossed out could be yours."))
		assert.is_truthy(rowWith("A warlock appears here after taking the soul of a player in the Black Book."))
		assert.is_truthy(rowWith("Nothing to show until a bounty is claimed."))

		local all = labelled("All", true)
		all.scripts.OnClick(all)
		assert.equal("all", db.window.friendsView)
		assert.is_truthy(rowWith("1. Ann"))
		assert.is_true(labelled("Browse dex").shown)
		assert.is_true(cleanUp.shown and addBox.shown)
		assert.equal(ns.UI.FRIENDS_H - 20, hunterList.h)
	end)

	it("saves option switches as they are clicked", function()
		local db = loadDb()
		ns.Options.toggle()
		local check = find("CheckButton", function() return true end)
		check.checked = false
		check.scripts.OnClick(check)
		assert.is_false(db.settings.popup)
		assert.is_true(db.settings.sound)
	end)

	local function button(text)
		return find("Button", function(f) return f.label and f.label.text == text end)
	end

	local function shownSize(n)
		local minus
		local seen = 0
		for _, f in ipairs(created) do
			if f.kind == "Button" and f.label and f.label.text == "-" then
				seen = seen + 1
				if seen == n then
					minus = f
				end
			end
		end
		return minus and minus.point[2].text
	end

	local function nth(text, n)
		for _, f in ipairs(created) do
			if f.kind == "Button" and f.label and f.label.text == text then
				n = n - 1
				if n == 0 then
					return f
				end
			end
		end
	end

	it("scales the window within its limits and saves the scale", function()
		local db = loadDb()
		assert.equal(1, ns.UI.scale())
		assert.equal(1.2, ns.UI.setScale("120"))
		assert.equal(1.2, db.window.scale)
		ns.UI.toggle()
		assert.equal(1.2, _G.SoulDexFrame.scale)
		assert.equal(1.6, ns.UI.setScale(9))
		assert.equal(1.6, _G.SoulDexFrame.scale)
		assert.equal(1.6, ns.UI.setScale("big"))
		db.window.scale = "broken"
		assert.equal(1, ns.UI.scale())
	end)

	it("resets the window to the middle at normal size", function()
		local db = loadDb()
		db.window.point, db.window.x, db.window.y, db.window.scale = "TOPLEFT", 4000, -4000, 1.5
		ns.UI.toggle()
		ns.UI.resetWindow()
		assert.is_nil(db.window.point)
		assert.is_nil(db.window.scale)
		assert.equal(1, _G.SoulDexFrame.scale)
		assert.equal("Players", db.window.tab)
	end)

	it("keeps a dragged window's corner in place when its size changes", function()
		local db = loadDb()
		db.window.point, db.window.relPoint, db.window.x, db.window.y = "TOPLEFT", "BOTTOMLEFT", 100, 500
		ns.UI.toggle()
		ns.UI.setScale(1.25)
		assert.equal(80, db.window.x)
		assert.equal(400, db.window.y)
		assert.same({ "TOPLEFT", _G.UIParent, "BOTTOMLEFT", 80, 400 }, _G.SoulDexFrame.point)
		ns.UI.setScale(1)
		assert.equal(100, db.window.x)
		assert.equal(500, db.window.y)
	end)

	it("the options' - and + step the window size and stop at the limits", function()
		local db = loadDb()
		ns.Options.toggle()
		local minus, plus = nth("-", 1), nth("+", 1)
		plus.scripts.OnClick()
		assert.equal(1.1, db.window.scale)
		minus.scripts.OnClick()
		minus.scripts.OnClick()
		assert.equal(0.9, db.window.scale)
		for _ = 1, 10 do
			minus.scripts.OnClick()
		end
		assert.equal(ns.Settings.SCALE_MIN, db.window.scale)
		assert.is_true(minus.alpha < 1)
		assert.equal(1, plus.alpha)
	end)

	it("open options follow a size set from outside them", function()
		local db = loadDb()
		ns.Options.refresh()
		ns.Options.toggle()
		ns.UI.setScale(1.3)
		assert.equal("100%", shownSize(1))
		ns.Options.refresh()
		assert.equal("130%", shownSize(1))
		assert.equal(1.3, db.window.scale)
	end)

	it("Reset window puts the size back too", function()
		local db = loadDb()
		ns.Options.toggle()
		nth("+", 1).scripts.OnClick()
		assert.equal(1.1, db.window.scale)
		button("Reset window").scripts.OnClick()
		assert.is_nil(db.window.scale)
		assert.equal("100%", shownSize(1))
		assert.is_false(button("Reset").shown)
	end)

	it("a hovered row keeps its text: the hover fill is added to the row, not laid over it", function()
		loadDb()
		methods.SetBlendMode = function(self, mode) self.blend = mode end
		ns.UI.toggle()
		local row = find("Button", function(b) return rawget(b, "hover") ~= nil end)
		assert.is_truthy(row)
		assert.equal("ADD", row.hover.blend)
		methods.SetBlendMode = nil
	end)

	it("the options gear is the addon's own cog, tinted by the theme and brighter under the pointer", function()
		loadDb()
		local tints = {}
		methods.SetVertexColor = function(self, r, g, b) tints[self] = { r, g, b } end
		methods.SetTexture = function(self, path) self.texture = path end
		ns.UI.toggle()
		local cog = find("Button", function(b) return rawget(b, "icon") ~= nil end)
		local gear = cog.icon
		assert.equal("Interface\\AddOns\\SoulDex\\art\\gear.tga", gear.texture)
		assert.same({ ns.UIFormat.hexRGB("8a72b8") }, tints[gear])
		ns.UI.setTheme("fel")
		assert.same({ ns.UIFormat.hexRGB("76a050") }, tints[gear])
		_G.GameTooltip = stub("GameTooltip")
		cog.scripts.OnEnter(cog)
		assert.same({ ns.UIFormat.hexRGB("ffffff") }, tints[gear])
		cog.scripts.OnLeave(cog)
		assert.same({ ns.UIFormat.hexRGB("76a050") }, tints[gear])
		methods.SetVertexColor, methods.SetTexture = nil, nil
	end)

	it("the theme steps, is saved and repaints what is already drawn", function()
		local db = loadDb()
		local borders = {}
		methods.SetBackdropBorderColor = function(self, r, g, b) borders[self] = { r, g, b } end
		ns.Options.toggle()
		ns.UI.toggle()
		local frame = _G.SoulDexFrame
		local function shownTheme()
			return nth("<", 1).point[2].text
		end
		assert.equal("soulshard", db.settings.theme)
		assert.equal("Soul Shard", shownTheme())
		nth(">", 1).scripts.OnClick()
		assert.equal("fel", db.settings.theme)
		assert.equal("fel", ns.Themes.current)
		assert.equal("Fel", shownTheme())
		assert.same({ ns.UIFormat.hexRGB("4f8a2a") }, borders[frame])
		nth("<", 1).scripts.OnClick()
		nth("<", 1).scripts.OnClick()
		assert.equal("neon", db.settings.theme)
		assert.equal("Neon Mall", shownTheme())
		assert.same({ ns.UIFormat.hexRGB("b967ff") }, borders[frame])
		assert.equal("Interface\\AddOns\\SoulDex\\art\\neon\\rank1.tga", ns.Ranks.of(0).emblem)
		nth("<", 1).scripts.OnClick()
		assert.equal("ember", db.settings.theme)
		assert.same({ ns.UIFormat.hexRGB("9a3022") }, borders[frame])
		methods.SetBackdropBorderColor = nil
	end)

	it("paints the tabs from the theme's tab colours: Neon Mall's chosen tab is boxed like the rank chip", function()
		loadDb()
		local texts, fills, edges = {}, {}, {}
		methods.SetTextColor = function(self, r, g, b) texts[self] = { r, g, b } end
		methods.SetBackdropColor = function(self, r, g, b) fills[self] = { r, g, b } end
		methods.SetBackdropBorderColor = function(self, r, g, b) edges[self] = { r, g, b } end
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		local function tab(name)
			return find("Button", function(f) return rawget(f, "tab") == name end)
		end
		local mobs, me = tab("Mobs"), tab("Me")
		local hex = ns.UIFormat.hexRGB
		assert.same({ hex("ffffff") }, texts[mobs.label])
		assert.same({ hex("e8e0f0") }, texts[me.label])
		ns.UI.setTheme("neon")
		assert.same({ hex("01cdfe") }, texts[mobs.label])
		assert.same({ hex("06202a") }, fills[mobs])
		assert.same({ hex("01a0c8") }, edges[mobs])
		assert.same({ hex("ff71ce") }, texts[me.label])
		assert.same({ hex("26164a") }, fills[me])
		ns.Options.toggle()
		local function optionsTab(text)
			return find("Button", function(f)
				local label = rawget(f, "label")
				return rawget(f, "underline") and type(label) == "table" and label.text == text
			end)
		end
		local game, look = optionsTab("Game"), optionsTab("Look")
		assert.same({ hex("01cdfe") }, texts[game.label])
		assert.same({ hex("06202a") }, fills[game])
		assert.same({ hex("ff71ce") }, texts[look.label])
		methods.SetTextColor, methods.SetBackdropColor, methods.SetBackdropBorderColor = nil, nil, nil
	end)

	it("paints the chosen view button like the chosen tab in every theme", function()
		loadDb()
		local texts, fills, edges = {}, {}, {}
		methods.SetTextColor = function(self, r, g, b) texts[self] = { r, g, b } end
		methods.SetBackdropColor = function(self, r, g, b) fills[self] = { r, g, b } end
		methods.SetBackdropBorderColor = function(self, r, g, b) edges[self] = { r, g, b } end
		ns.UI.toggle()
		ns.UI.selectTab("Friends")
		local function viewButton(text)
			return find("Button", function(f)
				local label = rawget(f, "label")
				return rawget(f, "view") and label and label.text == text
			end)
		end
		local all, pvp = viewButton("All"), viewButton("PvP")
		local friends = find("Button", function(f) return rawget(f, "tab") == "Friends" end)
		local hex = ns.UIFormat.hexRGB
		assert.is_true(all.on)
		assert.same(fills[friends], fills[all])
		assert.same(edges[friends], edges[all])
		assert.same(texts[friends.label], texts[all.label])
		ns.UI.setTheme("neon")
		assert.same({ hex("06202a") }, fills[all])
		assert.same({ hex("01a0c8") }, edges[all])
		assert.same({ hex("01cdfe") }, texts[all.label])
		assert.same({ hex("26164a") }, fills[pvp])
		assert.same({ hex("ff71ce") }, texts[pvp.label])
		methods.SetTextColor, methods.SetBackdropColor, methods.SetBackdropBorderColor = nil, nil, nil
	end)

	it("draws in the saved theme from the start, and the default for an unknown one", function()
		local db = { settings = ns.Settings.normalise({ theme = "shadow" }), window = {} }
		ns.db = db
		ns.dex = ns.Dex.new(db)
		for _, fn in ipairs(ns.onLoaded) do
			fn(db)
		end
		assert.equal("shadow", ns.Themes.current)
		assert.equal("c18cff", ns.UIFormat.COLORS.ACCENT)
		db.settings.theme = "gone"
		for _, fn in ipairs(ns.onLoaded) do
			fn(db)
		end
		assert.equal("soulshard", ns.Themes.current)
	end)

	it("the popup size steps, resizes the popups and shows a sample", function()
		local db = loadDb()
		LoadAddonFile("src/Toast.lua", ns)
		db.settings.popup = false
		ns.Options.toggle()
		local before = #created
		local plus = nth("+", 2)
		plus.scripts.OnClick()
		assert.equal(1.1, db.settings.popupScale)
		assert.is_nil(db.window.scale)
		local soul = created[before + 1]
		assert.equal(1.1, soul.scale)
		assert.is_true(soul.shown)
		assert.is_truthy(soul.name.text:find("Hogger", 1, true))
		for _ = 1, 10 do
			plus.scripts.OnClick()
		end
		assert.equal(ns.Settings.SCALE_MAX, db.settings.popupScale)
		assert.equal(ns.Settings.SCALE_MAX, soul.scale)
		assert.is_true(plus.alpha < 1)
	end)

	it("an undragged window stays 60 above the middle at every size", function()
		loadDb()
		ns.UI.toggle()
		ns.UI.setScale(1.5)
		assert.same({ "CENTER", _G.UIParent, "CENTER", 0, 40 }, _G.SoulDexFrame.point)
	end)

	it("Reset puts both sizes back to 100% and shows only when one is changed", function()
		local db = loadDb()
		ns.Toast = { rescale = function() end, show = function() end }
		ns.Options.toggle()
		local reset = button("Reset")
		assert.is_false(reset.shown)
		nth("+", 1).scripts.OnClick()
		nth("-", 2).scripts.OnClick()
		assert.is_true(reset.shown)
		reset.scripts.OnClick()
		assert.equal(1, db.window.scale)
		assert.equal(1, db.settings.popupScale)
		assert.is_false(reset.shown)
	end)

	it("shows a sample popup without recording anything", function()
		local db = loadDb()
		local shown
		ns.Toast = { show = function(result, info) shown = { result, info } end }
		local souls = ns.dex:uniqueSouls()
		ns.Options.testPopup()
		assert.equal("Hogger", shown[2].name)
		assert.equal(souls + 1, shown[1].total)
		assert.equal(souls, ns.dex:uniqueSouls())
		assert.is_true(db.settings.sound)
	end)

	it("shows a sample bounty popup without recording anything", function()
		local db = loadDb()
		local shown, played = {}, {}
		local savedPlay = _G.PlaySound
		_G.PlaySound = function(kit) played[#played + 1] = kit end
		ns.Toast = { showBounty = function(card, emblem, rank) shown[#shown + 1] = { card, emblem, rank } end }
		ns.Capture = { bountySound = function(role) return role == "claimer" and 7 or 0 end }
		local souls = ns.dex:uniqueSouls()
		ns.Options.testBounty()
		local card = shown[1][1]
		assert.equal("claimer", card.role)
		assert.equal("Stabby", card.bounties[1].target)
		assert.equal("Morwen", card.bounties[1].poster)
		assert.equal(souls + 1, card.result.total)
		local index = ns.Ranks.of(ns.dex:score()).index
		assert.equal(ns.Ranks.emblem(index), shown[1][2])
		assert.equal(index, shown[1][3])
		assert.same({ 7 }, played)
		ns.Options.testBounty(true)
		assert.same({ 7 }, played)
		db.settings.sound = false
		ns.Options.testBounty()
		assert.same({ 7 }, played)
		assert.equal(3, #shown)
		assert.equal(souls, ns.dex:uniqueSouls())
		assert.same({}, db.blackBook and db.blackBook.list or {})
		ns.Options.toggle()
		button("Test bounty").scripts.OnClick(button("Test bounty"), "LeftButton")
		assert.equal(4, #shown)
		_G.PlaySound = savedPlay
	end)

	it("the sample popup can be shown as another rank", function()
		loadDb()
		local got
		ns.Toast = { show = function(_, _, _, _, emblem, rank, fresh) got = { emblem, rank, fresh } end }
		ns.Options.testPopup(true, 5)
		assert.equal(ns.Ranks.emblem(5), got[1])
		assert.equal(5, got[2])
		assert.is_true(got[3])
		ns.Options.testPopup(true)
		assert.equal(ns.Ranks.of(ns.dex:score()).index, got[2])
	end)

	it("the options open on Game and switch to Look", function()
		loadDb()
		ns.Options.toggle()
		local game, look = button("Game"), button("Look")
		assert.is_truthy(game) assert.is_truthy(look)
		assert.is_true(game.underline.shown) assert.is_false(look.underline.shown)
		assert.is_true(button("Reset window").shown) assert.is_false(button("Test popup").shown)
		look.scripts.OnClick()
		assert.is_true(look.underline.shown)
		assert.is_false(button("Reset window").shown) assert.is_true(button("Test popup").shown)
	end)

	it("the Arrival arrows step, save, wrap and play a silent sample", function()
		local db = loadDb()
		db.settings.arrival = "plain"
		local shows, sounds = 0, 0
		local playSound = _G.PlaySound
		_G.PlaySound = function() sounds = sounds + 1 end
		ns.Toast = { show = function() shows = shows + 1 end, rescale = function() end }
		ns.Options.toggle()
		ns.Options.stepArrival(1)
		assert.equal("capture", db.settings.arrival)
		assert.equal(1, shows)
		for _, expected in ipairs({ "reel", "trace", "vortex", "circle", "plain" }) do
			ns.Options.stepArrival(1)
			assert.equal(expected, db.settings.arrival)
		end
		assert.equal(0, sounds)
		_G.PlaySound = playSound
	end)

	it("Drifting motes saves and plays a silent sample", function()
		local db = loadDb()
		db.settings.motes = false
		local shows = 0
		ns.Toast = { show = function() shows = shows + 1 end, rescale = function() end }
		ns.Options.toggle()
		local check = find("CheckButton", function(f) return rawget(f, "label") and f.label.text == "Drifting motes" end)
		check.checked = true
		check.scripts.OnClick(check)
		assert.is_true(db.settings.motes)
		assert.equal(1, shows)
	end)

	it("tells an Initiate that arrivals grow with rank", function()
		loadDb()
		ns.Options.toggle()
		local text = "Grows with your rank."
		local hint = find("Frame", function(f) return rawget(f, "hint") and f.hint.text == text end)
		assert.equal(ns.Ranks.of(ns.dex:score()).index == 1, hint.shown)
	end)

	it("hides the arrival hint above Initiate and keeps its text clear of the help icon", function()
		loadDb()
		ns.Options.toggle()
		local text = "Grows with your rank."
		local hint = find("Frame", function(f) return rawget(f, "hint") and f.hint.text == text end)
		assert.is_true(hint.hint.w <= 188 - 18 - 4)
		ns.Ranks.of = function() return { index = 3 } end
		ns.Options.refresh()
		assert.is_false(hint.shown)
		ns.Ranks.of = function() return { index = 1 } end
		ns.Options.refresh()
		assert.is_true(hint.shown)
	end)

	it("registers a page with the game's Settings window when it has one", function()
		assert.is_false(ns.Options.register())
		local registered
		_G.Settings = {
			RegisterCanvasLayoutCategory = function(page, name) return { page = page, name = name } end,
			RegisterAddOnCategory = function(category) registered = category end,
		}
		loadDb()
		assert.is_true(ns.Options.register())
		assert.equal("SoulDex", registered.name)
		ns.Options.toggle()
		registered.page.scripts.OnShow()
		_G.Settings = { RegisterCanvasLayoutCategory = function() error("refused") end, RegisterAddOnCategory = error }
		assert.is_false(ns.Options.register())
		_G.Settings = nil
	end)

	it("the sample popup plays its sound, except as the Popup size row's preview", function()
		loadDb()
		local played = 0
		local savedPlay = _G.PlaySound
		_G.PlaySound = function() played = played + 1 end
		ns.Toast = { show = function() end, rescale = function() end }
		ns.Capture = { soundFor = function() return 1 end }
		ns.Options.testPopup()
		assert.equal(1, played)
		ns.Options.testPopup(true)
		assert.equal(1, played)
		ns.Options.toggle()
		button("Test popup").scripts.OnClick(button("Test popup"), "LeftButton")
		assert.equal(2, played)
		nth("+", 2).scripts.OnClick()
		assert.equal(2, played)
		_G.PlaySound = savedPlay
	end)

	it("the floating panel and the game's Settings page show the same sizes after a step", function()
		_G.Settings = {
			RegisterCanvasLayoutCategory = function(page, name) return { page = page, name = name } end,
			RegisterAddOnCategory = function() end,
		}
		local db = loadDb()
		ns.Toast = { show = function() end, rescale = function() end }
		ns.Options.toggle()
		local function sizes()
			return { shownSize(1), shownSize(2), shownSize(3), shownSize(4) }
		end
		assert.same({ "100%", "100%", "100%", "100%" }, sizes())
		nth("+", 1).scripts.OnClick()
		assert.equal(1.1, db.window.scale)
		assert.same({ "110%", "100%", "110%", "100%" }, sizes())
		nth("-", 4).scripts.OnClick()
		assert.equal(0.9, db.settings.popupScale)
		assert.same({ "110%", "90%", "110%", "90%" }, sizes())
		local resets = {}
		for _, f in ipairs(created) do
			if f.kind == "Button" and f.label and f.label.text == "Reset" then
				resets[#resets + 1] = f
			end
		end
		assert.equal(2, #resets)
		assert.is_true(resets[1].shown and resets[2].shown)
		resets[2].scripts.OnClick()
		assert.same({ "100%", "100%", "100%", "100%" }, sizes())
		assert.is_false(resets[1].shown or resets[2].shown)
		_G.Settings = nil
	end)

	it("sizes the popups and keeps them at the same place on screen", function()
		local db = loadDb()
		LoadAddonFile("src/Toast.lua", ns)
		local soul, rank = ns.Toast.offsets(1)
		assert.equal(-140, soul)
		assert.equal(-140 - 54 - 8, rank)
		soul, rank = ns.Toast.offsets(1.4)
		assert.equal(-100, soul)
		assert.equal(-100 - 54 - 8, rank)

		db.settings.popupScale = 1.4
		ns.Toast.rescale()
		local before = #created
		ns.Toast.prepare()
		local a, b = created[before + 1], created[before + 2]
		assert.equal(1.4, a.scale)
		assert.equal(1.4, b.scale)
		assert.equal(-100, a.offset)
		db.settings.popupScale = 0.8
		ns.Toast.rescale()
		assert.equal(0.8, a.scale)
		assert.equal(-175, a.offset)
	end)

	local function toolButton(prefix)
		return find("Button", function(f)
			local label = rawget(f, "label")
			return label ~= nil and type(label.text) == "string" and label.text:sub(1, #prefix) == prefix
		end)
	end

	local function shownRow(text)
		return find("Button", function(f)
			local left = rawget(f, "left")
			return f.shown and left ~= nil and type(left.text) == "string" and left.text:find(text, 1, true) ~= nil
		end)
	end

	local function chip(prefix)
		return find("Button", function(f)
			local label = rawget(f, "label")
			return rawget(f, "id") ~= nil and label ~= nil and type(label.text) == "string"
				and label.text:sub(1, #prefix) == prefix
		end)
	end

	local function chipsShown()
		local any = chip("Theirs")
		return any ~= nil and any.parent.shown == true
	end

	local function friendDex()
		local friend = ns.Dex.new({})
		friend:recordMob({ name = "Wolf" }, { time = 5, zone = "Durotar", group = "Kalimdor" })
		return friend
	end

	local function loadVex()
		loadDb()
		ns.dex:recordPlayer({ name = "Vex", realm = "R", level = 30, class = "MAGE", race = "Orc", guild = "Zeal" },
			{ time = 1100, myLevel = 20, zone = "Elwynn Forest", group = "Eastern Kingdoms", x = 1, y = 2 })
	end

	local function friendWithGuild()
		local friend = ns.Dex.new({})
		friend:recordPlayer({ name = "Kel", realm = "R", level = 30, class = "MAGE", race = "Orc", guild = "Zeal" },
			{ time = 5, myLevel = 20, zone = "Durotar", group = "Kalimdor", x = 1, y = 2 })
		return friend
	end

	it("the Group button switches the Players list to guilds; closing resets it", function()
		loadVex()
		ns.UI.toggle()
		ns.UI.selectTab("Players")
		local group = toolButton("Group:")
		assert.equal("Group: Class", group.label.text)
		assert.is_truthy(shownRow("All classes"))
		group.scripts.OnClick(group, "LeftButton")
		assert.equal("Group: Guild", group.label.text)
		assert.is_truthy(shownRow("All guilds"))
		assert.is_truthy(shownRow("Zeal"))
		assert.is_truthy(shownRow("No guild"))
		local frame = _G.SoulDexFrame
		frame:Hide(); frame.scripts.OnHide(frame)
		ns.UI.toggle()
		assert.equal("Group: Class", group.label.text)
	end)

	it("the Group button is only on your own Players tab, and hides during a search", function()
		loadDb()
		ns.UI.toggle()
		ns.UI.selectTab("Players")
		local group = toolButton("Group:")
		assert.is_true(group.shown)
		ns.UI.selectTab("Mobs");    assert.is_false(group.shown)
		ns.UI.selectTab("Players")
		ns.UI.setSearch("st");      assert.is_false(group.shown)
		ns.UI.setSearch("");        assert.is_true(group.shown)
		group.scripts.OnClick(group, "LeftButton")
		ns.UI.showDex(friendWithGuild(), "Morwen")
		ns.UI.selectTab("Players")
		assert.is_false(group.shown)
		assert.is_truthy(shownRow("All classes"))
		assert.is_nil(shownRow("All guilds"))
	end)

	it("the class and the guild selections are kept apart", function()
		loadVex()
		ns.UI.toggle()
		ns.UI.selectTab("Players")
		local group = toolButton("Group:")
		local mage = shownRow("Mage")
		mage.scripts.OnClick(mage, "LeftButton")
		assert.is_true(shownRow("Mage").sel.shown)
		group.scripts.OnClick(group, "LeftButton")
		assert.is_falsy(shownRow("Zeal").sel.shown)
		assert.is_true(shownRow("All guilds").sel.shown)
		local zeal = shownRow("Zeal")
		zeal.scripts.OnClick(zeal, "LeftButton")
		assert.is_true(shownRow("Zeal").sel.shown)
		assert.is_truthy(shownRow("Vex"))
		assert.is_nil(shownRow("Stab"))
		group.scripts.OnClick(group, "RightButton")
		assert.is_true(shownRow("Mage").sel.shown)
		group.scripts.OnClick(group, "LeftButton")
		assert.is_true(shownRow("Zeal").sel.shown)
	end)

	it("ending a search while grouped by Guild shows All guilds again", function()
		loadVex()
		ns.UI.toggle()
		ns.UI.selectTab("Players")
		local group = toolButton("Group:")
		group.scripts.OnClick(group, "LeftButton")
		ns.UI.setSearch("st")
		ns.UI.setSearch("")
		assert.is_truthy(shownRow("All guilds"))
		assert.is_true(shownRow("All guilds").sel.shown)
	end)

	it("is 380 x 300", function()
		loadDb()
		ns.UI.toggle()
		assert.equal(380, _G.SoulDexFrame.w)
		assert.equal(300, _G.SoulDexFrame.h)
	end)

	it("searches as the box is typed in; text that can't be read is no search", function()
		loadDb()
		ns.Capture = { plainString = function(v) return type(v) == "string" and v ~= "" end }
		ns.UI.toggle()
		local box = find("EditBox", function() return true end)
		box.GetText = function() return "ho" end
		box.scripts.OnTextChanged(box, true)
		assert.equal("ho", ns.UI.search())
		box.GetText = function() return 42 end
		box.scripts.OnTextChanged(box, true)
		assert.equal("", ns.UI.search())
	end)

	it("a search moves to Mobs from the Me tab; picking a tab ends it", function()
		loadDb()
		ns.UI.toggle()
		ns.UI.selectTab("Me")
		ns.UI.setSearch("ho")
		assert.equal("Mobs", ns.UI.currentTab())
		assert.equal("ho", ns.UI.search())
		ns.UI.selectTab("Players")
		assert.equal("", ns.UI.search())
	end)

	it("the Sort button steps and saves the choice per tab", function()
		local db = loadDb()
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		local sort = toolButton("Sort:")
		assert.equal("Sort: A\226\128\147Z", sort.label.text)
		sort.scripts.OnClick(sort, "LeftButton")
		assert.equal("count", db.window.sort.Mobs)
		assert.equal("Sort: Most claimed", sort.label.text)
		sort.scripts.OnClick(sort, "RightButton")
		assert.equal("name", db.window.sort.Mobs)
	end)

	it("a saved Newest sort reads A-Z while browsing a friend", function()
		local db = loadDb()
		db.window.sort = { Mobs = "recent" }
		ns.UI.showDex(friendDex(), "Morwen")
		ns.UI.selectTab("Mobs")
		assert.equal("Sort: A\226\128\147Z", toolButton("Sort:").label.text)
	end)

	it("the Show button opens a menu with counts, picks, steps back, and resets when the window closes", function()
		loadDb()
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		local show = toolButton("Show:")
		assert.equal("Show: All", show.label.text)
		show.scripts.OnClick(show, "LeftButton")
		local elites = find("Button", function(f) return f.value == "elite" end)
		assert.is_truthy(elites)
		assert.is_truthy(shownRow("Elites"))
		elites.scripts.OnClick(elites)
		assert.equal("Show: Elites", show.label.text)
		show.scripts.OnClick(show, "RightButton")
		assert.equal("Show: Rare elites", show.label.text)
		local frame = _G.SoulDexFrame
		frame:Hide()
		frame.scripts.OnHide(frame)
		ns.UI.toggle()
		assert.equal("Show: All", show.label.text)
	end)

	it("the compare filter resets when another friend's dex is shown", function()
		loadDb()
		ns.UI.showDex(friendDex(), "Morwen")
		ns.UI.setCompare(ns.dex)
		ns.UI.selectTab("Mobs")
		assert.is_true(chip("Theirs").on)
		local mine = chip("Only mine")
		mine.scripts.OnClick(mine)
		assert.is_true(mine.on)
		assert.is_false(chip("Theirs").on)
		ns.UI.showDex(friendDex(), "Ann")
		ns.UI.setCompare(ns.dex)
		assert.is_true(chip("Theirs").on)
		assert.is_false(chip("Only mine").on)
	end)

	it("browsing: four chips with counts replace the Show button; the lists follow the chosen one", function()
		loadDb()
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		local show = toolButton("Show:")
		assert.is_true(show.shown)
		assert.is_false(chipsShown())

		ns.UI.showDex(friendDex(), "Morwen")
		ns.UI.setCompare(ns.dex)
		assert.is_false(show.shown)
		assert.is_true(chipsShown())
		assert.equal("Theirs 1", chip("Theirs").label.text)
		assert.equal("Missing 1", chip("Missing").label.text)
		assert.equal("Only mine 1", chip("Only mine").label.text)
		assert.equal("Shared 0", chip("Shared").label.text)
		assert.is_truthy(shownRow("Wolf"))
		assert.is_nil(shownRow("Hogger"))
		assert.is_truthy(shownRow("Durotar"))

		local mine = chip("Only mine")
		mine.scripts.OnClick(mine)
		assert.is_truthy(shownRow("Hogger"))
		assert.is_nil(shownRow("Wolf"))
		assert.is_truthy(shownRow("Elwynn Forest"))
		assert.is_nil(shownRow("Durotar"))

		local shared = chip("Shared")
		shared.scripts.OnClick(shared)
		assert.is_truthy(shownRow("You share no souls here yet."))
		assert.is_true(chipsShown())

		ns.UI.setFilter("junk")
		assert.is_true(chip("Theirs").on)
		ns.UI.selectTab("Me")
		assert.is_false(chipsShown())
		ns.UI.showDex(nil, nil)
		ns.UI.selectTab("Mobs")
		assert.is_false(chipsShown())
		assert.is_true(show.shown)
	end)

	it("widens the left list to the saved split; Reset window restores it", function()
		local db = loadDb()
		db.window.split = 180
		ns.UI.toggle()
		local left = find("ScrollFrame", function() return true end)
		assert.equal(180, left.w)
		ns.UI.resetWindow()
		assert.is_nil(db.window.split)
		assert.equal(124, left.w)
	end)

	it("drags the column split and saves it when let go", function()
		local db = loadDb()
		ns.UI.toggle()
		local frame = _G.SoulDexFrame
		frame.GetEffectiveScale = function() return 2 end
		local handle
		for _, f in ipairs(created) do
			if f.kind == "Button" and f.scripts.OnMouseDown then
				handle = f
			end
		end
		local x = 500
		_G.GetCursorPosition = function() return x, 300 end
		handle.scripts.OnMouseDown(handle)
		x = 540
		handle.scripts.OnUpdate(handle)
		assert.equal(144, find("ScrollFrame", function() return true end).w)
		assert.is_nil(db.window.split)
		handle.scripts.OnMouseUp(handle)
		assert.equal(144, db.window.split)
		assert.is_nil(handle.scripts.OnUpdate)
	end)

	it("opens a search result's card and keeps it only while that search lasts", function()
		loadDb()
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		local cards = 0
		local playerCard = ns.UIFormat.playerCard
		ns.UIFormat.playerCard = function(...)
			cards = cards + 1
			return playerCard(...)
		end
		ns.UI.setSearch("sta")
		local row = find("Button", function(f)
			return f.shown and type(f.value) == "table" and f.value.kind == "player"
		end)
		row.scripts.OnClick(row)
		assert.equal(1, cards)
		ns.UI.refresh()
		assert.equal(2, cards)
		ns.UI.setSearch("")
		ns.UI.refresh()
		assert.equal(2, cards)
	end)

	it("shows the compare chips while browsing, but not during a search or with nothing to compare with", function()
		loadDb()
		ns.UI.showDex(friendDex(), "Morwen")
		ns.UI.selectTab("Mobs")
		assert.is_false(chipsShown())
		ns.UI.setCompare(ns.dex)
		assert.is_true(chipsShown())
		ns.UI.setSearch("wo")
		assert.is_false(chipsShown())
		assert.is_truthy(shownRow("Wolf"))
	end)

	it("folds a continent from its header and saves it", function()
		local db = loadDb()
		ns.dex:recordMob({ name = "Kolkar", classification = "normal" },
			{ time = 1000, zone = "The Barrens", group = "Kalimdor" })
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		assert.is_truthy(shownRow("Elwynn Forest"))
		local header = find("Button", function(f)
			return type(f.value) == "table" and f.value.fold == "Eastern Kingdoms"
		end)
		header.scripts.OnClick(header)
		assert.is_nil(shownRow("Elwynn Forest"))
		assert.is_truthy(shownRow("+ EASTERN KINGDOMS"))
		assert.is_truthy(shownRow("The Barrens"))
		assert.is_true(db.window.folds["Eastern Kingdoms"])
		header.scripts.OnClick(header)
		assert.is_truthy(shownRow("Elwynn Forest"))
		assert.is_nil(db.window.folds["Eastern Kingdoms"])
	end)

	it("All zones lists everything, then closes all, opens all, and gives back your folds", function()
		local db = loadDb()
		ns.dex:recordMob({ name = "Kolkar", classification = "normal" },
			{ time = 1000, zone = "The Barrens", group = "Kalimdor" })
		db.window.folds = { Kalimdor = true }
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		local zone = find("Button", function(f) return f.value == "Elwynn Forest" end)
		zone.scripts.OnClick(zone)
		local all = find("Button", function(f) return f.value == ns.Browse.ALL end)
		all.scripts.OnClick(all)
		assert.is_truthy(shownRow("Elwynn Forest"))
		assert.is_nil(shownRow("The Barrens"))
		assert.is_truthy(shownRow("Kolkar"))
		all.scripts.OnClick(all)
		assert.is_nil(shownRow("Elwynn Forest"))
		assert.is_nil(shownRow("The Barrens"))
		all.scripts.OnClick(all)
		assert.is_truthy(shownRow("Elwynn Forest"))
		assert.is_truthy(shownRow("The Barrens"))
		all.scripts.OnClick(all)
		assert.is_truthy(shownRow("Elwynn Forest"))
		assert.is_nil(shownRow("The Barrens"))
		assert.same({ Kalimdor = true }, db.window.folds)
	end)

	it("a header click during Close all keeps the rest closed", function()
		local db = loadDb()
		ns.dex:recordMob({ name = "Kolkar", classification = "normal" },
			{ time = 1000, zone = "The Barrens", group = "Kalimdor" })
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		local all = find("Button", function(f) return f.value == ns.Browse.ALL end)
		all.scripts.OnClick(all)
		local header = find("Button", function(f)
			return type(f.value) == "table" and f.value.fold == "Kalimdor"
		end)
		header.scripts.OnClick(header)
		assert.is_truthy(shownRow("The Barrens"))
		assert.is_nil(shownRow("Elwynn Forest"))
		assert.same({ ["Eastern Kingdoms"] = true }, db.window.folds)
	end)

	it("says so when the Show choice leaves nothing", function()
		loadDb()
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		local show = toolButton("Show:")
		show.scripts.OnClick(show, "RightButton")
		assert.is_nil(shownRow("Nothing here matches."))
		show.scripts.OnClick(show, "RightButton")
		assert.is_truthy(shownRow("Nothing here matches."))
	end)

	it("draws the All selection on a dex that has become empty", function()
		local db = loadDb()
		db.window.tab = "Mobs"
		for _, fn in ipairs(ns.onLoaded) do
			fn(db)
		end
		ns.UI.toggle()
		assert.is_truthy(find("Button", function(f) return f.value == ns.Browse.ALL end))
		ns.dex = ns.Dex.new({})
		ns.UI.refresh()
		assert.equal("Mobs", ns.UI.currentTab())
	end)

	local function searchBoxOf()
		return find("EditBox", function() return true end)
	end

	local function splitGrip()
		local handle
		for _, f in ipairs(created) do
			if f.kind == "Button" and f.scripts.OnMouseDown then
				handle = f
			end
		end
		return handle
	end

	local function counting(name, onCall)
		local calls = { n = 0 }
		local original = ns.UIFormat[name]
		ns.UIFormat[name] = function(...)
			calls.n = calls.n + 1
			if onCall then
				onCall(...)
			end
			return original(...)
		end
		return calls
	end

	local function mobsTab(db)
		db.window.tab = "Mobs"
		for _, fn in ipairs(ns.onLoaded) do
			fn(db)
		end
	end

	it("a fresh copy of the same friend's dex keeps the search and the Show choice", function()
		loadDb()
		ns.UI.showDex(friendDex(), "Morwen")
		ns.UI.selectTab("Mobs")
		ns.UI.setSearch("wo")
		ns.UI.showDex(friendDex(), "Morwen")
		assert.equal("wo", ns.UI.search())
		assert.is_truthy(shownRow("Wolf"))
		ns.UI.setSearch("")
		ns.UI.setCompare(ns.dex)
		ns.UI.setFilter("missing")
		assert.is_true(chip("Missing").on)
		ns.UI.showDex(friendDex(), "Morwen")
		assert.is_true(chip("Missing").on)
		ns.UI.setSearch("wo")
		ns.UI.showDex(friendDex(), "Ann")
		ns.UI.setCompare(ns.dex)
		assert.equal("", ns.UI.search())
		assert.is_true(chip("Theirs").on)
	end)

	it("a fresh copy of the same friend's dex keeps an open card that is still valid", function()
		loadDb()
		local cards = counting("mobCard")
		ns.UI.showDex(friendDex(), "Morwen")
		ns.UI.selectTab("Mobs")
		ns.UI.openDetail("Wolf")
		assert.equal(1, cards.n)
		ns.UI.showDex(friendDex(), "Morwen")
		assert.equal(2, cards.n)
		ns.UI.showDex(ns.Dex.new({}), "Morwen")
		ns.UI.refresh()
		assert.equal(2, cards.n)
	end)

	it("a card from the All row or a search result shows the soul's total over every zone", function()
		loadDb()
		for t = 2000, 2001 do
			ns.dex:recordMob({ name = "Hogger", classification = "elite" },
				{ time = t, zone = "Westfall", group = "Eastern Kingdoms" })
		end
		local shown
		counting("mobCard", function(d) shown = d end)
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		ns.UI.openDetail("Hogger")
		assert.equal(3, shown.count)
		assert.equal("Westfall +1", shown.place)
		shown = nil
		ns.UI.setSearch("hog")
		local row = find("Button", function(f)
			return f.shown and type(f.value) == "table" and f.value.kind == "mob"
		end)
		row.scripts.OnClick(row)
		assert.equal(3, shown.count)
		ns.UI.setSearch("")
		local zone = find("Button", function(f) return f.shown and f.value == "Westfall" end)
		zone.scripts.OnClick(zone)
		ns.UI.openDetail("Hogger")
		assert.equal(2, shown.count)
	end)

	it("All zones counts the rows it lists: raid souls are not mobs there", function()
		loadDb()
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		local all = find("Button", function(f) return f.shown and f.value == ns.Browse.ALL end)
		assert.equal("1", all.right.text)
	end)

	it("clicks elsewhere in the window take the keyboard from the search box", function()
		mobsTab(loadDb())
		ns.UI.toggle()
		local box = searchBoxOf()
		local cleared = 0
		box.ClearFocus = function() cleared = cleared + 1 end
		ns.UI.setSearch("ho")
		cleared = 0
		local row = find("Button", function(f)
			return f.shown and type(f.value) == "table" and f.value.kind == "mob"
		end)
		row.scripts.OnClick(row)
		assert.equal(1, cleared)
		ns.UI.setSearch("")
		cleared = 0
		local sort, show = toolButton("Sort:"), toolButton("Show:")
		sort.scripts.OnClick(sort, "LeftButton")
		assert.equal(1, cleared)
		show.scripts.OnClick(show, "LeftButton")
		assert.equal(2, cleared)
		local handle = splitGrip()
		_G.GetCursorPosition = function() return 500, 300 end
		_G.SoulDexFrame.GetEffectiveScale = function() return 1 end
		handle.scripts.OnMouseDown(handle)
		assert.equal(3, cleared)
		handle.scripts.OnMouseUp(handle)
	end)

	it("dragging the split moves the lists without redrawing them; letting go redraws once", function()
		local db = loadDb()
		ns.UI.toggle()
		local frame = _G.SoulDexFrame
		frame.GetEffectiveScale = function() return 1 end
		local handle = splitGrip()
		local draws = counting("keepScroll")
		local x = 500
		_G.GetCursorPosition = function() return x, 300 end
		handle.scripts.OnMouseDown(handle)
		for step = 1, 5 do
			x = 500 + step * 4
			handle.scripts.OnUpdate(handle)
		end
		assert.equal(0, draws.n)
		assert.equal(144, find("ScrollFrame", function() return true end).w)
		assert.same({ "BOTTOMLEFT", 144 + 2 - 3, 0 }, handle.point)
		handle.scripts.OnMouseUp(handle)
		assert.equal(1, draws.n)
		assert.equal(144, db.window.split)
		handle.scripts.OnMouseDown(handle)
		x = 524
		handle.scripts.OnUpdate(handle)
		frame:Hide()
		handle.scripts.OnHide(handle)
		assert.equal(1, draws.n)
		assert.equal(148, db.window.split)
	end)

	it("a search builds no zone rows it would only throw away", function()
		loadDb()
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		local built = counting("mobRows")
		ns.UI.setSearch("ho")
		assert.equal(0, built.n)
		assert.is_truthy(shownRow("Hogger"))
		ns.UI.setSearch("")
		assert.equal(1, built.n)
	end)

	it("a dex of only unknown souls says nothing matches instead of a blank list", function()
		local db = loadDb()
		ns.dex = ns.Dex.new({})
		ns.dex:recordUnknown({ time = 5, zone = "Elwynn Forest", group = "Eastern Kingdoms" })
		mobsTab(db)
		ns.UI.toggle()
		assert.is_truthy(shownRow("Nothing here matches."))
	end)

	it("an empty friend's dex still offers the chips, and Only mine lists yours", function()
		loadDb()
		ns.UI.showDex(ns.Dex.new({}), "Morwen")
		ns.UI.setCompare(ns.dex)
		ns.UI.selectTab("Mobs")
		assert.is_truthy(shownRow("Nothing claimed here yet."))
		assert.is_true(chipsShown())
		assert.equal("Theirs 0", chip("Theirs").label.text)
		ns.UI.setFilter("mine")
		assert.is_truthy(shownRow("Hogger"))
		ns.UI.selectTab("Players")
		assert.is_truthy(shownRow("Stab"))
		ns.UI.setFilter("all")
		assert.is_truthy(shownRow("Nothing claimed here yet."))
	end)

	it("labels the Show button as kind show", function()
		loadDb()
		local kinds = {}
		counting("toolLabel", function(kind) kinds[kind] = true end)
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		assert.is_true(kinds.show)
		assert.is_nil(kinds.filter)
	end)

	it("stepping Show closes the card; stepping Sort keeps it", function()
		loadDb()
		local cards = counting("mobCard")
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		ns.UI.openDetail("Hogger")
		assert.equal(1, cards.n)
		local sort, show = toolButton("Sort:"), toolButton("Show:")
		sort.scripts.OnClick(sort, "LeftButton")
		assert.equal(2, cards.n)
		show.scripts.OnClick(show, "RightButton")
		ns.UI.refresh()
		assert.equal(2, cards.n)
	end)

	it("stepping the Group button closes an open player card", function()
		loadDb()
		local cards = counting("playerCard")
		ns.UI.toggle()
		ns.UI.selectTab("Players")
		ns.UI.openDetail("Stab-R")
		assert.equal(1, cards.n)
		local group = toolButton("Group:")
		group.scripts.OnClick(group, "LeftButton")
		ns.UI.refresh()
		assert.equal(1, cards.n)
	end)

	it("typing a search keeps the left list's scroll; a search that moves tab resets it", function()
		mobsTab(loadDb())
		for i = 1, 20 do
			local ctx = { time = 1000, zone = string.format("Zone %02d", i), group = "Kalimdor" }
			ns.dex:recordMob({ name = "Mob " .. i }, ctx)
		end
		ns.UI.toggle()
		local scrolls = {}
		for _, f in ipairs(created) do
			if f.kind == "ScrollFrame" then
				scrolls[#scrolls + 1] = f
			end
		end
		local left, right = scrolls[1], scrolls[2]
		left.scripts.OnMouseWheel(left, -3)
		local leftScroll = left.vscroll
		assert.is_true(leftScroll > 0)
		ns.UI.setSearch("mo")
		assert.equal(leftScroll, left.vscroll)
		assert.equal(0, right.vscroll)
		ns.UI.setSearch("mob")
		assert.equal(leftScroll, left.vscroll)
		ns.UI.selectTab("Me")
		ns.UI.setSearch("mo")
		assert.equal("Mobs", ns.UI.currentTab())
		assert.equal(0, left.vscroll)
	end)

	it("a search result's card survives a new catch while the same search lasts", function()
		loadDb()
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		local cards = counting("mobCard")
		ns.UI.setSearch("hog")
		local row = find("Button", function(f)
			return f.shown and type(f.value) == "table" and f.value.kind == "mob"
		end)
		row.scripts.OnClick(row)
		assert.equal(1, cards.n)
		ns.dex:recordMob({ name = "Hogger", classification = "elite" },
			{ time = 2000, zone = "Elwynn Forest", group = "Eastern Kingdoms" })
		ns.onCatch[1]({}, {})
		assert.equal(2, cards.n)
		assert.equal("hog", ns.UI.search())
	end)
end)
