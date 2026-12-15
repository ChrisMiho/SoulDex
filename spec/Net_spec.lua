describe("Net", function()
	local function loadNs()
		local ns = {
			RaidData = {
				{ key = "MC", name = "Molten Core", instanceID = 409, mobs = { { id = 12118, name = "Lucifron", boss = true } } },
			},
			Print = function() end,
		}
		local files = {
			"Themes", "Settings", "Raids", "Points", "Rarity", "Ranks", "Flavour", "Dex", "Milestones", "View", "UIFormat",
			"Version",
			"Comm", "Friends", "Shards", "Capture", "Net",
		}
		for _, file in ipairs(files) do
			LoadAddonFile("src/" .. file .. ".lua", ns)
		end
		return ns
	end

	describe("pure helpers", function()
		local Net, ns

		before_each(function()
			ns = loadNs()
			Net = ns.Net
		end)

		it("browse status: asking, then asking again, then no answer", function()
			assert.equal("asking", Net.browseStage(100, 100))
			assert.equal("asking", Net.browseStage(100, 159))
			assert.equal("retrying", Net.browseStage(100, 161))
			assert.equal("retrying", Net.browseStage(100, 190))
			assert.equal("expired", Net.browseStage(100, 191))
			assert.equal("expired", Net.browseStage(nil, 191))
		end)

		it("browse status: receiving once the dex is announced, until its own deadline", function()
			assert.equal("receiving", Net.browseStage(100, 150, 400, true))
			assert.equal("receiving", Net.browseStage(100, 300, 400, true))
			assert.equal("receiving", Net.browseStage(100, 400, 400, true))
			assert.equal("expired", Net.browseStage(100, 401, 400, true))
			assert.equal("retrying", Net.browseStage(100, 170, 190, false))
			assert.equal("Asking Bob...", Net.browseStatus("Bob", "asking"))
			assert.equal("Asking Bob again...", Net.browseStatus("Bob", "retrying"))
			assert.equal("Receiving Bob's dex... ~3 min", Net.browseStatus("Bob", "receiving", 170))
			assert.equal("Receiving Bob's dex... ~2 min", Net.browseStatus("Bob", "receiving", 61))
			assert.equal("Receiving Bob's dex... <1 min", Net.browseStatus("Bob", "receiving", 60))
			assert.equal("Receiving Bob's dex... <1 min", Net.browseStatus("Bob", "receiving", 0))
			assert.equal("Receiving Bob's dex...", Net.browseStatus("Bob", "receiving", nil))
		end)

		it("tallies the raw pieces of a long message as they arrive", function()
			local t = Net.tallyPiece(nil, "\001abc")
			Net.tallyPiece(t, "\002defg")
			Net.tallyPiece(t, "\002hi")
			Net.tallyPiece(t, "\003j")
			assert.same({ first = 1, next = 2, last = 1, single = 0, bytes = 10 }, t)
			Net.tallyPiece(t, "\001again")
			Net.tallyPiece(t, "S\t1")
			assert.equal(2, t.first)
			assert.equal(1, t.single)
		end)

		it("estimates how long a dex takes from its size", function()
			assert.equal(30, Net.transferTime(0))
			assert.equal(31, Net.transferTime(1))
			assert.equal(180, Net.transferTime(30000))
			assert.equal(600, Net.transferTime(171000))
			assert.equal(600, Net.transferTime(2000000))
			assert.equal(30, Net.transferTime(nil))
			assert.equal(1180, Net.extendDeadline(1090, 1000, 30000))
			assert.equal(1090, Net.extendDeadline(1090, 1000, 300))
			assert.equal(150, Net.receiveLeft(1000, 30000, 1000))
			assert.equal(90, Net.receiveLeft(1000, 30000, 1060))
			assert.equal(0, Net.receiveLeft(1000, 30000, 1200))
		end)

		it("sends one dex at a time, and not back to back", function()
			assert.is_true(Net.maySendDex(100, nil, nil, nil))
			local flight = { started = 90, ceiling = 60 }
			assert.is_false(Net.maySendDex(100, nil, nil, flight))
			assert.is_false(Net.maySendDex(149, nil, 90, flight))
			assert.is_true(Net.maySendDex(150, nil, 90, flight))
			assert.is_false(Net.maySendDex(100, 80, 80, nil))
			assert.is_true(Net.maySendDex(110, 80, 80, nil))
			assert.is_false(Net.maySendDex(100, nil, 95, nil))
			assert.is_true(Net.maySendDex(105, nil, 95, nil))
			assert.equal(60, Net.sendCeiling(0))
			assert.equal(360, Net.sendCeiling(30000))
			assert.equal(1200, Net.sendCeiling(2000000))
		end)

		it("cleans up only when it can tell who is in your guild and group", function()
			assert.is_true(Net.cleanUpSafe(false, 0, true))
			assert.is_true(Net.cleanUpSafe(false, nil, true))
			assert.is_true(Net.cleanUpSafe(true, 40, true))
			assert.is_false(Net.cleanUpSafe(true, 0, true))
			assert.is_false(Net.cleanUpSafe(true, nil, true))
			assert.is_false(Net.cleanUpSafe(nil, 40, true))
			assert.is_false(Net.cleanUpSafe(true, 40, false))
			assert.is_false(Net.cleanUpSafe(false, 0, false))
		end)

		it("words the newer-version notice, once", function()
			assert.equal("A newer SoulDex is out: v1.5.0. You have v1.4.0.", Net.versionNotice("1.5.0", "v1.4.0", false))
			assert.is_nil(Net.versionNotice("v1.5.0", "v1.4.0", true))
			assert.is_nil(Net.versionNotice("v1.4.0", "v1.4.0", false))
			assert.is_nil(Net.versionNotice("v1.3.0", "v1.4.0", false))
			assert.is_nil(Net.versionNotice("v1.5.0", "dev", false))
			assert.is_nil(Net.versionNotice("v1.5.0-beta.1", "v1.4.0", false))
			assert.is_nil(Net.versionNotice("junk", "v1.4.0", false))
		end)

		it("forgets throttle entries older than their window", function()
			local t = { Ann = 10, Bob = 95 }
			Net.forgetOlder(t, 100, 30)
			assert.same({ Bob = 95 }, t)
		end)

		it("tells how a send ended, once it has", function()
			assert.is_nil(Net.sendOutcome(100, 300, nil))
			assert.is_nil(Net.sendOutcome(100, 300, true))
			assert.equal("ok", Net.sendOutcome(300, 300, nil))
			assert.equal("ok", Net.sendOutcome(300, 300, true))
			assert.equal("ok", Net.sendOutcome(300, 300, 0))
			assert.equal("failed", Net.sendOutcome(300, 300, false))
			assert.equal("failed", Net.sendOutcome(100, 300, false))
			assert.equal("failed", Net.sendOutcome(300, 300, 5))
		end)

		it("announces when the heartbeat is due, or at once after a refused announcement", function()
			assert.is_true(Net.announceDue(nil, 0, false))
			assert.is_false(Net.announceDue(100, 200, false))
			assert.is_true(Net.announceDue(100, 400, false))
			assert.is_true(Net.announceDue(100, 200, true))
		end)

		it("broadcasts to the guild and the group", function()
			assert.same({}, Net.channels(false, false, false))
			assert.same({ "GUILD" }, Net.channels(true, false, false))
			assert.same({ "GUILD", "PARTY" }, Net.channels(true, false, true))
			assert.same({ "RAID" }, Net.channels(false, true, true))
		end)

		it("throttles", function()
			assert.equal(0, Net.wait(nil, 100, 30))
			assert.is_true(Net.allowed(nil, 100, 30))
			assert.equal(20, Net.wait(90, 100, 30))
			assert.is_false(Net.allowed(90, 100, 30))
			assert.is_true(Net.allowed(70, 100, 30))
		end)

		it("accepts summaries from the guild, group and added friends only", function()
			assert.is_true(Net.accepts("S", "GUILD"))
			assert.is_true(Net.accepts("S", "PARTY"))
			assert.is_true(Net.accepts("S", "RAID"))
			assert.is_false(Net.accepts("S", "WHISPER", false))
			assert.is_true(Net.accepts("S", "WHISPER", true))
		end)

		it("answers requests by whisper and only takes a dex it asked for", function()
			assert.is_true(Net.accepts("Q", "WHISPER"))
			assert.is_true(Net.accepts("R", "WHISPER"))
			assert.is_false(Net.accepts("R", "GUILD"))
			assert.is_false(Net.accepts("D", "WHISPER", true, false))
			assert.is_true(Net.accepts("D", "WHISPER", false, true))
			assert.is_false(Net.accepts("D", "GUILD", false, true))
			assert.is_false(Net.accepts("Z", "WHISPER", true, true))
		end)

		it("takes rows, gone ids and fingerprints as summaries, and an ask as a request", function()
			for _, kind in ipairs({ "H", "U", "X" }) do
				assert.is_true(Net.accepts(kind, "GUILD"), kind)
				assert.is_true(Net.accepts(kind, "PARTY"), kind)
				assert.is_true(Net.accepts(kind, "RAID"), kind)
				assert.is_true(Net.accepts(kind, "WHISPER", true), kind)
				assert.is_false(Net.accepts(kind, "WHISPER", false, true, true), kind)
			end
			assert.is_true(Net.accepts("A", "WHISPER"))
			assert.is_false(Net.accepts("A", "GUILD", true))
		end)

		it("takes a whispered book from someone it asked, and a whispered claim from a friend it answered", function()
			assert.is_true(Net.accepts("B", "GUILD"))
			assert.is_true(Net.accepts("B", "WHISPER", true))
			assert.is_false(Net.accepts("B", "WHISPER", false, false, false, false))
			assert.is_true(Net.accepts("B", "WHISPER", false, false, true, false))
			assert.is_false(Net.accepts("B", "WHISPER", false, false, false, true))
			assert.is_false(Net.accepts("C", "WHISPER", false, false, true, false))
			assert.is_true(Net.accepts("C", "WHISPER", false, false, false, true))
			assert.is_false(Net.accepts("U", "WHISPER", false, false, true, true))
			assert.is_false(Net.accepts("S", "WHISPER", false, false, true, true))
		end)

		it("takes 'it's coming' only by whisper from someone it asked", function()
			assert.is_true(Net.accepts("W", "WHISPER", false, true))
			assert.is_false(Net.accepts("W", "WHISPER", true, false))
			assert.is_false(Net.accepts("W", "GUILD", true, true))
		end)

		it("accepts versions from the guild, group and added friends only", function()
			assert.is_true(Net.accepts("V", "GUILD"))
			assert.is_true(Net.accepts("V", "PARTY"))
			assert.is_true(Net.accepts("V", "RAID"))
			assert.is_false(Net.accepts("V", "WHISPER", false, true))
			assert.is_true(Net.accepts("V", "WHISPER", true))
		end)

		it("recognises yourself", function()
			assert.is_true(Net.isMe("Fel", "Fel"))
			assert.is_true(Net.isMe("fel-Realm", "Fel"))
			assert.is_false(Net.isMe("Bob", "Fel"))
			assert.is_false(Net.isMe(nil, nil))
			assert.is_true(Net.isMe("Forgot Shards", "Forgot", "Shards"))
			assert.is_true(Net.isMe("forgot shards-91", "Forgot", "Shards"))
			assert.is_false(Net.isMe("Forgot Other", "Forgot", "Shards"))
			assert.is_false(Net.isMe("Forgot", "Forgot", "Shards"))
		end)

		it("treats unknown or long-silent people as newcomers", function()
			assert.is_true(Net.isNewcomer(nil, 1000))
			assert.is_true(Net.isNewcomer({}, 1000))
			assert.is_false(Net.isNewcomer({ seen = 900 }, 1000))
			assert.is_true(Net.isNewcomer({ seen = 100 }, 1000))
		end)

		it("asks added friends not heard from in the last minute", function()
			local store = {
				Ann = { added = true, seen = 990 },
				Bob = { added = true, seen = 900 },
				Cid = { added = true },
				Dan = { added = false, seen = 1 },
			}
			assert.same({ "Bob", "Cid" }, Net.dueQueries(store, 1000, 60))
		end)

		it("cleans typed names", function()
			assert.equal("Bob", Net.cleanName("  bob "))
			assert.equal("Bob", Net.cleanName("BOB-Realm"))
			assert.equal("Forgot Shards", Net.cleanName("forgot shards"))
			assert.equal("Forgot Shards", Net.cleanName(" Forgot   Shards "))
			assert.is_nil(Net.cleanName("one two three"))
			assert.is_nil(Net.cleanName("b0b"))
			assert.is_nil(Net.cleanName(""))
			assert.is_nil(Net.cleanName(nil))
		end)

		it("reads the name out of the player-not-found line", function()
			local fmt = "No player named '%s' is currently playing."
			assert.equal("Bob", Net.notFoundName("No player named 'Bob' is currently playing.", fmt))
			assert.is_nil(Net.notFoundName("Bob has come online.", fmt))
			assert.is_nil(Net.notFoundName("No player named 'Bob' is currently playing.", nil))
		end)

		it("formats leaderboard rows", function()
			local C = ns.UIFormat.COLORS
			local rows = Net.leaderRows({
				{ name = "Ann", score = 50, online = true, heard = true },
				{ name = "Fel", score = 40, online = true, isMe = true },
				{ name = "Bob", score = 10, online = false, heard = true },
			}, "Bob")
			assert.equal(3, #rows)
			assert.equal("1. Ann", rows[1].text)
			assert.equal("2. Fel (you)", rows[2].text)
			assert.equal(C.TITLE, rows[2].color)
			assert.is_nil(rows[2].value)
			assert.equal(C.DIM, rows[3].color)
			assert.equal("10", rows[3].right)
			assert.equal("Bob", rows[3].value)
			assert.is_true(rows[3].selected)
			assert.is_false(rows[1].selected)
		end)

		it("Bounties rows rank hunters by souls claimed under a header, you marked as on the other views", function()
			local C = ns.UIFormat.COLORS
			local rows = Net.bountyRows({
				{ name = "Zed", count = 3 }, { name = "Fel", count = 2 }, { name = "Amy", count = 1 },
			}, "Fel", "Amy", 6)
			assert.equal(4, #rows)
			assert.same({ text = "BOUNTY HUNTERS", color = C.HEADER, header = true, right = "6 claimed" }, rows[1])
			assert.same({ text = "1. Zed", color = C.TEXT, right = "\195\1513", rightColor = C.MUTED, value = "Zed",
				selected = false }, rows[2])
			assert.equal("2. Fel (you)", rows[3].text)
			assert.equal(C.TITLE, rows[3].color)
			assert.equal("Fel", rows[3].value)
			assert.equal("\195\1512", rows[3].right)
			assert.is_true(rows[4].selected)
			local empty = Net.bountyRows({}, "Fel", nil, 0)
			assert.same({
				{ text = "BOUNTY HUNTERS", color = C.HEADER, header = true, right = "0 claimed" },
				{ text = "No bounty claimed yet. The first name crossed out could be yours.", color = C.TEXT, wrap = true },
				{ text = "A warlock appears here after taking the soul of a player in the Black Book.", color = C.MUTED,
					wrap = true },
			}, empty)
		end)

		it("leaderboard rows show the number the view ranks by", function()
			local store = {
				Ann = { seen = 990, summary = { score = 50, mobs = 2000, players = 1, raids = 0 } },
				Bob = { seen = 990, summary = { score = 10, mobs = 3, players = 4, raids = 0 } },
			}
			local me = { name = "Fel", summary = { score = 40, mobs = 7, players = 0, raids = 0 } }
			local function texts(view)
				local out = {}
				for i, r in ipairs(Net.leaderRows(ns.Friends.leaderboard(store, me, 1000, view), nil)) do
					out[i] = r.text .. " " .. r.right
				end
				return out
			end
			assert.same({ "1. Ann 50", "2. Fel (you) 40", "3. Bob 10" }, texts("all"))
			assert.same({ "1. Ann 2,000", "2. Fel (you) 7", "3. Bob 3" }, texts("mobs"))
			assert.same({ "1. Bob 4", "2. Ann 1", "3. Fel (you) 0" }, texts("pvp"))
		end)

		it("adds a hint when there is nobody but you", function()
			assert.is_false(Net.showSelf({ { name = "Fel", isMe = true } }))
			assert.is_true(Net.showSelf({ { name = "Ann", heard = true }, { name = "Fel", isMe = true } }))
			local waiting = {
				{ name = "Cid", score = 0, heard = false },
				{ name = "Fel", score = 0, isMe = true },
				{ name = "Gus", score = 0, heard = false },
			}
			assert.is_false(Net.showSelf(waiting))
			local rows2 = Net.leaderRows(waiting, "Gus")
			assert.equal(2, #rows2)
			assert.equal("1. Cid", rows2[1].text)
			assert.equal("Cid", rows2[1].value)
			assert.equal("2. Gus", rows2[2].text)
			assert.is_true(rows2[2].selected)
			local rows = Net.leaderRows({ { name = "Fel", score = 0, online = true, isMe = true } }, nil)
			assert.equal(2, #rows)
			assert.is_nil(rows[1].value)
			assert.truthy(rows[1].text:find("appear here"))
			assert.equal("/souldex add <name>", rows[2].text)
		end)

		it("formats a person's numbers", function()
			local row = { name = "Bob", score = 120, mobs = 30, players = 2, raids = 1, online = false }
			local lines = Net.personLines(row, { summary = {}, seen = 86400 * 300 }, os.date)
			assert.equal("Bob", lines[1].text)
			assert.equal("offline", lines[1].right)
			assert.equal("Rank", lines[3].text)
			assert.equal("Acolyte", lines[3].right)
			assert.equal("120 pts", lines[4].right)
			assert.equal("30", lines[5].right)
			assert.equal("2", lines[6].right)
			assert.equal("1", lines[7].right)
			assert.equal("Last seen", lines[8].text)

			local fresh = Net.personLines({ name = "Cid", score = 0, mobs = 0, players = 0, raids = 0 }, { added = true })
			assert.equal("Not heard from yet.", fresh[#fresh].text)
		end)

		it("shows when a person's dex was saved", function()
			local row = { name = "Bob", score = 0, mobs = 0, players = 0, raids = 0, online = true }
			local lines = Net.personLines(row, { summary = {}, seen = 1, dex = "D\t1", dexAt = 86400 * 300 }, os.date)
			assert.equal("Dex saved", lines[#lines].text)
			assert.equal(ns.UIFormat.dateText(86400 * 300, os.date), lines[#lines].right)
			local sum = { score = 1, mobs = 1, players = 0, raids = 0 }
			local current = Net.personLines(row, { summary = sum, seen = 1, dex = "D\t1", dexAt = 5, dexSummary = sum }, os.date)
			assert.equal("up to date", current[#current].right)
			local none = Net.personLines(row, { summary = {}, seen = 1 }, os.date)
			assert.are_not.equal("Dex saved", none[#none].text)
		end)

		it("plans a browse: a saved copy at once, and a fresh one from someone online", function()
			assert.same({ copy = false, ask = true, quiet = false }, Net.browsePlan(false, true))
			assert.same({ copy = false, ask = true, quiet = false }, Net.browsePlan(false, false))
			assert.same({ copy = true, ask = true, quiet = true }, Net.browsePlan(true, true))
			assert.same({ copy = true, ask = false, quiet = true }, Net.browsePlan(true, false))
			assert.same({ copy = true, ask = false, quiet = true }, Net.browsePlan(true, true, true))
			assert.same({ copy = true, ask = false, quiet = true }, Net.browsePlan(true, false, true))
		end)
	end)

	describe("game glue", function()
		local STUBBED = {
			"LibStub", "CreateFrame", "C_Timer", "GetTime", "time", "UnitName", "Ambiguate",
			"IsInGuild", "IsInRaid", "IsInGroup", "ChatFrame_AddMessageEventFilter", "ERR_CHAT_PLAYER_NOT_FOUND_S",
			"GetNumGroupMembers", "GetNumGuildMembers", "GetGuildRosterInfo", "issecretvalue", "date", "UnitClass",
			"GetGuildInfo", "C_ChatInfo", "IsEncounterInProgress", "ChatThrottleLib",
		}
		local pieces
		local saved, ns, sent, registered, printed, clock, wall, timers, filter, shown
		local onEvent, finishSends, windowShown
		local tick, refuseSends, chatLock

		before_each(function()
			saved = {}
			for _, name in ipairs(STUBBED) do
				saved[name] = _G[name]
			end
			sent, registered, printed, timers, shown = {}, {}, {}, {}, {}
			clock, wall = 100, 1000000
			finishSends, windowShown, onEvent = true, true, nil
			tick, refuseSends, chatLock = nil, false, false
			local AceComm = {
				Embed = function(_, target)
					target.RegisterComm = function(_, prefix) registered[#registered + 1] = prefix end
					target.SendCommMessage = function(_, prefix, text, dist, target2, prio, callback, arg)
						local m = { prefix = prefix, text = text, dist = dist, target = target2, prio = prio }
						m.progress = function(bytes, result)
							if callback then
								callback(arg, bytes, #text, result)
							end
						end
						sent[#sent + 1] = m
						if finishSends then
							if refuseSends == true or refuseSends == text:sub(1, 1) then
								m.progress(#text, false)
							else
								m.progress(#text)
							end
						end
					end
				end,
			}
			_G.LibStub = function(name) return name == "AceComm-3.0" and AceComm or nil end
			pieces = {}
			_G.ChatThrottleLib = {
				SendAddonMessage = function(_, prio, prefix, text, dist, target2, queue, callback, arg)
					local p = { prio = prio, prefix = prefix, text = text, dist = dist, target = target2, queue = queue }
					p.done = function(ok)
						callback(arg, ok ~= false, ok == false and 9 or 0)
					end
					pieces[#pieces + 1] = p
				end,
			}
			_G.CreateFrame = function()
				return { RegisterEvent = function() end, SetScript = function(_, _, fn) onEvent = fn end }
			end
			_G.C_Timer = {
				After = function(delay, fn) timers[#timers + 1] = { delay = delay, fn = fn } end,
				NewTicker = function(_, fn) tick = fn end,
			}
			_G.GetTime = function() return clock end
			_G.time = function() return wall end
			_G.date = os.date
			_G.UnitName = function() return "Fel" end
			_G.UnitClass = function() return "Warlock", "WARLOCK" end
			_G.Ambiguate = function(name) return name end
			_G.IsInGuild = function() return true end
			_G.GetGuildInfo = function() return "Coven", "Member", 1 end
			_G.IsInRaid = function() return false end
			_G.IsInGroup = function() return false end
			_G.ChatFrame_AddMessageEventFilter = function(_, fn) filter = fn end
			_G.ERR_CHAT_PLAYER_NOT_FOUND_S = "No player named '%s' is currently playing."
			_G.C_ChatInfo = { InChatMessagingLockdown = function() return chatLock end }
			_G.IsEncounterInProgress = function() return false end

			ns = loadNs()
			ns.Print = function(text) printed[#printed + 1] = text end
			ns.UI = {
				tab = "Friends",
				setFriendsTab = function(fn) ns.UI.builder = fn end,
				currentTab = function() return ns.UI.tab end,
				refresh = function() end,
				showDex = function(dex, owner, savedAt)
					shown[#shown + 1] = { dex = dex, owner = owner, savedAt = savedAt }
					ns.UI.viewing = owner
				end,
				owner = function() return ns.UI.viewing end,
				isShown = function() return windowShown end,
				setCompare = function(dex) ns.UI.compare = dex end,
				selectTab = function(name) ns.UI.tab = name end,
			}
		end)

		after_each(function()
			for _, name in ipairs(STUBBED) do
				_G[name] = saved[name]
			end
		end)

		local function start()
			local db = { settings = ns.Settings.normalise(nil) }
			ns.db = db
			ns.dex = ns.Dex.new(db)
			for _, fn in ipairs(ns.onLoaded) do
				fn(db)
			end
			return db
		end

		local function summary(score)
			return ns.Comm.encodeSummary({ score = score, mobs = 3, players = 1, raids = 0 })
		end

		it("registers the prefix and the Friends tab once loaded", function()
			local db = start()
			assert.same({ "SoulDex" }, registered)
			assert.same({}, db.friends)
			assert.equal("function", type(ns.UI.builder))
			assert.equal(1, #ns.onCatch)
		end)

		it("keeps a summary from a guild member", function()
			local db = start()
			ns.Net:OnCommReceived("SoulDex", summary(42), "GUILD", "Bob-Realm")
			assert.equal(42, db.friends.Bob.summary.score)
			assert.equal(wall, db.friends.Bob.seen)
			assert.is_false(db.friends.Bob.added)
			assert.equal("GUILD", sent[#sent].dist)
			assert.equal("S", sent[#sent].text:sub(1, 1))
		end)

		it("sends nothing to the guild when IsInGuild is a secret value", function()
			local secret = {}
			_G.issecretvalue = function(v) return rawequal(v, secret) end
			_G.IsInGuild = function() return secret end
			local db = start()
			local before = #sent
			ns.Net:OnCommReceived("SoulDex", summary(42), "GUILD", "Bob-Realm")
			assert.equal(42, db.friends.Bob.summary.score)
			for i = before + 1, #sent do
				assert.are_not.equal("GUILD", sent[i].dist)
			end
		end)

		it("drops a message whose channel or sender is a secret value", function()
			local secret = {}
			_G.issecretvalue = function(v) return rawequal(v, secret) end
			local db = start()
			ns.Net:OnCommReceived("SoulDex", summary(5), secret, "Bob")
			ns.Net:OnCommReceived("SoulDex", summary(5), "GUILD", secret)
			assert.same({}, db.friends)
		end)

		it("ignores its own messages and strangers' whispers", function()
			local db = start()
			ns.Net:OnCommReceived("SoulDex", summary(5), "GUILD", "Fel")
			ns.Net:OnCommReceived("SoulDex", summary(5), "WHISPER", "Zed")
			ns.Net:OnCommReceived("Other", summary(5), "GUILD", "Amy")
			assert.same({}, db.friends)
		end)

		it("takes whispered summaries from added friends", function()
			local db = start()
			ns.Net.addFriend("ann")
			assert.is_true(db.friends.Ann.added)
			assert.equal("WHISPER", sent[#sent].dist)
			assert.equal("Ann", sent[#sent].target)
			assert.equal(ns.Comm.encodeRequest("Q"), sent[#sent].text)
			ns.Net:OnCommReceived("SoulDex", summary(7), "WHISPER", "Ann")
			assert.equal(7, db.friends.Ann.summary.score)
		end)

		it("won't add yourself and removes added friends", function()
			local db = start()
			ns.Net.addFriend("fel")
			assert.is_nil(db.friends.Fel)
			ns.Net.addFriend("Ann")
			ns.Net.removeFriend("ann")
			assert.is_nil(db.friends.Ann)
			ns.Net.removeFriend("Nobody")
			assert.matches("isn't on your friends list", printed[#printed])
		end)

		it("adds and removes two-part names", function()
			local db = start()
			ns.Net.addFriend("forgot shards")
			assert.is_true(db.friends["Forgot Shards"].added)
			assert.equal("Forgot Shards", sent[#sent].target)
			ns.Net.removeFriend("Forgot Shards")
			assert.is_nil(db.friends["Forgot Shards"])
		end)

		local function rosterOf(members)
			_G.GetNumGuildMembers = function() return #members end
			_G.GetGuildRosterInfo = function(i)
				local m = members[i]
				return m[1], "Member", 1, 60, "", "", "", "", true, 0, m[2]
			end
		end

		it("ignores a guild member the roster says isn't a warlock", function()
			rosterOf({ { "Mia-Realm", "MAGE" }, { "Lok-Realm", "WARLOCK" } })
			local db = start()
			ns.Net:OnCommReceived("SoulDex", summary(9), "GUILD", "Mia")
			ns.Net:OnCommReceived("SoulDex", summary(7), "GUILD", "Lok")
			assert.is_nil(db.friends.Mia)
			assert.equal(7, db.friends.Lok.summary.score)
		end)

		it("ignores a group member who isn't a warlock", function()
			_G.UnitClass = function(unit)
				if unit == "Pip" then
					return "Priest", "PRIEST"
				end
				return "Warlock", "WARLOCK"
			end
			local db = start()
			ns.Net:OnCommReceived("SoulDex", summary(9), "PARTY", "Pip")
			assert.is_nil(db.friends.Pip)
		end)

		it("drops saved non-warlocks once the guild roster shows their class", function()
			local db = start()
			ns.Net:OnCommReceived("SoulDex", summary(9), "GUILD", "Mia")
			ns.Net.addFriend("Hal")
			assert.is_not_nil(db.friends.Mia)
			rosterOf({ { "Mia", "MAGE" }, { "Hal", "HUNTER" } })
			onEvent(nil, "GUILD_ROSTER_UPDATE")
			assert.is_nil(db.friends.Mia)
			assert.is_nil(db.friends.Hal)
		end)

		it("won't add someone the roster says isn't a warlock", function()
			rosterOf({ { "Mia", "MAGE" } })
			local db = start()
			ns.Net.addFriend("Mia")
			assert.is_nil(db.friends.Mia)
			assert.equal("Mia isn't a warlock.", printed[#printed])
		end)

		it("keeps senders whose class it can't tell", function()
			local db = start()
			_G.UnitClass = function() return nil end
			ns.Net:OnCommReceived("SoulDex", summary(9), "GUILD", "Zed")
			assert.is_not_nil(db.friends.Zed)
		end)

		it("sends nothing when you aren't a warlock", function()
			_G.UnitClass = function(unit)
				if unit == "player" then
					return "Priest", "PRIEST"
				end
				return "Warlock", "WARLOCK"
			end
			local db = start()
			ns.Net:OnCommReceived("SoulDex", summary(9), "GUILD", "Bob")
			ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeRequest("Q"), "WHISPER", "Bob")
			ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeRequest("R"), "WHISPER", "Bob")
			onEvent(nil, "PLAYER_ENTERING_WORLD")
			for _, t in ipairs(timers) do
				t.fn()
			end
			assert.same({}, sent)
			assert.is_not_nil(db.friends.Bob)
		end)

		it("removes a guild member you never added", function()
			local db = start()
			ns.Net:OnCommReceived("SoulDex", summary(42), "GUILD", "Bob")
			ns.Net.removeFriend("Bob")
			assert.is_nil(db.friends.Bob)
			assert.equal("Removed Bob.", printed[#printed])
		end)

		it("clean up keeps added people and anyone in the guild or group", function()
			local db = start()
			_G.GetNumGroupMembers = function() return 2 end
			_G.UnitName = function(unit)
				if unit == "party1" then
					return "Pat", "Two"
				end
				return "Fel"
			end
			_G.GetNumGuildMembers = function() return 1 end
			_G.GetGuildRosterInfo = function() return "Gil-Realm" end
			ns.Net.addFriend("Ann")
			for _, who in ipairs({ "Pat Two", "Gil", "Zed", "Old" }) do
				ns.Net:OnCommReceived("SoulDex", summary(1), "GUILD", who)
			end
			ns.Net.cleanUp()
			assert.is_not_nil(db.friends.Ann)
			assert.is_not_nil(db.friends["Pat Two"])
			assert.is_not_nil(db.friends.Gil)
			assert.is_nil(db.friends.Zed)
			assert.is_nil(db.friends.Old)
			assert.equal("Removed 2 people.", printed[#printed])
		end)

		it("clean up removes nobody while the guild roster is not loaded", function()
			local db = start()
			_G.GetNumGroupMembers = function() return 0 end
			_G.GetNumGuildMembers = function() return 0 end
			ns.Net:OnCommReceived("SoulDex", summary(1), "GUILD", "Gil")
			ns.Net.cleanUp()
			assert.is_not_nil(db.friends.Gil)
			assert.equal(
				"Can't read your guild and group right now, so nobody was removed. Try Clean up again in a moment.",
				printed[#printed])
		end)

		it("clean up does not take a guild rank for part of a name", function()
			local db = start()
			_G.GetNumGroupMembers = function() return 0 end
			_G.GetNumGuildMembers = function() return 1 end
			_G.GetGuildRosterInfo = function() return "Gil", "Officer" end
			for _, who in ipairs({ "Gil", "Gil Officer" }) do
				ns.Net:OnCommReceived("SoulDex", summary(1), "GUILD", who)
			end
			ns.Net.cleanUp()
			assert.is_not_nil(db.friends.Gil)
			assert.is_nil(db.friends["Gil Officer"])
			assert.equal("Removed 1 person.", printed[#printed])
		end)

		it("clean up removes nobody when a roster name is a secret value", function()
			local secret = {}
			_G.issecretvalue = function(v) return rawequal(v, secret) end
			local db = start()
			_G.GetNumGroupMembers = function() return 0 end
			_G.GetNumGuildMembers = function() return 2 end
			_G.GetGuildRosterInfo = function(i) return i == 1 and "Gil" or secret end
			for _, who in ipairs({ "Gil", "Zed" }) do
				ns.Net:OnCommReceived("SoulDex", summary(1), "GUILD", who)
			end
			ns.Net.cleanUp()
			assert.is_not_nil(db.friends.Zed)
			assert.matches("nobody was removed", printed[#printed])
		end)

		it("ignores a request with a bad version or shape", function()
			start()
			local before = #sent
			ns.Net:OnCommReceived("SoulDex", "R\t2", "WHISPER", "Bob")
			ns.Net:OnCommReceived("SoulDex", "Rxyz", "WHISPER", "Bob")
			ns.Net:OnCommReceived("SoulDex", "Q", "WHISPER", "Bob")
			assert.equal(before, #sent)
		end)

		it("asks again at 60 s and gives up at 90 s", function()
			start()
			ns.Net.browse("Bob")
			local asks = #sent
			assert.equal(2, #timers)
			assert.equal(60, timers[1].delay)
			assert.equal(90, timers[2].delay)
			clock = clock + 60
			timers[1].fn()
			assert.equal(asks + 1, #sent)
			assert.equal(ns.Comm.encodeRequest("R"), sent[#sent].text)
			assert.equal("No answer from Bob yet, asking again...", printed[#printed])
			clock = clock + 30
			timers[2].fn()
			assert.equal("No answer from Bob.", printed[#printed])
			local payload = ns.Comm.encodeDex({ mobs = {}, places = {}, players = {}, raids = {} })
			ns.Net:OnCommReceived("SoulDex", payload, "WHISPER", "Bob")
			assert.equal(0, #shown)
		end)

		it("once the dex is announced it waits for it: no second ask, a later deadline", function()
			start()
			ns.Net.browse("Bob")
			local asks = #sent
			clock = clock + 5
			ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeComing(60000), "WHISPER", "Bob")
			clock = 160
			timers[1].fn()
			assert.equal(asks, #sent)
			assert.equal(0, #printed)
			clock = 190
			timers[2].fn()
			assert.equal(0, #printed)
			assert.equal(3, #timers)
			assert.equal(245, timers[3].delay)
			ns.Net.browse("Bob")
			assert.equal(asks, #sent)
			assert.equal(3, #timers)
			clock = 300
			local payload = ns.Comm.encodeDex({ mobs = {}, places = {}, players = {}, raids = {} })
			ns.Net:OnCommReceived("SoulDex", payload, "WHISPER", "Bob")
			assert.equal(1, #shown)
			timers[3].fn()
			assert.equal(0, #printed)
		end)

		it("asks again when Browse dex is pressed after an announced dex should have arrived", function()
			start()
			ns.Net.browse("Bob")
			local asks = #sent
			clock = clock + 5
			ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeComing(60000), "WHISPER", "Bob")
			clock = 404
			ns.Net.browse("Bob")
			assert.equal(asks, #sent)
			clock = 406
			ns.Net.browse("Bob")
			assert.equal(asks + 1, #sent)
			assert.equal(ns.Comm.encodeRequest("R"), sent[#sent].text)
		end)

		it("gives up on an announced dex at its own deadline", function()
			start()
			ns.Net.browse("Bob")
			ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeComing(60000), "WHISPER", "Bob")
			ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeComing(170000), "WHISPER", "Bob")
			clock = 190
			timers[2].fn()
			assert.equal(240, timers[3].delay)
			clock = 430
			timers[3].fn()
			assert.equal("Bob's dex didn't arrive in time.", printed[#printed])
			local payload = ns.Comm.encodeDex({ mobs = {}, places = {}, players = {}, raids = {} })
			ns.Net:OnCommReceived("SoulDex", payload, "WHISPER", "Bob")
			assert.equal(0, #shown)
		end)

		it("ignores 'it's coming' from someone it did not ask", function()
			start()
			ns.Net.browse("Bob")
			ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeComing(60000), "WHISPER", "Zed")
			ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeComing(60000), "GUILD", "Bob")
			clock = 160
			timers[1].fn()
			assert.equal("No answer from Bob yet, asking again...", printed[#printed])
		end)

		it("a dex arriving while the window is closed does not open it", function()
			start()
			ns.Net.browse("Bob")
			windowShown = false
			local payload = ns.Comm.encodeDex({ mobs = {}, places = {}, players = {}, raids = {} })
			ns.Net:OnCommReceived("SoulDex", payload, "WHISPER", "Bob")
			assert.equal(0, #shown)
			assert.equal("Friends", ns.UI.tab)
			assert.equal("Bob's dex arrived while SoulDex was closed. It's saved: press Browse dex to see it.",
				printed[#printed])
			local count, lines = #sent, #printed
			clock = 160
			timers[1].fn()
			clock = 190
			timers[2].fn()
			assert.equal(count, #sent)
			assert.equal(lines, #printed)
		end)

		it("an answer before 60 s stops the retry", function()
			start()
			ns.Net.browse("Bob")
			local payload = ns.Comm.encodeDex({ mobs = {}, places = {}, players = {}, raids = {} })
			ns.Net:OnCommReceived("SoulDex", payload, "WHISPER", "Bob")
			local count = #sent
			timers[1].fn()
			timers[2].fn()
			assert.equal(count, #sent)
			assert.equal(1, #shown)
		end)

		it("a late dex from someone browsed earlier is ignored", function()
			start()
			ns.Net.browse("Ann")
			ns.Net.browse("Bob")
			local payload = ns.Comm.encodeDex({ mobs = {}, places = {}, players = {}, raids = {} })
			ns.Net:OnCommReceived("SoulDex", payload, "WHISPER", "Ann")
			assert.equal(0, #shown)
			ns.Net:OnCommReceived("SoulDex", payload, "WHISPER", "Bob")
			assert.equal("Bob", shown[1].owner)
		end)

		it("answers a dex request in bulk, once per 30 s", function()
			start()
			local request = ns.Comm.encodeRequest("R")
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Bob")
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Bob")
			local replies = {}
			for _, m in ipairs(sent) do
				if m.text:sub(1, 1) == "D" then
					replies[#replies + 1] = m
				end
			end
			assert.equal(1, #replies)
			assert.equal("BULK", replies[1].prio)
			assert.equal("Bob", replies[1].target)
			clock = clock + 30
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Bob")
			assert.equal("D", sent[#sent].text:sub(1, 1))
		end)

		describe("long messages", function()
			local long = "B\t1\n" .. string.rep("R\195\169my\tKill\n", 80)

			local function joined()
				local out = {}
				for i, p in ipairs(pieces) do
					out[i] = p.text:sub(2)
				end
				return table.concat(out)
			end

			local function finishAll()
				local guard = 0
				while pieces[#pieces] and not pieces[#pieces].finished and guard < 100 do
					guard = guard + 1
					local p = pieces[#pieces]
					p.finished = true
					p.done(true)
				end
			end

			it("go out in pieces one at a time, and arrive whole", function()
				start()
				local results = {}
				ns.Net.sendTo(long, "WHISPER", "Bob", function(_, sentBytes, total, result)
					results[#results + 1] = { sent = sentBytes, total = total, result = result }
				end)
				assert.equal(1, #pieces)
				assert.equal("SoulDex", pieces[1].prefix)
				assert.equal("WHISPER", pieces[1].dist)
				assert.equal("Bob", pieces[1].target)
				pieces[1].finished = true
				pieces[1].done(true)
				assert.equal(2, #pieces)
				finishAll()
				assert.equal(long, joined())
				assert.equal(#pieces, #results)
				assert.equal(#long, results[#results].sent)
				assert.equal("ok", ns.Net.sendOutcome(results[#results].sent, results[#results].total, results[#results].result))
			end)

			it("never wait behind each other's pieces: the second starts when the first ends", function()
				start()
				ns.Net.sendTo(long, "WHISPER", "Bob")
				ns.Net.sendTo(long, "GUILD")
				assert.equal(1, #pieces)
				while pieces[#pieces].text:sub(1, 1) ~= "\003" do
					assert.equal("WHISPER", pieces[#pieces].dist)
					pieces[#pieces].done(true)
				end
				local firstEnds = #pieces
				assert.equal("WHISPER", pieces[firstEnds].dist)
				pieces[firstEnds].done(true)
				assert.equal(firstEnds + 1, #pieces)
				assert.equal("GUILD", pieces[#pieces].dist)
				assert.equal("\001", pieces[#pieces].text:sub(1, 1))
			end)

			it("let a short message go before their next piece", function()
				start()
				finishSends = false
				ns.Net.sendTo(long, "WHISPER", "Bob")
				local before = #sent
				ns.Net.sendTo(ns.Comm.encodeRequest("Q"), "WHISPER", "Ann")
				assert.equal(before + 1, #sent)
				pieces[1].done(true)
				assert.equal(1, #pieces)
				sent[#sent].progress(#sent[#sent].text)
				assert.equal(2, #pieces)
			end)

			it("stop at a refused piece and report it", function()
				start()
				local results = {}
				ns.Net.sendTo(long, "WHISPER", "Bob", function(_, sentBytes, total, result)
					results[#results + 1] = ns.Net.sendOutcome(sentBytes, total, result)
				end)
				pieces[1].done(false)
				assert.equal(1, #pieces)
				assert.same({ "failed" }, results)
				ns.Net.sendTo(long, "WHISPER", "Ann")
				assert.equal(2, #pieces)
				assert.equal("Ann", pieces[2].target)
				assert.equal("\001", pieces[2].text:sub(1, 1))
			end)

			it("count a piece the library threw on as refused, and carry on with the next message", function()
				start()
				local results = {}
				_G.ChatThrottleLib.SendAddonMessage = function() error("bad piece") end
				ns.Net.sendTo(long, "WHISPER", "Bob", function(_, sentBytes, total, result)
					results[#results + 1] = ns.Net.sendOutcome(sentBytes, total, result)
				end)
				assert.same({ "failed" }, results)
				local tried = 0
				_G.ChatThrottleLib.SendAddonMessage = function() tried = tried + 1 end
				ns.Net.sendTo(long, "WHISPER", "Ann")
				assert.equal(1, tried)
			end)

			it("drop the rest when chat locks part-way", function()
				start()
				local results = {}
				ns.Net.sendTo(long, "WHISPER", "Bob", function(_, sentBytes, total, result)
					results[#results + 1] = ns.Net.sendOutcome(sentBytes, total, result)
				end)
				chatLock = true
				pieces[1].done(true)
				assert.equal(1, #pieces)
				assert.equal("failed", results[#results])
			end)

			it("carry a big dex at bulk priority after saying it is coming", function()
				local db = start()
				local where = { time = 5, zone = "Dun Morogh", group = "Eastern Kingdoms" }
				for i = 1, 40 do
					ns.dex:recordMob({ name = "Tr\195\182gg " .. i }, where)
				end
				ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeRequest("R"), "WHISPER", "Bob")
				local msg = ns.Comm.encodeDex(db)
				assert.equal(ns.Comm.encodeComing(#msg), sent[#sent].text)
				assert.equal("BULK", pieces[1].prio)
				finishAll()
				assert.equal(msg, joined())
				clock = clock + 11
				ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeRequest("R"), "WHISPER", "Ann")
				assert.equal("Ann", pieces[#pieces].target)
			end)
		end)

		it("says the dex is coming, with its size, before sending it", function()
			start()
			ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeRequest("R"), "WHISPER", "Bob")
			local coming, dex = sent[#sent - 1], sent[#sent]
			assert.equal("D", dex.text:sub(1, 1))
			assert.equal(ns.Comm.encodeComing(#dex.text), coming.text)
			assert.equal("WHISPER", coming.dist)
			assert.equal("Bob", coming.target)
			assert.is_nil(coming.prio)
		end)

		it("ignores dex requests while a dex is still being sent", function()
			start()
			finishSends = false
			local request = ns.Comm.encodeRequest("R")
			local function dexes()
				local out = {}
				for _, m in ipairs(sent) do
					if m.text:sub(1, 1) == "D" then
						out[#out + 1] = m
					end
				end
				return out
			end
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Bob")
			assert.equal(1, #dexes())
			local first = dexes()[1]
			first.progress(1)
			clock = clock + 45
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Bob")
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Ann")
			assert.equal(1, #dexes())
			first.progress(#first.text)
			clock = clock + 1
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Ann")
			assert.equal(2, #dexes())
			assert.equal("Ann", dexes()[2].target)
			clock = clock + 61
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Bob")
			assert.equal(2, #dexes())
			clock = clock + 1
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Bob")
			assert.equal(3, #dexes())
			dexes()[2].progress(#dexes()[2].text)
			clock = clock + 31
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Cid")
			assert.equal(3, #dexes())
		end)

		it("frees the dex slot when the game refuses a piece, and answers the asker again", function()
			start()
			finishSends = false
			local request = ns.Comm.encodeRequest("R")
			local function dexes()
				local out = {}
				for _, m in ipairs(sent) do
					if m.text:sub(1, 1) == "D" then
						out[#out + 1] = m
					end
				end
				return out
			end
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Bob")
			assert.equal(1, #dexes())
			dexes()[1].progress(10, false)
			clock = clock + 1
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Ann")
			assert.equal(2, #dexes())
			dexes()[2].progress(10, false)
			clock = clock + 1
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Bob")
			assert.equal(3, #dexes())
		end)

		it("whispers the version again when the game refused it", function()
			start()
			finishSends = false
			local query = ns.Comm.encodeRequest("Q")
			local function versions()
				local out = {}
				for _, m in ipairs(sent) do
					if m.text:sub(1, 1) == "V" and m.dist == "WHISPER" then
						out[#out + 1] = m
					end
				end
				return out
			end
			ns.version = "v1.8.1"
			ns.Net:OnCommReceived("SoulDex", query, "WHISPER", "Bob")
			assert.equal(1, #versions())
			versions()[1].progress(#versions()[1].text, false)
			clock = clock + 11
			ns.Net:OnCommReceived("SoulDex", query, "WHISPER", "Bob")
			assert.equal(2, #versions())
			versions()[2].progress(#versions()[2].text)
			clock = clock + 11
			ns.Net:OnCommReceived("SoulDex", query, "WHISPER", "Bob")
			assert.equal(2, #versions())
		end)

		it("leaves 10 s between dexes to different people", function()
			start()
			local request = ns.Comm.encodeRequest("R")
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Bob")
			local count = #sent
			clock = clock + 9
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Ann")
			assert.equal(count, #sent)
			clock = clock + 1
			ns.Net:OnCommReceived("SoulDex", request, "WHISPER", "Ann")
			assert.equal(count + 2, #sent)
		end)

		describe("diagnostic log", function()
			local lines

			before_each(function()
				lines = {}
				ns.log = function(cat, msg, fields)
					lines[#lines + 1] = { cat = cat, msg = msg, fields = fields or {} }
				end
			end)

			local function line(msg, pred)
				for _, l in ipairs(lines) do
					if l.cat == "net" and l.msg == msg and (pred == nil or pred(l.fields)) then
						return l.fields
					end
				end
				return nil
			end

			local function login()
				onEvent(nil, "PLAYER_ENTERING_WORLD")
				timers[#timers].fn()
			end

			it("counts the raw pieces of the asked dex and says why it was unreadable", function()
				start()
				ns.Net.browse("Bob")
				ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeComing(600), "WHISPER", "Bob")
				onEvent(nil, "CHAT_MSG_ADDON", "SoulDex", "\001D\t1\nM\t", "WHISPER", "Bob")
				onEvent(nil, "CHAT_MSG_ADDON", "SoulDex", "\002Wo\195", "WHISPER", "Bob")
				onEvent(nil, "CHAT_MSG_ADDON", "SoulDex", "\003lf", "WHISPER", "Bob")
				onEvent(nil, "CHAT_MSG_ADDON", "SoulDex", "\001zzz", "WHISPER", "Zed")
				onEvent(nil, "CHAT_MSG_ADDON", "Other", "\001zzz", "WHISPER", "Bob")
				clock = clock + 7
				ns.Net:OnCommReceived("SoulDex", "D\t1\nM\tWo\195lf", "WHISPER", "Bob")
				local heard = line("recv", function(f) return f.kind == "D" end)
				assert.equal("unreadable", heard.result)
				assert.equal(3, heard.pieces)
				assert.equal(0, heard.restarts)
				assert.equal(7, heard.seconds)
				assert.equal(2, heard.line)
				assert.equal("M", heard.record)
				assert.equal(1, heard.broken)
			end)

			it("logs what arrived of a dex that never came", function()
				start()
				ns.Net.browse("Bob")
				ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeComing(600), "WHISPER", "Bob")
				onEvent(nil, "CHAT_MSG_ADDON", "SoulDex", "\001D\t1\nM\t", "WHISPER", "Bob")
				onEvent(nil, "CHAT_MSG_ADDON", "SoulDex", "\002Wolf", "WHISPER", "Bob")
				clock = clock + 1000
				timers[#timers].fn()
				local late = line("dex late")
				assert.is_table(late)
				assert.equal("Bob", late.name)
				assert.equal(2, late.pieces)
				assert.equal(600, late.announced)
			end)

			it("logs how far a send got", function()
				start()
				ns.Net.sendTo("Q\t1", "WHISPER", "Bob")
				local done = line("sent", function(f) return f.kind == "Q" end)
				assert.equal(3, done.sent)
				assert.equal(3, done.bytes)
			end)

			it("puts the announced size beside the size of a dex that arrived", function()
				start()
				ns.Net.browse("Bob")
				ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeComing(6000), "WHISPER", "Bob")
				ns.Net:OnCommReceived("SoulDex", "D\t1\nbroken", "WHISPER", "Bob")
				local heard = line("recv", function(f) return f.kind == "D" end)
				assert.equal("unreadable", heard.result)
				assert.equal(6000, heard.announced)
				assert.equal(10, heard.bytes)
			end)

			it("logs the game's guild answers at start", function()
				start()
				local f = line("start")
				assert.is_true(f.inGuild)
				assert.equal("Coven", f.guild)
				assert.equal(0, f.friends)
			end)

			it("logs each announcement: why, the raw guild and group answers, the channels", function()
				start()
				login()
				local f = line("announce")
				assert.equal("login", f.why)
				assert.is_true(f.inGuild)
				assert.is_false(f.inGroup)
				assert.same({ "GUILD" }, f.channels)
				assert.is_not_nil(line("send", function(s) return s.kind == "S" and s.to == "GUILD" end))
			end)

			it("logs how each send ended, as the game reported it", function()
				start()
				login()
				local guild
				for _, m in ipairs(sent) do
					if m.dist == "GUILD" and m.text:sub(1, 1) == "S" then
						guild = m
					end
				end
				local function failed(f) return f.result == "failed" end
				assert.is_nil(line("sent", failed))
				guild.progress(#guild.text, false)
				local f = line("sent", failed)
				assert.equal("S", f.kind)
				assert.equal("GUILD", f.to)
				assert.equal("failed", f.result)
				assert.is_false(f.code)
			end)

			it("logs a message that arrived with no readable sender", function()
				start()
				ns.Net:OnCommReceived("SoulDex", summary(4), "GUILD", nil)
				local f = line("recv")
				assert.equal("bad message", f.result)
				assert.equal("GUILD", f.via)
			end)

			it("logs a secret guild answer as it came, and no channel", function()
				local secret = {}
				_G.issecretvalue = function(v) return rawequal(v, secret) end
				_G.IsInGuild = function() return secret end
				start()
				login()
				local f = line("announce")
				assert.is_true(rawequal(secret, f.inGuild))
				assert.same({}, f.channels)
			end)

			it("logs why an announcement was sent", function()
				start()
				login()
				clock = clock + 400
				ns.Net:OnCommReceived("SoulDex", summary(4), "GUILD", "Bob")
				assert.is_not_nil(line("announce", function(f) return f.why == "newcomer" end))
				clock = clock + 400
				ns.onCatch[1]({}, {})
				assert.is_not_nil(line("announce", function(f) return f.why == "claim" end))
			end)

			it("logs a heard summary that was kept, and a newly listed person", function()
				start()
				ns.Net:OnCommReceived("SoulDex", summary(42), "GUILD", "Bob-Realm")
				local f = line("recv")
				assert.equal("S", f.kind)
				assert.equal("GUILD", f.via)
				assert.equal("Bob-Realm", f.from)
				assert.equal("ok", f.result)
				assert.equal("GUILD", line("listed").via)
				assert.equal("Bob", line("listed").name)
			end)

			it("logs why a message was ignored", function()
				rosterOf({ { "Mia", "MAGE" } })
				start()
				ns.Net:OnCommReceived("SoulDex", summary(5), "GUILD", "Fel")
				ns.Net:OnCommReceived("SoulDex", summary(5), "WHISPER", "Zed")
				ns.Net:OnCommReceived("SoulDex", summary(5), "GUILD", "Mia")
				ns.Net:OnCommReceived("SoulDex", "S\tjunk", "GUILD", "Lok")
				local function result(from)
					local f = line("recv", function(r) return r.from == from end)
					return f and f.result
				end
				assert.equal("own", result("Fel"))
				assert.equal("not accepted", result("Zed"))
				assert.is_false(line("recv", function(r) return r.from == "Zed" end).added)
				assert.equal("not warlock", result("Mia"))
				assert.equal("MAGE", line("recv", function(r) return r.from == "Mia" end).class)
				assert.equal("unreadable", result("Lok"))
			end)

			it("logs a send skipped because you aren't a warlock", function()
				_G.UnitClass = function(unit)
					if unit == "player" then
						return "Priest", "PRIEST"
					end
					return "Warlock", "WARLOCK"
				end
				start()
				login()
				local f = line("send skipped")
				assert.equal("S", f.kind)
				assert.equal("PRIEST", f.class)
				assert.is_nil(line("send"))
			end)

			it("logs saved people dropped for their class", function()
				start()
				ns.Net:OnCommReceived("SoulDex", summary(9), "GUILD", "Mia")
				rosterOf({ { "Mia", "MAGE" } })
				onEvent(nil, "GUILD_ROSTER_UPDATE")
				assert.equal(1, line("dropped").count)
			end)

			it("logs a guild change", function()
				start()
				_G.IsInGuild = function() return false end
				onEvent(nil, "PLAYER_GUILD_UPDATE")
				assert.is_false(line("guild update").inGuild)
			end)

			it("logs a heard version, and puts each sender's last version on their lines", function()
				start()
				ns.Net:OnCommReceived("SoulDex", summary(3), "GUILD", "Bob")
				assert.is_nil(line("recv", function(f) return f.kind == "S" end).version)
				ns.Net:OnCommReceived("SoulDex", "V\t1\tv1.7.0", "GUILD", "Bob")
				assert.equal("v1.7.0", line("recv", function(f) return f.kind == "V" end).version)
				clock = clock + 400
				ns.Net:OnCommReceived("SoulDex", summary(4), "GUILD", "Bob")
				local last
				for _, l in ipairs(lines) do
					if l.msg == "recv" then
						last = l.fields
					end
				end
				assert.equal("S", last.kind)
				assert.equal("v1.7.0", last.version)
			end)

			it("keeps a sender's version with them, so it outlasts a reload", function()
				local db = start()
				ns.Net.addFriend("Ann")
				ns.Net:OnCommReceived("SoulDex", summary(3), "WHISPER", "Ann")
				ns.Net:OnCommReceived("SoulDex", "V\t1\tv1.8.0", "WHISPER", "Ann")
				assert.equal("v1.8.0", db.friends.Ann.version)
				ns.Net:OnCommReceived("SoulDex", "V\t1\tv1.9.0", "WHISPER", "Zed")
				assert.is_nil(db.friends.Zed)
			end)

			it("logs adding and removing by name", function()
				start()
				ns.Net.addFriend("Ann")
				assert.equal("added", line("add").result)
				ns.Net.removeFriend("Ann")
				assert.equal("Ann", line("remove").name)
			end)
		end)

		describe("an announcement the game refused", function()
			local function login()
				onEvent(nil, "PLAYER_ENTERING_WORLD")
				timers[#timers].fn()
			end

			local function guildSummaries()
				local n = 0
				for _, m in ipairs(sent) do
					if m.dist == "GUILD" and m.text:sub(1, 1) == "S" then
						n = n + 1
					end
				end
				return n
			end

			it("goes out again at the next tick, and then waits for the heartbeat", function()
				start()
				refuseSends = true
				login()
				assert.equal(1, guildSummaries())
				refuseSends = false
				clock = clock + 60
				tick()
				assert.equal(2, guildSummaries())
				clock = clock + 60
				tick()
				assert.equal(2, guildSummaries())
			end)

			it("keeps trying each tick while the game keeps refusing", function()
				start()
				refuseSends = true
				login()
				clock = clock + 60
				tick()
				clock = clock + 60
				tick()
				assert.equal(3, guildSummaries())
			end)

			it("goes out as soon as the game lifts the restriction", function()
				start()
				refuseSends = true
				login()
				refuseSends = false
				clock = clock + 31
				onEvent(nil, "ADDON_RESTRICTION_STATE_CHANGED")
				assert.equal(2, guildSummaries())
				clock = clock + 31
				onEvent(nil, "ENCOUNTER_END")
				onEvent(nil, "PLAYER_REGEN_ENABLED")
				assert.equal(2, guildSummaries())
			end)

			it("is not sent again just because combat ended", function()
				start()
				login()
				clock = clock + 31
				onEvent(nil, "PLAYER_REGEN_ENABLED")
				assert.equal(1, guildSummaries())
			end)

			it("is logged as a retry", function()
				local whys = {}
				ns.log = function(cat, msg, fields)
					if cat == "net" and msg == "announce" then
						whys[#whys + 1] = fields.why
					end
				end
				start()
				refuseSends = true
				login()
				refuseSends = false
				clock = clock + 60
				tick()
				assert.same({ "login", "retry" }, whys)
			end)
		end)

		describe("a chat lockdown", function()
			local function login()
				onEvent(nil, "PLAYER_ENTERING_WORLD")
				timers[#timers].fn()
			end

			local function count(kind, dist)
				local n = 0
				for _, m in ipairs(sent) do
					if m.text:sub(1, 1) == kind and (not dist or m.dist == dist) then
						n = n + 1
					end
				end
				return n
			end

			it("holds an announcement and sends it when the lock lifts", function()
				ns.version = "v1.8.2"
				start()
				chatLock = true
				login()
				assert.equal(0, #sent)
				onEvent(nil, "ENCOUNTER_END")
				assert.equal(0, #sent)
				chatLock = false
				onEvent(nil, "ENCOUNTER_END")
				assert.equal(1, count("S", "GUILD"))
				assert.equal(1, count("V", "GUILD"))
			end)

			it("treats an unreadable lock answer as locked", function()
				local secret = {}
				_G.issecretvalue = function(v) return rawequal(v, secret) end
				_G.C_ChatInfo = { InChatMessagingLockdown = function() return secret end }
				start()
				login()
				assert.equal(0, #sent)
			end)

			it("holds during an encounter even when chat reads unlocked", function()
				_G.IsEncounterInProgress = function() return true end
				start()
				login()
				assert.equal(0, #sent)
			end)

			it("asks added friends nothing while locked", function()
				start()
				ns.Net.addFriend("Ann")
				local before = count("Q")
				chatLock = true
				wall = wall + 120
				clock = clock + 60
				tick()
				assert.equal(before, count("Q"))
				chatLock = false
				wall = wall + 60
				clock = clock + 60
				tick()
				assert.equal(before + 1, count("Q"))
			end)

			it("owes an answer asked for while locked, and pays it when the lock lifts", function()
				start()
				chatLock = true
				ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeRequest("Q"), "WHISPER", "Bob")
				assert.equal(0, count("S"))
				chatLock = false
				onEvent(nil, "ADDON_RESTRICTION_STATE_CHANGED")
				assert.equal(1, count("S", "WHISPER"))
				assert.equal("Bob", sent[#sent].target)
				clock = clock + 60
				tick()
				assert.equal(1, count("S", "WHISPER"))
			end)

			it("answers again at the next tick when the game refused the answer", function()
				start()
				refuseSends = "S"
				ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeRequest("Q"), "WHISPER", "Bob")
				assert.equal(1, count("S", "WHISPER"))
				refuseSends = false
				clock = clock + 60
				tick()
				assert.equal(2, count("S", "WHISPER"))
				clock = clock + 60
				tick()
				assert.equal(2, count("S", "WHISPER"))
			end)

			it("forgets an owed answer after five minutes", function()
				start()
				chatLock = true
				ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeRequest("Q"), "WHISPER", "Bob")
				clock = clock + 301
				chatLock = false
				onEvent(nil, "ENCOUNTER_END")
				assert.equal(0, count("S", "WHISPER"))
			end)

			it("sends no dex while locked", function()
				start()
				chatLock = true
				ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeRequest("R"), "WHISPER", "Bob")
				assert.equal(0, count("D"))
				chatLock = false
				ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeRequest("R"), "WHISPER", "Bob")
				assert.equal(1, count("D"))
			end)

			it("announces again when only the version was refused", function()
				ns.version = "v1.8.2"
				start()
				refuseSends = "V"
				login()
				refuseSends = false
				clock = clock + 60
				tick()
				assert.equal(2, count("V", "GUILD"))
			end)

			it("logs the lock state with each send, and a held announcement", function()
				local lines = {}
				ns.log = function(cat, msg, fields)
					if cat == "net" then
						lines[#lines + 1] = { msg = msg, fields = fields }
					end
				end
				start()
				chatLock = true
				login()
				chatLock = false
				onEvent(nil, "ENCOUNTER_END")
				local held, send, done
				for _, l in ipairs(lines) do
					if l.msg == "announce held" then
						held = l.fields
					elseif l.msg == "send" and not send then
						send = l.fields
					elseif l.msg == "sent" and not done then
						done = l.fields
					end
				end
				assert.equal("login", held.why)
				assert.is_false(send.locked)
				assert.is_false(done.locked)
			end)
		end)

		describe("version notice", function()
			local function versions(dist)
				local out = {}
				for _, m in ipairs(sent) do
					if m.text:sub(1, 1) == "V" and (not dist or m.dist == dist) then
						out[#out + 1] = m
					end
				end
				return out
			end

			it("tells the guild its version with every announcement, right after the summary", function()
				ns.version = "v1.4.0"
				start()
				onEvent(nil, "PLAYER_ENTERING_WORLD")
				timers[1].fn()
				assert.equal(1, #versions("GUILD"))
				assert.equal("V\t1\tv1.4.0", versions()[1].text)
				assert.equal("S", sent[#sent - 1].text:sub(1, 1))
				clock = clock + 300
				ns.onCatch[1]()
				assert.equal(2, #versions("GUILD"))
			end)

			it("a newcomer's summary is answered with the version too", function()
				ns.version = "v1.4.0"
				start()
				ns.Net:OnCommReceived("SoulDex", summary(1), "GUILD", "Bob")
				assert.equal(1, #versions("GUILD"))
				clock = clock + 31
				ns.Net:OnCommReceived("SoulDex", summary(1), "GUILD", "Bob")
				assert.equal(1, #versions("GUILD"))
			end)

			it("sends no version when there is no channel", function()
				ns.version = "v1.4.0"
				_G.IsInGuild = function() return false end
				start()
				onEvent(nil, "PLAYER_ENTERING_WORLD")
				timers[1].fn()
				assert.equal(0, #versions())
			end)

			it("whispers it once to someone who asks for your summary", function()
				ns.version = "v1.4.0"
				start()
				ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeRequest("Q"), "WHISPER", "Bob")
				clock = clock + 60
				ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeRequest("Q"), "WHISPER", "Bob")
				assert.equal(1, #versions("WHISPER"))
				assert.equal("Bob", versions()[1].target)
			end)

			it("an unbuilt checkout tells nobody", function()
				ns.version = "dev"
				start()
				onEvent(nil, "PLAYER_ENTERING_WORLD")
				timers[1].fn()
				ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeRequest("Q"), "WHISPER", "Bob")
				assert.equal(0, #versions())
			end)

			it("prints one line for a newer version, once per session", function()
				ns.version = "v1.4.0"
				start()
				ns.Net:OnCommReceived("SoulDex", "V\t1\tv1.4.0", "GUILD", "Bob")
				ns.Net:OnCommReceived("SoulDex", "V\t1\tv1.3.9", "GUILD", "Bob")
				ns.Net:OnCommReceived("SoulDex", "V\t1\tv9.9.9", "WHISPER", "Zed")
				ns.Net:OnCommReceived("SoulDex", "V\t1\tnonsense", "GUILD", "Bob")
				assert.equal(0, #printed)
				ns.Net:OnCommReceived("SoulDex", "V\t1\tv1.5.0", "GUILD", "Bob")
				assert.equal("A newer SoulDex is out: v1.5.0. You have v1.4.0.", printed[#printed])
				ns.Net:OnCommReceived("SoulDex", "V\t1\tv1.6.0", "RAID", "Cid")
				ns.Net:OnCommReceived("SoulDex", "V\t1\tv1.5.0", "GUILD", "Bob")
				assert.equal(1, #printed)
			end)

			it("takes a whispered version from an added friend", function()
				ns.version = "v1.4.0"
				start()
				ns.Net.addFriend("Ann")
				local lines = #printed
				ns.Net:OnCommReceived("SoulDex", "V\t1\tv1.5.0", "WHISPER", "Ann")
				assert.equal(lines + 1, #printed)
			end)

			it("a dev build is never told", function()
				ns.version = "dev"
				start()
				ns.Net:OnCommReceived("SoulDex", "V\t1\tv1.5.0", "GUILD", "Bob")
				assert.equal(0, #printed)
			end)
		end)

		it("opens a dex it asked for and compares it with yours", function()
			start()
			local friendDb = { mobs = {}, places = {}, players = {}, raids = {} }
			local friend = ns.Dex.new(friendDb)
			friend:recordMob({ name = "Wolf" }, { time = 5, zone = "Durotar", group = "Kalimdor" })
			local payload = ns.Comm.encodeDex(friendDb)

			ns.Net:OnCommReceived("SoulDex", payload, "WHISPER", "Bob")
			assert.equal(0, #shown)

			ns.Net.browse("Bob")
			assert.equal(ns.Comm.encodeRequest("R"), sent[#sent].text)
			ns.Net:OnCommReceived("SoulDex", payload, "WHISPER", "Bob")
			assert.equal(1, #shown)
			assert.equal("Bob", shown[1].owner)
			assert.is_truthy(shown[1].dex.db.mobs.Wolf)
			assert.equal(ns.dex, ns.UI.compare)
			assert.equal("Me", ns.UI.tab)
		end)

		describe("saved copies", function()
			local function friendDex()
				local friendDb = { mobs = {}, places = {}, players = {}, raids = {} }
				ns.Dex.new(friendDb):recordMob({ name = "Wolf" }, { time = 5, zone = "Durotar", group = "Kalimdor" })
				return ns.Comm.encodeDex(friendDb)
			end

			it("keeps the dex it asked for", function()
				local db = start()
				ns.Net.addFriend("Bob")
				ns.Net.browse("Bob")
				local payload = friendDex()
				ns.Net:OnCommReceived("SoulDex", payload, "WHISPER", "Bob")
				assert.equal(payload, db.friends.Bob.dex)
				assert.equal(wall, db.friends.Bob.dexAt)
				assert.is_nil(shown[1].savedAt)
			end)

			it("remembers the numbers the dex came with", function()
				local db = start()
				ns.Net.addFriend("Bob")
				ns.Net:OnCommReceived("SoulDex", summary(9), "WHISPER", "Bob")
				ns.Net.browse("Bob")
				ns.Net:OnCommReceived("SoulDex", friendDex(), "WHISPER", "Bob")
				assert.equal(9, db.friends.Bob.dexSummary.score)
			end)

			it("doesn't ask someone online again while their saved copy is current", function()
				local db = start()
				local sum = { score = 9, mobs = 3, players = 1, raids = 0 }
				db.friends.Bob = { added = true, seen = wall, summary = sum, dex = friendDex(), dexAt = 5, dexSummary = sum }
				local count = #sent
				ns.Net.browse("Bob")
				assert.equal(count, #sent)
				assert.equal(1, #shown)
				assert.is_nil(shown[1].savedAt)
				assert.equal(0, #timers)
				db.friends.Bob.summary = { score = 11, mobs = 4, players = 1, raids = 0 }
				ns.Net.browse("Bob")
				assert.equal(5, shown[2].savedAt)
				assert.equal(ns.Comm.encodeRequest("R"), sent[#sent].text)
			end)

			it("opens the saved copy of someone offline without asking them", function()
				local db = start()
				db.friends.Bob = { added = true, seen = wall - 3600, dex = friendDex(), dexAt = 5 }
				local count = #sent
				ns.Net.browse("Bob")
				assert.equal(count, #sent)
				assert.equal(1, #shown)
				assert.equal("Bob", shown[1].owner)
				assert.equal(5, shown[1].savedAt)
				assert.is_truthy(shown[1].dex.db.mobs.Wolf)
				assert.equal(ns.dex, ns.UI.compare)
				assert.equal("Me", ns.UI.tab)
				assert.equal(0, #timers)
			end)

			it("opens the saved copy of someone online and quietly asks for a fresh one", function()
				local db = start()
				db.friends.Bob = { added = true, seen = wall, dex = friendDex(), dexAt = 5 }
				ns.Net.browse("Bob")
				assert.equal(5, shown[1].savedAt)
				assert.equal(ns.Comm.encodeRequest("R"), sent[#sent].text)
				local lines = #printed
				clock = 161
				timers[1].fn()
				assert.equal(ns.Comm.encodeRequest("R"), sent[#sent].text)
				assert.equal(lines, #printed)
				local fresh = ns.Comm.encodeDex({ mobs = {}, places = {}, players = {}, raids = {} })
				wall = wall + 50
				ns.Net:OnCommReceived("SoulDex", fresh, "WHISPER", "Bob")
				assert.equal(2, #shown)
				assert.is_nil(shown[2].savedAt)
				assert.equal(fresh, db.friends.Bob.dex)
				assert.equal(wall, db.friends.Bob.dexAt)
				assert.equal(lines, #printed)
			end)

			it("says nothing when the quiet ask gets no answer", function()
				local db = start()
				db.friends.Bob = { added = true, seen = wall, dex = friendDex(), dexAt = 5 }
				ns.Net.browse("Bob")
				local lines = #printed
				clock = 161
				timers[1].fn()
				clock = 191
				timers[2].fn()
				assert.equal(lines, #printed)
			end)

			it("a fresh copy doesn't pull you away from what you went to", function()
				local db = start()
				db.friends.Bob = { added = true, seen = wall, dex = friendDex(), dexAt = 5 }
				ns.Net.browse("Bob")
				ns.UI.viewing = nil
				local fresh = ns.Comm.encodeDex({ mobs = {}, places = {}, players = {}, raids = {} })
				local lines = #printed
				ns.Net:OnCommReceived("SoulDex", fresh, "WHISPER", "Bob")
				assert.equal(1, #shown)
				assert.equal(fresh, db.friends.Bob.dex)
				assert.equal(lines, #printed)
			end)

			it("a fresh copy arriving with the window closed is only saved", function()
				local db = start()
				db.friends.Bob = { added = true, seen = wall, dex = friendDex(), dexAt = 5 }
				ns.Net.browse("Bob")
				windowShown = false
				local fresh = ns.Comm.encodeDex({ mobs = {}, places = {}, players = {}, raids = {} })
				local lines = #printed
				ns.Net:OnCommReceived("SoulDex", fresh, "WHISPER", "Bob")
				assert.equal(1, #shown)
				assert.equal(fresh, db.friends.Bob.dex)
				assert.equal(lines, #printed)
			end)

			it("drops a saved copy it can't read and asks as before", function()
				local db = start()
				db.friends.Bob = { added = true, seen = wall - 3600, dex = "D\t1\nGARBAGE", dexAt = 5 }
				ns.Net.browse("Bob")
				assert.equal(0, #shown)
				assert.is_nil(db.friends.Bob.dex)
				assert.is_nil(db.friends.Bob.dexAt)
				assert.equal(ns.Comm.encodeRequest("R"), sent[#sent].text)
			end)
		end)

		it("says so when a dex can't be read", function()
			start()
			ns.Net.browse("Bob")
			ns.Net:OnCommReceived("SoulDex", "D\t1\nGARBAGE", "WHISPER", "Bob")
			assert.equal(0, #shown)
			assert.equal("Couldn't read Bob's dex.", printed[#printed])
		end)

		it("throttles summary broadcasts and queues the next one", function()
			start()
			ns.onCatch[1]()
			local count = #sent
			ns.onCatch[1]()
			ns.onCatch[1]()
			assert.equal(count, #sent)
			assert.equal(1, #timers)
			timers[1].fn()
			assert.equal(count + 1, #sent)
		end)

		it("hides 'no player named' lines for names it just whispered", function()
			start()
			ns.Net.addFriend("Ann")
			assert.is_true(filter(nil, "CHAT_MSG_SYSTEM", "No player named 'Ann' is currently playing."))
			assert.is_false(filter(nil, "CHAT_MSG_SYSTEM", "No player named 'Zed' is currently playing."))
			clock = clock + 60
			assert.is_false(filter(nil, "CHAT_MSG_SYSTEM", "No player named 'Ann' is currently playing."))
		end)

		it("keeps hiding them while a long dex is still going out to someone who logged off", function()
			start()
			finishSends = false
			ns.Net:OnCommReceived("SoulDex", ns.Comm.encodeRequest("R"), "WHISPER", "Bob")
			local dex = sent[#sent]
			local line = "No player named 'Bob' is currently playing."
			clock = clock + 120
			assert.is_false(filter(nil, "CHAT_MSG_SYSTEM", line))
			dex.progress(500)
			assert.is_true(filter(nil, "CHAT_MSG_SYSTEM", line))
			clock = clock + 90
			dex.progress(1000)
			clock = clock + 2
			assert.is_true(filter(nil, "CHAT_MSG_SYSTEM", line))
		end)

		it("leaves a system line it can't read alone", function()
			local secret = setmetatable({}, { __index = function() error("touched a secret value") end })
			_G.issecretvalue = function(v) return rawequal(v, secret) end
			start()
			ns.Net.addFriend("Ann")
			assert.is_false(filter(nil, "CHAT_MSG_SYSTEM", secret))
			assert.is_false(filter(nil, "CHAT_MSG_SYSTEM", nil))
			assert.is_false(filter(nil, "CHAT_MSG_SYSTEM", ""))
		end)

		it("forgets people it never added and hasn't seen for 30 days when it loads", function()
			local db = { settings = ns.Settings.normalise(nil), friends = {
				Old = { added = false, seen = wall - 31 * 86400 },
				New = { added = false, seen = wall - 86400 },
				Pal = { added = true, seen = wall - 99 * 86400 },
			} }
			ns.db = db
			ns.dex = ns.Dex.new(db)
			for _, fn in ipairs(ns.onLoaded) do
				fn(db)
			end
			assert.is_nil(db.friends.Old)
			assert.is_not_nil(db.friends.New)
			assert.is_not_nil(db.friends.Pal)
		end)

		it("disables itself with one note without AceComm", function()
			_G.LibStub = nil
			local db = start()
			assert.equal(1, #printed)
			assert.same({}, registered)
			assert.same({}, db.friends)
			ns.Net.addFriend("Ann")
			assert.is_true(db.friends.Ann.added)
			assert.equal(0, #sent)
		end)
	end)
end)
