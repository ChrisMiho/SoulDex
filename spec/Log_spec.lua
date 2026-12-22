describe("Log", function()
	local Log
	local SECRET = setmetatable({}, { __tostring = function() return "leaked" end })
	local LOCKED = {}
	local function isReadable(v)
		return v ~= SECRET
	end
	local function canIterate(t)
		return t ~= LOCKED
	end

	before_each(function()
		Log = LoadAddonFile("src/Log.lua").Log
	end)

	describe("value", function()
		it("never turns a secret into text", function()
			assert.equal("<secret>", Log.value(SECRET, isReadable, canIterate))
			assert.equal("{a=<secret>}", Log.value({ a = SECRET }, isReadable, canIterate))
		end)

		it("leaves out a secret table key", function()
			assert.equal("{b=1}", Log.value({ [SECRET] = 2, b = 1 }, isReadable, canIterate))
		end)

		it("does not read a locked table", function()
			assert.equal("<locked table>", Log.value(LOCKED, isReadable, canIterate))
		end)

		it("quotes strings, writes control characters as bytes and cuts long ones", function()
			assert.equal('"Ann"', Log.value("Ann"))
			assert.equal('"a\\10b"', Log.value("a\nb"))
			local long = Log.value(string.rep("x", Log.MAX_TEXT + 5))
			assert.equal(Log.MAX_TEXT + 5, #long)
		end)

		it("writes whole numbers plainly and others to three places", function()
			assert.equal("42", Log.value(42))
			assert.equal("1.5", Log.value(1.5))
			assert.equal("0.333", Log.value(1 / 3))
		end)

		it("writes tables sorted, lists without keys, one level deep", function()
			assert.equal("{a=1 b=true}", Log.value({ b = true, a = 1 }))
			assert.equal('{"x" "y"}', Log.value({ "x", "y" }))
			assert.equal("{a={...}}", Log.value({ a = { b = { c = 1 } } }, nil, nil, 1))
		end)

		it("writes nil and other types by name", function()
			assert.equal("nil", Log.value(nil))
			assert.equal("<function>", Log.value(print))
		end)
	end)

	describe("fields and line", function()
		it("joins sorted key=value pairs after the stamp, category and message", function()
			local text = Log.fields({ name = "Ann", count = 2, hidden = SECRET }, isReadable, canIterate)
			assert.equal('count=2 hidden=<secret> name="Ann"', text)
			assert.equal("12:00:00 5.000 rec named soul " .. text, Log.line(Log.stamp("12:00:00", 5), "rec", "named soul", text))
		end)

		it("leaves no trailing space without fields", function()
			assert.equal("t cat msg", Log.line("t", "cat", "msg", Log.fields(nil)))
		end)
	end)

	describe("push", function()
		it("drops the oldest lines in one go once past the cap", function()
			local lines = {}
			for i = 1, Log.MAX_LINES do
				Log.push(lines, tostring(i))
			end
			assert.equal(Log.MAX_LINES, #lines)
			Log.push(lines, "new")
			assert.equal(Log.MAX_LINES - Log.TRIM, #lines)
			assert.equal(tostring(Log.TRIM + 2), lines[1])
			assert.equal("new", lines[#lines])
		end)
	end)

	describe("normalise and enabled", function()
		it("repairs a damaged saved log", function()
			assert.same({ lines = {} }, Log.normalise(nil))
			assert.same({ lines = { "a" } }, Log.normalise({ lines = { "a", 3 }, enabled = "yes" }))
		end)

		it("is on for alpha, unbuilt and untagged versions unless the player chose", function()
			assert.is_true(Log.enabled({}, "1.8.0-alpha.3"))
			assert.is_true(Log.enabled({}, "dev"))
			assert.is_true(Log.enabled({}, "v1.7.0-21-g8f60850"))
			assert.is_false(Log.enabled({}, nil))
			assert.is_false(Log.enabled({}, "1.8.0-beta.1"))
			assert.is_false(Log.enabled({}, "1.8.0"))
			assert.is_false(Log.enabled({ enabled = false }, "1.8.0-alpha.3"))
			assert.is_true(Log.enabled({ enabled = true }, "1.8.0"))
		end)
	end)

	describe("parse", function()
		it("reads the log command", function()
			assert.equal("status", (Log.parse(nil)))
			assert.equal("status", (Log.parse("  ")))
			assert.equal("on", (Log.parse("ON")))
			assert.equal("off", (Log.parse("off")))
			assert.equal("clear", (Log.parse("clear")))
			assert.equal("perf", (Log.parse("Perf")))
			assert.equal("help", (Log.parse("clear now")))
			assert.equal("help", (Log.parse("banana")))
		end)

		it("keeps a mark's note as typed, cut to its limit", function()
			local action, note = Log.parse("mark That Unknown was Ann")
			assert.equal("mark", action)
			assert.equal("That Unknown was Ann", note)
			assert.equal("", select(2, Log.parse("mark")))
			assert.equal(Log.MAX_NOTE, #select(2, Log.parse("mark " .. string.rep("x", 300))))
		end)
	end)

	it("times a call as the average of several runs", function()
		local now, runs = 0, 0
		local function clock()
			return now
		end
		local ms = Log.timeIt(clock, function()
			runs = runs + 1
			now = now + 2
		end, 4)
		assert.equal(4, runs)
		assert.equal(2, ms)
	end)

	it("throttles a key to once per period", function()
		local allow = Log.newThrottle(5)
		assert.is_true(allow("a", 10))
		assert.is_false(allow("a", 14))
		assert.is_true(allow("b", 14))
		assert.is_true(allow("a", 15))
	end)

	it("shortens a GUID to its last two parts", function()
		assert.equal("1234-00ABCD", Log.shortGuid("Creature-0-1-2-3-1234-00ABCD"))
		assert.equal("plain", Log.shortGuid("plain"))
		assert.is_nil(Log.shortGuid(nil))
	end)
end)
