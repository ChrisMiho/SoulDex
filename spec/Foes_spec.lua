describe("Foes", function()
	local ns, Foes

	before_each(function()
		ns = LoadAddonFile("src/Foes.lua", {})
		Foes = ns.Foes
	end)

	describe("saved text and numbers", function()
		it("keeps plain short text and drops the rest", function()
			assert.equal("Officer", Foes.text("  Officer "))
			assert.equal("Knight Captain", Foes.text("Knight  Cap|tain"))
			assert.is_nil(Foes.text(""))
			assert.is_nil(Foes.text(12))
			assert.is_nil(Foes.text(string.rep("a", 49)))
		end)

		it("takes whole numbers from 1 up", function()
			assert.equal(5, Foes.whole(5))
			assert.is_nil(Foes.whole(0))
			assert.is_nil(Foes.whole(2.5))
			assert.is_nil(Foes.whole("5"))
			assert.is_nil(Foes.whole(15, 14))
		end)

		it("knows the two sexes and nothing else", function()
			assert.equal(2, Foes.sex(2))
			assert.equal(3, Foes.sex(3))
			assert.is_nil(Foes.sex(1))
			assert.is_nil(Foes.sex("3"))
		end)
	end)

	describe("rank titles", function()
		it("builds the game's title key from honour level and faction", function()
			assert.equal("PVP_RANK_5_1", (Foes.rankKeys(1, "Alliance", 2)))
			assert.equal("PVP_RANK_18_0", (Foes.rankKeys(14, "Horde")))
			local key, female = Foes.rankKeys(3, "Horde", 3)
			assert.equal("PVP_RANK_7_0", key)
			assert.equal("PVP_RANK_7_0_FEMALE", female)
		end)

		it("gives no key without a level in range and a known faction", function()
			assert.is_nil(Foes.rankKeys(0, "Horde"))
			assert.is_nil(Foes.rankKeys(15, "Horde"))
			assert.is_nil(Foes.rankKeys(2.5, "Horde"))
			assert.is_nil(Foes.rankKeys(3, "Neutral"))
			assert.is_nil(Foes.rankKeys(3, nil))
		end)
	end)

	describe("the PvP title", function()
		it("is what the PvP name adds to the name", function()
			assert.equal("Sergeant", Foes.title("Sergeant Stab Knives", "Stab Knives", "Stab"))
			assert.equal("the Insane", Foes.title("Stab Knives the Insane", "Stab Knives", "Stab"))
			assert.equal("Jenkins", Foes.title("Stab Knives, Jenkins", "Stab Knives", "Stab"))
			assert.equal("Scout", Foes.title("Scout Stab", "Stab Knives", "Stab"))
		end)

		it("takes the name only as a whole word at the end or the start", function()
			assert.equal("Sergeant", Foes.title("Sergeant Ser", "Ser", "Ser"))
			assert.equal("the Sergeant", Foes.title("Ser the Sergeant", "Ser", "Ser"))
			assert.is_nil(Foes.title("Sergeant Bob", "Ser", "Ser"))
			assert.is_nil(Foes.title("Stabby the Insane", "Stab", "Stab"))
			assert.is_nil(Foes.title("Scout Restab", "Stab", "Stab"))
			assert.is_nil(Foes.title("Private Stab Knives Jr", "Stab Knives", "Stab"))
		end)

		it("is nothing for the bare name, a stranger's name or junk", function()
			assert.is_nil(Foes.title("Stab Knives", "Stab Knives", "Stab"))
			assert.is_nil(Foes.title("Stab", "Stab Knives", "Stab"))
			assert.is_nil(Foes.title("Sergeant Bob", "Stab Knives", "Stab"))
			assert.is_nil(Foes.title(nil, "Stab Knives", "Stab"))
			assert.is_nil(Foes.title("Sergeant Stab", nil, nil))
			assert.is_nil(Foes.title(string.rep("x", 60) .. " Stab Knives", "Stab Knives", "Stab"))
		end)
	end)

	describe("players SoulDex has read", function()
		it("remembers a player by GUID", function()
			local seen = Foes.newSeen()
			seen:note("Player-1-0001", "Stab Knives", "Forever", "ROGUE")
			assert.same({ name = "Stab Knives", realm = "Forever", class = "ROGUE", seq = 1 }, seen:find("Player-1-0001"))
			assert.is_nil(seen:find("Player-1-0002"))
			assert.is_nil(seen:find(nil))
		end)

		it("keeps the class when a later read lacks it", function()
			local seen = Foes.newSeen()
			seen:note("Player-1-0001", "Stab", "Forever", "ROGUE")
			seen:note("Player-1-0001", "Stab", nil, nil)
			assert.equal("ROGUE", seen:find("Player-1-0001").class)
			assert.equal("Forever", seen:find("Player-1-0001").realm)
		end)

		it("takes players only, with a name", function()
			local seen = Foes.newSeen()
			assert.is_nil(seen:note("Creature-0-1-2-3-4-5", "Boar"))
			assert.is_nil(seen:note("Player-1-0001", ""))
			assert.is_nil(seen:note("Player-1-0001", nil))
			assert.is_nil(seen:note(nil, "Stab"))
			assert.equal(0, seen.n)
		end)

		it("forgets the player read longest ago past its cap", function()
			local seen = Foes.newSeen(2)
			seen:note("Player-1-0001", "A")
			seen:note("Player-1-0002", "B")
			seen:note("Player-1-0001", "A")
			seen:note("Player-1-0003", "C")
			assert.is_nil(seen:find("Player-1-0002"))
			assert.is_not_nil(seen:find("Player-1-0001"))
			assert.is_not_nil(seen:find("Player-1-0003"))
			assert.equal(2, seen.n)
		end)

		it("has one shared list", function()
			assert.is_not_nil(Foes.seen)
			assert.equal(0, Foes.seen.n)
		end)
	end)

	describe("who killed you", function()
		local seen, ME, DIED

		local function blow(extra)
			local row = {
				timestamp = 1800000000, sourceGUID = "Player-1-0001", sourceName = "Stab", sourceFlags = 1352,
				overkill = 12, hideCaster = false,
			}
			for k, v in pairs(extra or {}) do
				if v == false and k ~= "hideCaster" then
					row[k] = nil
				else
					row[k] = v
				end
			end
			return row
		end

		local function decide(recap, prev, died)
			return Foes.decide(recap, seen, prev or {}, died or DIED, ME)
		end

		before_each(function()
			seen = Foes.newSeen()
			seen:note("Player-1-0001", "Stab Knives", "Forever", "ROGUE")
			ME, DIED = "Player-1-ME", 1800000002
		end)

		it("names the player behind the killing blow by GUID, never by the recap's own name", function()
			local killer, reason, detail = decide({ id = 7, rows = { blow() } })
			assert.equal("named", reason)
			assert.same({
				guid = "Player-1-0001", name = "Stab Knives", realm = "Forever", class = "ROGUE", key = "Stab Knives-Forever",
			}, killer)
			assert.equal(7, detail.id)
			assert.equal(1800000000, detail.stamp)
			assert.equal(1, detail.row)
		end)

		it("takes the first row with overkill, else the newest row", function()
			local other = blow({ sourceGUID = "Player-1-0002", overkill = -1 })
			seen:note("Player-1-0002", "Bo", "Forever", "MAGE")
			local killer, _, detail = decide({ id = 7, rows = { other, blow() } })
			assert.equal("Stab Knives", killer.name)
			assert.equal(2, detail.row)
			killer = decide({ id = 7, rows = { other, blow({ overkill = false }) } })
			assert.equal("Bo", killer.name)
		end)

		it("never takes an earlier hit without overkill for the killing blow", function()
			local graze = blow({ sourceGUID = "Player-1-0002", overkill = 0 })
			seen:note("Player-1-0002", "Bo", "Forever", "MAGE")
			local killer, _, detail = decide({ id = 7, rows = { graze, blow() } })
			assert.equal("Stab Knives", killer.name)
			assert.equal(2, detail.row)
			assert.equal(2, Foes.killingRow({ rows = { graze, blow() } }))
			assert.equal(1, Foes.killingRow({ rows = { graze, blow({ overkill = -1 }) } }))
			assert.equal(1, Foes.killingRow({ rows = {} }))
		end)

		it("names nobody when the overkill that picks the killing blow cannot be read", function()
			local secret = blow({ overkill = false, secret = { overkill = true } })
			local killer, reason, detail = decide({ id = 7, rows = { secret, blow() } })
			assert.is_nil(killer)
			assert.equal("row unreadable", reason)
			assert.equal(1, detail.row)
			assert.equal("row unreadable", select(2, decide({ id = 7, rows = { secret } })))
			local graze = blow({ overkill = 0 })
			assert.equal("row unreadable", select(2, decide({ id = 7, rows = { graze, { hidden = true }, blow() } })))
			assert.is_nil(Foes.killingRow({ rows = { secret, blow() } }))
			assert.equal("named", select(2, decide({ id = 7, rows = { blow(), secret } })))
		end)

		it("takes a blow near the moment you died by either clock", function()
			local recap = { id = 8, rows = { blow() } }
			assert.equal("named", select(2, decide(recap, { id = 7 }, { 1800000000 + 4000, 1800000000 + 30 })))
			assert.equal("named", select(2, decide(recap, { id = 7 }, { 1800000000 - 30, 1800000000 + 4000 })))
			assert.equal("old recap", select(2, decide(recap, { id = 7 }, { 1800000000 + 4000, 1800000000 - 31 })))
			assert.equal("old recap", select(2, Foes.decide(recap, seen, { id = 7 }, {}, ME)))
			assert.equal("old recap", select(2, Foes.decide(recap, seen, { id = 7 }, { "x" }, ME)))
		end)

		it("names nobody without a recap, and asks to try again", function()
			for _, recap in ipairs({ false, {}, { rows = {} }, { rows = "x" } }) do
				local killer, reason = decide(recap or nil)
				assert.is_nil(killer)
				assert.equal("no recap", reason)
				assert.is_true(Foes.retry(reason))
			end
		end)

		it("names nobody from the recap of an earlier death", function()
			local killer, reason = decide({ id = 7, rows = { blow() } }, { id = 7 })
			assert.is_nil(killer)
			assert.equal("stale recap", reason)
			killer, reason = decide({ rows = { blow() } }, { stamp = 1800000000 })
			assert.is_nil(killer)
			assert.equal("stale recap", reason)
			assert.is_true(Foes.retry(reason))
		end)

		it("names nobody when the blow is not from the moment you died", function()
			local killer, reason = decide({ id = 8, rows = { blow() } }, { id = 7 }, 1800000000 + 31)
			assert.is_nil(killer)
			assert.equal("old recap", reason)
			assert.equal("named", select(2, decide({ id = 8, rows = { blow() } }, { id = 7 }, 1800000000 + 30)))
			killer, reason = Foes.decide({ id = 8, rows = { blow() } }, seen, { id = 7 }, nil, ME)
			assert.is_nil(killer)
			assert.equal("old recap", reason)
		end)

		it("needs a recap id or time it can tell from the last one when the blow carries no clock time", function()
			local row = blow({ timestamp = 5123.5 })
			assert.equal("named", select(2, decide({ id = 8, rows = { row } }, { id = 7 })))
			assert.equal("named", select(2, decide({ rows = { row } }, { stamp = 4000 })))
			assert.equal("cannot date the recap", select(2, decide({ id = 8, rows = { row } }, { unknown = true })))
			assert.equal("cannot date the recap", select(2, decide({ rows = { blow({ timestamp = false }) } }, {})))
			assert.equal("cannot date the recap", select(2, Foes.decide({ id = 8, rows = { row } }, seen, nil, DIED, ME)))
		end)

		it("names nobody when the row or its source cannot be read", function()
			assert.equal("row unreadable", select(2, decide({ id = 7, rows = { { hidden = true } } })))
			local secret = blow({ sourceGUID = false, secret = { sourceGUID = true } })
			assert.equal("source unreadable", select(2, decide({ id = 7, rows = { secret } })))
			assert.equal("flags unreadable", select(2, decide({ id = 7, rows = { blow({ sourceFlags = false }) } })))
			assert.equal("caster hidden", select(2, decide({ id = 7, rows = { blow({ hideCaster = true }) } })))
			local hidden = blow({ secret = { hideCaster = true } })
			hidden.hideCaster = nil
			assert.equal("caster hidden", select(2, decide({ id = 7, rows = { hidden } })))
		end)

		it("names nobody for a fall, a creature, a friendly player or yourself", function()
			assert.equal("no source", select(2, decide({ id = 7, rows = { blow({ sourceGUID = false }) } })))
			local creature = blow({ sourceGUID = "Creature-0-1-2-3-4-5", sourceFlags = 2632 })
			assert.equal("not a player", select(2, decide({ id = 7, rows = { creature } })))
			assert.equal("not a hostile player", select(2, decide({ id = 7, rows = { blow({ sourceFlags = 1298 }) } })))
			assert.equal("not a hostile player", select(2, decide({ id = 7, rows = { blow({ sourceFlags = 4168 }) } })))
			assert.equal("yourself", select(2, decide({ id = 7, rows = { blow({ sourceGUID = ME }) } })))
			ME = nil
			assert.equal("own GUID unreadable", select(2, decide({ id = 7, rows = { blow() } })))
			for _, reason in ipairs({ "no source", "not a player", "not a hostile player", "yourself", "caster hidden" }) do
				assert.is_false(Foes.retry(reason))
			end
		end)

		it("names nobody it never read itself, and hands back the GUID", function()
			local killer, reason, detail = decide({ id = 7, rows = { blow({ sourceGUID = "Player-1-0099" }) } })
			assert.is_nil(killer)
			assert.equal("killer never read", reason)
			assert.equal("Player-1-0099", detail.guid)
			assert.is_false(Foes.retry(reason))
		end)
	end)

	describe("remembered killers", function()
		local db

		before_each(function()
			db = { players = {} }
			Foes.normaliseKillers(db, 1000)
		end)

		it("counts a death on a sharded player's entry", function()
			db.players["Stab-Forever"] = { name = "Stab", count = 1 }
			local where, n = Foes.died(db, "Stab-Forever", "Stab", "ROGUE", 5000)
			assert.equal("dex", where)
			assert.equal(1, n)
			Foes.died(db, "Stab-Forever", "Stab", "ROGUE", 6000)
			assert.equal(2, db.players["Stab-Forever"].deaths)
			assert.equal(6000, db.players["Stab-Forever"].died)
			assert.same({}, db.killers)
		end)

		it("remembers a killer without a soul, never in the dex", function()
			local where, n = Foes.died(db, "Stab-Forever", "Stab", "ROGUE", 5000)
			assert.equal("remembered", where)
			assert.equal(1, n)
			Foes.died(db, "Stab-Forever", "Stab", nil, 6000)
			assert.same({ name = "Stab", class = "ROGUE", count = 2, last = 6000 }, db.killers["Stab-Forever"])
			assert.is_nil(db.players["Stab-Forever"])
		end)

		it("counts nothing without a plain name and a time", function()
			assert.is_nil(Foes.died(db, "Stab-Forever", "St|ab", nil, 5000))
			assert.is_nil(Foes.died(db, "Stab-Forever", nil, nil, 5000))
			assert.is_nil(Foes.died(db, "Stab-Forever", "Stab", nil, nil))
			assert.is_nil(Foes.died(db, nil, "Stab", nil, 5000))
			assert.same({}, db.killers)
		end)

		it("folds the count onto the soul when it is claimed", function()
			Foes.died(db, "Stab-Forever", "Stab", "ROGUE", 5000)
			Foes.died(db, "Stab-Forever", "Stab", "ROGUE", 6000)
			assert.is_nil(Foes.claimed(db, "Stab-Forever"))
			db.players["Stab-Forever"] = { name = "Stab", count = 1, deaths = 1, died = 7000 }
			assert.equal(2, Foes.claimed(db, "Stab-Forever"))
			assert.equal(3, db.players["Stab-Forever"].deaths)
			assert.equal(7000, db.players["Stab-Forever"].died)
			assert.is_nil(db.killers["Stab-Forever"])
			assert.is_nil(Foes.claimed(db, "Stab-Forever"))
		end)

		it("forgets a killer after 30 days and keeps the 50 newest", function()
			for i = 1, 55 do
				Foes.died(db, "K" .. i .. "-Forever", "Killer", nil, 5000 + i)
			end
			local n = 0
			for _ in pairs(db.killers) do
				n = n + 1
			end
			assert.equal(50, n)
			assert.is_nil(db.killers["K5-Forever"])
			assert.is_not_nil(db.killers["K6-Forever"])
			assert.equal(50, Foes.normaliseKillers(db, 5006 + Foes.KILLERS_TTL))
			assert.equal(0, Foes.normaliseKillers(db, 5056 + Foes.KILLERS_TTL))
		end)

		it("drops damaged rows on load and hands rows of sharded players to their entry", function()
			db.killers = {
				["A-Forever"] = { name = "A", count = 2, last = 900, class = "rogue" },
				["B-Forever"] = { name = "B", count = "x", last = 900 },
				["C-Forever"] = { name = "C", count = 1 },
				["D-Forever"] = "junk",
				["E-Forever"] = { name = "E", count = 3, last = 950 },
				[7] = { name = "F", count = 1, last = 900 },
			}
			db.players["E-Forever"] = { name = "E", count = 1 }
			Foes.normaliseKillers(db, 1000)
			assert.same({ ["A-Forever"] = { name = "A", count = 2, last = 900 } }, db.killers)
			assert.equal(3, db.players["E-Forever"].deaths)
			assert.equal(950, db.players["E-Forever"].died)
			db.killers = "junk"
			Foes.normaliseKillers(db, 1000)
			assert.same({}, db.killers)
		end)
	end)
end)
