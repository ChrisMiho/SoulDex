describe("BookView", function()
	local ns, V, B, C, book
	local T = 1800000000
	local COLORS = { ROGUE = { r = 1, g = 0.96, b = 0.41 } }

	local function fmt(pattern, t)
		return os.date("!" .. pattern, t)
	end

	before_each(function()
		ns = {}
		for _, file in ipairs({ "Themes", "Rarity", "View", "Friends", "BlackBook", "UIFormat", "BookView" }) do
			LoadAddonFile("src/" .. file .. ".lua", ns)
		end
		V, B, C = ns.BookView, ns.BlackBook, ns.UIFormat.COLORS
		book = B.normalise(nil)
	end)

	describe("chat lines", function()
		it("your own post and withdrawal", function()
			local b = B.post(book, "Fel", "Stabby", T)
			assert.equal("Bounty posted: the soul of Stabby.", V.posted(b))
			assert.equal("Bounty withdrawn: Stabby walks free.", V.withdrawn(b))
		end)

		it("why a bounty was not posted", function()
			assert.equal("That isn't a character name.", V.refused("name"))
			assert.equal("You can't put a bounty on yourself.", V.refused("self"))
			assert.equal("You already have a bounty on Stabby.", V.refused("duplicate", "Stabby"))
			assert.equal("Your Black Book is full: 15 open bounties. Withdraw one first.", V.refused("limit"))
		end)

		it("a killer added by itself", function()
			local b = B.killed(book, "Fel", "Stabby", T, {})
			assert.equal("Black Book: Stabby killed you. Added.", V.autoAdded(b))
		end)

		it("a row with no reason says who it killed and how often", function()
			assert.equal("killed you \195\1513", V.reasonText({ poster = "Fel", kills = 3 }, "Fel"))
			assert.equal("killed Bob \195\1511", V.reasonText({ poster = "Bob", kills = 1 }, "Fel"))
			assert.equal("camper", V.reasonText({ poster = "Bob", kills = 1, reason = "camper" }, "Fel"))
			assert.is_nil(V.reasonText({ poster = "Bob" }, "Fel"))
			local lines = V.detailLines(B.killed(book, "Fel", "Stabby", T, {}), "Fel", nil, fmt, COLORS, {})
			assert.same({ text = "killed you \195\1511", color = C.FLAVOUR, wrap = true }, lines[4])
			assert.equal("In your dex", lines[5].text)
			assert.equal(5, #lines)
		end)

		it("a friend's new bounties in one line", function()
			local a = B.post(book, "Bob", "Stabby", T)
			local b = B.post(book, "Bob", "Gank", T)
			assert.equal("Bob wants the soul of Stabby. It's in the Black Book.", V.friendPosted({ a }))
			assert.equal("Bob added 2 names to the Black Book.", V.friendPosted({ a, b }))
			assert.is_nil(V.friendPosted({}))
		end)

		it("a claim, by what it means to you", function()
			local b = B.post(book, "Bob", "Stabby", T)
			B.claim(book, "Stabby", "Zed", T + 5)
			assert.equal("Bounty claimed: Zed took the soul of Stabby.", V.claimedLine(b, "witness"))
			assert.equal("Bounty claimed: Zed took the soul of Stabby, as you asked.", V.claimedLine(b, "poster"))
		end)

		it("your own claim names who wanted the soul", function()
			local mine = B.post(book, "Fel", "Stabby", T)
			assert.equal("Bounty claimed: you took the soul of Stabby, your own bounty.", V.youClaimed({ mine }, "Fel"))
			local bob = B.post(book, "Bob", "Stabby", T)
			assert.equal("Bounty claimed: you took the soul of Stabby, wanted by Bob.", V.youClaimed({ bob }, "Fel"))
			assert.equal("Bounty claimed: you took the soul of Stabby, wanted by Bob.", V.youClaimed({ mine, bob }, "Fel"))
			local zed = B.post(book, "Zed", "Stabby", T)
			assert.equal("Bounty claimed: you took the soul of Stabby, wanted by Bob and Zed.",
				V.youClaimed({ zed, bob }, "Fel"))
			local abe = B.post(book, "Abe", "Stabby", T)
			assert.equal("Bounty claimed: you took the soul of Stabby, wanted by 3 warlocks.",
				V.youClaimed({ zed, bob, abe, mine }, "Fel"))
		end)
	end)

	describe("who a claim is for", function()
		it("claimer, poster or witness", function()
			local b = { poster = "Bob", claimedBy = "Zed" }
			assert.equal("claimer", V.role(b, "Zed"))
			assert.equal("poster", V.role(b, "Bob"))
			assert.equal("witness", V.role(b, "Fel"))
			assert.equal("claimer", V.role({ poster = "Fel", claimedBy = "Fel" }, "Fel"))
		end)
	end)

	describe("the tooltip line", function()
		it("names the poster, you included, and counts the rest", function()
			local bob = B.post(book, "Bob", "Stabby", T)
			local mine = B.post(book, "Fel", "Stabby", T + 1)
			local zed = B.post(book, "Zed", "Stabby", T + 2)
			assert.is_nil(V.tooltipLine({}, "Fel"))
			assert.equal("Black Book: bounty posted by Bob", V.tooltipLine({ bob }, "Fel"))
			assert.equal("Black Book: bounty posted by you", V.tooltipLine({ mine }, "Fel"))
			assert.equal("Black Book: bounty posted by you +2", V.tooltipLine({ bob, mine, zed }, "Fel"))
			assert.equal("Black Book: bounty posted by Bob +1", V.tooltipLine({ bob, zed }, "Fel"))
		end)
	end)

	describe("the list", function()
		it("an empty book says so, in voice", function()
			local rows = V.listRows(book, "Fel", nil, {}, COLORS)
			assert.equal("OPEN", rows[1].text)
			assert.equal("0 / 15", rows[1].right)
			assert.is_true(rows[1].header)
			assert.equal("No names in the Black Book yet. Someone out there has it coming.", rows[2].text)
			assert.is_true(rows[2].wrap)
			assert.equal(2, #rows)
		end)

		it("open bounties first, your own marked, then trophies newest first", function()
			local mine = B.post(book, "Fel", "Stabby", T, nil, { class = "ROGUE" })
			local theirs = B.post(book, "Bob", "Gank", T + 10)
			local done = B.post(book, "Bob", "Camper", T)
			B.claim(book, "Camper", "Zed", T + 50)
			local db = { players = { ["Gank-R"] = { name = "Gank", class = "ROGUE", count = 1 } } }
			local rows = V.listRows(book, "Fel", B.key("Bob", theirs.id), db, COLORS)
			local texts = {}
			for i, row in ipairs(rows) do
				texts[i] = row.text .. "|" .. tostring(row.right or "")
			end
			assert.same({ "OPEN|1 / 15", "Gank|Bob", "Stabby|yours", "CLAIMED|1", "Camper|Zed" }, texts)
			assert.equal("fff569", rows[2].color)
			assert.is_true(rows[2].selected)
			assert.equal(B.key("Bob", theirs.id), rows[2].value)
			assert.equal("fff569", rows[3].color)
			assert.equal(C.ACCENT, rows[3].rightColor)
			assert.is_falsy(rows[3].selected)
			assert.equal(B.key("Fel", mine.id), rows[3].value)
			assert.equal(C.DIM, rows[5].color)
			assert.equal(B.key("Bob", done.id), rows[5].value)
		end)

		it("no CLAIMED header without trophies, and a note when nothing is open", function()
			B.post(book, "Bob", "Gank", T)
			assert.equal(2, #V.listRows(book, "Fel", nil, {}, COLORS))
			B.claim(book, "Gank", "Fel", T + 5)
			local rows = V.listRows(book, "Fel", nil, {}, COLORS)
			assert.equal("No open bounties.", rows[2].text)
			assert.equal("CLAIMED", rows[3].text)
			assert.equal("you", rows[4].right)
		end)

		it("picks the selected bounty only: nothing is selected for you", function()
			local a = B.post(book, "Fel", "Stabby", T)
			B.post(book, "Bob", "Gank", T + 10)
			assert.is_nil(V.pick(book, nil))
			assert.is_nil(V.pick(book, "gone"))
			assert.equal(a, V.pick(book, B.key("Fel", a.id)))
			assert.is_nil(V.pick(B.normalise(nil), nil))
		end)
	end)

	describe("the bounty hunters", function()
		it("an empty board says so and how the book works", function()
			B.post(book, "Fel", "Stabby", T)
			local rows = V.hunterRows(book, "Fel")
			assert.equal("BOUNTY HUNTERS", rows[1].text)
			assert.is_true(rows[1].header)
			assert.equal("No bounty claimed yet. The first name crossed out could be yours.", rows[2].text)
			assert.equal("Name an enemy. Whoever takes their soul with a Soul Shard claims the bounty.", rows[3].text)
			assert.equal(3, #rows)
		end)

		it("ranks claimers by bounties claimed, the latest claim first on a tie, you marked", function()
			B.post(book, "Fel", "One", T)
			B.post(book, "Fel", "Two", T)
			B.post(book, "Bob", "Three", T)
			B.post(book, "Bob", "Four", T)
			B.post(book, "Bob", "Open", T)
			B.claim(book, "One", "Zed", T + 10)
			B.claim(book, "Two", "Fel", T + 20)
			B.claim(book, "Three", "Zed", T + 30)
			B.claim(book, "Four", "Amy", T + 40)
			local rows = V.hunterRows(book, "Fel")
			assert.equal(4, #rows)
			assert.equal("1. Zed", rows[2].text)
			assert.equal("\195\1512", rows[2].right)
			assert.equal("2. Amy", rows[3].text)
			assert.equal("3. you", rows[4].text)
			assert.equal("\195\1511", rows[4].right)
			assert.equal(rows[4].color, rows[4].rightColor)
			assert.are_not.equal(rows[2].color, rows[4].color)
		end)
	end)

	describe("the selected bounty", function()
		local names = { ROGUE = "Rogue" }

		it("an open bounty by a friend, on a player in your dex", function()
			local b = B.post(book, "Bob", "Stabby", T, "camped the boat")
			local entry = { name = "Stabby", class = "ROGUE", race = "Orc", lastLevel = 38, guild = "Knives", count = 3 }
			local lines = V.detailLines(b, "Fel", entry, fmt, COLORS, names)
			assert.same({ text = "Stabby", color = "fff569", big = true, right = "open", rightColor = C.ACCENT }, lines[1])
			assert.is_true(lines[2].hr)
			assert.same({ text = "Lv 38 Orc Rogue", color = C.TEXT, right = "<Knives>", rightColor = C.MUTED }, lines[3])
			assert.same({ text = "Posted by", color = C.MUTED, right = "Bob \194\183 " .. fmt("%d %b %y", T):gsub("^0", ""),
				rightColor = C.TEXT }, lines[4])
			assert.same({ text = "camped the boat", color = C.FLAVOUR, wrap = true }, lines[5])
			assert.same({ text = "In your dex", color = C.MUTED, right = "\195\1513", rightColor = C.GOOD }, lines[6])
			assert.equal(6, #lines)
		end)

		it("shows a friend's bounty details without a dex entry", function()
			local lines = V.detailLines(
				{
					target = "Stabby", poster = "Ann", posted = T, class = "ROGUE", level = 38, race = "Orc", guild = "Bad", kills = 2,
				},
				"Me", nil, fmt, COLORS, names)
			assert.equal("fff569", lines[1].color)
			assert.same({ text = "Lv 38 Orc Rogue", color = C.TEXT, right = "<Bad>", rightColor = C.MUTED }, lines[3])
			assert.equal("Posted by", lines[4].text)
			assert.same({ text = "killed Ann \195\1512", color = C.FLAVOUR, wrap = true }, lines[5])
			assert.equal("In your dex", lines[6].text)
			assert.equal(6, #lines)
		end)

		it("the bounty's details win over your dex, and your own kills read 'you'", function()
			local b = { target = "Stabby", poster = "Me", posted = T, reason = "why", class = "ROGUE", level = 40, kills = 1 }
			local entry = { class = "MAGE", lastLevel = 10, race = "Orc", guild = "Knives" }
			local lines = V.detailLines(b, "Me", entry, fmt, COLORS, { ROGUE = "Rogue", MAGE = "Mage" })
			assert.equal("Lv 40 Orc Rogue", lines[3].text)
			assert.equal("<Knives>", lines[3].right)
			assert.equal("Posted by", lines[4].text)
			assert.equal("why", lines[5].text)
			assert.same({ text = "Killed you", color = C.MUTED, right = "\195\1511", rightColor = C.TEXT }, lines[6])
		end)

		it("a trophy of your own bounty, on a stranger", function()
			local b = B.post(book, "Fel", "Stabby", T)
			B.claim(book, "Stabby", "Zed", T + 86400)
			local lines = V.detailLines(b, "Fel", nil, fmt, COLORS, names)
			assert.equal(C.WHITE, lines[1].color)
			assert.equal("claimed", lines[1].right)
			assert.equal(C.DIM, lines[1].rightColor)
			assert.equal("Posted by", lines[3].text)
			assert.equal("you \194\183 " .. fmt("%d %b %y", T):gsub("^0", ""), lines[3].right)
			assert.equal("Claimed by", lines[4].text)
			assert.equal("Zed \194\183 " .. fmt("%d %b %y", T + 86400):gsub("^0", ""), lines[4].right)
			assert.equal(C.ACCENT, lines[4].rightColor)
			assert.same({ text = "In your dex", color = C.MUTED, right = "not yet", rightColor = C.DIM }, lines[5])
			assert.equal(5, #lines)
		end)

		it("only your own open bounty can be withdrawn", function()
			local mine = B.post(book, "Fel", "Stabby", T)
			local theirs = B.post(book, "Bob", "Gank", T)
			assert.is_true(V.canWithdraw(mine, "Fel"))
			assert.is_false(V.canWithdraw(theirs, "Fel"))
			assert.is_false(V.canWithdraw(nil, "Fel"))
			B.claim(book, "Stabby", "Bob", T + 1)
			assert.is_false(V.canWithdraw(mine, "Fel"))
		end)
	end)

	describe("suggestions", function()
		local rows = {
			{ name = "Stabby", class = "ROGUE", reason = "killed you \195\1513", when = 9, source = "fights" },
			{ name = "Gank", source = "spy" },
		}

		it("lists a name and why; a click arms a row, which then asks again", function()
			local out = V.suggestionRows(rows, nil, COLORS)
			assert.same({ text = "SUGGESTIONS", color = C.HEADER, header = true }, out[1])
			assert.same({ text = "Stabby", color = "fff569", right = "killed you \195\1513", rightColor = C.MUTED,
				value = "Stabby" }, out[2])
			assert.same({ text = "Gank", color = C.TEXT, right = "", rightColor = C.MUTED, value = "Gank" }, out[3])
			local armed = V.suggestionRows(rows, "Stabby", COLORS)
			assert.same({ text = "Post a bounty on Stabby?", color = C.ACCENT, right = "click again", rightColor = C.ACCENT,
				value = "Stabby", selected = true }, armed[2])
			assert.equal("Gank", armed[3].text)
		end)

		it("cuts a long reason short so the name keeps its room", function()
			assert.equal("", V.shortReason(nil))
			assert.equal("Spy: Kill on Sight", V.shortReason("Spy: Kill on Sight"))
			assert.equal("Spy KoS: camped my co\226\128\166", V.shortReason("Spy KoS: camped my corpse twice"))
			assert.equal("Naughty: ninja looted\226\128\166", V.shortReason("Naughty: ninja looted the sword"))
			assert.equal(string.rep("\195\169", 21) .. "\226\128\166", V.shortReason(string.rep("\195\169", 30)))
			local long = { { name = "Gank", reason = "Spy KoS: camped my corpse twice" } }
			assert.equal("Spy KoS: camped my co\226\128\166", V.suggestionRows(long, nil, COLORS)[2].right)
		end)

		it("says so when there is nobody to suggest", function()
			local out = V.suggestionRows({}, nil, COLORS)
			assert.equal(2, #out)
			assert.equal("Nobody has killed you lately. As if mortals could.", out[2].text)
		end)

		it("a suggestion's reason and class go with the bounty", function()
			assert.same(rows[1], V.suggestion(rows, "Stabby"))
			assert.is_nil(V.suggestion(rows, "Nobody"))
		end)
	end)
end)
