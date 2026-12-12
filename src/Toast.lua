local _, ns = ...

local Toast = {}
ns.Toast = Toast

local WIDTH, HEIGHT = 330, 54
local SLIDE_IN, HOLD, FADE_OUT = 0.3, 4, 0.5
local TOP_OFFSET, SLIDE_DISTANCE = -140, 30
local RANK_GAP = 8
local SHINE_TIME, SHINE_W = 0.45, 26

function Toast.subtitle(result, zone)
	if result.stars and not result.isNew then
		return string.format("%s \194\183 \195\151%d claimed", zone, result.count)
	end
	if result.total then
		return string.format("%s \194\183 Soul #%d", zone, result.total)
	end
	return zone
end

function Toast.pointsText(result)
	return "+" .. (result.points or 0)
end

function Toast.nameLine(info)
	return info.name
end

function Toast.title(info, stars, dungeonBoss)
	if stars then
		return "MASTERY: " .. stars .. (stars == 1 and " STAR" or " STARS")
	end
	if info.class then
		return "PLAYER SOUL CLAIMED"
	end
	if dungeonBoss then
		return "DUNGEON BOSS SOUL CLAIMED"
	end
	local label = ns.Rarity.label(info.classification)
	if label then
		return label:upper() .. " SOUL CLAIMED"
	end
	return "SOUL CLAIMED"
end

local function colors()
	return ns.UIFormat.COLORS
end

local function rgb(hex)
	return ns.UIFormat.hexRGB(hex)
end

function Toast.accent(color, stars)
	local C = colors()
	if stars then
		return C.ACCENT, C.ACCENT
	end
	if type(color) == "string" and #color == 6 and color:lower() ~= "ffffff" then
		return color, color
	end
	return C.BORDER, C.TITLE
end

function Toast.rankSub(rank)
	local place = "Rank " .. rank.index .. " of " .. rank.count
	if rank.nextName then
		local at = ns.View and ns.View.thousands(rank.nextMin) or tostring(rank.nextMin)
		return place .. " \194\183 next: " .. rank.nextName .. " at " .. at
	end
	return place .. " \194\183 the highest rank"
end

Toast.BOUNTY = "ff2d46"

function Toast.bountyTitle(role)
	if role == "poster" then
		return "YOUR BOUNTY CLAIMED"
	end
	if role == "witness" then
		return "MOST WANTED CLAIMED"
	end
	return "BOUNTY CLAIMED"
end

function Toast.bountySub(role, bounties, me, result)
	local first = bounties[1]
	if role == "poster" or role == "witness" then
		return "Claimed by " .. tostring(first.claimedBy)
	end
	local line
	if #bounties > 1 then
		line = #bounties .. " bounties"
	elseif first.poster == me then
		line = "Your own bounty"
	else
		line = "Posted by " .. tostring(first.poster)
	end
	if type(result) ~= "table" then
		return line
	end
	if result.stars and not result.isNew then
		return line .. " \194\183 " .. result.stars .. (result.stars == 1 and " star" or " stars")
	end
	if result.isNew and result.total then
		return line .. " \194\183 Soul #" .. result.total
	end
	return line
end

function Toast.bountyPoints(result)
	local points = type(result) == "table" and result.points or 0
	if type(points) == "number" and points > 0 then
		return "+" .. points
	end
	return nil
end

function Toast.offsets(scale)
	local soul = TOP_OFFSET / scale
	return soul, soul - HEIGHT - RANK_GAP
end

local frames = {}
local PARTS = { "tint", "bar", "icon", "pts", "ptsLabel", "title", "name", "sub", "shine" }

