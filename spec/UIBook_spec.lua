describe("UIBook", function()
	local STUBBED = {
		"CreateFrame", "UIParent", "UISpecialFrames", "GameFontNormal", "GameFontHighlightSmall",
		"RAID_CLASS_COLORS", "LOCALIZED_CLASS_NAMES_MALE", "SoulDexFrame", "date", "time", "GameTooltip",
	}
	local T = 1800000000
	local saved, created, ns, calls, db, targetNow

	local Stub = {}
	local methods = {
		Show = function(self) self.shown = true end,
		Hide = function(self) self.shown = false end,
		IsShown = function(self) return self.shown end,
		SetScript = function(self, name, fn) self.scripts[name] = fn end,
		SetText = function(self, text) self.text = text end,
		GetText = function(self) return self.text end,
		SetFocus = function(self) self.focused = true end,
		ClearFocus = function(self) self.focused = false end,
		HasFocus = function(self) return self.focused == true end,
		SetSize = function(self, w, h) self.w, self.h = w, h end,
		SetWidth = function(self, w) self.w = w end,
		SetHeight = function(self, h) self.h = h end,
		SetPoint = function(self, ...) self.point = { ... } end,
		GetStringWidth = function() return 30 end,
		GetStringHeight = function() return 24 end,
		GetFrameLevel = function() return 1 end,
		GetPoint = function() return "TOPLEFT", nil, "BOTTOMLEFT", 100, 500 end,
	}
	Stub.__index = function(_, key)
		return methods[key] or function() end
	end
	local function stub(kind)
		local s = setmetatable({ kind = kind, shown = true, scripts = {} }, Stub)
		s.CreateTexture = function() return stub("Texture") end
		s.CreateFontString = function()
			local text = stub("FontString")
			created[#created + 1] = text
			return text
		end
		return s
	end

	local function find(kind, pred)
		for _, f in ipairs(created) do
			if f.kind == kind and pred(f) then
				return f
			end
		end
		return nil
	end

	local function button(text)
		return find("Button", function(f)
			local label = rawget(f, "label")
			return label and label.text == text
		end)
	end

	local function row(text, nth)
		local seen = 0
		return find("Button", function(f)
			local left = rawget(f, "left")
			if f.shown and left and left.text == text then
				seen = seen + 1
				return seen == (nth or 1)
			end
			return false
		end)
	end

	before_each(function()
		saved = {}
		for _, name in ipairs(STUBBED) do
			saved[name] = _G[name]
		end
		created, calls, targetNow = {}, {}, "Targeted"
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
		_G.LOCALIZED_CLASS_NAMES_MALE = { ROGUE = "Rogue" }
		_G.date = os.date
		_G.time = function() return T end

		ns = { RaidData = {}, Print = function() end }
		for _, file in ipairs({
			"Themes", "ToastFx", "Settings", "Raids", "Points", "Rarity", "Ranks", "Flavour", "Dex", "Milestones", "View",
			"Browse", "Friends", "BlackBook", "UIFormat", "BookView", "UIList", "UI", "UIBook", "UIDetail",
		}) do
			LoadAddonFile("src/" .. file .. ".lua", ns)
		end
		ns.Capture = { plainString = function(v) return type(v) == "string" and v ~= "" end }
		ns.BookNet = {
			me = function() return "Fel" end,
			post = function(name, reason, details)
				calls[#calls + 1] = { "post", name, reason, details }
				return (ns.BlackBook.post(db.blackBook, "Fel", name, T, reason, details))
			end,
			targetInfo = function()
				return targetNow and { name = targetNow, class = "ROGUE" } or nil
			end,
			postTarget = function(reason)
				calls[#calls + 1] = { "target", reason }
				return targetNow and (ns.BlackBook.post(db.blackBook, "Fel", targetNow, T, reason, { class = "ROGUE" })) or nil
			end,
			withdraw = function(key)
				calls[#calls + 1] = { "withdraw", key }
				return ns.BlackBook.withdraw(db.blackBook, "Fel", key)
			end,
			setReason = function(key, text)
				calls[#calls + 1] = { "reason", key, text }
				return ns.BlackBook.setReason(db.blackBook, "Fel", key, text)
			end,
			suggestions = function()
				return ns.BlackBook.merge({
					{ name = "Gank", class = "ROGUE", reason = "killed you \195\1512", when = 5, source = "fights" },
					{ name = "Spyed", reason = "Spy: Kill on Sight", when = 1, source = "spy" },
				}, db.blackBook, "Fel")
			end,
		}
		db = { settings = ns.Settings.normalise(nil), window = { tab = "Friends" }, blackBook = ns.BlackBook.normalise(nil) }
		ns.db = db
		ns.dex = ns.Dex.new(db)
		for _, fn in ipairs(ns.onLoaded) do
			fn(db)
		end
	end)

	after_each(function()
		for _, name in ipairs(STUBBED) do
			_G[name] = saved[name]
		end
	end)

	local function openBook()
		ns.UI.toggle()
		local mode = button("Black Book")
		mode.scripts.OnClick(mode)
		return mode
	end

	local function click(f)
		f.scripts.OnClick(f)
	end

	local function bookButton(id)
		return find("Button", function(f) return rawget(f, "bookView") == id end)
	end

	local function day(t)
		return ns.UIFormat.dateText(t)
	end

	local function inList(list, text)
		for _, r in ipairs(list.rows) do
			if r.shown and r.left.text == text then
				return r
			end
		end
		return nil
	end

	local function topRight()
		local top = find("Button", function(f)
			local left, right = rawget(f, "left"), rawget(f, "right")
			return f.shown and left and left.text == "" and right and right.text ~= ""
		end)
		return top and top.right.text
	end

	it("the Black Book is its own tab after Friends, and Friends always shows the leaderboard", function()
		assert.same({ "Me", "Mobs", "Players", "Raids", "Milestones", "Friends", "Black Book" }, ns.UI.TABS)
		ns.UI.toggle()
		assert.is_nil(button("Leaderboard"))
		local all = find("Button", function(f) return rawget(f, "view") == "all" end)
		assert.is_true(all.shown)
		assert.is_falsy(row("WANTED"))
		local tab = button("Black Book")
		click(tab)
		assert.equal("Black Book", tab.tab)
		assert.equal("Black Book", db.window.tab)
		assert.equal("Black Book", ns.UI.currentTab())
		assert.is_truthy(row("WANTED"))
		assert.is_false(all.shown)
		ns.UI.selectTab("Friends")
		assert.is_true(all.shown)
		assert.is_false(bookButton("wanted").shown)
	end)

	it("the title names the Black Book while it shows", function()
		local function titled(text)
			return find("FontString", function(f) return f.text == text end) ~= nil
		end
		openBook()
		assert.is_true(titled("SoulDex \194\183 Black Book"))
		ns.UI.selectTab("Friends")
		assert.is_false(titled("SoulDex \194\183 Black Book"))
		assert.is_true(titled("SoulDex \194\183 Friends"))
	end)

	it("a window saved on the Friends tab's old Black Book mode opens on the Black Book tab", function()
		db.window = { tab = "Friends", friendsMode = "book" }
		for _, fn in ipairs(ns.onLoaded) do
			fn(db)
		end
		assert.equal("Black Book", db.window.tab)
		assert.is_nil(db.window.friendsMode)
		ns.UI.toggle()
		assert.equal("Black Book", ns.UI.currentTab())
		assert.is_truthy(row("WANTED"))
	end)

	it("a window saved on the Friends leaderboard stays there and drops the old mode", function()
		db.window = { tab = "Friends", friendsMode = "board" }
		for _, fn in ipairs(ns.onLoaded) do
			fn(db)
		end
		assert.equal("Friends", db.window.tab)
		assert.is_nil(db.window.friendsMode)
	end)

	it("the tabs fit between the window's left edge and the resize grip", function()
		local width = methods.GetStringWidth
		methods.GetStringWidth = function(self) return #(self.text or "") * 6 end
		ns.UI.toggle()
		methods.GetStringWidth = width
		local total = 0
		for _, name in ipairs(ns.UI.TABS) do
			local tab = find("Button", function(f) return rawget(f, "tab") == name end)
			total = total + tab.w + 2
		end
		assert.is_true(total - 2 <= 380 - 7 - 24)
	end)

	it("the Black Book's toolbar has Wanted and My claims where the view buttons were; the choice is saved", function()
		local B = ns.BlackBook
		openBook()
		local wanted, mine = bookButton("wanted"), bookButton("mine")
		assert.is_true(wanted.shown and mine.shown)
		assert.equal("Wanted", wanted.label.text)
		assert.equal("My claims", mine.label.text)
		assert.is_true(wanted.on)
		assert.is_false(mine.on)
		assert.is_true(wanted.w + 3 + mine.w <= 4 * 48 + 3 * 3)
		B.post(db.blackBook, "Fel", "Stabby", T - 50)
		B.claim(db.blackBook, "Stabby", "Zed", T - 10)
		ns.UI.refresh()
		assert.equal("My claims \194\183 1", mine.label.text)
		click(mine)
		assert.equal("mine", db.window.bookView)
		assert.is_true(mine.on)
		assert.is_false(wanted.on)
		assert.is_truthy(row("BOUNTIES YOU POSTED"))
		click(wanted)
		assert.is_nil(db.window.bookView)
		assert.is_true(wanted.on)
		assert.is_truthy(row("WANTED"))
		ns.UI.selectTab("Friends")
		assert.is_false(wanted.shown)
		assert.is_false(mine.shown)
		click(button("Black Book"))
		click(mine)
		ns.UI.selectTab("Mobs")
		assert.is_false(wanted.shown or mine.shown)
		ns.UI.selectTab("Black Book")
		assert.is_true(mine.on)
	end)

	it("an empty book: WANTED, its note, the limits, and the add panel with the suggestions", function()
		openBook()
		local parts = ns.UIBook.parts
		assert.equal("0 players", row("WANTED").right.text)
		assert.is_truthy(row("No names in the Black Book yet. Someone out there has it coming."))
		assert.equal("0 of 15", row("Posted by you").right.text)
		assert.equal("0 of " .. ns.BlackBook.MAX_AUTO, row("Added automatically").right.text)
		assert.is_true(parts.add.shown)
		assert.is_false(parts.info.frame.shown)
		assert.is_truthy(row("ADD A BOUNTY"))
		assert.equal("Name or target", parts.name.hint.text)
		assert.equal("Reason (optional)", parts.reason.hint.text)
		assert.is_truthy(row("Whoever takes their soul with a Soul Shard claims the bounty."))
		assert.equal("click twice to post", row("SUGGESTIONS").right.text)
		assert.equal("killed you \195\1512", row("Gank").right.text)
		assert.is_true(parts.footer.frame.shown)
		assert.is_truthy(row("Everyone's claims are ranked on Leaderboard \226\128\186 Bounties."))
		assert.is_false(button("Withdraw").shown)
		assert.is_false(button("Edit reason").shown)
		assert.is_false(parts.back.shown)
		assert.is_false(parts.edit.shown)
		assert.is_nil(button("Post target"))
		assert.is_falsy(row("Open bounties"))
		assert.is_falsy(row("LATEST CLAIMS"))
		assert.is_nil(parts.close)
	end)

	it("the Wanted list has no trophies, and a selected player is all the right side shows", function()
		local B = ns.BlackBook
		B.post(db.blackBook, "Fel", "Stabby", T - 50, "camped the boat")
		B.post(db.blackBook, "Bob", "Camper", T - 10)
		B.post(db.blackBook, "Bob", "Rat", T - 90)
		B.claim(db.blackBook, "Rat", "Zed", T - 20)
		openBook()
		local parts = ns.UIBook.parts
		assert.equal("2 players", row("WANTED").right.text)
		assert.equal("1 of 15", row("Posted by you").right.text)
		assert.equal("Bob", row("Camper").right.text)
		assert.equal("yours", row("Stabby").right.text)
		assert.is_falsy(row("CLAIMED"))
		assert.is_falsy(row("Rat"))

		click(row("Stabby"))
		assert.equal("Stabby", ns.UIBook.selected())
		assert.is_false(parts.add.shown)
		assert.is_true(parts.info.frame.shown)
		assert.is_false(parts.footer.frame.shown)
		assert.is_true(parts.back.shown)
		assert.equal("\194\171 Back", parts.back.label.text)
		assert.is_truthy(row("WANTED BY"))
		assert.is_truthy(row("You \194\183 " .. day(T - 50)))
		assert.is_truthy(row("camped the boat"))
		assert.is_true(parts.top.shown)
		assert.equal("open", parts.top.status.text)
		assert.is_nil(topRight())
		assert.is_true(button("Withdraw").shown)
		assert.is_true(button("Edit reason").shown)

		click(parts.back)
		assert.is_nil(ns.UIBook.selected())
		assert.is_true(parts.add.shown)
		assert.is_false(parts.back.shown)
		assert.is_false(button("Withdraw").shown)

		click(row("Camper"))
		assert.is_false(button("Withdraw").shown)
		assert.is_false(button("Edit reason").shown)
		click(row("Camper"))
		assert.is_nil(ns.UIBook.selected())
		assert.is_true(parts.add.shown)
	end)

	it("Withdraw takes your bounty away; a name with no open bounty left is no longer selected", function()
		local B = ns.BlackBook
		local mine = B.post(db.blackBook, "Fel", "Stabby", T - 50, "camped the boat")
		openBook()
		click(row("Stabby"))
		click(button("Withdraw"))
		assert.same({ { "withdraw", B.key("Fel", mine.id) } }, calls)
		assert.is_nil(db.blackBook.list[B.key("Fel", mine.id)])
		assert.is_nil(ns.UIBook.selected())
		assert.is_true(ns.UIBook.parts.add.shown)

		B.post(db.blackBook, "Bob", "Camper", T - 10)
		ns.UI.refresh()
		click(row("Camper"))
		B.claim(db.blackBook, "Camper", "Zed", T - 5)
		ns.UI.refresh()
		assert.is_nil(ns.UIBook.selected())
		assert.is_false(ns.UIBook.parts.back.shown)
	end)

	it("Edit reason swaps the buttons for a box holding the reason; Enter or Save stores it", function()
		local B = ns.BlackBook
		local mine = B.post(db.blackBook, "Fel", "Stabby", T - 50, "camped the boat")
		openBook()
		local parts = ns.UIBook.parts
		parts.reason:SetText("typed")
		click(row("Stabby"))
		local edit, withdraw = button("Edit reason"), button("Withdraw")
		assert.is_false(parts.edit.shown)
		assert.is_false(parts.save.shown)
		click(edit)
		assert.is_true(parts.edit.shown)
		assert.is_true(parts.save.shown)
		assert.is_false(edit.shown)
		assert.is_false(withdraw.shown)
		assert.equal("camped the boat", parts.edit.text)
		assert.is_true(parts.edit.focused)
		parts.edit:SetText("ganked me")
		parts.edit.scripts.OnEnterPressed(parts.edit)
		assert.same({ { "reason", B.key("Fel", mine.id), "ganked me" } }, calls)
		assert.equal("ganked me", mine.reason)
		assert.is_false(parts.edit.shown)
		assert.is_true(edit.shown and withdraw.shown)
		assert.is_truthy(row("ganked me"))

		click(edit)
		parts.edit:SetText("by the boat")
		click(parts.save)
		assert.same({ "reason", B.key("Fel", mine.id), "by the boat" }, calls[2])
		click(edit)
		parts.edit:SetText("")
		click(parts.save)
		assert.is_nil(mine.reason)
		assert.equal("typed", parts.reason.text)
		assert.equal(3, #calls)
	end)

	it("a name two warlocks listed is one row; Edit reason and Withdraw act on your own row", function()
		local B = ns.BlackBook
		local bob = B.post(db.blackBook, "Bob", "Stabby", T - 90, "ninja")
		local mine = B.post(db.blackBook, "Fel", "Stabby", T - 50, "camped the boat")
		B.post(db.blackBook, "Zed", "Gank", T - 10)
		openBook()
		local parts = ns.UIBook.parts
		assert.equal("yours", inList(parts.list, "Stabby").right.text)
		click(inList(parts.list, "Stabby"))
		assert.equal("Stabby", ns.UIBook.selected())
		assert.is_truthy(inList(parts.info, "ninja"))
		assert.is_truthy(inList(parts.info, "camped the boat"))
		click(button("Edit reason"))
		assert.equal("camped the boat", parts.edit.text)
		parts.edit:SetText("again")
		click(parts.save)
		assert.same({ "reason", B.key("Fel", mine.id), "again" }, calls[1])
		assert.equal("again", mine.reason)
		assert.equal("ninja", bob.reason)
		click(button("Withdraw"))
		assert.same({ "withdraw", B.key("Fel", mine.id) }, calls[2])
		assert.equal(bob, db.blackBook.list[B.key("Bob", bob.id)])
		assert.equal("Stabby", ns.UIBook.selected())
		assert.equal("Bob", inList(parts.list, "Stabby").right.text)
		assert.is_false(button("Withdraw").shown)
		assert.is_false(button("Edit reason").shown)
		click(inList(parts.list, "Gank"))
		assert.is_false(button("Withdraw").shown)
	end)

	it("Edit reason opens on the reason as the player sees it", function()
		local B = ns.BlackBook
		B.post(db.blackBook, "Fel", "Stabby", T - 50, "killed you \195\1513 - camper")
		local plain = B.post(db.blackBook, "Fel", "Gank", T - 40, "killed you \195\1512")
		openBook()
		local parts = ns.UIBook.parts
		click(inList(parts.list, "Stabby"))
		click(button("Edit reason"))
		assert.equal("camper", parts.edit.text)
		click(inList(parts.list, "Gank"))
		click(button("Edit reason"))
		assert.equal("", parts.edit.text)
		click(parts.save)
		assert.same({ { "reason", B.key("Fel", plain.id), "" } }, calls)
		assert.is_nil(plain.reason)
	end)

	it("Edit reason shows the box before putting the cursor in it", function()
		ns.BlackBook.post(db.blackBook, "Fel", "Stabby", T - 50, "camped the boat")
		openBook()
		local parts = ns.UIBook.parts
		click(inList(parts.list, "Stabby"))
		local shownAtFocus
		parts.edit.SetFocus = function(self)
			shownAtFocus = self.shown
			self.focused = true
		end
		click(button("Edit reason"))
		assert.is_true(shownAtFocus)
		assert.is_true(parts.edit.focused)
	end)

	it("the top row stays put: Back and the status sit above the scrolling list", function()
		local B = ns.BlackBook
		B.post(db.blackBook, "Fel", "Stabby", T - 50)
		B.post(db.blackBook, "Bob", "Gank", T - 80)
		B.claim(db.blackBook, "Gank", "Fel", T - 30)
		openBook()
		local parts = ns.UIBook.parts
		assert.is_false(parts.top.shown)
		click(inList(parts.list, "Stabby"))
		assert.is_true(parts.top.shown)
		assert.equal("open", parts.top.status.text)
		assert.same({ "TOPLEFT", 0, -ns.BookView.TOP_H }, parts.info.frame.point)
		assert.equal("Stabby", parts.info.rows[1].left.text)
		click(parts.back)
		assert.is_false(parts.top.shown)
		click(bookButton("mine"))
		click(inList(parts.list, "Gank"))
		assert.is_false(parts.top.shown)
		assert.same({ "TOPLEFT", 0, 0 }, parts.info.frame.point)
		assert.equal("claimed", inList(parts.info, "Gank").right.text)
	end)

	it("Escape, Back, another row, a view or tab change and closing leave the reason unchanged", function()
		local B = ns.BlackBook
		local mine = B.post(db.blackBook, "Fel", "Stabby", T - 50, "camped the boat")
		B.post(db.blackBook, "Bob", "Camper", T - 10)
		openBook()
		local parts = ns.UIBook.parts
		local function startEdit()
			if ns.UIBook.selected() ~= "Stabby" then
				click(row("Stabby"))
			end
			click(button("Edit reason"))
			assert.is_true(parts.edit.shown)
			parts.edit:SetText("changed")
		end
		local function ended()
			assert.is_false(parts.edit.shown)
			parts.edit.scripts.OnEnterPressed(parts.edit)
			assert.same({}, calls)
		end
		startEdit()
		parts.edit.scripts.OnEscapePressed(parts.edit)
		ended()
		assert.is_true(button("Edit reason").shown)
		startEdit()
		click(parts.back)
		ended()
		startEdit()
		click(row("Camper"))
		ended()
		startEdit()
		click(bookButton("mine"))
		ended()
		click(bookButton("wanted"))
		startEdit()
		ns.UI.selectTab("Mobs")
		ns.UI.selectTab("Black Book")
		ended()
		startEdit()
		ns.UI.toggle()
		_G.SoulDexFrame.scripts.OnHide(_G.SoulDexFrame)
		ns.UI.toggle()
		ended()
		assert.equal("camped the boat", mine.reason)
	end)

	it("reasons that only repeat the kill count are not shown", function()
		local B = ns.BlackBook
		B.post(db.blackBook, "Fel", "Stabby", T - 50, "killed you \195\1512").kills = 2
		B.post(db.blackBook, "Bob", "Stabby", T - 40, "killed you \195\1513 - boat camper")
		openBook()
		click(row("Stabby"))
		assert.equal("killed you \195\1512", row("You \194\183 " .. day(T - 50)).right.text)
		assert.is_falsy(row("killed you \195\1512"))
		assert.is_truthy(row("boat camper"))
		assert.is_falsy(row("killed you \195\1513 - boat camper"))
	end)

	it("Post sends the typed name and reason, then clears the boxes and shows the bounty", function()
		openBook()
		local parts = ns.UIBook.parts
		parts.name:SetText("stabby")
		parts.reason:SetText("camped the boat")
		local post = button("Post")
		click(post)
		assert.same({ { "post", "stabby", "camped the boat" } }, calls)
		assert.equal("", parts.name.text)
		assert.equal("", parts.reason.text)
		assert.equal("Stabby", ns.UIBook.selected())
		assert.is_false(parts.add.shown)
		click(parts.back)
		click(post)
		parts.name:SetText("   ")
		parts.name.scripts.OnEnterPressed(parts.name)
		assert.equal(1, #calls)
		parts.name:SetText("gank")
		parts.name.scripts.OnEnterPressed(parts.name)
		assert.same({ "post", "gank" }, calls[2])
	end)

	it("a refused typed post keeps the reason box", function()
		local B = ns.BlackBook
		B.post(db.blackBook, "Fel", "Stabby", T - 50)
		openBook()
		local parts = ns.UIBook.parts
		parts.name:SetText("fel")
		parts.reason:SetText("typed")
		click(button("Post"))
		assert.equal("typed", parts.reason.text)
		assert.is_nil(ns.UIBook.selected())
	end)

	it("Post with no name asks before posting the target, and posts on the second click", function()
		openBook()
		local parts = ns.UIBook.parts
		parts.reason:SetText("ganker")
		local post = button("Post")
		assert.equal("Name or target", parts.name.hint.text)
		click(post)
		assert.same({}, calls)
		assert.equal("Post Targeted? Click again", parts.name.hint.text)
		assert.equal("ganker", parts.reason.text)
		click(post)
		assert.same({ { "target", "ganker" } }, calls)
		assert.is_truthy(row("Targeted"))
		assert.equal("Name or target", parts.name.hint.text)
	end)

	it("a changed target is asked about again, never posted on the old question", function()
		openBook()
		local parts = ns.UIBook.parts
		local post = button("Post")
		click(post)
		targetNow = "Other"
		click(post)
		assert.same({}, calls)
		assert.equal("Post Other? Click again", parts.name.hint.text)
	end)

	it("the target question is dropped by typing a name, another click, and closing", function()
		ns.BlackBook.post(db.blackBook, "Bob", "Camper", T - 10)
		openBook()
		local parts = ns.UIBook.parts
		local post = button("Post")
		click(post)
		parts.name:SetText("stabby")
		parts.name.scripts.OnTextChanged(parts.name)
		assert.equal("Name or target", parts.name.hint.text)
		click(post)
		assert.same({ { "post", "stabby" } }, calls)
		click(parts.back)

		click(post)
		assert.equal("Post Targeted? Click again", parts.name.hint.text)
		click(row("Camper"))
		assert.equal("Name or target", parts.name.hint.text)
		click(parts.back)

		click(post)
		ns.UIBook.reset()
		click(post)
		assert.equal(1, #calls)
	end)

	it("Post with no name and no enemy target asks nothing and leaves the refusal to BookNet", function()
		openBook()
		targetNow = nil
		click(button("Post"))
		assert.same({ { "target" } }, calls)
		assert.equal("Name or target", ns.UIBook.parts.name.hint.text)
	end)

	it("a suggestion posts on the second click: SoulDex's own with no reason, another addon's with its own", function()
		openBook()
		click(row("Gank"))
		assert.same({}, calls)
		local armed = row("Post a bounty on Gank?")
		assert.equal("click again", armed.right.text)
		click(armed)
		assert.same({ { "post", "Gank", nil, { class = "ROGUE" } } }, calls)
		assert.equal("yours", row("Gank").right.text)
		assert.is_false(ns.UIBook.parts.add.shown)
		click(ns.UIBook.parts.back)
		assert.is_falsy(row("Post a bounty on Gank?"))
		click(row("Spyed"))
		click(row("Post a bounty on Spyed?"))
		assert.same({ "post", "Spyed", "Spy: Kill on Sight", {} }, calls[2])
	end)

	it("a typed reason goes with a suggestion", function()
		openBook()
		ns.UIBook.parts.reason:SetText("typed")
		click(row("Gank"))
		click(row("Post a bounty on Gank?"))
		assert.same({ { "post", "Gank", "typed", { class = "ROGUE" } } }, calls)
	end)

	it("an armed suggestion is dropped by any other click, a tab change and closing the window", function()
		ns.BlackBook.post(db.blackBook, "Bob", "Camper", T - 10)
		openBook()
		local function arm()
			click(row("Gank"))
			assert.is_truthy(row("Post a bounty on Gank?"))
		end
		arm()
		click(row("Camper"))
		click(ns.UIBook.parts.back)
		assert.is_truthy(row("Gank"))
		arm()
		ns.UI.selectTab("Mobs")
		ns.UI.selectTab("Black Book")
		assert.is_truthy(row("Gank"))
		arm()
		ns.UI.toggle()
		_G.SoulDexFrame.scripts.OnHide(_G.SoulDexFrame)
		ns.UI.toggle()
		assert.is_truthy(row("Gank"))
		assert.same({}, calls)
	end)

	it("My claims: your posted trophies and the ones you claimed; one selected shows its story", function()
		local B = ns.BlackBook
		B.post(db.blackBook, "Fel", "Stabby", T - 90, "camped the boat")
		B.claim(db.blackBook, "Stabby", "Zed", T - 20)
		B.post(db.blackBook, "Bob", "Gank", T - 80)
		B.claim(db.blackBook, "Gank", "Fel", T - 30)
		B.post(db.blackBook, "Bob", "Other", T - 70)
		B.claim(db.blackBook, "Other", "Zed", T - 10)
		openBook()
		local parts = ns.UIBook.parts
		click(bookButton("mine"))
		assert.equal("1 claimed", row("BOUNTIES YOU POSTED").right.text)
		assert.equal("1", row("BOUNTIES YOU CLAIMED").right.text)
		assert.equal("Zed", inList(parts.list, "Stabby").right.text)
		assert.equal("for Bob", inList(parts.list, "Gank").right.text)
		assert.is_nil(inList(parts.list, "Other"))
		assert.equal("0 of 15", row("Posted by you").right.text)
		assert.is_false(parts.add.shown)
		assert.is_true(parts.info.frame.shown)
		assert.is_truthy(row("Pick one to see its story."))
		assert.is_true(parts.footer.frame.shown)
		assert.is_false(parts.back.shown)

		click(inList(parts.list, "Stabby"))
		assert.is_truthy(row("CLAIMED BY"))
		assert.equal(day(T - 20), row("Zed").right.text)
		assert.is_truthy(row("WAS WANTED BY"))
		assert.is_truthy(row("You \194\183 " .. day(T - 90)))
		assert.is_truthy(row("camped the boat"))
		assert.equal("claimed", inList(parts.info, "Stabby").right.text)
		assert.is_false(parts.back.shown)
		assert.is_false(button("Withdraw").shown)
		assert.is_true(parts.footer.frame.shown)

		click(inList(parts.list, "Stabby"))
		assert.is_truthy(row("Pick one to see its story."))
		click(inList(parts.list, "Gank"))
		assert.is_truthy(row("You"))
	end)

	it("My claims with nothing claimed says so once", function()
		openBook()
		click(bookButton("mine"))
		assert.is_truthy(row("None of your bounties has been claimed yet, and you have claimed none."))
		assert.is_falsy(row("BOUNTIES YOU POSTED"))
	end)

	it("/souldex bounty opens the window on the Black Book's Wanted view", function()
		db.window.tab = "Mobs"
		db.window.bookView = "mine"
		ns.UI.selectTab("Mobs")
		ns.UI.showBook()
		assert.is_true(_G.SoulDexFrame.shown)
		assert.equal("Black Book", ns.UI.currentTab())
		assert.equal("Black Book", db.window.tab)
		assert.is_nil(db.window.bookView)
		assert.is_truthy(row("WANTED"))
	end)

	it("/souldex bounty ends a search and closes its card", function()
		ns.dex:recordPlayer({ name = "Stab", realm = "R", level = 38, class = "ROGUE", race = "Orc" },
			{ time = 1000, myLevel = 20, zone = "Elwynn Forest", group = "Eastern Kingdoms", x = 1, y = 2 })
		ns.UI.toggle()
		ns.UI.selectTab("Mobs")
		local cards = 0
		local playerCard = ns.UIFormat.playerCard
		ns.UIFormat.playerCard = function(...)
			cards = cards + 1
			return playerCard(...)
		end
		ns.UI.setSearch("sta")
		local result = find("Button", function(f)
			return f.shown and type(f.value) == "table" and f.value.kind == "player"
		end)
		click(result)
		assert.equal(1, cards)
		ns.UI.showBook()
		assert.equal("", ns.UI.search())
		assert.equal(1, cards)
		assert.is_truthy(row("WANTED"))
	end)

	it("/souldex bounty leaves a friend's dex and drops an armed suggestion", function()
		openBook()
		click(row("Gank"))
		assert.is_truthy(row("Post a bounty on Gank?"))
		ns.UI.showDex(ns.Dex.new({}), "Ann")
		assert.is_true(ns.UI.isBrowsing())
		ns.UI.showBook()
		assert.is_false(ns.UI.isBrowsing())
		assert.is_nil(ns.UI.owner())
		assert.equal("Black Book", ns.UI.currentTab())
		assert.is_truthy(row("Gank"))
		assert.is_falsy(row("Post a bounty on Gank?"))
	end)

	it("a click on a suggestion, a bounty, Back or Withdraw takes the keyboard out of every box", function()
		ns.BlackBook.post(db.blackBook, "Fel", "Camper", T - 10)
		openBook()
		local parts = ns.UIBook.parts
		local cleared
		local function watch()
			cleared = {}
			for _, key in ipairs({ "name", "reason", "edit" }) do
				parts[key].ClearFocus = function() cleared[key] = true end
			end
		end
		local all = { name = true, reason = true, edit = true }
		watch()
		click(row("Gank"))
		assert.same(all, cleared)
		watch()
		click(row("Camper"))
		assert.same(all, cleared)
		watch()
		click(parts.back)
		assert.same(all, cleared)
		click(row("Camper"))
		watch()
		click(button("Withdraw"))
		assert.same(all, cleared)
	end)

	it("one draw groups the targets once and reads the dex once for every classless name", function()
		local B, V = ns.BlackBook, ns.BookView
		db.players = {
			["Stabby-R"] = { name = "Stabby", class = "ROGUE", count = 1 },
			["Camper-R"] = { name = "Camper", class = "ROGUE", count = 1 },
		}
		B.post(db.blackBook, "Bob", "Stabby", T - 50)
		B.post(db.blackBook, "Bob", "Camper", T - 10)
		B.post(db.blackBook, "Zed", "Rat", T - 30)
		openBook()
		click(row("Stabby"))
		local built, read = 0, 0
		local targets, entries = V.targets, B.dexEntries
		V.targets = function(...) built = built + 1 return targets(...) end
		B.dexEntries = function(...) read = read + 1 return entries(...) end
		ns.UI.refresh()
		V.targets, B.dexEntries = targets, entries
		assert.equal("Stabby", ns.UIBook.selected())
		assert.equal(1, built)
		assert.is_true(read <= 2, tostring(read))
	end)

	it("one My claims draw reads the dex once", function()
		local B = ns.BlackBook
		db.players = { ["Stabby-R"] = { name = "Stabby", class = "ROGUE", count = 1 } }
		B.post(db.blackBook, "Fel", "Stabby", T - 50)
		B.claim(db.blackBook, "Stabby", "Zed", T - 20)
		B.post(db.blackBook, "Bob", "Gank", T - 80)
		B.claim(db.blackBook, "Gank", "Fel", T - 30)
		openBook()
		click(bookButton("mine"))
		click(inList(ns.UIBook.parts.list, "Stabby"))
		local read, entries = 0, B.dexEntries
		B.dexEntries = function(...) read = read + 1 return entries(...) end
		ns.UI.refresh()
		B.dexEntries = entries
		assert.is_truthy(inList(ns.UIBook.parts.info, "CLAIMED BY"))
		assert.equal(1, read)
	end)

	it("draws nothing before the book is loaded", function()
		db.blackBook = nil
		assert.has_no.errors(openBook)
		assert.has_no.errors(function()
			ns.UI.setBookView("mine")
		end)
	end)
end)
