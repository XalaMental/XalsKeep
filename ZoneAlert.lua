-- ZoneAlert.lua
-- Xal's Keep - the one floating zone alert for the whole collection suite.
--
-- With the Keep installed, Reins, Warchest, Emporium and Armoire don't show
-- their own floating zone icons at all - the rook is the only one. Each
-- addon still works out what's in this zone for itself (the exact same
-- zone-matching its own icon always used) and registers a count function
-- here; when its own data changes it calls XalsKeep:ZoneUpdated() so the
-- rook can recount. The rook shows whenever any of them has something here,
-- with the total on the badge and the per-addon split in the tooltip.
--
-- Separate from the minimap button - this one only appears while the zone
-- you're standing in has something to collect.
--
-- Glow and badge are the same technique every family zone alert uses
-- (Interface\Cooldown\star4 ADD-blended at 1.875x, 0.35-0.85 alpha bounce
-- over 1.1s; Blizzard's round Indicator-Gray recolored for the badge with a
-- background-colored ring behind it).

local addonName, addonTable = ...
local ZoneAlert = addonTable.ZoneAlert
local Brand     = addonTable.BrandStyle

local ICON_SIZE = 40
local ICON_PATH = "Interface\\AddOns\\XalsKeep\\Textures\\MinimapIcon_v1.png"
local BADGE_RATIO = 22 / 64
-- Where Reins' own zone icon used to sit - the rook takes its place.
local DEFAULT_POS = { x = 250, y = 260 }

local counters = {}   -- key -> function returning how many are in this zone
local icon

local function GetDB()
    if type(XalsKeepDB) ~= "table" then XalsKeepDB = {} end
    return XalsKeepDB
end

local function IsEnabled()
    return not GetDB().zoneIconHide
end

-- Every registered addon's count for the zone you're in, biggest first.
local function ZoneCounts()
    local list, total = {}, 0
    for key, fn in pairs(counters) do
        local ok, n = pcall(fn)
        n = ok and tonumber(n) or 0
        if n > 0 then
            list[#list + 1] = { key = key, count = n }
            total = total + n
        end
    end
    table.sort(list, function(a, b) return a.count > b.count end)
    return list, total
end

local function BuildIcon()
    if icon then return icon end

    local f = CreateFrame("Button", "XalsKeepZoneAlertIcon", UIParent)
    f:SetSize(ICON_SIZE, ICON_SIZE)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f:SetScale(GetDB().zoneIconScale or 1.0)

    local pos = GetDB().zoneIconPos
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", DEFAULT_POS.x, DEFAULT_POS.y)
    end

    -- Two layers of the same glow. A dark red ADD-blended glow on its own
    -- adds almost nothing to a bright background (it was invisible over
    -- Silvermoon's pale stone), so a normal-blended copy sits under it to
    -- tint bright backgrounds, while the ADD copy carries it on dark ones.
    -- The normal-blended layer has to be our own ZoneGlow.png: star4 has no
    -- transparency, only black, which ADD ignores but BLEND draws as a dark
    -- square. 2.4x the icon, same as Armoire's and Warchest's glow.
    local GLOW_SIZE = ICON_SIZE * 2.4
    local glowBase = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    glowBase:SetTexture("Interface\\AddOns\\XalsKeep\\Textures\\ZoneGlow.png")
    glowBase:SetBlendMode("BLEND")
    glowBase:SetSize(GLOW_SIZE, GLOW_SIZE)
    glowBase:SetPoint("CENTER")
    glowBase:SetVertexColor(Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])

    local glow = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    glow:SetTexture("Interface\\Cooldown\\star4")
    glow:SetBlendMode("ADD")
    glow:SetSize(GLOW_SIZE, GLOW_SIZE)
    glow:SetPoint("CENTER")
    glow:SetVertexColor(Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    f.glow = glow

    -- Same pulse on both layers, started and stopped together.
    local function Pulse(tex)
        local group = tex:CreateAnimationGroup()
        group:SetLooping("BOUNCE")
        local a = group:CreateAnimation("Alpha")
        a:SetFromAlpha(0.35)
        a:SetToAlpha(0.85)
        a:SetDuration(1.1)
        a:SetSmoothing("IN_OUT")
        return group
    end
    local baseAnim, addAnim = Pulse(glowBase), Pulse(glow)
    f.glowAnim = {
        Play      = function() baseAnim:Play(); addAnim:Play() end,
        Stop      = function() baseAnim:Stop(); addAnim:Stop() end,
        IsPlaying = function() return addAnim:IsPlaying() end,
    }

    local tex = f:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints()
    tex:SetTexture(ICON_PATH)

    local badgeSize = math.floor(ICON_SIZE * BADGE_RATIO + 0.5)
    local badgeRing = f:CreateTexture(nil, "OVERLAY", nil, 1)
    badgeRing:SetTexture("Interface\\COMMON\\Indicator-Gray")
    badgeRing:SetSize(badgeSize + 4, badgeSize + 4)
    badgeRing:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 4, -4)
    badgeRing:SetVertexColor(Brand.BG[1], Brand.BG[2], Brand.BG[3])

    local badge = f:CreateTexture(nil, "OVERLAY", nil, 2)
    badge:SetTexture("Interface\\COMMON\\Indicator-Gray")
    badge:SetSize(badgeSize, badgeSize)
    badge:SetPoint("CENTER", badgeRing, "CENTER", 0, 0)
    badge:SetVertexColor(Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])

    local badgeText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    badgeText:SetPoint("CENTER", badge, "CENTER", 0, 0)
    badgeText:SetTextColor(1, 1, 1, 1)
    f.badgeText = badgeText

    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    -- Saved straight from GetPoint, same as Warchest's icon - the offsets
    -- come back in the icon's own scale, so they restore correctly at any
    -- icon size.
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        GetDB().zoneIconPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)

    -- Either button: open the Keep on the Zone view of whichever addon has
    -- the most here. The rest are one click away in the sidebar.
    f:SetScript("OnClick", function()
        local list = ZoneCounts()
        if list[1] then
            addonTable.Hub:ShowZone(list[1].key)
        else
            addonTable.Hub:Show()
        end
    end)

    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Xal's Keep", Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
        local list = ZoneCounts()
        for i = 1, #list do
            GameTooltip:AddDoubleLine(addonTable.Hub:LabelFor(list[i].key), tostring(list[i].count),
                0.85, 0.85, 0.85, 1, 1, 1)
        end
        GameTooltip:AddLine("|cff999999Click|r to see what's in this zone")
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)

    icon = f
    return f
