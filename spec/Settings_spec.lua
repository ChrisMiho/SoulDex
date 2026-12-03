describe("Settings", function()
	local Settings

	before_each(function()
		Settings = LoadAddonFile("src/Settings.lua").Settings
	end)

	describe("normalise", function()
		it("fills an empty table with the defaults", function()
			assert.same(Settings.DEFAULTS, Settings.normalise({}))
		end)

		it("keeps booleans and coerces non-booleans to the default", function()
			local t = Settings.normalise({ popup = false, sound = "x" })
			assert.is_false(t.popup)
			assert.is_true(t.sound)
			assert.is_true(t.announce)
		end)

		it("does not alias DEFAULTS", function()
			local t = Settings.normalise({})
			t.popup = false
			assert.is_true(Settings.DEFAULTS.popup)
		end)

		it("keeps a known theme and drops an unknown one", function()
			local ns = LoadAddonFile("src/Settings.lua", LoadAddonFile("src/Themes.lua"))
			assert.equal("soulshard", ns.Settings.normalise({}).theme)
			assert.equal("ember", ns.Settings.normalise({ theme = "ember" }).theme)
			assert.equal("soulshard", ns.Settings.normalise({ theme = "gone" }).theme)
			assert.equal("soulshard", ns.Settings.normalise({ theme = 3 }).theme)
		end)
	end)

	describe("scale", function()
		it("reads percent and factor, as number or text", function()
			assert.equal(1.2, Settings.scale("120"))
			assert.equal(1.2, Settings.scale("120%"))
			assert.equal(1.2, Settings.scale("1.2"))
			assert.equal(0.8, Settings.scale(0.8))
		end)

		it("rounds to 5% and keeps within the limits", function()
			assert.equal(1.15, Settings.scale("1.13"))
			assert.equal(Settings.SCALE_MIN, Settings.scale("0.1"))
			assert.equal(Settings.SCALE_MAX, Settings.scale("500"))
		end)

		it("is nil for anything that is no number", function()
			for _, junk in ipairs({ "big", "", "-1", "0" }) do
				assert.is_nil(Settings.scale(junk), junk)
			end
			assert.is_nil(Settings.scale(nil))
			assert.is_nil(Settings.scale({}))
			assert.is_nil(Settings.scale(0 / 0))
		end)

		it("turns a corner drag into a scale", function()
			-- a 380 x 280 window on screen at 100%: drag the corner 38 right and 28 down
			assert.equal(1.1, Settings.dragScale(1, 380, 280, 38, 28))
			-- right only: half the growth (the two directions are averaged)
			assert.equal(1.05, Settings.dragScale(1, 380, 280, 38, 0))
			-- up and left shrinks
			assert.equal(0.9, Settings.dragScale(1, 380, 280, -38, -28))
			-- from another scale, and kept within the limits
			assert.equal(1.3, Settings.dragScale(1.2, 456, 336, 38, 28))
			assert.equal(Settings.SCALE_MAX, Settings.dragScale(1.5, 570, 420, 1000, 1000))
			assert.equal(Settings.SCALE_MIN, Settings.dragScale(0.7, 266, 196, -1000, -1000))
			-- nothing to measure: the scale stays
			assert.equal(1.2, Settings.dragScale(1.2, 0, 0, 50, 50))
		end)

		it("shows a scale in percent", function()
			assert.equal("100%", Settings.percent(1))
			assert.equal("115%", Settings.percent(1.15))
			assert.equal("60%", Settings.percent(0.6))
		end)

		it("defaults the greeting on, and drops the switches that were removed", function()
			assert.is_true(Settings.normalise({}).greeting)
			assert.is_false(Settings.normalise({ greeting = false }).greeting)
			assert.is_nil(Settings.normalise({ lateAsk = true }).lateAsk)
			assert.is_nil(Settings.normalise({ chatter = true }).chatter)
		end)

		it("defaults the unit tooltip line on, and keeps it off once switched off", function()
			assert.is_true(Settings.normalise({}).unitTooltip)
			assert.is_true(Settings.normalise({ unitTooltip = "no" }).unitTooltip)
			assert.is_false(Settings.normalise({ unitTooltip = false }).unitTooltip)
		end)

		it("defaults \"I don't use mouseover macros\" off, and keeps it once ticked", function()
			assert.is_false(Settings.normalise({}).noCastMacros)
			assert.is_false(Settings.normalise({ noCastMacros = "yes" }).noCastMacros)
			assert.is_true(Settings.normalise({ noCastMacros = true }).noCastMacros)
		end)

		it("keeps a saved popup size and repairs a damaged one", function()
			assert.equal(1.3, Settings.normalise({ popupScale = 1.3 }).popupScale)
			assert.equal(1, Settings.normalise({ popupScale = "huge" }).popupScale)
			assert.equal(1, Settings.normalise({ popupScale = true }).popupScale)
			assert.equal(Settings.SCALE_MAX, Settings.normalise({ popupScale = 400 }).popupScale)
		end)
	end)

	describe("split", function()
		it("keeps a width within the limits, rounded", function()
			assert.equal(150, Settings.split(150))
			assert.equal(151, Settings.split(150.6))
			assert.equal(124, Settings.split(90))
			assert.equal(200, Settings.split(999))
		end)

		it("gives the default for anything that is no number", function()
			assert.equal(124, Settings.split(nil))
			assert.equal(124, Settings.split("x"))
			assert.equal(124, Settings.split(0 / 0))
			assert.equal(Settings.SPLIT_DEFAULT, Settings.split({}))
		end)
	end)

	describe("parseCommand", function()
		it("toggles on empty input", function()
			assert.equal("toggle", (Settings.parseCommand("")))
			assert.equal("toggle", (Settings.parseCommand(nil)))
		end)

		it("trims and lowercases options", function()
			assert.equal("options", (Settings.parseCommand("  Options ")))
		end)

		it("parses add and remove with an argument", function()
			local action, arg = Settings.parseCommand("add Stabbyface")
			assert.equal("add", action)
			assert.equal("Stabbyface", arg)
			action, arg = Settings.parseCommand("remove x")
			assert.equal("remove", action)
			assert.equal("x", arg)
		end)

		it("falls back to help", function()
			assert.equal("help", (Settings.parseCommand("add")))
			assert.equal("help", (Settings.parseCommand("banana")))
			assert.equal("help", (Settings.parseCommand("help")))
			assert.equal("help", (Settings.parseCommand("find")))
			assert.equal("help", (Settings.parseCommand("scale")))
			assert.equal("help", (Settings.parseCommand("reset now")))
		end)

		it("parses the one-word commands", function()
			for _, word in ipairs({ "version", "reset", "test" }) do
				assert.equal(word, (Settings.parseCommand(" " .. word:upper() .. " ")))
			end
		end)

		it("parses find and scale with what follows", function()
			local action, arg = Settings.parseCommand("find Defias  Pillager")
			assert.equal("find", action)
			assert.equal("Defias  Pillager", arg)
			action, arg = Settings.parseCommand("Scale 120")
			assert.equal("scale", action)
			assert.equal("120", arg)
		end)
	end)

	describe("minimap", function()
		it("gives a new table for a missing or damaged one: the button shown, where the library puts it", function()
			assert.same({}, Settings.minimap(nil))
			assert.same({}, Settings.minimap("x"))
		end)

		it("keeps the same table, with a hidden button and its place on the ring", function()
			local saved = { hide = true, minimapPos = 200 }
			local t = Settings.minimap(saved)
			assert.equal(saved, t)
			assert.same({ hide = true, minimapPos = 200 }, t)
		end)

		it("drops a damaged switch or place", function()
			assert.same({}, Settings.minimap({ hide = "yes", minimapPos = "left" }))
			assert.same({}, Settings.minimap({ hide = false, minimapPos = 0 / 0 }))
			assert.same({ minimapPos = 10 }, Settings.minimap({ minimapPos = 370 }))
			assert.same({ minimapPos = 350 }, Settings.minimap({ minimapPos = -10 }))
		end)
	end)
end)
