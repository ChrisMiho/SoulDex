local _, ns = ...

local Tooltip = {}
ns.Tooltip = Tooltip

local UNKNOWN_COLOR = "9d9d9d"

local LOG_EVERY = 5
local throttle = ns.Log and ns.Log.newThrottle(LOG_EVERY)

local function short(guid)
	return ns.Log and ns.Log.shortGuid(guid) or guid
end

local function log(key, cat, msg, fields)
	if not (ns.log and ns.logOn and ns.logOn() and throttle) then
		return
	end
	local now = ns.Capture.call(GetTime)
	if ns.Capture.plainNumber(now) and throttle(key, now) then
		if type(fields) == "function" then
			fields = fields()
		end
		ns.log(cat, msg, fields)
	end
end

local function source(tip)
	local C = ns.Capture
	local fields = {}
	local name = C.call(tip.GetName, tip)
	fields.frame = C.plainString(name) and name or nil
	local owner = C.call(tip.GetOwner, tip)
	if C.readableTable(owner) then
		local ownerName = C.call(owner.GetName, owner)
		fields.owner = C.plainString(ownerName) and ownerName or "<unnamed>"
	end
	local info = C.call(tip.GetPrimaryTooltipInfo, tip)
	if C.readableTable(info) then
		fields.getter = C.plainString(info.getterName) and info.getterName or nil
		fields.args = info.getterArgs
	end
	local shown = C.call(tip.IsVisible, tip)
	if C.readable(shown) then
		fields.shown = shown == true
	end
	return fields
end

function Tooltip.lines(soul, dateFn)
	local first
	if soul.unknown then
		first = "|cff" .. UNKNOWN_COLOR .. "Unknown soul|r"
	else
		first = "Soul of |cff" .. (soul.color or "ffffff") .. (soul.name or "?") .. "|r"
	end
	local second = soul.zone or ""
	if soul.pending then
		second = second ~= "" and (second .. " \194\183 name pending") or "name pending"
	elseif soul.time and dateFn then
		second = second .. " \194\183 " .. dateFn("%d %b %Y", soul.time)
	end
	return first, second
end

local function soulFor(guid)
	local db = ns.db
	if not db then
		return nil
	end
	local soul = ns.Shards.soulOf(db.shardSouls, guid)
	if soul then
		return soul
	end
	local held = ns.Shards.pendingOf(db.shardSouls, guid)
	if held then
		local ctx = type(held.ctx) == "table" and held.ctx or {}
		local zone = type(ctx.zone) == "string" and ctx.zone or nil
		return { name = ns.Capture.UNKNOWN_SOUL, unknown = true, pending = true, zone = zone }
	end
	return nil
end

local function titleOf(tip)
	local fs = tip.TextLeft1
	if not fs then
		local name = ns.Capture.call(tip.GetName, tip)
		if ns.Capture.plainString(name) then
			fs = _G[name .. "TextLeft1"]
		end
	end
	if type(fs) == "table" and fs.SetText then
		return fs
	end
	return nil
end

local function addLines(tip, soul)
	local first, second = Tooltip.lines(soul, date)
	local title = titleOf(tip)
	if title then
		title:SetText(first)
		title:SetTextColor(0.79, 0.66, 1)
	else
		tip:AddLine(first, 0.79, 0.66, 1)
	end
	tip:AddLine(second, 0.6, 0.56, 0.69)
	tip:Show()
end

local function guidOf(tip, data)
	local C = ns.Capture
	if C.plainString(data.guid) then
		return data.guid
	end
	local info = C.call(tip.GetPrimaryTooltipInfo, tip)
	if not C.readableTable(info) or not C.readable(info.getterName) or info.getterName ~= "GetBagItem" then
		return nil
	end
	local args = info.getterArgs
	if not C.readableTable(args) then
		return nil
	end
	local bag, slot = args[1], args[2]
	if C.plainNumber(bag) and C.plainNumber(slot) then
		return C.itemGuid(bag, slot)
	end
	return nil
end

local function changeable(tip)
	local C = ns.Capture
	if type(tip) ~= "table" then
		return false
	end
	local forbidden = C.call(tip.IsForbidden, tip)
	if not C.readable(forbidden) or forbidden then
		return false
	end
	local R = C_RestrictedActions
	if R and R.CheckAllowProtectedFunctions then
		local allowed = C.call(R.CheckAllowProtectedFunctions, tip, true)
		if not C.readable(allowed) or not allowed then
			return false
		end
	end
	return true
end

function Tooltip.onItem(tip, data)
	local C = ns.Capture
	if not C.readableTable(data) or not C.plainNumber(data.id) or data.id ~= ns.Shards.ITEM_ID then
		return
	end
	if not changeable(tip) then
		log("shard:locked", "tip", "shard tooltip can't be changed now (forbidden or protected)")
		return
	end
	local guid = guidOf(tip, data)
	local soul = soulFor(guid)
	log("shard:" .. tostring(guid), "tip", "shard tooltip", function()
		local fields = source(tip)
		fields.shard = guid and short(guid)
		fields.soul = soul and soul.name
		fields.unknown = soul and soul.unknown
		fields.pending = soul and soul.pending
		fields.known = guid ~= nil and ns.db ~= nil and type(ns.db.shardSouls) == "table"
			and ns.db.shardSouls[guid] ~= nil
		return fields
	end)
	if soul then
		addLines(tip, soul)
	end
