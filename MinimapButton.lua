-- MinimapButton.lua
-- Xal's Keep
--
-- The minimap launcher icon, via LibDataBroker + LibDBIcon - same setup as
-- the rest of the family. Left-click opens the Keep on whichever tab was
-- open last, right-click opens options.
local addonName, addonTable = ...
local MinimapButton = addonTable.MinimapButton

-- Full custom-shaped icon rather than Blizzard's circular border/mask.
-- Explicit .png extension so a stale same-named .tga can never win.
local MINIMAP_ICON = "Interface\\AddOns\\XalsKeep\\Textures\\MinimapIcon_v1.png"
local MINIMAP_ICON_SIZE = 34

function MinimapButton:Register()
    local ldb = LibStub("LibDataBroker-1.1"):NewDataObject("XalsKeep", {
        type = "launcher",
        text = "Xal's Keep",
        icon = MINIMAP_ICON,
        OnClick = function(_, button)
            if button == "RightButton" then
                addonTable.SettingsPanel:Open()
            else
                addonTable.Hub:Toggle()
            end
        end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine("Xal's Keep")
            tooltip:AddLine("|cff999999Left-click|r to open the Keep")
            tooltip:AddLine("|cff999999Right-click|r for options")
        end,
    })

    XalsKeepDB.minimap = XalsKeepDB.minimap or { hide = false }
    local icon = LibStub("LibDBIcon-1.0")
    icon:Register("XalsKeep", ldb, XalsKeepDB.minimap)

    if icon.SetButtonSize then
        icon:SetButtonSize("XalsKeep", MINIMAP_ICON_SIZE)
        icon:RemoveButtonBorder("XalsKeep")
        icon:RemoveButtonBackground("XalsKeep")
        icon:SetButtonIcon("XalsKeep", MINIMAP_ICON, MINIMAP_ICON_SIZE, "CENTER", 0, 0)
    end
end

-- Backing the Options checkbox - LibDBIcon's own Show/Hide API.
function MinimapButton:SetShown(shown)
    XalsKeepDB.minimap = XalsKeepDB.minimap or { hide = false }
    XalsKeepDB.minimap.hide = not shown

    local icon = LibStub("LibDBIcon-1.0", true)
    if not icon then return end

    if shown then
        icon:Show("XalsKeep")
    else
        icon:Hide("XalsKeep")
    end
end
