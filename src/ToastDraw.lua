local addonName, ns = ...

local ToastDraw = {}
ns.ToastDraw = ToastDraw

local WIDTH, HEIGHT = 330, 54
local EMBLEM_X, EMBLEM_Y, EMBLEM_SIZE = 31, 27, 38
local LIGHTS, EMBERS, MOTES = 32, 24, 16
local EMBER_SIZE, SPOT_SPREAD = 4, 2
local EDGE_SPAN, CORE_SPAN = 26 / 5, 8 / 5
local HEAD_LENGTH = 0.25
local INNER_WIDTH = 10
local LIGHT_TOP, LIGHT_BOTTOM = 29 / 64, 35 / 64
local EDGE_LEFT, EDGE_RIGHT, EDGE_CORE = 19 / 64, 45 / 64, 34 / 64
local CORE_LEFT, CORE_RIGHT = 30 / 64, 38 / 64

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
	local all = { d.glow, d.flare, d.edge, d.core, holder.ghost }
	for _, list in ipairs({ d.lights, d.heads, d.embers, d.motes, d.inner }) do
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

function ToastDraw.supported(frame)
	if type(frame) ~= "table" or type(frame.ghost) ~= "table" then
		return false, "not attached"
	end
	if type(frame.SetClipsChildren) ~= "function" then
		return false, "no clipping"
	end
	if type(frame.ghost.SetBlendMode) ~= "function" then
		return false, "no blending"
	end
	return true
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
	d.lights = pool(holder, LIGHTS, "light", "OVERLAY")
	d.heads = pool(holder, LIGHTS, "light", "OVERLAY", 1)
	for i = 1, LIGHTS do
		d.lights[i]:SetTexCoord(0, 1, LIGHT_TOP, LIGHT_BOTTOM)
		d.heads[i]:SetTexCoord(0, 1, LIGHT_TOP, LIGHT_BOTTOM)
		d.heads[i]:SetVertexColor(1, 1, 1)
	end

	d.embers = pool(body, EMBERS, "glow", "ARTWORK", 3)
	d.motes = pool(body, MOTES, "glow", "ARTWORK", 2)
	d.inner = innerEdges(body)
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
	local fx = { plan = plan, lights = {}, embers = {}, motes = {} }
	if plan then
		fx.lights = Fx.lights(plan, math.random)
		fx.first = Fx.firstArrival(fx.lights)
		fx.embers = Fx.embers(plan, math.random)
	end
	if motesOn then
		fx.motes = Fx.moteList(rank, math.random)
	end
	local r, g, b = ns.UIFormat.hexRGB(hex)
	for _, list in ipairs({ { d.glow, d.edge }, d.lights, d.embers, d.motes, d.inner }) do
		for _, tex in ipairs(list) do
			tex:SetVertexColor(r, g, b)
		end
	end
	for i, tex in ipairs(d.lights) do
		local light = fx.lights[i]
		if light then
			tex:SetSize(light.length, light.width)
			d.heads[i]:SetSize(light.length * HEAD_LENGTH, light.width)
		end
	end
	d.fx = fx
	return math.min(#fx.motes, MOTES)
end

local function lead(tex, holder, x, y, alpha)
	tex:ClearAllPoints()
	tex:SetPoint("LEFT", holder, "TOPLEFT", x, -y)
	shine(tex, alpha)
end

local function drawLights(holder, fx, t)
	local heads = holder.draw.heads
	for i, tex in ipairs(holder.draw.lights) do
		local light = fx.lights[i]
		local x, y, alpha
		if light then
			x, y, alpha = ns.ToastFx.lightAt(light, t)
		end
		if x and alpha > 0 then
			lead(tex, holder, x, y, alpha)
			lead(heads[i], holder, x, y, alpha)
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
	local open = Fx.openAt(plan, t)
	local scale, alpha = Fx.ghostAt(plan, t)
	if scale and scale > 0 then
		place(holder.ghost, holder, "CENTER", EMBLEM_X, EMBLEM_Y, EMBLEM_SIZE * scale, EMBLEM_SIZE * scale)
		shine(holder.ghost, alpha)
	else
		holder.ghost:Hide()
	end
	if open > 0 then
		holder.reveal:SetWidth(WIDTH * open)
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

function ToastDraw.update(holder, t)
	local fx = holder.draw.fx
	if not fx then
		return
	end
	local body = holder.body
	if fx.plan then
		drawLights(holder, fx, t)
		drawGlow(holder, fx, t)
		drawOpening(holder, fx, t)
		drawSpots(holder.draw.embers, fx.embers, ns.ToastFx.emberAt, body, t, EMBER_SIZE)
	end
	drawSpots(holder.draw.motes, fx.motes, ns.ToastFx.moteAt, body, t)
end
