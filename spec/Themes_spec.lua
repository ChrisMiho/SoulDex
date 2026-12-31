describe("Themes", function()
	local Themes

	before_each(function()
		Themes = LoadAddonFile("src/Themes.lua").Themes
	end)

	it("lists the five themes in order, Soul Shard first", function()
		local ids = {}
		for i, theme in ipairs(Themes.LIST) do
			ids[i] = theme.id
		end
		assert.same({ "soulshard", "fel", "shadow", "ember", "neon" }, ids)
		assert.equal("soulshard", Themes.DEFAULT)
	end)

	it("defines every slot in every theme as lowercase hex", function()
		for _, theme in ipairs(Themes.LIST) do
			for _, slot in ipairs(Themes.SLOTS) do
				local hex = theme.colors[slot]
				assert.is_truthy(hex, theme.id .. " has no " .. slot)
				assert.is_truthy(hex:match("^[0-9a-f]+$") and #hex == 6, theme.id .. "." .. slot .. " = " .. hex)
			end
			local count = 0
			for _ in pairs(theme.colors) do
				count = count + 1
			end
			assert.equal(#Themes.SLOTS, count, theme.id .. " has a slot not in SLOTS")
		end
	end)

	it("keeps Soul Shard on the window's original colours", function()
		local c = Themes.palette("soulshard")
		assert.equal("14101c", c.BG)
		assert.equal("6b4fa0", c.BORDER)
		assert.equal("c9a8ff", c.TITLE)
		assert.equal("9dff3a", c.ACCENT)
		assert.equal("7dff6a", c.GOOD)
	end)

	it("keeps the first four themes' tabs as they were: text tabs, the chosen one lifted", function()
		for _, id in ipairs({ "soulshard", "fel", "shadow", "ember" }) do
			local c = Themes.palette(id)
			assert.equal(c.TEXT, c.TAB_TEXT, id)
			assert.equal(c.DIVIDER, c.TAB_ON_BG, id)
			assert.equal(c.BORDER, c.TAB_ON_EDGE, id)
			assert.equal(c.WHITE, c.TAB_ON_TEXT, id)
		end
	end)

	it("gives Neon Mall pink tabs and a chosen tab boxed like the rank chip", function()
		local c = Themes.palette("neon")
		assert.equal("Neon Mall", Themes.name("neon"))
		assert.equal("ff71ce", c.TITLE)
		assert.equal("01cdfe", c.ACCENT)
		assert.equal(c.TITLE, c.TAB_TEXT)
		assert.equal(c.CHIP_BG, c.TAB_ON_BG)
		assert.equal(c.CHIP_EDGE, c.TAB_ON_EDGE)
		assert.equal(c.ACCENT, c.TAB_ON_TEXT)
	end)

	it("falls back to the default theme for an unknown or junk id", function()
		assert.equal("soulshard", Themes.id("nope"))
		assert.equal("soulshard", Themes.id(5))
		assert.equal("soulshard", Themes.id(nil))
		assert.equal("soulshard", Themes.id({}))
		assert.equal("ember", Themes.id("ember"))
		assert.equal(Themes.palette("soulshard"), Themes.palette("nope"))
		assert.equal("Soul Shard", Themes.name("nope"))
		assert.equal("Ember", Themes.name("ember"))
	end)

	it("steps through the themes, wrapping round", function()
		assert.equal("fel", Themes.next("soulshard", 1))
		assert.equal("neon", Themes.next("ember", 1))
		assert.equal("soulshard", Themes.next("neon", 1))
		assert.equal("neon", Themes.next("soulshard", -1))
		assert.equal("fel", Themes.next("junk", 1))
	end)

	it("keeps Soul Shard's emblems at the top of art and the others in their own folder", function()
		assert.equal("", Themes.emblemDir("soulshard"))
		assert.equal("", Themes.emblemDir("junk"))
		assert.equal("fel\\", Themes.emblemDir("fel"))
		assert.equal("ember\\", Themes.emblemDir("ember"))
		assert.equal("neon\\", Themes.emblemDir("neon"))
	end)
end)
