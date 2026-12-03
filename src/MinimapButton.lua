-- The minimap button: the top rank's emblem on the minimap's edge, drawn by LibDBIcon
-- from a LibDataBroker launcher, the way most addons do it, so minimap-button bags and
-- broker bars pick it up too. A click opens or closes the window, a right-click the
-- options (the same as the addon list's entry, Init.lua); drag it round the edge. Its
-- place and whether it is shown are saved per character in db.minimap
-- (Settings.minimap). Game code.
local addonName, ns = ...

local Button = {}
ns.MinimapButton = Button

local ICON = "Interface\\AddOns\\SoulDex\\art\\rank8.tga"

-- LibDataBroker and LibDBIcon, or nil when either is missing (an unbuilt checkout).
local function libs()
	if not LibStub then
		return nil
	end
	local ldb = LibStub("LibDataBroker-1.1", true)
	local dbIcon = LibStub("LibDBIcon-1.0", true)
	if ldb and dbIcon then
		return ldb, dbIcon
	end
	return nil
end

-- Whether the player wants the button (the options switch): on unless switched off.
function Button.on()
	local saved = ns.db and ns.db.minimap
	return not (type(saved) == "table" and saved.hide)
end

-- The options switch: shows or hides the button at once and saves the choice.
function Button.setOn(on)
	if not (ns.db and type(ns.db.minimap) == "table") then
		return
	end
	ns.db.minimap.hide = (not on) or nil
	local _, dbIcon = libs()
	if dbIcon and dbIcon:IsRegistered(addonName) then
		if on then
			dbIcon:Show(addonName)
		else
			dbIcon:Hide(addonName)
		end
	end
end

local function start(db)
	db.minimap = ns.Settings.minimap(db.minimap)
	local ldb, dbIcon = libs()
	if not ldb or dbIcon:IsRegistered(addonName) then
		return
	end
	local launcher = ldb:NewDataObject(addonName, {
		type = "launcher",
		label = "SoulDex",
		icon = ICON,
		OnClick = function(_, button)
			SoulDex_OnAddonCompartmentClick(addonName, button)
		end,
		OnTooltipShow = function(tooltip)
			tooltip:AddLine(ns.CompartmentTitle())
			for _, line in ipairs(ns.CompartmentLines()) do
				tooltip:AddLine(line, 1, 1, 1)
			end
		end,
	})
	if launcher then
		dbIcon:Register(addonName, launcher, db.minimap)
	end
end

ns.onLoaded = ns.onLoaded or {}
table.insert(ns.onLoaded, start)
