describe("ToastFx", function()
	local Fx

	local function near(expected, actual)
		assert.is_true(math.abs(expected - actual) < 1e-9, "expected " .. expected .. " got " .. tostring(actual))
	end

	before_each(function()
		Fx = LoadAddonFile("src/ToastFx.lua").ToastFx
	end)

	it("normalises the saved arrival", function()
		assert.equal("capture", Fx.arrival("capture"))
		assert.equal("vortex", Fx.arrival("vortex"))
		for _, bad in ipairs({ "gone", "", 3, true, {} }) do
			assert.equal("plain", Fx.arrival(bad))
		end
		assert.equal("plain", Fx.arrival(nil))
	end)
	it("steps through the arrivals and wraps", function()
		assert.same({ "plain", "capture", "reel", "trace", "vortex", "circle" }, Fx.ARRIVALS)
		assert.equal("capture", Fx.next("plain", 1))
		assert.equal("reel", Fx.next("capture", 1))
		assert.equal("trace", Fx.next("reel", 1))
		assert.equal("vortex", Fx.next("trace", 1))
		assert.equal("circle", Fx.next("vortex", 1))
		assert.equal("plain", Fx.next("circle", 1))
		assert.equal("circle", Fx.next("plain", -1))
		assert.equal("Circle and dive", Fx.name("circle"))
		assert.equal("Capture", Fx.name("capture"))
		assert.equal("Cast and reel", Fx.name("reel"))
		assert.equal("Trace and pull", Fx.name("trace"))
		assert.equal("Vortex", Fx.name("vortex"))
		assert.equal("Plain", Fx.name("gone"))
	end)
	it("reads a rank from a command argument", function()
		assert.equal(5, Fx.rank("5"))
		assert.equal(8, Fx.rank(8))
		for _, bad in ipairs({ "0", "9", "5.5", "abc", "", -1 }) do
			assert.is_nil(Fx.rank(bad))
		end
	end)
	it("scales Capture with rank", function()
		local p = Fx.capture(8)
		near(32, p.lights) near(0.25, p.launch) near(0.4, p.spread)
		near(1.1, p.glowPeak) near(106, p.glowSize)
		near(1.2, p.open) near(0.34, p.openTime) near(3.8, p.edge)
		near(24, p.embers) assert.is_true(p.innerGlow)
		assert.equal("capture", p.kind) assert.equal(8, p.rank)
		p = Fx.capture(2)
		near(8, p.lights) near(0.8, p.glowPeak) near(70, p.glowSize)
		near(0.9, p.open) near(0.46, p.openTime) assert.is_false(p.innerGlow)
		p = Fx.capture(1)
		near(4, p.lights) near(0.75, p.glowPeak) near(64, p.glowSize)
		near(0.85, p.open) near(0.48, p.openTime) near(3, p.embers) assert.is_false(p.innerGlow)
		assert.equal(1, p.rank)
	end)
	it("plays an arrival only when one is chosen, earned and nothing is showing", function()
		assert.equal("capture", Fx.plan("capture", 8, false).kind)
		assert.is_nil(Fx.plan("capture", 8, true))
		assert.equal("capture", Fx.plan("capture", 1, false).kind)
		assert.is_nil(Fx.plan("plain", 8, false))
		for _, kind in ipairs({ "reel", "trace", "vortex", "circle" }) do
			assert.equal(kind, Fx.plan(kind, 8, false).kind)
			assert.equal(kind, Fx.plan(kind, 1, false).kind)
			assert.is_nil(Fx.plan(kind, 8, true))
		end
		assert.is_nil(Fx.plan("gone", 8, false))
		assert.is_nil(Fx.plan("capture", nil, false))
	end)
	it("starts the hold when the bar is fully open", function()
		near(0.3, Fx.holdStart(nil))
		near(1.54, Fx.holdStart(Fx.capture(8)))
		near(1.54, Fx.capture(8).done)
		for _, kind in ipairs({ "capture", "reel", "trace", "vortex" }) do
			for rank = 2, 8 do
				local p = Fx[kind](rank)
				near(p.done, Fx.holdStart(p))
			end
		end
	end)
	it("counts motes by rank", function()
		local counts = {}
		for rank = 1, 8 do counts[rank] = (Fx.motes(rank)) end
		assert.same({ 1, 2, 3, 5, 7, 9, 12, 16 }, counts)
		assert.equal(1 / 3, select(2, Fx.motes(1)))
		assert.equal(1 / 3, select(2, Fx.motes(3)))
		assert.equal(1, select(2, Fx.motes(4)))
		assert.equal(0, (Fx.motes(nil)))
	end)
	local function fixed(v)
		return function() return v end
	end

	it("launches every light inside the plan's window", function()
		local p = Fx.capture(8)
		local lights = Fx.lights(p, math.random)
		assert.equal(32, #lights)
		for _, l in ipairs(lights) do
			assert.is_true(l.start >= 0.25 and l.start <= 0.65)
			assert.is_true(l.time >= 0.3 and l.time <= 0.5)
			assert.is_true(l.y >= -2 and l.y <= 56)
			assert.is_true(l.length >= 30 and l.length <= 116)
			assert.is_true(l.width >= 1 and l.width <= 3)
		end
	end)
	it("flies a light from the right edge into the emblem", function()
		local l = Fx.lights(Fx.capture(2), fixed(0))[1]
		assert.is_nil(Fx.lightAt(l, l.start - 0.01))
		local x, y = Fx.lightAt(l, l.start)
		near(336, x) near(l.y, y)
		x, y = Fx.lightAt(l, l.start + l.time)
		near(46, x) near(27, y)
		assert.is_nil(Fx.lightAt(l, l.start + l.time + 0.01))
		near(l.start + l.time, Fx.firstArrival({ l }))
	end)
	it("keeps the glow dark until the first light lands, then peaks and collapses", function()
		local p = Fx.capture(8)
		assert.is_nil(Fx.glowAt(p, 0.56, 0.5))
		local size, alpha = Fx.glowAt(p, 0.56, 0.57)
		assert.is_true(size < 60 and alpha > 0)
		size, alpha = Fx.glowAt(p, 0.56, p.glowPeak)
		near(106, size) near(1, alpha)
		assert.is_nil(Fx.glowAt(p, 0.56, p.open + 0.2))
	end)
	it("unrolls the bar between open and open + openTime", function()
		local p = Fx.capture(8)
		near(0, Fx.openAt(p, 1.19))
		near(1, Fx.openAt(p, 1.54))
		local mid = Fx.openAt(p, 1.37)
		assert.is_true(mid > 0 and mid < 1)
		near(1, Fx.openAt(nil, 0))
	end)
	it("sheds each ember as the edge passes it", function()
		local p = Fx.capture(8)
		local embers = Fx.embers(p, math.random)
		assert.equal(24, #embers)
		for _, e in ipairs(embers) do
			assert.is_true(e.x >= 60 and e.x <= 322)
			assert.is_true(e.born >= p.open and e.born <= p.open + p.openTime)
			assert.is_nil(Fx.emberAt(e, e.born - 0.01))
			assert.is_nil(Fx.emberAt(e, e.born + e.time + 0.01))
			assert.is_not_nil(Fx.emberAt(e, e.born + e.time / 2))
		end
	end)
	it("places motes inside the bar's width, and over the left third at low ranks", function()
		assert.equal(1, #Fx.moteList(1, math.random))
		assert.equal(0, #Fx.moteList(nil, math.random))
		for _, m in ipairs(Fx.moteList(3, math.random)) do
			assert.is_true(m.x >= 0 and m.x <= 110)
		end
		local m = Fx.moteList(8, fixed(0.5))[1]
		assert.is_true(m.time >= 4 and m.time <= 7)
		local _, y0 = Fx.moteAt(m, 0)
		local _, y1 = Fx.moteAt(m, 1)
		assert.is_true(y1 < y0)
		local _, _, alpha = Fx.moteAt(m, 0)
		assert.is_true(alpha >= 0 and alpha <= 0.75)
	end)

	it("scales the bare emblem in, and takes it away once the bar is open", function()
		local p = Fx.capture(8)
		assert.is_nil(Fx.ghostAt(p, 0))
		local scale, alpha = Fx.ghostAt(p, 0.15)
		near(0.5, scale) near(0.5, alpha)
		scale, alpha = Fx.ghostAt(p, 1)
		near(1, scale) near(1, alpha)
		assert.is_not_nil(Fx.ghostAt(p, 1.5))
		assert.is_nil(Fx.ghostAt(p, 1.55))
	end)

	it("flares the emblem's white core with the glow", function()
		local p = Fx.capture(8)
		assert.is_nil(Fx.flareAt(p, 0.56, 0.5))
		local size, alpha = Fx.flareAt(p, 0.56, p.glowPeak)
		near(53, size) near(0.8, alpha)
		assert.is_nil(Fx.flareAt(p, 0.56, p.open + 0.2))
	end)

	it("runs the bright edge along the bar while it unrolls", function()
		local p = Fx.capture(8)
		assert.is_nil(Fx.edgeAt(p, 1.2))
		local x, width = Fx.edgeAt(p, 1.37)
		near(330 * Fx.openAt(p, 1.37), x) near(3.8, width)
		assert.is_nil(Fx.edgeAt(p, 1.55))
	end)

	it("glows the inside edge once after the bar is open, from rank 7", function()
		local p = Fx.capture(8)
		assert.is_nil(Fx.innerAt(p, 1.37))
		assert.is_nil(Fx.innerAt(p, 1.53))
		near(0, Fx.innerAt(p, 1.54))
		near(1, Fx.innerAt(p, 1.64))
		near(0.5, Fx.innerAt(p, 1.79))
		near(0, Fx.innerAt(p, 1.94))
		assert.is_nil(Fx.innerAt(p, 1.95))
		local low = Fx.capture(6)
		assert.is_nil(Fx.innerAt(low, low.open + low.openTime + 0.1))
	end)

	it("births each ember when the edge reaches it", function()
		for _, rank in ipairs({ 2, 5, 8 }) do
			local p = Fx.capture(rank)
			for _, e in ipairs(Fx.embers(p, math.random)) do
				local x = Fx.edgeAt(p, e.born)
				assert.is_true(math.abs(x - e.x) <= 1, "edge at " .. tostring(x) .. " ember at " .. e.x)
			end
		end
	end)

	it("gives the glow time to swell when every light is slow", function()
		local p = Fx.capture(2)
		local early = Fx.glowAt(p, 0.85, 0.72)
		local late = Fx.glowAt(p, 0.85, 0.78)
		assert.is_not_nil(early)
		assert.is_true(late > early)
		near(70, (Fx.glowAt(p, 0.85, p.glowPeak)))
	end)

	local function sequence(...)
		local values, i = { ... }, 0
		return function()
			i = i % #values + 1
			return values[i]
		end
	end

	it("draws Capture's lights from the same random numbers in the same order", function()
		local l = Fx.lights(Fx.capture(3), sequence(0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 0.15))
		near(0.25 + 0.1 * 0.15, l[1].start) near(0.3 + 0.2 * 0.2, l[1].time) near(-2 + 0.3 * 58, l[1].y)
		near(30 + 0.4 * 41, l[1].length) near(1 + 0.5 * 0.75, l[1].width)
		near(0.25 + 0.6 * 0.15, l[2].start) near(1 + 0.15 * 0.75, l[2].width)
		assert.is_nil(l[1].x0) assert.is_nil(l[1].bend)
	end)

	describe("Cast and reel", function()
		it("scales with rank", function()
			local p = Fx.reel(8)
			near(0.2, p.open) near(0.38, p.openTime) near(3.8, p.edge) near(16, p.embers)
			near(0.61, p.back) near(1.05, p.hit) near(1.05, p.done) near(54, p.tile)
			near(322, p.sparks[1].x) near(0.53, p.sparks[1].at) near(76, p.sparks[1].size)
			near(31, p.sparks[2].x) near(1.05, p.sparks[2].at) near(140, p.sparks[2].size)
			near(1.05, p.ring.at) near(0.28, p.wash.peak) assert.equal(13, #Fx.lights(p, math.random))
			near(0.2, p.emblemIn) assert.equal("reel", p.kind) assert.is_falsy(p.linear) assert.is_false(p.innerGlow)
			near(27, p.sparks[1].y) near(0.4, p.sparks[1].time) near(27, p.sparks[2].y) near(0.55, p.sparks[2].time)
			assert.is_nil(p.tracer) assert.is_nil(p.arcs) assert.is_nil(p.glowSize)
			p = Fx.reel(2)
			near(0.47, p.openTime) near(0.70, p.back) near(1.14, p.hit)
			assert.is_nil(p.ring) assert.is_nil(p.wash) assert.equal(1, #Fx.lights(p, math.random))
			near(0.16, Fx.reel(7).wash.peak)
			p = Fx.reel(1)
			assert.equal(1, #Fx.lights(p, math.random)) near(0.485, p.openTime) near(2, p.embers)
			near(27, p.sparks[1].size) near(56, p.sparks[2].size) assert.is_nil(p.ring) assert.is_nil(p.wash)
			assert.is_nil(Fx.reel(4).ring) near(Fx.reel(5).hit, Fx.reel(5).ring.at) assert.is_nil(Fx.reel(6).wash)
		end)
	end)

	describe("Trace and pull", function()
		it("scales with rank", function()
			local p = Fx.trace(8)
			near(0.46, p.openTime) near(0.71, p.back) near(1.15, p.hit) near(1.15, p.done)
			near(96.96, p.tracer.length) near(0.46, p.tracer.time)
			near(0.63, p.sparks[1].at) near(86, p.sparks[1].size) near(140, p.sparks[2].size)
			assert.is_true(p.linear) assert.is_true(p.innerGlow) assert.is_nil(p.edge) near(0, p.embers)
			assert.is_false(Fx.trace(6).innerGlow) assert.is_nil(Fx.trace(4).ring)
			near(0.2, p.open) near(54, p.tile) near(0.2, p.emblemIn) near(1.15, p.ring.at) assert.is_nil(p.wash)
			assert.equal(13, #Fx.lights(p, math.random))
			p = Fx.trace(1)
			assert.equal(1, #Fx.lights(p, math.random)) near(0.6, p.openTime) near(0.11 * 303, p.tracer.length)
			assert.is_nil(p.ring) assert.is_false(p.innerGlow)
		end)
	end)

	describe("Vortex", function()
		it("scales with rank", function()
			local p = Fx.vortex(8)
			near(0.45, p.emblemIn) near(1.04, p.open) near(0.38, p.openTime) near(1.42, p.done)
			assert.equal(4, p.arcs) near(0.7, p.turn) near(0.98, p.arcAlpha)
			near(0.94, p.sparks[1].at) near(116, p.sparks[1].size) assert.equal(24, #Fx.lights(p, math.random))
			p = Fx.vortex(2)
			assert.equal(2, p.arcs) near(2.5, p.turn) near(0.47, p.arcAlpha) assert.is_nil(p.sparks[1])
			assert.equal(3, Fx.vortex(5).arcs)
			p = Fx.vortex(8)
			near(31, p.sparks[1].x) near(27, p.sparks[1].y) near(0.55, p.sparks[1].time) assert.is_nil(p.sparks[2])
			near(3.8, p.edge) near(16, p.embers) assert.is_nil(p.tile) assert.is_nil(p.back) assert.is_nil(p.hit)
			assert.is_nil(p.ring) assert.is_nil(p.wash) assert.is_nil(p.tracer) assert.is_false(p.innerGlow)
			assert.equal(3, Fx.vortex(6).arcs) assert.equal(4, Fx.vortex(7).arcs)
			p = Fx.vortex(1)
			assert.equal(2, p.arcs) near(3, p.lights) near(2.8, p.turn) near(0.385, p.arcAlpha) assert.same({}, p.sparks)
			assert.same({}, Fx.vortex(3).sparks) assert.is_not_nil(Fx.vortex(4).sparks[1])
		end)
	end)

	describe("Circle and dive", function()
		local function still()
			return 0.5
		end

		it("scales with rank", function()
			local p = Fx.circle(8)
			assert.equal("circle", p.kind) assert.equal(6, p.souls)
			near(0.2, p.launch) near(0.45, p.spread) near(0.5, p.join) near(21, p.orbit) near(5.2, p.spin)
			near(1.63, p.dive) near(0.3, p.diveTime) near(7, p.diveSpin)
			near(0.3, p.emblemIn) near(0.7, p.glowFrom) near(1.93, p.glowPeak) near(110, p.glowSize)
			near(1.98, p.open) near(0.34, p.openTime) near(2.32, p.done)
			near(3.8, p.edge) near(16, p.embers) near(0, p.lights) assert.is_true(p.innerGlow)
			near(31, p.sparks[1].x) near(27, p.sparks[1].y) near(1.93, p.sparks[1].at)
			near(0.55, p.sparks[1].time) near(140, p.sparks[1].size)
			near(1.93, p.ring.at)
			assert.is_nil(p.tile) assert.is_nil(p.arcs) assert.is_nil(p.wash) assert.is_nil(p.tracer)
			p = Fx.circle(1)
			assert.equal(3, p.souls) near(1.21, p.dive) near(1.51, p.glowPeak) near(68, p.glowSize)
			near(1.56, p.open) near(0.48, p.openTime) near(2, p.embers) near(56, p.sparks[1].size)
			assert.is_nil(p.ring) assert.is_false(p.innerGlow)
			local counts = {}
			for r = 1, 8 do
				counts[r] = Fx.circle(r).souls
			end
			assert.same({ 3, 3, 3, 4, 4, 5, 5, 6 }, counts)
			assert.is_nil(Fx.circle(4).ring) assert.is_not_nil(Fx.circle(5).ring)
			assert.is_false(Fx.circle(6).innerGlow) assert.is_true(Fx.circle(7).innerGlow)
		end)

		it("launches the souls in order from beyond the bar's right end", function()
			local p = Fx.circle(8)
			local souls = Fx.souls(p, still)
			assert.equal(6, #souls)
			for i, soul in ipairs(souls) do
				assert.equal(i, soul.index)
				near(0.2 + (i - 1) / 6 * 0.45, soul.start)
				near(360, soul.x0) near(27, soul.y0) near(12, math.abs(soul.bend))
				assert.is_nil(Fx.soulAt(p, soul, soul.start - 0.01))
				local x, y, depth, alpha = Fx.soulAt(p, soul, soul.start)
				near(360, x) near(27, y) near(0, depth) near(0, alpha)
			end
			assert.same({}, Fx.souls(Fx.capture(8), still))
			assert.same({}, Fx.lights(p, still))
		end)

		it("holds the souls evenly spaced on a ring around the emblem", function()
			for _, rank in ipairs({ 1, 5, 8 }) do
				local p = Fx.circle(rank)
				local souls = Fx.souls(p, math.random)
				local t = p.dive - 0.01
				local angles = {}
				for i, soul in ipairs(souls) do
					local x, y, _, alpha = Fx.soulAt(p, soul, t)
					near(21, math.sqrt((x - 31) ^ 2 + (y - 27) ^ 2))
					near(1, alpha)
					angles[i] = math.atan2(y - 27, x - 31)
				end
				for i = 2, #souls do
					near(2 * math.pi / #souls, (angles[i] - angles[i - 1]) % (2 * math.pi))
				end
			end
		end)

		it("turns the ring anticlockwise on screen, brighter along the bottom", function()
			local p = Fx.circle(8)
			local soul = Fx.souls(p, still)[1]
			local x0, y0 = Fx.soulAt(p, soul, 1.2)
			local x1, y1 = Fx.soulAt(p, soul, 1.21)
			local turned = (math.atan2(y1 - 27, x1 - 31) - math.atan2(y0 - 27, x0 - 31) + math.pi) % (2 * math.pi) - math.pi
			near(-0.052, turned)
			for t = 1.1, 1.6, 0.05 do
				local _, y, depth = Fx.soulAt(p, soul, t)
				near((y - 27) / 21, depth)
			end
		end)

		it("dives every soul into the emblem and takes them away on landing", function()
			local p = Fx.circle(5)
			local land = p.dive + p.diveTime
			for _, soul in ipairs(Fx.souls(p, math.random)) do
				local x, y = Fx.soulAt(p, soul, p.dive + p.diveTime / 2)
				near(21 / 4, math.sqrt((x - 31) ^ 2 + (y - 27) ^ 2))
				local alpha
				x, y, _, alpha = Fx.soulAt(p, soul, land)
				near(31, x) near(27, y) near(0, alpha)
				assert.is_nil(Fx.soulAt(p, soul, land + 0.001))
			end
			near(land, p.glowPeak)
		end)

		it("swells the glow from 0.7 to the landing, with no white core and no ghost after opening", function()
			local p = Fx.circle(8)
			assert.is_nil(Fx.glowAt(p, 0, 0.69))
			local size, alpha = Fx.glowAt(p, 0, 0.7)
			near(44, size) near(0, alpha)
			size, alpha = Fx.glowAt(p, 0, p.glowPeak)
			near(110, size) near(1, alpha)
			assert.is_nil(Fx.glowAt(p, 0, p.open + 0.16))
			assert.is_nil(Fx.flareAt(p, 0, 1.5))
			near(1, Fx.alphaAt(p, 0.1))
			local scale = Fx.ghostAt(p, 0.15)
			near(0.5, scale)
			assert.is_nil(Fx.revealAt(p, p.open))
			near(330, Fx.revealAt(p, p.done))
			near(p.done, Fx.holdStart(p))
		end)

		it("turns a picture that faces right toward where it is flying", function()
			near(0, Fx.heading(0, 0, 5, 0))
			near(math.pi, Fx.heading(5, 0, 0, 0))
			near(math.pi / 2, Fx.heading(0, 5, 0, 0))
			near(-math.pi / 2, Fx.heading(0, 0, 0, 5))
		end)
	end)

	describe("shared motion", function()
		it("fades the tile in, and leaves Capture's emblem to the ghost", function()
			local reel = Fx.reel(8)
			near(0, Fx.alphaAt(reel, 0)) near(0.5, Fx.alphaAt(reel, 0.1)) near(1, Fx.alphaAt(reel, 1))
			near(1, Fx.alphaAt(Fx.capture(8), 0.1)) near(1, Fx.alphaAt(nil, 0))
		end)

		it("reveals the bar from the tile or from nothing", function()
			local reel, capture = Fx.reel(8), Fx.capture(8)
			near(54, Fx.revealAt(reel, 0))
			near(330, Fx.revealAt(reel, reel.open + reel.openTime))
			near(54 + 276 * Fx.openAt(reel, 0.4), Fx.revealAt(reel, 0.4))
			assert.is_nil(Fx.revealAt(capture, 0))
			near(330 * Fx.openAt(capture, 1.37), Fx.revealAt(capture, 1.37))
			near(330, Fx.revealAt(nil, 0))
		end)

		it("opens Trace and pull at an even pace", function()
			local p = Fx.trace(8)
			near(0, Fx.openAt(p, p.open))
			near(0.5, Fx.openAt(p, p.open + p.openTime / 2))
			near(0.25, Fx.openAt(p, p.open + p.openTime / 4))
			near(1, Fx.openAt(p, p.open + p.openTime))
			assert.is_true(Fx.openAt(Fx.reel(8), 0.2 + 0.19) > 0.5)
		end)

		it("leaves out the parts a plan does not have", function()
			local trace, reel = Fx.trace(8), Fx.reel(8)
			assert.is_nil(Fx.edgeAt(trace, trace.open + trace.openTime / 2))
			assert.is_nil(Fx.ghostAt(reel, 0.1))
			assert.is_nil(Fx.glowAt(reel, 0, 0.3))
			assert.is_nil(Fx.flareAt(reel, 0, 0.3))
			assert.is_nil(Fx.glowAt(Fx.vortex(8), 0, 1))
			assert.is_nil(Fx.tracerAt(reel, 0.3))
			assert.is_nil(Fx.ringAt(Fx.capture(8), 1))
			assert.is_nil(Fx.washAt(Fx.trace(8), 1.2))
			assert.is_nil(Fx.sparkAt(Fx.capture(8), 1, 1))
			assert.is_nil(Fx.sparkAt(Fx.vortex(3), 1, 0.8))
			assert.is_nil(Fx.arcsAt(reel, 1))
			near(Fx.reel(2).back + 0.45, Fx.firstArrival(Fx.lights(Fx.reel(2), fixed(0.5))))
		end)

		it("runs the edge along the tile's reveal", function()
			local p = Fx.reel(8)
			local x, width = Fx.edgeAt(p, 0.4)
			near(Fx.revealAt(p, 0.4), x) near(3.8, width)
			assert.is_nil(Fx.edgeAt(p, 0.2))
			assert.is_nil(Fx.edgeAt(p, p.open + p.openTime))
		end)

		it("reels the soul back from the right end into the emblem on a bent path", function()
			local p = Fx.reel(8)
			local soul = Fx.lights(p, fixed(0.25))[1]
			near(p.back, soul.start) near(0.45, soul.time)
			near(40 + 72, soul.length) near(2 + 2.8, soul.width)
			local x, y = Fx.lightAt(soul, p.back)
			near(324, x) near(27, y)
			x, y = Fx.lightAt(soul, p.back + soul.time)
			near(34, x) near(27, y)
			local _, mid = Fx.lightAt(soul, p.back + soul.time / 2)
			assert.is_true(math.abs(mid - 27) > 5)
			local _, other = Fx.lightAt(Fx.lights(p, fixed(0.75))[1], p.back + soul.time / 2)
			assert.is_true(mid < 27 and other > 27)
		end)

		it("sends followers after the soul", function()
			local p = Fx.trace(8)
			local lights = Fx.lights(p, math.random)
			for i = 2, #lights do
				local l = lights[i]
				assert.is_true(l.start >= p.back and l.start <= p.back + 0.15)
				assert.is_true(l.time >= 0.35 and l.time <= 0.5)
				assert.is_true(l.y >= 4 and l.y <= 50)
				assert.is_true(l.length >= 20 and l.length <= 70)
				near(1, l.width)
				near(330, l.x0) assert.is_true(l.inside) assert.is_nil(l.bend)
			end
			local follower = Fx.lights(p, fixed(0))[2]
			local x, y = Fx.lightAt(follower, follower.start + follower.time)
			near(46, x) near(27, y)
		end)

		it("swirls Vortex's lights in on curves before the bar opens", function()
			local p = Fx.vortex(8)
			for _, l in ipairs(Fx.lights(p, math.random)) do
				assert.is_true(l.start >= 0.25 and l.start <= 0.25 + 0.34 + 1e-9)
				assert.is_true(l.time >= 0.35 and l.time <= 0.5)
				assert.is_true(l.y >= 2 and l.y <= 52)
				assert.is_true(math.abs(l.bend) >= 16 and math.abs(l.bend) <= 20)
				assert.is_true(l.length >= 26 and l.length <= 96)
				assert.is_true(l.width >= 1 and l.width <= 2.6)
				assert.is_falsy(l.inside)
			end
			local l = Fx.lights(p, fixed(0))[1]
			near(-16, l.bend) near(0.25, l.start) near(0.35, l.time) near(2, l.y) near(26, l.length) near(1, l.width)
			l = Fx.lights(p, fixed(1))[1]
			near(20, l.bend) near(0.44, l.start) near(0.5, l.time) near(52, l.y) near(96, l.length) near(2.6, l.width)
			local x, y = Fx.lightAt(l, l.start + l.time)
			near(46, x) near(27, y)
		end)

		it("lands every Vortex light before the emblem flares and the bar unrolls", function()
			math.randomseed(7)
			for rank = 2, 8 do
				local p = Fx.vortex(rank)
				for _ = 1, 50 do
					for _, l in ipairs(Fx.lights(p, math.random)) do
						assert.is_true(l.start >= 0.25, rank .. " starts at " .. l.start)
						assert.is_true(l.start + l.time <= p.open - 0.1 + 1e-9, rank .. " lands at " .. (l.start + l.time))
					end
				end
			end
		end)

		local function keptInside(light)
			local reached = false
			local steps = 200
			for i = 0, steps do
				local t = light.start + light.time * i / steps
				local x, _, _, length = Fx.lightAt(light, t)
				if x then
					assert.is_true(length >= 1)
					assert.is_true(x + length <= 330 + 1e-9, "right end at " .. (x + length))
					if math.abs(length - light.length) < 1e-9 then
						reached = true
					end
				end
			end
			assert.is_true(reached, "never drawn at full length")
		end

		it("keeps the returning soul and its followers inside the open bar", function()
			for _, seed in ipairs({ 0, 0.5, 1 }) do
				local lights = Fx.lights(Fx.reel(8), fixed(seed))
				assert.is_true(lights[1].inside)
				keptInside(lights[1])
				keptInside(lights[2])
			end
			local soul = Fx.lights(Fx.reel(8), fixed(0.5))[1]
			local length = select(4, Fx.lightAt(soul, soul.start + 0.01))
			assert.is_true(length < soul.length)
			local follower = Fx.lights(Fx.trace(8), fixed(0.5))[2]
			assert.is_nil(Fx.lightAt(follower, follower.start))
		end)

		it("draws Capture's lights at their full length all the way in", function()
			for _, l in ipairs(Fx.lights(Fx.capture(8), math.random)) do
				for i = 0, 20 do
					local x, _, _, length = Fx.lightAt(l, math.min(l.start + l.time, l.start + l.time * i / 20))
					assert.is_not_nil(x)
					near(l.length, length)
				end
			end
		end)

		it("sheds embers where the tile's reveal passes them, and none without embers", function()
			for _, p in ipairs({ Fx.reel(8), Fx.reel(3), Fx.vortex(8) }) do
				local embers = Fx.embers(p, math.random)
				assert.equal(p.embers, #embers)
				for _, e in ipairs(embers) do
					local width = Fx.revealAt(p, e.born)
					assert.is_true(math.abs(width - e.x) < 1e-6, "reveal at " .. tostring(width) .. " ember at " .. e.x)
				end
			end
			assert.same({}, Fx.embers(Fx.trace(8), math.random))
		end)

		it("flashes each spark inside its window", function()
			local p = Fx.reel(8)
			local s = p.sparks[2]
			assert.is_nil(Fx.sparkAt(p, 2, s.at - 0.01))
			assert.is_nil(Fx.sparkAt(p, 2, s.at + 0.56))
			assert.is_nil(Fx.sparkAt(p, 3, s.at))
			local x, y, size, alpha = Fx.sparkAt(p, 2, s.at)
			near(31, x) near(27, y) near(28, size) near(0, alpha)
			size, alpha = select(3, Fx.sparkAt(p, 2, s.at + 0.15 * 0.55))
			near(140 * 0.32, size) near(0.95, alpha)
			size, alpha = select(3, Fx.sparkAt(p, 2, s.at + 0.55))
			near(140, size) near(0, alpha)
			x, y = Fx.sparkAt(p, 1, p.sparks[1].at + 0.2)
			near(322, x) near(27, y)
		end)

		it("widens the ring and fades it", function()
			local p = Fx.reel(8)
			assert.is_nil(Fx.ringAt(p, p.hit - 0.01))
			assert.is_nil(Fx.ringAt(p, p.hit + 0.71))
			local size, alpha = Fx.ringAt(p, p.hit)
			near(30, size) near(0.9, alpha)
			size, alpha = Fx.ringAt(p, p.hit + 0.35)
			near(145, size) near(0.45, alpha)
			size, alpha = Fx.ringAt(p, p.hit + 0.7)
			near(260, size) near(0, alpha)
			assert.is_nil(Fx.ringAt(Fx.reel(4), 1.1))
		end)

		it("washes the bar once", function()
			local p = Fx.reel(8)
			assert.is_nil(Fx.washAt(p, p.hit - 0.01))
			assert.is_nil(Fx.washAt(p, p.hit + 0.61))
			near(0, Fx.washAt(p, p.hit))
			near(0.28, Fx.washAt(p, p.hit + 0.072))
			near(0.14, Fx.washAt(p, p.hit + 0.072 + 0.264))
			near(0, Fx.washAt(p, p.hit + 0.6))
		end)

		it("runs the tracer ahead of the fill while the bar opens", function()
			local p = Fx.trace(8)
			local time, L = p.tracer.time, p.tracer.length
			near(p.openTime, time)
			assert.is_nil(Fx.tracerAt(p, p.open - 0.01))
			assert.is_nil(Fx.tracerAt(p, p.open))
			assert.is_nil(Fx.tracerAt(p, p.open + time))
			assert.is_nil(Fx.tracerAt(p, p.open + time + 0.01))
			local t = p.open + time * 0.5
			local head, length, alpha = Fx.tracerAt(p, t)
			near(54 + (276 + L) * 0.5, head) near(L, length) near(1, alpha)
			assert.is_true(head > Fx.revealAt(p, t))
			head, length = Fx.tracerAt(p, p.open + time * 0.1)
			near(54 + (276 + L) * 0.1, head) near((276 + L) * 0.1, length)
			for i = 1, 99 do
				head, length = Fx.tracerAt(p, p.open + time * i / 100)
				if head then
					assert.is_true(head <= 330 + 1e-9)
					assert.is_true(length >= 1 and length <= L + 1e-9)
					assert.is_true(head - length >= 54 - 1e-9)
				end
			end
			head, length = Fx.tracerAt(p, p.open + time * 0.95)
			near(330, head) near(330 - (54 + (276 + L) * 0.95 - L), length)
		end)

		it("turns Vortex's arcs and fades them in with the emblem", function()
			local p = Fx.vortex(8)
			local count, angle, alpha = Fx.arcsAt(p, 0.7)
			assert.equal(4, count) near(-2 * math.pi, angle) near(0.98, alpha)
			count, angle, alpha = Fx.arcsAt(p, 0)
			assert.equal(4, count) near(0, angle) near(0, alpha)
			alpha = select(3, Fx.arcsAt(p, 0.225))
			near(0.49, alpha)
			assert.is_not_nil(Fx.arcsAt(p, 10))
			assert.is_nil(Fx.arcsAt(p, -0.01))
			assert.is_nil(Fx.arcsAt(Fx.capture(8), 1))
		end)
	end)

	describe("the bounty arrival", function()
		local function seq(values)
			local i = 0
			return function()
				i = i % #values + 1
				return values[i]
			end
		end

		it("is not one of the arrivals a player can choose", function()
			for _, id in ipairs(Fx.ARRIVALS) do
				assert.is_not.equal("bounty", id)
			end
			assert.equal("plain", Fx.arrival("bounty"))
			assert.is_nil(Fx.plan("bounty", 8, false))
		end)

		it("builds the claimer's plan the same at every rank, with every part", function()
			local p = Fx.bounty("claimer")
			assert.equal("bounty", p.kind)
			assert.equal(8, p.rank)
			assert.equal(24, p.lights)
			near(0.25, p.emblemIn)
			near(0.85, p.glowPeak) near(96, p.glowSize)
			near(0.95, p.open) near(0.4, p.openTime) near(1.35, p.done)
			near(3.8, p.edge)
			assert.equal(12, p.embers)
			assert.is_true(p.innerGlow)
			assert.same({ at = 0.9, drop = 0.16, from = 3, size = 46, rest = 0.5, pulse = 0.15 }, p.seal)
			assert.same({ { x = 31, y = 27, at = 0.9, time = 0.55, size = 110 } }, p.sparks)
			near(0.9, p.ring.at)
			near(1.08, p.echo.at) near(0.9, p.echo.time)
			assert.same({ at = 0.9, peak = 0.34, time = 1.8 }, p.wash)
			assert.equal(28, p.rain.count) near(1.35, p.rain.from) near(5, p.rain.over)
			near(5.5, p.hold)
			assert.is_nil(p.arcs) assert.is_nil(p.tracer) assert.is_nil(p.tile)
			assert.same(p, Fx.bounty("claimer"))
			assert.same(p, Fx.bounty())
			assert.same(p, Fx.bounty("witness"))
		end)

		it("builds a lighter plan for the poster", function()
			local p = Fx.bounty("poster")
			assert.equal("bounty", p.kind)
			assert.equal(8, p.lights)
			near(0.65, p.glowPeak) near(70, p.glowSize)
			near(0.75, p.open) near(1.15, p.done)
			near(2.4, p.edge)
			assert.equal(6, p.embers)
			assert.is_false(p.innerGlow)
			assert.same({ at = 0.7, drop = 0.16, from = 3, size = 46, rest = 0.35, pulse = 0 }, p.seal)
			assert.same({ { x = 31, y = 27, at = 0.7, time = 0.55, size = 70 } }, p.sparks)
			near(0.7, p.ring.at)
			assert.is_nil(p.echo)
			assert.same({ at = 0.7, peak = 0.18, time = 0.8 }, p.wash)
			assert.is_nil(p.rain)
			near(4, p.hold)
		end)

		it("holds the claimer's popup longer than any other", function()
			near(4, Fx.holdTime(nil))
			near(4, Fx.holdTime(Fx.capture(8)))
			near(4, Fx.holdTime(Fx.bounty("poster")))
			near(5.5, Fx.holdTime(Fx.bounty("claimer")))
			near(1.35, Fx.holdStart(Fx.bounty("claimer")))
		end)

		it("lands every light in the emblem by the stamp", function()
			for _, role in ipairs({ "claimer", "poster" }) do
				local p = Fx.bounty(role)
				for _, random in ipairs({ seq({ 0 }), seq({ 0.999 }), seq({ 0.2, 0.9, 0.4 }) }) do
					local lights = Fx.lights(p, random)
					assert.equal(p.lights, #lights)
					for _, light in ipairs(lights) do
						assert.is_true(light.start >= 0.15)
						assert.is_true(light.start + light.time <= p.seal.at + 1e-9)
					end
				end
			end
		end)

		it("opens from behind the bare emblem like Capture", function()
			local p = Fx.bounty("claimer")
			near(1, Fx.alphaAt(p, 0))
			assert.is_nil(Fx.revealAt(p, 0.9))
			near(330, Fx.revealAt(p, 1.35))
			local scale, alpha = Fx.ghostAt(p, 0.125)
			near(0.5, scale) near(0.5, alpha)
			assert.is_nil(Fx.ghostAt(p, 1.35))
			local x, width = Fx.edgeAt(p, 1.15)
			near(330 * 0.75, x) near(3.8, width)
			local size, bright = Fx.glowAt(p, 0.45, 0.85)
			near(96, size) near(1, bright)
			near(1, Fx.innerAt(p, 1.45))
			assert.is_nil(Fx.innerAt(Fx.bounty("poster"), 1.25))
		end)

		it("drops the seal onto the emblem, flashes, then leaves it smouldering", function()
			local p = Fx.bounty("claimer")
			assert.is_nil(Fx.sealAt(p, 0.73))
			local size, alpha = Fx.sealAt(p, p.seal.at - p.seal.drop)
			near(138, size) near(0, alpha)
			size, alpha = Fx.sealAt(p, 0.82)
			near(46 * 2.5, size) near(0.5, alpha)
			size, alpha = Fx.sealAt(p, 0.9)
			near(46, size) near(1, alpha)
			size, alpha = Fx.sealAt(p, 1.2)
			near(46, size) near(0.75 + 0.075 * math.sin(2 * math.pi * 0.3 / 1.6), alpha)
			size, alpha = Fx.sealAt(p, 2.5)
			near(46, size) near(0.5, alpha)
			near(0.65, select(2, Fx.sealAt(p, 2.9)))
			near(0.35, select(2, Fx.sealAt(p, 3.7)))
			assert.is_not_nil(Fx.sealAt(p, 60))
			assert.is_nil(Fx.sealAt(Fx.capture(8), 1))
		end)

		it("keeps the poster's seal steady", function()
			local p = Fx.bounty("poster")
			near(1, select(2, Fx.sealAt(p, 0.7)))
			near(0.35, select(2, Fx.sealAt(p, 1.7)))
			near(0.35, select(2, Fx.sealAt(p, 2.7)))
		end)

		it("sends two rings from the stamp, the second slower", function()
			local p = Fx.bounty("claimer")
			assert.is_nil(Fx.ringAt(p, 0.89))
			local size, alpha = Fx.ringAt(p, 0.9)
			near(30, size) near(0.9, alpha)
			size, alpha = Fx.ringAt(p, 1.25, 1)
			near(145, size) near(0.45, alpha)
			assert.is_nil(Fx.ringAt(p, 1.61))
			assert.is_nil(Fx.ringAt(p, 1.07, 2))
			size, alpha = Fx.ringAt(p, 1.08, 2)
			near(30, size) near(0.9, alpha)
			size, alpha = Fx.ringAt(p, 1.53, 2)
			near(145, size) near(0.45, alpha)
			assert.is_nil(Fx.ringAt(p, 1.99, 2))
			assert.is_nil(Fx.ringAt(Fx.bounty("poster"), 1, 2))
			assert.is_not_nil(Fx.ringAt(Fx.bounty("poster"), 1, 1))
			assert.is_nil(Fx.ringAt(Fx.reel(8), Fx.reel(8).hit + 0.1, 2))
		end)

		it("washes the bar for longer than Cast and reel does", function()
			local p = Fx.bounty("claimer")
			assert.is_nil(Fx.washAt(p, 0.89))
			near(0.34, Fx.washAt(p, 0.9 + 1.8 * 0.12))
			near(0.17, Fx.washAt(p, 0.9 + 1.8 * 0.56))
			assert.is_nil(Fx.washAt(p, 2.71))
			local q = Fx.bounty("poster")
			near(0.18, Fx.washAt(q, 0.7 + 0.8 * 0.12))
			assert.is_nil(Fx.washAt(q, 1.51))
		end)

		it("flares the emblem white at the stamp", function()
			local p = Fx.bounty("claimer")
			assert.is_nil(Fx.sparkAt(p, 1, 0.89))
			local x, y, size, alpha = Fx.sparkAt(p, 1, 0.9 + 0.55 * 0.15)
			near(31, x) near(27, y) near(110 * 0.32, size) near(0.95, alpha)
			assert.is_nil(Fx.sparkAt(p, 2, 1))
		end)

		it("sheds embers from the edge, then rains them through the hold", function()
			local p = Fx.bounty("claimer")
			local embers = Fx.embers(p, seq({ 0.5 }))
			assert.equal(40, #embers)
			for i = 1, 12 do
				assert.is_true(embers[i].born >= p.open and embers[i].born <= p.done)
				assert.is_true(embers[i].dx < 0)
			end
			local rain = embers[13]
			near(8 + 157, rain.x) near(-4, rain.y) near(0, rain.dx) near(52, rain.dy) near(1.2, rain.time)
			near(1.35 + 2.5, rain.born)
			local first, last = Fx.embers(p, seq({ 0 })), Fx.embers(p, seq({ 0.999 }))
			for i = 13, 40 do
				near(1.35, first[i].born)
				assert.is_true(last[i].born < 6.35)
				assert.is_true(last[i].born + last[i].time < Fx.holdStart(p) + Fx.holdTime(p) + 0.5 + 1)
				assert.is_true(first[i].dy > 0 and last[i].dy > 0)
				assert.is_true(first[i].x >= 8 and last[i].x <= 322)
			end
			local x, y, alpha = Fx.emberAt(rain, rain.born + 0.6)
			near(165, x) near(-4 + 26, y) near(0.5, alpha)
			assert.equal(6, #Fx.embers(Fx.bounty("poster"), seq({ 0.5 })))
		end)
	end)
end)
