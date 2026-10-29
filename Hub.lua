-- Hub.lua
-- Xal's Keep - the one window the collection addons live in.
--
-- Reins, Warchest, Emporium and Armoire each register themselves here when
-- they load (each lists XalsKeep as an OptionalDep, so the Keep is always
-- loaded first when it's installed). Only the addons actually installed ever
-- register, so the sidebar shows exactly what this player has.
--
-- Each addon builds its own main window exactly as it always has; the Keep
-- only gives it a place to sit. Registering hands over two callbacks:
--   attach(container) - re-home the addon's window into the Keep's content
--                       area and return it (the addon hides its own
--                       background, border and Close, since the Keep has
--                       those)
--   show()            - refresh and show that window, the same as the
--                       addon's own open path
-- The addon's own Toggle/Show calls route back here while the Keep is
-- installed, which is how its minimap button, slash command and zone alert
-- all land on its tab.
--
-- Layout follows the approved mockup (design/hub_mockup.html) and the
-- standalone-window standard: centered title, header divider at y=80,
-- 132px sidebar with a vertical divider, content to the right.

local addonName, addonTable = ...
local Hub   = addonTable.Hub
local Brand = addonTable.BrandStyle

local SIDEBAR_W = 132
-- Wide enough for the widest addon window (Warchest's tracker, 460) and tall
-- enough for the tallest (Warchest/Armoire, 560). Narrower windows sit
-- centered, and every window is stretched to this height - their lists are
-- anchored top and bottom, so they just show a few more rows.
local CONTENT_W, CONTENT_H = 460, 560
local CONTENT_TOP = 84
local WIN_W = Brand.SAFE_MARGIN + SIDEBAR_W + 10 + Brand.LINE_THICKNESS + 4 + CONTENT_W + 4
local WIN_H = CONTENT_TOP + CONTENT_H + 2

-- Fixed sidebar order, whatever order the addons happen to load in.
local ORDER = { reins = 1, warchest = 2, emporium = 3, armoire = 4 }

local registered = {}   -- key -> spec
local window, container, sidebar, emptyText
local links = {}
local current

local function GetDB()
    if type(XalsKeepDB) ~= "table" then XalsKeepDB = {} end
    return XalsKeepDB
end

local function SortedKeys()
    local keys = {}
    for key in pairs(registered) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b)
        return (ORDER[a] or 99) < (ORDER[b] or 99)
    end)
    return keys
end

-- Selected link in the one accent color, the rest the muted sidebar color -
-- the family-wide pattern for a list where exactly one item is current.
local function UpdateLinkLook()
    for key, btn in pairs(links) do
        local c = (key == current) and Brand.HEADER_COLOR or Brand.SIDEBAR_UNSELECTED
        btn.label:SetTextColor(c[1], c[2], c[3], 1)
    end
end

