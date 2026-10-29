-- ChatCommands.lua
-- Xal's Keep - /xk and /keep.
--
-- The power-user fallback; the minimap button is the main way in.

local addonName, addonTable = ...
local ChatCommands = addonTable.ChatCommands

local ACCENT = "|cff681417"
local WHITE  = "|cffffffff"
local RESET  = "|r"

local function Say(msg)
    print(ACCENT .. "Xal's Keep:" .. RESET .. " " .. msg)
end

local function ShowHelp()
    Say("commands")
    print("  " .. WHITE .. "/xk" .. RESET .. " - open or close the Keep")
    print("  " .. WHITE .. "/xk reins" .. RESET .. ", " .. WHITE .. "warchest" .. RESET .. ", "
        .. WHITE .. "emporium" .. RESET .. ", " .. WHITE .. "armoire" .. RESET .. " - open on that tab")
    print("  " .. WHITE .. "/xk options" .. RESET .. " - open options")
    print("  " .. WHITE .. "/keep" .. RESET .. " works the same way")
end

local TABS = { reins = true, warchest = true, emporium = true, armoire = true }

function ChatCommands:Handle(input)
    local cmd = strtrim(input or ""):lower()

    if cmd == "" then
        addonTable.Hub:Toggle()
    elseif TABS[cmd] then
        addonTable.Hub:Show(cmd)
    elseif cmd == "options" or cmd == "config" then
        addonTable.SettingsPanel:Open()
    elseif cmd == "help" then
        ShowHelp()
    else
        Say("unknown command " .. WHITE .. cmd .. RESET .. ".")
        ShowHelp()
    end
end

SLASH_XALSKEEP1 = "/xk"
SLASH_XALSKEEP2 = "/keep"
SlashCmdList["XALSKEEP"] = function(input)
    ChatCommands:Handle(input)
end
