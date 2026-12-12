describe("BlackBook", function()
	local ns, B, book
	local T = 1800000000

	before_each(function()
		ns = {}
		LoadAddonFile("src/Friends.lua", ns)
		LoadAddonFile("src/BlackBook.lua", ns)
		B = ns.BlackBook
		book = B.normalise(nil)
	end)

	local function count(t)
		local n = 0
		for _ in pairs(t) do
			n = n + 1
		end
		return n
	end

	describe("names and reasons", function()
		it("stores one spelling of a name and drops the realm", function()
			assert.equal("Stabby", B.cleanName("  stabby-Firemaw "))
			assert.equal("Forgot Shards", B.cleanName("forgot  shards"))
			assert.equal("\195\137lise", B.cleanName("\195\169LISE"))
		end)

		it("drops the realm before trimming, so a space before the dash leaves no trailing space", function()
			assert.equal("Stabby", B.cleanName("Stabby -Realm"))
			assert.equal("Stabby", B.cleanName(" stabby - Realm "))
			assert.equal("Forgot Shards", B.cleanName("forgot shards -Realm"))
			assert.is_nil(B.cleanName(" -Realm"))
		end)

		it("refuses anything that is not a plain character name", function()
			for _, bad in ipairs({ "", "  ", "a|cff", "two more words", "Bob2", "a\tb", "a\nb", "{rt8}", "x:y", 42,
				string.rep("a", 49) }) do
				assert.is_nil(B.cleanName(bad), tostring(bad))
			end
			assert.is_nil(B.cleanName(nil))
		end)

		it("cleans a reason: no pipes, tabs, newlines, control bytes or braces; trimmed; 40 bytes", function()
			assert.equal("ganked me at the boat", B.cleanReason("  ganked me\tat the boat\n"))
			assert.equal("rt8 cffbad", B.cleanReason("{rt8} |cffbad\1"))
			assert.is_nil(B.cleanReason("  \t "))
			assert.is_nil(B.cleanReason("||"))
			assert.is_nil(B.cleanReason(nil))
			assert.is_nil(B.cleanReason(12))
			assert.equal(40, #B.cleanReason(string.rep("x", 60)))
		end)

		it("never cuts a reason in the middle of a letter", function()
			local text = string.rep("x", 39) .. "\195\169"
			assert.equal(string.rep("x", 39), B.cleanReason(text))
		end)
	end)

	describe("posting", function()
		it("posts a bounty with an id, the poster and the time", function()
			local b = B.post(book, "Fel", "stabby-Realm", T, " camped the flight path ")
			assert.equal("Stabby", b.target)
			assert.equal("Fel", b.poster)
			assert.equal(T, b.posted)
			assert.equal("camped the flight path", b.reason)
			assert.equal(T - B.EPOCH, b.id)
			assert.equal(b, book.list[B.key("Fel", b.id)])
			assert.is_nil(b.claimedBy)
		end)

		it("gives two bounties posted in one second different ids", function()
			local a = B.post(book, "Fel", "Stabby", T)
			local b = B.post(book, "Fel", "Gank", T)
			assert.is_true(b.id > a.id)
			assert.equal(2, count(book.list))
		end)

		it("keeps ids rising when the clock went back", function()
			local a = B.post(book, "Fel", "Stabby", T)
			local b = B.post(book, "Fel", "Gank", T - 500)
			assert.equal(a.id + 1, b.id)
		end)

		it("refuses a bad name, yourself, and a second open bounty on one name", function()
			assert.same({ nil, "name" }, { B.post(book, "Fel", "B0b", T) })
			assert.same({ nil, "self" }, { B.post(book, "Fel", "fel", T) })
			assert.is_truthy(B.post(book, "Fel", "Stabby", T))
			assert.same({ nil, "duplicate" }, { B.post(book, "Fel", "STABBY-Other", T + 5) })
		end)

		it("lets two posters each hold a bounty on the same name", function()
			assert.is_truthy(B.post(book, "Fel", "Stabby", T))
			assert.is_truthy(B.post(book, "Bob", "Stabby", T))
			assert.equal(2, #B.openFor(book, "stabby"))
		end)

		it("stops at 15 open bounties, and counts only open ones of your own", function()
			local names = "abcdefghijklmnop"
			for i = 1, 15 do
				assert.is_truthy(B.post(book, "Fel", "Target" .. names:sub(i, i), T + i))
			end
			assert.equal(15, B.openCount(book, "Fel"))
			assert.same({ nil, "limit" }, { B.post(book, "Fel", "Targetp", T + 20) })
			assert.is_truthy(B.post(book, "Bob", "Targetp", T + 20))
			B.claim(book, "Targeta", "Bob", T + 30)
			assert.equal(14, B.openCount(book, "Fel"))
			assert.is_truthy(B.post(book, "Fel", "Targetp", T + 40))
		end)

		it("posts the same name again once the old bounty was claimed", function()
			local first = B.post(book, "Fel", "Stabby", T)
			B.claim(book, "Stabby", "Bob", T + 10)
			local again = B.post(book, "Fel", "Stabby", T + 20)
			assert.is_truthy(again)
			assert.are_not.equal(first.id, again.id)
			assert.equal("Bob", first.claimedBy)
			assert.is_nil(again.claimedBy)
		end)

		it("keeps the class a bounty was posted with", function()
			assert.equal("ROGUE", B.post(book, "Fel", "Stabby", T, nil, { class = "ROGUE" }).class)
			assert.is_nil(B.post(book, "Fel", "Gank", T, nil, { class = "not a class" }).class)
		end)

		it("posts with details", function()
			local b = B.post(book, "Me", "Stabby", T, nil, { class = "ROGUE", level = 38, race = "Night Elf", kills = 2 })
			assert.equal("ROGUE", b.class)
			assert.equal(38, b.level)
			assert.equal("Night Elf", b.race)
			assert.equal(2, b.kills)
			assert.is_nil(B.post(book, "Me", "Gank", T).level)
		end)
	end)

	describe("details", function()
		it("keeps valid details and drops bad ones", function()
			local d = B.cleanDetails({ class = "ROGUE", level = 38, race = "Night Elf", guild = "Some|Guild", kills = 2,
				last = T, auto = true })
			assert.same({ class = "ROGUE", level = 38, race = "Night Elf", guild = "SomeGuild", kills = 2, last = T,
				auto = true }, d)
			assert.same({}, B.cleanDetails({ class = "rogue", level = 0, race = "Orc1", guild = "", kills = 0, last = -1,
				auto = "yes" }))
			assert.same({}, B.cleanDetails(nil))
		end)

		it("bounds each field", function()
			assert.equal(255, B.cleanDetails({ level = 255 }).level)
			assert.is_nil(B.cleanDetails({ level = 256 }).level)
			assert.is_nil(B.cleanDetails({ level = 40.5 }).level)
			assert.equal("Dark Iron Dwarf", B.cleanDetails({ race = "Dark Iron Dwarf" }).race)
			assert.is_nil(B.cleanDetails({ race = "Night  Elf" }).race)
			assert.is_nil(B.cleanDetails({ race = " Orc" }).race)
			assert.is_nil(B.cleanDetails({ race = string.rep("a", 33) }).race)
			assert.equal(48, #B.cleanDetails({ guild = string.rep("g", 60) }).guild)
			assert.is_nil(B.cleanDetails({ kills = 1.5 }).kills)
			assert.is_nil(B.cleanDetails({ auto = false }).auto)
		end)

		it("normalise keeps the detail fields", function()
			local saved = { list = { [B.key("Me", 1)] = {
				id = 1, target = "Stabby", poster = "Me", posted = T, class = "ROGUE", level = 38, race = "Orc",
				guild = "Bad", kills = 3, last = T, auto = true, level2 = 5,
			} } }
			local row = B.normalise(saved).list[B.key("Me", 1)]
			assert.equal(38, row.level)
			assert.same({ id = 1, target = "Stabby", poster = "Me", posted = T, class = "ROGUE", level = 38, race = "Orc",
				guild = "Bad", kills = 3, last = T, auto = true }, row)
		end)

		it("a merged book row keeps class and details", function()
			B.mergeBook(book, "Ann", { { id = 5, target = "Stabby", posted = T, class = "ROGUE", guild = "Bad" } }, T + 1)
			assert.equal("ROGUE", book.list["Ann:5"].class)
			assert.equal("Bad", book.list["Ann:5"].guild)
		end)

		it("the poster's later book replaces reason and details", function()
			B.mergeBook(book, "Ann", { { id = 5, target = "Stabby", posted = T, reason = "a", level = 30, race = "Orc" } },
				T + 1)
			local same = B.mergeBook(book, "Ann", { { id = 5, target = "Stabby", posted = T, reason = "a", level = 30,
				race = "Orc" } }, T + 2)
			assert.equal(0, same.updated)
			local result = B.mergeBook(book, "Ann", { { id = 5, target = "Stabby", posted = T, reason = "b", level = 31 } },
				T + 3)
			local row = book.list["Ann:5"]
			assert.equal("b", row.reason)
			assert.equal(31, row.level)
			assert.is_nil(row.race)
			assert.equal(1, result.updated)
		end)

		it("a claim learned from someone else keeps no details", function()
			local how, c = B.applyClaim(book, { poster = "Ann", id = 5, target = "Stabby", posted = T, claimedBy = "Zed",
				claimedAt = T + 5, class = "ROGUE", level = 38, guild = "Bad", auto = true }, true)
			assert.equal("claimed", how)
			assert.same({ id = 5, target = "Stabby", poster = "Ann", posted = T, claimedBy = "Zed", claimedAt = T + 5 }, c)
		end)
	end)

	describe("an open row for a name", function()
		it("is found without cleaning, scanning twice or building anything", function()
			B.post(book, "Bob", "Stabby", T)
			local claimed = B.post(book, "Bob", "Gank", T)
			B.claim(book, "Gank", "Fel", T + 5)
			assert.is_true(B.hasOpen(book, "Stabby"))
			assert.is_false(B.hasOpen(book, "Gank"))
			assert.is_false(B.hasOpen(book, "Nobody"))
			assert.is_false(B.hasOpen(book, nil))
			assert.is_not_nil(claimed.claimedBy)
		end)
	end)

	describe("filling in what is missing", function()
		it("sets only the fields your own open row lacks", function()
			local b = B.post(book, "Fel", "Stabby", T, nil, { class = "ROGUE", level = 30 })
			local got = B.fill(book, "Fel", "Stabby", { class = "MAGE", level = 40, race = "Orc", guild = "Knives" })
			assert.equal(b, got)
			assert.equal("ROGUE", b.class)
			assert.equal(30, b.level)
			assert.equal("Orc", b.race)
			assert.equal("Knives", b.guild)
		end)

		it("returns nil when nothing changed", function()
			B.post(book, "Fel", "Stabby", T, nil, { class = "ROGUE", level = 30, race = "Orc", guild = "Knives" })
			assert.is_nil(B.fill(book, "Fel", "Stabby", { class = "MAGE", level = 40, race = "Troll", guild = "Other" }))
			B.post(book, "Fel", "Gank", T)
			assert.is_nil(B.fill(book, "Fel", "Gank", {}))
			assert.is_nil(B.fill(book, "Fel", "Gank", { level = 0, race = "Or1" }))
		end)

		it("ignores a friend's row, a claimed row and an unlisted name", function()
			local theirs = B.post(book, "Bob", "Stabby", T)
			assert.is_nil(B.fill(book, "Fel", "Stabby", { class = "ROGUE" }))
			assert.is_nil(theirs.class)
			local own = B.post(book, "Fel", "Gank", T)
			B.claim(book, "Gank", "Fel", T + 5)
			assert.is_nil(B.fill(book, "Fel", "Gank", { class = "ROGUE" }))
			assert.is_nil(own.class)
			assert.is_nil(B.fill(book, "Fel", "Nobody", { class = "ROGUE" }))
		end)
	end)

	describe("changing the reason", function()
		it("changes the reason of your own open bounty", function()
			local b = B.post(book, "Fel", "Stabby", T, "camped the boat")
			assert.equal(b, B.setReason(book, "Fel", B.key("Fel", b.id), "  ganked me  "))
			assert.equal("ganked me", b.reason)
		end)

		it("removes the reason when the new one is nil or blank", function()
			local b = B.post(book, "Fel", "Stabby", T, "camped the boat")
			assert.equal(b, B.setReason(book, "Fel", B.key("Fel", b.id), "   "))
			assert.is_nil(b.reason)
			B.setReason(book, "Fel", B.key("Fel", b.id), "again")
			assert.equal(b, B.setReason(book, "Fel", B.key("Fel", b.id), nil))
			assert.is_nil(b.reason)
		end)

		it("cuts a long reason like a posted one", function()
			local b = B.post(book, "Fel", "Stabby", T)
			B.setReason(book, "Fel", B.key("Fel", b.id), string.rep("x", 60))
			assert.equal(B.REASON_MAX, #b.reason)
		end)

		it("is nil when nothing changes", function()
			local b = B.post(book, "Fel", "Stabby", T, "camped the boat")
			assert.is_nil(B.setReason(book, "Fel", B.key("Fel", b.id), "camped the boat"))
			local c = B.post(book, "Fel", "Gank", T)
			assert.is_nil(B.setReason(book, "Fel", B.key("Fel", c.id), ""))
		end)

		it("leaves someone else's bounty and a claimed one alone", function()
			local theirs = B.post(book, "Bob", "Stabby", T, "old")
			local mine = B.post(book, "Fel", "Gank", T, "old")
			B.claim(book, "Gank", "Bob", T + 5)
			assert.is_nil(B.setReason(book, "Fel", B.key("Bob", theirs.id), "new"))
			assert.is_nil(B.setReason(book, "Fel", B.key("Fel", mine.id), "new"))
			assert.is_nil(B.setReason(book, "Fel", "nothing", "new"))
			assert.equal("old", theirs.reason)
			assert.equal("old", mine.reason)
		end)
	end)

	describe("withdrawing", function()
		it("removes your own open bounty", function()
			local b = B.post(book, "Fel", "Stabby", T)
			assert.equal(b, B.withdraw(book, "Fel", B.key("Fel", b.id)))
			assert.equal(0, count(book.list))
		end)

		it("leaves someone else's bounty and a claimed one alone", function()
			local theirs = B.post(book, "Bob", "Stabby", T)
			local mine = B.post(book, "Fel", "Gank", T)
			B.claim(book, "Gank", "Bob", T + 5)
			assert.is_nil(B.withdraw(book, "Fel", B.key("Bob", theirs.id)))
			assert.is_nil(B.withdraw(book, "Fel", B.key("Fel", mine.id)))
			assert.is_nil(B.withdraw(book, "Fel", "nothing"))
			assert.equal(2, count(book.list))
		end)
	end)

	describe("claiming", function()
		it("claims every poster's open bounty on that name with one soul", function()
			local a = B.post(book, "Fel", "Stabby", T)
			local b = B.post(book, "Bob", "Stabby", T + 1)
			local other = B.post(book, "Bob", "Gank", T + 1)
			local claimed = B.claim(book, "stabby-Realm", "Fel", T + 60)
			assert.equal(2, #claimed)
			for _, bounty in ipairs({ a, b }) do
				assert.equal("Fel", bounty.claimedBy)
				assert.equal(T + 60, bounty.claimedAt)
			end
			assert.is_nil(other.claimedBy)
		end)

		it("claims nothing posted at or after the claim, and nothing twice", function()
			local b = B.post(book, "Bob", "Stabby", T)
			assert.same({}, B.claim(book, "Stabby", "Fel", T))
			assert.same({}, B.claim(book, "Stabby", "Fel", T - 5))
			assert.is_nil(b.claimedBy)
			assert.equal(1, #B.claim(book, "Stabby", "Fel", T + 1))
			assert.same({}, B.claim(book, "Stabby", "Zed", T + 2))
			assert.equal("Fel", b.claimedBy)
		end)

		it("ignores a name that is not one", function()
			B.post(book, "Bob", "Stabby", T)
			assert.same({}, B.claim(book, nil, "Fel", T + 1))
			assert.same({}, B.claim(book, "Stabby", nil, T + 1))
		end)
	end)

	describe("a claim heard from someone else", function()
		local function claimOf(b, by, at)
			return { poster = b.poster, id = b.id, target = b.target, posted = b.posted, claimedBy = by, claimedAt = at }
		end

		it("marks an open bounty claimed", function()
			local b = B.post(book, "Fel", "Stabby", T)
			local result, bounty, wasOpen = B.applyClaim(book, claimOf(b, "bob", T + 9))
			assert.equal("claimed", result)
			assert.equal(b, bounty)
			assert.is_true(wasOpen)
			assert.equal("Bob", b.claimedBy)
			assert.equal(T + 9, b.claimedAt)
		end)

		it("keeps the earlier of two claims, and the first name on a tie", function()
			local b = B.post(book, "Fel", "Stabby", T)
			B.applyClaim(book, claimOf(b, "Bob", T + 9))
			assert.equal("known", (B.applyClaim(book, claimOf(b, "Zed", T + 20))))
			assert.equal("Bob", b.claimedBy)
			assert.equal("earlier", (B.applyClaim(book, claimOf(b, "Zed", T + 5))))
			assert.equal("Zed", b.claimedBy)
			assert.equal("earlier", (B.applyClaim(book, claimOf(b, "Abe", T + 5))))
			assert.equal("Abe", b.claimedBy)
			assert.equal("known", (B.applyClaim(book, claimOf(b, "Zed", T + 5))))
			assert.equal("known", (B.applyClaim(book, claimOf(b, "Abe", T + 5))))
		end)

		it("refuses a claim made before the bounty was posted, or on another name", function()
			local b = B.post(book, "Fel", "Stabby", T)
			assert.is_nil(B.applyClaim(book, claimOf(b, "Bob", T)))
			assert.is_nil(B.applyClaim(book, claimOf(b, "Bob", T - 1)))
			local wrong = claimOf(b, "Bob", T + 5)
			wrong.target = "Gank"
			assert.is_nil(B.applyClaim(book, wrong))
			assert.is_nil(b.claimedBy)
		end)

		it("keeps an unknown bounty as a trophy only when asked to", function()
			local c = { poster = "Bob", id = 77, target = "Stabby", posted = T, claimedBy = "Zed", claimedAt = T + 5 }
			assert.is_nil(B.applyClaim(book, c))
			assert.equal(0, count(book.list))
			local result, bounty, wasOpen = B.applyClaim(book, c, true)
			assert.equal("claimed", result)
			assert.is_false(wasOpen)
			assert.equal(bounty, book.list[B.key("Bob", 77)])
			assert.equal("Zed", bounty.claimedBy)
		end)

		it("refuses damaged claims", function()
			assert.is_nil(B.applyClaim(book, nil, true))
			assert.is_nil(B.applyClaim(book, { poster = "Bob", id = 1.5, target = "S", posted = T, claimedBy = "Z",
				claimedAt = T + 1 }, true))
			assert.is_nil(B.applyClaim(book, { poster = "Bob", id = 1, target = "S", posted = T, claimedAt = T + 1 }, true))
			assert.equal(0, count(book.list))
		end)
	end)

	describe("a poster's book", function()
		local function row(id, target, posted, extra)
			local r = { id = id, target = target, posted = posted }
			for k, v in pairs(extra or {}) do
				r[k] = v
			end
			return r
		end

		it("adds their open bounties and reports them", function()
			local result = B.mergeBook(book, "bob-Realm", { row(5, "Stabby", T, { reason = "ganker" }) }, T + 10)
			assert.equal(1, #result.added)
			local b = book.list[B.key("Bob", 5)]
			assert.equal(b, result.added[1])
			assert.same({ id = 5, target = "Stabby", poster = "Bob", posted = T, reason = "ganker" }, b)
			local again = B.mergeBook(book, "Bob", { row(5, "Stabby", T) }, T + 20)
			assert.same({}, again.added)
			assert.equal(1, count(book.list))
		end)

		it("withdraws their open bounty that the new book no longer lists", function()
			B.mergeBook(book, "Bob", { row(5, "Stabby", T), row(6, "Gank", T) }, T + 10)
			B.post(book, "Fel", "Stabby", T)
			local result = B.mergeBook(book, "Bob", { row(6, "Gank", T) }, T + 20)
			assert.equal(1, result.withdrawn)
			assert.is_nil(book.list[B.key("Bob", 5)])
			assert.is_truthy(book.list[B.key("Bob", 6)])
			assert.equal(1, B.openCount(book, "Fel"))
			assert.equal(1, B.mergeBook(book, "Bob", {}, T + 30).withdrawn)
			assert.equal(1, count(book.list))
		end)

		it("keeps their claimed bounty when the book stops listing it", function()
			B.mergeBook(book, "Bob", { row(5, "Stabby", T, { claimedBy = "Zed", claimedAt = T + 5 }) }, T + 10)
			local result = B.mergeBook(book, "Bob", {}, T + 20)
			assert.equal(0, result.withdrawn)
			assert.equal("Zed", book.list[B.key("Bob", 5)].claimedBy)
		end)

		it("takes a claim the book reports, saying whether the bounty was known open", function()
			B.mergeBook(book, "Bob", { row(5, "Stabby", T) }, T + 10)
			local result = B.mergeBook(book, "Bob", {
				row(5, "Stabby", T, { claimedBy = "Zed", claimedAt = T + 50 }),
				row(6, "Gank", T, { claimedBy = "Zed", claimedAt = T + 60 }),
			}, T + 100)
			assert.equal(2, #result.claimed)
			assert.equal("Zed", book.list[B.key("Bob", 5)].claimedBy)
			local known = {}
			for _, c in ipairs(result.claimed) do
				known[c.bounty.id] = c.wasOpen
			end
			assert.same({ [5] = true, [6] = false }, known)
		end)

		it("a known claim beats a book that still lists the bounty open, and is reported for gossip", function()
			B.mergeBook(book, "Bob", { row(5, "Stabby", T) }, T + 10)
			B.claim(book, "Stabby", "Fel", T + 20)
			local result = B.mergeBook(book, "Bob", { row(5, "Stabby", T) }, T + 30)
			local b = book.list[B.key("Bob", 5)]
			assert.equal("Fel", b.claimedBy)
			assert.same({ b }, result.stale)
			assert.same({}, result.claimed)
		end)

		it("of two claims the earlier wins; a later one in the book is answered", function()
			B.mergeBook(book, "Bob", { row(5, "Stabby", T, { claimedBy = "Zed", claimedAt = T + 50 }) }, T + 60)
			local b = book.list[B.key("Bob", 5)]
			local later = B.mergeBook(book, "Bob", { row(5, "Stabby", T, { claimedBy = "Abe", claimedAt = T + 55 }) }, T + 70)
			assert.equal("Zed", b.claimedBy)
			assert.same({ b }, later.stale)
			local earlier = B.mergeBook(book, "Bob", { row(5, "Stabby", T, { claimedBy = "Abe", claimedAt = T + 40 }) },
				T + 80)
			assert.equal("Abe", b.claimedBy)
			assert.same({}, earlier.stale)
			local same = B.mergeBook(book, "Bob", { row(5, "Stabby", T, { claimedBy = "Abe", claimedAt = T + 40 }) }, T + 90)
			assert.same({}, same.stale)
			assert.same({}, same.claimed)
		end)

		it("ignores a poster's open bounties past 15, keeping the oldest", function()
			local rows = {}
			local names = "abcdefghijklmnopqrst"
			for i = 20, 1, -1 do
				rows[#rows + 1] = row(i, "Target" .. names:sub(i, i), T + i)
			end
			local result = B.mergeBook(book, "Bob", rows, T + 100)
			assert.equal(15, #result.added)
			assert.equal(5, result.ignored)
			assert.equal(15, B.openCount(book, "Bob"))
			assert.is_truthy(book.list[B.key("Bob", 15)])
			assert.is_nil(book.list[B.key("Bob", 16)])
		end)

		it("drops damaged rows and a second row with the same id", function()
			local result = B.mergeBook(book, "Bob", {
				row(5, "Stabby", T),
				row(5, "Gank", T),
				row(0, "Gank", T),
				row(7, "G4nk", T),
				row(8, "Gank", -1),
				row(9, "Gank", T, { claimedBy = "Zed" }),
				row(10, "Gank", T, { claimedBy = "Zed", claimedAt = T }),
				"junk",
			}, T + 10)
			assert.equal(1, #result.added)
			assert.equal(1, count(book.list))
		end)

		it("refuses rows posted or claimed more than 10 minutes ahead of now", function()
			local result = B.mergeBook(book, "Bob", {
				row(5, "Stabby", T + 500),
				row(6, "Gank", T + 700),
				row(7, "Camper", T - 50, { claimedBy = "Zed", claimedAt = T + 600 }),
				row(8, "Rat", T - 50, { claimedBy = "Zed", claimedAt = T + 601 }),
			}, T)
			assert.equal(1, #result.added)
			assert.equal(1, #result.claimed)
			assert.equal(2, result.ignored)
			assert.is_truthy(book.list[B.key("Bob", 5)])
			assert.is_nil(book.list[B.key("Bob", 6)])
			assert.is_truthy(book.list[B.key("Bob", 7)])
			assert.is_nil(book.list[B.key("Bob", 8)])
			assert.is_true(B.ahead({ posted = T + 601 }, T))
			assert.is_true(B.ahead({ posted = T, claimedAt = T + 601 }, T))
			assert.is_false(B.ahead({ posted = T + 600, claimedAt = T + 600 }, T))
			assert.is_false(B.ahead({ posted = T + 9000 }, nil))
		end)

		it("takes only the newest 100 claimed rows of one book", function()
			local rows = {}
			for i = 1, 130 do
				rows[#rows + 1] = row(i, "Stabby", T - 9000, { claimedBy = "Zed", claimedAt = T - 5000 + i })
			end
			local result = B.mergeBook(book, "Bob", rows, T)
			assert.equal(100, #result.claimed)
			assert.equal(30, result.ignored)
			assert.equal(100, count(book.list))
			assert.is_nil(book.list[B.key("Bob", 30)])
			assert.is_truthy(book.list[B.key("Bob", 31)])
		end)

		it("the poster's own row replaces a local row that disagrees on the name or the posting time", function()
			B.applyClaim(book, {
				id = 5, poster = "Bob", target = "Wrong", posted = T - 100, claimedBy = "Zed", claimedAt = T - 50,
			}, true)
			B.applyClaim(book, {
				id = 6, poster = "Bob", target = "Gank", posted = T - 100, claimedBy = "Zed", claimedAt = T - 50,
			}, true)
			local result = B.mergeBook(book, "Bob", {
				row(5, "Stabby", T - 100),
				row(6, "Gank", T - 200, { claimedBy = "Abe", claimedAt = T - 20 }),
			}, T)
			assert.same({}, result.stale)
			assert.same({ id = 5, target = "Stabby", poster = "Bob", posted = T - 100 }, book.list[B.key("Bob", 5)])
			assert.same({ book.list[B.key("Bob", 5)] }, result.added)
			assert.same({ id = 6, target = "Gank", poster = "Bob", posted = T - 200, claimedBy = "Abe", claimedAt = T - 20 },
				book.list[B.key("Bob", 6)])
			assert.equal(1, #result.claimed)
			local again = B.mergeBook(book, "Bob", {
				row(5, "Stabby", T - 100),
				row(6, "Gank", T - 200, { claimedBy = "Abe", claimedAt = T - 20 }),
			}, T)
			assert.same({}, again.stale)
			assert.same({}, again.added)
			assert.same({}, again.claimed)
		end)

		it("never merges a book without a poster", function()
			assert.is_nil(B.mergeBook(book, "B0b", { row(5, "Stabby", T) }, T))
			assert.is_nil(B.mergeBook(book, "Bob", "rows", T))
		end)

		it("lists your own open bounties and your bounties claimed in the last 14 days", function()
			local open = B.post(book, "Fel", "Stabby", T)
			local recent = B.post(book, "Fel", "Gank", T)
			B.post(book, "Fel", "Camper", T)
			B.post(book, "Bob", "Other", T)
			B.claim(book, "Gank", "Bob", T + 100)
			B.claim(book, "Camper", "Bob", T + 50)
			local rows = B.ownRows(book, "Fel", T + 50 + 14 * 86400 + 1)
			assert.same({ open, recent }, rows)
		end)
	end)

	describe("trophies", function()
		local function trophy(i, by)
			book.list[B.key("Bob", i)] = {
				id = i, target = "Stabby", poster = "Bob", posted = T, claimedBy = by, claimedAt = T + i,
			}
		end

		it("keeps the newest 100 claimed bounties", function()
			for i = 1, 105 do
				trophy(i, "Zed")
			end
			B.post(book, "Fel", "Gank", T)
			assert.equal(5, B.retain(book, "Fel"))
			assert.equal(101, count(book.list))
			assert.is_nil(book.list[B.key("Bob", 5)])
			assert.is_truthy(book.list[B.key("Bob", 6)])
			assert.equal(0, B.retain(book, "Fel"))
		end)

		it("drops other people's claims before your own, however old", function()
			for i = 1, 10 do
				trophy(i, "Fel")
			end
			for i = 11, 110 do
				trophy(i, "Zed")
			end
			assert.equal(10, B.retain(book, "Fel"))
			assert.is_truthy(book.list[B.key("Bob", 1)])
			assert.is_nil(book.list[B.key("Bob", 11)])
			assert.is_nil(book.list[B.key("Bob", 20)])
			assert.is_truthy(book.list[B.key("Bob", 21)])
		end)

		it("drops your own oldest claims only when nothing else is left", function()
			for i = 1, 103 do
				trophy(i, "Fel")
			end
			assert.equal(3, B.retain(book, "Fel"))
			assert.is_nil(book.list[B.key("Bob", 3)])
			assert.is_truthy(book.list[B.key("Bob", 4)])
		end)
	end)

	describe("people removed from Friends", function()
		it("drops their open bounties, keeps their trophies and your own", function()
			B.post(book, "Bob", "Stabby", T)
			local claimed = B.post(book, "Bob", "Gank", T)
			B.claim(book, "Gank", "Fel", T + 5)
			B.post(book, "Zed", "Stabby", T)
			local mine = B.post(book, "Fel", "Stabby", T)
			assert.equal(1, B.dropStrangers(book, "Fel", { Zed = {} }))
			assert.equal(3, count(book.list))
			assert.is_truthy(book.list[B.key("Fel", mine.id)])
			assert.is_truthy(book.list[B.key("Bob", claimed.id)])
			assert.equal(2, #B.openFor(book, "Stabby"))
		end)
	end)

	describe("saved data", function()
		it("starts empty from nothing or junk", function()
			assert.same({ list = {} }, B.normalise(nil))
			assert.same({ list = {} }, B.normalise("x"))
			assert.same({ list = {} }, B.normalise({ list = 4 }))
		end)

		it("drops damaged rows and keeps good ones in place", function()
			local good = { id = 5, target = "Stabby", poster = "Bob", posted = T, reason = "why", class = "ROGUE" }
			local trophy = { id = 6, target = "Gank", poster = "Bob", posted = T, claimedBy = "Fel", claimedAt = T + 1,
				told = true }
			local saved = {
				list = {
					[B.key("Bob", 5)] = good,
					[B.key("Bob", 6)] = trophy,
					[B.key("Bob", 7)] = { id = 8, target = "Gank", poster = "Bob", posted = T },
					[B.key("Bob", 9)] = { id = 9, target = "", poster = "Bob", posted = T },
					[B.key("Bob", 10)] = { id = 10, target = "Gank", poster = "Bob", posted = "soon" },
					[B.key("Bob", 11)] = { id = 11, target = "Gank", poster = "Bob", posted = T, claimedBy = "Fel" },
					[B.key("Bob", 12)] = "junk",
					[13] = { id = 13, target = "Gank", poster = "Bob", posted = T },
				},
			}
			local out = B.normalise(saved)
			assert.equal(saved, out)
			assert.equal(2, count(out.list))
			assert.equal(good, out.list[B.key("Bob", 5)])
			assert.equal(trophy, out.list[B.key("Bob", 6)])
			assert.is_true(trophy.told)
		end)

		it("cleans a saved reason and drops unknown fields", function()
			local saved = { list = { [B.key("Bob", 5)] = {
				id = 5, target = "Stabby", poster = "Bob", posted = T, reason = "a|b", class = 4, extra = 1, told = "yes",
			} } }
			assert.same({ id = 5, target = "Stabby", poster = "Bob", posted = T, reason = "ab" },
				B.normalise(saved).list[B.key("Bob", 5)])
		end)
	end)

	describe("lists", function()
		it("open bounties newest first, trophies by claim time", function()
			local a = B.post(book, "Fel", "Stabby", T)
			local b = B.post(book, "Bob", "Gank", T + 10)
			local c = B.post(book, "Bob", "Camper", T + 5)
			local d = B.post(book, "Fel", "Rat", T + 1)
			B.claim(book, "Camper", "Fel", T + 20)
			B.claim(book, "Rat", "Fel", T + 30)
			assert.same({ b, a }, B.open(book))
			assert.same({ d, c }, B.claimed(book))
		end)
	end)

	describe("suggestions", function()
		it("merges rows: one per name, newest first, no open bounties, not yourself", function()
			B.post(book, "Bob", "Taken", T)
			local claimed = B.post(book, "Bob", "Free", T)
			B.claim(book, "Free", "Fel", T + 1)
			assert.is_truthy(claimed.claimedBy)
			local rows = B.merge({
				{ name = "old-Realm", reason = "killed you \195\1512", when = 10, source = "fights" },
				{ name = "New", reason = "killed you \195\1511", when = 30, source = "fights", class = "MAGE" },
				{ name = "Old", reason = "seen nearby", when = 20, source = "spy" },
				{ name = "taken", reason = "x", when = 99, source = "fights" },
				{ name = "Fel", reason = "x", when = 99, source = "fights" },
				{ name = "Free", reason = "a|b", source = "spy" },
				{ name = "B4d", reason = "x", source = "spy" },
				"junk",
			}, book, "Fel")
			assert.same({
				{ name = "New", reason = "killed you \195\1511", when = 30, source = "fights", class = "MAGE", weight = 0 },
				{ name = "Old", reason = "seen nearby", when = 20, source = "spy", weight = 0 },
				{ name = "Free", reason = "ab", source = "spy", weight = 0 },
			}, rows)
		end)

		it("offers players who beat you, from the dex and from pending fights", function()
			local db = {
				players = {
					["Stabby-R"] = { name = "Stabby", class = "ROGUE", losses = 3, fought = 500 },
					["Nice-R"] = { name = "Nice", class = "MAGE", wins = 2, fought = 900 },
					["Odd-R"] = { name = "Odd", losses = "many" },
				},
				pendingFights = {
					["Gank-R"] = { name = "Gank", losses = 1, last = 800, first = 1, fights = 1, wins = 0 },
					["Calm-R"] = { name = "Calm", losses = 0, last = 950 },
				},
			}
			local rows = B.merge(B.beaten(db), book, "Fel")
			assert.same({
				{ name = "Gank", reason = "killed you \195\1511", when = 800, source = "fights", weight = 3 },
				{ name = "Stabby", reason = "killed you \195\1513", when = 500, source = "fights", class = "ROGUE", weight = 3 },
			}, rows)
			assert.same({}, B.beaten({}))
		end)

		it("counts a killer once over the dex, pending fights and remembered killers", function()
			local db = {
				players = {
					["Stabby-R"] = { name = "Stabby", class = "ROGUE", losses = 1, fought = 500, deaths = 4, died = 700 },
					["Slow-R"] = { name = "Slow", losses = 2, fought = 300, deaths = 1, died = 100 },
				},
				pendingFights = {
					["Gank-R"] = { name = "Gank", losses = 1, last = 800, fights = 1 },
					["Blow-R"] = { name = "Blow", blows = 2, last = 990, fights = 0 },
				},
				killers = {
					["Gank-R"] = { name = "Gank", class = "MAGE", count = 3, last = 900 },
					["Lurk-R"] = { name = "Lurk", count = 1, last = 850 },
					["Bad-R"] = { name = "Bad", count = "x", last = 999 },
					["Junk-R"] = "junk",
				},
			}
			local rows = B.merge(B.beaten(db), book, "Fel")
			local got = {}
			for i, row in ipairs(rows) do
				got[i] = row.name .. " " .. row.reason .. " " .. row.when .. " " .. tostring(row.class)
			end
			assert.same({
				"Gank killed you \195\1513 900 MAGE", "Lurk killed you \195\1511 850 nil", "Stabby killed you \195\1514 700 ROGUE",
				"Slow killed you \195\1512 300 nil",
			}, got)
		end)

		it("shows a name once, with your own killed-you reason before any other source's", function()
			local rows = B.merge({
				{ name = "Stabby", reason = "Spy: Kill on Sight", when = 9000, source = "spy", weight = 1, class = "ROGUE" },
				{ name = "Stabby", reason = "killed you \195\1512", when = 100, source = "fights", weight = 3 },
				{ name = "Stabby", reason = "Spy: killed you \195\1515", when = 9500, source = "spy", weight = 2 },
				{ name = "Listed", reason = "Spy: Kill on Sight", when = 9900, source = "spy", weight = 1 },
				{ name = "Mine", reason = "killed you \195\1511", when = 50, source = "fights", weight = 3 },
				{ name = "Odd", reason = "x", weight = "heavy" },
			}, book, "Fel")
			local got = {}
			for i, row in ipairs(rows) do
				got[i] = row.name .. ": " .. row.reason
			end
			assert.same({
				"Stabby: killed you \195\1512", "Mine: killed you \195\1511", "Listed: Spy: Kill on Sight", "Odd: x",
			}, got)
			assert.equal("ROGUE", rows[1].class)
		end)

		it("keeps the list short", function()
			local many = {}
			for i = 1, B.MAX_SUGGESTIONS + 20 do
				local name = "Foe" .. string.char(97 + i % 26) .. string.char(97 + math.floor(i / 26))
				many[i] = { name = name, reason = "x", when = i }
			end
			local rows = B.merge(many, book, "Fel")
			assert.equal(B.MAX_SUGGESTIONS, #rows)
			assert.equal(B.MAX_SUGGESTIONS + 20, rows[1].when)
		end)

		it("asks every source, the built-in one included, and survives one that fails", function()
			B.addSource(function(ctx)
				return { { name = "Spied", reason = "seen in " .. ctx.zone, when = 5, source = "spy" } }
			end)
			B.addSource(function()
				error("broken source")
			end)
			B.addSource(function()
				return "junk"
			end)
			local db = { players = { ["Stabby-R"] = { name = "Stabby", losses = 1, fought = 9 } } }
			local rows = B.suggestions(book, "Fel", { db = db, zone = "Duskwood" })
			assert.equal(2, #rows)
			assert.equal("Stabby", rows[1].name)
			assert.equal("Spied", rows[2].name)
			assert.equal("seen in Duskwood", rows[2].reason)
		end)
	end)

	describe("your own dex", function()
		it("finds a bounty's player by the same name folding", function()
			local db = { players = {
				["Stabby-R"] = { name = "Stabby", class = "ROGUE", count = 2 },
				["Stabby-Other"] = { name = "Stabby", class = "ROGUE", count = 5 },
				["Gank-R"] = { name = "Gank", count = 1 },
			} }
			assert.equal(db.players["Stabby-Other"], B.dexEntry(db, "Stabby"))
			assert.is_nil(B.dexEntry(db, "Nobody"))
			assert.is_nil(B.dexEntry({}, "Stabby"))
			local all = B.dexEntries(db)
			assert.equal(db.players["Stabby-Other"], all.Stabby)
			assert.equal(db.players["Gank-R"], all.Gank)
			assert.same({}, B.dexEntries(nil))
		end)
	end)

	describe("deaths at a name's hands", function()
		it("counts recap deaths from the dex and killers", function()
			local db = {
				players = { ["Stabby-R"] = { name = "Stabby", deaths = 2, losses = 5, died = T } },
				killers = { ["Other-R"] = { name = "Other", count = 1, last = T - 5 } },
			}
			assert.same({ 2, T }, { B.killsOn(db, "Stabby") })
			assert.same({ 1, T - 5 }, { B.killsOn(db, "Other") })
			assert.same({ 0 }, { B.killsOn(db, "Nobody") })
			assert.same({ 0 }, { B.killsOn({}, "Stabby") })
		end)

		it("adds the dex and the killers for one name and takes the latest time", function()
			local db = {
				players = { ["Stabby-R"] = { name = "Stabby", deaths = 2, died = T - 10 } },
				killers = { ["Stabby-S"] = { name = "Stabby", count = 3, last = T } },
			}
			assert.same({ 5, T }, { B.killsOn(db, "Stabby") })
		end)
	end)

	describe("single rows", function()
		local function row(id, target, posted, extra)
			local r = { id = id, target = target, posted = posted }
			for k, v in pairs(extra or {}) do
				r[k] = v
			end
			return r
		end

		it("lists a poster's open rows only", function()
			B.mergeBook(book, "Bob", {
				row(6, "Gank", T), row(5, "Stabby", T), row(7, "Rat", T, { claimedBy = "Zed", claimedAt = T + 5 }),
			}, T + 10)
			B.mergeBook(book, "Abe", { row(8, "Lurk", T) }, T + 10)
			local open = B.openRows(book, "Bob")
			assert.equal(2, #open)
			assert.equal(5, open[1].id)
			assert.equal(6, open[2].id)
			assert.same({}, B.openRows(book, "Nobody"))
		end)

		it("adds a new row, then reports the same row as same and a change as updated", function()
			local result, b = B.mergeRow(book, "bob-Realm", row(5, "Stabby", T, { reason = "ganker", class = "ROGUE" }), T)
			assert.equal("added", result)
			assert.equal(b, book.list[B.key("Bob", 5)])
			assert.same({ id = 5, target = "Stabby", poster = "Bob", posted = T, reason = "ganker", class = "ROGUE" }, b)
			assert.equal("same", B.mergeRow(book, "Bob", row(5, "Stabby", T, { reason = "ganker", class = "ROGUE" }), T))
			assert.equal("updated", B.mergeRow(book, "Bob", row(5, "Stabby", T, { reason = "camper", level = 30 }), T))
			assert.same({ id = 5, target = "Stabby", poster = "Bob", posted = T, reason = "camper", level = 30 },
				book.list[B.key("Bob", 5)])
		end)

		it("the poster's row replaces one that disagrees on target or posted", function()
			B.applyClaim(book, { id = 5, poster = "Bob", target = "Wrong", posted = T, claimedBy = "Zed", claimedAt = T + 5 },
				true)
			assert.equal("added", B.mergeRow(book, "Bob", row(5, "Stabby", T), T))
			assert.equal("Stabby", book.list[B.key("Bob", 5)].target)
			assert.is_nil(book.list[B.key("Bob", 5)].claimedBy)
		end)

		it("a row held here as claimed stays claimed and is reported stale", function()
			B.mergeBook(book, "Bob", { row(5, "Stabby", T, { claimedBy = "Zed", claimedAt = T + 5 }) }, T + 10)
			local result, b = B.mergeRow(book, "Bob", row(5, "Stabby", T, { reason = "new" }), T + 10)
			assert.equal("stale", result)
			assert.equal("Zed", b.claimedBy)
			assert.is_nil(b.reason)
		end)

		it("refuses a damaged row, a claimed row, a row from the future and a 16th open row", function()
			assert.is_nil(B.mergeRow(book, "Bob", row(0, "Stabby", T), T))
			assert.is_nil(B.mergeRow(book, "B0b", row(5, "Stabby", T), T))
			assert.is_nil(B.mergeRow(book, "Bob", row(5, "Stabby", T, { claimedBy = "Zed", claimedAt = T + 5 }), T + 10))
			assert.is_nil(B.mergeRow(book, "Bob", row(5, "Stabby", T + 5000), T))
			assert.is_nil(B.mergeRow(book, "Bob", "junk", T))
			for i = 1, B.MAX_OPEN do
				assert.equal("added", B.mergeRow(book, "Bob", row(i, "Target", T), T))
			end
			assert.is_nil(B.mergeRow(book, "Bob", row(99, "Late", T), T))
			assert.equal("added", B.mergeRow(book, "Abe", row(99, "Late", T), T))
			assert.equal(B.MAX_OPEN + 1, count(book.list))
		end)

		it("removes an open row of the poster's only", function()
			B.mergeBook(book, "Bob", {
				row(5, "Stabby", T), row(7, "Rat", T, { claimedBy = "Zed", claimedAt = T + 5 }),
			}, T + 10)
			B.mergeBook(book, "Abe", { row(5, "Stabby", T) }, T + 10)
			assert.is_nil(B.removeRow(book, "Bob", 7))
			assert.is_nil(B.removeRow(book, "Bob", 9))
			assert.is_nil(B.removeRow(book, "B0b", 5))
			local gone = B.removeRow(book, "bob", 5)
			assert.equal("Stabby", gone.target)
			assert.is_nil(book.list[B.key("Bob", 5)])
			assert.is_truthy(book.list[B.key("Abe", 5)])
			assert.is_truthy(book.list[B.key("Bob", 7)])
		end)

		it("counts hand-posted and automatic rows apart when merging one", function()
			for i = 1, B.MAX_OPEN do
				assert.equal("added", B.mergeRow(book, "Bob", row(i, "Target", T), T))
			end
			assert.equal("added", B.mergeRow(book, "Bob", row(100, "Auto", T, { auto = true, kills = 1 }), T))
			assert.equal(B.MAX_OPEN, B.openCount(book, "Bob"))
			assert.equal(1, B.autoCount(book, "Bob"))
			for i = 2, B.MAX_AUTO do
				B.mergeRow(book, "Bob", row(100 + i, "Auto", T, { auto = true, kills = 1 }), T)
			end
			assert.equal(B.MAX_AUTO, B.autoCount(book, "Bob"))
			assert.is_nil(B.mergeRow(book, "Bob", row(999, "Late", T, { auto = true, kills = 1 }), T))
			assert.equal("updated", B.mergeRow(book, "Bob", row(100, "Auto", T, { auto = true, kills = 2 }), T))
		end)
	end)

	describe("automatic entries", function()
		local function own(target)
			for _, b in pairs(book.list) do
				if b.poster == "Fel" and b.target == target and b.claimedBy == nil then
					return b
				end
			end
			return nil
		end

		local function fill(n, kills, last)
			for i = 1, n do
				local b = B.killed(book, "Fel", "Auto" .. string.char(96 + math.floor((i - 1) / 26) + 1)
					.. string.char(96 + (i - 1) % 26 + 1), T + i, {})
				b.kills, b.last = kills and kills(i) or 1, last and last(i) or T + i
			end
		end

		it("a first kill adds an automatic row", function()
			local b, how, dropped = B.killed(book, "Fel", "stabby-Realm", T, { class = "ROGUE", level = 40, kills = 7 })
			assert.equal("added", how)
			assert.is_nil(dropped)
			assert.equal(b, book.list[B.key("Fel", b.id)])
			assert.is_true(b.auto)
			assert.equal(7, b.kills)
			assert.equal(T, b.last)
			assert.equal(T, b.posted)
			assert.equal("Stabby", b.target)
			assert.equal("ROGUE", b.class)
			assert.equal(40, b.level)
			assert.is_nil(b.reason)
			assert.equal(0, B.openCount(book, "Fel"))
			assert.equal(1, B.autoCount(book, "Fel"))
		end)

		it("a new row starts at the count the poster's copy holds, and at 1 without one", function()
			local b = B.killed(book, "Fel", "Stabby", T, {})
			assert.equal(1, b.kills)
			local c = B.killed(book, "Fel", "Gank", T, { kills = 7 })
			assert.equal(7, c.kills)
			local again = B.killed(book, "Fel", "Gank", T + 5, { kills = 20 })
			assert.equal(8, again.kills)
		end)

		it("a second kill bumps the same row", function()
			local b = B.killed(book, "Fel", "Stabby", T, {})
			local again, how = B.killed(book, "Fel", "Stabby", T + 50, {})
			assert.equal("bumped", how)
			assert.equal(b, again)
			assert.equal(2, b.kills)
			assert.equal(T + 50, b.last)
			assert.equal(1, count(book.list))
		end)

		it("a kill bumps a hand-posted row instead of adding", function()
			local b = B.post(book, "Fel", "Stabby", T, "camper", { kills = 2, last = T - 100 })
			local again, how = B.killed(book, "Fel", "Stabby", T + 50, {})
			assert.equal("bumped", how)
			assert.equal(b, again)
			assert.equal(3, b.kills)
			assert.equal(T + 50, b.last)
			assert.is_nil(b.auto)
			assert.equal("camper", b.reason)
			assert.equal(1, count(book.list))
			assert.equal(1, B.openCount(book, "Fel"))
			assert.equal(0, B.autoCount(book, "Fel"))
		end)

		it("a kill on someone else's row adds your own, and names nobody for a bad name or yourself", function()
			B.mergeRow(book, "Bob", { id = 5, target = "Stabby", posted = T }, T)
			local _, how = B.killed(book, "Fel", "Stabby", T, {})
			assert.equal("added", how)
			assert.same({ nil, "name" }, { B.killed(book, "Fel", "B0b", T, {}) })
			assert.same({ nil, "name" }, { B.killed(book, "Fel", "fel", T, {}) })
			assert.same({ nil, "name" }, { B.killed(book, "Fel", "Stabby", nil, {}) })
		end)

		it("hand-posted and automatic limits are separate", function()
			for i = 1, B.MAX_OPEN do
				assert.is_truthy(B.post(book, "Fel", "Hand" .. string.char(96 + i), T))
			end
			assert.same({ nil, "limit" }, { B.post(book, "Fel", "Another", T) })
			local b, how = B.killed(book, "Fel", "Stabby", T, {})
			assert.equal("added", how)
			assert.is_true(b.auto)
			assert.equal(B.MAX_OPEN, B.openCount(book, "Fel"))
			assert.equal(1, B.autoCount(book, "Fel"))
			assert.equal(200, B.MAX_AUTO)
		end)

		it("a full list drops the fewest kills, oldest first", function()
			fill(B.MAX_AUTO, function(i)
				return i <= 3 and 1 or 2
			end, function(i)
				return ({ T + 30, T + 10, T + 20 })[i] or T
			end)
			assert.equal(B.MAX_AUTO, B.autoCount(book, "Fel"))
			local b, how, dropped = B.killed(book, "Fel", "Stabby", T + 500, {})
			assert.equal("added", how)
			assert.equal("Autoab", dropped.target)
			assert.is_nil(own("Autoab"))
			assert.equal(b, own("Stabby"))
			assert.equal(B.MAX_AUTO, B.autoCount(book, "Fel"))
		end)

		it("a Most Wanted row is never dropped", function()
			fill(B.MAX_AUTO, function(i)
				return i == 1 and 1 or 5
			end)
			B.mergeRow(book, "Bob", { id = 5, target = "Autoaa", posted = T, kills = 1 }, T)
			assert.is_true(B.isWanted(book, "Autoaa"))
			local _, how, dropped = B.killed(book, "Fel", "Stabby", T + 500, {})
			assert.equal("added", how)
			assert.equal("Autoab", dropped.target)
			assert.is_truthy(own("Autoaa"))
		end)

		it("with every row protected nothing is added or dropped", function()
			fill(B.MAX_AUTO)
			for _, b in ipairs(B.openRows(book, "Fel")) do
				B.mergeRow(book, "Bob", { id = b.id, target = b.target, posted = T, kills = 1, auto = true }, T)
			end
			local before = count(book.list)
			assert.same({ nil, "full" }, { B.killed(book, "Fel", "Stabby", T + 500, {}) })
			assert.equal(before, count(book.list))
			assert.is_nil(own("Stabby"))
			local hand = B.post(book, "Fel", "Camper", T)
			local _, how = B.killed(book, "Fel", "Camper", T + 600, {})
			assert.equal("bumped", how)
			assert.equal(1, hand.kills)
		end)

		it("Most Wanted needs two posters with a kill, each counted once", function()
			B.mergeRow(book, "Bob", { id = 5, target = "Stabby", posted = T, kills = 2 }, T)
			B.mergeRow(book, "Bob", { id = 6, target = "Stabby", posted = T, kills = 3 }, T)
			assert.is_false(B.isWanted(book, "Stabby"))
			B.mergeRow(book, "Abe", { id = 5, target = "Stabby", posted = T }, T)
			assert.is_false(B.isWanted(book, "Stabby"))
			B.killed(book, "Fel", "Stabby", T, {})
			assert.is_true(B.isWanted(book, "Stabby"))
			local wanted = B.wanted(book)
			assert.equal(2, wanted.Stabby.posters)
			assert.equal(4, wanted.Stabby.kills)
			B.claim(book, "Stabby", "Zed", T + 10)
			assert.is_false(B.isWanted(book, "Stabby"))
			assert.same({}, B.wanted(book))
		end)

		it("one rule says Most Wanted, and asking about one target builds no table of all", function()
			assert.is_false(B.isMostWanted(nil))
			assert.is_false(B.isMostWanted(1))
			assert.is_true(B.isMostWanted(2))
			B.mergeRow(book, "Bob", { id = 5, target = "Stabby", posted = T, kills = 2 }, T)
			B.mergeRow(book, "Abe", { id = 6, target = "Stabby", posted = T, kills = 1 }, T)
			B.mergeRow(book, "Abe", { id = 7, target = "Gank", posted = T, kills = 1 }, T)
			local wanted, built = B.wanted, 0
			B.wanted = function(...)
				built = built + 1
				return wanted(...)
			end
			assert.is_true(B.isWanted(book, "Stabby"))
			assert.is_false(B.isWanted(book, "Gank"))
			assert.is_false(B.isWanted(book, "Nobody"))
			B.wanted = wanted
			assert.equal(0, built)
		end)

		it("backfill counts recap deaths on your open rows, adds nobody and ignores fight losses", function()
			local hand = B.post(book, "Fel", "Camper", T)
			local theirs = B.post(book, "Bob", "Stabby", T)
			local db = {
				players = {
					["Stabby-R"] = { name = "Stabby", class = "ROGUE", lastLevel = 40, race = "Orc", guild = "Knives",
						deaths = 2, died = T - 10 },
					["Loser-R"] = { name = "Loser", losses = 4, fought = T - 5 },
					["Camper-R"] = { name = "Camper", deaths = 1, died = T - 20 },
				},
				killers = {
					["Gank-R"] = { name = "Gank", class = "MAGE", count = 5, last = T - 30 },
					["Fel-R"] = { name = "Fel", count = 1, last = T },
				},
				pendingFights = { ["Lost-R"] = { name = "Lost", losses = 3, last = T } },
			}
			assert.equal(1, B.backfill(book, "Fel", db, T + 100))
			assert.equal(1, hand.kills)
			assert.equal(T - 20, hand.last)
			assert.is_nil(hand.auto)
			assert.is_nil(theirs.kills)
			assert.equal(2, count(book.list))
			assert.equal(0, B.autoCount(book, "Fel"))
			for _, name in ipairs({ "Gank", "Stabby", "Loser", "Lost", "Fel" }) do
				assert.is_nil(own(name), name)
			end
			assert.equal(0, B.backfill(book, "Fel", db, T + 200))
		end)

		it("backfill never lowers a count or moves the last kill back", function()
			local b = B.post(book, "Fel", "Stabby", T, nil, { kills = 5, last = T - 100 })
			local c = B.post(book, "Fel", "Gank", T, nil, { kills = 1, last = T })
			local db = { players = {
				["Stabby-R"] = { name = "Stabby", deaths = 2, died = T - 50 },
				["Gank-R"] = { name = "Gank", deaths = 3, died = T - 500 },
			} }
			assert.equal(2, B.backfill(book, "Fel", db, T + 10))
			assert.same({ 5, T - 50 }, { b.kills, b.last })
			assert.same({ 3, T }, { c.kills, c.last })
			assert.equal(0, B.backfill(book, "Fel", db, T + 20))
		end)

		it("backfill reads a large dex in one pass", function()
			local db = { players = {}, killers = {} }
			local function name(i)
				return "P" .. string.char(97 + i % 26) .. string.char(97 + math.floor(i / 26) % 26)
					.. string.char(97 + math.floor(i / 676) % 26)
			end
			for i = 1, 3000 do
				db.players[name(i) .. "-R"] = { name = name(i), deaths = 1, died = T - i, count = 1 }
			end
			for i = 1, 200 do
				db.killers["K" .. name(i) .. "-R"] = { name = "K" .. name(i), count = 2, last = T - i }
			end
			for i = 1, B.MAX_OPEN do
				B.post(book, "Fel", name(i), T)
			end
			local normalise, calls = ns.Friends.normalise, 0
			ns.Friends.normalise = function(...)
				calls = calls + 1
				return normalise(...)
			end
			local updated = B.backfill(book, "Fel", db, T + 10)
			ns.Friends.normalise = normalise
			assert.equal(B.MAX_OPEN, updated)
			assert.is_true(calls <= 3200 + 10, tostring(calls))
			assert.equal(B.MAX_OPEN, count(book.list))
		end)
	end)
end)
