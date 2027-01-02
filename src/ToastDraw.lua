local addonName, ns = ...

local ToastDraw = {}
ns.ToastDraw = ToastDraw

local HEIGHT = 54
local EMBLEM_X, EMBLEM_Y, EMBLEM_SIZE = 31, 27, 38
local LIGHTS, EMBERS, MOTES = 32, 40, 16
local EMBER_SIZE, SPOT_SPREAD = 4, 2
local EDGE_SPAN, CORE_SPAN = 26 / 5, 8 / 5
local HEAD_LENGTH = 0.25
local INNER_WIDTH = 10
local LIGHT_TOP, LIGHT_BOTTOM = 29 / 64, 35 / 64
local EDGE_LEFT, EDGE_RIGHT, EDGE_CORE = 19 / 64, 45 / 64, 34 / 64
local CORE_LEFT, CORE_RIGHT = 30 / 64, 38 / 64
local SPARKS, TRACERS, ARCS = 2, 2, 4
local ARC_SIZE, RING_SPAN = 50, 64 / 56
local SEAL_SPAN = 64 / 56
local TRACER_HEIGHT = 2
local TRACER_ROWS = { 0.5, HEIGHT - 0.5 }
local SOULS, TRAIL = 6, 8
local SKULL_SIZE, SOUL_GLOW, SOUL_GLOW_ALPHA = 12, 20, 0.55
local SOUL_NEAR, SOUL_DEPTH, SOUL_DIM, SOUL_LIT = 0.8, 0.25, 0.72, 0.28
local TRAIL_STEP, TRAIL_SIZE, TRAIL_MAX, TRAIL_ALPHA, TRAIL_REACH = 0.02, 10, 26, 0.75, 1.6

local function path(file)
	return "Interface\\AddOns\\" .. addonName .. "\\art\\fx\\" .. file .. ".tga"
end

local function effect(parent, file, layer, sublevel)
	local tex = parent:CreateTexture(nil, layer, nil, sublevel)
	tex:SetTexture(path(file))
	if tex.SetBlendMode then
		tex:SetBlendMode("ADD")
	end
	tex:Hide()
	return tex
end

local function pool(parent, count, file, layer, sublevel)
	local list = {}
	for i = 1, count do
		list[i] = effect(parent, file, layer, sublevel)
	end
	return list
end

local function place(tex, parent, anchor, x, y, w, h)
	tex:ClearAllPoints()
	tex:SetPoint(anchor, parent, "TOPLEFT", x, -y)
	tex:SetSize(w, h)
end

local function shine(tex, alpha)
	tex:SetAlpha(alpha)
	tex:Show()
end

