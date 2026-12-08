describe("Friends", function()
	local ns, Friends

	before_each(function()
		ns = {}
		LoadAddonFile("src/Friends.lua", ns)
		Friends = ns.Friends
	end)

	local function sum(score, mobs, players, raids)
		return { score = score, mobs = mobs or 0, players = players or 0, raids = raids or 0 }
	end

	it("keeps two-part names (WoW: Forever)", function()
		assert.equal("Forgot Shards", Friends.normalise("Forgot Shards"))
		assert.equal("Forgot Shards", Friends.normalise("forgot shards"))
		assert.equal("Forgot Shards", Friends.normalise("FORGOT SHARDS-Realm"))
		assert.equal("Forgot Shards", Friends.fullName("Forgot", "Shards"))
		assert.equal("Bob", Friends.fullName("Bob", nil))
		assert.equal("Bob", Friends.fullName("Bob", ""))
		assert.is_nil(Friends.fullName(nil, "Shards"))
	end)

	it("tidies saved keys: re-spells old ones and drops yourself", function()
		local store = {
			["Forgot shards"] = { added = false, seen = 5 },
			["Bob jones"] = { added = true, seen = 1 },
			["Bob Jones"] = { added = false, seen = 9, summary = { score = 3 } },
			["Ann"] = { added = true },
		}
		Friends.tidy(store, "Forgot Shards")
		assert.is_nil(store["Forgot shards"])
		assert.is_nil(store["Forgot Shards"])
		assert.is_nil(store["Bob jones"])
		assert.is_true(store["Bob Jones"].added)
		assert.equal(9, store["Bob Jones"].seen)
		assert.equal(3, store["Bob Jones"].summary.score)
		assert.is_true(store["Ann"].added)
	end)

	it("tidy forgets people you never added and haven't seen for 30 days", function()
		local day = 86400
		local now = 100 * day
		local store = {
			Old = { added = false, seen = now - 31 * day, summary = { score = 1 } },
			Edge = { added = false, seen = now - 30 * day },
			Recent = { added = false, seen = now - 5 * day },
			Pal = { added = true, seen = now - 300 * day },
			Waiting = { added = true },
			Blank = { added = false },
			["old jones"] = { added = false, seen = now - 40 * day },
		}
		Friends.tidy(store, "Fel", now)
		assert.is_nil(store.Old)
		assert.is_nil(store["Old Jones"])
		assert.is_not_nil(store.Edge)
		assert.is_not_nil(store.Recent)
		assert.is_not_nil(store.Pal)
		assert.is_not_nil(store.Waiting)
		assert.is_not_nil(store.Blank)
		local same = { Old = { added = false, seen = 1 } }
		Friends.tidy(same, "Fel")
		assert.is_not_nil(same.Old)
	end)

	it("normalises names", function()
		assert.equal("Stabbyface", Friends.normalise("stabbyface"))
		assert.equal("Stabbyface", Friends.normalise("Stabbyface-Forever"))
		assert.equal("Stabbyface", Friends.normalise("STABBYFACE"))
		assert.is_nil(Friends.normalise(""))
		assert.is_nil(Friends.normalise("-Realm"))
		assert.is_nil(Friends.normalise(nil))
	end)

	it("matches names whose first letter is non-ASCII", function()
		assert.equal(Friends.normalise("\195\139lric"), Friends.normalise("\195\171lric"))
		assert.equal(Friends.normalise("\195\171lric-Forever"), Friends.normalise("\195\139LRIC"))
		assert.equal("\195\139lric", Friends.normalise("\195\171lric"))
		assert.equal("\195\151x", Friends.normalise("\195\151X"))
		assert.equal("\195\134rith Stra\195\159e", Friends.normalise("\195\166rith stra\195\159e"))
		assert.equal("Ka\195\166l \195\134ris", Friends.normalise("KA\195\134L \195\166RIS"))
		assert.equal("\195\134rith", Friends.normalise("\195\134rith-Realm"))
		local store = {}
		Friends.add(store, "\195\171lric")
		Friends.merge(store, "\195\139lric-Forever", { score = 4 }, 10, false)
		assert.equal(4, store[Friends.normalise("\195\171lric")].summary.score)
	end)

	it("add then merge keeps added", function()
		local store = {}
		Friends.add(store, "bob")
		assert.is_true(store.Bob.added)
		Friends.merge(store, "Bob-Forever", sum(5), 100, false)
		assert.is_true(store.Bob.added)
		assert.equal(100, store.Bob.seen)
		assert.equal(5, store.Bob.summary.score)
	end)

	it("merge adds group or guild members as not added", function()
		local store = {}
		Friends.merge(store, "amy-Forever", sum(3), 50, true)
		assert.is_false(store.Amy.added)
		assert.equal(50, store.Amy.seen)
	end)

	it("merge ignores strangers not in the store", function()
		local store = {}
		Friends.merge(store, "zed", sum(3), 50, false)
		assert.is_nil(store.Zed)
	end)

	it("merge updates a person already in the store", function()
		local store = {}
		Friends.add(store, "zed")
		Friends.merge(store, "zed", sum(3), 50, false)
		assert.equal(3, store.Zed.summary.score)
	end)

	it("remove deletes everyone except an added person who is online (only un-added)", function()
		local store = {}
		Friends.add(store, "bob")
		Friends.merge(store, "bob", sum(1), 100, false)
		Friends.remove(store, "bob", 1000)
		assert.is_nil(store.Bob)

		Friends.add(store, "amy")
		Friends.merge(store, "amy", sum(1), 1000, true)
		Friends.remove(store, "amy", 1100)
		assert.is_not_nil(store.Amy)
		assert.is_false(store.Amy.added)

		Friends.merge(store, "cat", sum(1), 1000, true)
		Friends.remove(store, "cat", 1100)
		assert.is_nil(store.Cat)
	end)

	it("purge drops people not added and not kept", function()
		local store = {}
		Friends.add(store, "ann")
		Friends.merge(store, "bob", sum(1), 100, true)
		Friends.merge(store, "cat", sum(1), 100, true)
		assert.equal(1, Friends.purge(store, { Cat = true }))
		assert.is_not_nil(store.Ann)
		assert.is_nil(store.Bob)
		assert.is_not_nil(store.Cat)
	end)

	it("the leaderboard sorts when your name is unreadable", function()
		local store = {}
		Friends.merge(store, "bob", sum(0), 900, true)
		local ok, rows = pcall(Friends.leaderboard, store, { name = nil, summary = sum(0) }, 1000)
		assert.is_true(ok)
		assert.equal(2, #rows)
	end)

	it("orders the leaderboard and flags me", function()
		local store = {}
		Friends.merge(store, "bob", sum(50, 5, 1, 0), 900, true)
		Friends.merge(store, "amy", sum(50, 4, 1, 0), 100, true)
		Friends.add(store, "cat")
		local rows = Friends.leaderboard(store, { name = "Me", summary = sum(80, 9, 2, 1) }, 1000)
		assert.equal(4, #rows)
		assert.equal("Me", rows[1].name)
		assert.is_true(rows[1].isMe)
		assert.is_true(rows[1].online)
		assert.equal(80, rows[1].score)
		assert.equal(9, rows[1].mobs)
		assert.equal(1, rows[1].raids)
		assert.equal("Amy", rows[2].name)
		assert.is_false(rows[2].online)
		assert.equal("Bob", rows[3].name)
		assert.is_true(rows[3].online)
		assert.is_false(rows[3].isMe)
		assert.equal("Cat", rows[4].name)
		assert.equal(0, rows[4].score)
		assert.is_true(rows[4].added)
	end)

	it("knows three leaderboard views and turns anything else into all", function()
		assert.same({ "all", "mobs", "pvp" }, Friends.VIEWS)
		assert.equal("mobs", Friends.view("mobs"))
		assert.equal("pvp", Friends.view("pvp"))
		assert.equal("all", Friends.view("all"))
		assert.equal("all", Friends.view(nil))
		assert.equal("all", Friends.view(7))
		assert.equal("all", Friends.view("raids"))
	end)

	local function names(rows)
		local out = {}
		for i, r in ipairs(rows) do
			out[i] = r.name
		end
		return out
	end

	local function ranked(rows)
		local out = {}
		for i, r in ipairs(rows) do
			out[i] = r.ranked
		end
		return out
	end

	local function viewStore()
		local store = {}
		Friends.merge(store, "amy", sum(90, 4, 7, 0), 900, true)
		Friends.merge(store, "bob", sum(50, 12, 0, 0), 900, true)
		Friends.merge(store, "dan", sum(10, 12, 3, 0), 900, true)
		Friends.add(store, "cat")
		return store
	end

	it("the all view ranks by score and shows it, as with no view given", function()
		local me = { name = "Me", summary = sum(60, 9, 3, 1) }
		for _, view in ipairs({ "all", "junk" }) do
			local rows = Friends.leaderboard(viewStore(), me, 1000, view)
			assert.same({ "Amy", "Me", "Bob", "Dan", "Cat" }, names(rows))
			assert.same({ 90, 60, 50, 10, 0 }, ranked(rows))
		end
		local rows = Friends.leaderboard(viewStore(), me, 1000)
		assert.same({ "Amy", "Me", "Bob", "Dan", "Cat" }, names(rows))
		assert.same({ 90, 60, 50, 10, 0 }, ranked(rows))
	end)

	it("the mobs view ranks by unique mobs, ties by name, zero last", function()
		local rows = Friends.leaderboard(viewStore(), { name = "Me", summary = sum(60, 9, 3, 1) }, 1000, "mobs")
		assert.same({ "Bob", "Dan", "Me", "Amy", "Cat" }, names(rows))
		assert.same({ 12, 12, 9, 4, 0 }, ranked(rows))
		assert.is_true(rows[3].isMe)
		assert.equal(60, rows[3].score)
		assert.equal(90, rows[4].score)
	end)

	it("the pvp view ranks by players claimed, ties by name, zero last", function()
		local rows = Friends.leaderboard(viewStore(), { name = "Me", summary = sum(60, 9, 3, 1) }, 1000, "pvp")
		assert.same({ "Amy", "Dan", "Me", "Bob", "Cat" }, names(rows))
		assert.same({ 7, 3, 3, 0, 0 }, ranked(rows))
		assert.is_true(rows[3].isMe)
		assert.equal(12, rows[4].mobs)
	end)

	it("keeps a copy of a person's dex with the time it arrived", function()
		local store = {}
		Friends.add(store, "bob")
		assert.is_true(Friends.keepDex(store, "bob", "D\t1", 500))
		assert.equal("D\t1", store.Bob.dex)
		assert.equal(500, store.Bob.dexAt)
		local text, at = Friends.savedDex(store, "Bob")
		assert.equal("D\t1", text)
		assert.equal(500, at)
		Friends.keepDex(store, "Bob", "D\t1\nX", 600)
		assert.equal(600, store.Bob.dexAt)
		assert.is_false(Friends.keepDex(store, "Zed", "D\t1", 700))
		assert.is_nil(store.Zed)
		assert.is_false(Friends.keepDex(store, "Bob", nil, 700))
		assert.equal(600, store.Bob.dexAt)
		assert.is_nil(Friends.savedDex(store, "Zed"))
		Friends.dropDex(store, "Bob")
		assert.is_nil(store.Bob.dex)
		assert.is_nil(store.Bob.dexAt)
		assert.is_nil(Friends.savedDex(store, "Bob"))
	end)

	it("tidy keeps the newer saved dex when two spellings merge", function()
		local store = {
			["Bob jones"] = { added = true, seen = 1, dex = "old", dexAt = 10 },
			["Bob Jones"] = { added = false, seen = 9, dex = "new", dexAt = 20, dexSummary = { score = 4 } },
			["Ann smith"] = { added = true, seen = 1, dex = "mine", dexAt = 30, dexSummary = { score = 7 } },
			["Ann Smith"] = { added = false, seen = 9 },
		}
		Friends.tidy(store, "Fel")
		assert.equal("new", store["Bob Jones"].dex)
		assert.equal(20, store["Bob Jones"].dexAt)
		assert.equal("mine", store["Ann Smith"].dex)
		assert.equal(30, store["Ann Smith"].dexAt)
		assert.equal(7, store["Ann Smith"].dexSummary.score)
		assert.equal(4, store["Bob Jones"].dexSummary.score)
	end)

	it("remembers the numbers a saved dex came with and tells when it is still current", function()
		local store = {}
		Friends.merge(store, "bob", sum(10, 2, 0, 0), 100, true)
		Friends.keepDex(store, "Bob", "D\t1", 200, store.Bob.summary)
		assert.same(sum(10, 2, 0, 0), store.Bob.dexSummary)
		assert.are_not.equal(store.Bob.summary, store.Bob.dexSummary)
		assert.is_true(Friends.dexCurrent(store.Bob))
		Friends.merge(store, "Bob", sum(12, 3, 0, 0), 300, true)
		assert.is_false(Friends.dexCurrent(store.Bob))
		Friends.keepDex(store, "Bob", "D\t1", 400, nil)
		assert.is_nil(store.Bob.dexSummary)
		assert.is_false(Friends.dexCurrent(store.Bob))
		assert.is_false(Friends.dexCurrent({ summary = sum(1) }))
		assert.is_false(Friends.dexCurrent(nil))
		Friends.dropDex(store, "Bob")
		assert.is_nil(store.Bob.dexSummary)
	end)

	it("tells who is online", function()
		assert.is_true(Friends.isOnline({ seen = 900 }, 1000))
		assert.is_false(Friends.isOnline({ seen = 100 }, 1000))
		assert.is_false(Friends.isOnline({}, 1000))
		assert.is_false(Friends.isOnline(nil, 1000))
	end)
	it("tells a known non-warlock from a warlock or an unknown class", function()
		assert.is_true(Friends.notWarlock("MAGE"))
		assert.is_false(Friends.notWarlock("WARLOCK"))
		assert.is_false(Friends.notWarlock(nil))
		assert.is_false(Friends.notWarlock(""))
	end)

	it("drops everyone whose class is known and isn't warlock, added or not", function()
		local store = {
			Mage = { added = false },
			Priest = { added = true },
			Lock = { added = false },
			Unknown = { added = true },
		}
		local removed = Friends.dropNonWarlocks(store, { Mage = "MAGE", Priest = "PRIEST", Lock = "WARLOCK", Gone = "ROGUE" })
		assert.equal(2, removed)
		assert.is_nil(store.Mage)
		assert.is_nil(store.Priest)
		assert.is_not_nil(store.Lock)
		assert.is_not_nil(store.Unknown)
	end)
end)
