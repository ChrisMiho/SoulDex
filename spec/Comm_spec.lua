describe("Comm", function()
	local ns, Comm

	local function fakeDb()
		return {
			mobs = {
				Wolf = {
					name = "Wolf", classification = "normal", creatureType = "Beast", family = "Wolf",
					minLevel = 3, maxLevel = 8, points = 1, first = 5, last = 9,
					places = { ["Elwynn Forest"] = { count = 4, x = 1, y = 2 }, ["Westfall"] = { count = 2 } },
				},
				Hogger = {
					name = "Hogger", classification = "rare", creatureType = "Humanoid",
					minLevel = 11, maxLevel = 11, points = 10,
					places = { ["Elwynn Forest"] = { count = 1 } },
				},
			},
			places = {
				["Elwynn Forest"] = { group = "Eastern Kingdoms" },
				["Westfall"] = { group = "Eastern Kingdoms" },
			},
			players = {
				["Bob-Forever"] = {
					name = "Bob", realm = "Forever", class = "MAGE", race = "Human", count = 2, points = 3, places = {},
				},
			},
			raids = {
				[12118] = { name = "Lucifron", instanceID = 409, count = 1, points = 10, known = true },
				[99999] = { name = "Mystery", instanceID = 409, count = 2, points = 1, known = false },
			},
		}
	end

	before_each(function()
		ns = { RaidData = {} }
		LoadAddonFile("src/Raids.lua", ns)
		LoadAddonFile("src/Points.lua", ns)
		LoadAddonFile("src/Dex.lua", ns)
		LoadAddonFile("src/Version.lua", ns)
		LoadAddonFile("src/Comm.lua", ns)
		Comm = ns.Comm
	end)

	it("leaves out entries the decoder would refuse, so the rest stays readable", function()
		local db = fakeDb()
		db.mobs[""] = { points = 1, places = {} }
		db.mobs.Pipe = { name = "|", points = 1, places = {} }
		db.mobs.Broken = false
		db.players[""] = { name = "Nobody", count = 1, points = 1 }
		db.players["Zed-Forever"] = { name = "", count = 1, points = 1 }
		db.raids[7] = { instanceID = 409, count = 1, points = 1 }
		db.raids.junk = { name = "Junk", instanceID = 409, count = 1, points = 1 }
		local back = Comm.decodeDex(Comm.encodeDex(db))
		assert.is_not_nil(back)
		assert.is_not_nil(back.mobs.Wolf)
		assert.is_not_nil(back.mobs.Hogger)
		assert.is_nil(back.mobs.Pipe)
		assert.is_not_nil(back.players["Bob-Forever"])
		assert.is_nil(back.players["Zed-Forever"])
		assert.is_not_nil(back.raids[12118])
		assert.is_nil(back.raids[7])
		assert.is_nil(back.raids[0])
	end)

	it("keeps two kinds of one name as two souls", function()
		local db = fakeDb()
		db.mobs["Wolf#elite"] = { name = "Wolf", classification = "elite", points = 5,
			places = { Westfall = { count = 2 } } }
		local back = Comm.decodeDex(Comm.encodeDex(db))
		local kinds = {}
		for _, entry in pairs(back.mobs) do
			if entry.name == "Wolf" then
				kinds[entry.classification or "?"] = entry.places.Westfall and entry.places.Westfall.count
			end
		end
		assert.equal(2, kinds.elite)
		assert.is_not_nil(kinds[db.mobs.Wolf.classification or "?"])
	end)

	it("never writes a number the decoder would refuse", function()
		local db = fakeDb()
		db.mobs.Wolf.minLevel = -1
		db.mobs.Wolf.places["Westfall"].count = -3
		db.mobs.Hogger.points = 5e12
		db.players["Bob-Forever"].count = 0 / 0
		db.raids[12118].instanceID = -409
		local str = Comm.encodeDex(db)
		assert.is_nil(str:find("\t-", 1, true))
		local back = Comm.decodeDex(str)
		assert.is_not_nil(back)
		assert.is_nil(back.mobs.Wolf.minLevel)
		assert.equal(0, back.mobs.Wolf.places["Westfall"].count)
		assert.equal(999999999, back.mobs.Hogger.points)
		assert.equal(0, back.players["Bob-Forever"].count)
		assert.equal(0, back.raids[12118].instanceID)
		assert.equal("S\t1\t0\t0\t0\t0", Comm.encodeSummary({ score = -5, mobs = 0, players = 0, raids = 0 }))
	end)

	it("announces a coming dex with its size", function()
		assert.equal("W\t1\t48000", Comm.encodeComing(48000))
		assert.same({ "W", 48000 }, { Comm.decode("W\t1\t48000") })
		assert.same({ "W", 0 }, { Comm.decode("W\t1\t0") })
		assert.is_nil(Comm.encodeComing(-1))
		assert.is_nil(Comm.encodeComing(Comm.MAX_DEX_BYTES + 1))
		assert.is_nil(Comm.encodeComing("big"))
		for _, junk in ipairs({ "W", "W\t1", "W\t2\t10", "W\t1\t-1", "W\t1\t1.5", "W\t1\tx", "W\t1\t10\t1",
			"W\t1\t" .. (Comm.MAX_DEX_BYTES + 1), "Wx\t1\t10" }) do
			assert.is_nil(Comm.decode(junk), junk)
		end
	end)

	it("tells its version, but only a real one", function()
		assert.equal("V\t1\tv1.4.0", Comm.encodeVersion("v1.4.0"))
		assert.equal("V\t1\tv1.4.0-beta.1", Comm.encodeVersion("v1.4.0-beta.1"))
		assert.is_nil(Comm.encodeVersion("dev"))
		assert.is_nil(Comm.encodeVersion(nil))
		assert.same({ "V", "v1.4.0" }, { Comm.decode("V\t1\tv1.4.0") })
		assert.same({ "V", "1.5.2" }, { Comm.decode("V\t1\t1.5.2") })
		for _, junk in ipairs({ "V", "V\t1", "V\t2\tv1.4.0", "V\t1\tdev", "V\t1\t", "V\t1\tv1.4.0\tx",
			"V\t1\tv1.4.0|cffff0000", "V\t1\t" .. string.rep("9", 40) }) do
			assert.is_nil(Comm.decode(junk), junk)
		end
	end)

	it("has the prefix and version", function()
		assert.equal("SoulDex", Comm.PREFIX)
		assert.equal(1, Comm.VERSION)
	end)

	it("round-trips a summary", function()
		local s = { score = 120, mobs = 30, players = 4, raids = 2 }
		local str = Comm.encodeSummary(s)
		assert.equal("S\t1\t120\t30\t4\t2", str)
		assert.same(s, Comm.decodeSummary(str))
		local t, payload = Comm.decode(str)
		assert.equal("S", t)
		assert.same(s, payload)
	end)

	it("rejects unknown versions", function()
		assert.is_nil(Comm.decodeSummary("S\t2\t1\t1\t1\t1"))
		assert.is_nil(Comm.decode("S\t2\t1\t1\t1\t1"))
		assert.is_nil(Comm.decodeDex("D\t2\nX\t1\t2\tn\t1\t1\t1"))
		assert.is_nil(Comm.decode("Q\t2"))
	end)

	it("rejects malformed summaries", function()
		assert.is_nil(Comm.decodeSummary("S\t1\t5\t5"))
		assert.is_nil(Comm.decodeSummary("S\t1\ta\t5\t5\t5"))
		assert.is_nil(Comm.decodeSummary("S\t1\t1.5\t5\t5\t5"))
		assert.is_nil(Comm.decodeSummary("S\t1\t-500\t5\t5\t5"))
		assert.is_nil(Comm.decodeSummary("S\t1\t1234567890\t5\t5\t5"))
		assert.equal(999999999, Comm.decodeSummary("S\t1\t999999999\t5\t5\t5").score)
		assert.is_nil(Comm.decodeDex("D\t1\nX\t1\t2\tn\t-1\t1\t1"))
		assert.is_nil(Comm.decodeSummary(nil))
		assert.is_nil(Comm.decodeSummary(42))
	end)

	it("rejects garbage without raising", function()
		assert.is_nil(Comm.decode("hello"))
		assert.is_nil(Comm.decode(""))
		assert.is_nil(Comm.decode(nil))
		assert.is_nil(Comm.decodeDex("hello"))
		assert.is_nil(Comm.decodeDex(nil))
	end)

	it("encodes and decodes requests", function()
		for _, kind in ipairs({ "Q", "R" }) do
			local t, payload = Comm.decode(Comm.encodeRequest(kind))
			assert.equal(kind, t)
			assert.is_true(payload)
		end
		assert.is_nil(Comm.encodeRequest("Z"))
	end)

	it("round-trips a dex", function()
		local db = fakeDb()
		local str = Comm.encodeDex(db)
		assert.equal("D\t1", str:match("^[^\n]*"))
		local t, decoded = Comm.decode(str)
		assert.equal("D", t)
		assert.same(decoded, Comm.decodeDex(str))
		local a, b = ns.Dex.new(db), ns.Dex.new(decoded)
		assert.equal(4, a:uniqueMobs())
		assert.equal(a:uniqueMobs(), b:uniqueMobs())
		assert.equal(a:uniquePlayers(), b:uniquePlayers())
		assert.equal(a:score(), b:score())
	end)

	it("carries names with letters like \195\134, \195\171 and \195\159 unchanged", function()
		local dex = ns.Dex.new({ mobs = {}, places = {}, players = {}, raids = {} })
		local where = { time = 5, zone = "Dun Morogh", group = "Eastern Kingdoms" }
		dex:recordMob({ name = "\195\134thelwulf the Gr\195\171y" }, where)
		dex:recordPlayer({ name = "Ka\195\166l \195\134ris", class = "ROGUE", race = "Human" }, where)
		local _, decoded = Comm.decode(Comm.encodeDex(dex.db))
		assert.is_table(decoded)
		assert.is_truthy(decoded.mobs["\195\134thelwulf the Gr\195\171y"])
		local found
		for _, p in pairs(decoded.players) do
			found = found or p.name
		end
		assert.equal("Ka\195\166l \195\134ris", found)
	end)

	describe("pieces", function()
		local function joined(pieces)
			local out = {}
			for i, piece in ipairs(pieces) do
				out[i] = piece:sub(2)
			end
			return table.concat(out)
		end

		it("leaves a message that fits one whisper whole", function()
			assert.is_nil(Comm.pieces("S\t1"))
			assert.is_nil(Comm.pieces(string.rep("a", 255)))
		end)

		it("cuts a longer one into marked pieces of at most 255 bytes, as AceComm reads them", function()
			local msg = string.rep("abcdefghij", 60)
			local pieces = Comm.pieces(msg)
			assert.equal(3, #pieces)
			assert.equal("\001", pieces[1]:sub(1, 1))
			assert.equal("\002", pieces[2]:sub(1, 1))
			assert.equal("\003", pieces[3]:sub(1, 1))
			for _, piece in ipairs(pieces) do
				assert.is_true(#piece <= 255)
			end
			assert.equal(255, #pieces[1])
			assert.equal(msg, joined(pieces))
		end)

		it("sends two pieces as a first and a last", function()
			local pieces = Comm.pieces(string.rep("a", 256))
			assert.equal(2, #pieces)
			assert.equal("\001", pieces[1]:sub(1, 1))
			assert.equal("\003", pieces[2]:sub(1, 1))
		end)

		it("never cuts a letter of two or more bytes in half", function()
			for shift = 250, 256 do
				local msg = string.rep("a", shift) .. string.rep("\195\169\226\130\172", 200)
				local pieces = Comm.pieces(msg)
				assert.equal(msg, joined(pieces))
				for _, piece in ipairs(pieces) do
					assert.is_true(#piece <= 255)
					local first = piece:byte(2)
					assert.is_false(first >= 128 and first < 192)
				end
			end
		end)

		it("cuts a run of bytes that isn't text anywhere rather than never", function()
			local msg = "\195" .. string.rep("\169", 600)
			local pieces = Comm.pieces(msg)
			assert.equal(msg, joined(pieces))
			for _, piece in ipairs(pieces) do
				assert.is_true(#piece <= 255 and #piece > 1)
			end
		end)
	end)

	describe("why a message is unreadable", function()
		local function bigDex()
			local dex = ns.Dex.new({ mobs = {}, places = {}, players = {}, raids = {} })
			local where = { time = 5, zone = "Dun Morogh", group = "Eastern Kingdoms" }
			for i = 1, 5 do
				dex:recordMob({ name = "Wolf " .. i }, where)
			end
			return Comm.encodeDex(dex.db)
		end

		it("counts letters that are cut or broken", function()
			assert.equal(0, Comm.brokenLetters("R\195\169my \226\130\172 plain"))
			assert.equal(1, Comm.brokenLetters("R\195my"))
			assert.equal(1, Comm.brokenLetters("R\169my"))
			assert.equal(1, Comm.brokenLetters("end\226\130"))
			assert.equal(2, Comm.brokenLetters("\195\195"))
			assert.equal(0, Comm.brokenLetters(nil))
		end)

		it("says nothing about a readable dex or book", function()
			assert.is_nil(Comm.whyUnreadable(bigDex()))
			assert.is_nil(Comm.whyUnreadable("S\t1\t5\t1\t1\t0"))
		end)

		it("names the first line a dex or book can't read, and whether its letters are broken", function()
			local lines = {}
			for line in (bigDex() .. "\n"):gmatch("(.-)\n") do
				lines[#lines + 1] = line
			end
			lines[3] = lines[3]:sub(1, 8) .. "\195"
			local why = Comm.whyUnreadable(table.concat(lines, "\n"))
			assert.equal(3, why.line)
			assert.equal(#lines, why.lines)
			assert.equal("M", why.record)
			assert.equal(1, why.broken)

			why = Comm.whyUnreadable("D\t9")
			assert.equal(1, why.line)
			assert.equal(0, why.broken)

			why = Comm.whyUnreadable("B\t1\nnot a row")
			assert.equal(2, why.line)
			assert.equal(1, why.fields)
		end)
	end)

	it("rebuilds the shapes the readers use", function()
		local d = Comm.decodeDex(Comm.encodeDex(fakeDb()))
		assert.equal(4, d.mobs.Wolf.places["Elwynn Forest"].count)
		assert.equal(2, d.mobs.Wolf.places["Westfall"].count)
		assert.equal(3, d.mobs.Wolf.minLevel)
		assert.equal(8, d.mobs.Wolf.maxLevel)
		assert.equal("Wolf", d.mobs.Wolf.family)
		assert.is_nil(d.mobs.Hogger.family)
		assert.equal("Eastern Kingdoms", d.places["Elwynn Forest"].group)
		assert.equal("MAGE", d.players["Bob-Forever"].class)
		assert.equal(2, d.players["Bob-Forever"].count)
		assert.is_true(d.raids[12118].known)
		assert.is_false(d.raids[99999].known)
		assert.equal(409, d.raids[12118].instanceID)
		assert.is_nil(d.mobs.Wolf.first)
	end)

	it("sends each soul's full worth, and the copy is scored at face value", function()
		local db = { mobs = {}, places = {}, players = {}, raids = {} }
		db.mobs.Wolf = { name = "Wolf", classification = "normal", points = 1, places = { Z = { count = 25 } } }
		db.players["Bob-R"] = { name = "Bob", count = 3, points = 10, bonus = 2 }
		db.raids[12118] = { name = "Lucifron", instanceID = 409, count = 3, points = 25, known = true }
		local mine = ns.Dex.new(db)
		local d = Comm.decodeDex(Comm.encodeDex(db))
		assert.is_true(d.flat)
		assert.equal(14, d.mobs.Wolf.points)
		assert.equal(12, d.players["Bob-R"].points)
		assert.equal(75, d.raids[12118].points)
		assert.equal(mine:score(), ns.Dex.new(d):score())
	end)

	it("handles an empty dex", function()
		local d = Comm.decodeDex(Comm.encodeDex({}))
		assert.same({ mobs = {}, places = {}, players = {}, raids = {}, flat = true }, d)
	end)

	it("cleans tabs, newlines and pipes from names", function()
		local db = fakeDb()
		db.mobs["Bad\tWolf"] =
			{ name = "Bad\tWo\nlf|x", classification = "normal", points = 1, places = { Z = { count = 1 } } }
		local d = Comm.decodeDex(Comm.encodeDex(db))
		assert.is_not_nil(d.mobs["BadWolfx"])
		assert.is_nil(d.mobs["Bad\tWolf"])
	end)

	it("rejects empty names in any record", function()
		assert.is_nil(Comm.decodeDex("D\t1\nX\t999\t409\t\t1\t1\t0"))
		assert.is_nil(Comm.decodeDex("D\t1\nP\tBob-R\t\tMAGE\tHuman\t1\t3"))
		assert.is_nil(Comm.decodeDex("D\t1\nM\t\tnormal\tBeast\tWolf\t1\t2\t1\tZ\tG\t1"))
		assert.is_nil(Comm.decodeDex("D\t1\nX\t999\t409\t|\t1\t1\t0"))
		local kind, db = Comm.decode("D\t1\nX\t998\t409\tZed\t1\t1\t0")
		assert.equal("D", kind)
		assert.equal("Zed", db.raids[998].name)
	end)

	it("cleans pipes from every decoded text field", function()
		local d = Comm.decodeDex(
			"D\t1\nM\tWo|cffff0000lf\tnor|mal\tBe|ast\tWo|lf\t1\t2\t1\tEl|wynn\tEast|ern\t3"
			.. "\nP\tBob|-R\tB|ob\tMA|GE\tHu|man\t1\t3"
			.. "\nX\t5\t409\tLuci|fron\t1\t1\t1")
		local m = d.mobs["Wocffff0000lf"]
		assert.equal("normal", m.classification)
		assert.equal("Beast", m.creatureType)
		assert.equal("Wolf", m.family)
		assert.equal(3, m.places["Elwynn"].count)
		assert.equal("Eastern", d.places["Elwynn"].group)
		assert.equal("Bob", d.players["Bob-R"].name)
		assert.equal("MAGE", d.players["Bob-R"].class)
		assert.equal("Human", d.players["Bob-R"].race)
		assert.equal("Lucifron", d.raids[5].name)
	end)

	it("rejects truncated payloads", function()
		local str = Comm.encodeDex(fakeDb())
		local cut = str:sub(1, math.floor(#str / 2))
		local ok, res = pcall(Comm.decodeDex, cut)
		assert.is_true(ok)
		assert.is_nil(res)
		assert.is_nil(Comm.decodeDex("D\t1\nM\tWolf\tnormal"))
		assert.is_nil(Comm.decodeDex("D\t1\nQ\tnonsense"))
		assert.is_nil(Comm.decodeDex("D\t1\nX\t1\t2\tn\tx\t1\t1"))
	end)
	describe("the Black Book", function()
		local T = 1800000000

		it("sends times as seconds since a fixed epoch, so they fit the number rule", function()
			assert.is_true(T > 999999999)
			local wire = Comm.encodeClaim({
				id = 7, poster = "Bob", target = "Stabby", posted = T, claimedBy = "Fel", claimedAt = T + 60,
			})
			assert.equal("C\t1\t7\tBob\tStabby\t" .. (T - Comm.EPOCH) .. "\tFel\t" .. (T + 60 - Comm.EPOCH), wire)
			for field in wire:gmatch("%d+") do
				assert.is_true(#field <= 9)
			end
			local kind, claim = Comm.decode(wire)
			assert.equal("C", kind)
			assert.same({ id = 7, poster = "Bob", target = "Stabby", posted = T, claimedBy = "Fel", claimedAt = T + 60 },
				claim)
		end)

		it("round-trips a book of open and claimed bounties", function()
			local rows = {
				{ id = 5, target = "Stabby", posted = T, reason = "camped the boat" },
				{ id = 6, target = "Forgot Shards", posted = T + 1, claimedBy = "Fel", claimedAt = T + 90 },
			}
			local wire = Comm.encodeBook(rows)
			assert.equal("B\t1\n5\tStabby\t" .. (T - Comm.EPOCH) .. "\tcamped the boat\t\t0\t\t0\t\t\t0\t0\t0\n"
					.. "6\tForgot Shards\t" .. (T + 1 - Comm.EPOCH) .. "\t\tFel\t" .. (T + 90 - Comm.EPOCH)
					.. "\t\t0\t\t\t0\t0\t0", wire)
			local kind, book = Comm.decode(wire)
			assert.equal("B", kind)
			assert.same(rows, book)
		end)

		it("round-trips a row with details", function()
			local row = {
				id = 5, target = "Stabby", posted = T, reason = "camper", class = "ROGUE", level = 38,
				race = "Night Elf", guild = "Bad", auto = true, kills = 3, last = T - 60,
			}
			assert.same({ row }, Comm.decodeBook(Comm.encodeBook({ row })))
		end)

		it("a full book with the largest value in every field stays under 37,500 bytes", function()
			local book = {}
			LoadAddonFile("src/Friends.lua", book)
			LoadAddonFile("src/BlackBook.lua", book)
			local B = book.BlackBook
			local hand, total = B.MAX_OPEN, B.MAX_OPEN + B.MAX_AUTO
			local rows = {}
			local latest = Comm.EPOCH + 999999000
			for i = 1, total do
				rows[i] = {
					id = 999999000 + i, target = string.rep("a", B.NAME_MAX - 2) .. string.char(96 + math.floor((i - 1) / 26) + 1)
						.. string.char(96 + (i - 1) % 26 + 1),
					posted = latest + i, class = "DEATHKNIGHT", level = 255, race = "Night Elf",
					guild = string.rep("g", B.NAME_MAX), kills = 999999999, last = latest + i, auto = i > hand or nil,
					reason = i <= hand and string.rep("r", B.REASON_MAX) or nil,
				}
			end
			local wire = Comm.encodeBook(rows)
			assert.equal(total, #Comm.decodeBook(wire))
			assert.is_true(#wire < 37500, #wire .. " bytes for " .. total .. " rows")
		end)

		it("a row without details decodes with no empty fields", function()
			local rows = Comm.decodeBook(Comm.encodeBook({ { id = 5, target = "Stabby", posted = T } }))
			assert.same({ id = 5, target = "Stabby", posted = T }, rows[1])
		end)

		it("still reads a 6-field line", function()
			assert.equal("Stabby", Comm.decodeBook("B\t1\n5\tStabby\t" .. (T - Comm.EPOCH) .. "\t\t\t0")[1].target)
		end)

		it("refuses a 7-field line", function()
			assert.is_nil(Comm.decodeBook("B\t1\n5\tStabby\t9\t\t\t0\tROGUE"))
		end)

		it("sends damaged numbers as absent and caps kills", function()
			local base = { id = 5, target = "Stabby", posted = T }
			local function with(extra)
				local row = {}
				for k, v in pairs(base) do
					row[k] = v
				end
				for k, v in pairs(extra) do
					row[k] = v
				end
				return Comm.decodeBook(Comm.encodeBook({ row }))[1]
			end
			assert.equal(999999999, with({ kills = 5000000000 }).kills)
			assert.is_nil(with({ kills = 2.5 }).kills)
			assert.is_nil(with({ level = -3 }).level)
			assert.is_nil(with({ level = "x" }).level)
			assert.is_nil(with({ last = 5 }).last)
			assert.is_nil(with({ last = 0 / 0 }).last)
			assert.equal("Stabby", with({ kills = 0 / 0 }).target)
		end)

		it("refuses a detail field that is not a number or flag", function()
			local at = tostring(T - Comm.EPOCH)
			local head = "B\t1\n5\tStabby\t" .. at .. "\t\t\t0\t"
			assert.is_truthy(Comm.decodeBook(head .. "ROGUE\t38\tHuman\tBad\t1\t3\t" .. at))
			assert.is_nil(Comm.decodeBook(head .. "ROGUE\tx\tHuman\tBad\t1\t3\t" .. at))
			assert.is_nil(Comm.decodeBook(head .. "ROGUE\t38\tHuman\tBad\t2\t3\t" .. at))
			assert.is_nil(Comm.decodeBook(head .. "ROGUE\t38\tHuman\tBad\t1\t-3\t" .. at))
			assert.is_nil(Comm.decodeBook(head .. "ROGUE\t38\tHuman\tBad\t1\t3\t-1"))
		end)

		it("an empty book is still a book", function()
			assert.equal("B\t1", Comm.encodeBook({}))
			assert.same({ "B", {} }, { Comm.decode("B\t1") })
		end)

		it("leaves out a row it can't encode instead of sending it damaged", function()
			local wire = Comm.encodeBook({
				{ id = 5, target = "Stabby", posted = T },
				{ id = 0, target = "Gank", posted = T },
				{ id = 6.5, target = "Gank", posted = T },
				{ id = 7, target = "", posted = T },
				{ id = 8, target = "Gank", posted = Comm.EPOCH - 5 },
				{ id = 9, target = "Gank", posted = Comm.EPOCH + 2000000000 },
				{ id = 10, target = "Gank", posted = T, claimedBy = "Fel" },
				{ id = 11, target = "Gank", posted = T, claimedBy = "Fel", claimedAt = 12 },
				{ id = 1000000000, target = "Gank", posted = T },
				"junk",
			})
			assert.same({ { id = 5, target = "Stabby", posted = T } }, select(2, Comm.decode(wire)))
		end)

		it("strips tabs, newlines and pipes from names and reasons on the way out", function()
			local wire = Comm.encodeBook({ { id = 5, target = "Sta\tb|by", posted = T, reason = "a\nb|c" } })
			assert.same({ { id = 5, target = "Stabby", posted = T, reason = "abc" } }, select(2, Comm.decode(wire)))
		end)

		it("never encodes a claim with a missing or damaged field", function()
			local good = { id = 7, poster = "Bob", target = "Stabby", posted = T, claimedBy = "Fel", claimedAt = T + 60 }
			assert.is_truthy(Comm.encodeClaim(good))
			for field, bad in pairs({
				id = -1, poster = "", target = false, posted = 5, claimedBy = "", claimedAt = T * 3,
			}) do
				local claim = {}
				for k, v in pairs(good) do
					claim[k] = v
				end
				claim[field] = bad
				assert.is_nil(Comm.encodeClaim(claim), field)
			end
			assert.is_nil(Comm.encodeClaim(nil))
		end)

		it("rejects malformed books", function()
			local at = tostring(T - Comm.EPOCH)
			for _, bad in ipairs({
				"B",
				"B\t2",
				"B\t1\t",
				"B\t1\n",
				"B\t1\n5\tStabby\t" .. at,
				"B\t1\n5\tStabby\t" .. at .. "\t\t\t0\textra",
				"B\t1\nx\tStabby\t" .. at .. "\t\t\t0",
				"B\t1\n0\tStabby\t" .. at .. "\t\t\t0",
				"B\t1\n5\t\t" .. at .. "\t\t\t0",
				"B\t1\n5\tStabby\t0\t\t\t0",
				"B\t1\n5\tStabby\t-4\t\t\t0",
				"B\t1\n5\tStabby\t1234567890\t\t\t0",
				"B\t1\n5\tStabby\t" .. at .. "\t\tFel\t0",
				"B\t1\n5\tStabby\t" .. at .. "\t\t\t77",
				"B\t1\n5\tStabby\t" .. at .. "\t\t\t",
			}) do
				assert.is_nil(Comm.decode(bad), bad)
			end
		end)

		it("rejects malformed claims", function()
			local at = tostring(T - Comm.EPOCH)
			for _, bad in ipairs({
				"C",
				"C\t1",
				"C\t2\t7\tBob\tStabby\t" .. at .. "\tFel\t" .. at,
				"C\t1\t7\tBob\tStabby\t" .. at .. "\tFel",
				"C\t1\t7\tBob\tStabby\t" .. at .. "\tFel\t" .. at .. "\textra",
				"C\t1\t0\tBob\tStabby\t" .. at .. "\tFel\t" .. at,
				"C\t1\t7\t\tStabby\t" .. at .. "\tFel\t" .. at,
				"C\t1\t7\tBob\t\t" .. at .. "\tFel\t" .. at,
				"C\t1\t7\tBob\tStabby\t0\tFel\t" .. at,
				"C\t1\t7\tBob\tStabby\t" .. at .. "\t\t" .. at,
				"C\t1\t7\tBob\tStabby\t" .. at .. "\tFel\t0",
				"C\t1\t7\tBob\tStabby\t" .. at .. "\tFel\t1e5",
				"C\t1\t7\tBob\tStabby\t" .. at .. "\tFel\t" .. at .. "\nmore",
			}) do
				assert.is_nil(Comm.decode(bad), bad)
			end
		end)
	end)

	describe("single rows and the fingerprint", function()
		local T = 1800000000
		local row = {
			id = 5, target = "Stabby", posted = T, reason = "camper", class = "ROGUE", level = 38,
			race = "Night Elf", guild = "Bad", auto = true, kills = 3, last = T - 60,
		}

		it("round-trips one row as U", function()
			local wire = Comm.encodeRow(row)
			assert.equal("U\t1\t" .. Comm.bookLine(row), wire)
			local kind, got = Comm.decode(wire)
			assert.equal("U", kind)
			assert.same(row, got)
			assert.same({ id = 6, target = "Gank", posted = T }, select(2, Comm.decode(Comm.encodeRow({
				id = 6, target = "Gank", posted = T,
			}))))
		end)

		it("encodes no U for a row it can't encode, and reads no damaged U", function()
			assert.is_nil(Comm.encodeRow({ id = 0, target = "Gank", posted = T }))
			assert.is_nil(Comm.encodeRow(nil))
			local at = tostring(T - Comm.EPOCH)
			for _, bad in ipairs({
				"U",
				"U\t1",
				"U\t2\t5\tStabby\t" .. at .. "\t\t\t0\t\t0\t\t\t0\t0\t0",
				"U\t1\t5\tStabby\t" .. at .. "\t\t\t0",
				"U\t1\t5\tStabby\t" .. at .. "\t\t\t0\t\t0\t\t\t0\t0\t0\textra",
				"U\t1\tx\tStabby\t" .. at .. "\t\t\t0\t\t0\t\t\t0\t0\t0",
				"U\t1\t5\tStabby\t" .. at .. "\t\t\t0\t\t0\t\t\t2\t0\t0",
				"U\t1\t5\tStabby\t" .. at .. "\t\t\t0\t\t0\t\t\t0\t0\t0\nmore",
			}) do
				assert.is_nil(Comm.decode(bad), bad)
			end
		end)

		it("round-trips a gone id as X", function()
			assert.equal("X\t1\t5", Comm.encodeGone(5))
			assert.same({ "X", 5 }, { Comm.decode("X\t1\t5") })
			assert.is_nil(Comm.encodeGone(0))
			assert.is_nil(Comm.encodeGone(2.5))
			for _, bad in ipairs({ "X", "X\t1", "X\t1\t0", "X\t1\tx", "X\t1\t5\t6", "X\t2\t5" }) do
				assert.is_nil(Comm.decode(bad), bad)
			end
		end)

		it("round-trips a fingerprint as H, a count of 0 too", function()
			assert.equal("H\t1\t3\t12345", Comm.encodeHash(3, 12345))
			assert.same({ "H", { count = 3, sum = 12345 } }, { Comm.decode(Comm.encodeHash(3, 12345)) })
			assert.same({ "H", { count = 0, sum = 0 } }, { Comm.decode(Comm.encodeHash(0, 0)) })
			for _, bad in ipairs({ "H", "H\t1\t3", "H\t1\t3\tx", "H\t1\t-3\t5", "H\t1\t3\t5\t6", "H\t2\t3\t5" }) do
				assert.is_nil(Comm.decode(bad), bad)
			end
		end)

		it("round-trips the ask as A", function()
			assert.equal("A\t1", Comm.encodeRequest("A"))
			local kind, payload = Comm.decode("A\t1")
			assert.equal("A", kind)
			assert.is_true(payload)
			assert.is_nil(Comm.decode("A\t2"))
			assert.is_nil(Comm.decode("A\t1\tx"))
		end)

		it("fingerprints the same rows the same in any order", function()
			local a = { id = 5, target = "Stabby", posted = T }
			local b = { id = 6, target = "Gank", posted = T + 1, reason = "camper" }
			local count, sum = Comm.bookHash({ a, b })
			assert.equal(2, count)
			assert.is_true(sum > 0 and sum < 999999937)
			assert.same({ count, sum }, { Comm.bookHash({ b, a }) })
			assert.same({ 0, 0 }, { Comm.bookHash({}) })
		end)

		it("a different reason gives a different fingerprint", function()
			local _, one = Comm.bookHash({ { id = 5, target = "Stabby", posted = T, reason = "camper" } })
			local _, two = Comm.bookHash({ { id = 5, target = "Stabby", posted = T, reason = "campers" } })
			assert.are_not.equal(one, two)
		end)

		it("leaves claimed and unencodable rows out of the fingerprint", function()
			local open = { id = 5, target = "Stabby", posted = T }
			local alone = { Comm.bookHash({ open }) }
			assert.same(alone, { Comm.bookHash({
				open,
				{ id = 6, target = "Gank", posted = T, claimedBy = "Fel", claimedAt = T + 5 },
				{ id = 0, target = "Gank", posted = T },
			}) })
		end)
	end)
end)
