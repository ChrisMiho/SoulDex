local addonName, ns = ...

local Button = {}
ns.MinimapButton = Button

local ICON = "Interface\\AddOns\\SoulDex\\art\\rank8.tga"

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

function Button.on()
	local saved = ns.db and ns.db.minimap
	return not (type(saved) == "table" and saved.hide)
end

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
