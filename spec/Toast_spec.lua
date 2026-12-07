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
		SetRotation = function(self, angle) self.rotation = angle end,
		SetColorTexture = function(self, r, g, b, a) self.color = { r, g, b, a } end,
	}
	Stub.__index = function(_, key)
		if missing[key] then
			return nil
		end
		return methods[key] or function() end
	end
	local function stub(kind)
		local s = setmetatable({ kind = kind, shown = true, scripts = {} }, Stub)
		s.CreateTexture = function(self)
			local tex = stub("Texture")
			tex.parent = self
			return tex
		end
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

	it("plays the chosen arrival at rank 1, and when no rank is given", function()
		ns.db.settings.arrival = "capture"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 1)
		assert.equal("capture", ns.Toast.state().arrival)
		run(holder(), 6)
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem")
		assert.equal("capture", ns.Toast.state().arrival)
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

	it("turns motes on with their switch, at any arrival, down to rank 1", function()
		ns.db.settings.motes = true
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		assert.equal(16, ns.Toast.state().motes)
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 1)
		assert.equal(1, ns.Toast.state().motes)
		ns.db.settings.motes = false
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		assert.equal(0, ns.Toast.state().motes)
	end)

	local KINDS = { "reel", "trace", "vortex" }

	local function newParts(d)
		local all = { d.ring, d.wash }
		for _, list in ipairs({ d.sparks, d.tracers, d.tracerHeads, d.arcs }) do
			for _, tex in ipairs(list) do
				all[#all + 1] = tex
			end
		end
		return all
	end

	local function anyShown(list)
		for _, tex in ipairs(list) do
			if tex.shown then
				return true
			end
		end
		return false
	end

	for _, kind in ipairs(KINDS) do
		it("plays " .. kind .. " at rank 8 and holds 4 s after it is done", function()
			ns.db.settings.arrival = kind
			ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
			local s = ns.Toast.state()
			assert.equal(kind, s.arrival)
			near(ns.ToastFx[kind](8).done, s.holdStart)
			run(holder(), s.holdStart + 3.9)
			assert.is_true(ns.Toast.state().shown)
			run(holder(), 0.8)
			assert.is_false(ns.Toast.state().shown)
		end)
	end

	it("plays every arrival at every rank from 2 to 8 without a fallback", function()
		for _, kind in ipairs({ "capture", "reel", "trace", "vortex" }) do
			ns.db.settings.arrival = kind
			for rank = 2, 8 do
				ns.Toast.show(result, info, ctx, "ffd25a", "emblem", rank, true)
				local s = ns.Toast.state()
				assert.equal(kind, s.arrival)
				run(holder(), s.holdStart + 4.6)
				s = ns.Toast.state()
				assert.is_nil(s.failed, kind .. " " .. rank .. ": " .. tostring(s.failed))
				assert.is_false(s.shown)
				assert.is_false(anyShown(newParts(holder().draw)))
			end
		end
	end)

	it("starts Cast and reel as the emblem's tile, fading in", function()
		ns.db.settings.arrival = "reel"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		assert.is_true(holder().reveal.shown)
		assert.equal(54, holder().reveal.w)
		assert.equal(0, holder().alpha)
		run(holder(), 0.1)
		assert.is_true(holder().alpha > 0 and holder().alpha < 1)
		near(0.5, holder().alpha)
		assert.is_false(holder().ghost.shown)
		assert.is_true(holder().reveal.shown)
		run(holder(), 0.2)
		assert.equal(1, holder().alpha)
		assert.is_true(holder().reveal.w > 54)
	end)

	it("sparks, rings and washes Cast and reel's hit in the soul's colour inside the bar", function()
		ns.db.settings.arrival = "reel"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		run(holder(), 1.4)
		local d, t, plan = holder().draw, holder().t, ns.ToastFx.reel(8)
		local gold = { ns.UIFormat.hexRGB("ffd25a") }
		local size, alpha = ns.ToastFx.ringAt(plan, t)
		assert.is_true(d.ring.shown)
		near(size * 64 / 56, d.ring.w)
		near(size * 64 / 56, d.ring.h)
		near(alpha, d.ring.alpha)
		assert.same({ "CENTER", holder(), "TOPLEFT", 31, -27 }, d.ring.point)
		assert.same(gold, d.ring.vertex)
		assert.equal(holder().clip, d.ring.parent)
		assert.is_true(holder().clip.clips)
		assert.equal("ADD", d.ring.blend)
		assert.is_true(d.wash.shown)
		near(ns.ToastFx.washAt(plan, t), d.wash.alpha)
		assert.equal(holder().body, d.wash.parent)
		assert.same(gold, d.wash.vertex)
		assert.same({ 1, 1, 1 }, { d.wash.color[1], d.wash.color[2], d.wash.color[3] })
		assert.equal("ADD", d.wash.blend)
		local x, y, across, bright = ns.ToastFx.sparkAt(plan, 2, t)
		assert.is_true(d.sparks[2].shown)
		assert.same({ "CENTER", holder(), "TOPLEFT", x, -y }, d.sparks[2].point)
		near(across, d.sparks[2].w)
		near(bright, d.sparks[2].alpha)
		assert.same({ 1, 1, 1 }, d.sparks[2].vertex)
		assert.is_false(d.sparks[1].shown)
		assert.is_false(anyShown(d.tracers))
		assert.is_false(anyShown(d.arcs))
	end)

	it("pulls Cast and reel's soul back over the open bar, not under it", function()
		ns.db.settings.arrival = "reel"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		run(holder(), 0.8)
		local soul = holder().draw.lights[1]
		local x, y, alpha = ns.ToastFx.lightAt(holder().draw.fx.lights[1], holder().t)
		assert.is_true(holder().reveal.shown)
		assert.equal(330, holder().reveal.w)
		assert.is_true(soul.shown)
		assert.same({ "LEFT", holder(), "TOPLEFT", x, -y }, soul.point)
		near(alpha, soul.alpha)
		assert.is_true(soul.parent:GetFrameLevel() > holder().body:GetFrameLevel())
	end)

	it("grows the returning soul as it leaves the bar's right end", function()
		ns.db.settings.arrival = "reel"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		run(holder(), 0.65)
		local soul, head = holder().draw.lights[1], holder().draw.heads[1]
		local light = holder().draw.fx.lights[1]
		local length = select(4, ns.ToastFx.lightAt(light, holder().t))
		assert.is_true(soul.shown)
		near(length, soul.w)
		near(length * 0.25, head.w)
		local early = soul.w
		run(holder(), 0.15)
		assert.is_true(soul.shown)
		assert.is_true(early < soul.w)
		near(light.width, soul.h)
	end)

	it("flies Capture's lights on the unclipped front frame, not inside the bar's clip", function()
		ns.db.settings.arrival = "capture"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		local d = holder().draw
		for i = 1, 32 do
			assert.equal(d.edge.parent, d.lights[i].parent)
			assert.equal(d.edge.parent, d.heads[i].parent)
			assert.are_not.equal(holder().clip, d.lights[i].parent)
		end
		assert.is_nil(rawget(d.lights[1].parent, "clips"))
		assert.is_true(holder().clip.clips)
	end)

	it("runs Trace and pull's two tracers along the borders, bright end first", function()
		ns.db.settings.arrival = "trace"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		run(holder(), 0.45)
		local d, t = holder().draw, holder().t
		local x, length, alpha = ns.ToastFx.tracerAt(ns.ToastFx.trace(8), t)
		local gold = { ns.UIFormat.hexRGB("ffd25a") }
		for i, row in ipairs({ 0.5, 53.5 }) do
			local tracer, head = d.tracers[i], d.tracerHeads[i]
			assert.is_true(tracer.shown and head.shown)
			assert.same({ "RIGHT", holder(), "TOPLEFT", x, -row }, tracer.point)
			assert.same({ "RIGHT", holder(), "TOPLEFT", x, -row }, head.point)
			near(length, tracer.w)
			near(length * 0.25, head.w)
			assert.equal(2, tracer.h)
			near(alpha, tracer.alpha)
			assert.same(gold, tracer.vertex)
			assert.same({ 1, 1, 1 }, head.vertex)
		end
		assert.is_false(d.ring.shown)
		assert.is_false(d.wash.shown)
		run(holder(), 1)
		assert.is_false(anyShown(d.tracers))
		assert.is_false(anyShown(d.tracerHeads))
	end)

	it("turns Vortex's arcs through the hold and hides them with the popup", function()
		ns.db.settings.arrival = "vortex"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
		run(holder(), 2)
		local arcs = holder().draw.arcs
		local gold = { ns.UIFormat.hexRGB("ffd25a") }
		local before = {}
		for i = 1, 4 do
			assert.is_true(arcs[i].shown)
			assert.equal(50, arcs[i].w)
			assert.equal(50, arcs[i].h)
			assert.same({ "CENTER", holder(), "TOPLEFT", 31, -27 }, arcs[i].point)
			assert.same(gold, arcs[i].vertex)
			before[i] = arcs[i].rotation
			for j = 1, i - 1 do
				assert.is_true(math.abs(before[i] - before[j]) > 0.1)
			end
		end
		near(math.pi / 2, math.abs(before[2] - before[1]))
		run(holder(), 0.5)
		for i = 1, 4 do
			assert.is_true(arcs[i].shown)
			assert.is_true(math.abs(arcs[i].rotation - before[i]) > 0.1)
		end
		run(holder(), 3.6)
		assert.is_false(ns.Toast.state().shown)
		assert.is_false(anyShown(arcs))
	end)

	it("shows only as many arcs as the rank has", function()
		ns.db.settings.arrival = "vortex"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 5)
		run(holder(), 1)
		local arcs = holder().draw.arcs
		assert.is_true(arcs[1].shown and arcs[2].shown and arcs[3].shown)
		assert.is_false(arcs[4].shown)
		near(2 * math.pi / 3, math.abs(arcs[2].rotation - arcs[1].rotation))
	end)

	it("is plain with a reason where textures cannot rotate, for Vortex only", function()
		missing.SetRotation = true
		ns.db.settings.arrival = "vortex"
		assert.has_no.errors(function() ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8) end)
		local s = ns.Toast.state()
		assert.equal("plain", s.arrival)
		assert.equal("no rotation", s.failed)
		assert.is_true(holder().reveal.shown)
		assert.equal(330, holder().reveal.w)
		for _, kind in ipairs({ "capture", "reel", "trace" }) do
			ns.db.settings.arrival = kind
			ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8, true)
			assert.equal(kind, ns.Toast.state().arrival)
			assert.is_nil(ns.Toast.state().failed)
		end
		ns.db.settings.arrival = "plain"
		ns.db.settings.motes = true
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8, true)
		assert.equal(16, ns.Toast.state().motes)
		assert.is_nil(ns.Toast.state().failed)
	end)

	it("hides every arrival's effects when a real soul replaces it", function()
		for _, kind in ipairs(KINDS) do
			ns.db.settings.arrival = kind
			ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8, true)
			run(holder(), 0.6)
			local d = holder().draw
			assert.is_true(anyShown(newParts(d)), kind .. " showed nothing to hide")
			ns.Toast.show(result, { name = "Wolf" }, ctx, nil, "emblem", 8)
			assert.equal("plain", ns.Toast.state().arrival)
			assert.is_false(anyShown(newParts(d)), kind)
			assert.is_false(anyShown(d.lights))
		end
		ns.db.settings.arrival = "reel"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8, true)
		run(holder(), 1.2)
		local d = holder().draw
		assert.is_true(d.ring.shown and d.wash.shown)
		ns.Toast.show(result, { name = "Wolf" }, ctx, nil, "emblem", 8)
		assert.is_false(d.ring.shown)
		assert.is_false(d.wash.shown)
		assert.equal(330, holder().reveal.w)
	end)

	it("leaves nothing of the last sample on screen when the next one starts", function()
		ns.db.settings.arrival = "vortex"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8, true)
		run(holder(), 1)
		local arcs = holder().draw.arcs
		assert.is_true(anyShown(arcs))
		ns.db.settings.arrival = "reel"
		ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8, true)
		assert.equal("reel", ns.Toast.state().arrival)
		assert.is_false(anyShown(arcs))
		run(holder(), 0.1)
		assert.is_false(anyShown(arcs))
	end)

	it("scales every effect with the popup", function()
		ns.db.settings.popupScale = 1.4
		ns.Toast.prepare()
		assert.equal(1.4, holder().scale)
		assert.equal(1.4, rankFrame().scale)
		near(-100, holder().offset)
	end)
end)