local function decorate(frame)
	frame:SetSize(WIDTH, HEIGHT)
	if frame.SetClipsChildren then
		frame:SetClipsChildren(true)
	end
	frame:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 1,
	})
	frame:SetBackdropColor(rgb(colors().BG))
	frame:SetBackdropBorderColor(rgb(colors().BORDER))

	frame.tint = frame:CreateTexture(nil, "BORDER")
	frame.tint:SetPoint("TOPLEFT", 1, -1)
	frame.tint:SetPoint("BOTTOMLEFT", 1, 1)
	frame.tint:SetWidth(WIDTH * 0.55)
	frame.bar = frame:CreateTexture(nil, "ARTWORK")
	frame.bar:SetWidth(3)
	frame.bar:SetPoint("TOPLEFT", 1, -1)
	frame.bar:SetPoint("BOTTOMLEFT", 1, 1)

	frame.icon = frame:CreateTexture(nil, "ARTWORK")
	frame.icon:SetSize(38, 38)
	frame.icon:SetPoint("LEFT", 12, 0)

	frame.pts = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	frame.pts:SetPoint("RIGHT", -10, 4)
	frame.pts:SetJustifyH("RIGHT")
	frame.ptsLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.ptsLabel:SetPoint("TOPRIGHT", frame.pts, "BOTTOMRIGHT", 0, -1)
	frame.ptsLabel:SetText("PTS")

	frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.title:SetPoint("TOPLEFT", frame.icon, "TOPRIGHT", 8, 0)
	frame.name = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	frame.name:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -2)
	frame.name:SetPoint("RIGHT", frame.pts, "LEFT", -6, 0)
	frame.name:SetJustifyH("LEFT")
	frame.name:SetWordWrap(false)
	frame.sub = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.sub:SetPoint("TOPLEFT", frame.name, "BOTTOMLEFT", 0, -2)

	frame.shine = frame:CreateTexture(nil, "OVERLAY")
	frame.shine:SetSize(SHINE_W, HEIGHT)
	frame.shine:SetColorTexture(1, 1, 1, 0.12)
	frame.shine:Hide()
end

local function holdStart(frame)
	if ns.ToastFx then
		return ns.ToastFx.holdStart(frame.run.plan)
	end
	return SLIDE_IN
end

local function holdTime(frame)
	if ns.ToastFx then
		return ns.ToastFx.holdTime(frame.run.plan)
	end
	return HOLD
end

local function openBar(frame)
	local run = frame.run
	run.plan, run.drawing, run.arrival, run.motes = nil, false, "plain", 0
	if run.reveal then
		run.reveal:SetWidth(WIDTH)
		run.reveal:Show()
	end
end

local function fail(frame, reason)
	local run = frame.run
	if run.failed then
		return
	end
	run.failed = tostring(reason)
	if ns.log and ns.logOn and ns.logOn() == true then
		pcall(ns.log, "pop", "popup effects fell back", { err = run.failed })
	end
end

local function halt(frame)
	if frame.run.drawn then
		local ok, err = pcall(ns.ToastDraw.stop, frame)
		if not ok then
			fail(frame, err)
		end
	end
	openBar(frame)
end

local function showNext(frame)
	local run = frame.run
	local waiting = run.waiting
	run.bounty, run.waiting = nil, nil
	if waiting then
		local ok, err = pcall(Toast.show, unpack(waiting, 1, 6))
		if not ok then
			fail(frame, err)
		end
	end
end

local function tick(self, elapsed)
	self.t = (self.t or 0) + elapsed
	local t = self.t
	local hold, stay = holdStart(self), holdTime(self)
	local offset = self.offset
	local y, alpha = offset, 1
	local run = self.run
	if not run.plan and t < SLIDE_IN then
		local p = t / SLIDE_IN
		y, alpha = offset + SLIDE_DISTANCE * (1 - p), p
	elseif t > hold + stay then
		alpha = 1 - (t - hold - stay) / FADE_OUT
		if alpha <= 0 then
			halt(self)
			self:Hide()
			showNext(self)
			return
		end
	elseif run.plan and t < hold then
		alpha = ns.ToastFx.alphaAt(run.plan, t)
	end
	local s = (t - SLIDE_IN) / SHINE_TIME
	if not run.plan and s >= 0 and s <= 1 then
		self.shine:ClearAllPoints()
		self.shine:SetPoint("LEFT", run.panel, "LEFT", -SHINE_W + (WIDTH + SHINE_W) * s, 0)
		self.shine:Show()
	else
		self.shine:Hide()
	end
	if run.drawing then
		local ok, err = pcall(ns.ToastDraw.update, self, t)
		if not ok then
			fail(self, err)
			halt(self)
		end
	end
	self:ClearAllPoints()
	self:SetPoint("TOP", UIParent, "TOP", 0, y)
	self:SetAlpha(alpha)
end

