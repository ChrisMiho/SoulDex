local addonName, ns = ...

local function GetVersion()
	local version = C_AddOns.GetAddOnMetadata(addonName, "Version")
	if type(version) ~= "string" or version == "" or version:find("@", 1, true) then
		return "dev"
	end
	return version
end

local function Print(text)
	DEFAULT_CHAT_FRAME:AddMessage("|cff9482c9SoulDex|r " .. text)
end

ns.version = GetVersion()
ns.Print = Print

local HELP = {
	"/souldex - open or close the SoulDex",
	"/souldex options - popup, sound, announcement and window switches",
	"/souldex find <text> - look a soul up by name",
	"/souldex add <name> - follow a friend's dex by name",
	"/souldex remove <name> - stop following them",
	"/souldex bounty <name> - put an enemy player in the Black Book",
	"/souldex bounty - open the Black Book",
	"/souldex scale <60-160> - the window's size in percent",
	"/souldex reset - put the window back in the middle, at normal size",
	"/souldex test - show a sample popup",
	"/souldex test <1-8> - the sample as that rank would see it",
	"/souldex test bounty - a sample bounty popup",
	"/souldex version - the version you are running",
	"/souldex log - the diagnostic log (on in alpha builds): on, off, clear, mark <note>",
	"/dex works everywhere in place of /souldex",
}

local function shownVersion()
	local version = ns.version
	if version ~= "dev" and not version:find("^v") then
		version = "v" .. version
	end
	return version
end

local actions = {}

function actions.toggle()
	if ns.UI then
		ns.UI.toggle()
	end
end

function actions.options()
	if ns.Options then
		ns.Options.toggle()
	end
end

function actions.version()
	Print("version " .. shownVersion() .. ".")
end

function actions.reset()
	if ns.UI and ns.db then
		ns.UI.resetWindow()
		if ns.Options and ns.Options.refresh then
			ns.Options.refresh()
		end
		Print("The window is back in the middle of the screen, at normal size.")
	end
end

function actions.scale(arg)
	if not (ns.UI and ns.db) then
		return
	end
	if not ns.Settings.scale(arg) then
		Print("The scale is a number from 60 to 160 (percent), like /souldex scale 120.")
		return
	end
	Print("Window scale: " .. ns.Settings.percent(ns.UI.setScale(arg)) .. ".")
	if ns.Options and ns.Options.refresh then
		ns.Options.refresh()
	end
end

function actions.find(arg)
	if not (ns.dex and ns.View) then
		Print("SoulDex is still loading.")
		return
	end
	for _, line in ipairs(ns.View.findLines(ns.dex, arg, LOCALIZED_CLASS_NAMES_MALE)) do
		Print(line)
	end
end

function actions.bounty(arg)
	if arg == nil then
		if ns.UI and ns.UI.showBook and ns.db then
			ns.UI.showBook()
		else
			Print("SoulDex is still loading.")
		end
	elseif ns.BookNet and ns.db then
		ns.BookNet.post(arg)
	else
		Print("SoulDex is still loading.")
	end
end

function actions.log(arg)
	if ns.DebugLog then
		ns.DebugLog.command(arg)
	end
end

local function printHelp()
	Print("commands:")
	for _, line in ipairs(HELP) do
		Print(line)
	end
end

function actions.test(arg)
	if not (ns.Options and ns.Options.testPopup) then
		return
	end
	if arg == nil then
		ns.Options.testPopup()
		return
	end
	if type(arg) == "string" and arg:lower() == "bounty" then
		if ns.Options.testBounty then
			ns.Options.testBounty()
		end
		return
	end
	local rank = ns.ToastFx and ns.ToastFx.rank(arg)
	if rank then
		ns.Options.testPopup(nil, rank)
	else
		printHelp()
	end
end

function ns.OnSlash(msg)
	local action, arg = ns.Settings.parseCommand(msg)
	if action == "add" or action == "remove" then
		local fn = ns.Net and (action == "add" and ns.Net.addFriend or ns.Net.removeFriend)
		if fn then
			fn(arg)
		else
			Print("Friends aren't available yet.")
		end
	elseif actions[action] then
		actions[action](arg)
	else
		printHelp()
	end
end

SLASH_SOULDEX1 = "/souldex"
SLASH_SOULDEX2 = "/dex"
SlashCmdList.SOULDEX = function(msg)
	if ns.OnSlash then
		ns.OnSlash(msg)
	end
end

BINDING_HEADER_SOULDEX = "SoulDex"
BINDING_NAME_SOULDEX_TOGGLE = "Open or close SoulDex"
function SoulDex_Toggle()
	actions.toggle()
end

function SoulDex_OnAddonCompartmentClick(_, button)
	if button == "RightButton" then
		actions.options()
	else
		actions.toggle()
	end
end

function ns.CompartmentTitle()
	return "SoulDex " .. shownVersion()
end

function ns.CompartmentLines()
	local lines = {}
	if ns.dex and ns.Ranks then
		local score = ns.dex:score()
		local pts = ns.View and ns.View.thousands(score) or tostring(score)
		lines[#lines + 1] = ns.Ranks.of(score).name .. " \194\183 " .. pts .. " pts"
	end
	lines[#lines + 1] = "Click to open. Right-click for options."
	return lines
end

function SoulDex_OnAddonCompartmentEnter(_, button)
	if not GameTooltip or type(button) ~= "table" then
		return
	end
	GameTooltip:SetOwner(button, "ANCHOR_LEFT")
	GameTooltip:SetText(ns.CompartmentTitle())
	for _, line in ipairs(ns.CompartmentLines()) do
		GameTooltip:AddLine(line, 1, 1, 1)
	end
	GameTooltip:Show()
end

function SoulDex_OnAddonCompartmentLeave()
	if GameTooltip then
		GameTooltip:Hide()
	end
end

function ns.Greeting()
	local version = shownVersion()
	local rank = ""
	if ns.dex and ns.Ranks then
		local score = ns.dex:score()
		rank = "|cff9dff3a" .. ns.Ranks.of(score).name .. "|r, " .. score .. " pts. "
	end
	return version .. " loaded. " .. rank .. "Type /souldex or /dex to open."
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, loaded)
	if event == "PLAYER_LOGIN" then
		local settings = ns.db and ns.db.settings
		if not (settings and settings.greeting == false) then
			Print(ns.Greeting())
		end
		if ns.dex and ns.Milestones then
			pcall(function()
				local added = ns.Milestones.backfill(ns.dex, time())
				if added > 0 then
					Print("New milestones: |cff9dff3a" .. added .. "|r were already yours. See the Milestones tab.")
				end
			end)
		end
		if ns.dex and ns.Ranks then
			pcall(function()
				if ns.dex:takeRescoreNotice() then
					local score = ns.dex:score()
					Print("Points reworked: raid bosses, world bosses and players now earn mastery stars. "
						.. "Your hunt is now worth |cff9dff3a" .. score .. " pts|r (" .. ns.Ranks.of(score).name .. ").")
				end
			end)
		end
		return
	end
	if loaded ~= addonName then
		return
	end
	SoulDexDB = SoulDexDB or {}
	if ns.DebugLog then
		SoulDexLog = ns.DebugLog.load(SoulDexLog)
	end
	if ns.OnLoaded then
		ns.OnLoaded(SoulDexDB)
	end
	if ns.DebugLog then
		pcall(ns.DebugLog.summary, SoulDexDB)
	end
end)
