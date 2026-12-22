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
    -- The glass body (the new look, 2026-12-15): a neutral smoke, so the
    -- gold reads as metal set in it, lighter at the top. A top-to-bottom
    -- gradient through a middle stop at 45%, with a light band at the top
    -- (lightBand to lightBandMid over bandTall, gone by bandFade). A darker
    -- smoke since 2026-12-18 (easier to read), the same as the five addons'
    -- glass look.
    bodyTop = RGB(40, 42, 45),
    bodyMid = RGB(15, 16, 18),
    bodyBottom = RGB(12, 13, 15),
    -- Panels and drop-downs; big windows (the auction house) are less
    -- see-through so their words stay easy to read.
    bodyAlpha = 0.88,
    bodyMidAlpha = 0.86,
    bigAlpha = 0.93,
    bigMidAlpha = 0.94,
    bigBottomAlpha = 0.95,
    lightBand = White(0.075),
    lightBandMid = White(0.03),
    topLight = White(0.25),     -- the bright line along the glass's top
    grain = White(1),           -- the grain's own specks carry their strength

    -- The rim: thin gold metal round the glass, bright at the top and
    -- darker down the sides, then a dark line inside it.
    rimTop = RGB(246, 218, 146, 0.95),
    rimUpper = RGB(214, 172, 86, 0.70),
    rimMid = RGB(160, 124, 58, 0.50),
    rimBottom = RGB(96, 74, 34, 0.60),
    rimDark = Black(0.70),
    -- Under the rim: the shade the mockups' shadow laid under the whole
    -- window, faint at the top and deeper toward the foot, so the rim keeps
    -- its bronze over a bright world. The cut corners at the foot hold a
    -- little of it too.
    rimBackingTop = Black(0.15),
    rimBackingMid = Black(0.40),
    rimBackingBottom = Black(0.45),
    cutShade = Black(0.18),     -- as dark as the shadow beside it

    -- Lines cut into the glass: a dark line over a faint light one.
    etchDark = Black(0.62),
    etchLight = RGB(255, 245, 225, 0.07),

    edge = White(0.13),         -- the thin bright edge
    edgeInner = White(0.12),    -- a line just inside the top edge
    edgeDark = Black(0.35),     -- a dark line just inside the edge
    sheen = White(0.055),       -- the light at the top, fading to nothing
    shadow = Black(0.55),       -- the soft shadow under a panel

    accent = Hex("#E6BC5C"),    -- gold
    accentHi = Hex("#FFE2A0"),  -- bright gold: picked tabs, the main button's words

    -- Words (2026-12-18, easier to read): every one 4.5 to 1 or more
    -- against the glass behind it, the five addons' glass values.
    text = Hex("#F4F0E8"),      -- values
    muted = Hex("#BEB7AA"),     -- second words
    label = Hex("#CDC6BA"),     -- form labels and the category list
    subLabel = Hex("#B3AC9F"),  -- subcategories
    tab = Hex("#BEB7AA"),       -- a tab not picked
    good = Hex("#5FD68A"),
    bad = Hex("#FF7C6E"),
    warn = Hex("#FFB25C"),      -- a hold or a wait (Tradeskills' notes)
    waiting = Hex("#E0B25E"),   -- "Waiting" under a row

    -- Money numbers, beside the game's own coin icons.
    gold = Hex("#FFD86B"),
    silver = Hex("#E3E6EA"),
    copper = Hex("#F0A068"),

    -- The bar along the top of the screen (the new look, 2026-12-15): a
    -- neutral smoke lighter at the top, a dark line under it and the XP
    -- line's dark track below that.
    barTop = RGB(50, 52, 56, 0.86),
    barBottom = RGB(20, 21, 23, 0.82),
    barSheen = White(0.07),
    barBase = Black(0.75),      -- the dark line between the glass and the XP line
    -- A readout's words; its numbers are white. The lighter grey of the
    -- words in our windows since 2026-12-18 (easier to read).
    barWords = Hex("#BEB7AA"),
    textShadow = Black(0.8),    -- the soft shadow under the bar's words
    wordShadow = Black(0.6),    -- the shadow under every word on the glass
    wordShadowGold = Black(0.7), -- and under gold words
    barUnlocked = Hex("#E6BC5C", 0.06),  -- the faint gold wash over the unlocked bar
    barHover = RGB(255, 245, 225, 0.05), -- a readout under the mouse lightens
    xpBack = White(0.06),
    xpTrack = Black(0.62),
    -- Earned XP, and the short line under a readout whose window is open:
    -- light gold at the top (or left), deep gold at the bottom (or right).
    goldLight = Hex("#FFE7A8"),
    goldDeep = Hex("#C9A04A"),
    -- XP from quests ready to hand in: the same gold, dimmer, striped.
    readyTop = RGB(255, 231, 168, 0.48),
    readyBottom = RGB(201, 160, 74, 0.40),
    readyStripe = RGB(255, 240, 200, 0.22),
    rested = RGB(40, 110, 235, 0.62),   -- the game's own rested blue
    restedWords = Hex("#6FB0FF"),       -- and its number in the line's hover
    xpTick = Black(0.70),
    xpTip = Hex("#FFF6DC"),     -- where earned XP ends
    -- The B emblem: a crisp pale gold diamond on a dark fill.
    emblemFill = Hex("#12141A"),
    emblemRimLow = Hex("#E7CD92"),

    -- Lists. Rows lie on the glass: every other one a touch lighter, a
    -- dark line under each; the one under the mouse one near-solid shade
    -- in place of its stripe; the picked one a bronze wash with a gold left
    -- edge. The stripe, the shade and a softer wash since 2026-12-18
    -- (easier to read), as in the five addons' glass look.
    rowAlt = RGB(255, 245, 225, 0.06),
    rowLine = Black(0.32),
    rowHover = RGB(43, 44, 46, 0.95),
    rowHoverEdge = { 230 / 255, 188 / 255, 92 / 255, 0.35 },
    rowPickedFrom = RGB(122, 90, 46, 0.31),
    rowPickedMid = RGB(122, 90, 46, 0.15),
    rowPickedTo = RGB(122, 90, 46, 0.08),
    rowPickedShine = RGB(255, 226, 160, 0.12),
    rowPickedShade = Black(0.35),
    pickedEdgeTop = Hex("#F2D48C"),
    pickedEdgeBottom = Hex("#B8913F"),
    headingLine = { 230 / 255, 188 / 255, 92 / 255, 0.30 },
    pane = White(0.03),
    paneEdge = White(0.07),
    scrollThumb = RGB(255, 245, 225, 0.20),
    scrollThumbHover = RGB(255, 245, 225, 0.36),
    scrollTrack = Black(0.45),
    iconEdge = White(0.18),     -- the 1 px edge round an item icon

    -- The small price line on the Sell tab: a light line with a dark edge
    -- under it, a dark ring round its end dot, and your price dotted gold.
    priceLine = RGB(236, 231, 222, 0.92),
    priceLineUnder = Black(0.55),
    graphDot = RGB(10, 11, 12, 1),
    priceYours = RGB(242, 212, 140, 0.9),

    -- Listed Now: your price, where it lands, glows (a bronze wash fading
    -- across, a gold left edge).
    yoursFrom = RGB(122, 90, 46, 0.58),
    yoursMid = RGB(122, 90, 46, 0.26),
    yoursTo = RGB(122, 90, 46, 0),

    -- Buttons: square Bronze Plate with a bevel lit from above (the new
    -- look, 2026-12-15). A dark metal face in a thin gold edge with gold
    -- words; the main one and the picked one bronze, never bright gold.
    plateTop = RGB(58, 59, 62, 0.97),
    plateBottom = RGB(27, 28, 30, 0.97),
    plateLitTop = RGB(70, 71, 74, 0.97),
    plateLitBottom = RGB(34, 35, 37, 0.97),
    plateDownTop = RGB(20, 20, 22, 0.98),
    plateDownBottom = RGB(34, 34, 36, 0.98),
    bronzeTop = Hex("#8A6633"),
    bronzeMid = Hex("#7A5A2E"),
    bronzeBottom = Hex("#3A2A14"),
    bronzeLitTop = Hex("#9A7440"),
    bronzeLitMid = Hex("#88663A"),
    bronzeLitBottom = Hex("#46321A"),
    bronzeEdge = RGB(240, 204, 118, 0.85),
    bronzeShine = RGB(255, 230, 170, 0.55),  -- the light inside its top edge
    buttonEdge = { 230 / 255, 188 / 255, 92 / 255, 0.38 },
    buttonEdgeLit = RGB(240, 204, 118, 0.75),
    bevelLight = White(0.13),
    bevelDark = Black(0.55),
    pickedTop = Hex("#7A5A2E"),
    pickedBottom = Hex("#3A2A14"),
    pickedEdge = RGB(240, 204, 118, 0.85),
    pickedShine = RGB(255, 230, 170, 0.45),
    mainText = Hex("#FFF1CC"),  -- words on bronze
    downText = Hex("#CDA650"),  -- words on a button held down

    -- Boxes, sunk into the glass: no outline, a shade inside the top, a
    -- faint light along the bottom, and a gold line under the one in use.
    input = Black(0.46),
    inputShade = Black(0.6),
    inputLight = RGB(255, 245, 225, 0.07),
    inputFocusEnd = { 230 / 255, 188 / 255, 92 / 255, 0.2 },
    inputFocus = RGB(242, 212, 140, 0.95),
    inputEdge = White(0.13),
    inputRing = { 230 / 255, 188 / 255, 92 / 255, 0.12 },

    -- Switches: a groove, gold filled up to the knob when on.
    groove = White(0.13),
    grooveShade = Black(0.6),
    grooveLight = White(0.10),
    switchFillFrom = RGB(166, 128, 56, 0.55),
    switchFillTo = RGB(242, 212, 140, 0.95),

    -- Tabs: the picked one's short gold bar.
    tabBarTop = Hex("#FFE7A8"),
    tabBarBottom = Hex("#C9A04A"),
    tabBarShade = Black(0.5),

    -- The close and fold gems. The close gem is a calm red with no edge of
    -- its own; under the mouse it takes a gold one. Each is a disc in its
    -- rim's color with the light in its body over it (gem_light), as the
    -- mockups' round gems: lit a little above the middle, darker at the rim.
    closeRim = Hex("#8E3329"),
    closeLight = Hex("#C2584C"),
    closeEdge = RGB(168, 62, 54, 0),
    closeOutline = Black(0.55),     -- a dark ring round the close gem
    closeShine = RGB(255, 220, 200, 0.25),  -- the light inside its top
    foldRim = White(0.03),
    foldLight = White(0.07),
    foldEdge = RGB(255, 245, 225, 0.18),
    foldShine = White(0.10),
    gemMark = Hex("#EEF1F4"),
    foldMark = Hex("#CFD6DC"),      -- the old fold dash, for a client without mark_fold
    -- A smoky dark disc just under each grey gem, so its mark reads over a
    -- bright world (the five addons' glass look has the same, 2026-12-21).
    foldBacking = RGB(8, 7, 6, 0.45),

    disabled = { 0.55, 0.58, 0.62, 1 },
}

-- Item names in poor grey, rare blue and epic purple take a lighter shade
-- on the glass (2026-12-18, easier to read), as in the five addons' glass
-- look. Game tooltips keep the game's colors.
Theme.QUALITY = {
    [0] = RGB(168, 168, 168),
    [3] = RGB(85, 164, 255),
    [4] = RGB(196, 136, 255),
}

--- An item name's color for `quality` on the glass: r, g, b, or nil when
--- the quality isn't known or the game has no color for it.
function Theme.QualityColor(quality)
    local ok, q = pcall(function() return quality + 0 end)
    if not (ok and type(q) == "number") then return nil end
    local lift = Theme.QUALITY[q]
    if lift then return lift[1], lift[2], lift[3] end
    local colors = rawget(_G, "ITEM_QUALITY_COLORS")
    local color = type(colors) == "table" and colors[q]
    if type(color) == "table" and type(color.r) == "number" then return color.r, color.g, color.b end
    return nil
end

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
    barBody = S(48),        -- the glass, over the dark line and the XP line
    barBase = S(2),         -- the dark line under the glass
    barSheen = S(26),
    barFade = S(220),       -- the right end fades out over this width
    emblemCell = S(56),
    emblem = S(30),
    readoutPad = S(22),
    stripLead = S(6),       -- from the emblem's cell to the first readout
    readoutGap = S(8),      -- between gold today's number and the rest
    groupPad = S(24),       -- the room a line between groups takes
    dividerLead = S(10),    -- from the last readout's end to that line
    dividerTop = S(15),
    divider = S(24),        -- the line's height
    openLine = S(2),        -- the gold line under an open window's readout
    openLineTop = S(42),    -- from the bar's top
    xpLine = S(6),
    xpTick = S(2),
    xpTipWidth = S(4),
    xpTipHeight = S(8),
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
    popPad = S(10),         -- rows in a pop-up keep this far in from its rim

    -- Settings.
    settingsWidth = S(820),
    pickHeight = S(40),     -- a choice of short words on a Settings row
    pickGap = S(8),
    switchRow = S(54),
    switchWidth = S(62),    -- the groove's length
    switchHeight = S(30),
    switchKnob = S(40),     -- the diamond's art square (the diamond is 31 tip to tip)
    groove = S(10),
    grooveFill = S(6),
    knobOff = S(13),        -- the diamond's middle from the groove's left end, off
    knobOn = S(49),         -- and on
    windowPad = S(28),
    titleTop = S(20),
    pickedLine = S(2),
    pickedInset = S(10),

    -- Panels: cut corners in a thin gold rim, then a dark line, then the
    -- glass (the new look, 2026-12-15).
    cut = S(16),            -- a big window's corner, cut on the slant
    cutSmall = S(12),       -- a drop-down's or pop-up's
    rim = S(2),             -- the gold rim, and the dark line inside it
    rimFade = S(60),        -- the rim dims from bright gold over this
    bandTall = S(40),       -- the light band at the glass's top
    bandFade = S(160),      -- and where it is gone
    topLight = S(2),        -- the bright line along the glass's top
    etch = S(4),            -- a line cut into the glass, dark over light
    buttonEdge = S(2),
    bevel = S(2),
    inputLine = S(3),       -- the gold line under a box in use
    radius = S(10),
    radiusSmall = S(7),
    sheen = S(120),
    shadowReach = S(60),    -- how far the shadow spreads past the edge
    shadowDrop = S(22),     -- how far it sits below the panel

    -- Lists and controls.
    row = S(46),            -- a list row with one line of words
    rowTwo = S(68),         -- a row with a smaller second line under the name
    rowTwoLift = S(15),     -- the name's rise from that row's middle
    rowTwoStep = S(30),     -- from the name's middle down to the second line's
    rowButton = S(36),      -- a button or box inside a one-line row
    buttonMark = S(18),     -- the X on one that takes a thing away
    heading = S(50),
    rowPad = S(18),
    icon = S(36),
    iconTwo = S(44),        -- the icon on a two-line row
    button = S(52),
    buttonPad = S(28),
    input = S(52),
    inputPad = S(18),
    gem = S(40),
    foldDash = S(16),       -- the dash on the fold gem (3 pixels tall)
    scrollWidth = S(14),    -- the thumb you see
    scrollLane = S(36),     -- the lane it runs in, all of it a grab
    pickedEdge = S(4),
    tabLine = S(4),
    tabLinePad = S(8),      -- the picked tab's bar reaches this past its word
    tabLineGap = S(16),     -- from the word's foot down to the bar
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