local function BuildSidebarLinks()
    local keys = SortedKeys()
    local previous
    for i = 1, #keys do
        local key = keys[i]
        local btn = links[key]
        if not btn then
            btn = Brand.MakeTextLink(sidebar, registered[key].label, function()
                Hub:Show(key)
            end, 15, true)
            -- The hover handler would otherwise leave a link white.
            btn:SetScript("OnLeave", UpdateLinkLook)
            links[key] = btn
        end
        btn:ClearAllPoints()
        if previous then
            btn:SetPoint("TOP", previous, "BOTTOM", 0, -4)
        else
            -- Buffer below the header divider goes on the first link, not on
            -- the sidebar frame, so the vertical divider keeps its full
            -- height (standalone-window standard).
            btn:SetPoint("TOP", sidebar, "TOP", 0, -32)
        end
        previous = btn
    end
    emptyText:SetShown(#keys == 0)
    UpdateLinkLook()
end

local function BuildWindow()
    if window then return window end

    local f = CreateFrame("Frame", "XalsKeepWindow", UIParent)
    tinsert(UISpecialFrames, "XalsKeepWindow") -- Escape closes it
    f:SetSize(WIN_W, WIN_H)
    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        GetDB().windowPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    f:SetClampedToScreen(true)

    -- Distinct default offset, checked against every other Xal's window.
    local pos = GetDB().windowPos
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 240, -200)
    end

    Brand.ApplyBackground(f)
    Brand.DrawBorder(f, 1)

    Brand.Title(f, "Xal's Keep", 32, "TOP", f, "TOP", 0, -20)
    Brand.DrawHeaderDivider(f, Brand.SAFE_MARGIN, 80, WIN_W - Brand.SAFE_MARGIN * 2)

    sidebar = CreateFrame("Frame", nil, f)
    sidebar:SetPoint("TOPLEFT", f, "TOPLEFT", Brand.SAFE_MARGIN, -88)
    sidebar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", Brand.SAFE_MARGIN, Brand.SAFE_MARGIN)
    sidebar:SetWidth(SIDEBAR_W)

    local vDivider = f:CreateTexture(nil, "ARTWORK")
    vDivider:SetColorTexture(Brand.DIVIDER_COLOR[1], Brand.DIVIDER_COLOR[2], Brand.DIVIDER_COLOR[3], 1)
    vDivider:SetWidth(Brand.LINE_THICKNESS)
    vDivider:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 10, 0)
    vDivider:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMRIGHT", 10, 0)

    -- Where each addon's window gets re-homed. Mouse stays off so a click on
    -- empty space falls through to the Keep window and drags it.
    container = CreateFrame("Frame", nil, f)
    container:SetSize(CONTENT_W, CONTENT_H)
    container:SetPoint("TOPLEFT", vDivider, "TOPRIGHT", 4, -(CONTENT_TOP - 88))

    emptyText = Brand.FS(f, "None of Xal's collection addons are installed yet.\n\n"
        .. "The Keep is home to Reins, Warchest, Emporium and Armoire - "
        .. "install any of them and they'll show up here.",
        Brand.BODY_FONT_PATH, 13, nil, 0.62, 0.62, 0.62)
    emptyText:SetPoint("CENTER", container, "CENTER", 0, 40)
    emptyText:SetWidth(CONTENT_W - 80)
    emptyText:SetJustifyH("CENTER")
    emptyText:SetWordWrap(true)
    emptyText:Hide()

    -- Version line centered across the content span (divider to right
    -- border), not the whole window, per the footer standard.
    local version = C_AddOns and C_AddOns.GetAddOnMetadata(addonName, "Version") or ""
    if version == "@project-version@" then version = "dev" end
    local footer = Brand.FS(f, "v" .. version .. "  ·  by Xal  ·  A Xal's Creation",
        Brand.BODY_FONT_PATH, 11, nil, Brand.GOLD[1], Brand.GOLD[2], Brand.GOLD[3])
    footer:SetPoint("BOTTOMLEFT", vDivider, "BOTTOMRIGHT", 12, 2)
    footer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -Brand.SAFE_MARGIN, Brand.SAFE_MARGIN + 2)
    footer:SetJustifyH("CENTER")
    footer:SetAlpha(0.7)

    -- Same spot every addon window keeps its own Close in, so it lands where
    -- players already reach for it. Those are hidden while hosted.
    local close = Brand.MakeCloseButton(f, function() f:Hide() end)
    close:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -Brand.SAFE_MARGIN - 4, Brand.SAFE_MARGIN)
    -- Sidebar links measure their width once at creation, before the window
    -- has ever been on screen; re-measure on show, same fix the addons use.
    -- Once more a tick later: Inter SemiBold can still be loading into the
    -- font cache the first time, which is what threw off Reins' tab widths.
    local function RemeasureLinks()
        for _, btn in pairs(links) do btn:Remeasure() end
    end
    f:SetScript("OnShow", function()
        RemeasureLinks()
        C_Timer.After(0, RemeasureLinks)
    end)

    f:Hide()
    window = f
    BuildSidebarLinks()
    return f
end

-- ── Public API (global, for the collection addons) ───────────────
XalsKeep = XalsKeep or {}

function XalsKeep:Register(key, spec)
    if type(key) ~= "string" or type(spec) ~= "table" then return end
    if type(spec.attach) ~= "function" or type(spec.show) ~= "function" then return end
    registered[key] = spec
    if window then BuildSidebarLinks() end
end

function XalsKeep:Show(key) return Hub:Show(key) end
function XalsKeep:Toggle(key) return Hub:Toggle(key) end

-- Zone alert: each addon hands over a function returning how many of its
-- things are in the zone you're standing in, and calls ZoneUpdated()
-- whenever that might have changed. The rook (ZoneAlert.lua) does the rest.
function XalsKeep:RegisterZoneCount(key, fn)
    if type(key) ~= "string" or type(fn) ~= "function" then return end
    addonTable.ZoneAlert:RegisterCounter(key, fn)
end

function XalsKeep:ZoneUpdated()
    addonTable.ZoneAlert:QueueUpdate()
end

function XalsKeep:IsShowing(key)
    return window and window:IsShown() and current == key
end

-- ── Internal ─────────────────────────────────────────────────────
function Hub:Show(key)
    local f = BuildWindow()

    key = key or GetDB().lastTab
    if not key or not registered[key] then key = SortedKeys()[1] end

    if current and current ~= key and registered[current] and registered[current].frame then
        registered[current].frame:Hide()
    end
    current = key
    UpdateLinkLook()

    if key then
        GetDB().lastTab = key
        local spec = registered[key]
        if not spec.frame then
            spec.frame = spec.attach(container)
        end
        f:Show()
        spec.show()
    else
        f:Show()
    end
end

-- Opening an addon that's already the one on screen closes the Keep, so its
-- minimap button and slash command still toggle the way they always have.
function Hub:Toggle(key)
    if window and window:IsShown() and (key == nil or key == current) then
        window:Hide()
    else
        self:Show(key)
    end
end

function Hub:IsShown()
    return window and window:IsShown()
end

-- Opens an addon's tab on its Zone view (the rook's click). Each addon's own
-- showZone switches its tab first and then calls back into Show.
function Hub:ShowZone(key)
    local spec = registered[key]
    if spec and spec.showZone then
        spec.showZone()
    else
        self:Show(key)
    end
end

function Hub:LabelFor(key)
    return registered[key] and registered[key].label or key
end

-- Registered addons in sidebar order, for the settings window.
function Hub:Registered()
    local keys, list = SortedKeys(), {}
    for i = 1, #keys do
        list[i] = { key = keys[i], spec = registered[keys[i]] }
    end
    return list
end
