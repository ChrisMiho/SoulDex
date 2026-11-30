-- The new-soul popup. Text builders are pure and tested; the frame is game code.
local _, ns = ...

local Toast = {}
ns.Toast = Toast

local WIDTH, HEIGHT = 330, 54
local SLIDE_IN, HOLD, FADE_OUT = 0.3, 4, 0.5
local TOP_OFFSET, SLIDE_DISTANCE = -140, 30
local RANK_GAP = 8 -- the rank-up popup sits this far under the soul's
local SHINE_TIME, SHINE_W = 0.45, 26 -- one pass of light across the popup as it lands

-- Second line: "<zone> · Soul #<total>", where total is how many different souls the dex
-- holds after this claim; a star earned on a soul you already have shows its claim count
-- instead; with neither, the zone alone. The points are drawn large on the right.
function Toast.subtitle(result, zone)
	if result.stars and not result.isNew then
		return string.format("%s \194\183 \195\151%d claimed", zone, result.count)
	end
	if result.total then
		return string.format("%s \194\183 Soul #%d", zone, result.total)
	end
	return zone
end

-- "+25", the points this claim scored.
function Toast.pointsText(result)
	return "+" .. (result.points or 0)
end

-- The soul's name. Its rarity is in the title line (Toast.title), not repeated here.
function Toast.nameLine(info)
	return info.name
end

-- Top line: what was claimed, by rarity ("ELITE SOUL CLAIMED", "PLAYER SOUL CLAIMED"), or
-- the mastery stars this claim earned ("MASTERY: 3 STARS"). Rank-ups have their own popup.
function Toast.title(info, stars)
	if stars then
		return "MASTERY: " .. stars .. (stars == 1 and " STAR" or " STARS")
	end
	if info.class then
		return "PLAYER SOUL CLAIMED"
	end
	local label = ns.Rarity.label(info.classification)
	if label then
		return label:upper() .. " SOUL CLAIMED"
	end
	return "SOUL CLAIMED"
end

-- The theme's colours (UIFormat.COLORS, refilled in place on a theme change).
local function colors()
	return ns.UIFormat.COLORS
end

local function rgb(hex)
	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

-- Hex colours for the popup's border and title: the theme's accent for a mastery star,
-- the soul's own colour for a rare one (anything not plain white), else the theme's border
-- and title.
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

-- The rank-up popup's second line: "Rank 4 of 8 · next: Reaper at 2,500".
function Toast.rankSub(rank)
	local place = "Rank " .. rank.index .. " of " .. rank.count
	if rank.nextName then
		local at = ns.View and ns.View.thousands(rank.nextMin) or tostring(rank.nextMin)
		return place .. " \194\183 next: " .. rank.nextName .. " at " .. at
	end
	return place .. " \194\183 the highest rank"
end

-- Where the two popups rest below the top of the screen at a popup scale, in the popup's
-- own (scaled) units: the soul's stays at the same place on screen at every size, and
-- the rank-up popup sits just under it.
function Toast.offsets(scale)
	local soul = TOP_OFFSET / scale
	return soul, soul - HEIGHT - RANK_GAP
end

local frames = {}

