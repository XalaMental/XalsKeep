-- SettingsPanel.lua
-- Xal's Keep - settings.
--
-- Template regenerated 2026-10-07 from Xal's Welcome Wagon. EVERY addon's
-- settings window is this layout: sidebar of sections, one small page per
-- section, EVERY setting (and Home) in its own bordered card, window height
-- fitted to the open page, message boxes that wrap and grow. Never one long
-- panel, never header/divider rows instead of cards.
--
-- Two ways in, per the standard: a standalone floating window (the PRIMARY
-- one, opened by /xk options) and an entry in Blizzard's own AddOns list
-- (secondary, so it's findable where people expect it).
--
-- Structure matches Xal's Warchest's real SettingsPanel.lua: header with a
-- centered title + divider and a Close link top-right, a left sidebar of
-- section links, content area to the right, Discord logo pinned to the
-- sidebar's bottom edge. One small page per section; every setting on a
-- page sits in its own bordered card (see NewCard).

local addonName, addonTable = ...
local SettingsPanel = addonTable.SettingsPanel
local Brand         = addonTable.BrandStyle

-- The addon's account-wide SavedVariables table.
local function GetDB()
    if type(_G["XalsKeepDB"]) ~= "table" then _G["XalsKeepDB"] = {} end
    return _G["XalsKeepDB"]
end

local PANEL_NAME = "Xal's Keep"

local SIDEBAR_W = 132
local CONTENT_W = 340
local WIN_W = 14 + SIDEBAR_W + 10 + 2 + 26 + CONTENT_W + 14
-- Height is dynamic: the window fits whichever page is open (FitWindow),
-- never shorter than the sidebar needs.
local MIN_H = 320

local RIGHT_MARGIN = 16
local PANEL_LABEL_FONT_SIZE = 14
local PANEL_DESC_FONT_SIZE  = 13

local window, rootPanel
local sidebar, content
local FitWindow -- defined below; message boxes call it when they grow
local sectionButtons = {}
local activeSection = "Home"

-- ── Cards ────────────────────────────────────────────────────────
-- Every setting lives in its own card - a mini panel with the lighter card
-- fill and thin border (Brand.ApplyCardBackground + Brand.DrawBorder(card, 0),
-- the same pair Roster Roundup / Reins / Armoire use), a title, a short
-- divider under it, then the setting's controls. Cards stack down the page.
--
-- Everything inside a card chains off `card.anchor` (the last element
-- added), so FitCard can size the card from that element's real bottom
-- once the page has drawn - no GetStringHeight guessing.
local CARD_PAD = 10
local CARD_GAP = 12
local pageCards = {}

local function NewCard(parent, title)
    local card = CreateFrame("Frame", nil, parent)
    local prev = pageCards[#pageCards]
    if prev then
        card:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -CARD_GAP)
    else
        card:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    end
    card:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    card:SetHeight(60) -- placeholder; FitCard sets the real height
    Brand.ApplyCardBackground(card)
    Brand.DrawBorder(card, 0)

    if title then
        local t = Brand.FS(card, title, Brand.BODY_FONT_PATH_SEMIBOLD, 14, nil,
            Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
        t:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD, -8)

        local div = card:CreateTexture(nil, "ARTWORK")
        div:SetColorTexture(Brand.DIVIDER_COLOR[1], Brand.DIVIDER_COLOR[2], Brand.DIVIDER_COLOR[3], 1)
        div:SetHeight(Brand.LINE_THICKNESS)
        div:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD, -30)
        div:SetPoint("TOPRIGHT", card, "TOPRIGHT", -CARD_PAD, -30)
        card.anchor = div
    else
        -- Untitled card (e.g. Home): content starts from an invisible top edge.
        local top = card:CreateTexture(nil, "ARTWORK")
        top:SetColorTexture(0, 0, 0, 0)
        top:SetHeight(1)
        top:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD, -2)
        top:SetPoint("TOPRIGHT", card, "TOPRIGHT", -CARD_PAD, -2)
        card.anchor = top
    end
    pageCards[#pageCards + 1] = card
    return card
end

-- Places `elem` under the card's last element, flush with the card's left
-- padding (xNudge shifts it, e.g. -4 for a text link's own inner padding).
local function Place(card, elem, gap, xNudge)
    elem:SetPoint("TOPLEFT", card.anchor, "BOTTOMLEFT", xNudge or 0, -gap)
    card.anchor = elem
end

local function FitCard(card)
    local top, bottom = card:GetTop(), card.anchor and card.anchor:GetBottom()
    if top and bottom then
        card:SetHeight(math.max(40, (top - bottom) + CARD_PAD + 2))
    end
end

-- Wrapped description text.
local function CardDesc(card, text, gap)
    local desc = Brand.FS(card, "", Brand.BODY_FONT_PATH, PANEL_DESC_FONT_SIZE, nil, 0.62, 0.62, 0.62)
    desc:SetPoint("RIGHT", card, "RIGHT", -CARD_PAD, 0)
    desc:SetJustifyH("LEFT")
    desc:SetWordWrap(true)
    desc:SetText(text)
    Place(card, desc, gap)
    return desc
end

-- Checkbox + label + description, writing straight to one DB key.
local function CardToggle(card, label, description, settingKey)
    local db = GetDB()
    local cb = Brand.MakeCheckbox(card, 20)
    cb:SetChecked(db[settingKey] and true or false)
    cb.OnToggle = function(self)
        db[settingKey] = self:GetChecked() and true or false
    end
    Place(card, cb, 10)

    local text = Brand.FS(card, label, Brand.BODY_FONT_PATH, PANEL_LABEL_FONT_SIZE, nil,
        Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    text:SetPoint("LEFT", cb, "RIGHT", 8, 0)
    text:SetPoint("RIGHT", card, "RIGHT", -CARD_PAD, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(true)

    CardDesc(card, description, 4)
end

-- Same as CardToggle, but reads/writes through functions instead of one of
-- the Keep's own DB keys - used for the collection addons' own settings,
-- which live in their own saved variables.
local function CardToggleFn(card, label, description, get, set)
    local cb = Brand.MakeCheckbox(card, 20)
    cb:SetChecked(get() and true or false)
    cb.OnToggle = function(self) set(self:GetChecked() and true or false) end
    Place(card, cb, 10)

    local text = Brand.FS(card, label, Brand.BODY_FONT_PATH, PANEL_LABEL_FONT_SIZE, nil,
        Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    text:SetPoint("LEFT", cb, "RIGHT", 8, 0)
    text:SetPoint("RIGHT", card, "RIGHT", -CARD_PAD, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(true)

    if description then CardDesc(card, description, 4) end
end

local function CardLink(card, label, onClick)
    local link = Brand.MakeTextLink(card, label, onClick, 12)
    Place(card, link, 6, -4)
    -- Next element lines back up with the card padding, not the link's nudge.
    local spacer = card:CreateTexture(nil, "ARTWORK")
    spacer:SetSize(1, 1)
    spacer:SetColorTexture(0, 0, 0, 0)
    spacer:SetPoint("TOPLEFT", link, "BOTTOMLEFT", 4, 0)
    card.anchor = spacer
end

-- Message box: multi-line so the whole message wraps and stays visible,
-- growing taller as it wraps. Chat lines can't contain line breaks, so Enter
-- (or any pasted newline) saves instead of adding one. Saves on focus loss
-- too; blank resets to the default message.
local MSG_MIN_H = 24
local function CardMessageBox(card, settingKey, defaultText)
    local db = GetDB()
    local width = CONTENT_W - CARD_PAD * 2
    local box = Brand.MakeEditBox(card, width, MSG_MIN_H)
    box:SetMultiLine(true)
    box:SetTextInsets(6, 6, 5, 5)
    box:SetMaxLetters(255) -- Blizzard's chat message length limit
    Place(card, box, 10)

    -- Measures the wrapped height with the box's own font and inner width.
    local measure = card:CreateFontString(nil, "OVERLAY")
    measure:SetFont(Brand.BODY_FONT_PATH, 13, "")
    measure:SetWidth(width - 12)
    measure:SetWordWrap(true)
    measure:SetAlpha(0)
    measure:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)

    local function Resize()
        measure:SetText(box:GetText() ~= "" and box:GetText() or " ")
        local h = math.max(MSG_MIN_H, math.ceil(measure:GetStringHeight()) + 10)
        if math.abs(box:GetHeight() - h) > 0.5 then
            box:SetHeight(h)
            if FitWindow then C_Timer.After(0, FitWindow) end
        end
    end

    local function Save(self)
        local text = (self:GetText() or ""):gsub("[\r\n]+", " "):gsub("^%s+", ""):gsub("%s+$", "")
        if text == "" then text = defaultText or "" end
        db[settingKey] = text
        self:SetText(text)
        self:SetCursorPosition(0)
        Resize()
    end

    box:SetScript("OnTextChanged", function(self, userInput)
        if userInput and (self:GetText() or ""):find("[\r\n]") then
            Save(self)
            self:ClearFocus()
            return
        end
        Resize()
    end)
    box:SetScript("OnEnterPressed", function(self) Save(self); self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText(db[settingKey] or "")
        self:ClearFocus()
    end)
    box:SetScript("OnEditFocusLost", Save)

    box:SetText(db[settingKey] or "")
    box:SetCursorPosition(0)
    C_Timer.After(0, Resize) -- re-measure once the page has actually drawn
end

-- OptionsSliderTemplate's Low/High/Text sub-regions are only reachable via
-- the old global-name convention (_G[name.."Low"] etc) - needs a real frame
-- name. Same shape as Warchest's slider helper.
local sliderNameCounter = 0
local function CardSlider(card, label, min, max, step, settingKey, defaultValue, formatFn, onChange)
    local db = GetDB()
    local lbl = Brand.FS(card, label, Brand.BODY_FONT_PATH, PANEL_LABEL_FONT_SIZE, nil,
        Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    Place(card, lbl, 12)

    sliderNameCounter = sliderNameCounter + 1
    local sliderName = "XalsKeepSlider" .. sliderNameCounter
    local slider = CreateFrame("Slider", sliderName, card, "OptionsSliderTemplate")
    slider:SetWidth(CONTENT_W - CARD_PAD * 2 - 16)
    slider:SetMinMaxValues(min, max)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    Place(card, slider, 22, 4)

    local value = tonumber(db[settingKey]) or defaultValue
    slider:SetValue(value)

    _G[sliderName .. "Low"]:SetText("")
    _G[sliderName .. "High"]:SetText("")
    _G[sliderName .. "Text"]:SetText(formatFn(value))
    -- Blizzard's template hardcodes these gold.
    for _, suffix in ipairs({ "Low", "High", "Text" }) do
        _G[sliderName .. suffix]:SetTextColor(Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    end

    slider:SetScript("OnValueChanged", function(_, val)
        val = math.floor(val / step + 0.5) * step
        db[settingKey] = val
        _G[sliderName .. "Text"]:SetText(formatFn(val))
        if onChange then onChange(val) end
    end)
end

-- ── Sidebar link selection ───────────────────────────────────────
-- #323264, confirmed muted color for an unselected sidebar link.
local UNSELECTED_LINK_COLOR = Brand.SIDEBAR_UNSELECTED
local function SetLinkSelected(btn, selected)
    local c = selected and Brand.HEADER_COLOR or UNSELECTED_LINK_COLOR
    btn.label:SetTextColor(c[1], c[2], c[3], 1)
    btn.selected = selected
    btn:SetScript("OnLeave", function()
        local cc = btn.selected and Brand.HEADER_COLOR or UNSELECTED_LINK_COLOR
        btn.label:SetTextColor(cc[1], cc[2], cc[3], 1)
    end)
end

-- ── Home ─────────────────────────────────────────────────────────
-- One untitled card holding the icon, lead line, rule and body text, all
-- centered inside it.
local function BuildHome(parent)
    local card = NewCard(parent, nil)

    local icon = card:CreateTexture(nil, "ARTWORK")
    icon:SetSize(100, 100)
    icon:SetPoint("TOP", card, "TOP", 0, -14)
    icon:SetTexture("Interface\\AddOns\\XalsKeep\\Icon.png")

    local lead = Brand.FS(card, "Everything you've collected, under one roof.",
        Brand.TITLE_FONT_PATH, 16, nil, Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    lead:SetPoint("TOP", icon, "BOTTOM", 0, -14)
    lead:SetWidth(CONTENT_W - CARD_PAD * 2 - 10)
    lead:SetJustifyH("CENTER")
    lead:SetWordWrap(true)

    local rule = card:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3], 1)
    rule:SetPoint("TOP", lead, "BOTTOM", 0, -14)
    rule:SetSize(50, Brand.LINE_THICKNESS)

    local body = Brand.FS(card, "The Keep brings Xal's collection addons together in one window. "
        .. "Reins, Warchest, Emporium and Armoire each get a spot in the sidebar, and each one "
        .. "shows its full tracker right there - zone sections, tabs, search and all.\n\n"
        .. "Every addon still works on its own. The Keep just gives them one home: their "
        .. "minimap buttons, slash commands and zone alerts all open here, on their own tab.",
        Brand.BODY_FONT_PATH, 12, nil, 0.85, 0.85, 0.85)
    body:SetPoint("TOP", rule, "BOTTOM", 0, -14)
    body:SetWidth(CONTENT_W - CARD_PAD * 2 - 10)
    body:SetJustifyH("CENTER")
    body:SetWordWrap(true)

    card.anchor = body -- FitCard sizes the card to clear the body text
end

-- ── Minimap ──────────────────────────────────────────────────────
-- Stored inverted (minimap.hide) because that's the shape LibDBIcon wants,
-- so this card wires its own checkbox rather than going through CardToggle.
local function BuildMinimap(parent)
    local card = NewCard(parent, "Minimap Button")
    local db = GetDB()
    db.minimap = db.minimap or { hide = false }

    local cb = Brand.MakeCheckbox(card, 20)
    cb:SetChecked(not db.minimap.hide)
    cb.OnToggle = function(self)
        addonTable.MinimapButton:SetShown(self:GetChecked())
    end
    Place(card, cb, 10)

    local text = Brand.FS(card, "Show the minimap button", Brand.BODY_FONT_PATH, PANEL_LABEL_FONT_SIZE, nil,
        Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    text:SetPoint("LEFT", cb, "RIGHT", 8, 0)
    text:SetPoint("RIGHT", card, "RIGHT", -CARD_PAD, 0)
    text:SetJustifyH("LEFT")

    CardDesc(card, "Left-click opens the Keep, right-click opens these options. "
        .. "/xk or /keep still work with it hidden.", 4)
end

-- ── Zone Alert ───────────────────────────────────────────────────
-- The floating rook that stands in for every collection addon's own zone
-- icon (ZoneAlert.lua).
local function BuildZoneAlert(parent)
    local card = NewCard(parent, "Zone Alert")
    CardToggleFn(card, "Show the zone alert",
        "The rook appears while the zone you're in has something to collect from "
            .. "any of your collection addons. The badge is the total; hover it for "
            .. "the split, click it to see them.",
        function() return not GetDB().zoneIconHide end,
        function(v) addonTable.ZoneAlert:SetShown(v) end)

    local size = NewCard(parent, "Icon Size")
    CardSlider(size, "Size", 0.5, 2.0, 0.1, "zoneIconScale", 1.0,
        function(v) return math.floor(v * 100 + 0.5) .. "%" end,
        function() addonTable.ZoneAlert:ApplyScale() end)

    local reset = NewCard(parent, "Position")
    CardDesc(reset, "Drag the rook anywhere. Lost it off screen? Put it back.", 10)
    CardLink(reset, "Reset icon position", function() addonTable.ZoneAlert:ResetPosition() end)
end

-- ── One page per collection addon ────────────────────────────────
-- Built from whatever each addon registered with the Keep: its own
-- description (its .toc Notes), a link to open it, and any settings it
-- handed over. Minimap buttons and zone alerts aren't here - with the Keep
-- installed those are the Keep's (pages above).
local function BuildAddonPage(key, spec)
    return function(parent)
        local about = NewCard(parent, spec.label)
        local notes = spec.addon and C_AddOns and C_AddOns.GetAddOnMetadata(spec.addon, "Notes")
        if notes and notes ~= "" then CardDesc(about, notes, 10) end
        CardLink(about, "Open " .. spec.label, function() addonTable.Hub:Show(key) end)

        local settings = spec.settings or {}
        if #settings == 0 then
            CardDesc(about, "Nothing else to set - its minimap button and zone alert "
                .. "are handled by the Keep.", 10)
        end
        for i = 1, #settings do
            local s = settings[i]
            local card = NewCard(parent, s.label)
            CardToggleFn(card, "Enabled", s.desc, s.get, s.set)
        end
    end
end

local SECTIONS = {
    { name = "Home",       build = BuildHome },
    { name = "Minimap",    build = BuildMinimap },
    { name = "Zone Alert", build = BuildZoneAlert },
}

-- Adds a page for each installed collection addon, after the Keep's own.
-- They've all registered by the time the window is first built (they
-- register while loading, before login).
local addonSectionsAdded = false
local function AddAddonSections()
    if addonSectionsAdded then return end
    addonSectionsAdded = true
    for _, item in ipairs(addonTable.Hub:Registered()) do
        SECTIONS[#SECTIONS + 1] = { name = item.spec.label, build = BuildAddonPage(item.key, item.spec) }
    end
end

local function ClearContent()
    wipe(pageCards)
    for _, child in ipairs({ content:GetChildren() }) do
        child:Hide()
        child:SetParent(nil)
    end
    for _, region in ipairs({ content:GetRegions() }) do
        region:Hide()
    end
end

-- Fits the window to the open page: sizes each card to its contents, then
-- (one frame later, once those new heights have laid out) finds the lowest
-- visible element in the content area and sizes the window to clear it.
local function MeasureWindow()
    if not window or not content then return end
    local top = window:GetTop()
    if not top then return end
    local lowest
    for _, child in ipairs({ content:GetChildren() }) do
        if child:IsShown() and child:GetBottom() then
            lowest = math.min(lowest or child:GetBottom(), child:GetBottom())
        end
    end
    for _, region in ipairs({ content:GetRegions() }) do
        if region:IsShown() and region:GetAlpha() > 0 and region:GetBottom() then
            lowest = math.min(lowest or region:GetBottom(), region:GetBottom())
        end
    end
    if not lowest then return end
    window:SetHeight(math.max(MIN_H, (top - lowest) + 24 + Brand.SAFE_MARGIN))
end

FitWindow = function()
    if not window or not content then return end
    for _, card in ipairs(pageCards) do FitCard(card) end
    C_Timer.After(0, MeasureWindow)
end

local function ShowSection(name)
    activeSection = name
    for key, btn in pairs(sectionButtons) do
        SetLinkSelected(btn, key == name)
    end
    ClearContent()
    for _, section in ipairs(SECTIONS) do
        if section.name == name then
            section.build(content)
            C_Timer.After(0, FitWindow)
            return
        end
    end
end

local function BuildWindow()
    if window then return window end

    local f = CreateFrame("Frame", "XalsKeepOptionsWindow", UIParent)
    tinsert(UISpecialFrames, "XalsKeepOptionsWindow")
    f:SetSize(WIN_W, MIN_H)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        GetDB().optionsPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    f:SetClampedToScreen(true)

    -- Distinct default offset so this can't land on top of another Xal's
    -- addon's window.
    local pos = GetDB().optionsPos
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        -- Pick an offset no other Xal's addon window uses - check the
        -- registry table in project_addon_visual_brand.md, then add this one.
        f:SetPoint("CENTER", UIParent, "CENTER", -300, 120)
    end

    Brand.ApplyBackground(f)
    Brand.DrawBorder(f, 1)

    Brand.Title(f, PANEL_NAME, 28, "TOP", f, "TOP", 0, -20)

    local headerDivider = f:CreateTexture(nil, "ARTWORK")
    headerDivider:SetColorTexture(Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3], 1)
    headerDivider:SetHeight(Brand.LINE_THICKNESS)
    headerDivider:SetPoint("TOPLEFT", f, "TOPLEFT", Brand.SAFE_MARGIN, -70)
    headerDivider:SetPoint("TOPRIGHT", f, "TOPRIGHT", -Brand.SAFE_MARGIN, -70)

    local close = Brand.MakeCloseButton(f, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -Brand.SAFE_MARGIN, -Brand.SAFE_MARGIN)

    -- Sidebar
    sidebar = CreateFrame("Frame", nil, f)
    sidebar:SetPoint("TOPLEFT", f, "TOPLEFT", Brand.SAFE_MARGIN, -88)
    sidebar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", Brand.SAFE_MARGIN, Brand.SAFE_MARGIN)
    sidebar:SetWidth(SIDEBAR_W)

    local vDivider = f:CreateTexture(nil, "ARTWORK")
    vDivider:SetColorTexture(Brand.DIVIDER_COLOR[1], Brand.DIVIDER_COLOR[2], Brand.DIVIDER_COLOR[3], 1)
    vDivider:SetWidth(Brand.LINE_THICKNESS)
    vDivider:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 10, 0)
    vDivider:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMRIGHT", 10, 0)

    content = CreateFrame("Frame", nil, f)
    content:SetPoint("TOPLEFT", vDivider, "TOPRIGHT", 26, -32)
    content:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -Brand.SAFE_MARGIN, Brand.SAFE_MARGIN)
    content:SetWidth(CONTENT_W)

    -- Same size and weight as the Keep window's own sidebar (SemiBold 15) -
    -- the template's small default font was too hard to read.
    AddAddonSections()
    -- Tall enough for every sidebar link plus the Discord logo under them,
    -- whatever the open page needs.
    MIN_H = math.max(MIN_H, 88 + 32 + #SECTIONS * 29 + 34 + Brand.SAFE_MARGIN)
    f:SetHeight(MIN_H)
    local y = -32
    for _, section in ipairs(SECTIONS) do
        local btn = Brand.MakeTextLink(sidebar, section.name, function() ShowSection(section.name) end, 15, true)
        btn:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 4, y)
        sectionButtons[section.name] = btn
        y = y - 29
    end
    -- Re-measure once shown and once more a tick later, so the bigger
    -- labels get their real width (Inter SemiBold can still be loading the
    -- first time).
    local function RemeasureLinks()
        for _, btn in pairs(sectionButtons) do btn:Remeasure() end
    end
    f:SetScript("OnShow", function()
        RemeasureLinks()
        C_Timer.After(0, RemeasureLinks)
    end)

    -- Logo-only Discord link, pinned to the sidebar's own bottom edge so it
    -- stays put regardless of how many sections get added later.
    local discordLogo = Brand.MakeDiscordLogoLink(sidebar, SIDEBAR_W - 16)
    discordLogo:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", 8, 0)

    f:Hide()
    window = f
    ShowSection(activeSection)
    return f
end

-- The AddOns-list entry. Points people at the standalone window rather than
-- duplicating controls in two places.
local function BuildCanvasPanel()
    if rootPanel then return rootPanel end

    local panel = CreateFrame("Frame")
    panel.name = PANEL_NAME

    local title = Brand.FS(panel, PANEL_NAME, Brand.TITLE_FONT_PATH, 22, nil,
        Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)

    local blurb = Brand.FS(panel, "One window for Xal's collection addons - Reins, Warchest, Emporium and Armoire - each in its own tab.", Brand.BODY_FONT_PATH, 13, nil, 0.85, 0.85, 0.85)
    blurb:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    blurb:SetPoint("RIGHT", panel, "RIGHT", -RIGHT_MARGIN, 0)
    blurb:SetJustifyH("LEFT")
    blurb:SetWordWrap(true)

    local open = Brand.MakeButton(panel, "Open Xal's Keep options", 260, 28, function()
        SettingsPanel:Open()
    end)
    open:SetPoint("TOPLEFT", blurb, "BOTTOMLEFT", 0, -20)

    rootPanel = panel
    return panel
end

function SettingsPanel:Init()
    BuildCanvasPanel()

    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(rootPanel, rootPanel.name)
        category.ID = rootPanel.name
        Settings.RegisterAddOnCategory(category)
        SettingsPanel.category = category
    end
end

-- The primary entry point: the standalone window.
function SettingsPanel:Open()
    local f = BuildWindow()
    if f:IsShown() then f:Hide() else f:Show() end
end
