describe("Toast", function()
	local STUBBED = { "CreateFrame", "UIParent", "GameFontNormal" }
	local saved, created, missing, ns

	local Stub = {}
	local methods = {
		Show = function(self) self.shown = true end,
		Hide = function(self) self.shown = false end,
		IsShown = function(self) return self.shown end,
		SetScript = function(self, name, fn) self.scripts[name] = fn end,
		SetText = function(self, text) self.text = text end,
		GetText = function(self) return self.text end,
		SetSize = function(self, w, h) self.w, self.h = w, h end,
		SetWidth = function(self, w) self.w = w end,
		SetHeight = function(self, h) self.h = h end,
		SetScale = function(self, scale) self.scale = scale end,
		SetAlpha = function(self, alpha) self.alpha = alpha end,
		GetAlpha = function(self) return self.alpha end,
		SetPoint = function(self, ...) self.point = { ... } end,
		SetFrameLevel = function(self, level) self.level = level end,
		GetFrameLevel = function(self) return rawget(self, "level") or 1 end,
		SetClipsChildren = function(self, clips) self.clips = clips end,
		SetBlendMode = function(self, mode) self.blend = mode end,
		SetVertexColor = function(self, r, g, b) self.vertex = { r, g, b } end,
		SetTexture = function(self, file) self.file = file end,
	}
	Stub.__index = function(_, key)
		if missing[key] then
			return nil
		end
		return methods[key] or function() end
	end
	local function stub(kind)
		local s = setmetatable({ kind = kind, shown = true, scripts = {} }, Stub)
		s.CreateTexture = function() return stub("Texture") end
		s.CreateFontString = function() return stub("FontString") end
		return s
	end

	local function near(expected, actual)
		assert.is_true(math.abs(expected - actual) < 1e-9, "expected " .. expected .. " got " .. tostring(actual))
	end

	local function holder() return created[1] end
	local function rankFrame() return created[2] end

	local function run(frame, seconds)
		for _ = 1, math.floor(seconds / 0.05 + 0.5) do
			frame.scripts.OnUpdate(frame, 0.05)
		end
	end

	local result, info, ctx

	before_each(function()
		saved = {}
		for _, name in ipairs(STUBBED) do
			saved[name] = _G[name]
		end
		created, missing = {}, {}
		_G.CreateFrame = function(kind, _, parent)
			local f = stub(kind)
			f.parent = parent
			created[#created + 1] = f
			return f
		end
		_G.UIParent = stub("Frame")
		_G.GameFontNormal = {}
		ns = {}
		for _, file in ipairs({
			"Themes", "Settings", "Rarity", "Ranks", "View", "UIFormat", "UIList", "ToastFx", "ToastDraw", "Toast",
		}) do
			LoadAddonFile("src/" .. file .. ".lua", ns)
		end
		ns.db = { settings = ns.Settings.normalise({}) }
		result = { isNew = true, points = 5, total = 1 }
		info = { name = "Hogger", classification = "elite" }
		ctx = { zone = "Elwynn Forest" }
	end)

	after_each(function()
		for _, name in ipairs(STUBBED) do
			_G[name] = saved[name]
		end
	end)

	local function plainTimeline(frame)
		run(frame, 0.15)
		near(0.5, frame.alpha)
		near(frame.offset + 15, frame.point[5])
		run(frame, 0.1)
		assert.is_false(frame.shine.shown)
		run(frame, 0.25)
		assert.is_true(frame.shine.shown)
		run(frame, 0.3)
		assert.is_false(frame.shine.shown)
		run(frame, 3.4)
		assert.is_true(frame.shown)
		near(1, frame.alpha)
		run(frame, 0.75)
		assert.is_false(frame.shown)
	end

	it("is today's popup when nothing is chosen", function()
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		assert.equal("plain", ns.Toast.state().arrival)
		near(0.3, ns.Toast.state().holdStart)
		assert.is_true(holder().reveal.shown)
		assert.equal(330, holder().reveal.w)
		assert.is_nil(holder().draw.fx)
		near(-140, holder().offset)
		plainTimeline(holder())
		assert.is_false(ns.Toast.state().shown)
		assert.is_nil(holder().draw.fx)
		assert.is_nil(ns.Toast.state().failed)
	end)

	it("plays the rank-up bar on the plain timeline with no effects", function()
		ns.db.settings.arrival = "capture"
		ns.db.settings.motes = true
		ns.Toast.showRank({ index = 8, count = 8, name = "Lord of Souls", score = 25000 })
		assert.is_nil(rawget(rankFrame(), "draw"))
		assert.is_nil(rawget(rankFrame(), "ghost"))
		plainTimeline(rankFrame())
		assert.is_nil(rawget(rankFrame(), "draw"))
	end)

	it("replays the chosen arrival for a sample over a popup already on screen", function()
		ns.db.settings.arrival = "capture"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		run(holder(), 1.35)
		assert.is_true(holder().draw.edge.shown)
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8, true)
		local s = ns.Toast.state()
		assert.equal("capture", s.arrival)
		assert.is_true(s.shown)
		near(0, s.t)
		assert.is_false(holder().draw.edge.shown)
		assert.is_false(holder().reveal.shown)
		run(holder(), 0.1)
		assert.is_true(holder().ghost.shown)
		assert.is_false(holder().reveal.shown)
	end)

	it("records why the effects fell back, and logs it once", function()
		local lines = {}
		ns.logOn = function() return true end
		ns.log = function(cat, msg, fields) lines[#lines + 1] = { cat, msg, fields } end
		ns.db.settings.arrival = "capture"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		assert.is_nil(ns.Toast.state().failed)
		ns.ToastDraw.update = function() error("no such call") end
		assert.has_no.errors(function() run(holder(), 0.5) end)
		local s = ns.Toast.state()
		assert.equal("plain", s.arrival)
		assert.is_truthy(s.failed and s.failed:find("no such call", 1, true))
		assert.equal(1, #lines)
		assert.is_truthy(tostring(lines[1][3].err):find("no such call", 1, true))
	end)

	it("records the error when starting the effects fails", function()
		ns.db.settings.arrival = "capture"
		ns.ToastDraw.start = function() error("start refused") end
		assert.has_no.errors(function() ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8) end)
		local s = ns.Toast.state()
		assert.equal("plain", s.arrival)
		assert.is_true(holder().reveal.shown)
		assert.is_truthy(s.failed and s.failed:find("start refused", 1, true))
	end)

	it("records a refusal to draw, and clears it when an arrival starts cleanly", function()
		ns.db.settings.arrival = "capture"
		missing.SetClipsChildren = true
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		assert.equal("no clipping", ns.Toast.state().failed)
		missing.SetClipsChildren, missing.SetBlendMode = nil, true
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8, true)
		assert.equal("no blending", ns.Toast.state().failed)
		missing.SetBlendMode = nil
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8, true)
		assert.equal("capture", ns.Toast.state().arrival)
		assert.is_nil(ns.Toast.state().failed)
	end)

	it("plays Capture at rank 8 and holds for 4 s after the bar is open", function()
		ns.db.settings.arrival = "capture"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		local s = ns.Toast.state()
		assert.equal("capture", s.arrival)
		near(1.54, s.holdStart)
		assert.equal(1, holder().alpha)
		assert.is_false(holder().reveal.shown)
		run(holder(), 0.5)
		assert.is_false(holder().reveal.shown)
		assert.is_true(holder().ghost.shown)
		assert.equal("emblem", holder().ghost.file)
		run(holder(), 1.1)
		assert.is_true(holder().reveal.shown)
		assert.equal(330, holder().reveal.w)
		assert.is_false(holder().ghost.shown)
		run(holder(), 3.8)
		assert.is_true(ns.Toast.state().shown)
		run(holder(), 0.8)
		assert.is_false(ns.Toast.state().shown)
	end)

	it("is plain at rank 1 whatever is chosen", function()
		ns.db.settings.arrival = "capture"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 1)
		assert.equal("plain", ns.Toast.state().arrival)
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem")
		assert.equal("plain", ns.Toast.state().arrival)
	end)

	it("does not replay an arrival over a popup already on screen", function()
		ns.db.settings.arrival = "capture"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		run(holder(), 0.5)
		ns.Toast.show(result, { name = "Wolf" }, ctx, nil, "emblem", 8)
		local s = ns.Toast.state()
		assert.equal("plain", s.arrival)
		assert.is_true(s.shown)
		near(0, s.t)
		assert.is_true(holder().reveal.shown)
		assert.is_false(holder().ghost.shown)
	end)

	it("falls back to plain where the client cannot clip or blend", function()
		missing.SetClipsChildren = true
		ns.db.settings.arrival = "capture"
		assert.has_no.errors(function() ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8) end)
		assert.equal("plain", ns.Toast.state().arrival)
		missing.SetClipsChildren, missing.SetBlendMode = nil, true
		holder():Hide()
		assert.has_no.errors(function() ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8) end)
		assert.equal("plain", ns.Toast.state().arrival)
	end)

	it("falls back to the open bar when drawing fails", function()
		ns.db.settings.arrival = "capture"
		ns.db.settings.motes = true
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		ns.ToastDraw.update = function() error("no such call") end
		assert.has_no.errors(function() run(holder(), 0.1) end)
		local s = ns.Toast.state()
		assert.equal("plain", s.arrival)
		assert.equal(0, s.motes)
		assert.is_true(s.shown)
		assert.is_true(holder().reveal.shown)
		assert.equal(330, holder().reveal.w)
		ns.ToastDraw.start = function() error("no such call") end
		holder():Hide()
		assert.has_no.errors(function() ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8) end)
		assert.equal("plain", ns.Toast.state().arrival)
		assert.is_true(holder().reveal.shown)
	end)

	it("shows the rank-up bar at once beside a Capture arrival", function()
		ns.db.settings.arrival = "capture"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		ns.Toast.showRank({ index = 8, count = 8, name = "Lord of Souls", score = 25000 })
		assert.is_true(rankFrame().shown)
		assert.is_true(rankFrame():GetFrameLevel() > holder().glow:GetFrameLevel())
	end)

	it("draws the light heads and the edge's core white over the soul's colour", function()
		ns.db.settings.arrival = "capture"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		local d = holder().draw
		local gold = { ns.UIFormat.hexRGB("ffd25a") }
		for i = 1, 32 do
			assert.same(gold, d.lights[i].vertex)
			assert.same({ 1, 1, 1 }, d.heads[i].vertex)
		end
		assert.same(gold, d.edge.vertex)
		assert.same({ 1, 1, 1 }, d.core.vertex)
		run(holder(), 1.35)
		assert.is_true(d.edge.shown and d.core.shown)
		assert.is_true(d.core.w < d.edge.w)
	end)

	it("colours the effects by the soul, and by the theme for an ordinary mob", function()
		ns.db.settings.motes = true
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		assert.equal("ffd25a", ns.Toast.state().fxColor)
		ns.Toast.show(result, { name = "Wolf" }, ctx, nil, "emblem", 8)
		assert.equal("c9a8ff", ns.Toast.state().fxColor)
	end)

	it("turns motes on with their switch, at any arrival, and never at rank 1", function()
		ns.db.settings.motes = true
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		assert.equal(16, ns.Toast.state().motes)
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 1)
		assert.equal(0, ns.Toast.state().motes)
		ns.db.settings.motes = false
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		assert.equal(0, ns.Toast.state().motes)
	end)

	it("scales every effect with the popup", function()
		ns.db.settings.popupScale = 1.4
		ns.Toast.prepare()
		assert.equal(1.4, holder().scale)
		assert.equal(1.4, rankFrame().scale)
		near(-100, holder().offset)
	end)
end)
