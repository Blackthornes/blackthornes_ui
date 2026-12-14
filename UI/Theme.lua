-- Blackthornes UI -- UI/Theme.lua
-- Every color and size the glass look uses, in one place.
--
-- The look (the owner, 2026-12-10, mockups 10, 11, 12 and 20): dark
-- see-through smoked glass with a thin bright edge, a faint sheen at the top,
-- a soft shadow and one gold accent. Colors are the mockups' own values
-- (their source is the mockup folder's src/glass.py). No other file names a
-- color number: take a key from here.
--
-- Sizes are written as the mockups' 4K pixels and turned into game units by
-- Theme.S, so the whole look is tuned in game with one number,
-- PIXELS_PER_UNIT. At the owner's UI scale on his 4K screen one game unit is
-- 1.8 screen pixels: the game's smallest UI scale, where the screen is 1200
-- units tall. It was measured from the bar itself in his game (22.8 units
-- drew 41 pixels when this number was a guessed 2.456). The mockups' text,
-- 22 pixels, is then 12 units, the game's own text size, so a player with
-- another UI scale gets the bar bigger or smaller with the rest of the game.

local _, ns = ...

local Theme = {}
ns.Theme = Theme

Theme.PIXELS_PER_UNIT = 1.8

--- Mockup pixels (at 4K) to game units.
function Theme.S(px)
    return px / Theme.PIXELS_PER_UNIT
end
local S = Theme.S

local function Hex(hex, alpha)
    hex = hex:gsub("#", "")
    return {
        tonumber(hex:sub(1, 2), 16) / 255,
        tonumber(hex:sub(3, 4), 16) / 255,
        tonumber(hex:sub(5, 6), 16) / 255,
        alpha or 1,
    }
end

local function RGB(r, g, b, alpha)
    return { r / 255, g / 255, b / 255, alpha or 1 }
end

local WHITE, BLACK = 1, 0

local function White(alpha) return { WHITE, WHITE, WHITE, alpha } end
local function Black(alpha) return { BLACK, BLACK, BLACK, alpha } end

Theme.colors = {
    -- The glass body: a top-to-bottom gradient through a middle stop at 55%.
    bodyTop = RGB(30, 35, 43),
    bodyMid = RGB(13, 16, 20),
    bodyBottom = RGB(9, 11, 14),
    -- Panels and drop-downs; big windows (the auction house) are less
    -- see-through so their words stay easy to read.
    bodyAlpha = 0.88,
    bodyMidAlpha = 0.86,
    bigAlpha = 0.95,
    bigMidAlpha = 0.94,

    edge = White(0.13),         -- the thin bright edge
    edgeInner = White(0.12),    -- a line just inside the top edge
    edgeDark = Black(0.35),     -- a dark line just inside the edge
    sheen = White(0.055),       -- the light at the top, fading to nothing
    shadow = Black(0.55),       -- the soft shadow under a panel

    accent = Hex("#E6BC5C"),    -- gold
    accentHi = Hex("#FFE2A0"),  -- bright gold: picked tabs, the main button's words

    text = Hex("#EEF1F4"),      -- values
    muted = Hex("#8E99A6"),     -- second words
    label = Hex("#C9D0D7"),     -- form labels and the category list
    subLabel = Hex("#AEB7C1"),  -- subcategories
    tab = Hex("#8E99A6"),       -- a tab not picked
    good = Hex("#55E08F"),
    bad = Hex("#FF6B5E"),
    warn = Hex("#FFB25C"),      -- a hold or a wait (Tradeskills' notes)

    -- Money numbers, beside the game's own coin icons.
    gold = Hex("#FFD86B"),
    silver = Hex("#E3E6EA"),
    copper = Hex("#F0A068"),

    -- The bar along the top of the screen.
    barTop = RGB(26, 31, 38, 0.86),
    barBottom = RGB(9, 11, 14, 0.74),
    barSheen = White(0.11),
    barTopLine = White(0.30),   -- the lit hairline along the top
    barGlow = { 230 / 255, 188 / 255, 92 / 255, 0.16 },
    barShadow = { 0, 0, 0, 0.45 },  -- the soft shadow under the bar  -- the gold edge's light in the glass
    barDivider = White(0.12),
    barUnlocked = Hex("#E6BC5C", 0.06),  -- the faint gold wash over the unlocked bar
    xpBack = White(0.06),
    rested = RGB(150, 170, 255, 0.45),

    -- Lists.
    rowAlt = White(0.022),      -- every other row
    rowLine = White(0.05),      -- the line under each row
    rowHover = White(0.06),     -- under the mouse, with a gold edge
    rowHoverEdge = { 230 / 255, 188 / 255, 92 / 255, 0.35 },
    rowPickedFrom = { 230 / 255, 188 / 255, 92 / 255, 0.24 },
    rowPickedTo = { 230 / 255, 188 / 255, 92 / 255, 0.04 },
    headingLine = { 230 / 255, 188 / 255, 92 / 255, 0.30 },
    pane = White(0.03),
    paneEdge = White(0.07),
    scrollThumb = White(0.22),
    scrollThumbHover = White(0.40),
    scrollTrack = White(0.05),
    iconEdge = White(0.18),     -- the 1 px edge round an item icon

    -- The price graph on the Sell tab: a dark well like the price boxes,
    -- faint lines for the bottom, the high and the low, faint bars for how
    -- many were up, and a dark edge so the line reads over the world.
    graphWell = Black(0.42),
    graphBase = White(0.10),
    graphGuide = White(0.06),
    graphBar = White(0.075),
    graphBarHot = White(0.16),
    graphHover = White(0.27),
    graphEdge = RGB(8, 10, 13, 0.59),
    graphDot = RGB(8, 10, 13, 1),
    graphDash = { 230 / 255, 188 / 255, 92 / 255, 0.84 },

    -- Buttons and boxes. Bronze Plate in glass: a solid dark face so the
    -- gold words read over see-through glass too, the main one bronze (the
    -- same faces as the five addons' UI/GlassLook.lua).
    plateTop = RGB(38, 42, 48, 0.94),
    plateBottom = RGB(20, 23, 28, 0.94),
    bronzeTop = RGB(74, 62, 37, 0.96),
    bronzeBottom = RGB(33, 29, 21, 0.96),
    bronzeLitTop = RGB(96, 80, 46, 0.96),
    bronzeLitBottom = RGB(44, 38, 26, 0.96),
    bronzeEdge = { 230 / 255, 188 / 255, 92 / 255, 0.55 },
    bronzeShine = { 255 / 255, 226 / 255, 160 / 255, 0.18 },  -- the light inside its top edge
    buttonEdge = White(0.16),
    pickedTop = { 230 / 255, 188 / 255, 92 / 255, 0.35 },
    pickedBottom = { 230 / 255, 188 / 255, 92 / 255, 0.12 },
    pickedEdge = { 230 / 255, 188 / 255, 92 / 255, 0.8 },
    input = Black(0.38),
    inputEdge = White(0.13),
    inputFocus = { 230 / 255, 188 / 255, 92 / 255, 0.75 },
    inputRing = { 230 / 255, 188 / 255, 92 / 255, 0.12 },
    inputShade = Black(0.4),

    -- The close and fold gems. The close gem is a calm red with no edge of
    -- its own; under the mouse it takes a gold one.
    closeFill = RGB(168, 62, 54, 0.92),
    closeEdge = RGB(168, 62, 54, 0),
    foldFill = White(0.06),
    foldEdge = White(0.2),
    gemMark = Hex("#EEF1F4"),
    foldMark = Hex("#CFD6DC"),

    disabled = { 0.55, 0.58, 0.62, 1 },
}

Theme.sizes = {
    -- Words, in game font sizes.
    font = S(22),           -- the bar and small words
    fontBig = S(27),        -- gold an hour on the bar
    fontRow = S(25),        -- list rows and form words
    fontSmall = S(20),
    fontHeading = S(22),    -- column headings
    fontTab = S(27),
    fontTitle = S(30),      -- a window's name in its top left corner
    fontButton = S(24),
    fontItem = S(36),       -- the item picked, beside its icon

    -- The bar.
    bar = S(56),
    barSheen = S(30),
    barGlow = S(22),        -- how far the gold edge's light rises
    barShadow = S(16),      -- how far the shadow under the bar reaches
    barFade = S(180),       -- the right end fades out over this width
    emblemCell = S(56),
    emblem = S(30),
    readoutPad = S(22),
    readoutGap = S(8),      -- between a number and its second words
    groupPad = S(6),
    dividerInset = S(14),
    xpLine = S(3),
    -- The bar, unlocked (Unlock Bar:).
    barOutline = S(2),      -- the gold line round it
    barSnap = S(12),        -- let go this close to the top, it lines up with it
    lockMark = S(22),       -- the padlock on the lock gem
    lockGemRight = S(89),   -- from the bar's right end to the lock gem
    gripWidth = S(30),      -- the grab on the right edge
    gripRib = S(2),
    gripRibGap = S(6),
    gripRibHeight = S(20),
    gripInset = S(8),       -- from the right end to the last rib

    -- The emblem's menu and its flyout (mockup 03).
    menuWidth = S(330),
    flyoutWidth = S(300),
    menuRow = S(44),
    fontMenu = S(20),
    menuIcon = S(26),
    menuArrow = S(16),
    menuGap = S(8),

    -- Settings.
    settingsWidth = S(820),
    pickHeight = S(40),     -- a choice of short words on a Settings row
    pickGap = S(8),
    switchRow = S(54),
    switchWidth = S(64),
    switchHeight = S(32),
    switchKnob = S(24),
    windowPad = S(28),
    titleTop = S(20),
    pickedLine = S(2),
    pickedInset = S(10),

    -- Panels.
    radius = S(10),
    radiusSmall = S(7),
    sheen = S(120),
    shadowReach = S(60),    -- how far the shadow spreads past the edge
    shadowDrop = S(22),     -- how far it sits below the panel

    -- Lists and controls.
    row = S(54),
    heading = S(50),
    rowPad = S(18),
    icon = S(42),
    button = S(52),
    buttonPad = S(28),
    input = S(52),
    inputPad = S(18),
    gem = S(40),
    scrollWidth = S(14),    -- the thumb you see
    scrollLane = S(36),     -- the lane it runs in, all of it a grab
    pickedEdge = S(3),
    tabLine = S(3),
}

--- r, g, b, a of a color key. An unknown key is white, so a typo shows.
function Theme.Unpack(key)
    local color = Theme.colors[key]
    if type(color) ~= "table" then return 1, 1, 1, 1 end
    return color[1], color[2], color[3], color[4] or 1
end

--- The color as a "|cffRRGGBB" code, for words inside a line.
function Theme.Code(key)
    local r, g, b = Theme.Unpack(key)
    return ("|cff%02x%02x%02x"):format(math.floor(r * 255 + 0.5),
        math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

--- Words in a color, closed again.
function Theme.Paint(key, text)
    return Theme.Code(key) .. tostring(text) .. "|r"
end

--- The game's own font: the one this client draws its words in, so Russian
--- and Chinese clients get their letters.
function Theme.FontPath()
    local path = rawget(_G, "STANDARD_TEXT_FONT")
    if type(path) == "string" and path ~= "" then return path end
    return "Fonts\\FRIZQT__.TTF"
end

--- Sets a font string to the game's font at `size` (game units) and a color.
function Theme.Font(fs, size, colorKey, flags)
    if type(fs) ~= "table" then return fs end
    local ok = pcall(fs.SetFont, fs, Theme.FontPath(), size or Theme.sizes.font, flags or "")
    if not ok then pcall(fs.SetFontObject, fs, "GameFontHighlight") end
    if colorKey then fs:SetTextColor(Theme.Unpack(colorKey)) end
    return fs
end

--- Where the addon's own art lives.
Theme.MEDIA = "Interface\\AddOns\\Blackthornes_UI\\Media\\"

function Theme.Media(name)
    return Theme.MEDIA .. name
end
