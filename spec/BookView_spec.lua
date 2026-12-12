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

	local function day(t)
		return (fmt("%d %b %y", t):gsub("^0", ""))
	end

	local function texts(rows)
		local out = {}
		for i, row in ipairs(rows) do
			out[i] = (row.hr and "--" or tostring(row.text)) .. "|" .. tostring(row.right or "")
		end
		return out
	end

	describe("the toolbar views", function()
		it("saves mine for My claims and reads anything else as Wanted", function()
			assert.equal("mine", V.view("mine"))
			assert.equal("wanted", V.view("wanted"))
			assert.equal("wanted", V.view(nil))
			assert.equal("wanted", V.view(42))
		end)

		it("My claims counts its trophies when there are any", function()
			assert.equal("My claims", V.claimsLabel(0))
			assert.equal("My claims \194\183 3", V.claimsLabel(3))
		end)
	end)

	describe("the Wanted list", function()
		it("an empty book says so, in voice", function()
			local rows = V.wantedRows(book, "Fel", nil, {}, COLORS)
			assert.same({ text = "WANTED", color = C.HEADER, header = true, right = "0 players" }, rows[1])
			assert.equal("No names in the Black Book yet. Someone out there has it coming.", rows[2].text)
			assert.is_true(rows[2].wrap)
			assert.equal(2, #rows)
		end)

		it("one row per name: Most Wanted, yours, the one poster or how many; no trophies", function()
			B.post(book, "Fel", "Stabby", T, nil, { class = "ROGUE" })
			B.post(book, "Bob", "Stabby", T + 1)
			B.post(book, "Bob", "Gank", T + 10)
			B.post(book, "Bob", "Duo", T + 5)
			B.post(book, "Zed", "Duo", T + 6)
			B.post(book, "Bob", "Wanted", T).kills = 1
			B.post(book, "Fel", "Wanted", T).kills = 2
			B.post(book, "Bob", "Camper", T)
			B.claim(book, "Camper", "Zed", T + 50)
			local rows = V.wantedRows(book, "Fel", "Gank", {}, COLORS)
			assert.same({
				"WANTED|4 players", "Wanted|Most Wanted", "Gank|Bob", "Duo|2 warlocks", "Stabby|yours",
			}, texts(rows))
			assert.equal(C.ACCENT, rows[2].rightColor)
			assert.equal("Wanted", rows[2].value)
			assert.equal("Gank", rows[3].value)
			assert.is_true(rows[3].selected)
			assert.equal(C.MUTED, rows[3].rightColor)
			assert.equal(C.MUTED, rows[4].rightColor)
			assert.equal("fff569", rows[5].color)
			assert.equal(C.ACCENT, rows[5].rightColor)
			assert.is_falsy(rows[5].selected)
		end)

		it("counts one player in the singular, and only trophies is still an empty book", function()
			B.post(book, "Bob", "Gank", T)
			assert.equal("1 player", V.wantedRows(book, "Fel", nil, {}, COLORS)[1].right)
			B.claim(book, "Gank", "Fel", T + 5)
			local rows = V.wantedRows(book, "Fel", nil, {}, COLORS)
			assert.equal("0 players", rows[1].right)
			assert.equal("No names in the Black Book yet. Someone out there has it coming.", rows[2].text)
			assert.equal(2, #rows)
		end)

		it("cuts a long poster's name on the right, so the listed name keeps its room", function()
			B.post(book, "Abcdefghijklmn Opq", "Stabby", T)
			assert.equal("Abcdefghijk\226\128\166", V.wantedRows(book, "Fel", nil, {}, COLORS)[2].right)
			assert.equal("Abcdefghijk\226\128\166", V.cut("Abcdefghijklmn Opq", 12))
			assert.equal("Abcdefghijkl", V.cut("Abcdefghijkl", 12))
			assert.equal("Ab\226\128\166", V.cut("Ab cdef", 4))
			assert.equal("", V.cut(nil, 4))
		end)

		it("picks a name's group, and nothing for a trophy or a stranger", function()
			local a = B.post(book, "Fel", "Stabby", T)
			local done = B.post(book, "Bob", "Gank", T + 10)
			B.claim(book, "Gank", "Zed", T + 20)
			assert.is_nil(V.pick(book, nil, "Fel", {}))
			assert.is_nil(V.pick(book, "gone", "Fel", {}))
			assert.is_nil(V.pick(book, B.key("Fel", a.id), "Fel", {}))
			assert.is_nil(V.pick(book, B.key("Bob", done.id), "Fel", {}))
			assert.is_nil(V.pick(book, "Gank", "Fel", {}))
			local g = V.pick(book, "Stabby", "Fel", {})
			assert.equal("Stabby", g.target)
			assert.equal(a, g.mine)
		end)
	end)

	describe("the limits", function()
		it("counts your hand-posted and your automatic open bounties against their limits", function()
			B.post(book, "Fel", "Stabby", T)
			B.post(book, "Fel", "Gank", T)
			B.post(book, "Fel", "Rat", T)
			B.killed(book, "Fel", "Camper", T, {})
			B.post(book, "Bob", "Other", T)
			B.post(book, "Fel", "Done", T)
			B.claim(book, "Done", "Zed", T + 5)
			local rows = V.limitRows(book, "Fel")
			assert.is_true(rows[1].hr)
			assert.same({ text = "Posted by you", color = C.MUTED, right = "3 of 15", rightColor = C.MUTED }, rows[2])
			assert.same({ text = "Added automatically", color = C.MUTED, right = "1 of " .. B.MAX_AUTO,
				rightColor = C.MUTED }, rows[3])
			assert.equal(3, #rows)
		end)
	end)

	describe("claims", function()
		it("one claim per soul, claimer and time, covering every poster's trophy, newest first", function()
			local bob = B.post(book, "Bob", "Stabby", T, "camper")
			local mine = B.post(book, "Fel", "Stabby", T + 10)
			B.claim(book, "Stabby", "Zed", T + 100)
			local gank = B.post(book, "Bob", "Gank", T)
			B.claim(book, "Gank", "Fel", T + 200)
			local open = B.post(book, "Bob", "Open", T)
			local list = V.claims(book, {})
			assert.equal(2, #list)
			assert.equal("Gank", list[1].target)
			assert.equal("Fel", list[1].claimer)
			assert.equal(T + 200, list[1].at)
			assert.same({ gank }, list[1].rows)
			assert.equal("Stabby", list[2].target)
			assert.equal("Zed", list[2].claimer)
			assert.same({ mine, bob }, list[2].rows)
			assert.equal(list[2].key, V.claim(book, list[2].key).key)
			assert.equal(list[2].key, V.claim(book, B.key("Bob", bob.id)).key)
			assert.equal(list[2].key, V.claim(book, B.key("Fel", mine.id)).key)
			assert.is_nil(V.claim(book, B.key("Bob", open.id)))
			assert.is_nil(V.claim(book, "nope"))
			assert.is_nil(V.claim(book, nil))
			assert.equal(list[1], V.claim(book, list[1].key, list))
		end)

		it("takes the class from a trophy, else your dex", function()
			B.post(book, "Bob", "Gank", T)
			B.claim(book, "Gank", "Zed", T + 5)
			local dex = B.dexEntries({ players = { ["Gank-R"] = { name = "Gank", class = "ROGUE", count = 1 } } })
			assert.equal("ROGUE", V.claims(book, dex)[1].class)
			assert.is_nil(V.claims(book, {})[1].class)
			assert.is_nil(V.claims(book)[1].class)
			B.post(book, "Bob", "Rat", T, nil, { class = "MAGE" })
			B.claim(book, "Rat", "Zed", T + 9)
			assert.equal("MAGE", V.claims(book, dex)[1].class)
		end)
	end)

	describe("My claims", function()
		local function setup()
			local stabby = B.post(book, "Fel", "Stabby", T, nil, { class = "ROGUE" })
			B.claim(book, "Stabby", "Zed", T + 100)
			local rat = B.post(book, "Fel", "Rat", T)
			B.claim(book, "Rat", "Fel", T + 300)
			local bob = B.post(book, "Bob", "Gank", T)
			local amy = B.post(book, "Amy", "Gank", T)
			B.claim(book, "Gank", "Fel", T + 200)
			B.post(book, "Bob", "Other", T)
			B.claim(book, "Other", "Zed", T + 400)
			return stabby, rat, bob, amy
		end

		it("your posted trophies with their claimer, then the ones you claimed for others", function()
			local stabby, rat, bob, amy = setup()
			local rows = V.mineRows(book, "Fel", B.key("Bob", bob.id), V.claims(book, {}), COLORS)
			assert.same({
				"BOUNTIES YOU POSTED|2 claimed", "Rat|you", "Stabby|Zed", "|", "BOUNTIES YOU CLAIMED|2", "Gank|for Amy",
				"Gank|for Bob",
			}, texts(rows))
			assert.is_true(rows[1].header)
			assert.equal(C.ACCENT, rows[2].rightColor)
			assert.equal(C.MUTED, rows[3].rightColor)
			assert.equal("fff569", rows[3].color)
			assert.equal(C.TEXT, rows[2].color)
			assert.equal(V.GAP_H, rows[4].height)
			assert.is_nil(rows[4].value)
			assert.is_true(rows[5].header)
			assert.equal(B.key("Fel", rat.id), rows[2].value)
			assert.equal(B.key("Fel", stabby.id), rows[3].value)
			assert.equal(B.key("Amy", amy.id), rows[6].value)
			assert.equal(B.key("Bob", bob.id), rows[7].value)
			assert.is_true(rows[7].selected)
			assert.is_falsy(rows[6].selected)
			assert.equal(4, V.mineCount(book, "Fel"))
		end)

		it("a header whose list is empty still shows", function()
			B.post(book, "Fel", "Stabby", T)
			B.claim(book, "Stabby", "Zed", T + 100)
			assert.same({ "BOUNTIES YOU POSTED|1 claimed", "Stabby|Zed", "|", "BOUNTIES YOU CLAIMED|0" },
				texts(V.mineRows(book, "Fel", nil, V.claims(book, {}), COLORS)))
			book = B.normalise(nil)
			B.post(book, "Bob", "Gank", T)
			B.claim(book, "Gank", "Fel", T + 100)
			assert.same({ "BOUNTIES YOU POSTED|0 claimed", "|", "BOUNTIES YOU CLAIMED|1", "Gank|for Bob" },
				texts(V.mineRows(book, "Fel", nil, V.claims(book, {}), COLORS)))
		end)

		it("a row takes its claim's class, so the row and its story agree", function()
			B.post(book, "Bob", "Stabby", T, nil, { class = "ROGUE" })
			B.post(book, "Fel", "Stabby", T + 1)
			B.claim(book, "Stabby", "Zed", T + 100)
			local claims = V.claims(book, {})
			assert.equal("ROGUE", claims[1].class)
			assert.equal("fff569", V.mineRows(book, "Fel", nil, claims, COLORS)[2].color)
			local dex = B.dexEntries({ players = { ["Gank-R"] = { name = "Gank", class = "ROGUE", count = 1 } } })
			B.post(book, "Fel", "Gank", T)
			B.claim(book, "Gank", "Zed", T + 200)
			assert.equal("fff569", V.mineRows(book, "Fel", nil, V.claims(book, dex), COLORS)[2].color)
		end)

		it("cuts long names on the right", function()
			B.post(book, "Fel", "Stabby", T)
			B.claim(book, "Stabby", "Abcdefghijklmn Opq", T + 100)
			B.post(book, "Abcdefghijklmn Opq", "Gank", T)
			B.claim(book, "Gank", "Fel", T + 200)
			local rows = V.mineRows(book, "Fel", nil, V.claims(book, {}), COLORS)
			assert.equal("Abcdefghijk\226\128\166", rows[2].right)
			assert.equal("for Abcdefghijk\226\128\166", rows[5].right)
		end)

		it("with neither, one note", function()
			B.post(book, "Bob", "Gank", T)
			B.claim(book, "Gank", "Zed", T + 100)
			local rows = V.mineRows(book, "Fel", nil, V.claims(book, {}), COLORS)
			assert.same({ { text = "None of your bounties has been claimed yet, and you have claimed none.", color = C.MUTED,
				wrap = true } }, rows)
			assert.equal(0, V.mineCount(book, "Fel"))
		end)
	end)

	describe("reasons", function()
		it("shows only what follows a stored kill count at the start of a reason", function()
			assert.is_nil(V.shownReason("killed you \195\1513"))
			assert.is_nil(V.shownReason("killed you \195\1513  "))
			assert.equal("camper", V.shownReason("killed you \195\1513 - camper"))
			assert.equal("camps", V.shownReason("killed you \195\15112: camps"))
			assert.equal("on the boat", V.shownReason("killed you \195\1513, on the boat"))
			assert.equal("boat", V.shownReason("killed you \195\1513 \226\128\147 boat"))
			assert.equal("ganker", V.shownReason("killed you \195\1513 ganker"))
			assert.equal("Spy: killed you \195\1513", V.shownReason("Spy: killed you \195\1513"))
			assert.equal("he killed you \195\1513", V.shownReason("he killed you \195\1513"))
			assert.equal("killed you twice", V.shownReason("killed you twice"))
			assert.is_nil(V.shownReason(nil))
			assert.is_nil(V.shownReason(""))
		end)

		it("a suggestion of SoulDex's own posts no reason unless one is typed", function()
			local own = { name = "Gank", source = "fights", reason = "killed you \195\1512" }
			local spy = { name = "Rat", source = "spy", reason = "Spy: Kill on Sight" }
			assert.is_nil(V.suggestionReason(own, nil))
			assert.equal("typed", V.suggestionReason(own, "typed"))
			assert.equal("Spy: Kill on Sight", V.suggestionReason(spy, nil))
			assert.equal("typed", V.suggestionReason(spy, "typed"))
		end)
	end)

	describe("the player panel", function()
		local names = { ROGUE = "Rogue" }

		it("only that player: name, about, who wants it with kills and reasons, dex", function()
			B.post(book, "Bob", "Stabby", T, "camped the boat")
			B.post(book, "Fel", "Stabby", T + 86400, "killed you \195\1513").kills = 3
			local entry = { name = "Stabby", class = "ROGUE", race = "Orc", lastLevel = 38, guild = "Knives", count = 3 }
			local g = V.pick(book, "Stabby", "Fel", {})
			local lines = V.playerLines(g, "Fel", entry, fmt, COLORS, names)
			assert.same({ text = "Stabby", color = "fff569", big = true }, lines[1])
			assert.same({ text = "Level 38 Orc Rogue \194\183 <Knives>", color = C.MUTED, wrap = true }, lines[2])
			assert.is_true(lines[3].hr)
			assert.same({ text = "WANTED BY", color = C.HEADER, header = true }, lines[4])
			assert.same({ text = "You \194\183 " .. day(T + 86400), color = C.TEXT, right = "killed you \195\1513",
				rightColor = C.MUTED }, lines[5])
			assert.same({ text = "Bob \194\183 " .. day(T), color = C.TEXT }, lines[6])
			assert.same({ text = "camped the boat", color = C.FLAVOUR, wrap = true }, lines[7])
			assert.is_true(lines[8].hr)
			assert.same({ text = "In your dex", color = C.MUTED, right = "\195\1513", rightColor = C.GOOD }, lines[9])
			assert.equal(9, #lines)
		end)

		it("the fixed top row's status: open, Most Wanted or claimed", function()
			B.post(book, "Bob", "Stabby", T)
			local text, color = V.status(V.pick(book, "Stabby", "Fel", {}))
			assert.equal("open", text)
			assert.equal(C.ACCENT, color)
			B.post(book, "Bob", "Gank", T).kills = 1
			B.post(book, "Zed", "Gank", T).kills = 1
			text, color = V.status(V.pick(book, "Gank", "Fel", {}))
			assert.equal("Most Wanted", text)
			assert.equal(C.ACCENT, color)
			B.claim(book, "Stabby", "Zed", T + 5)
			text, color = V.status(V.claims(book)[1])
			assert.equal("claimed", text)
			assert.equal(C.DIM, color)
		end)

		it("a Most Wanted player says how many warlocks it killed", function()
			B.post(book, "Bob", "Stabby", T, nil, { level = 40, guild = "Old" }).kills = 3
			B.post(book, "Zed", "Stabby", T + 5, nil, { level = 41, race = "Troll" }).kills = 4
			B.post(book, "Amy", "Stabby", T + 9)
			local g = V.pick(book, "Stabby", "Fel", {})
			local lines = V.playerLines(g, "Fel", nil, fmt, COLORS, names)
			assert.same({ text = "Stabby", color = C.WHITE, big = true }, lines[1])
			assert.equal("Level 41 Troll \194\183 <Old>", lines[2].text)
			assert.same({ text = "Killed 2 warlocks, 7 times in all", color = C.MUTED }, lines[3])
			assert.is_true(lines[4].hr)
			assert.equal("Amy \194\183 " .. day(T + 9), lines[6].text)
			assert.is_nil(lines[6].right)
			assert.same({
				text = "Zed \194\183 " .. day(T + 5), color = C.TEXT, right = "killed \195\1514", rightColor = C.MUTED,
			}, lines[7])
			assert.same({ text = "In your dex", color = C.MUTED, right = "not yet", rightColor = C.DIM }, lines[#lines])
		end)

		it("leaves the about line out when nothing is known", function()
			B.post(book, "Bob", "Stabby", T)
			local lines = V.playerLines(V.pick(book, "Stabby", "Fel", {}), "Fel", nil, fmt, COLORS, names)
			assert.is_true(lines[2].hr)
			assert.same({ text = "Bob \194\183 " .. day(T), color = C.TEXT }, lines[4])
			assert.equal(6, #lines)
		end)
	end)

	describe("the story panel", function()
		local names = { ROGUE = "Rogue" }

		it("a claimed soul: who claimed it, who wanted it and why, your dex", function()
			local bob = B.post(book, "Bob", "Stabby", T, "camper", { class = "ROGUE", level = 40 })
			bob.kills = 2
			B.post(book, "Fel", "Stabby", T + 10).kills = 1
			B.claim(book, "Stabby", "Zed", T + 86400)
			local lines = V.storyLines(V.claims(book, {})[1], "Fel", nil, fmt, COLORS, names)
			assert.same({ text = "Stabby", color = "fff569", big = true, right = "claimed", rightColor = C.DIM }, lines[1])
			assert.same({ text = "Level 40 Rogue", color = C.MUTED, wrap = true }, lines[2])
			assert.is_true(lines[3].hr)
			assert.same({ text = "CLAIMED BY", color = C.HEADER, header = true }, lines[4])
			assert.same({ text = "Zed", color = C.TEXT, right = day(T + 86400), rightColor = C.MUTED }, lines[5])
			assert.is_true(lines[6].hr)
			assert.same({ text = "WAS WANTED BY", color = C.HEADER, header = true }, lines[7])
			assert.same({ text = "You \194\183 " .. day(T + 10), color = C.TEXT, right = "killed you \195\1511",
				rightColor = C.MUTED }, lines[8])
			assert.same({ text = "Bob \194\183 " .. day(T), color = C.TEXT, right = "killed \195\1512", rightColor = C.MUTED },
				lines[9])
			assert.same({ text = "camper", color = C.FLAVOUR, wrap = true }, lines[10])
			assert.is_true(lines[11].hr)
			assert.same({ text = "In your dex", color = C.MUTED, right = "not yet", rightColor = C.DIM }, lines[12])
			assert.equal(12, #lines)
		end)

		it("your own claim reads You, and beside a back button 'claimed' leaves the name line", function()
			B.post(book, "Bob", "Gank", T)
			B.claim(book, "Gank", "Fel", T + 5)
			local lines = V.storyLines(V.claims(book, {})[1], "Fel", nil, fmt, COLORS, names, true)
			assert.same({ text = "Gank", color = C.WHITE, big = true }, lines[1])
			assert.is_true(lines[2].hr)
			assert.same({ text = "You", color = C.ACCENT, right = day(T + 5), rightColor = C.MUTED }, lines[4])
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

		it("a hunter's souls, newest first, one clickable row per soul", function()
			B.post(book, "Bob", "One", T)
			B.post(book, "Amy", "One", T)
			B.post(book, "Bob", "Two", T, nil, { class = "ROGUE" })
			B.post(book, "Bob", "Other", T)
			B.claim(book, "One", "Zed", T + 86400)
			B.claim(book, "Two", "Zed", T + 3 * 86400)
			B.claim(book, "Other", "Amy", T + 2 * 86400)
			local claims = V.claims(book, {})
			local lines = V.hunterLines(book, "Zed", "Fel", claims, fmt, COLORS)
			assert.same({ text = "Zed", color = C.WHITE, big = true }, lines[1])
			assert.same({ text = "3 bounties claimed", color = C.MUTED }, lines[2])
			assert.is_true(lines[3].hr)
			assert.same({ text = "SOULS TAKEN", color = C.HEADER, header = true, right = "click one for its story" }, lines[4])
			assert.equal("Two", lines[5].text)
			assert.equal("fff569", lines[5].color)
			assert.equal(day(T + 3 * 86400), lines[5].right)
			assert.equal(C.MUTED, lines[5].rightColor)
			assert.equal("Two", V.claim(book, lines[5].value, claims).target)
			assert.equal("One", lines[6].text)
			assert.equal(C.TEXT, lines[6].color)
			assert.equal(6, #lines)
			assert.equal("1 bounty claimed", V.hunterLines(book, "Amy", "Fel", claims, fmt, COLORS)[2].text)
			assert.equal(C.ACCENT, V.hunterLines(book, "Zed", "Zed", claims, fmt, COLORS)[1].color)
		end)
	end)

	describe("the add panel", function()
		local rows = {
			{ name = "Stabby", class = "ROGUE", reason = "killed you \195\1513", when = 9, source = "fights" },
			{ name = "Gank", source = "spy" },
		}

		it("the name box's hint, and its question about your target", function()
			assert.equal("Name, or empty to use your target", V.nameHint(nil))
			assert.equal("Post Stabby? Click again", V.nameHint("Stabby"))
		end)

		it("a note, a rule, then the suggestions; a click arms a row, which then asks again", function()
			local out = V.suggestionRows(rows, nil, COLORS)
			assert.same({ text = "Whoever takes their soul with a Soul Shard claims the bounty.", color = C.MUTED,
				wrap = true }, out[1])
			assert.is_true(out[2].hr)
			assert.same({ text = "SUGGESTIONS", color = C.HEADER, header = true, right = "click twice to post" }, out[3])
			assert.same({ text = "Stabby", color = "fff569", right = "killed you \195\1513", rightColor = C.MUTED,
				value = "Stabby" }, out[4])
			assert.same({ text = "Gank", color = C.TEXT, right = "", rightColor = C.MUTED, value = "Gank" }, out[5])
			local armed = V.suggestionRows(rows, "Stabby", COLORS)
			assert.same({ text = "Post a bounty on Stabby?", color = C.ACCENT, right = "click again", rightColor = C.ACCENT,
				value = "Stabby", selected = true }, armed[4])
			assert.equal("Gank", armed[5].text)
		end)

		it("cuts a long reason short so the name keeps its room", function()
			assert.equal("", V.shortReason(nil))
			assert.equal("Spy: Kill on Sight", V.shortReason("Spy: Kill on Sight"))
			assert.equal("Spy KoS: camped my co\226\128\166", V.shortReason("Spy KoS: camped my corpse twice"))
			assert.equal("Naughty: ninja looted\226\128\166", V.shortReason("Naughty: ninja looted the sword"))
			assert.equal(string.rep("\195\169", 21) .. "\226\128\166", V.shortReason(string.rep("\195\169", 30)))
			local long = { { name = "Gank", reason = "Spy KoS: camped my corpse twice" } }
			assert.equal("Spy KoS: camped my co\226\128\166", V.suggestionRows(long, nil, COLORS)[4].right)
		end)

		it("says so when there is nobody to suggest", function()
			local out = V.suggestionRows({}, nil, COLORS)
			assert.equal(4, #out)
			assert.equal("Nobody has killed you lately. As if mortals could.", out[4].text)
		end)

		it("finds a suggestion by name", function()
			assert.same(rows[1], V.suggestion(rows, "Stabby"))
			assert.is_nil(V.suggestion(rows, "Nobody"))
		end)

		it("its header, and the notes of an empty right side", function()
			assert.same({ text = "ADD A BOUNTY", color = C.HEADER, header = true }, V.addHeader())
			assert.same({ text = "Pick one to see its story.", color = C.MUTED, wrap = true }, V.pickNote())
			assert.same({ text = "Pick a warlock to see the souls they took.", color = C.MUTED, wrap = true },
				V.hunterNote(true))
			assert.same({ text = "Nothing to show until a bounty is claimed.", color = C.MUTED, wrap = true },
				V.hunterNote(false))
		end)

		it("points to where everyone's claims are ranked", function()
			assert.same({ text = "Everyone's claims are ranked on Leaderboard \226\128\186 Bounties.", color = C.MUTED,
				wrap = true }, V.footer())
		end)
	end)
end)