local function textures(holder)
	local d = holder.draw
	local all = { d.glow, d.flare, d.edge, d.core, d.ring, d.echo, d.seal, d.wash, holder.ghost }
	for _, list in ipairs({
		d.lights, d.heads, d.embers, d.motes, d.inner, d.sparks, d.tracers, d.tracerHeads, d.arcs,
		d.skulls, d.soulGlows, d.trails,
	}) do
		for _, tex in ipairs(list) do
			all[#all + 1] = tex
		end
	end
	return all
end

local function innerEdges(body)
	local left = effect(body, "edge", "BORDER", 7)
	left:SetPoint("TOPLEFT", 1, -1)
	left:SetPoint("BOTTOMLEFT", 1, 1)
	left:SetWidth(INNER_WIDTH)
	left:SetTexCoord(EDGE_CORE, EDGE_RIGHT, 0, 1)
	local right = effect(body, "edge", "BORDER", 7)
	right:SetPoint("TOPRIGHT", -1, -1)
	right:SetPoint("BOTTOMRIGHT", -1, 1)
	right:SetWidth(INNER_WIDTH)
	right:SetTexCoord(EDGE_RIGHT, EDGE_CORE, 0, 1)
	local top = effect(body, "edge", "BORDER", 7)
	top:SetPoint("TOPLEFT", 1, -1)
	top:SetPoint("TOPRIGHT", -1, -1)
	top:SetHeight(INNER_WIDTH)
	top:SetTexCoord(EDGE_CORE, 0, EDGE_RIGHT, 0, EDGE_CORE, 1, EDGE_RIGHT, 1)
	local bottom = effect(body, "edge", "BORDER", 7)
	bottom:SetPoint("BOTTOMLEFT", 1, 1)
	bottom:SetPoint("BOTTOMRIGHT", -1, 1)
	bottom:SetHeight(INNER_WIDTH)
	bottom:SetTexCoord(EDGE_RIGHT, 0, EDGE_CORE, 0, EDGE_RIGHT, 1, EDGE_CORE, 1)
	return { left, right, top, bottom }
end

function ToastDraw.supported(frame, plan)
	if type(frame) ~= "table" or type(frame.ghost) ~= "table" then
		return false, "not attached"
	end
	if type(frame.SetClipsChildren) ~= "function" then
		return false, "no clipping"
	end
	if type(frame.ghost.SetBlendMode) ~= "function" then
		return false, "no blending"
	end
	if type(plan) == "table" and (plan.arcs or plan.souls) and type(frame.ghost.SetRotation) ~= "function" then
		return false, "no rotation"
	end
	return true
end

local function washTexture(body)
	local wash = body:CreateTexture(nil, "BORDER", nil, 6)
	wash:SetPoint("TOPLEFT", 1, -1)
	wash:SetPoint("BOTTOMRIGHT", -1, 1)
	wash:SetColorTexture(1, 1, 1)
	if wash.SetBlendMode then
		wash:SetBlendMode("ADD")
	end
	wash:Hide()
	return wash
end

local function attachInside(d, holder, body)
	local clip = CreateFrame("Frame", nil, holder)
	clip:SetAllPoints(holder)
	clip:SetFrameLevel(body:GetFrameLevel() + 1)
	if clip.SetClipsChildren then
		clip:SetClipsChildren(true)
	end
	holder.clip = clip
	d.ring = effect(clip, "ring", "OVERLAY")
	d.echo = effect(clip, "ring", "OVERLAY")
	d.arcs = pool(clip, ARCS, "arc", "OVERLAY")
	d.tracers = pool(clip, TRACERS, "light", "OVERLAY", 1)
	d.tracerHeads = pool(clip, TRACERS, "light", "OVERLAY", 2)
	for i = 1, TRACERS do
		d.tracers[i]:SetTexCoord(1, 0, LIGHT_TOP, LIGHT_BOTTOM)
		d.tracerHeads[i]:SetTexCoord(1, 0, LIGHT_TOP, LIGHT_BOTTOM)
		d.tracerHeads[i]:SetVertexColor(1, 1, 1)
	end
	d.sparks = pool(clip, SPARKS, "glow", "OVERLAY", 3)
	for _, tex in ipairs(d.sparks) do
		tex:SetVertexColor(1, 1, 1)
	end
	d.wash = washTexture(body)
end

function ToastDraw.attach(holder, body)
	local d = {}
	local glowFrame = CreateFrame("Frame", nil, holder)
	glowFrame:SetAllPoints(holder)
	glowFrame:SetFrameLevel(math.max(0, holder:GetFrameLevel() - 1))
	holder.glow = glowFrame
	d.glow = effect(glowFrame, "glow", "ARTWORK")

	local front = CreateFrame("Frame", nil, holder)
	front:SetAllPoints(holder)
	front:SetFrameLevel(body:GetFrameLevel() + 1)
	d.edge = effect(front, "edge", "OVERLAY")
	d.edge:SetTexCoord(EDGE_LEFT, EDGE_RIGHT, 0, 1)
	d.core = effect(front, "edge", "OVERLAY", 1)
	d.core:SetTexCoord(CORE_LEFT, CORE_RIGHT, 0, 1)
	d.core:SetVertexColor(1, 1, 1)

	d.flare = effect(holder, "glow", "BORDER")
	d.flare:SetVertexColor(1, 1, 1)
	holder.ghost = holder:CreateTexture(nil, "ARTWORK")
	holder.ghost:Hide()
	d.lights = pool(front, LIGHTS, "light", "OVERLAY", 2)
	d.heads = pool(front, LIGHTS, "light", "OVERLAY", 3)
	for i = 1, LIGHTS do
		d.lights[i]:SetTexCoord(0, 1, LIGHT_TOP, LIGHT_BOTTOM)
		d.heads[i]:SetTexCoord(0, 1, LIGHT_TOP, LIGHT_BOTTOM)
		d.heads[i]:SetVertexColor(1, 1, 1)
	end

	d.seal = effect(front, "seal", "OVERLAY", 4)
	d.trails = pool(front, SOULS * TRAIL, "glow", "OVERLAY", 4)
	d.soulGlows = pool(front, SOULS, "glow", "OVERLAY", 5)
	d.skulls = pool(front, SOULS, "skull", "OVERLAY", 6)
	d.embers = pool(body, EMBERS, "glow", "ARTWORK", 3)
	d.motes = pool(body, MOTES, "glow", "ARTWORK", 2)
	d.inner = innerEdges(body)
	attachInside(d, holder, body)
	holder.draw = d
end

function ToastDraw.stop(holder)
	holder.draw.fx = nil
	for _, tex in ipairs(textures(holder)) do
		tex:Hide()
	end
end

function ToastDraw.start(holder, plan, hex, rank, motesOn)
	ToastDraw.stop(holder)
	local Fx = ns.ToastFx
	local d = holder.draw
	local fx = { plan = plan, lights = {}, embers = {}, motes = {}, souls = {} }
	if plan then
		fx.souls = Fx.souls(plan, math.random)
		fx.lights = Fx.lights(plan, math.random)
		fx.first = Fx.firstArrival(fx.lights)
		fx.embers = Fx.embers(plan, math.random)
	end
	if motesOn then
		fx.motes = Fx.moteList(rank, math.random)
	end
	local r, g, b = ns.UIFormat.hexRGB(hex)
	local tinted = {
		{ d.glow, d.edge, d.ring, d.echo, d.seal, d.wash }, d.lights, d.embers, d.motes, d.inner, d.tracers, d.arcs,
		d.soulGlows, d.trails,
	}
	for _, list in ipairs(tinted) do
		for _, tex in ipairs(list) do
			tex:SetVertexColor(r, g, b)
		end
	end
	d.fx = fx
	return math.min(#fx.motes, MOTES)
end

local function lead(tex, holder, x, y, w, h, alpha)
	tex:ClearAllPoints()
	tex:SetPoint("LEFT", holder, "TOPLEFT", x, -y)
	tex:SetSize(w, h)
	shine(tex, alpha)
end

local function drawLights(holder, fx, t)
	local heads = holder.draw.heads
	for i, tex in ipairs(holder.draw.lights) do
		local light = fx.lights[i]
		local x, y, alpha, length
		if light then
			x, y, alpha, length = ns.ToastFx.lightAt(light, t)
		end
		if x and alpha > 0 then
			lead(tex, holder, x, y, length, light.width, alpha)
			lead(heads[i], holder, x, y, length * HEAD_LENGTH, light.width, alpha)
		else
			tex:Hide()
			heads[i]:Hide()
		end
	end
end

local function drawGlow(holder, fx, t)
	local d = holder.draw
	local size, alpha = ns.ToastFx.glowAt(fx.plan, fx.first, t)
	if size and size > 0 and alpha > 0 then
		place(d.glow, holder, "CENTER", EMBLEM_X, EMBLEM_Y, size, size)
		shine(d.glow, alpha)
	else
		d.glow:Hide()
	end
	local flare, bright = ns.ToastFx.flareAt(fx.plan, fx.first, t)
	if flare then
		place(d.flare, holder, "CENTER", EMBLEM_X, EMBLEM_Y, flare, flare)
		shine(d.flare, bright)
	else
		d.flare:Hide()
	end
end

local function drawOpening(holder, fx, t)
	local d = holder.draw
	local plan = fx.plan
	local Fx = ns.ToastFx
	local scale, alpha = Fx.ghostAt(plan, t)
	if scale and scale > 0 then
		place(holder.ghost, holder, "CENTER", EMBLEM_X, EMBLEM_Y, EMBLEM_SIZE * scale, EMBLEM_SIZE * scale)
		shine(holder.ghost, alpha)
	else
		holder.ghost:Hide()
	end
	local wide = Fx.revealAt(plan, t)
	if wide and wide > 0 then
		holder.reveal:SetWidth(wide)
		holder.reveal:Show()
	else
		holder.reveal:Hide()
	end
	local x, width = Fx.edgeAt(plan, t)
	if x then
		place(d.edge, holder, "CENTER", x, HEIGHT / 2, width * EDGE_SPAN, HEIGHT)
		shine(d.edge, 1)
		place(d.core, holder, "CENTER", x, HEIGHT / 2, width * CORE_SPAN, HEIGHT)
		shine(d.core, 1)
	else
		d.edge:Hide()
		d.core:Hide()
	end
	local wash = Fx.innerAt(plan, t)
	for _, tex in ipairs(d.inner) do
		if wash and wash > 0 then
			shine(tex, wash)
		else
			tex:Hide()
		end
	end
end

local function drawSpots(textureList, spots, at, body, t, size)
	for i, tex in ipairs(textureList) do
		local spot = spots[i]
		local x, y, alpha
		if spot then
			x, y, alpha = at(spot, t)
		end
		if x and alpha > 0 then
			local across = size or spot.size * SPOT_SPREAD
			place(tex, body, "CENTER", x, y, across, across)
			shine(tex, alpha)
		else
			tex:Hide()
		end
	end
end

local function drawSparks(holder, plan, t)
	for i, tex in ipairs(holder.draw.sparks) do
		local x, y, size, alpha = ns.ToastFx.sparkAt(plan, i, t)
		if x and size > 0 and alpha > 0 then
			place(tex, holder, "CENTER", x, y, size, size)
			shine(tex, alpha)
		else
			tex:Hide()
		end
	end
end

local function drawRound(tex, holder, size, alpha, span)
	if size and size > 0 and alpha > 0 then
		place(tex, holder, "CENTER", EMBLEM_X, EMBLEM_Y, size * span, size * span)
		shine(tex, alpha)
	else
		tex:Hide()
	end
end

local function drawRing(tex, holder, plan, t, index)
	local size, alpha = ns.ToastFx.ringAt(plan, t, index)
	drawRound(tex, holder, size, alpha, RING_SPAN)
end

local function drawSeal(holder, plan, t)
	local size, alpha = ns.ToastFx.sealAt(plan, t)
	drawRound(holder.draw.seal, holder, size, alpha, SEAL_SPAN)
end

local function drawHit(holder, plan, t)
	local Fx = ns.ToastFx
	local d = holder.draw
	drawRing(d.ring, holder, plan, t, 1)
	drawRing(d.echo, holder, plan, t, 2)
	local wash = Fx.washAt(plan, t)
	if wash and wash > 0 then
		shine(d.wash, wash)
	else
		d.wash:Hide()
	end
end

local function drawTracers(holder, plan, t)
	local d = holder.draw
	local x, length, alpha = ns.ToastFx.tracerAt(plan, t)
	for i, tex in ipairs(d.tracers) do
		local head = d.tracerHeads[i]
		if x and alpha > 0 then
			local y = TRACER_ROWS[i]
			place(tex, holder, "RIGHT", x, y, length, TRACER_HEIGHT)
			shine(tex, alpha)
			place(head, holder, "RIGHT", x, y, length * HEAD_LENGTH, TRACER_HEIGHT)
			shine(head, alpha)
		else
			tex:Hide()
			head:Hide()
		end
	end
end

local function drawArcs(holder, plan, t)
	local count, angle, alpha = ns.ToastFx.arcsAt(plan, t)
	for i, tex in ipairs(holder.draw.arcs) do
		if count and i <= count and alpha > 0 then
			place(tex, holder, "CENTER", EMBLEM_X, EMBLEM_Y, ARC_SIZE, ARC_SIZE)
			tex:SetRotation(angle + (i - 1) * 2 * math.pi / count)
			shine(tex, alpha)
		else
			tex:Hide()
		end
	end
end

local function drawTrail(holder, fx, soul, t, first, x, y, scale, bright)
	local Fx = ns.ToastFx
	local trails = holder.draw.trails
	local turn = math.pi
	local fromX, fromY = x, y
	for k = 1, TRAIL do
		local tex = trails[first + k]
		local tx, ty = Fx.soulAt(fx.plan, soul, t - k * TRAIL_STEP)
		if tx then
			if k == 1 then
				turn = Fx.heading(tx, ty, x, y)
			end
			local left = 1 - k / (TRAIL + 1)
			local gap = math.sqrt((tx - fromX) ^ 2 + (ty - fromY) ^ 2)
			local size = math.min(TRAIL_MAX, math.max(TRAIL_SIZE * scale * left, gap * TRAIL_REACH))
			place(tex, holder, "CENTER", tx, ty, size, size)
			shine(tex, bright * left * TRAIL_ALPHA)
			fromX, fromY = tx, ty
		else
			tex:Hide()
		end
	end
	return turn
end

local function drawSouls(holder, fx, t)
	local d = holder.draw
	for i, skull in ipairs(d.skulls) do
		local soul = fx.souls[i]
		local glow = d.soulGlows[i]
		local first = (i - 1) * TRAIL
		local x, y, depth, alpha
		if soul then
			x, y, depth, alpha = ns.ToastFx.soulAt(fx.plan, soul, t)
		end
		if x and alpha > 0 then
			local scale = SOUL_NEAR + SOUL_DEPTH * depth
			local bright = alpha * (SOUL_DIM + SOUL_LIT * depth)
			place(glow, holder, "CENTER", x, y, SOUL_GLOW * scale, SOUL_GLOW * scale)
			shine(glow, bright * SOUL_GLOW_ALPHA)
			local turn = drawTrail(holder, fx, soul, t, first, x, y, scale, bright)
			place(skull, holder, "CENTER", x, y, SKULL_SIZE * scale, SKULL_SIZE * scale)
			skull:SetRotation(turn)
			shine(skull, bright)
		else
			skull:Hide()
			glow:Hide()
			for k = 1, TRAIL do
				d.trails[first + k]:Hide()
			end
		end
	end
end

function ToastDraw.update(holder, t)
	local fx = holder.draw.fx
	if not fx then
		return
	end
	local body = holder.body
	local plan = fx.plan
	if plan then
		drawLights(holder, fx, t)
		drawGlow(holder, fx, t)
		drawOpening(holder, fx, t)
		drawSpots(holder.draw.embers, fx.embers, ns.ToastFx.emberAt, body, t, EMBER_SIZE)
		drawSparks(holder, plan, t)
		drawHit(holder, plan, t)
		drawSeal(holder, plan, t)
		drawTracers(holder, plan, t)
		drawArcs(holder, plan, t)
		drawSouls(holder, fx, t)
	end
	drawSpots(holder.draw.motes, fx.motes, ns.ToastFx.moteAt, body, t)
end
