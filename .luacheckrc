-- .luacheckrc
-- Xal's Keep
--
-- Scoped to the actual WoW API calls and globals this addon uses - add to
-- `globals`/`read_globals` as new API calls get added.
std = "lua51"

-- This addon's own globals: the SavedVariables table, the public API the
-- collection addons register through, and the slash command entries.
globals = {
    "XalsKeepDB",
    "XalsKeep",
    "SLASH_XALSKEEP1",
    "SLASH_XALSKEEP2",
    "SlashCmdList",
}

-- Read-only: real WoW client API/globals.
read_globals = {
    "CreateFrame",
    "UIParent",
    "PixelUtil",
    "Settings",
    "C_AddOns",
    "C_Timer",
    "LibStub",
    "IsControlKeyDown",
    "GetCursorPosition",
    "GameFontNormal",
    "GameFontHighlightSmall",
    "InputBoxTemplate",
    "UISpecialFrames",
    "wipe",
    "tinsert",
    "strtrim",
    "GameTooltip",
}

max_line_length = false
unused_args = false
-- The settings template ships its full set of card helpers (Card*); the
-- Keep only uses some today, the rest stay ready for new settings.
ignore = { "211/addonName", "211/Card.*" }
