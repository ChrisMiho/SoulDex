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

		describe("the nearby line", function()
			local function group(name)
				for _, g in ipairs(V.targets(book, "Fel", {})) do
					if g.target == name then
						return g
					end
				end
			end

			it("a Most Wanted name says how many warlocks it killed", function()
				B.post(book, "Bob", "Stabby", T).kills = 3
				B.post(book, "Zed", "Stabby", T + 1).kills = 4
				assert.equal("Black Book: Stabby is near. Killed 2 warlocks \195\1517.", V.nearLine(group("Stabby"), "Fel"))
			end)

			it("your own row with kills says it killed you", function()
				B.post(book, "Fel", "Stabby", T).kills = 2
				assert.equal("Black Book: Stabby is near. Killed you \195\1512.", V.nearLine(group("Stabby"), "Fel"))
			end)

			it("your own kills come before a friend's", function()
				B.post(book, "Fel", "Stabby", T).kills = 2
				B.post(book, "Bob", "Stabby", T + 5)
				assert.equal("Black Book: Stabby is near. Killed you \195\1512.", V.nearLine(group("Stabby"), "Fel"))
			end)

			it("a friend's row with kills says whom it killed, even under a newer plain row", function()
				B.post(book, "Bob", "Stabby", T).kills = 5
				B.post(book, "Zed", "Stabby", T + 5)
				assert.equal("Black Book: Stabby is near. Killed Bob \195\1515.", V.nearLine(group("Stabby"), "Fel"))
			end)

			it("a plain bounty says who wants it", function()
				B.post(book, "Bob", "Stabby", T)
				assert.equal("Black Book: Stabby is near. Wanted by Bob.", V.nearLine(group("Stabby"), "Fel"))
			end)

			it("your own plain bounty never says you", function()
				B.post(book, "Fel", "Stabby", T)
				assert.equal("Black Book: Stabby is near. Your bounty.", V.nearLine(group("Stabby"), "Fel"))
				B.post(book, "Bob", "Stabby", T + 5)
				assert.equal("Black Book: Stabby is near. Wanted by Bob.", V.nearLine(group("Stabby"), "Fel"))
			end)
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

		it("a Most Wanted name says only that", function()
			local bob = B.post(book, "Bob", "Stabby", T)
			assert.equal("Black Book: Most Wanted", V.tooltipLine({ bob }, "Fel", true))
			assert.equal("Black Book: bounty posted by Bob", V.tooltipLine({ bob }, "Fel", false))
			assert.is_nil(V.tooltipLine({}, "Fel", true))
		end)
	end)

	describe("one row per target", function()
		local function killedBy(poster, target, at, kills, details)
			local b = B.post(book, poster, target, at, nil, details)
			b.kills = kills
			return b
		end

		it("merges every poster's row for a name, newest row first, yours found", function()
			local bob = B.post(book, "Bob", "Stabby", T, "camper", { class = "ROGUE" })
			local mine = B.post(book, "Fel", "Stabby", T + 20)
			local zed = B.post(book, "Zed", "Stabby", T + 10)
			local groups = V.targets(book, "Fel", {})
			assert.equal(1, #groups)
			local g = groups[1]
			assert.equal("Stabby", g.target)
			assert.same({ mine, zed, bob }, g.rows)
			assert.equal(mine, g.mine)
			assert.equal(3, g.posters)
			assert.equal(0, g.kills)
			assert.is_false(g.wanted)
			assert.equal("ROGUE", g.class)
			assert.equal(T + 20, g.newest)
			assert.is_nil(V.targets(book, "Amy", {})[1].mine)
		end)

		it("claimed rows are not part of a target", function()
			B.post(book, "Bob", "Stabby", T)
			B.claim(book, "Stabby", "Zed", T + 5)
			B.post(book, "Fel", "Stabby", T + 10)
			local g = V.targets(book, "Fel", {})[1]
			assert.equal(1, #g.rows)
			assert.equal(1, g.posters)
		end)

		it("two killers make a target Most Wanted; one killer and a plain bounty do not", function()
			killedBy("Bob", "Stabby", T, 2)
			killedBy("Zed", "Stabby", T, 5)
			killedBy("Bob", "Gank", T, 4)
			B.post(book, "Zed", "Gank", T)
			local byName = {}
			for _, g in ipairs(V.targets(book, "Fel", {})) do
				byName[g.target] = g
			end
			assert.is_true(byName.Stabby.wanted)
			assert.equal(7, byName.Stabby.kills)
			assert.equal(2, byName.Stabby.killers)
			assert.is_false(byName.Gank.wanted)
			assert.equal(2, byName.Gank.posters)
		end)

		it("Most Wanted first by warlocks then kills, then the rest newest first, then by name", function()
			B.post(book, "Bob", "Newest", T + 100)
			B.post(book, "Bob", "Beta", T + 50)
			B.post(book, "Zed", "Alpha", T + 50)
			killedBy("Bob", "Few", T, 9)
			killedBy("Zed", "Few", T, 9)
			killedBy("Bob", "Many", T, 1)
			killedBy("Zed", "Many", T, 1)
			killedBy("Amy", "Many", T, 1)
			killedBy("Bob", "More", T, 10)
			killedBy("Zed", "More", T, 10)
			local names = {}
			for i, g in ipairs(V.targets(book, "Fel", {})) do
				names[i] = g.target
			end
			assert.same({ "Many", "More", "Few", "Newest", "Alpha", "Beta" }, names)
		end)

		it("takes the class from your dex when no row has one", function()
			B.post(book, "Bob", "Gank", T)
			local db = { players = { ["Gank-R"] = { name = "Gank", class = "ROGUE", count = 1 } } }
			assert.equal("ROGUE", V.targets(book, "Fel", db)[1].class)
		end)
	end)

	describe("the list", function()
		it("an empty book says so, in voice", function()
			local rows = V.listRows(book, "Fel", nil, {}, COLORS)
			assert.equal("OPEN", rows[1].text)
			assert.equal("0 / 15 \194\183 0 / " .. B.MAX_AUTO, rows[1].right)
			assert.is_true(rows[1].header)
			assert.equal("No names in the Black Book yet. Someone out there has it coming.", rows[2].text)
			assert.is_true(rows[2].wrap)
			assert.equal(2, #rows)
		end)

		it("the OPEN header counts your hand-posted and your automatic rows apart", function()
			B.post(book, "Fel", "Stabby", T)
			B.post(book, "Fel", "Gank", T)
			B.post(book, "Fel", "Rat", T)
			B.killed(book, "Fel", "Camper", T, {})
			B.post(book, "Bob", "Other", T)
			assert.equal("3 / 15 \194\183 1 / " .. B.MAX_AUTO, V.listRows(book, "Fel", nil, {}, COLORS)[1].right)
			assert.equal("3 / 15 \194\183 41 / " .. B.MAX_AUTO, V.countText(3, 41))
		end)

		it("one row per name: Most Wanted, yours, the one poster or how many", function()
			local mine = B.post(book, "Fel", "Stabby", T, nil, { class = "ROGUE" })
			B.post(book, "Bob", "Stabby", T + 1)
			B.post(book, "Bob", "Gank", T + 10)
			B.post(book, "Bob", "Duo", T + 5)
			B.post(book, "Zed", "Duo", T + 6)
			B.post(book, "Bob", "Wanted", T).kills = 1
			B.post(book, "Fel", "Wanted", T).kills = 2
			local done = B.post(book, "Bob", "Camper", T)
			B.claim(book, "Camper", "Zed", T + 50)
			local rows = V.listRows(book, "Fel", "Gank", {}, COLORS)
			local texts = {}
			for i, row in ipairs(rows) do
				texts[i] = row.text .. "|" .. tostring(row.right or "")
			end
			assert.same({
				"OPEN|2 / 15 \194\183 0 / " .. B.MAX_AUTO, "Wanted|Most Wanted", "Gank|Bob", "Duo|2 warlocks",
				"Stabby|yours", "CLAIMED|1", "Camper|Zed",
			}, texts)
			assert.equal(C.ACCENT, rows[2].rightColor)
			assert.equal("Wanted", rows[2].value)
			assert.equal("Gank", rows[3].value)
			assert.is_true(rows[3].selected)
			assert.equal(C.MUTED, rows[3].rightColor)
			assert.equal(C.MUTED, rows[4].rightColor)
			assert.equal("fff569", rows[5].color)
			assert.equal(C.ACCENT, rows[5].rightColor)
			assert.is_falsy(rows[5].selected)
			assert.equal("Stabby", rows[5].value)
			assert.equal(C.DIM, rows[7].color)
			assert.equal(B.key("Bob", done.id), rows[7].value)
			assert.is_true(V.listRows(book, "Fel", B.key("Bob", done.id), {}, COLORS)[7].selected)
			assert.is_truthy(mine)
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

		it("picks a name's group or a trophy's key, and nothing else", function()
			local a = B.post(book, "Fel", "Stabby", T)
			local done = B.post(book, "Bob", "Gank", T + 10)
			B.claim(book, "Gank", "Zed", T + 20)
			assert.is_nil(V.pick(book, nil, "Fel", {}))
			assert.is_nil(V.pick(book, "gone", "Fel", {}))
			assert.is_nil(V.pick(book, B.key("Fel", a.id), "Fel", {}))
			local g = V.pick(book, "Stabby", "Fel", {})
			assert.equal("Stabby", g.target)
			assert.equal(a, g.mine)
			assert.equal(done, V.pick(book, B.key("Bob", done.id), "Fel", {}))
			assert.is_nil(V.pick(book, "Gank", "Fel", {}))
		end)
	end)

	describe("nothing selected", function()
		it("counts names, Most Wanted and trophies, then the five newest claims", function()
			B.post(book, "Bob", "Open", T)
			B.post(book, "Fel", "Open", T)
			B.post(book, "Bob", "Wanted", T).kills = 1
			B.post(book, "Zed", "Wanted", T).kills = 1
			for i = 1, 6 do
				B.post(book, "Bob", "Soul" .. string.char(96 + i), T)
				B.claim(book, "Soul" .. string.char(96 + i), i == 6 and "Fel" or "Zed", T + i * 86400)
			end
			local rows = V.summaryRows(book, "Fel", {}, fmt)
			assert.same({ text = "Open bounties", color = C.MUTED, right = "2", rightColor = C.TEXT }, rows[1])
			assert.same({ text = "Most Wanted", color = C.MUTED, right = "1", rightColor = C.ACCENT }, rows[2])
			assert.same({ text = "Bounties claimed", color = C.MUTED, right = "6", rightColor = C.TEXT }, rows[3])
			assert.same({ text = "LATEST CLAIMS", color = C.HEADER, header = true }, rows[4])
			assert.equal(9, #rows)
			assert.equal("Soulf", rows[5].text)
			assert.equal("you \194\183 " .. fmt("%d %b %y", T + 6 * 86400):gsub("^0", ""), rows[5].right)
			assert.equal(C.ACCENT, rows[5].rightColor)
			assert.equal("Soulb", rows[9].text)
			assert.equal("Zed \194\183 " .. fmt("%d %b %y", T + 2 * 86400):gsub("^0", ""), rows[9].right)
			assert.equal(C.MUTED, rows[9].rightColor)
		end)

		it("with no trophies, says how the book works", function()
			local rows = V.summaryRows(book, "Fel", {}, fmt)
			assert.equal("0", rows[1].right)
			assert.equal("0", rows[2].right)
			assert.equal("0", rows[3].right)
			assert.equal("No bounty claimed yet. The first name crossed out could be yours.", rows[4].text)
			assert.equal("Name an enemy. Whoever takes their soul with a Soul Shard claims the bounty.", rows[5].text)
			assert.equal(5, #rows)
		end)
	end)

	describe("the bounty hunters", function()
		it("ranks claimers by bounties claimed, the latest claim first on a tie", function()
			B.post(book, "Fel", "One", T)
			B.post(book, "Fel", "Two", T)
			B.post(book, "Bob", "Three", T)
			B.post(book, "Bob", "Four", T)
			B.post(book, "Bob", "Open", T)
			B.claim(book, "One", "Zed", T + 10)
			B.claim(book, "Two", "Fel", T + 20)
			B.claim(book, "Three", "Zed", T + 30)
			B.claim(book, "Four", "Amy", T + 40)
			local names = {}
			for i, h in ipairs(V.hunters(book)) do
				names[i] = h.name .. " " .. h.count
			end
			assert.same({ "Zed 2", "Amy 1", "Fel 1" }, names)
		end)

		it("a hunter's souls, newest first, with their dates", function()
			B.post(book, "Bob", "One", T)
			B.post(book, "Bob", "Two", T)
			B.post(book, "Bob", "Other", T)
			B.claim(book, "One", "Zed", T + 86400)
			B.claim(book, "Two", "Zed", T + 3 * 86400)
			B.claim(book, "Other", "Amy", T + 2 * 86400)
			local lines = V.hunterLines(book, "Zed", "Fel", fmt)
			assert.same({ text = "Zed", color = C.WHITE, big = true }, lines[1])
			assert.is_true(lines[2].hr)
			assert.same({ text = "Bounties claimed", color = C.MUTED, right = "\195\1512", rightColor = C.ACCENT }, lines[3])
			assert.same({ text = "Two", color = C.TEXT, right = fmt("%d %b %y", T + 3 * 86400):gsub("^0", ""),
				rightColor = C.MUTED }, lines[4])
			assert.equal("One", lines[5].text)
			assert.equal(5, #lines)
		end)
	end)

	describe("the selected name", function()
		local names = { ROGUE = "Rogue" }

		it("one line per poster, newest first, with kills and each poster's reason", function()
			local bob = B.post(book, "Bob", "Stabby", T, "camped the boat")
			bob.kills = 2
			B.post(book, "Fel", "Stabby", T + 86400)
			local entry = { name = "Stabby", class = "ROGUE", race = "Orc", lastLevel = 38, guild = "Knives", count = 3 }
			local g = V.pick(book, "Stabby", "Fel", {})
			local lines = V.groupLines(g, "Fel", entry, fmt, COLORS, names)
			assert.same({ text = "Stabby", color = "fff569", big = true, right = "open", rightColor = C.ACCENT }, lines[1])
			assert.is_true(lines[2].hr)
			assert.same({ text = "Lv 38 Orc Rogue", color = C.TEXT, right = "<Knives>", rightColor = C.MUTED }, lines[3])
			assert.same({ text = "you \194\183 " .. fmt("%d %b %y", T + 86400):gsub("^0", ""), color = C.TEXT }, lines[4])
			assert.same({ text = "Bob \194\183 " .. fmt("%d %b %y", T):gsub("^0", ""), color = C.TEXT,
				right = "killed \195\1512", rightColor = C.MUTED }, lines[5])
			assert.same({ text = "camped the boat", color = C.FLAVOUR, wrap = true }, lines[6])
			assert.same({ text = "In your dex", color = C.MUTED, right = "\195\1513", rightColor = C.GOOD }, lines[7])
			assert.equal(7, #lines)
		end)

		it("a Most Wanted name says so and how many warlocks it killed", function()
			B.post(book, "Bob", "Stabby", T, nil, { level = 40, guild = "Old" }).kills = 3
			B.post(book, "Zed", "Stabby", T + 5, nil, { level = 41, race = "Troll" }).kills = 4
			B.post(book, "Amy", "Stabby", T + 9)
			local g = V.pick(book, "Stabby", "Fel", {})
			local lines = V.groupLines(g, "Fel", nil, fmt, COLORS, names)
			assert.same({ text = "Stabby", color = C.WHITE, big = true, right = "Most Wanted", rightColor = C.ACCENT }, lines[1])
			assert.same({ text = "Lv 41 Troll", color = C.TEXT, right = "<Old>", rightColor = C.MUTED }, lines[3])
			assert.same({ text = "killed 2 warlocks \195\1517", color = C.ACCENT }, lines[4])
			assert.equal("Amy \194\183 " .. fmt("%d %b %y", T + 9):gsub("^0", ""), lines[5].text)
			assert.is_nil(lines[5].right)
			assert.equal("In your dex", lines[#lines].text)
			assert.equal("not yet", lines[#lines].right)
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