local function build()
	local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
	frame:EnableMouse(false)
	decorate(frame)
	frame.run = { panel = frame, arrival = "plain", motes = 0 }
	frame:SetScript("OnUpdate", tick)
	frame:Hide()
	return frame
end

local function buildHolder()
	local holder = CreateFrame("Frame", nil, UIParent)
	holder:SetSize(WIDTH, HEIGHT)
	holder:SetFrameStrata("FULLSCREEN_DIALOG")
	holder:EnableMouse(false)
	holder:SetScript("OnUpdate", tick)
	holder:Hide()
	return holder
end

local function fill(holder)
	local reveal = CreateFrame("Frame", nil, holder)
	reveal:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
	reveal:SetSize(WIDTH, HEIGHT)
	if reveal.SetClipsChildren then
		reveal:SetClipsChildren(true)
	end
	local body = CreateFrame("Frame", nil, reveal, "BackdropTemplate")
	body:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
	body:EnableMouse(false)
	decorate(body)
	holder.reveal, holder.body = reveal, body
	holder.run = { panel = body, reveal = reveal, arrival = "plain", motes = 0 }
	for _, key in ipairs(PARTS) do
		holder[key] = body[key]
	end
	if ns.ToastDraw then
		local ok, err = pcall(ns.ToastDraw.attach, holder, body)
		holder.run.drawn = ok
		if not ok then
			holder.run.broken = tostring(err)
		end
	end
end

local function raise(rank, holder)
	local level = holder:GetFrameLevel()
	if type(level) == "number" then
		rank:SetFrameLevel(level + 1)
	end
end

local function applyScale()
	local settings = ns.db and ns.db.settings
	local scale = ns.Settings and ns.Settings.scale(settings and settings.popupScale) or 1
	frames.soul.offset, frames.rank.offset = Toast.offsets(scale)
	frames.soul:SetScale(scale)
	frames.rank:SetScale(scale)
end

function Toast.prepare()
	if not frames.soul then
		frames.soul = buildHolder()
		frames.rank = build()
		fill(frames.soul)
		raise(frames.rank, frames.soul)
		frames.soul.icon:SetTexture(ns.Ranks.emblem(1))
		frames.rank.icon:SetTexture(ns.Ranks.emblem(1))
		applyScale()
	end
end

function Toast.rescale()
	if frames.soul then
		applyScale()
	end
end

local function present(frame, accent, title)
	local C = colors()
	local panel = frame.run.panel
	panel:SetBackdropColor(rgb(C.BG))
	frame.ptsLabel:SetTextColor(rgb(C.MUTED))
	frame.sub:SetTextColor(rgb(C.MUTED))
	panel:SetBackdropBorderColor(rgb(accent))
	frame.bar:SetColorTexture(rgb(accent))
	if ns.UIList then
		ns.UIList.gradient(frame.tint, "HORIZONTAL", accent, 0.24, accent, 0)
	else
		local r, g, b = rgb(accent)
		frame.tint:SetColorTexture(r, g, b, 0.08)
	end
	frame.title:SetTextColor(rgb(title))
	frame.t = 0
	frame:SetAlpha(0)
	frame:Show()
end

local function launch(frame, emblem, rank, showing, bounty)
	local Draw, Fx = ns.ToastDraw, ns.ToastFx
	local settings = ns.db and ns.db.settings or {}
	local plan
	if bounty then
		plan = Fx.bounty(bounty)
	else
		plan = Fx.plan(settings.arrival, rank, showing)
	end
	local motesOn = settings.motes == true
	if not plan and not motesOn then
		return false
	end
	local supported, refusal = Draw.supported(frame, plan)
	if not supported then
		return false, refusal
	end
	if plan then
		frame.ghost:SetTexture(emblem)
	end
	local count = Draw.start(frame, plan, frame.run.color, rank, motesOn)
	Draw.update(frame, 0)
	return true, plan, count
end

local function begin(frame, emblem, rank, showing, bounty)
	frame.run.failed = frame.run.broken
	halt(frame)
	if not (ns.ToastDraw and ns.ToastFx and frame.run.drawn) then
		return
	end
	local ok, drawing, plan, count = pcall(launch, frame, emblem, rank, showing, bounty)
	if not ok then
		fail(frame, drawing)
		halt(frame)
		return
	end
	if not drawing and plan then
		fail(frame, plan)
	elseif drawing then
		local run = frame.run
		run.drawing, run.plan, run.motes = true, plan, count or 0
		run.arrival = plan and plan.kind or "plain"
		if plan then
			frame:SetAlpha(ns.ToastFx.alphaAt(plan, 0))
		end
	end