-- One popup frame; frame.offset (set by applyScale) is where it rests.
local function build()
	local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	frame:SetSize(WIDTH, HEIGHT)
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
	frame:EnableMouse(false)
	if frame.SetClipsChildren then
		frame:SetClipsChildren(true) -- the shine starts and ends outside the frame
	end
	frame:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 1,
	})
	frame:SetBackdropColor(rgb(colors().BG))
	frame:SetBackdropBorderColor(rgb(colors().BORDER))

	-- A fade of the soul's colour from the left edge, and a solid bar on that edge.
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

	frame:SetScript("OnUpdate", function(self, elapsed)
		self.t = (self.t or 0) + elapsed
		local t = self.t
		local offset = self.offset
		local y, alpha = offset, 1
		if t < SLIDE_IN then
			local p = t / SLIDE_IN
			y, alpha = offset + SLIDE_DISTANCE * (1 - p), p
		elseif t > SLIDE_IN + HOLD then
			alpha = 1 - (t - SLIDE_IN - HOLD) / FADE_OUT
			if alpha <= 0 then
				self:Hide()
				return
			end
		end
		-- The shine crosses once, right after the slide.
		local s = (t - SLIDE_IN) / SHINE_TIME
		if s >= 0 and s <= 1 then
			self.shine:ClearAllPoints()
			self.shine:SetPoint("LEFT", self, "LEFT", -SHINE_W + (WIDTH + SHINE_W) * s, 0)
			self.shine:Show()
		else
			self.shine:Hide()
		end
		self:ClearAllPoints()
		self:SetPoint("TOP", UIParent, "TOP", 0, y)
		self:SetAlpha(alpha)
	end)
	frame:Hide()
	return frame
end

-- Sizes both popups to the saved popup size (the options' "Popup" row).
local function applyScale()
	local settings = ns.db and ns.db.settings
	local scale = ns.Settings and ns.Settings.scale(settings and settings.popupScale) or 1
	frames.soul.offset, frames.rank.offset = Toast.offsets(scale)
	frames.soul:SetScale(scale)
	frames.rank:SetScale(scale)
end

-- Builds the frames ahead of time, so the first catch of a session doesn't pay for them,
-- their backdrops and the emblem texture file (loaded here by setting the first rank's;
-- show/showRank set the real one) on top of the bag scan (a visible hitch). Run when the
-- world first loads and when the popup is switched on (Capture.prepareFor).
function Toast.prepare()
	if not frames.soul then
		frames.soul = build()
		frames.rank = build()
		frames.soul.icon:SetTexture(ns.Ranks.emblem(1))
		frames.rank.icon:SetTexture(ns.Ranks.emblem(1))
		applyScale()
	end
end

-- The popup size changed in the options: popups already built take it at once.
function Toast.rescale()
	if frames.soul then
		applyScale()
	end
end

-- Colours a frame from the theme in use and starts its slide. accent: border, bar and
-- fade; title: the top line.
local function present(frame, accent, title)
	local C = colors()
	frame:SetBackdropColor(rgb(C.BG))
	frame.ptsLabel:SetTextColor(rgb(C.MUTED))
	frame.sub:SetTextColor(rgb(C.MUTED))
	frame:SetBackdropBorderColor(rgb(accent))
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

-- result: Dex.record* result; info: the mob/player details; ctx: catch context (needs zone);
-- color: the soul's hex colour (the same one its shard tooltip uses); emblem: the texture
-- path of the rank emblem to show (the first rank's when nil). A second catch replaces
-- the first.
function Toast.show(result, info, ctx, color, emblem)
	Toast.prepare()
	local frame = frames.soul
	frame.icon:SetTexture(emblem or ns.Ranks.emblem(1))
	local border, title = Toast.accent(color, result.stars)
	frame.title:SetText(Toast.title(info, result.stars))
	frame.name:SetText("|cff" .. (color or "ffffff") .. Toast.nameLine(info) .. "|r")
	frame.sub:SetText(Toast.subtitle(result, ctx.zone))
	frame.pts:SetText(Toast.pointsText(result))
	frame.pts:SetTextColor(rgb(colors().GOOD))
	present(frame, border, title)
end

-- For the diagnostic log (spec 6.7): the soul popup's state, each read protected.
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
		return ok and v or nil
	end
	return {
		built = true, shown = read("IsShown"), visible = read("IsVisible"), alpha = read("GetAlpha"),
		t = frame.t, top = read("GetTop"), scale = read("GetEffectiveScale"), strata = read("GetFrameStrata"),
		parentVisible = read("IsVisible", UIParent),
	}
end

-- The rank-up popup, under the soul's: the new rank, what comes next, and the score.
-- rank: ns.Ranks.of / gained; its emblem is shown on the left.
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
