describe("Fights", function()
	local ns, db, fights

	local HONOR = "%s dies, honorable kill Rank: %s (Estimated Honor Points: %d)"

	local function stab()
		return { name = "Stab", realm = "Forever" }
	end

	before_each(function()
		ns = LoadAddonFile("src/Fights.lua", {})
		db = { players = {} }
		ns.Fights.normalise(db, 1000)
		fights = ns.Fights.new(db)
	end)

	it("keys fights the way the dex keys players", function()
		assert.equal("Stab-Forever", ns.Fights.key("Stab", "Forever"))
		assert.equal("Stab-", ns.Fights.key("Stab"))
	end)

	describe("players without a soul", function()
		it("holds a closed fight as pending, never in the dex", function()
			fights:engage(stab(), 1000)
			local out = fights:close(1030)
			assert.equal("pending", out[1].where)
			assert.equal(30, out[1].seconds)
			assert.is_nil(db.players["Stab-Forever"])
			assert.same({ name = "Stab", first = 1000, fights = 1, last = 1030 }, db.pendingFights["Stab-Forever"])
		end)

		it("moves pending fights onto the entry when the soul is claimed", function()
			fights:engage(stab(), 1000)
			fights:playerDied()
			fights:close(1010)
			fights:engage(stab(), 2000)
			fights:close(2010)
			db.players["Stab-Forever"] = { name = "Stab", count = 1 }
			local moved = fights:claimed("Stab-Forever")
			assert.equal(2, moved.fights)
			local entry = db.players["Stab-Forever"]
			assert.equal(2, entry.fights)
			assert.equal(1, entry.losses)
			assert.is_nil(entry.wins)
			assert.equal(2010, entry.fought)
			assert.is_nil(db.pendingFights["Stab-Forever"])
		end)

		it("has nothing to move for a player never fought", function()
			db.players["Stab-Forever"] = { name = "Stab", count = 1 }
			assert.is_nil(fights:claimed("Stab-Forever"))
		end)
	end)

	describe("players with a soul", function()
		before_each(function()
			db.players["Stab-Forever"] = { name = "Stab", count = 1 }
		end)

		it("counts the fight, the win and the time on the entry", function()
			fights:engage(stab(), 1000)
			fights:engage(stab(), 1005)
			assert.equal("live", fights:enemyDied("Stab-Forever", 1006))
			assert.is_nil(fights:enemyDied("Stab-Forever", 1007))
			local out = fights:close(1010)
			assert.same({ { key = "Stab-Forever", where = "dex", won = true, seconds = 10 } }, out)
			local entry = db.players["Stab-Forever"]
			assert.equal(1, entry.fights)
			assert.equal(1, entry.wins)
			assert.equal(1010, entry.fought)
			assert.same({}, db.pendingFights)
		end)

		it("counts a death that comes just after combat ends as a win", function()
			fights:engage(stab(), 1000)
			fights:close(1010)
			assert.equal("late", fights:enemyDied("Stab-Forever", 1010 + ns.Fights.LINGER))
			assert.is_nil(fights:enemyDied("Stab-Forever", 1011))
			assert.equal(1, db.players["Stab-Forever"].wins)
		end)

		it("ignores a death long after the fight", function()
			fights:engage(stab(), 1000)
			fights:close(1010)
			assert.is_nil(fights:enemyDied("Stab-Forever", 1011 + ns.Fights.LINGER))
			assert.is_nil(db.players["Stab-Forever"].wins)
		end)

		it("ignores the death of someone not fought", function()
			assert.is_nil(fights:enemyDied("Cid-Forever", 1000))
		end)
	end)

	describe("your death", function()
		it("is a loss to the one player you were fighting", function()
			fights:engage(stab(), 1000)
			assert.equal("Stab-Forever", fights:playerDied())
			local out = fights:close(1010)
			assert.is_true(out[1].lost)
			assert.equal(1, db.pendingFights["Stab-Forever"].losses)
		end)

		it("names nobody when several players were fought", function()
			fights:engage(stab(), 1000)
			fights:engage({ name = "Cid", realm = "Forever" }, 1001)
			local key, n = fights:playerDied()
			assert.is_nil(key)
			assert.equal(2, n)
			fights:close(1010)
			assert.is_nil(db.pendingFights["Stab-Forever"].losses)
			assert.equal(1, db.pendingFights["Cid-Forever"].fights)
		end)

		it("names nobody outside a fight", function()
			local key, n = fights:playerDied()
			assert.is_nil(key)
			assert.equal(0, n)
		end)
	end)

	describe("the pending cache", function()
		it("expires a day after the last fight", function()
			db.pendingFights["Stab-Forever"] = { fights = 1, last = 1000 }
			assert.equal(0, ns.Fights.purge(db, 1000 + ns.Fights.TTL).expired)
			assert.is_not_nil(db.pendingFights["Stab-Forever"])
			assert.equal(1, ns.Fights.purge(db, 1001 + ns.Fights.TTL).expired)
			assert.is_nil(db.pendingFights["Stab-Forever"])
		end)

		it("drops entries stamped far in the future", function()
			db.pendingFights["Stab-Forever"] = { fights = 1, last = 1000 + 2 * ns.Fights.TTL }
			ns.Fights.purge(db, 1000)
			assert.is_nil(db.pendingFights["Stab-Forever"])
		end)

		it("keeps only the most recent players past the cap", function()
			for i = 1, ns.Fights.CAP + 2 do
				db.pendingFights["P" .. i .. "-"] = { fights = 1, last = 1000 + i }
			end
			local result = ns.Fights.purge(db, 2000)
			assert.equal(2, result.dropped)
			assert.equal(ns.Fights.CAP, result.pending)
			assert.is_nil(db.pendingFights["P1-"])
			assert.is_nil(db.pendingFights["P2-"])
			assert.is_not_nil(db.pendingFights["P3-"])
		end)

		it("hands leftovers to an entry claimed while the move failed", function()
			db.pendingFights["Stab-Forever"] = { fights = 2, wins = 1, last = 1000 }
			db.players["Stab-Forever"] = { name = "Stab", count = 1, fights = 1 }
			assert.equal(1, ns.Fights.purge(db, 1000).merged)
			assert.equal(3, db.players["Stab-Forever"].fights)
			assert.equal(1, db.players["Stab-Forever"].wins)
		end)

		it("survives a reload: the next load keeps what is still fresh", function()
			fights:engage(stab(), 1000)
			fights:close(1010)
			local saved = db
			ns.Fights.normalise(saved, 5000)
			local again = ns.Fights.new(saved)
			saved.players["Stab-Forever"] = { name = "Stab", count = 1 }
			assert.equal(1, again:claimed("Stab-Forever").fights)
		end)
	end)

	describe("loading", function()
		it("drops damaged pending entries and bad fight fields", function()
			db = {
				players = { ["Stab-Forever"] = { name = "Stab", fights = "x", wins = -1, losses = 2.7, fought = "y" } },
				pendingFights = {
					good = { fights = 1, wins = "x", last = 900 },
					noLast = { fights = 1 },
					noFights = { last = 900 },
					junk = 5,
				},
			}
			ns.Fights.normalise(db, 1000)
			assert.same({ good = { fights = 1, last = 900 } }, db.pendingFights)
			local entry = db.players["Stab-Forever"]
			assert.is_nil(entry.fights)
			assert.is_nil(entry.wins)
			assert.equal(2, entry.losses)
			assert.is_nil(entry.fought)
		end)

		it("makes the pending table when it is missing", function()
			db = { players = {} }
			ns.Fights.normalise(db, 1000)
			assert.same({}, db.pendingFights)
		end)
	end)

	describe("honor kill messages", function()
		it("reads the name", function()
			local text = "Stab dies, honorable kill Rank: Scout (Estimated Honor Points: 12)"
			assert.equal("Stab", ns.Fights.honorName(text, HONOR))
		end)

		it("reads nothing from other text or a format it can't follow", function()
			assert.is_nil(ns.Fights.honorName("You have been awarded 12 honor.", HONOR))
			assert.is_nil(ns.Fights.honorName("Two Words dies, honorable kill Rank: Scout (Estimated Honor Points: 1)", HONOR))
			assert.is_nil(ns.Fights.honorName("Stab dies, honorable kill", "%1$s dies, honorable kill"))
			assert.is_nil(ns.Fights.honorName(nil, HONOR))
			assert.is_nil(ns.Fights.honorName("Stab", nil))
		end)
	end)

	describe("summary", function()
		it("gives counts only for players fought", function()
			assert.same({ fights = 3, wins = 2, losses = 0, fought = 1000 },
				ns.Fights.summary({ fights = 3, wins = 2, fought = 1000 }))
			assert.is_nil(ns.Fights.summary({ count = 1 }))
			assert.is_nil(ns.Fights.summary(nil))
		end)
	end)
end)