end

function ZoneAlert:Update()
    local _, total = ZoneCounts()
    if not IsEnabled() or total == 0 then
        if icon then
            icon.glowAnim:Stop()
            icon:Hide()
        end
        return
    end

    local f = BuildIcon()
    f.badgeText:SetText(tostring(total))
    f:Show()
    if not f.glowAnim:IsPlaying() then f.glowAnim:Play() end
end

-- Several addons can report on the same zone change at once - coalesce
-- them into one recount.
local pending = false
function ZoneAlert:QueueUpdate()
    if pending then return end
    pending = true
    C_Timer.After(0.2, function()
        pending = false
        ZoneAlert:Update()
    end)
end

-- Called as each addon loads, before login - no recount here, the data
-- isn't ready yet. The addons report in once it is, and Init recounts.
function ZoneAlert:RegisterCounter(key, fn)
    counters[key] = fn
end

-- ── Settings hooks ───────────────────────────────────────────────
function ZoneAlert:SetShown(shown)
    GetDB().zoneIconHide = not shown
    self:Update()
end

function ZoneAlert:ApplyScale()
    if icon then icon:SetScale(GetDB().zoneIconScale or 1.0) end
end

function ZoneAlert:ResetPosition()
    GetDB().zoneIconPos = nil
    if icon then
        icon:ClearAllPoints()
        icon:SetPoint("CENTER", UIParent, "CENTER", DEFAULT_POS.x, DEFAULT_POS.y)
    end
end

-- Login: the addons report as they come up, but recount once things have
-- settled too, in case one of them had nothing to say yet.
function ZoneAlert:Init()
    C_Timer.After(3, function() ZoneAlert:Update() end)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
frame:SetScript("OnEvent", function()
    ZoneAlert:QueueUpdate()
end)
