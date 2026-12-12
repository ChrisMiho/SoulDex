describe("BookNet", function()
	local STUBBED = {
		"LibStub", "CreateFrame", "C_Timer", "GetTime", "time", "UnitName", "Ambiguate",
		"IsInGuild", "IsInRaid", "IsInGroup", "ChatFrame_AddMessageEventFilter", "ERR_CHAT_PLAYER_NOT_FOUND_S",
		"GetNumGroupMembers", "GetNumGuildMembers", "GetGuildRosterInfo", "issecretvalue", "date", "UnitClass",
		"GetGuildInfo", "C_ChatInfo", "IsEncounterInProgress", "GetServerTime", "UnitIsPlayer", "UnitCanAttack",
		"UnitGUID", "UnitLevel", "UnitClassification", "UnitCreatureType", "UnitCreatureFamily", "UnitRace",
		"GetRealmName", "geterrorhandler", "PlaySound",
	}
	local T = 1800000000
	local saved, ns, sent, printed, clock, wall, timers, onEvent, tick, refuseSends, chatLock, bounties, errors
	local B, Comm

	before_each(function()
		saved = {}
		for _, name in ipairs(STUBBED) do
			saved[name] = _G[name]
		end
		sent, printed, timers, bounties, errors = {}, {}, {}, {}, {}
		clock, wall = 100, T
		onEvent, tick, refuseSends, chatLock = nil, nil, false, false
		local AceComm = {
			Embed = function(_, target)
				target.RegisterComm = function() end
				target.SendCommMessage = function(_, _, text, dist, target2, _, callback, arg)
					sent[#sent + 1] = { text = text, dist = dist, target = target2, kind = text:sub(1, 1) }
					if callback then
						if refuseSends then
							callback(arg, #text, #text, false)
						else
							callback(arg, #text, #text)
						end
					end
				end
			end,
		}
		_G.LibStub = function(name) return name == "AceComm-3.0" and AceComm or nil end
		_G.CreateFrame = function()
			return { RegisterEvent = function() end, SetScript = function(_, _, fn) onEvent = fn end }
		end
		_G.C_Timer = {
			After = function(delay, fn) timers[#timers + 1] = { delay = delay, fn = fn } end,
			NewTicker = function(_, fn) tick = fn end,
		}
		_G.GetTime = function() return clock end
		_G.time = function() return wall end
		_G.GetServerTime = nil
		_G.date = os.date
		_G.UnitName = function(unit)
			if unit == "target" then
				return "Stabby"
			end
			return "Fel"
		end
		_G.UnitClass = function(unit)
			if unit == "target" then
				return "Rogue", "ROGUE"
			end
			return "Warlock", "WARLOCK"
		end
		_G.UnitIsPlayer = function() return true end
		_G.UnitCanAttack = function() return true end
		_G.UnitGUID = function() return "Player-1-0000ABCD" end
		_G.GetRealmName = function() return "Realm" end
		_G.Ambiguate = function(name) return name end
		_G.IsInGuild = function() return true end
		_G.GetGuildInfo = function() return "Coven", "Member", 1 end
		_G.IsInRaid = function() return false end
		_G.IsInGroup = function() return false end
		_G.ChatFrame_AddMessageEventFilter = function() end
		_G.ERR_CHAT_PLAYER_NOT_FOUND_S = "No player named '%s' is currently playing."
		_G.C_ChatInfo = { InChatMessagingLockdown = function() return chatLock end }
		_G.IsEncounterInProgress = function() return false end
		_G.geterrorhandler = function()
			return function(err) errors[#errors + 1] = err end
		end

		ns = { RaidData = {}, Print = function(text) printed[#printed + 1] = text end }
		for _, file in ipairs({
			"Themes", "Settings", "Raids", "Points", "Rarity", "Ranks", "Flavour", "Dex", "Milestones", "View", "UIFormat",
			"Version", "Comm", "Friends", "BlackBook", "BookView", "Shards", "Capture", "Net", "BookNet",
		}) do
			LoadAddonFile("src/" .. file .. ".lua", ns)
		end
		B, Comm = ns.BlackBook, ns.Comm
		table.insert(ns.onBounty, function(bounty, role)
			bounties[#bounties + 1] = { target = bounty.target, poster = bounty.poster, by = bounty.claimedBy, role = role }
		end)
	end)

	after_each(function()
		for _, name in ipairs(STUBBED) do
			_G[name] = saved[name]
		end
	end)

	local function start(db)
		db = db or {}
		db.settings = ns.Settings.normalise(db.settings)
		ns.db = db
		ns.dex = ns.Dex.new(db)
		for _, fn in ipairs(ns.onLoaded) do
			fn(db)
		end
		return db
	end

	local function kinds(kind, dist)
		local out = {}
		for _, m in ipairs(sent) do
			if m.kind == kind and (not dist or m.dist == dist) then
				out[#out + 1] = m
			end
		end
		return out
	end

	local function runTimers()
		local due = timers
		timers = {}
		for _, t in ipairs(due) do
			t.fn()
		end
	end

	local function hear(text, dist, from)
		ns.Net:OnCommReceived("SoulDex", text, dist or "GUILD", from or "Bob-Realm")
	end

	local function bookOf(rows)
		return Comm.encodeBook(rows)
	end

	local function claimed(name, at)
		for _, fn in ipairs(ns.onCatch) do
			fn({ isNew = true }, { kind = "player", info = { name = name, realm = "Realm" }, ctx = { time = at or wall } })
		end
	end

	describe("pure rules", function()
		it("sends the book at login, to a newcomer and when it changed; otherwise at a slow heartbeat", function()
			local N = ns.BookNet
			assert.is_true(N.bookDue("login", false, 50, 60))
			assert.is_true(N.bookDue("newcomer", false, 50, 60))
			assert.is_true(N.bookDue("heartbeat", true, 50, 60))
			assert.is_true(N.bookDue("heartbeat", false, nil, 60))
			assert.is_false(N.bookDue("heartbeat", false, 50, 949))
			assert.is_true(N.bookDue("heartbeat", false, 50, 950))
			assert.is_false(N.bookDue("claim", false, 50, 60))
			assert.is_false(N.bookDue("retry", false, 50, 60))
			assert.is_false(N.bookDue("group", false, 50, 349))
			assert.is_true(N.bookDue("group", false, 50, 350))
		end)

		it("whispers the book to an asker once a session even when empty, when it changed, or every 15 minutes", function()
			local N = ns.BookNet
			assert.is_true(N.whisperDue(nil, 0, 100, 0))
			assert.is_true(N.whisperDue(nil, 0, 100, 2))
			assert.is_false(N.whisperDue({ rev = 3, at = 100 }, 3, 500, 2))
			assert.is_true(N.whisperDue({ rev = 3, at = 100 }, 4, 101, 0))
			assert.is_true(N.whisperDue({ rev = 3, at = 100 }, 3, 1000, 2))
		end)

		it("the model and the wire count time from the same moment", function()
			assert.equal(Comm.EPOCH, B.EPOCH)
			assert.equal("2026-01-01 00:00:00", os.date("!%Y-%m-%d %H:%M:%S", Comm.EPOCH))
		end)

		it("spreads gossip over a few seconds by name", function()
			local N = ns.BookNet
			assert.equal(N.gossipDelay("Fel"), N.gossipDelay("Fel"))
			for _, name in ipairs({ "Fel", "Bob", "Zed", "", "Forgot Shards" }) do
				local delay = N.gossipDelay(name)
				assert.is_true(delay >= 1 and delay <= 5)
			end
			assert.equal(1, N.gossipDelay(nil))
		end)

		it("spreads the answers to a newcomer over ten seconds by name", function()
			local N = ns.BookNet
			assert.equal(N.newcomerDelay("Fel"), N.newcomerDelay("Fel"))
			local seen = {}
			for _, name in ipairs({ "Fel", "Bob", "Zed", "Abe", "Forgot Shards", "Vex", "Mal", "Kor" }) do
				local delay = N.newcomerDelay(name)
				assert.is_true(delay >= 0 and delay <= 10)
				seen[delay] = true
			end
			assert.is_truthy(next(seen, next(seen)))
			assert.equal(0, N.newcomerDelay(nil))
		end)

		it("trusts a claim on a bounty it knows, on the sender's own, or on a friend's; never a new one of yours", function()
			local N = ns.BookNet
			local friends = { Zed = {} }
			assert.is_true(N.trusts({ poster = "Abe" }, "Bob", "Fel", friends, true))
			assert.is_true(N.trusts({ poster = "Fel" }, "Bob", "Fel", friends, true))
			assert.is_true(N.trusts({ poster = "Bob" }, "Bob", "Fel", friends, false))
			assert.is_true(N.trusts({ poster = "Zed" }, "Bob", "Fel", friends, false))
			assert.is_false(N.trusts({ poster = "Abe" }, "Bob", "Fel", friends, false))
			assert.is_false(N.trusts({ poster = "Fel" }, "Bob", "Fel", friends, false))
		end)
	end)

	describe("start-up", function()
		it("normalises the saved book and drops damaged rows", function()
			local db = start({ blackBook = { list = { junk = 4 } } })
			assert.same({ list = {} }, db.blackBook)
			assert.same({}, printed)
		end)

		it("drops the open bounties of people no longer on Friends", function()
			local db = start({
				friends = { Bob = { added = true } },
				blackBook = { list = {
					["Bob:5"] = { id = 5, target = "Stabby", poster = "Bob", posted = T - 50 },
					["Zed:6"] = { id = 6, target = "Stabby", poster = "Zed", posted = T - 50 },
					["Fel:7"] = { id = 7, target = "Stabby", poster = "Fel", posted = T - 50 },
				} },
			})
			assert.is_truthy(db.blackBook.list["Bob:5"])
			assert.is_nil(db.blackBook.list["Zed:6"])
			assert.is_truthy(db.blackBook.list["Fel:7"])
		end)
	end)

	describe("posting and withdrawing", function()
		it("posts, says so, and sends the book to the guild at once", function()
			local db = start()
			local b = ns.BookNet.post("stabby", "camped the boat")
			assert.equal("Stabby", b.target)
			assert.equal(b, db.blackBook.list[B.key("Fel", b.id)])
			assert.same({ "Bounty posted: the soul of Stabby." }, printed)
			local books = kinds("B", "GUILD")
			assert.equal(1, #books)
			assert.same({ { id = b.id, target = "Stabby", posted = T, reason = "camped the boat" } },
				Comm.decodeBook(books[1].text))
		end)

		it("a second change inside 30 s waits, then one book carries both", function()
			start()
			ns.BookNet.post("Stabby")
			clock = clock + 5
			ns.BookNet.post("Gank")
			ns.BookNet.post("Camper")
			assert.equal(1, #kinds("B"))
			assert.equal(1, #timers)
			assert.equal(25, timers[1].delay)
			clock = clock + 25
			runTimers()
			local books = kinds("B")
			assert.equal(2, #books)
			assert.equal(3, #Comm.decodeBook(books[2].text))
		end)

		it("says why a bounty was refused, and sends nothing", function()
			start()
			assert.is_nil(ns.BookNet.post("B0b"))
			assert.is_nil(ns.BookNet.post("fel"))
			assert.same({ "That isn't a character name.", "You can't put a bounty on yourself." }, printed)
			assert.equal(0, #sent)
		end)

		it("changes the reason of your own bounty, says so, and sends the book once", function()
			local db = start()
			local b = ns.BookNet.post("Stabby", "camped the boat")
			clock = clock + 60
			assert.equal(b, ns.BookNet.setReason(B.key("Fel", b.id), "ganked me"))
			assert.equal("Bounty reason changed: Stabby.", printed[2])
			assert.equal("ganked me", db.blackBook.list[B.key("Fel", b.id)].reason)
			local books = kinds("B", "GUILD")
			assert.equal(2, #books)
			assert.equal("ganked me", Comm.decodeBook(books[2].text)[1].reason)
		end)

		it("prints and sends nothing when the reason does not change or the row is not yours", function()
			start()
			local b = ns.BookNet.post("Stabby", "camped the boat")
			local before = #sent
			assert.is_nil(ns.BookNet.setReason(B.key("Fel", b.id), "camped the boat"))
			assert.is_nil(ns.BookNet.setReason("Bob:5", "x"))
			assert.equal(1, #printed)
			assert.equal(before, #sent)
		end)

		it("withdraws your own bounty and sends the book without it", function()
			local db = start()
			local b = ns.BookNet.post("Stabby")
			clock = clock + 60
			assert.equal(b, ns.BookNet.withdraw(B.key("Fel", b.id)))
			assert.equal("Bounty withdrawn: Stabby walks free.", printed[2])
			assert.same({}, db.blackBook.list)
			local books = kinds("B")
			assert.equal(2, #books)
			assert.equal("B\t1", books[2].text)
			assert.is_nil(ns.BookNet.withdraw("Bob:5"))
			assert.equal(2, #printed)
		end)

		it("holds the book during a chat lock and sends it when the lock lifts", function()
			start()
			chatLock = true
			ns.BookNet.post("Stabby")
			assert.equal(0, #sent)
			onEvent(nil, "ENCOUNTER_END")
			assert.equal(0, #sent)
			chatLock = false
			onEvent(nil, "ENCOUNTER_END")
			assert.equal(1, #kinds("B", "GUILD"))
		end)

		it("sends a book the game refused again at the next tick", function()
			start()
			refuseSends = true
			ns.BookNet.post("Stabby")
			assert.equal(1, #kinds("B"))
			refuseSends = false
			clock = clock + 60
			tick()
			assert.equal(2, #kinds("B"))
			clock = clock + 60
			tick()
			assert.equal(2, #kinds("B"))
		end)

		it("posts the current target when it is an enemy player with a readable name", function()
			local db = start()
			local b = ns.BookNet.postTarget("ganker")
			assert.equal("Stabby", b.target)
			assert.equal("ROGUE", b.class)
			assert.equal("ganker", b.reason)
			assert.equal(b, db.blackBook.list[B.key("Fel", b.id)])
		end)

		it("a typed post takes details from the dex", function()
			local db = start({
				players = { ["Stabby-R"] = {
					name = "Stabby", class = "ROGUE", lastLevel = 38, race = "Orc", guild = "Knives", deaths = 2, died = T - 60,
				} },
			})
			local b = ns.BookNet.post("Stabby")
			assert.equal("ROGUE", b.class)
			assert.equal(38, b.level)
			assert.equal("Orc", b.race)
			assert.equal("Knives", b.guild)
			assert.equal(2, b.kills)
			assert.equal(T - 60, b.last)
			assert.equal(b, db.blackBook.list[B.key("Fel", b.id)])
		end)

		it("a target post takes the target's own details and the kill count", function()
			start({ players = { ["Stabby-R"] = { name = "Stabby", class = "MAGE", deaths = 1, died = T - 5 } } })
			_G.UnitLevel = function() return 41 end
			_G.UnitRace = function() return "Undead", "Scourge" end
			local b = ns.BookNet.postTarget()
			assert.equal("ROGUE", b.class)
			assert.equal(41, b.level)
			assert.equal("Undead", b.race)
			assert.equal("Coven", b.guild)
			assert.equal(1, b.kills)
		end)

		it("a suggestion's class fills only what the details left empty", function()
			start()
			local b = ns.BookNet.post("Stabby", nil, { class = "ROGUE" })
			assert.equal("ROGUE", b.class)
			start({ players = { ["Gank-R"] = { name = "Gank", class = "MAGE" } } })
			local c = ns.BookNet.post("Gank", nil, { class = "ROGUE" })
			assert.equal("MAGE", c.class)
		end)

		it("posts no target that is friendly, not a player, or hidden", function()
			local db = start()
			_G.UnitCanAttack = function() return false end
			assert.is_nil(ns.BookNet.postTarget())
			_G.UnitCanAttack = function() return true end
			_G.UnitIsPlayer = function() return false end
			assert.is_nil(ns.BookNet.postTarget())
			_G.UnitIsPlayer = function() return true end
			local secret = {}
			_G.issecretvalue = function(v) return rawequal(v, secret) end
			_G.UnitName = function(unit)
				if unit == "target" then
					return secret
				end
				return "Fel"
			end
			assert.is_nil(ns.BookNet.postTarget())
			_G.UnitName = function(unit)
				if unit == "target" then
					return "Stabby"
				end
				return "Fel"
			end
			_G.UnitCanAttack = function() return secret end
			assert.is_nil(ns.BookNet.postTarget())
			assert.same({}, db.blackBook.list)
			assert.equal(4, #printed)
			assert.equal("Type a name, or target an enemy player whose name you can read first.", printed[1])
			assert.equal(0, #sent)
		end)
	end)

	describe("a friend's book", function()
		it("keeps a guild member's bounties and announces a fresh one in one line", function()
			local db = start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 30, reason = "ganker" } }))
			assert.same({ id = 5, target = "Stabby", poster = "Bob", posted = T - 30, reason = "ganker" },
				db.blackBook.list["Bob:5"])
			assert.same({ "Bob wants the soul of Stabby. It's in the Black Book." }, printed)
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 30, reason = "ganker" } }))
			assert.equal(1, #printed)
		end)

		it("a login sync of old bounties and old trophies prints nothing and fires no hook", function()
			local db = start()
			hear(bookOf({
				{ id = 5, target = "Stabby", posted = T - 5000 },
				{ id = 6, target = "Gank", posted = T - 6000 },
				{ id = 7, target = "Camper", posted = T - 9000, claimedBy = "Zed", claimedAt = T - 7000 },
			}))
			assert.same({}, printed)
			assert.same({}, bounties)
			assert.is_true(db.blackBook.list["Bob:7"].told)
			assert.equal(3, #B.open(db.blackBook) + #B.claimed(db.blackBook))
		end)

		it("stays silent with Black Book messages switched off", function()
			local db = start({ settings = { bookChat = false } })
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 30 } }))
			assert.same({}, printed)
			assert.is_truthy(db.blackBook.list["Bob:5"])
		end)

		it("is ignored from a whisperer who was never added, and from a non-warlock", function()
			local db = start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 30 } }), "WHISPER", "Stranger-Realm")
			assert.same({}, db.blackBook.list)
			_G.UnitClass = function() return "Mage", "MAGE" end
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 30 } }), "GUILD", "Mage-Realm")
			assert.same({}, db.blackBook.list)
			assert.same({}, printed)
		end)

		it("is accepted by whisper from an added friend", function()
			local db = start({ friends = { Zed = { added = true } } })
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 30 } }), "WHISPER", "Zed-Realm")
			assert.is_truthy(db.blackBook.list["Zed:5"])
		end)

		it("a damaged book changes nothing", function()
			local db = start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 30 } }))
			hear("B\t1\n5\tStabby")
			hear("B\t1\nx\tStabby\t5\t\t\t0")
			assert.is_truthy(db.blackBook.list["Bob:5"])
			assert.equal(1, #printed)
		end)

		it("refuses rows posted or claimed more than 10 minutes in the future", function()
			local db = start()
			hear(bookOf({
				{ id = 5, target = "Stabby", posted = T + 5000 },
				{ id = 6, target = "Gank", posted = T - 5000, claimedBy = "Zed", claimedAt = T + 5000 },
			}))
			assert.same({}, db.blackBook.list)
			assert.same({}, printed)
			assert.same({}, bounties)
		end)

		it("says several fresh claims from one book in one line", function()
			local db = start()
			hear(bookOf({
				{ id = 5, target = "Stabby", posted = T - 5000, claimedBy = "Zed", claimedAt = T - 30 },
				{ id = 6, target = "Gank", posted = T - 5000, claimedBy = "Zed", claimedAt = T - 20 },
				{ id = 7, target = "Camper", posted = T - 5000, claimedBy = "Abe", claimedAt = T - 10 },
				{ id = 8, target = "Rat", posted = T - 9000, claimedBy = "Abe", claimedAt = T - 7000 },
			}))
			assert.same({ "3 of Bob's bounties were claimed." }, printed)
			assert.equal(3, #bounties)
			assert.is_true(db.blackBook.list["Bob:8"].told)
			hear(bookOf({
				{ id = 9, target = "Lurk", posted = T - 5000, claimedBy = "Zed", claimedAt = T - 30 },
			}))
			assert.equal("Bounty claimed: Zed took the soul of Lurk.", printed[2])
		end)

		it("replaces a row that disagrees with the poster's own, and does not gossip about it", function()
			local db = start()
			hear(Comm.encodeClaim({
				id = 5, poster = "Bob", target = "Wrong", posted = T - 5000, claimedBy = "Zed", claimedAt = T - 4000,
			}), "GUILD", "Zed-Realm")
			db.friends.Bob = db.friends.Bob or {}
			hear(Comm.encodeClaim({
				id = 5, poster = "Bob", target = "Wrong", posted = T - 5000, claimedBy = "Zed", claimedAt = T - 4000,
			}), "GUILD", "Zed-Realm")
			assert.equal("Wrong", db.blackBook.list["Bob:5"].target)
			clock = clock + 400
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			assert.equal("Stabby", db.blackBook.list["Bob:5"].target)
			assert.is_nil(db.blackBook.list["Bob:5"].claimedBy)
			runTimers()
			assert.equal(0, #kinds("C"))
		end)

		it("withdraws what the poster no longer lists", function()
			local db = start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 30 } }))
			hear("B\t1")
			assert.same({}, db.blackBook.list)
		end)
	end)

	describe("claiming", function()
		it("a claimed player with an open bounty: marked, one line, sent at once, hook as claimer", function()
			local db = start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			wall = T + 10
			claimed("Stabby")
			local b = db.blackBook.list["Bob:5"]
			assert.equal("Fel", b.claimedBy)
			assert.equal(T + 10, b.claimedAt)
			assert.same({ "Bounty claimed: you took the soul of Stabby, wanted by Bob." }, printed)
			local claims = kinds("C", "GUILD")
			assert.equal(1, #claims)
			assert.same({ id = 5, poster = "Bob", target = "Stabby", posted = T - 5000, claimedBy = "Fel", claimedAt = T + 10 },
				Comm.decodeClaim(claims[1].text))
			assert.same({ { target = "Stabby", poster = "Bob", by = "Fel", role = "claimer" } }, bounties)
		end)

		it("your own bounty claimed by you goes out as a claim and in your book", function()
			start()
			ns.BookNet.post("Stabby")
			wall, clock = T + 100, clock + 100
			claimed("Stabby")
			assert.equal("Bounty claimed: you took the soul of Stabby, your own bounty.", printed[2])
			assert.equal(1, #kinds("C"))
			local books = kinds("B")
			assert.equal(2, #books)
			assert.equal("Fel", Comm.decodeBook(books[2].text)[1].claimedBy)
			assert.equal("claimer", bounties[1].role)
		end)

		it("uses the time of the kill for a soul named late", function()
			local db = start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 20 } }))
			wall = T + 60
			claimed("Stabby", T - 30)
			assert.is_nil(db.blackBook.list["Bob:5"].claimedBy)
			claimed("Stabby", T + 5)
			assert.equal(T + 5, db.blackBook.list["Bob:5"].claimedAt)
		end)

		it("does nothing for a mob, an unknown soul, or a player nobody wants", function()
			local db = start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			for _, fn in ipairs(ns.onCatch) do
				fn({}, { kind = "mob", info = { name = "Stabby" }, ctx = { time = T } })
				fn({}, { kind = "player", info = {}, ctx = { time = T } })
				fn({}, nil)
			end
			claimed("Gank")
			assert.is_nil(db.blackBook.list["Bob:5"].claimedBy)
			assert.same({}, printed)
			assert.equal(0, #kinds("C"))
		end)

		it("owes a claim made during a chat lock and sends it when the lock lifts", function()
			start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			chatLock = true
			claimed("Stabby")
			assert.equal(0, #kinds("C"))
			chatLock = false
			onEvent(nil, "PLAYER_REGEN_ENABLED")
			assert.equal(1, #kinds("C", "GUILD"))
			onEvent(nil, "PLAYER_REGEN_ENABLED")
			assert.equal(1, #kinds("C"))
		end)

		it("sends a claim the game refused again", function()
			start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			refuseSends = true
			claimed("Stabby")
			assert.equal(1, #kinds("C"))
			refuseSends = false
			tick()
			assert.equal(2, #kinds("C"))
			tick()
			assert.equal(2, #kinds("C"))
		end)

		it("whispers the claim to added friends who are online", function()
			start({ friends = {
				Zed = { added = true, seen = T - 60 },
				Abe = { added = true, seen = T - 6000 },
				Bob = { added = false, seen = T - 60 },
			} })
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			claimed("Stabby")
			local whispers = kinds("C", "WHISPER")
			assert.equal(1, #whispers)
			assert.equal("Zed", whispers[1].target)
		end)

		it("one failing bounty hook does not stop the next", function()
			start()
			table.insert(ns.onBounty, 1, function()
				error("boom")
			end)
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			claimed("Stabby")
			assert.equal(1, #bounties)
			assert.equal(1, #errors)
		end)
	end)

	describe("a claim heard from a friend", function()
		local function claimText(by, at, poster)
			return Comm.encodeClaim({
				id = 5, poster = poster or "Bob", target = "Stabby", posted = T - 5000, claimedBy = by, claimedAt = at,
			})
		end

		it("marks the bounty, prints once, and fires the hook as a witness", function()
			local db = start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			hear(claimText("Zed", T - 5), "GUILD", "Zed-Realm")
			hear(claimText("Zed", T - 5), "GUILD", "Zed-Realm")
			hear(claimText("Zed", T - 5), "GUILD", "Abe-Realm")
			assert.equal("Zed", db.blackBook.list["Bob:5"].claimedBy)
			assert.same({ "Bounty claimed: Zed took the soul of Stabby." }, printed)
			assert.same({ { target = "Stabby", poster = "Bob", by = "Zed", role = "witness" } }, bounties)
		end)

		it("tells the poster their bounty was claimed, however long ago", function()
			local db = start({ blackBook = { list = {
				["Fel:5"] = { id = 5, target = "Stabby", poster = "Fel", posted = T - 5000 },
			} } })
			hear(claimText("Zed", T - 4000, "Fel"), "GUILD", "Abe-Realm")
			assert.equal("Zed", db.blackBook.list["Fel:5"].claimedBy)
			assert.same({ "Bounty claimed: Zed took the soul of Stabby, as you asked." }, printed)
			assert.equal("poster", bounties[1].role)
		end)

		describe("the bounty popup", function()
			local shown, sounds, savedPlay

			before_each(function()
				shown, sounds = {}, {}
				savedPlay = _G.PlaySound
				_G.PlaySound = function(kit) sounds[#sounds + 1] = kit end
				ns.Toast = {
					showBounty = function(card) shown[#shown + 1] = card end,
					show = function() error("the soul popup is not the bounty's") end,
				}
			end)

			after_each(function()
				_G.PlaySound = savedPlay
			end)

			it("shows the claimer one popup for every bounty the soul settled", function()
				start()
				hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
				hear(bookOf({ { id = 9, target = "Stabby", posted = T - 4000 } }), "GUILD", "Zed-Realm")
				wall = T + 10
				claimed("Stabby")
				assert.same({}, shown)
				runTimers()
				assert.equal(1, #shown)
				assert.equal("claimer", shown[1].role)
				assert.equal("Fel", shown[1].me)
				assert.equal(2, #shown[1].bounties)
				assert.equal("Stabby", shown[1].bounties[1].target)
				assert.same({ 8459 }, sounds)
			end)

			it("shows the poster a popup when a friend claims their bounty", function()
				start({ blackBook = { list = {
					["Fel:5"] = { id = 5, target = "Stabby", poster = "Fel", posted = T - 5000 },
				} } })
				hear(claimText("Zed", T - 4000, "Fel"), "GUILD", "Zed-Realm")
				hear(claimText("Zed", T - 4000, "Fel"), "GUILD", "Abe-Realm")
				assert.equal(1, #shown)
				assert.equal("poster", shown[1].role)
				assert.equal("Zed", shown[1].bounties[1].claimedBy)
				assert.equal("Stabby", shown[1].bounties[1].target)
				assert.same({ 878 }, sounds)
			end)

			it("shows it with Black Book messages off, and not with the popup off", function()
				start({ settings = { bookChat = false }, blackBook = { list = {
					["Fel:5"] = { id = 5, target = "Stabby", poster = "Fel", posted = T - 5000 },
					["Fel:6"] = { id = 6, target = "Gank", poster = "Fel", posted = T - 5000 },
				} } })
				hear(claimText("Zed", T - 4000, "Fel"), "GUILD", "Zed-Realm")
				assert.same({}, printed)
				assert.equal(1, #shown)
				ns.db.settings.popup, ns.db.settings.sound = false, false
				hear(Comm.encodeClaim({
					id = 6, poster = "Fel", target = "Gank", posted = T - 5000, claimedBy = "Zed", claimedAt = T - 10,
				}), "GUILD", "Zed-Realm")
				assert.equal(1, #shown)
				assert.same({ 878 }, sounds)
			end)

			it("shows a witness nothing", function()
				start()
				hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
				hear(claimText("Zed", T - 5), "GUILD", "Zed-Realm")
				runTimers()
				assert.equal("witness", bounties[1].role)
				assert.same({}, shown)
				assert.same({}, sounds)
			end)
		end)

		it("fires the hook but prints nothing with Black Book messages off", function()
			start({ settings = { bookChat = false } })
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			hear(claimText("Zed", T - 5), "GUILD", "Zed-Realm")
			assert.same({}, printed)
			assert.equal("witness", bounties[1].role)
		end)

		it("keeps an old claim on a bounty it never saw as a silent trophy", function()
			local db = start()
			hear(claimText("Zed", T - 4000), "GUILD", "Bob-Realm")
			assert.equal("Zed", db.blackBook.list["Bob:5"].claimedBy)
			assert.same({}, printed)
			assert.same({}, bounties)
		end)

		it("ignores a claim on a stranger's bounty it never saw, and on a bounty of yours it doesn't have", function()
			local db = start()
			hear(claimText("Zed", T - 5, "Abe"), "GUILD", "Zed-Realm")
			hear(claimText("Zed", T - 5, "Fel"), "GUILD", "Zed-Realm")
			assert.same({}, db.blackBook.list)
			assert.same({}, printed)
		end)

		it("keeps the earlier of two claims without a second line", function()
			local db = start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			hear(claimText("Zed", T - 5), "GUILD", "Zed-Realm")
			hear(claimText("Abe", T - 50), "GUILD", "Abe-Realm")
			assert.equal("Abe", db.blackBook.list["Bob:5"].claimedBy)
			assert.equal(1, #printed)
			assert.equal(1, #bounties)
		end)

		it("ignores a claim dated more than 10 minutes in the future", function()
			local db = start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			hear(claimText("Zed", T + 700), "GUILD", "Zed-Realm")
			assert.is_nil(db.blackBook.list["Bob:5"].claimedBy)
			hear(Comm.encodeClaim({
				id = 9, poster = "Bob", target = "Rat", posted = T + 700, claimedBy = "Zed", claimedAt = T + 800,
			}), "GUILD", "Bob-Realm")
			assert.is_nil(db.blackBook.list["Bob:9"])
			assert.same({}, printed)
			assert.same({}, bounties)
		end)

		it("ignores a claim that names you as the claimer: you know your own claims", function()
			local db = start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			hear(claimText("Fel", T - 5), "GUILD", "Zed-Realm")
			assert.is_nil(db.blackBook.list["Bob:5"].claimedBy)
			hear(Comm.encodeClaim({
				id = 9, poster = "Bob", target = "Rat", posted = T - 5000, claimedBy = "Fel", claimedAt = T - 5,
			}), "GUILD", "Bob-Realm")
			assert.is_nil(db.blackBook.list["Bob:9"])
			assert.same({}, printed)
			assert.same({}, bounties)
		end)

		it("ignores a damaged claim", function()
			local db = start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			hear("C\t1\t5\tBob\tStabby")
			hear(claimText("Z3d", T - 5), "GUILD", "Zed-Realm")
			hear(claimText("Zed", T - 6000), "GUILD", "Zed-Realm")
			assert.is_nil(db.blackBook.list["Bob:5"].claimedBy)
		end)
	end)

	describe("gossip", function()
		local function claimedBook()
			local db = start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			claimed("Stabby")
			runTimers()
			sent = {}
			clock = clock + 400
			return db
		end

		it("answers a book that lists a claimed bounty as open with the claim, on that channel", function()
			claimedBook()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			assert.equal(0, #sent)
			assert.equal(1, #timers)
			runTimers()
			local claims = kinds("C")
			assert.equal(1, #claims)
			assert.equal("GUILD", claims[1].dist)
			assert.equal("Fel", Comm.decodeClaim(claims[1].text).claimedBy)
		end)

		it("answers a whispered book by whisper", function()
			local db = claimedBook()
			db.friends.Bob = { added = true }
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }), "WHISPER")
			runTimers()
			local claims = kinds("C")
			assert.equal(1, #claims)
			assert.equal("WHISPER", claims[1].dist)
			assert.equal("Bob-Realm", claims[1].target)
		end)

		it("at most once per bounty in five minutes", function()
			claimedBook()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			runTimers()
			clock = clock + 200
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			runTimers()
			assert.equal(1, #kinds("C"))
			clock = clock + 200
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			runTimers()
			assert.equal(2, #kinds("C"))
		end)

		it("answers a poster who comes back soon after your claim", function()
			start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			claimed("Stabby")
			runTimers()
			sent = {}
			clock = clock + 30
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			runTimers()
			assert.equal(1, #kinds("C"))
		end)

		it("answers a poster who comes back soon after a claim you only heard", function()
			start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			hear(Comm.encodeClaim({
				id = 5, poster = "Bob", target = "Stabby", posted = T - 5000, claimedBy = "Zed", claimedAt = T - 5,
			}), "GUILD", "Zed-Realm")
			clock = clock + 5
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			runTimers()
			assert.equal(0, #kinds("C"))
			clock = clock + 25
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			runTimers()
			assert.equal(1, #kinds("C"))
		end)

		it("a claim heard does not shorten the wait after your own gossip", function()
			claimedBook()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			runTimers()
			assert.equal(1, #kinds("C"))
			clock = clock + 10
			hear(Comm.encodeClaim({
				id = 5, poster = "Bob", target = "Stabby", posted = T - 5000, claimedBy = "Fel", claimedAt = T,
			}), "GUILD", "Zed-Realm")
			clock = clock + 30
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			runTimers()
			assert.equal(1, #kinds("C"))
		end)

		it("stays quiet when someone else answered first, or chat locked meanwhile", function()
			claimedBook()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			hear(Comm.encodeClaim({
				id = 5, poster = "Bob", target = "Stabby", posted = T - 5000, claimedBy = "Fel", claimedAt = T,
			}), "GUILD", "Zed-Realm")
			runTimers()
			assert.equal(0, #kinds("C"))
			clock = clock + 400
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			chatLock = true
			runTimers()
			assert.equal(0, #kinds("C"))
		end)
	end)

	describe("the book for an added friend", function()
		it("follows the answer to their ask, once per change", function()
			start()
			ns.BookNet.post("Stabby")
			sent = {}
			hear(Comm.encodeRequest("Q"), "WHISPER", "Zed-Realm")
			local books = kinds("B", "WHISPER")
			assert.equal(1, #books)
			assert.equal("Zed-Realm", books[1].target)
			clock = clock + 60
			hear(Comm.encodeRequest("Q"), "WHISPER", "Zed-Realm")
			assert.equal(1, #kinds("B", "WHISPER"))
			ns.BookNet.post("Gank")
			clock = clock + 60
			hear(Comm.encodeRequest("Q"), "WHISPER", "Zed-Realm")
			assert.equal(2, #kinds("B", "WHISPER"))
		end)

		it("is whispered once even when empty, so a withdrawal made before a relog still arrives", function()
			start()
			hear(Comm.encodeRequest("Q"), "WHISPER", "Zed-Realm")
			local books = kinds("B", "WHISPER")
			assert.equal(1, #books)
			assert.equal("B\t1", books[1].text)
			clock = clock + 60
			hear(Comm.encodeRequest("Q"), "WHISPER", "Zed-Realm")
			assert.equal(1, #kinds("B", "WHISPER"))
		end)

		it("is not whispered during a chat lock", function()
			start()
			ns.BookNet.post("Stabby")
			sent = {}
			chatLock = true
			clock = clock + 60
			hear(Comm.encodeRequest("Q"), "WHISPER", "Zed-Realm")
			assert.equal(0, #sent)
		end)
	end)

	describe("with the summary broadcast", function()
		it("goes out at login, and to a newcomer a few seconds later", function()
			start()
			ns.BookNet.post("Stabby")
			clock = clock + 100
			onEvent(nil, "PLAYER_ENTERING_WORLD")
			runTimers()
			assert.equal(1, #kinds("S", "GUILD"))
			assert.equal(2, #kinds("B", "GUILD"))
			clock = clock + 100
			hear(Comm.encodeSummary({ score = 1, mobs = 1, players = 0, raids = 0 }), "GUILD", "New-Realm")
			assert.equal(2, #kinds("S", "GUILD"))
			assert.equal(2, #kinds("B", "GUILD"))
			assert.equal(1, #timers)
			assert.equal(ns.BookNet.newcomerDelay("Fel"), timers[1].delay)
			runTimers()
			assert.equal(3, #kinds("B", "GUILD"))
		end)

		it("does not answer a newcomer with an empty book", function()
			start()
			onEvent(nil, "PLAYER_ENTERING_WORLD")
			runTimers()
			assert.equal(1, #kinds("B", "GUILD"))
			assert.equal("B\t1", kinds("B")[1].text)
			clock = clock + 100
			hear(Comm.encodeSummary({ score = 1, mobs = 1, players = 0, raids = 0 }), "GUILD", "New-Realm")
			runTimers()
			assert.equal(2, #kinds("S", "GUILD"))
			assert.equal(1, #kinds("B", "GUILD"))
		end)

		it("not with every heartbeat", function()
			start()
			onEvent(nil, "PLAYER_ENTERING_WORLD")
			runTimers()
			for _ = 1, 2 do
				clock = clock + 300
				tick()
			end
			assert.equal(3, #kinds("S", "GUILD"))
			assert.equal(1, #kinds("B", "GUILD"))
			clock = clock + 300
			tick()
			assert.equal(2, #kinds("B", "GUILD"))
		end)
	end)

	describe("an older SoulDex", function()
		it("a kind this copy doesn't know is dropped with no line, no send and no error", function()
			start()
			assert.has_no.errors(function()
				hear("Z\t1\tanything")
				hear("Z")
			end)
			assert.same({}, printed)
			assert.equal(0, #sent)
		end)
	end)

	describe("the diagnostic log", function()
		it("writes post, send, merge, claim and gossip under the book category", function()
			local lines = {}
			ns.log = function(cat, msg)
				if cat == "book" then
					lines[msg] = true
				end
			end
			start()
			ns.BookNet.post("Gank")
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			claimed("Stabby")
			clock = clock + 400
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			runTimers()
			hear(Comm.encodeClaim({
				id = 9, poster = "Bob", target = "Rat", posted = T - 5000, claimedBy = "Zed", claimedAt = T,
			}), "GUILD", "Zed-Realm")
			for _, msg in ipairs({ "start", "post", "book sent", "merge", "claim", "claim sent", "gossip", "claim heard",
				"bounty hook" }) do
				assert.is_true(lines[msg], msg)
			end
		end)
	end)
end)
