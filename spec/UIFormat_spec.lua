describe("UIFormat", function()
	local F, nsBase

	before_each(function()
		nsBase = LoadAddonFile("src/Rarity.lua", LoadAddonFile("src/Themes.lua"))
		F = LoadAddonFile("src/UIFormat.lua", LoadAddonFile("src/Browse.lua", LoadAddonFile("src/View.lua", nsBase))).UIFormat
	end)

	describe("applyTheme", function()
		it("starts on Soul Shard and refills the same colour table", function()
			local C = F.COLORS
			assert.equal("9dff3a", C.ACCENT)
			assert.truthy(F.MARKS.ACCENT_STAR:find(":157:255:58|t", 1, true))
			assert.equal("ember", F.applyTheme("ember"))
			assert.equal(C, F.COLORS)
			assert.equal("ff7a1a", C.ACCENT)
			assert.equal("9a3022", C.BORDER)
			assert.truthy(F.MARKS.ACCENT_STAR:find(":255:122:26|t", 1, true))
			assert.equal("3" .. F.MARKS.ACCENT_STAR .. " \195\1512", F.masteryCount(3, 2))
		end)

		it("keeps the rarity colours in every theme", function()
			F.applyTheme("shadow")
			assert.equal("ffd25a", F.COLORS.ELITE)
			assert.equal("ff9a5a", F.COLORS.BOSS)
		end)

		it("takes the default theme for an unknown id", function()
			F.applyTheme("ember")
			assert.equal("soulshard", F.applyTheme("gone"))
			assert.equal("6b4fa0", F.COLORS.BORDER)
		end)
	end)

	local function texts(lines)
		local out = {}
		for i, line in ipairs(lines) do
			if line.hr then
				out[i] = "--"
			elseif line.right then
				out[i] = line.text .. " | " .. line.right
			else
				out[i] = line.text
			end
		end
		return out
	end

	local function stamp(y, m, d)
		return os.time({ year = y, month = m, day = d, hour = 12 })
	end

	describe("helpers", function()
		it("formats coordinates to one decimal, nil when missing", function()
			assert.equal("26.4, 89.1", F.coordsText(26.43, 89.08))
			assert.equal("5.0, 0.0", F.coordsText(5, 0))
			assert.is_nil(F.coordsText(nil, 3))
			assert.is_nil(F.coordsText(3, nil))
		end)

		it("formats dates without a leading zero, nil when missing", function()
			assert.equal("3 Nov 26", F.dateText(stamp(2026, 11, 3), os.date))
			assert.equal("19 Dec 25", F.dateText(stamp(2025, 12, 19), os.date))
			assert.is_nil(F.dateText(nil, os.date))
		end)

		it("titles a browsed dex: the full name, or the first name and when a saved copy is from", function()
			local now = stamp(2026, 11, 18)
			assert.equal("Psepsis Doomchov", F.browseTitle("Psepsis Doomchov", nil, now, os.date))
			assert.equal("Psepsis \194\183 saved today", F.browseTitle("Psepsis Doomchov", now, now, os.date))
			assert.equal("Bob \194\183 saved 3 Nov 26", F.browseTitle("Bob", stamp(2026, 11, 3), now, os.date))
		end)

		it("joins only the parts that exist", function()
			assert.equal("a · c", F.join({ "a", nil, "c" }, " · ", 3))
			assert.equal("b", F.join({ nil, "b", "" }, " ", 3))
			assert.is_nil(F.join({ nil, nil }, " ", 2))
		end)

		it("turns hex into 0..1 colours", function()
			local r, g, b = F.hexRGB("ff8000")
			assert.equal(1, r)
			assert.is_true(math.abs(g - 128 / 255) < 1e-9)
			assert.equal(0, b)
		end)

		it("makes class hex from RAID_CLASS_COLORS-shaped tables", function()
			local colors = { ROGUE = { r = 1, g = 0.96, b = 0.41 } }
			assert.equal("fff569", F.classHex("ROGUE", colors))
			assert.is_nil(F.classHex("MAGE", colors))
			assert.is_nil(F.classHex("ROGUE", nil))
		end)

		it("decides which lists keep their scroll for each redraw", function()
			assert.same({ true, false }, { F.keepScroll("select") })
			assert.same({ true, true }, { F.keepScroll("refresh") })
			assert.same({ false, false }, { F.keepScroll("tab") })
			assert.same({ false, false }, { F.keepScroll("open") })
			assert.same({ false, false }, { F.keepScroll(nil) })
		end)

		it("keeps a valid selection, else picks the first", function()
			local rows = { { header = "X" }, { place = "A" }, { place = "B" } }
			assert.equal("B", F.pick(rows, "place", "B"))
			assert.equal("A", F.pick(rows, "place", "Gone"))
			assert.equal("A", F.pick(rows, "place", nil))
			assert.is_nil(F.pick({}, "place", "A"))
		end)
	end)

	describe("list rows", function()
		it("hides a folded continent's zones and marks its header", function()
			local rows = F.placeRows({
				{ header = "Eastern Kingdoms" },
				{ place = "Elwynn Forest", count = 2 },
				{ header = "Kalimdor" },
				{ place = "Durotar", count = 1 },
			}, "Durotar", 3, function(group) return group == "Kalimdor" end)
			assert.same({ "All zones | 3", "- EASTERN KINGDOMS", "Elwynn Forest | 2", "+ KALIMDOR" }, texts(rows))
		end)

		it("lists the Show menu with counts and the current choice", function()
			local rows = F.showMenuRows({ "all", "named", "elite" }, "named", { all = 9, named = 2, elite = 0 })
			assert.same({ "All | 9", "Named | 2", "Elites | 0" }, texts(rows))
			assert.is_true(rows[2].selected)
			assert.equal("elite", rows[3].value)
		end)

		it("draws places with headers and the selection", function()
			local rows = F.placeRows({
				{ header = "Eastern Kingdoms" },
				{ place = "Elwynn Forest", count = 2 },
				{ place = "Westfall", count = 1 },
			}, "Westfall", 3)
			assert.same({ "All zones | 3", "- EASTERN KINGDOMS", "Elwynn Forest | 2", "Westfall | 1" }, texts(rows))
			assert.is_true(rows[2].header)
			assert.same({ fold = "Eastern Kingdoms" }, rows[2].value)
			assert.is_false(rows[3].selected)
			assert.is_true(rows[4].selected)
			assert.equal("Westfall", rows[4].value)
		end)

		it("starts the places with an All row holding the total", function()
			local places = { { place = "A", count = 2 }, { place = "B", count = 5 } }
			local out = F.placeRows(places, "*", 7)
			assert.equal("All zones", out[1].text)
			assert.equal("7", out[1].right)
			assert.equal("*", out[1].value)
			assert.is_true(out[1].selected)
			assert.is_false(out[2].selected)
			assert.is_false(out[3].selected)
		end)

		it("has no All row without places", function()
			assert.same({}, F.placeRows({}, "*", 0))
			assert.is_nil(F.pick({}, "place", "*"))
		end)

		it("starts the classes with an All row", function()
			local rows = F.classRows({ { class = "ROGUE", count = 6 } }, "*", {}, { ROGUE = "Rogue" }, 9)
			assert.same({ "All classes | 9", "Rogue | 6" }, {
				rows[1].text .. " | " .. rows[1].right, rows[2].text .. " | " .. rows[2].right })
			assert.equal("*", rows[1].value)
			assert.is_true(rows[1].selected)
			assert.is_nil(rows[2].rightColor)
		end)

		it("guild rows: All guilds first, No guild muted", function()
			local rows = F.guildRows({ { guild = "Zeal", count = 2 }, { guild = nsBase.View.NO_GUILD, count = 1 } }, "Zeal", 3)
			assert.equal("All guilds", rows[1].text)
			assert.equal("3", rows[1].right)
			assert.equal("*", rows[1].value)
			assert.is_false(rows[1].selected)
			assert.same({ text = "Zeal", color = F.COLORS.TEXT, right = "2", value = "Zeal", selected = true }, rows[2])
			assert.equal("No guild", rows[3].text)
			assert.equal(F.COLORS.MUTED, rows[3].color)
			assert.equal(nsBase.View.NO_GUILD, rows[3].value)
			assert.same({}, F.guildRows({}, nil, 0))
		end)

		it("player rows take class colours when given them", function()
			local colors = { ROGUE = { colorStr = "fffff569", r = 1, g = 0.96, b = 0.41 } }
			local row = F.playerRows({ { key = "Stab-R", name = "Stab", class = "ROGUE", count = 1 } }, colors)[1]
			assert.equal(F.classHex("ROGUE", colors), row.color)
			assert.equal(F.COLORS.TEXT, F.playerRows({ { key = "Stab-R", name = "Stab", class = "ROGUE", count = 1 } })[1].color)
		end)

		it("labels the Group button", function()
			assert.equal("Group: Class", F.toolLabel("group", "class"))
			assert.equal("Group: Guild", F.toolLabel("group", "guild"))
		end)

		it("colours compared mob rows by side", function()
			local rows = F.mobRows({
				{ name = "A", count = 1, side = "missing" },
				{ name = "B", count = 1, side = "mine" },
				{ name = "C", count = 1, side = "shared" },
			})
			assert.equal(F.COLORS.GOOD, rows[1].color)
			assert.equal("A", rows[1].value)
			assert.equal(F.MINE, rows[2].color)
			assert.is_nil(rows[2].value)
			assert.equal(F.COLORS.TEXT, rows[3].color)
			assert.equal("C", rows[3].value)
		end)

		it("colours compared player rows by side", function()
			local rows = F.playerRows({
				{ key = "a", name = "A", count = 1, side = "missing" },
				{ key = "b", name = "B", count = 1, side = "mine" },
			})
			assert.equal(F.COLORS.GOOD, rows[1].color)
			assert.equal(F.MINE, rows[2].color)
			assert.is_nil(rows[2].value)
		end)

		it("shows the name of a raid creature only the viewer has", function()
			local rows = F.raidMobRows({
				{ name = "Lucifron", boss = true, caught = false, side = "mine", count = 2 },
				{ npcID = 5, caught = false },
			})
			assert.equal("Lucifron " .. F.MARKS.SKULL, rows[1].text)
			assert.equal(F.MINE, rows[1].color)
			assert.is_nil(rows[1].value)
			assert.equal("? ? ?", rows[2].text)
		end)

		it("draws search results with where and count", function()
			local rows = F.findRows({
				{ kind = "mob", value = "Hogger", name = "Hogger", where = "Elwynn Forest +1", count = 12 },
				{ kind = "player", value = "Stab-R", name = "Stab", where = "ROGUE", count = 1 },
				{ kind = "player", value = "Nob-R", name = "Nob", count = 2 },
			}, { ROGUE = "Rogue" })
			assert.equal("Elwynn Forest +1 " .. F.countText(12), rows[1].right)
			assert.same({ kind = "mob", id = "Hogger" }, rows[1].value)
			assert.equal("Rogue " .. F.countText(1), rows[2].right)
			assert.same({ kind = "player", id = "Stab-R" }, rows[2].value)
			assert.equal("player " .. F.countText(2), rows[3].right)
		end)

		it("colours a mob result by its kind, so two kinds of a name tell apart", function()
			local rows = F.findRows({
				{ kind = "mob", value = "Defias Pillager", name = "Defias Pillager", classification = "normal", count = 3 },
				{ kind = "mob", value = "Defias Pillager#elite", name = "Defias Pillager", classification = "elite",
					count = 1 },
			})
			assert.is_nil(rows[1].color)
			assert.equal(nsBase.Rarity.color("elite"), rows[2].color)
			assert.equal("Defias Pillager#elite", rows[2].value.id)
		end)

		it("gives the compare filter's chips with their counts and colours", function()
			local chips = F.compareChips({ all = 201, missing = 61, mine = 87, shared = 140 })
			assert.equal(4, #chips)
			assert.same({ id = "all", text = "Theirs 201" }, chips[1])
			assert.same({ id = "missing", text = "Missing 61", color = F.COLORS.GOOD }, chips[2])
			assert.same({ id = "mine", text = "Only mine 87", color = F.MINE }, chips[3])
			assert.same({ id = "shared", text = "Shared 140" }, chips[4])
		end)

		it("says why a compare filter's list is empty", function()
			assert.equal("You share no souls here yet.", F.compareEmpty("shared").text)
			assert.equal("Nothing here that you're missing.", F.compareEmpty("missing").text)
			assert.equal("Nothing here that only you have.", F.compareEmpty("mine").text)
			assert.equal("Nothing claimed here yet.", F.compareEmpty("all").text)
			assert.equal("Nothing claimed here yet.", F.compareEmpty(nil).text)
		end)

		it("labels the toolbar buttons and the empty list", function()
			assert.equal("Sort: A\226\128\147Z", F.toolLabel("sort", "name"))
			assert.equal("Show: All", F.toolLabel("show", "all", false))
			assert.equal('No soul matching "zz".', F.emptyNote("zz").text)
			assert.equal("Nothing here matches.", F.emptyNote().text)
			assert.truthy(F.emptyNote("a|b").text:find("a||b", 1, true))
		end)

		it("marks elites, rares and bosses, and highlights", function()
			local rows = F.mobRows({
				{ name = "Hogger", count = 2, classification = "elite" },
				{ name = "Mother Fang", count = 1, classification = "rare" },
				{ name = "Kazzak", count = 1, classification = "worldboss" },
				{ name = "Wolf", count = 14, classification = "normal", highlight = true },
			})
			assert.equal("Hogger " .. F.MARKS.STAR, rows[1].text)
			assert.equal("ffd25a", rows[1].color)
			assert.equal("\195\1512", rows[1].right)
			assert.equal("Mother Fang", rows[2].text)
			assert.equal("c0c0c0", rows[2].color)
			assert.equal("Kazzak " .. F.MARKS.SKULL, rows[3].text)
			assert.equal("ff9a5a", rows[3].color)
			assert.equal("7dff6a", rows[4].color)
			assert.equal("Wolf", rows[4].value)
		end)

		it("draws the Unknown soul row muted and not clickable", function()
			local rows = F.mobRows({ { name = "Unknown soul", count = 3, unknown = true } })
			assert.same({ text = "Unknown soul", color = F.COLORS.MUTED, right = "\195\1513" }, rows[1])
			assert.is_nil(rows[1].value)
		end)

		it("names classes in their colours", function()
			local rows = F.classRows({ { class = "ROGUE", count = 6 }, { class = "UNKNOWN", count = 1 } }, "ROGUE",
				{ ROGUE = { r = 1, g = 0.96, b = 0.41 } }, { ROGUE = "Rogue" }, 7)
			assert.same({ "All classes | 7", "Rogue | 6", "Unknown | 1" }, texts(rows))
			assert.equal("fff569", rows[2].color)
			assert.is_true(rows[2].selected)
			assert.equal("UNKNOWN", rows[3].value)
		end)

		it("lists players by key", function()
			local rows = F.playerRows({ { key = "Stab-Realm", name = "Stab", count = 5 } })
			assert.same({ "Stab | \195\1515" }, texts(rows))
			assert.equal("Stab-Realm", rows[1].value)
			local starred = F.playerRows({ { key = "Stab-Realm", name = "Stab", count = 12, stars = 2 } })
			assert.equal("2" .. F.MARKS.ACCENT_STAR .. " \195\15112", starred[1].right)
		end)

		it("shows raid progress or a check when done", function()
			local rows = F.raidRows({
				{ key = "ZG", instanceID = 309, name = "ZG", caught = 3, total = 3, done = true },
				{ key = "MC", instanceID = 409, name = "MC", caught = 1, total = 3, done = false },
			}, "MC")
			assert.equal("MC", rows[2].value)
			assert.equal(F.MARKS.CHECK, rows[1].right)
			assert.equal("7dff6a", rows[1].rightColor)
			assert.equal("1/3", rows[2].right)
			assert.is_true(rows[2].selected)
			assert.is_nil(rows[1].bar)
			assert.equal(1 / 3, rows[2].bar)
		end)

		it("marks a TBD raid and counts what was claimed there", function()
			local rows = F.raidRows({
				{ key = "BD", name = "The Barrow Deeps", caught = 0, total = 0, done = false, tbd = true },
				{ key = "Hyjal", instanceID = 3002, name = "Hyjal Summit", caught = 4, total = 0, done = false, tbd = true },
			}, "BD")
			assert.equal("TBD", rows[1].right)
			assert.equal("4 / ?", rows[2].right)
			assert.is_nil(rows[1].bar)
			assert.is_nil(rows[2].bar)
			assert.equal("BD", rows[1].value)
			assert.is_true(rows[1].selected)
			assert.is_false(rows[2].selected)
		end)

		it("shows a sealed raid with a boss count as claimed / known, muted, with a bar", function()
			local rows = F.raidRows({
				{ key = "BD", name = "The Barrow Deeps", caught = 15, total = 24, done = false, tbd = true },
				{ key = "Hyjal", name = "Hyjal Summit", caught = 0, total = 12, done = false, tbd = true },
				{ key = "X", name = "Full", caught = 9, total = 9, done = false, tbd = true },
			})
			assert.equal("15/24", rows[1].right)
			assert.equal(15 / 24, rows[1].bar)
			assert.equal("0/12", rows[2].right)
			assert.equal("9/9", rows[3].right)
			assert.equal(1, rows[3].bar)
			assert.is_not_nil(rows[1].rightColor)
			assert.equal(rows[1].rightColor, rows[3].rightColor)
		end)

		it("writes the TBD note", function()
			assert.equal("Roster still sealed: 8 bosses wait inside. Every soul you claim here is kept.",
				F.tbdNote({ bossCount = 8 }).text)
			assert.equal("Roster still sealed. Every soul you claim here is kept.", F.tbdNote({}).text)
		end)

		it("hides uncaught raid mobs, keeps boss skulls, and only caught rows click", function()
			local rows = F.raidMobRows({
				{ npcID = 1, name = "Lucifron", boss = true, count = 3, caught = true },
				{ npcID = 2, boss = false, caught = false },
				{ npcID = 3, boss = true, caught = false },
			})
			assert.equal("Lucifron " .. F.MARKS.SKULL, rows[1].text)
			assert.equal(1, rows[1].value)
			assert.equal("? ? ?", rows[2].text)
			assert.equal("4d4360", rows[2].color)
			assert.is_nil(rows[2].value)
			assert.equal("? ? ? " .. F.MARKS.SKULL_DIM, rows[3].text)
			assert.is_nil(rows[3].value)
		end)

		it("shows earned milestones with a date and the rest with progress", function()
			local rows = F.milestoneRows({
				{ id = "a", text = "10 unique souls", earned = stamp(2026, 11, 3), progress = 12, goal = 10 },
				{ id = "b", text = "50 unique souls", progress = 12, goal = 50 },
				{ id = "c", text = "Completed X", progress = 0, goal = 0 },
			}, os.date)
			assert.same({ "10 unique souls | 3 Nov 26", "50 unique souls | 12/50", "Completed X | 0/0" }, texts(rows))
			assert.equal("ffffff", rows[1].color)
			assert.equal("6e6385", rows[2].color)
			assert.is_nil(rows[1].bar)
			assert.equal(12 / 50, rows[2].bar)
			assert.is_nil(rows[3].bar)
		end)

		it("names a milestone in fel green when it has a title", function()
			local rows = F.milestoneRows({
				{
					id = "a", title = "First Harvest", text = "10 unique mobs",
					earned = stamp(2026, 11, 3), progress = 12, goal = 10,
				},
				{ id = "b", title = "Soul Collector", text = "50 unique mobs", progress = 60, goal = 50 },
			}, os.date)
			assert.equal("|cff9dff3aFirst Harvest|r \194\183 10 unique mobs", rows[1].text)
			assert.equal("9a8fb0", rows[1].color)
			assert.equal("Soul Collector \194\183 50 unique mobs", rows[2].text)
			assert.equal("50/50", rows[2].right)
			assert.equal(1, rows[2].bar)
		end)

		it("puts mastery stars in front of a row's count", function()
			assert.equal("3" .. F.MARKS.ACCENT_STAR .. " \195\151212", F.masteryCount(3, 212))
			assert.equal("\195\1514", F.masteryCount(nil, 4))
			assert.equal("\195\1514", F.masteryCount(0, 4))
			local rows = F.mobRows({ { name = "Wolf", count = 30, stars = 2 }, { name = "Boar", count = 1 } })
			assert.equal("2" .. F.MARKS.ACCENT_STAR .. " \195\15130", rows[1].right)
			assert.equal("\195\1511", rows[2].right)
			assert.are_not.equal(F.MARKS.STAR, F.MARKS.ACCENT_STAR)
		end)
	end)

	describe("trophy card", function()
		local function cells(card)
			local out = {}
			for i, c in ipairs(card.cells) do
				out[i] = c.label .. " | " .. c.value
			end
			return out
		end

		it("builds a full mob card", function()
			local card = F.mobCard({
				name = "Hogger", classification = "elite", levelText = "Lv 11", typeText = "Humanoid \194\183 Gnoll",
				creatureType = "Humanoid", flavour = "Loud.", count = 12, first = stamp(2026, 11, 3), myLevel = 12,
				x = 26.4, y = 89.1, last = stamp(2026, 11, 9), points = 7,
				mastery = { stars = 1, count = 12, from = 10, to = 25 },
			}, os.date)
			assert.equal("Hogger", card.title)
			assert.equal("ffd25a", card.color)
			assert.equal("Elite \194\183 Lv 11 Humanoid \194\183 Gnoll", card.sub)
			assert.equal("7 pts", card.badge)
			assert.equal("Loud.", card.quote)
			assert.equal("Interface\\Icons\\Ability_Rogue_Disguise", card.icon)
			assert.same({
				"Claimed | \195\15112", "First | 3 Nov 26 \194\183 Lv 12", "Where | 26.4, 89.1", "Last | 9 Nov 26",
			}, cells(card))
			assert.same({ lit = 1, total = 12, text = "12 / 25 to next star", bar = 2 / 15 }, card.stars)
			assert.equal(F.MARKS.ACCENT_STAR, F.starText(card.stars):sub(1, #F.MARKS.ACCENT_STAR))
		end)

		it("never shows nil for a friend's bare mob, and leaves out what it lacks", function()
			local card = F.mobCard({ name = "Wolf", typeText = "", flavour = "" }, os.date)
			local d = F.DASH
			assert.same({ "Claimed | " .. d, "First | " .. d, "Where | " .. d, "Last | " .. d }, cells(card))
			assert.equal("ffffff", card.color)
			assert.is_nil(card.sub)
			assert.is_nil(card.badge)
			assert.is_nil(card.quote)
			assert.is_nil(card.stars)
			assert.is_nil(card.icon)
			assert.is_nil(F.typeIcon(nil))
			assert.is_nil(F.typeIcon("Aberration"))
			assert.is_nil(F.SHARD_ICON)
		end)

		it("falls back to the place when there are no coordinates (raids), and has no stars for a boss", function()
			local card = F.mobCard({ name = "Lucifron", place = "Molten Core", count = 3, points = 75 }, os.date)
			assert.equal("Where | Molten Core", cells(card)[3])
			assert.is_nil(card.stars)
		end)

		it("a whole-soul card's Where names the most-claimed zone with +N", function()
			local ns = { RaidData = {} }
			for _, file in ipairs({ "Themes", "Rarity", "Raids", "Points", "Dex", "Flavour", "Milestones", "View", "Browse",
				"UIFormat" }) do
				LoadAddonFile("src/" .. file .. ".lua", ns)
			end
			local dex = ns.Dex.new({})
			local function claim(zone, t)
				dex:recordMob({ name = "Wolf", classification = "normal" },
					{ time = t, myLevel = 20, zone = zone, group = "Eastern Kingdoms", x = 10, y = 20 })
			end
			claim("Elwynn Forest", 1000)
			claim("Westfall", 2000)
			claim("Westfall", 2001)
			local card = ns.UIFormat.mobCard(ns.View.mobDetail(dex, "Wolf", nil, true), os.date)
			assert.equal("Where | Westfall +1", cells(card)[3])
			assert.truthy(cells(card)[1]:find("3", 1, true))
		end)

		it("draws the card's stars from the ladder of one per 100 claims", function()
			local ns = { RaidData = {} }
			for _, file in ipairs({ "Themes", "Rarity", "Raids", "Points", "Dex", "Flavour", "Milestones", "View", "Browse",
				"UIFormat" }) do
				LoadAddonFile("src/" .. file .. ".lua", ns)
			end
			local dex = ns.Dex.new({})
			local function claimTimes(n)
				for i = 1, n do
					dex:recordMob({ name = "Wolf", classification = "normal" },
						{ time = 1000 + i, myLevel = 20, zone = "Westfall", group = "Eastern Kingdoms", x = 10, y = 20 })
				end
			end
			claimTimes(650)
			local card = ns.UIFormat.mobCard(ns.View.mobDetail(dex, "Wolf", nil, true), os.date)
			assert.equal(11, card.stars.lit)
			assert.is_nil(card.stars.extra)
			assert.equal("650 / 700 to next star", card.stars.text)
			assert.equal(0.5, card.stars.bar)
			claimTimes(350)
			card = ns.UIFormat.mobCard(ns.View.mobDetail(dex, "Wolf", nil, true), os.date)
			assert.equal(12, card.stars.lit)
			assert.equal(3, card.stars.extra)
			assert.equal("1000 / 1100 to next star", card.stars.text)
		end)

		it("shows stars past the row of twelve as +N", function()
			local card = F.mobCard({ name = "Boar", mastery = { stars = 14, count = 950, from = 900, to = 1000 } })
			assert.equal(12, card.stars.lit)
			assert.equal(2, card.stars.extra)
			assert.truthy(F.starText(card.stars):find(" +2", 1, true))
		end)

		it("builds a player card with its places below", function()
			local card = F.playerCard({
				name = "Stab", class = "ROGUE", levelRace = "Lv 38 Orc", guild = "Knives", count = 5,
				first = stamp(2026, 11, 2), firstLevel = 36, last = stamp(2026, 11, 7), lastLevel = 38, points = 13,
				places = { { zone = "Stranglethorn", x = 1, y = 2, count = 4 }, { zone = "Duskwood", count = 1 } },
			}, os.date, { ROGUE = { r = 1, g = 0.96, b = 0.41 } }, { ROGUE = "Rogue" })
			assert.equal("fff569", card.color)
			assert.equal("Lv 38 Orc Rogue", card.sub)
			assert.equal("13 pts", card.badge)
			assert.equal(F.PLAYER_ICON, card.icon)
			assert.same({
				"Sharded | \195\1515", "Guild | <Knives>", "First | 2 Nov 26 \194\183 Lv 36", "Last | 7 Nov 26 \194\183 Lv 38",
			}, cells(card))
			assert.equal("Stranglethorn", card.lines[1].text)
			assert.equal("1.0, 2.0  \195\1514", card.lines[1].right)
			assert.equal("\195\1511", card.lines[2].right)
			assert.is_nil(card.stars)
			local starred = F.playerCard({
				name = "Stab", levelRace = "", places = {}, mastery = { stars = 2, count = 12, from = 10, to = 25 },
			}, os.date, nil, nil)
			assert.equal(2, starred.stars.lit)
			assert.equal("12 / 25 to next star", starred.stars.text)
			local bare = F.playerCard({ name = "Cid", levelRace = "", places = {} }, os.date, nil, nil)
			assert.is_nil(bare.sub)
			assert.same({}, bare.lines)
			assert.equal("Guild | " .. F.DASH, cells(bare)[2])
		end)
	end)

	it("puts a fought player's fights above their places", function()
		local card = F.playerCard({
			name = "Stab", places = { { zone = "Duskwood", count = 1 } },
			fights = { fights = 7, wins = 4, losses = 2 },
		}, os.date, nil, nil)
		assert.equal("Fights", card.lines[1].text)
		assert.equal("\195\1517  4 won \194\183 2 lost", card.lines[1].right)
		assert.equal("Duskwood", card.lines[2].text)
	end)

	it("lists what is known about a player above their fights, and nothing that is not", function()
		local card = F.playerCard({
			name = "Stab", places = { { zone = "Duskwood", count = 1 } },
			rankTitle = "First Sergeant", rankLevel = 5, title = "the Insane", guildRank = "Officer",
			fights = { fights = 7, wins = 4, losses = 2 }, blows = 3, deaths = 2,
		}, os.date, nil, nil)
		local got = {}
		for i, l in ipairs(card.lines) do
			got[i] = l.text .. " | " .. l.right
		end
		assert.same({
			"Rank | First Sergeant \194\183 rank 5", "Title | the Insane", "Guild rank | Officer",
			"Fights | \195\1517  4 won \194\183 2 lost", "Killing blows | \195\1513", "Killed you | \195\1512",
			"Duskwood | \195\1511",
		}, got)
		assert.equal(F.COLORS.HEADER, card.lines[1].color)
	end)

	it("shows a rank with only a title or only a level, and a title once", function()
		local card = F.playerCard({ name = "Stab", rankTitle = "Scout", title = "Scout", places = {} }, os.date, nil, nil)
		assert.equal(1, #card.lines)
		assert.equal("Scout", card.lines[1].right)
		card = F.playerCard({ name = "Stab", rankLevel = 4, blows = 1, places = {} }, os.date, nil, nil)
		assert.equal("rank 4", card.lines[1].right)
		assert.equal("Killing blows", card.lines[2].text)
		assert.equal(2, #card.lines)
	end)

	describe("milestone groups", function()
		local items = {
			{ id = "a", group = "Mobs", title = "First Harvest", text = "10 mobs", earned = 100, progress = 12, goal = 10 },
			{ id = "b", group = "Mobs", title = "Soul Collector", text = "50 mobs", earned = 900, progress = 60, goal = 50 },
			{ id = "c", group = "Mobs", title = "A Hundred Voices", text = "100 mobs", progress = 60, goal = 100 },
			{ id = "d", group = "Players", title = "First Blood", text = "First player soul", progress = 0, goal = 1 },
		}

		it("puts what is left to earn on top and folds the earned ones away", function()
			local rows = F.milestoneGroups(items, { "Mobs", "Players", "Raids" }, {}, os.date)
			assert.equal("MOBS", rows[1].text)
			assert.equal("2 of 3", rows[1].right)
			assert.truthy(rows[2].text:find("A Hundred Voices", 1, true))
			assert.equal(0.6, rows[2].bar)
			assert.truthy(rows[3].text:find("2 earned", 1, true))
			assert.equal("group:Mobs", rows[3].value)
			assert.equal("show", rows[3].right)
			assert.equal("PLAYERS", rows[4].text)
			assert.equal("0 of 1", rows[4].right)
			assert.equal(5, #rows)
		end)

		it("opens a group's earned milestones, newest first", function()
			local rows = F.milestoneGroups(items, { "Mobs", "Players" }, { Mobs = true }, os.date)
			assert.equal("hide", rows[3].right)
			assert.truthy(rows[4].text:find("Soul Collector", 1, true))
			assert.truthy(rows[5].text:find("First Harvest", 1, true))
			assert.equal("PLAYERS", rows[6].text)
		end)
	end)

	describe("records", function()
		it("says today and yesterday by the local calendar day, like the dates beside them", function()
			local function west(f, t)
				return os.date("!" .. f, t - 8 * 3600)
			end
			local day = 86400
			local now = 100 * day + 2 * 3600
			assert.equal("today", F.whenText(100 * day + 1800, now, west))
			assert.equal("today", F.whenText(99 * day + 23 * 3600, now, west))
			assert.equal("today", F.whenText(99 * day + 8 * 3600, now, west))
			assert.equal("yesterday", F.whenText(99 * day + 8 * 3600 - 1, now, west))
			assert.equal("yesterday", F.whenText(98 * day + 8 * 3600, now, west))
			assert.equal(F.dateText(98 * day + 8 * 3600 - 1, west), F.whenText(98 * day + 8 * 3600 - 1, now, west))
			local early = 99 * day + 8 * 3600 + 60
			assert.equal("yesterday", F.whenText(early - 120, early, west))
			assert.equal("yesterday", F.whenText(early - 60 - day, early, west))
			assert.equal(F.dateText(early - 61 - day, west), F.whenText(early - 61 - day, early, west))
			local newYear = os.time({ year = 2026, month = 1, day = 1, hour = 9 })
			assert.equal("yesterday", F.whenText(newYear - 12 * 3600, newYear, os.date))
			assert.is_nil(F.whenText(nil, now, west))
			assert.equal(F.dateText(now, west), F.whenText(now, nil, west))
		end)

		it("words each record", function()
			local now = 86400 * 100 + 50
			local lines = F.recordLines({
				{ label = "Most claimed", text = "Wolf \195\15114" },
				{ label = "Nemesis", name = "Stab", count = 5, class = "ROGUE" },
				{ label = "Rarest trophy", name = "Ragnaros", classification = "worldboss" },
				{ label = "Latest", name = "Boar", time = now - 10 },
				{ label = "Latest", name = "Boar", time = now - 86400 },
				{ label = "Best day", souls = 41, time = stamp(2026, 11, 9) },
				{ label = "Best day" },
			}, now, os.date, { ROGUE = { r = 1, g = 0.96, b = 0.41 } })
			assert.equal("Wolf \195\15114", lines[1].right)
			assert.equal("Stab \195\1515", lines[2].right)
			assert.equal("fff569", lines[2].rightColor)
			assert.equal("ff9a5a", lines[3].rightColor)
			assert.equal("Boar \194\183 today", lines[4].right)
			assert.equal("Boar \194\183 yesterday", lines[5].right)
			assert.equal("41 souls \194\183 9 Nov 26", lines[6].right)
			assert.equal(F.DASH, lines[7].right)
		end)

		it("the browsing banner names the friend and points at the tabs", function()
			assert.equal("Browsing Ann Bell's dex \194\183 pick a tab", F.browseBanner("Ann Bell"))
		end)

		it("the Me tab carries a browsed friend's first name; other tabs keep theirs", function()
			assert.equal("Me", F.tabLabel("Me", nil))
			assert.equal("Ann", F.tabLabel("Me", "Ann Bell"))
			assert.equal("Ann", F.tabLabel("Me", "Ann-Argent Dawn"))
			assert.equal("Mobs", F.tabLabel("Mobs", "Ann Bell"))
			assert.equal("Me", F.tabLabel("Me", ""))
			assert.equal("Me", F.tabLabel("Me", " Bell"))
		end)

		it("a long first name is cut to fit, by characters, ending in an ellipsis", function()
			assert.equal(10, F.TAB_NAME_MAX)
			assert.equal("Abcdefghij", F.tabLabel("Me", "Abcdefghij Bell"))
			assert.equal("Abcdefghi\226\128\166", F.tabLabel("Me", "Abcdefghijk"))
			local long = string.rep("\195\137", 11)
			assert.equal(string.rep("\195\137", 9) .. "\226\128\166", F.tabLabel("Me", long))
		end)

		it("tabs get their label plus 14 px, at least 34 px, when the row fits", function()
			assert.same({ 34, 38, 62 }, F.tabWidths({ 12, 24, 47.2 }, 200, 2))
		end)

		it("tabs that would not fit lose padding until they do, down to 6 px", function()
			local widths = F.tabWidths({ 10, 50, 50 }, 150, 2)
			assert.same({ 28, 58, 58 }, widths)
			assert.is_true(widths[1] + widths[2] + widths[3] + 4 <= 150)
			assert.same({ 26, 106, 106 }, F.tabWidths({ 10, 100, 100 }, 100, 2))
		end)

		it("a class record shows the game's class name in the class's colour", function()
			local colors = { ROGUE = { r = 1, g = 0.96, b = 0.41 } }
			local records = {
				{ label = "Most claimed class", class = "ROGUE", count = 31, isClass = true },
				{ label = "Least claimed class" },
			}
			local lines = F.recordLines(records, 0, os.date, colors, { ROGUE = "Schurke" })
			assert.equal("Schurke \195\15131", lines[1].right)
			assert.equal("fff569", lines[1].rightColor)
			assert.equal(F.DASH, lines[2].right)
			assert.equal("Rogue \195\15131", F.recordLines(records, 0, os.date, colors)[1].right)
		end)
	end)
end)
