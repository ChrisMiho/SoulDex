describe("BookNet", function()
	local STUBBED = {
		"LibStub", "CreateFrame", "C_Timer", "GetTime", "time", "UnitName", "Ambiguate",
		"IsInGuild", "IsInRaid", "IsInGroup", "ChatFrame_AddMessageEventFilter", "ERR_CHAT_PLAYER_NOT_FOUND_S",
		"GetNumGroupMembers", "GetNumGuildMembers", "GetGuildRosterInfo", "issecretvalue", "date", "UnitClass",
		"GetGuildInfo", "C_ChatInfo", "IsEncounterInProgress", "GetServerTime", "UnitIsPlayer", "UnitCanAttack",
		"UnitGUID", "UnitLevel", "UnitClassification", "UnitCreatureType", "UnitCreatureFamily", "UnitRace",
		"GetRealmName", "geterrorhandler", "PlaySound", "IsInInstance", "SOUNDKIT", "UnitRace", "UnitFactionGroup",
	}
	local T = 1800000000
	local saved, ns, sent, printed, clock, wall, timers, onEvent, tick, refuseSends, chatLock, bounties, errors
	local holdSends, held
	local B, Comm

	before_each(function()
		saved = {}
		for _, name in ipairs(STUBBED) do
			saved[name] = _G[name]
		end
		sent, printed, timers, bounties, errors = {}, {}, {}, {}, {}
		clock, wall = 100, T
		onEvent, tick, refuseSends, chatLock = nil, nil, false, false
		holdSends, held = false, {}
		local AceComm = {
			Embed = function(_, target)
				target.RegisterComm = function() end
				target.SendCommMessage = function(_, _, text, dist, target2, _, callback, arg)
					sent[#sent + 1] = { text = text, dist = dist, target = target2, kind = text:sub(1, 1) }
					if callback and holdSends then
						held[#held + 1] = { fn = callback, arg = arg, size = #text, target = target2, kind = text:sub(1, 1) }
					elseif callback then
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
		_G.IsInInstance = function() return false, "none" end
		_G.SOUNDKIT = nil
		_G.UnitFactionGroup = function(unit)
			return unit == "player" and "Horde" or "Alliance"
		end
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

	local function finish(kind, target, result)
		local keep = {}
		for _, h in ipairs(held) do
			if h.kind == kind and (not target or h.target == target) then
				h.fn(h.arg, h.size, h.size, result)
			else
				keep[#keep + 1] = h
			end
		end
		held = keep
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
			assert.same({ list = {}, backfilled = true }, db.blackBook)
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
		it("a post sends one U and no B", function()
			local db = start()
			local b = ns.BookNet.post("stabby", "camped the boat")
			assert.equal("Stabby", b.target)
			assert.equal(b, db.blackBook.list[B.key("Fel", b.id)])
			assert.same({ "Bounty posted: the soul of Stabby." }, printed)
			local rows = kinds("U", "GUILD")
			assert.equal(1, #rows)
			assert.equal(1, #kinds("U"))
			assert.equal(0, #kinds("B"))
			local kind, row = Comm.decode(rows[1].text)
			assert.equal("U", kind)
			assert.same({ id = b.id, target = "Stabby", posted = T, reason = "camped the boat" }, row)
		end)

		it("a post redraws the window on the Friends and Black Book tabs only", function()
			start()
			local tab, redraws = "Mobs", 0
			ns.UI = { currentTab = function() return tab end, refresh = function() redraws = redraws + 1 end }
			ns.BookNet.post("Stabby")
			assert.equal(0, redraws)
			tab = "Black Book"
			ns.BookNet.post("Gank")
			assert.equal(1, redraws)
			tab = "Friends"
			ns.BookNet.post("Camper")
			assert.equal(2, redraws)
		end)

		it("every change goes out at once as its own row", function()
			start()
			ns.BookNet.post("Stabby")
			clock = clock + 1
			ns.BookNet.post("Gank")
			ns.BookNet.post("Camper")
			assert.equal(3, #kinds("U"))
			assert.equal(0, #timers)
			assert.equal(0, #kinds("B"))
		end)

		it("says why a bounty was refused, and sends nothing", function()
			start()
			assert.is_nil(ns.BookNet.post("B0b"))
			assert.is_nil(ns.BookNet.post("fel"))
			assert.same({ "That isn't a character name.", "You can't put a bounty on yourself." }, printed)
			assert.equal(0, #sent)
		end)

		it("changes the reason of your own bounty, says so, and sends the row once", function()
			local db = start()
			local b = ns.BookNet.post("Stabby", "camped the boat")
			clock = clock + 60
			assert.equal(b, ns.BookNet.setReason(B.key("Fel", b.id), "ganked me"))
			assert.equal("Bounty reason changed: Stabby.", printed[2])
			assert.equal("ganked me", db.blackBook.list[B.key("Fel", b.id)].reason)
			local rows = kinds("U", "GUILD")
			assert.equal(2, #rows)
			assert.equal("ganked me", select(2, Comm.decode(rows[2].text)).reason)
			assert.equal(0, #kinds("B"))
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

		it("a withdrawal sends one X", function()
			local db = start()
			local b = ns.BookNet.post("Stabby")
			clock = clock + 60
			assert.equal(b, ns.BookNet.withdraw(B.key("Fel", b.id)))
			assert.equal("Bounty withdrawn: Stabby walks free.", printed[2])
			assert.same({}, db.blackBook.list)
			local gone = kinds("X", "GUILD")
			assert.equal(1, #gone)
			assert.same({ "X", b.id }, { Comm.decode(gone[1].text) })
			assert.equal(0, #kinds("B"))
			assert.is_nil(ns.BookNet.withdraw("Bob:5"))
			assert.equal(2, #printed)
			assert.equal(1, #kinds("X"))
		end)

		it("a U held under chat lock goes out later as one B", function()
			start()
			chatLock = true
			ns.BookNet.post("Stabby")
			ns.BookNet.post("Gank")
			assert.equal(0, #sent)
			onEvent(nil, "ENCOUNTER_END")
			assert.equal(0, #sent)
			chatLock = false
			onEvent(nil, "ENCOUNTER_END")
			local books = kinds("B", "GUILD")
			assert.equal(1, #books)
			assert.equal(2, #Comm.decodeBook(books[1].text))
			assert.equal(0, #kinds("U"))
			onEvent(nil, "ENCOUNTER_END")
			clock = clock + 60
			tick()
			assert.equal(1, #kinds("B"))
		end)

		it("a row the game refused goes out as one B, at most every 300 s", function()
			start()
			refuseSends = true
			ns.BookNet.post("Stabby")
			assert.equal(1, #kinds("U"))
			clock = clock + 60
			tick()
			assert.equal(1, #kinds("B"))
			clock = clock + 60
			tick()
			assert.equal(1, #kinds("B"))
			refuseSends = false
			clock = clock + 240
			tick()
			assert.equal(2, #kinds("B"))
			clock = clock + 300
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
				blackBook = { backfilled = true },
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
			start({
				blackBook = { backfilled = true },
				players = { ["Stabby-R"] = { name = "Stabby", class = "MAGE", deaths = 1, died = T - 5 } },
			})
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

		it("your own bounty claimed by you goes out as a claim only", function()
			start()
			ns.BookNet.post("Stabby")
			wall, clock = T + 100, clock + 100
			claimed("Stabby")
			assert.equal("Bounty claimed: you took the soul of Stabby, your own bounty.", printed[2])
			assert.equal(1, #kinds("C"))
			assert.equal(0, #kinds("B"))
			assert.equal(1, #kinds("U"))
			assert.equal("claimer", bounties[1].role)
			clock = clock + 400
			tick()
			assert.equal(0, #kinds("B"))
		end)

		it("a claim heard on your own bounty sends no book", function()
			start({ blackBook = { list = {
				["Fel:5"] = { id = 5, target = "Stabby", poster = "Fel", posted = T - 5000 },
			} } })
			hear(Comm.encodeClaim({
				id = 5, poster = "Fel", target = "Stabby", posted = T - 5000, claimedBy = "Zed", claimedAt = T - 10,
			}), "GUILD", "Zed-Realm")
			clock = clock + 400
			tick()
			assert.equal(0, #kinds("B"))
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

		describe("a Most Wanted target", function()
			local flags

			local function wantedBooks()
				local db = start()
				hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000, kills = 1 } }))
				hear(bookOf({ { id = 9, target = "Stabby", posted = T - 4000, kills = 2 } }), "GUILD", "Zed-Realm")
				flags = {}
				table.insert(ns.onBounty, function(bounty, role, wanted)
					flags[#flags + 1] = { poster = bounty.poster, role = role, wanted = wanted }
				end)
				return db
			end

			local function claimRow(id, poster)
				return Comm.encodeClaim({
					id = id, poster = poster, target = "Stabby", posted = T - 5000, claimedBy = "Abe", claimedAt = T - 5,
				})
			end

			it("is passed to the hook as wanted for a claim heard", function()
				wantedBooks()
				hear(claimRow(5, "Bob"), "GUILD", "Abe-Realm")
				assert.same({ { poster = "Bob", role = "witness", wanted = true } }, flags)
			end)

			it("an old claim of a Most Wanted player prints its line but is not passed as wanted", function()
				wantedBooks()
				hear(Comm.encodeClaim({
					id = 5, poster = "Bob", target = "Stabby", posted = T - 5000, claimedBy = "Abe", claimedAt = T - 4000,
				}), "GUILD", "Abe-Realm")
				assert.same({ "Bounty claimed: Abe took the soul of Stabby." }, printed)
				assert.same({ { poster = "Bob", role = "witness", wanted = false } }, flags)
			end)

			it("an old claim in a merged book is not passed as wanted either", function()
				wantedBooks()
				hear(bookOf({
					{ id = 5, target = "Stabby", posted = T - 5000, kills = 1, claimedBy = "Abe", claimedAt = T - 3000 },
				}))
				assert.same({ "Bounty claimed: Abe took the soul of Stabby." }, printed)
				assert.same({ { poster = "Bob", role = "witness", wanted = false } }, flags)
			end)

			it("is not wanted when only one warlock listed it", function()
				start()
				hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000, kills = 3 } }))
				flags = {}
				table.insert(ns.onBounty, function(_, role, wanted) flags[#flags + 1] = { role = role, wanted = wanted } end)
				hear(claimRow(5, "Bob"), "GUILD", "Abe-Realm")
				assert.same({ { role = "witness", wanted = false } }, flags)
			end)

			it("still counts for the second row of the same soul after the first was applied", function()
				wantedBooks()
				hear(claimRow(5, "Bob"), "GUILD", "Abe-Realm")
				hear(claimRow(9, "Zed"), "GUILD", "Abe-Realm")
				assert.same({
					{ poster = "Bob", role = "witness", wanted = true },
					{ poster = "Zed", role = "witness", wanted = true },
				}, flags)
			end)

			it("stops counting once 10 seconds have passed", function()
				wantedBooks()
				hear(claimRow(5, "Bob"), "GUILD", "Abe-Realm")
				clock = clock + 11
				hear(claimRow(9, "Zed"), "GUILD", "Abe-Realm")
				assert.is_false(flags[2].wanted)
			end)

			it("is forgotten on the tick", function()
				wantedBooks()
				hear(claimRow(5, "Bob"), "GUILD", "Abe-Realm")
				assert.is_truthy(ns.BookNet.state().wantedAt.Stabby)
				clock = clock + 11
				for _, fn in ipairs(ns.Net.hooks.tick) do
					fn()
				end
				assert.is_nil(ns.BookNet.state().wantedAt.Stabby)
			end)

			it("is read before a merged book applies the claims", function()
				wantedBooks()
				hear(bookOf({ { id = 5, target = "Stabby", posted = T - 4000, kills = 1, claimedBy = "Abe", claimedAt = T - 5 } }),
					"GUILD", "Abe-Realm")
				assert.same({ { poster = "Abe", role = "witness", wanted = true } }, flags)
			end)

			it("is read for a target written with a realm or in other case", function()
				wantedBooks()
				local row = { id = 5, target = "stabby-Realm", posted = T - 4000, kills = 1, claimedBy = "Abe", claimedAt = T - 5 }
				hear(bookOf({ row }), "GUILD", "Abe-Realm")
				assert.same({ { poster = "Abe", role = "witness", wanted = true } }, flags)
			end)

			it("is read for a claim whose target carries a realm", function()
				wantedBooks()
				hear(Comm.encodeClaim({
					id = 5, poster = "Bob", target = "Stabby-Realm", posted = T - 5000, claimedBy = "Abe", claimedAt = T - 5,
				}), "GUILD", "Abe-Realm")
				assert.same({ { poster = "Bob", role = "witness", wanted = true } }, flags)
			end)

			it("is not remembered from a claim that was refused", function()
				wantedBooks()
				hear(Comm.encodeClaim({
					id = 5, poster = "Stranger", target = "Stabby", posted = T - 5000, claimedBy = "Abe", claimedAt = T - 5,
				}), "GUILD", "Abe-Realm")
				assert.same({}, ns.BookNet.state().wantedAt)
			end)

			it("is read before your own claim is applied", function()
				wantedBooks()
				claimed("Stabby")
				assert.equal(true, flags[1].wanted)
				assert.equal("claimer", flags[1].role)
			end)

			it("fires nothing for a claim that is not news", function()
				wantedBooks()
				hear(claimRow(5, "Bob"), "GUILD", "Abe-Realm")
				hear(claimRow(5, "Bob"), "GUILD", "Zed-Realm")
				assert.equal(1, #flags)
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

	describe("automatic entries", function()
		local function killedBy(name, open, at)
			for _, fn in ipairs(ns.onKilled) do
				fn({ key = name .. "-Realm", name = name, class = "ROGUE" }, at or wall, open ~= false)
			end
		end

		local function ownRows(db)
			return B.openRows(db.blackBook, "Fel")
		end

		it("a death in the open world adds the killer, says so once and sends the row", function()
			local db = start({ blackBook = { backfilled = true } })
			killedBy("Stabby")
			local rows = ownRows(db)
			assert.equal(1, #rows)
			assert.equal("Stabby", rows[1].target)
			assert.is_true(rows[1].auto)
			assert.equal(1, rows[1].kills)
			assert.equal("ROGUE", rows[1].class)
			assert.same({ "Black Book: Stabby killed you. Added." }, printed)
			local u = kinds("U", "GUILD")
			assert.equal(1, #u)
			assert.is_true(select(2, Comm.decode(u[1].text)).auto)
			killedBy("Stabby")
			assert.equal(2, ownRows(db)[1].kills)
			assert.equal(1, #printed)
			assert.equal(2, #kinds("U", "GUILD"))
			assert.equal(2, select(2, Comm.decode(kinds("U", "GUILD")[2].text)).kills)
		end)

		it("a killer added again after a withdrawal keeps the count your copy holds", function()
			local db = start({
				blackBook = { backfilled = true },
				killers = { ["Stabby-Realm"] = { name = "Stabby", count = 6, last = T - 100 } },
			})
			killedBy("Stabby")
			local b = ownRows(db)[1]
			b.kills = 6
			ns.BookNet.withdraw(B.key("Fel", b.id))
			db.killers["Stabby-Realm"].count = 7
			killedBy("Stabby")
			local again = ownRows(db)[1]
			assert.is_true(again.auto)
			assert.equal(7, again.kills)
			assert.equal("Black Book: Stabby killed you. Added.", printed[#printed])
		end)

		it("uses the time of the death for a killer named late", function()
			local db = start({ blackBook = { backfilled = true } })
			wall = T + 100
			killedBy("Stabby", true, T + 40)
			assert.equal(T + 40, ownRows(db)[1].last)
		end)

		it("a full list sends X for the dropped row before the new one", function()
			local db = start({ blackBook = { backfilled = true } })
			for i = 1, B.MAX_AUTO do
				B.killed(db.blackBook, "Fel",
					"Auto" .. string.char(96 + math.floor((i - 1) / 26) + 1) .. string.char(96 + (i - 1) % 26 + 1), T - 1000 + i, {})
			end
			sent = {}
			killedBy("Stabby")
			assert.equal(2, #sent)
			assert.equal("X", sent[1].kind)
			assert.equal("U", sent[2].kind)
			assert.is_nil(db.blackBook.list[B.key("Fel", select(2, Comm.decode(sent[1].text)))])
			assert.equal(B.MAX_AUTO, B.autoCount(db.blackBook, "Fel"))
		end)

		it("a death in an instance adds nobody", function()
			local db = start({ blackBook = { backfilled = true } })
			killedBy("Stabby", false)
			assert.same({}, db.blackBook.list)
			assert.same({}, printed)
			assert.equal(0, #sent)
		end)

		it("with bookAuto off a death adds nobody, and bumps nothing", function()
			local db = start({ settings = { bookAuto = false }, blackBook = { backfilled = true } })
			local b = ns.BookNet.post("Stabby")
			sent, printed = {}, {}
			killedBy("Stabby")
			killedBy("Gank")
			assert.is_nil(b.kills)
			assert.equal(1, #ownRows(db))
			assert.same({}, printed)
			assert.equal(0, #sent)
		end)

		it("says so with Black Book messages off too, like your own post", function()
			local db = start({ settings = { bookChat = false }, blackBook = { backfilled = true } })
			killedBy("Stabby")
			assert.equal(1, #ownRows(db))
			assert.same({ "Black Book: Stabby killed you. Added." }, printed)
			assert.equal(1, #kinds("U"))
		end)

		it("a row added under chat lock goes out later in the whole book", function()
			start({ blackBook = { backfilled = true } })
			chatLock = true
			killedBy("Stabby")
			assert.equal(0, #sent)
			chatLock = false
			onEvent(nil, "ENCOUNTER_END")
			assert.equal(1, #kinds("B", "GUILD"))
		end)

		it("the first load counts remembered deaths on your open bounties once, adds nobody and sends one B", function()
			local db = start({
				players = { ["Stabby-R"] = { name = "Stabby", class = "ROGUE", deaths = 2, died = T - 60, count = 1 } },
				killers = { ["Gank-R"] = { name = "Gank", count = 1, last = T - 30 } },
				blackBook = { list = { ["Fel:5"] = { id = 5, target = "Stabby", poster = "Fel", posted = T - 5000 } } },
			})
			assert.is_true(db.blackBook.backfilled)
			local rows = ownRows(db)
			assert.equal(1, #rows)
			assert.equal("Stabby", rows[1].target)
			assert.equal(2, rows[1].kills)
			assert.is_nil(rows[1].auto)
			assert.same({}, printed)
			assert.equal(0, #kinds("U"))
			clock = clock + 60
			tick()
			assert.equal(1, #kinds("B", "GUILD"))
			assert.equal(1, #Comm.decodeBook(kinds("B", "GUILD")[1].text))
		end)

		it("the first load adds no remembered killer, whatever the switch says", function()
			for _, auto in ipairs({ true, false }) do
				sent = {}
				local db = start({
					settings = { bookAuto = auto },
					players = { ["Stabby-R"] = { name = "Stabby", deaths = 2, died = T - 60, count = 1 } },
					killers = { ["Gank-R"] = { name = "Gank", count = 1, last = T - 30 } },
				})
				assert.is_true(db.blackBook.backfilled)
				assert.same({}, db.blackBook.list)
				clock = clock + 400
				tick()
				assert.equal(0, #kinds("B"))
			end
		end)

		it("marks the backfill done before running it, so an aborted one is not repeated", function()
			local backfill = B.backfill
			B.backfill = function() error("aborted") end
			local db = { blackBook = { list = {} } }
			assert.has_error(function() start(db) end)
			B.backfill = backfill
			assert.is_true(db.blackBook.backfilled)
		end)

		it("a load after the first adds nobody from memory", function()
			local db = start({
				blackBook = { backfilled = true },
				killers = { ["Gank-R"] = { name = "Gank", count = 1, last = T - 30 } },
			})
			assert.same({}, db.blackBook.list)
			clock = clock + 400
			tick()
			assert.equal(0, #kinds("B"))
		end)

		it("a first load with nothing to count marks nothing", function()
			local db = start()
			assert.is_true(db.blackBook.backfilled)
			clock = clock + 400
			tick()
			assert.equal(0, #kinds("B"))
		end)

		it("a merged book with one fresh automatic row prints nothing", function()
			local db = start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 30, auto = true, kills = 1 } }))
			assert.is_true(db.blackBook.list["Bob:5"].auto)
			assert.same({}, printed)
			hear(bookOf({
				{ id = 5, target = "Stabby", posted = T - 30, auto = true, kills = 1 },
				{ id = 6, target = "Gank", posted = T - 30 },
			}))
			assert.same({ "Bob wants the soul of Gank. It's in the Black Book." }, printed)
		end)
	end)

	describe("the nearby alert", function()
		local sounds, savedPlay

		before_each(function()
			sounds = {}
			savedPlay = _G.PlaySound
			_G.PlaySound = function(kit) sounds[#sounds + 1] = kit end
		end)

		after_each(function()
			_G.PlaySound = savedPlay
		end)

		local function see(name, unit)
			for _, fn in ipairs(ns.onSeen) do
				fn({ name = name }, unit or "target")
			end
		end

		local LINE = "Black Book: Stabby is near. Wanted by Bob."

		local function listed(settings)
			local db = start({ settings = settings, blackBook = { backfilled = true } })
			B.post(db.blackBook, "Bob", "Stabby", T)
			return db
		end

		it("says so once with one sound, then stays quiet for 300 seconds", function()
			listed()
			assert.is_true(ns.BookNet.near("Stabby", "target"))
			assert.same({ LINE }, printed)
			assert.same({ 8959 }, sounds)
			clock = clock + 299
			assert.is_false(ns.BookNet.near("Stabby", "target"))
			assert.same({ LINE }, printed)
			assert.same({ 8959 }, sounds)
			clock = clock + 1
			assert.is_true(ns.BookNet.near("Stabby", "target"))
			assert.same({ LINE, LINE }, printed)
			assert.same({ 8959, 8959 }, sounds)
		end)

		it("is run by a sighting, and takes the name as the game gave it", function()
			listed()
			see("Stabby-Realm", "mouseover")
			assert.same({ LINE }, printed)
		end)

		it("plays the sound kit the game names", function()
			listed()
			_G.SOUNDKIT = { RAID_WARNING = 1234 }
			see("Stabby")
			assert.same({ 1234 }, sounds)
		end)

		it("prints with the sound switch off but plays nothing", function()
			listed({ sound = false })
			see("Stabby")
			assert.same({ LINE }, printed)
			assert.same({}, sounds)
		end)

		it("prints with Black Book messages off, as its own switch decides", function()
			listed({ bookChat = false })
			see("Stabby")
			assert.same({ LINE }, printed)
		end)

		it("is silent with the switch off", function()
			listed({ bookNear = false })
			assert.is_false(ns.BookNet.near("Stabby", "target"))
			assert.same({}, printed)
			assert.same({}, sounds)
		end)

		it("is silent in an instance, and an unread answer counts as one", function()
			listed()
			_G.IsInInstance = function() return true, "pvp" end
			assert.is_false(ns.BookNet.near("Stabby", "target"))
			_G.IsInInstance = nil
			assert.is_false(ns.BookNet.near("Stabby", "target"))
			assert.same({}, printed)
			assert.same({}, sounds)
		end)

		it("is silent for a unit you cannot attack, or one that cannot be read", function()
			listed()
			_G.UnitCanAttack = function() return false end
			assert.is_false(ns.BookNet.near("Stabby", "target"))
			_G.UnitCanAttack = function() return nil end
			assert.is_false(ns.BookNet.near("Stabby", "target"))
			local secret = {}
			_G.issecretvalue = function(v) return rawequal(v, secret) end
			_G.UnitCanAttack = function() return secret end
			assert.is_false(ns.BookNet.near("Stabby", "target"))
			_G.issecretvalue = nil
			assert.same({}, printed)
			assert.same({}, sounds)
		end)

		it("is silent for a name that is not listed, or a claimed one", function()
			local db = listed()
			assert.is_false(ns.BookNet.near("Gank", "target"))
			assert.is_false(ns.BookNet.near(nil, "target"))
			B.claim(db.blackBook, "Stabby", "Fel", T + 5)
			assert.is_false(ns.BookNet.near("Stabby", "target"))
			assert.same({}, printed)
		end)

		it("starts the wait when it alerts, not when it holds back", function()
			listed()
			_G.IsInInstance = function() return true, "pvp" end
			see("Stabby")
			_G.IsInInstance = function() return false, "none" end
			assert.is_true(ns.BookNet.near("Stabby", "target"))
		end)

		it("keeps a separate wait for each name", function()
			local db = listed()
			B.post(db.blackBook, "Bob", "Gank", T)
			assert.is_true(ns.BookNet.near("Stabby", "target"))
			assert.is_true(ns.BookNet.near("Gank", "target"))
			assert.equal(2, #printed)
		end)

		it("does no unit read and no book work for a name that is not listed", function()
			listed()
			local calls = { attack = 0, faction = 0, race = 0, open = 0, targets = 0 }
			_G.UnitCanAttack = function() calls.attack = calls.attack + 1 return true end
			_G.UnitFactionGroup = function() calls.faction = calls.faction + 1 return "Alliance" end
			_G.UnitRace = function() calls.race = calls.race + 1 return "Orc", "Orc" end
			local openFor, targets = B.openFor, ns.BookView.targets
			B.openFor = function(...) calls.open = calls.open + 1 return openFor(...) end
			ns.BookView.targets = function(...) calls.targets = calls.targets + 1 return targets(...) end
			see("Gank")
			see("Gank-Realm", "mouseover")
			B.openFor, ns.BookView.targets = openFor, targets
			assert.same({ attack = 0, faction = 0, race = 0, open = 0, targets = 0 }, calls)
		end)

		it("cleans and scans once for a listed name before alerting", function()
			listed()
			local open, hasOpen = 0, B.hasOpen
			local openFor = B.openFor
			B.openFor = function(...) open = open + 1 return openFor(...) end
			B.hasOpen = function(...) open = open + 100 return hasOpen(...) end
			see("Stabby")
			B.openFor, B.hasOpen = openFor, hasOpen
			assert.equal(101, open)
			assert.same({ LINE }, printed)
		end)

		it("is silent for a unit of your own faction that you can attack", function()
			listed()
			_G.UnitFactionGroup = function() return "Horde" end
			assert.is_false(ns.BookNet.near("Stabby", "target"))
			see("Stabby")
			assert.same({}, printed)
			assert.same({}, sounds)
		end)

		it("is silent when a faction cannot be read", function()
			listed()
			local secret = {}
			_G.issecretvalue = function(v) return rawequal(v, secret) end
			_G.UnitFactionGroup = function(unit) return unit == "player" and "Horde" or secret end
			assert.is_false(ns.BookNet.near("Stabby", "target"))
			_G.UnitFactionGroup = function(unit) return unit == "player" and secret or "Alliance" end
			assert.is_false(ns.BookNet.near("Stabby", "target"))
			_G.UnitFactionGroup = function() return nil end
			assert.is_false(ns.BookNet.near("Stabby", "target"))
			_G.issecretvalue = nil
			assert.same({}, printed)
		end)

		it("logs only an alert", function()
			local logs = {}
			ns.log = function(cat, msg, fields)
				if msg == "near" then
					logs[#logs + 1] = { cat = cat, msg = msg, fields = fields }
				end
			end
			listed()
			ns.BookNet.near("Stabby", "target")
			ns.BookNet.near("Stabby", "mouseover")
			_G.IsInInstance = function() return true, "pvp" end
			clock = clock + 400
			ns.BookNet.near("Stabby", "nameplate1")
			_G.IsInInstance = function() return false, "none" end
			_G.UnitCanAttack = function() return false end
			ns.BookNet.near("Stabby", "nameplate2")
			_G.UnitCanAttack = function() return true end
			ns.db.settings.bookNear = false
			ns.BookNet.near("Stabby", "nameplate3")
			assert.equal(1, #logs)
			assert.same({ cat = "book", msg = "near", fields = { name = "Stabby", unit = "target", result = "alert" } }, logs[1])
		end)

		describe("filling in your own bounty", function()
			local function own(db, details)
				return B.post(db.blackBook, "Fel", "Stabby", T, nil, details)
			end

			before_each(function()
				_G.UnitLevel = function() return 40 end
				_G.UnitRace = function() return "Orc", "Orc" end
			end)

			it("fills the missing details of your own row and sends it as an update", function()
				local db = start({ blackBook = { backfilled = true } })
				local row = own(db)
				see("Stabby")
				assert.equal("ROGUE", row.class)
				assert.equal(40, row.level)
				assert.equal("Orc", row.race)
				assert.equal("Coven", row.guild)
				local u = kinds("U", "GUILD")
				assert.equal(1, #u)
				assert.equal("Coven", select(2, Comm.decode(u[1].text)).guild)
				see("Stabby")
				assert.equal(1, #kinds("U", "GUILD"))
			end)

			it("keeps what the row already has", function()
				local db = start({ blackBook = { backfilled = true } })
				local row = own(db, { class = "MAGE", level = 12 })
				see("Stabby")
				assert.equal("MAGE", row.class)
				assert.equal(12, row.level)
				assert.equal("Orc", row.race)
			end)

			it("sends nothing for a complete row, and does not even read the unit", function()
				local db = start({ blackBook = { backfilled = true } })
				own(db, { class = "ROGUE", level = 40, race = "Orc", guild = "Coven" })
				local reads = 0
				_G.UnitRace = function()
					reads = reads + 1
					return "Orc", "Orc"
				end
				see("Stabby")
				assert.equal(0, #kinds("U"))
				assert.equal(0, reads)
			end)

			it("tries a row at most once in 300 seconds", function()
				_G.GetGuildInfo = function() return nil end
				local db = start({ blackBook = { backfilled = true } })
				local row = own(db)
				see("Stabby")
				assert.equal(1, #kinds("U"))
				_G.GetGuildInfo = function() return "Coven", "Member", 1 end
				clock = clock + 299
				see("Stabby")
				assert.is_nil(row.guild)
				assert.equal(1, #kinds("U"))
				clock = clock + 1
				see("Stabby")
				assert.equal("Coven", row.guild)
				assert.equal(2, #kinds("U"))
			end)

			it("leaves a same-faction or unreadable-faction unit alone", function()
				local db = start({ blackBook = { backfilled = true } })
				local row = own(db)
				_G.UnitFactionGroup = function() return "Horde" end
				see("Stabby")
				_G.UnitFactionGroup = function() return nil end
				see("Stabby")
				assert.is_nil(row.class)
				assert.equal(0, #kinds("U"))
			end)

			it("runs with the alert switch off", function()
				local db = start({ settings = { bookNear = false }, blackBook = { backfilled = true } })
				local row = own(db)
				see("Stabby")
				assert.equal("ROGUE", row.class)
				assert.same({}, printed)
			end)

			it("leaves a friend's row, a friendly unit and a different unit alone", function()
				local db = start({ blackBook = { backfilled = true } })
				local theirs = B.post(db.blackBook, "Bob", "Stabby", T)
				local mine = B.post(db.blackBook, "Fel", "Gank", T)
				see("Stabby")
				assert.is_nil(theirs.class)
				_G.UnitCanAttack = function() return false end
				see("Gank")
				assert.is_nil(mine.class)
				_G.UnitCanAttack = function() return true end
				see("Gank")
				assert.is_nil(mine.class)
				assert.equal(0, #kinds("U"))
			end)
		end)
	end)

	describe("a friend's row", function()
		local function rowText(id, target, posted, extra)
			local r = { id = id, target = target, posted = posted }
			for k, v in pairs(extra or {}) do
				r[k] = v
			end
			return Comm.encodeRow(r)
		end

		it("adds a fresh row and says so once", function()
			local db = start()
			hear(rowText(5, "Stabby", T - 30, { reason = "ganker" }))
			assert.same({ id = 5, target = "Stabby", poster = "Bob", posted = T - 30, reason = "ganker" },
				db.blackBook.list["Bob:5"])
			assert.same({ "Bob wants the soul of Stabby. It's in the Black Book." }, printed)
			hear(rowText(5, "Stabby", T - 30, { reason = "camper" }))
			assert.equal("camper", db.blackBook.list["Bob:5"].reason)
			assert.equal(1, #printed)
		end)

		it("says nothing for an old row, an automatic row, or with Black Book messages off", function()
			local db = start()
			hear(rowText(5, "Stabby", T - 5000))
			hear(rowText(6, "Gank", T - 30, { auto = true }))
			assert.is_truthy(db.blackBook.list["Bob:5"])
			assert.is_truthy(db.blackBook.list["Bob:6"])
			db.settings.bookChat = false
			hear(rowText(7, "Rat", T - 30))
			assert.is_truthy(db.blackBook.list["Bob:7"])
			assert.same({}, printed)
		end)

		it("is ignored by whisper from someone not added", function()
			local db = start()
			hear(rowText(5, "Stabby", T - 30), "WHISPER", "Stranger-Realm")
			hear(Comm.encodeGone(5), "WHISPER", "Stranger-Realm")
			assert.same({}, db.blackBook.list)
		end)

		it("an X removes the sender's open row, and only theirs", function()
			local db = start()
			hear(rowText(5, "Stabby", T - 30))
			hear(rowText(5, "Stabby", T - 30), "GUILD", "Zed-Realm")
			hear(Comm.encodeGone(5))
			assert.is_nil(db.blackBook.list["Bob:5"])
			assert.is_truthy(db.blackBook.list["Zed:5"])
		end)

		it("a U for a row held as claimed is answered with gossip", function()
			local db = start()
			hear(bookOf({ { id = 5, target = "Stabby", posted = T - 5000 } }))
			claimed("Stabby")
			runTimers()
			sent = {}
			clock = clock + 400
			hear(rowText(5, "Stabby", T - 5000, { reason = "still" }))
			assert.equal("Fel", db.blackBook.list["Bob:5"].claimedBy)
			assert.equal(0, #sent)
			runTimers()
			local claims = kinds("C", "GUILD")
			assert.equal(1, #claims)
			assert.equal("Fel", Comm.decodeClaim(claims[1].text).claimedBy)
		end)
	end)

	describe("the fingerprint", function()
		local function hashOf(rows)
			return Comm.encodeHash(Comm.bookHash(rows))
		end

		local stabby = { id = 5, target = "Stabby", posted = T - 5000 }
		local gank = { id = 6, target = "Gank", posted = T - 4000 }

		it("goes out with every summary broadcast, a count of 0 too", function()
			start()
			onEvent(nil, "PLAYER_ENTERING_WORLD")
			runTimers()
			assert.equal(1, #kinds("S", "GUILD"))
			local hashes = kinds("H", "GUILD")
			assert.equal(1, #hashes)
			assert.same({ "H", { count = 0, sum = 0 } }, { Comm.decode(hashes[1].text) })
			assert.equal(0, #kinds("B"))
			local b = ns.BookNet.post("Stabby")
			clock = clock + 300
			tick()
			hashes = kinds("H", "GUILD")
			assert.equal(2, #hashes)
			assert.equal(hashOf({ b }), hashes[2].text)
			hear(Comm.encodeSummary({ score = 1, mobs = 1, players = 0, raids = 0 }), "GUILD", "New-Realm")
			runTimers()
			assert.equal(3, #kinds("H", "GUILD"))
			assert.equal(0, #kinds("B"))
		end)

		it("leaves your claimed bounties out", function()
			start()
			local b = ns.BookNet.post("Stabby")
			ns.BookNet.post("Gank")
			wall, clock = T + 100, clock + 100
			claimed("Stabby")
			clock = clock + 300
			tick()
			local hashes = kinds("H", "GUILD")
			assert.equal(1, select(2, Comm.decode(hashes[#hashes].text)).count)
			assert.is_truthy(b.claimedBy)
		end)

		it("is whispered with the answer to a Q", function()
			start()
			ns.BookNet.post("Stabby")
			sent = {}
			hear(Comm.encodeRequest("Q"), "WHISPER", "Zed-Realm")
			local hashes = kinds("H", "WHISPER")
			assert.equal(1, #hashes)
			assert.equal("Zed-Realm", hashes[1].target)
			assert.equal(0, #kinds("B"))
		end)

		it("a matching H asks nobody", function()
			start()
			hear(bookOf({ stabby, gank }))
			hear(hashOf({ gank, stabby }))
			assert.equal(0, #kinds("A"))
		end)

		it("a different H whispers A once, and not again within 60 s", function()
			start()
			hear(bookOf({ stabby }))
			hear(hashOf({ stabby, gank }))
			local asks = kinds("A", "WHISPER")
			assert.equal(1, #asks)
			assert.equal("Bob-Realm", asks[1].target)
			assert.equal("A\t1", asks[1].text)
			clock = clock + 59
			hear(hashOf({ stabby, gank }))
			assert.equal(1, #kinds("A"))
			clock = clock + 1
			hear(hashOf({ stabby, gank }))
			assert.equal(2, #kinds("A"))
		end)

		it("takes the whispered book it asked for, within 600 s", function()
			local db = start()
			hear(hashOf({ stabby }))
			hear(bookOf({ stabby }), "WHISPER")
			assert.is_truthy(db.blackBook.list["Bob:5"])
			clock = clock + 60
			hear(hashOf({ stabby, gank }))
			clock = clock + 601
			hear(bookOf({ stabby, gank }), "WHISPER")
			assert.is_nil(db.blackBook.list["Bob:6"])
			hear(bookOf({ stabby, gank }), "WHISPER", "Zed-Realm")
			assert.is_nil(db.blackBook.list["Zed:6"])
		end)

		it("takes a slow answer that arrives 300 s after the ask", function()
			local db = start()
			hear(hashOf({ stabby, gank }))
			assert.equal(1, #kinds("A"))
			clock = clock + 300
			hear(bookOf({ stabby, gank }), "WHISPER")
			assert.is_truthy(db.blackBook.list["Bob:5"])
			assert.is_truthy(db.blackBook.list["Bob:6"])
		end)

		it("refuses an answer that arrives more than 600 s after the ask", function()
			local db = start()
			hear(hashOf({ stabby, gank }))
			clock = clock + 600
			hear(bookOf({ stabby }), "WHISPER")
			assert.is_truthy(db.blackBook.list["Bob:5"])
			clock = clock + 1
			hear(bookOf({ stabby, gank }), "WHISPER")
			assert.is_nil(db.blackBook.list["Bob:6"])
		end)

		it("after a B that still differs, the same H asks nobody again", function()
			start()
			local ahead = { id = 7, target = "Rat", posted = T + 5000 }
			hear(hashOf({ stabby, ahead }))
			assert.equal(1, #kinds("A"))
			hear(bookOf({ stabby, ahead }), "WHISPER")
			for _ = 1, 3 do
				clock = clock + 100
				hear(hashOf({ stabby, ahead }))
			end
			assert.equal(1, #kinds("A"))
		end)

		it("a new H value after that asks again", function()
			start()
			local ahead = { id = 7, target = "Rat", posted = T + 5000 }
			hear(hashOf({ stabby, ahead }))
			hear(bookOf({ stabby, ahead }), "WHISPER")
			clock = clock + 100
			hear(hashOf({ stabby, gank, ahead }))
			assert.equal(2, #kinds("A"))
		end)

		it("a broadcast book settles the H heard before it too", function()
			start()
			local ahead = { id = 7, target = "Rat", posted = T + 5000 }
			hear(hashOf({ stabby, ahead }))
			hear(bookOf({ stabby, ahead }))
			clock = clock + 100
			hear(hashOf({ stabby, ahead }))
			assert.equal(1, #kinds("A"))
		end)

		it("H with count 0 removes nothing but a B answer with no rows removes the open bounty", function()
			local db = start()
			hear(bookOf({ stabby }))
			hear(hashOf({}))
			assert.is_truthy(db.blackBook.list["Bob:5"])
			assert.equal(1, #kinds("A"))
			hear("B\t1", "WHISPER")
			assert.is_nil(db.blackBook.list["Bob:5"])
		end)

		it("asks nobody during a chat lock", function()
			start()
			chatLock = true
			hear(hashOf({ stabby }))
			assert.equal(0, #sent)
			chatLock = false
			hear(hashOf({ stabby }))
			assert.equal(1, #kinds("A"))
		end)

		it("an A is answered with a whispered B, once per 30 s", function()
			start({ friends = { Zed = { seen = T - 60 }, Abe = { seen = T - 60 } } })
			local b = ns.BookNet.post("Stabby")
			sent = {}
			hear(Comm.encodeRequest("A"), "WHISPER", "Zed-Realm")
			local books = kinds("B", "WHISPER")
			assert.equal(1, #books)
			assert.equal("Zed-Realm", books[1].target)
			assert.equal(b.id, Comm.decodeBook(books[1].text)[1].id)
			clock = clock + 29
			hear(Comm.encodeRequest("A"), "WHISPER", "Zed-Realm")
			assert.equal(1, #kinds("B"))
			hear(Comm.encodeRequest("A"), "WHISPER", "Abe-Realm")
			assert.equal(2, #kinds("B"))
			clock = clock + 1
			hear(Comm.encodeRequest("A"), "WHISPER", "Zed-Realm")
			assert.equal(3, #kinds("B"))
			hear(Comm.encodeRequest("A"), "GUILD", "Vex-Realm")
			assert.equal(3, #kinds("B"))
		end)

		describe("an announce with a dirty book", function()
			local function order(dist)
				local out = {}
				for _, m in ipairs(sent) do
					if m.dist == dist and (m.kind == "B" or m.kind == "H") then
						out[#out + 1] = m.kind
					end
				end
				return out
			end

			local function login()
				onEvent(nil, "PLAYER_ENTERING_WORLD")
				runTimers()
			end

			it("sends the book before the fingerprint on each channel", function()
				_G.IsInGroup = function() return true end
				start()
				chatLock = true
				ns.BookNet.post("Stabby")
				chatLock = false
				sent = {}
				login()
				assert.same({ "B", "H" }, order("GUILD"))
				assert.same({ "B", "H" }, order("PARTY"))
			end)

			it("sends no fingerprint while the book may not go out yet", function()
				start()
				chatLock = true
				ns.BookNet.post("Stabby")
				chatLock = false
				onEvent(nil, "ENCOUNTER_END")
				assert.equal(1, #kinds("B", "GUILD"))
				chatLock = true
				ns.BookNet.post("Gank")
				chatLock = false
				sent = {}
				login()
				assert.equal(1, #kinds("S", "GUILD"))
				assert.same({}, order("GUILD"))
				clock = clock + 300
				tick()
				assert.same({ "B", "H" }, order("GUILD"))
			end)

			it("sends no fingerprint after a refused book", function()
				start()
				chatLock = true
				ns.BookNet.post("Stabby")
				chatLock = false
				refuseSends = true
				sent = {}
				login()
				assert.same({ "B" }, order("GUILD"))
			end)

			it("a clean book sends the fingerprint only", function()
				start()
				ns.BookNet.post("Stabby")
				sent = {}
				login()
				assert.same({ "H" }, order("GUILD"))
			end)
		end)

		it("settles on the fingerprint it asked for, so a newer one heard meanwhile asks again", function()
			start()
			hear(hashOf({ stabby }))
			assert.equal(1, #kinds("A"))
			clock = clock + 10
			hear(hashOf({ stabby, gank }))
			assert.equal(1, #kinds("A"))
			hear(bookOf({ stabby }), "WHISPER")
			clock = clock + 60
			hear(hashOf({ stabby, gank }))
			assert.equal(2, #kinds("A"))
		end)

		describe("answering an A", function()
			local function ask(from)
				hear(Comm.encodeRequest("A"), "WHISPER", from .. "-Realm")
			end

			it("keeps one answer in flight per asker, then waits 30 s", function()
				start()
				ns.BookNet.post("Stabby")
				holdSends = true
				sent = {}
				ask("Zed")
				assert.equal(1, #kinds("B"))
				clock = clock + 50
				ask("Zed")
				assert.equal(1, #kinds("B"))
				finish("B", "Zed-Realm")
				clock = clock + 29
				ask("Zed")
				assert.equal(1, #kinds("B"))
				clock = clock + 1
				ask("Zed")
				assert.equal(2, #kinds("B"))
			end)

			it("the tick does not forget an answer in flight", function()
				start()
				holdSends = true
				ask("Zed")
				clock = clock + 50
				tick()
				ask("Zed")
				assert.equal(1, #kinds("B", "WHISPER"))
			end)

			it("gives up waiting for an answer after its ceiling", function()
				start()
				holdSends = true
				ask("Zed")
				local books = kinds("B", "WHISPER")
				assert.equal(1, #books)
				local ceiling = ns.Net.sendCeiling(#books[1].text)
				clock = clock + ceiling - 1
				ask("Zed")
				assert.equal(1, #kinds("B", "WHISPER"))
				clock = clock + 1
				ask("Zed")
				assert.equal(2, #kinds("B", "WHISPER"))
			end)

			it("an answer the game refused may be asked for again at once", function()
				start()
				holdSends = true
				ask("Zed")
				finish("B", "Zed-Realm", false)
				ask("Zed")
				assert.equal(2, #kinds("B", "WHISPER"))
			end)

			it("answers one stranger at a time, 10 s apart", function()
				start()
				holdSends = true
				ask("Zed")
				ask("Abe")
				assert.equal(1, #kinds("B", "WHISPER"))
				finish("B", "Zed-Realm")
				clock = clock + 9
				ask("Abe")
				assert.equal(1, #kinds("B", "WHISPER"))
				clock = clock + 1
				ask("Abe")
				assert.equal(2, #kinds("B", "WHISPER"))
			end)

			it("friends are not held back by each other or by a stranger", function()
				start({ friends = { Abe = { seen = T - 60 }, Bob = { seen = T - 60 } } })
				holdSends = true
				ask("Zed")
				ask("Abe")
				ask("Bob")
				local books = kinds("B", "WHISPER")
				assert.equal(3, #books)
				assert.same({ "Zed-Realm", "Abe-Realm", "Bob-Realm" }, { books[1].target, books[2].target, books[3].target })
			end)
		end)

		describe("after answering an A", function()
			local function ownBounty(friends)
				return start({ friends = friends, blackBook = { list = {
					["Fel:5"] = { id = 5, target = "Stabby", poster = "Fel", posted = T - 5000 },
				} } })
			end
			local gossipText = Comm.encodeClaim({
				id = 5, poster = "Fel", target = "Stabby", posted = T - 5000, claimedBy = "Zed", claimedAt = T - 10,
			})

			it("takes the claim whispered back by a listed friend it answered", function()
				local db = ownBounty({ Abe = { seen = T - 60 } })
				hear(gossipText, "WHISPER", "Abe-Realm")
				assert.is_nil(db.blackBook.list["Fel:5"].claimedBy)
				hear(Comm.encodeRequest("A"), "WHISPER", "Abe-Realm")
				clock = clock + 3
				hear(gossipText, "WHISPER", "Abe-Realm")
				assert.equal("Zed", db.blackBook.list["Fel:5"].claimedBy)
			end)

			it("opens the claim window when the whole book has gone out", function()
				local db = ownBounty({ Abe = { seen = T - 60 } })
				holdSends = true
				hear(Comm.encodeRequest("A"), "WHISPER", "Abe-Realm")
				clock = clock + 150
				finish("B", "Abe-Realm")
				clock = clock + 50
				hear(gossipText, "WHISPER", "Abe-Realm")
				assert.equal("Zed", db.blackBook.list["Fel:5"].claimedBy)
			end)

			it("closes the claim window 120 s after the book's last piece", function()
				local db = ownBounty({ Abe = { seen = T - 60 } })
				holdSends = true
				hear(Comm.encodeRequest("A"), "WHISPER", "Abe-Realm")
				finish("B", "Abe-Realm")
				clock = clock + 121
				hear(gossipText, "WHISPER", "Abe-Realm")
				assert.is_nil(db.blackBook.list["Fel:5"].claimedBy)
			end)

			it("opens no claim window for a book the game refused", function()
				local db = ownBounty({ Abe = { seen = T - 60 } })
				holdSends = true
				hear(Comm.encodeRequest("A"), "WHISPER", "Abe-Realm")
				finish("B", "Abe-Realm", false)
				clock = clock + 3
				hear(gossipText, "WHISPER", "Abe-Realm")
				assert.is_nil(db.blackBook.list["Fel:5"].claimedBy)
			end)

			it("refuses a stranger's claim and book after answering them", function()
				local db = ownBounty()
				hear(Comm.encodeRequest("A"), "WHISPER", "Abe-Realm")
				assert.equal(1, #kinds("B", "WHISPER"))
				clock = clock + 3
				hear(gossipText, "WHISPER", "Abe-Realm")
				hear(bookOf({ { id = 7, target = "Gank", posted = T - 30 } }), "WHISPER", "Abe-Realm")
				assert.is_nil(db.blackBook.list["Fel:5"].claimedBy)
				assert.is_nil(db.blackBook.list["Abe:7"])
				assert.same({}, printed)
				assert.same({}, bounties)
			end)

			it("refuses a whispered claim from someone it only asked", function()
				local db = ownBounty({ Bob = { seen = T - 60 } })
				hear(Comm.encodeHash(1, 12345), "GUILD", "Bob-Realm")
				assert.equal(1, #kinds("A", "WHISPER"))
				clock = clock + 3
				hear(gossipText, "WHISPER", "Bob-Realm")
				assert.is_nil(db.blackBook.list["Fel:5"].claimedBy)
				assert.same({}, bounties)
			end)
		end)

		it("a friend holding the row the poster sent agrees with the poster's H", function()
			local db = start({ blackBook = { backfilled = true }, players = { ["Stabby-R"] = {
				name = "Stabby", class = "ROGUE", lastLevel = 38, race = "Night Elf", guild = "Bad Guild", deaths = 3,
				died = T - 60,
			} } })
			local b = ns.BookNet.post("Stabby", "camped the boat")
			assert.equal(3, b.kills)
			assert.equal("Night Elf", b.race)
			clock = clock + 300
			tick()
			local rows, hashes = kinds("U", "GUILD"), kinds("H", "GUILD")
			assert.equal(1, #rows)
			local hash = hashes[#hashes].text
			assert.equal(1, select(2, Comm.decode(hash)).count)
			sent = {}
			hear(rows[1].text, "GUILD", "Bob-Realm")
			assert.equal("Bad Guild", db.blackBook.list[B.key("Bob", b.id)].guild)
			hear(hash, "GUILD", "Bob-Realm")
			assert.equal(0, #kinds("A"))
		end)

		it("an A is answered with an empty book too, and not during a chat lock", function()
			start()
			chatLock = true
			hear(Comm.encodeRequest("A"), "WHISPER", "Zed-Realm")
			assert.equal(0, #sent)
			chatLock = false
			hear(Comm.encodeRequest("A"), "WHISPER", "Zed-Realm")
			assert.equal("B\t1", kinds("B", "WHISPER")[1].text)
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
			for _, msg in ipairs({ "start", "post", "row sent", "merge", "claim", "claim sent", "gossip", "claim heard",
				"bounty hook" }) do
				assert.is_true(lines[msg], msg)
			end
		end)
	end)
end)
