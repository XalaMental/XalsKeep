-- Engine.lua
-- Xal's Keep - startup and saved variables.
--
-- Deliberately small: the collection addons do all the real work and only
-- register their windows with the Keep (see Hub.lua). This just gets the
-- Keep's own pieces up at login.

local addonName, addonTable = ...
local Engine = addonTable.Engine

local frame = CreateFrame("Frame")

local function EnsureDB()
    if type(XalsKeepDB) ~= "table" then XalsKeepDB = {} end
end

function Engine:Init()
    EnsureDB()
    addonTable.SettingsPanel:Init()
    addonTable.MinimapButton:Register()
    addonTable.ZoneAlert:Init()
    addonTable.WhatsNew:CheckAndShow()
end

frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        Engine:Init()
    end
end)