end

local function nameBeside(frame, points)
	if points then
		frame.name:SetPoint("RIGHT", frame.pts, "LEFT", -6, 0)
	else
		frame.name:SetPoint("RIGHT", frame.body, "RIGHT", -10, 4)
	end
end

function Toast.show(result, info, ctx, color, emblem, rank, fresh)
	Toast.prepare()
	local frame = frames.soul
	local run = frame.run
	local showing = not fresh and frame:IsShown() and true or false
	if showing and run.bounty then
		run.waiting = { result, info, ctx, color, emblem, rank }
		return
	end
	run.bounty, run.waiting = nil, nil
	emblem = emblem or ns.Ranks.emblem(1)
	frame.icon:SetTexture(emblem)
	local border, title = Toast.accent(color, result.stars)
	frame.title:SetText(Toast.title(info, result.stars, result.dungeonBoss))
	frame.name:SetText("|cff" .. (color or "ffffff") .. Toast.nameLine(info) .. "|r")
	frame.sub:SetText(Toast.subtitle(result, ctx.zone))
	frame.pts:SetText(Toast.pointsText(result))
	frame.pts:SetTextColor(rgb(colors().GOOD))
	frame.ptsLabel:Show()
	nameBeside(frame, true)
	present(frame, border, title)
	frame.run.color = title
	begin(frame, emblem, rank or 1, showing)
end

function Toast.showBounty(card, emblem, rank)
	Toast.prepare()
	local frame = frames.soul
	local first = card.bounties[1]
	emblem = emblem or ns.Ranks.emblem(1)
	frame.run.bounty = true
	frame.icon:SetTexture(emblem)
	frame.title:SetText(Toast.bountyTitle(card.role))
	frame.name:SetText("|cff" .. (card.color or "ffffff") .. tostring(first.target) .. "|r")
	frame.sub:SetText(Toast.bountySub(card.role, card.bounties, card.me, card.result))
	local points = Toast.bountyPoints(card.result)
	frame.pts:SetText(points or "")
	frame.pts:SetTextColor(rgb(colors().GOOD))
	nameBeside(frame, points ~= nil)
	if points then
		frame.ptsLabel:Show()
	else
		frame.ptsLabel:Hide()
	end
	present(frame, Toast.BOUNTY, Toast.BOUNTY)
	frame.run.color = Toast.BOUNTY
	begin(frame, emblem, rank or 1, false, card.role == "poster" and "poster" or "claimer")
end

function Toast.state()
	local frame = frames.soul
	if not frame then
		return { built = false }
	end
	local function read(method, target)
		target = target or frame
		local fn = target and target[method]
		if type(fn) ~= "function" then
			return nil
		end
		local ok, v = pcall(fn, target)
		if ok then
			return v
		end
		return nil
	end
	return {
		built = true, shown = read("IsShown"), visible = read("IsVisible"), alpha = read("GetAlpha"),
		t = frame.t, top = read("GetTop"), scale = read("GetEffectiveScale"), strata = read("GetFrameStrata"),
		parentVisible = read("IsVisible", UIParent),
		arrival = frame.run.arrival, holdStart = holdStart(frame), fxColor = frame.run.color,
		motes = frame.run.motes, failed = frame.run.failed,
		bounty = frame.run.bounty == true, waiting = frame.run.waiting ~= nil,
	}
end

function Toast.showRank(rank)
	Toast.prepare()
	local frame = frames.rank
	frame.icon:SetTexture(rank.emblem or ns.Ranks.emblem(rank.index))
	frame.title:SetText("RANK UP")
	local C = colors()
	frame.name:SetText("|cff" .. C.ACCENT .. rank.name .. "|r")
	frame.sub:SetText(Toast.rankSub(rank))
	frame.pts:SetText(ns.View and ns.View.thousands(rank.score) or tostring(rank.score))
	frame.pts:SetTextColor(rgb(C.TEXT))
	present(frame, C.ACCENT, C.ACCENT)
end
