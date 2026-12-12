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

	local function row(text)
		return find("Button", function(f)
			local left = rawget(f, "left")
			return f.shown and left and left.text == text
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

	it("the Friends tab offers Leaderboard and Black Book; the choice is saved", function()
		ns.UI.toggle()
		local board, book = button("Leaderboard"), button("Black Book")
		assert.is_true(board.shown and book.shown)
		assert.is_true(board.on)
		assert.equal("board", ns.UI.friendsMode())
		book.scripts.OnClick(book)
		assert.equal("book", db.window.friendsMode)
		assert.equal("book", ns.UI.friendsMode())
		assert.is_true(book.on)
		assert.is_false(board.on)
		assert.is_truthy(row("OPEN"))
		local all = find("Button", function(f) return rawget(f, "view") == "all" end)
		assert.is_false(all.shown)
		board.scripts.OnClick(board)
		assert.is_nil(db.window.friendsMode)
		assert.is_true(all.shown)
		ns.UI.selectTab("Mobs")
		assert.is_false(board.shown)
		assert.is_false(book.shown)
		assert.equal("board", ns.UI.friendsMode())
	end)

	it("the title names the Black Book while it shows", function()
		local function titled(text)
			return find("FontString", function(f) return f.text == text end) ~= nil
		end
		local mode = openBook()
		assert.is_true(titled("SoulDex \194\183 Black Book"))
		local board = button("Leaderboard")
		board.scripts.OnClick(board)
		assert.is_false(titled("SoulDex \194\183 Black Book"))
		assert.is_true(titled("SoulDex \194\183 Friends"))
		assert.is_false(mode.on)
	end)

	it("an empty book shows the empty state, the count and the suggestions", function()
		openBook()
		assert.equal("0 / 15", row("OPEN").right.text)
		assert.is_truthy(row("No names in the Black Book yet. Someone out there has it coming."))
		assert.is_truthy(row("BOUNTY HUNTERS"))
		assert.is_truthy(row("Name an enemy. Whoever takes their soul with a Soul Shard claims the bounty."))
		assert.is_truthy(row("SUGGESTIONS"))
		assert.equal("killed you \195\1512", row("Gank").right.text)
		assert.is_false(button("Withdraw").shown)
	end)

	it("lists bounties, selects one, and offers Withdraw only on your own open bounty", function()
		local B = ns.BlackBook
		local mine = B.post(db.blackBook, "Fel", "Stabby", T - 50, "camped the boat")
		B.post(db.blackBook, "Bob", "Camper", T - 10)
		local done = B.post(db.blackBook, "Bob", "Rat", T - 90)
		B.claim(db.blackBook, "Rat", "Zed", T - 20)
		openBook()
		assert.equal("1 / 15", row("OPEN").right.text)
		assert.equal("Bob", row("Camper").right.text)
		assert.equal("yours", row("Stabby").right.text)
		assert.is_truthy(row("CLAIMED"))
		assert.equal(B.key("Bob", done.id), row("Rat").value)
		local withdraw = button("Withdraw")
		assert.is_false(withdraw.shown)

		local stabby = row("Stabby")
		stabby.scripts.OnClick(stabby)
		assert.equal(B.key("Fel", mine.id), ns.UIBook.selected())
		assert.is_true(withdraw.shown)
		assert.is_truthy(row("camped the boat"))
		assert.is_truthy(row("Posted by"))

		local rat = row("Rat")
		rat.scripts.OnClick(rat)
		assert.is_false(withdraw.shown)
		assert.is_truthy(row("Claimed by"))

		stabby = row("Stabby")
		stabby.scripts.OnClick(stabby)
		withdraw.scripts.OnClick(withdraw)
		assert.same({ { "withdraw", B.key("Fel", mine.id) } }, calls)
		assert.is_nil(db.blackBook.list[B.key("Fel", mine.id)])
		assert.is_falsy(row("Stabby"))
	end)

	it("Reason shows on your own open bounty only, and Enter in the box changes it without posting", function()
		local B = ns.BlackBook
		local mine = B.post(db.blackBook, "Fel", "Stabby", T - 50, "camped the boat")
		B.post(db.blackBook, "Bob", "Camper", T - 10)
		openBook()
		local parts = ns.UIBook.parts
		local edit = button("Reason")
		assert.is_false(edit.shown)
		local camper = row("Camper")
		camper.scripts.OnClick(camper)
		assert.is_false(edit.shown)
		local stabby = row("Stabby")
		stabby.scripts.OnClick(stabby)
		assert.is_true(edit.shown)
		edit.scripts.OnClick(edit)
		assert.equal("camped the boat", parts.reason.text)
		assert.is_true(parts.reason.focused)
		parts.reason:SetText("ganked me")
		parts.reason.scripts.OnEnterPressed(parts.reason)
		assert.same({ { "reason", B.key("Fel", mine.id), "ganked me" } }, calls)
		assert.equal("ganked me", mine.reason)
		assert.equal("", parts.reason.text)
		assert.is_falsy(parts.reason.focused)
		parts.reason:SetText("later")
		parts.reason.scripts.OnEnterPressed(parts.reason)
		assert.equal(1, #calls)
	end)

	it("Escape or another click ends the edit and empties the box", function()
		local B = ns.BlackBook
		B.post(db.blackBook, "Fel", "Stabby", T - 50, "camped the boat")
		B.post(db.blackBook, "Bob", "Camper", T - 10)
		openBook()
		local parts = ns.UIBook.parts
		local stabby = row("Stabby")
		stabby.scripts.OnClick(stabby)
		local edit = button("Reason")
		edit.scripts.OnClick(edit)
		parts.reason.scripts.OnEscapePressed(parts.reason)
		assert.equal("", parts.reason.text)
		parts.reason.scripts.OnEnterPressed(parts.reason)
		assert.equal(0, #calls)
		edit.scripts.OnClick(edit)
		local camper = row("Camper")
		camper.scripts.OnClick(camper)
		assert.equal("", parts.reason.text)
		stabby = row("Stabby")
		stabby.scripts.OnClick(stabby)
		parts.reason:SetText("x")
		parts.reason.scripts.OnEnterPressed(parts.reason)
		assert.equal(0, #calls)
	end)

	it("Post while editing posts a new bounty with the box and ends the edit", function()
		local B = ns.BlackBook
		B.post(db.blackBook, "Fel", "Stabby", T - 50, "camped the boat")
		openBook()
		local parts = ns.UIBook.parts
		local stabby = row("Stabby")
		stabby.scripts.OnClick(stabby)
		local edit = button("Reason")
		edit.scripts.OnClick(edit)
		parts.name:SetText("gank")
		local post = button("Post")
		post.scripts.OnClick(post)
		assert.same({ { "post", "gank", "camped the boat" } }, calls)
		parts.reason:SetText("x")
		parts.reason.scripts.OnEnterPressed(parts.reason)
		assert.equal(1, #calls)
	end)

	it("Post with an empty Name ends the edit and empties the reason box", function()
		local B = ns.BlackBook
		B.post(db.blackBook, "Fel", "Stabby", T - 50, "camped the boat")
		openBook()
		local parts = ns.UIBook.parts
		local stabby = row("Stabby")
		stabby.scripts.OnClick(stabby)
		local edit = button("Reason")
		edit.scripts.OnClick(edit)
		local post = button("Post")
		post.scripts.OnClick(post)
		assert.equal("", parts.reason.text)
		post.scripts.OnClick(post)
		assert.same({ "target", nil }, calls[1])
	end)

	it("focusing or escaping the Name box ends the edit and empties the reason box", function()
		local B = ns.BlackBook
		B.post(db.blackBook, "Fel", "Stabby", T - 50, "camped the boat")
		openBook()
		local parts = ns.UIBook.parts
		local stabby = row("Stabby")
		stabby.scripts.OnClick(stabby)
		local edit = button("Reason")
		edit.scripts.OnClick(edit)
		parts.name.scripts.OnEditFocusGained(parts.name)
		assert.equal("", parts.reason.text)
		edit.scripts.OnClick(edit)
		parts.name.scripts.OnEscapePressed(parts.name)
		assert.equal("", parts.reason.text)
		parts.reason:SetText("x")
		parts.reason.scripts.OnEnterPressed(parts.reason)
		assert.equal(0, #calls)
	end)

	it("a refused typed post during an edit empties the reason box, outside an edit it keeps it", function()
		local B = ns.BlackBook
		B.post(db.blackBook, "Fel", "Stabby", T - 50, "camped the boat")
		openBook()
		local parts = ns.UIBook.parts
		parts.name:SetText("fel")
		parts.reason:SetText("typed")
		local post = button("Post")
		post.scripts.OnClick(post)
		assert.equal("typed", parts.reason.text)
		local stabby = row("Stabby")
		stabby.scripts.OnClick(stabby)
		local edit = button("Reason")
		edit.scripts.OnClick(edit)
		parts.name:SetText("fel")
		post.scripts.OnClick(post)
		assert.same({ "post", "fel", "camped the boat" }, calls[#calls])
		assert.equal("", parts.reason.text)
		parts.reason:SetText("x")
		parts.reason.scripts.OnEnterPressed(parts.reason)
		assert.equal(2, #calls)
	end)

	it("Post sends the typed name and reason, then clears the boxes and selects the bounty", function()
		openBook()
		local parts = ns.UIBook.parts
		parts.name:SetText("stabby")
		parts.reason:SetText("camped the boat")
		local post = button("Post")
		post.scripts.OnClick(post)
		assert.same({ { "post", "stabby", "camped the boat" } }, calls)
		assert.equal("", parts.name.text)
		assert.equal("", parts.reason.text)
		assert.is_truthy(row("Stabby"))
		assert.is_truthy(ns.UIBook.selected())
		post.scripts.OnClick(post)
		parts.name:SetText("   ")
		parts.name.scripts.OnEnterPressed(parts.name)
		assert.equal(1, #calls)
		parts.name:SetText("gank")
		parts.name.scripts.OnEnterPressed(parts.name)
		assert.same({ "post", "gank" }, calls[2])
	end)

	it("the hunters board shows until a bounty is clicked, and again when it is clicked once more", function()
		local B = ns.BlackBook
		B.post(db.blackBook, "Bob", "Camper", T - 10)
		B.post(db.blackBook, "Bob", "Rat", T - 90)
		B.claim(db.blackBook, "Rat", "Zed", T - 20)
		openBook()
		assert.is_nil(ns.UIBook.selected())
		assert.is_truthy(row("BOUNTY HUNTERS"))
		assert.equal("\195\1511", row("1. Zed").right.text)
		assert.is_falsy(row("Posted by"))
		local camper = row("Camper")
		camper.scripts.OnClick(camper)
		assert.is_truthy(row("Posted by"))
		assert.is_falsy(row("BOUNTY HUNTERS"))
		camper = row("Camper")
		camper.scripts.OnClick(camper)
		assert.is_nil(ns.UIBook.selected())
		assert.is_truthy(row("BOUNTY HUNTERS"))
	end)

	it("there is one Post button, and no Post target", function()
		openBook()
		assert.is_truthy(button("Post"))
		assert.is_nil(button("Post target"))
	end)

	it("Post with no name asks before posting the target, and posts on the second click", function()
		openBook()
		local parts = ns.UIBook.parts
		parts.reason:SetText("ganker")
		local post = button("Post")
		assert.equal("Name...", parts.name.hint.text)
		post.scripts.OnClick(post)
		assert.same({}, calls)
		assert.equal("Post Targeted? Click again", parts.name.hint.text)
		assert.equal("ganker", parts.reason.text)
		post.scripts.OnClick(post)
		assert.same({ { "target", "ganker" } }, calls)
		assert.is_truthy(row("Targeted"))
		assert.equal("Name...", parts.name.hint.text)
	end)

	it("a changed target is asked about again, never posted on the old question", function()
		openBook()
		local parts = ns.UIBook.parts
		local post = button("Post")
		post.scripts.OnClick(post)
		targetNow = "Other"
		post.scripts.OnClick(post)
		assert.same({}, calls)
		assert.equal("Post Other? Click again", parts.name.hint.text)
	end)

	it("the target question is dropped by typing a name, another click, and closing", function()
		ns.BlackBook.post(db.blackBook, "Bob", "Camper", T - 10)
		openBook()
		local parts = ns.UIBook.parts
		local post = button("Post")
		post.scripts.OnClick(post)
		parts.name:SetText("stabby")
		parts.name.scripts.OnTextChanged(parts.name)
		assert.equal("Name...", parts.name.hint.text)
		post.scripts.OnClick(post)
		assert.same({ { "post", "stabby" } }, calls)

		post.scripts.OnClick(post)
		assert.equal("Post Targeted? Click again", parts.name.hint.text)
		local camper = row("Camper")
		camper.scripts.OnClick(camper)
		assert.equal("Name...", parts.name.hint.text)

		post.scripts.OnClick(post)
		ns.UIBook.reset()
		post.scripts.OnClick(post)
		assert.equal(1, #calls)
	end)

	it("Post with no name and no enemy target asks nothing and leaves the refusal to BookNet", function()
		openBook()
		targetNow = nil
		local post = button("Post")
		post.scripts.OnClick(post)
		assert.same({ { "target" } }, calls)
		assert.equal("Name...", ns.UIBook.parts.name.hint.text)
	end)

	it("a suggestion posts only on the second click, with its reason and class", function()
		openBook()
		local gank = row("Gank")
		gank.scripts.OnClick(gank)
		assert.same({}, calls)
		local armed = row("Post a bounty on Gank?")
		assert.equal("click again", armed.right.text)
		armed.scripts.OnClick(armed)
		assert.same({ { "post", "Gank", "killed you \195\1512", { class = "ROGUE" } } }, calls)
		assert.equal("yours", row("Gank").right.text)
		assert.is_falsy(row("Post a bounty on Gank?"))
	end)

	it("an armed suggestion is dropped by any other click, a tab change and closing the window", function()
		ns.BlackBook.post(db.blackBook, "Bob", "Camper", T - 10)
		openBook()
		local function arm()
			local gank = row("Gank")
			gank.scripts.OnClick(gank)
			assert.is_truthy(row("Post a bounty on Gank?"))
		end
		arm()
		local camper = row("Camper")
		camper.scripts.OnClick(camper)
		assert.is_truthy(row("Gank"))
		arm()
		ns.UI.selectTab("Mobs")
		ns.UI.selectTab("Friends")
		assert.is_truthy(row("Gank"))
		arm()
		ns.UI.toggle()
		_G.SoulDexFrame.scripts.OnHide(_G.SoulDexFrame)
		ns.UI.toggle()
		assert.is_truthy(row("Gank"))
		assert.same({}, calls)
	end)

	it("/souldex bounty opens the window on the Black Book", function()
		db.window.tab = "Mobs"
		ns.UI.selectTab("Mobs")
		ns.UI.showBook()
		assert.is_true(_G.SoulDexFrame.shown)
		assert.equal("Friends", ns.UI.currentTab())
		assert.equal("book", ns.UI.friendsMode())
		assert.is_truthy(row("OPEN"))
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
		result.scripts.OnClick(result)
		assert.equal(1, cards)
		ns.UI.showBook()
		assert.equal("", ns.UI.search())
		assert.equal(1, cards)
		assert.is_truthy(row("OPEN"))
	end)

	it("/souldex bounty leaves a friend's dex and drops an armed suggestion", function()
		openBook()
		local gank = row("Gank")
		gank.scripts.OnClick(gank)
		assert.is_truthy(row("Post a bounty on Gank?"))
		ns.UI.showDex(ns.Dex.new({}), "Ann")
		assert.is_true(ns.UI.isBrowsing())
		ns.UI.showBook()
		assert.is_false(ns.UI.isBrowsing())
		assert.is_nil(ns.UI.owner())
		assert.equal("book", ns.UI.friendsMode())
		assert.is_truthy(row("Gank"))
		assert.is_falsy(row("Post a bounty on Gank?"))
	end)

	it("a click on a bounty, Withdraw or a suggestion takes the keyboard out of both boxes", function()
		ns.BlackBook.post(db.blackBook, "Fel", "Camper", T - 10)
		openBook()
		local parts = ns.UIBook.parts
		local cleared
		local function watch()
			cleared = {}
			for _, key in ipairs({ "name", "reason" }) do
				parts[key].ClearFocus = function() cleared[key] = true end
			end
		end
		watch()
		local camper = row("Camper")
		camper.scripts.OnClick(camper)
		assert.same({ name = true, reason = true }, cleared)
		watch()
		local gank = row("Gank")
		gank.scripts.OnClick(gank)
		assert.same({ name = true, reason = true }, cleared)
		watch()
		local withdraw = button("Withdraw")
		withdraw.scripts.OnClick(withdraw)
		assert.same({ name = true, reason = true }, cleared)
	end)

	it("draws nothing before the book is loaded", function()
		db.blackBook = nil
		assert.has_no.errors(openBook)
	end)
end)