end

function Tooltip.onSetBagItem(tip, bag, slot)
	local C = ns.Capture
	if not C.plainNumber(bag) or not C.plainNumber(slot) then
		return
	end
	local itemID = C.call(C_Container.GetContainerItemID, bag, slot)
	if not C.plainNumber(itemID) or itemID ~= ns.Shards.ITEM_ID then
		return
	end
	local soul = soulFor(C.itemGuid(bag, slot))
	if soul then
		addLines(tip, soul)
	end
end

function Tooltip.caughtLine(count)
	if type(count) ~= "number" or count < 1 then
		return nil
	end
	if count == 1 then
		return "Soul collected"
	end
	return "Soul collected \195\151" .. count
end

local function caughtCount(unit)
	local C, dex = ns.Capture, ns.dex
	if not dex then
		return nil
	end
	local name, second = C.call(UnitName, unit)
	if C.isUnknownName(name) then
		log("unit:" .. unit .. ":" .. (C.readable(name) and tostring(name) or "secret"), "tip",
			"unit tooltip: name hidden or unknown", { unit = unit, name = name, guid = C.call(UnitGUID, unit) })
		return nil
	end
	local guid = C.call(UnitGUID, unit)
	guid = C.plainString(guid) and guid or nil
	local isPlayer = C.call(UnitIsPlayer, unit)
	if not C.readable(isPlayer) then
		log("unit:" .. name, "tip", "unit tooltip: player flag hidden", { unit = unit, name = name })
		return nil
	end
	local count
	if isPlayer then
		local realm = C.call(GetRealmName)
		local full = ns.Friends.fullName(name, C.plainString(second) and second or nil)
		count = dex:playerCaught(full, C.plainString(realm) and realm or nil)
	else
		local kind = C.call(UnitClassification, unit)
		count = dex:mobCaught(name, C.npcIdFromGuid(guid), C.plainString(kind) and kind or nil)
	end
	log("unit:" .. name, "tip", "unit tooltip", {
		unit = unit, name = name, second = second, player = isPlayer, guid = guid and short(guid),
		npc = C.npcIdFromGuid(guid), count = count,
	})
	return count
end

local function addCaughtLine(tip, unit)
	local line = Tooltip.caughtLine(caughtCount(unit))
	if line then
		tip:AddLine(line, 0.79, 0.66, 1)
		tip:Show()
	end
end

function Tooltip.bountyLine(unit)
	local C, db = ns.Capture, ns.db
	local book = db and db.blackBook
	if not (book and ns.BlackBook and ns.BookView) then
		return nil
	end
	local isPlayer = C.call(UnitIsPlayer, unit)
	if not (C.readable(isPlayer) and isPlayer) then
		return nil
	end
	local name, second = C.call(UnitName, unit)
	if C.isUnknownName(name) then
		return nil
	end
	local full = ns.Friends.fullName(name, C.plainString(second) and second or nil)
	local me = ns.Net and ns.Net.myName and ns.Net.myName() or nil
	local target = ns.BlackBook.cleanName(full)
	if not (target and ns.BlackBook.hasOpen(book, target)) then
		return nil
	end
	return ns.BookView.tooltipLine(ns.BlackBook.openFor(book, target), me, ns.BlackBook.isWanted(book, target))
end

local function addBountyLine(tip, unit)
	local line = Tooltip.bountyLine(unit)
	if line then
		tip:AddLine(line, 1, 0.6, 0.35)
		tip:Show()
	end
end

local function unitOf(tip)
	local C = ns.Capture
	local _, unit = C.call(tip.GetUnit, tip)
	if C.plainString(unit) then
		return unit
	end
	return nil
end

function Tooltip.onUnit(tip)
	local settings = ns.db and ns.db.settings
	if type(settings) == "table" and settings.unitTooltip == false then
		return
	end
	if not changeable(tip) then
		log("unit:locked", "tip", "unit tooltip can't be changed now (forbidden or protected)")
		return
	end
	local unit = unitOf(tip)
	if unit then
		addCaughtLine(tip, unit)
		addBountyLine(tip, unit)
	else
		log("unit:none", "tip", "unit tooltip: no readable unit token")
	end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
	pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, Tooltip.onItem)
	if Enum.TooltipDataType.Unit ~= nil then
		pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit, Tooltip.onUnit)
	end
elseif GameTooltip then
	pcall(hooksecurefunc, GameTooltip, "SetBagItem", Tooltip.onSetBagItem)
	pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", Tooltip.onUnit)
end
