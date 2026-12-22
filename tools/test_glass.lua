-- The glass look: the Theme's values are the mockups', and the pieces are
-- built from them.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("glass")

local ns = env.Load()
local Theme, Glass = ns.Theme, ns.Glass
local C = Theme.colors

local function Near(a, b) return math.abs(a - b) <= 1 / 255 + 1e-9 end
local function Same(color, key)
    local want = type(key) == "table" and key or C[key]
    return color and math.abs(color[1] - want[1]) < 1e-6 and math.abs(color[2] - want[2]) < 1e-6
        and math.abs(color[3] - want[3]) < 1e-6
end
suite.check("gold is #E6BC5C", Near(C.accent[1], 0xE6 / 255) and Near(C.accent[2], 0xBC / 255) and Near(C.accent[3], 0x5C / 255))
suite.check("bright gold is #FFE2A0", Near(C.accentHi[2], 0xE2 / 255) and Near(C.accentHi[3], 0xA0 / 255))
suite.check("panels are 88% glass", C.bodyAlpha == 0.88)
suite.check("big windows are 93% at the top and 95% at the foot", C.bigAlpha == 0.93 and C.bigBottomAlpha == 0.95)
suite.check("the glass is a plain smoke, rgb 40,42,45 at the top",
    Near(C.bodyTop[1], 40 / 255) and Near(C.bodyTop[2], 42 / 255) and Near(C.bodyTop[3], 45 / 255))
suite.check("words are a warm white", Near(C.text[1], 0xF4 / 255) and Near(C.text[3], 0xE8 / 255))
suite.check("an unknown key is white", select(4, Theme.Unpack("nope")) == 1)

-- Every word 4.5 to 1 against what is behind it (easier to read,
-- 2026-12-18): the auction house's glass near a list's top, its lighter
-- stripe, the row under the mouse and the picked row, over a mid grey world;
-- the bar's words over the bar's lighter top.
do
    local function Over(top, alpha, under)
        return { top[1] * alpha + under[1] * (1 - alpha), top[2] * alpha + under[2] * (1 - alpha),
            top[3] * alpha + under[3] * (1 - alpha) }
    end
    local function Lin(v) return v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
    local function Luma(c) return 0.2126 * Lin(c[1]) + 0.7152 * Lin(c[2]) + 0.0722 * Lin(c[3]) end
    local function Ratio(a, b)
        local x, y = Luma(a), Luma(b)
        if x < y then x, y = y, x end
        return (x + 0.05) / (y + 0.05)
    end
    local world = { 0.5, 0.5, 0.5 }
    local mid = {}
    for i = 1, 3 do mid[i] = C.bodyMid[i] + (C.bodyTop[i] - C.bodyMid[i]) * 0.15 end
    local body = Over(mid, C.bigMidAlpha, world)
    local stripe = Over(C.rowAlt, C.rowAlt[4], body)
    local hover = Over(C.rowHover, C.rowHover[4], stripe)
    local picked = Over(C.rowPickedFrom, C.rowPickedFrom[4], body)
    local pickedStripe = Over(C.rowPickedFrom, C.rowPickedFrom[4], stripe)
    local places = { { "the glass", body }, { "the stripe", stripe }, { "the row under the mouse", hover },
        { "the picked row", picked }, { "the picked row on a stripe", pickedStripe } }
    local words = { { "text", C.text }, { "muted", C.muted }, { "tab", C.tab }, { "label", C.label },
        { "subLabel", C.subLabel }, { "good", C.good }, { "bad", C.bad } }
    for _, q in ipairs({ 0, 3, 4 }) do
        words[#words + 1] = { "item quality " .. q, { Theme.QualityColor(q) } }
    end
    for _, word in ipairs(words) do
        local worst, where = math.huge, nil
        for _, place in ipairs(places) do
            local ratio = Ratio(word[2], place[2])
            if ratio < worst then worst, where = ratio, place[1] end
        end
        suite.check(("%s reads at %.2f to 1 at worst (%s)"):format(word[1], worst, where), worst >= 4.5, worst)
    end
    local bar = Over(C.barTop, C.barTop[4], world)
    suite.check("the bar's words read at 4.5 to 1 on its lighter top", Ratio(C.barWords, bar) >= 4.5,
        Ratio(C.barWords, bar))
end

-- One screen pixel.
_G.GetPhysicalScreenSize = function() error("no") end
suite.check("a pixel is 1 unit when the client can't say", Glass.Pixel(UIParent) == 1)
_G.GetPhysicalScreenSize = function() return 3840, 2160 end
env.uiScale = 1
suite.near("a pixel at scale 1 on 4K", Glass.Pixel(UIParent), 768 / 2160)
env.uiScale = 0.5
suite.near("a pixel at scale 0.5 on 4K", Glass.Pixel(UIParent), 768 / 2160 / 0.5)
env.uiScale = 1
local px = Glass.Pixel(UIParent)
suite.near("two mockup pixels are a whole screen pixel or more", Glass.Px(UIParent, 2) / px,
    math.floor(Glass.Px(UIParent, 2) / px + 0.5), 1e-6)
suite.check("never less than one", Glass.Px(UIParent, 0.1) >= px - 1e-9)

-- Panels: smoked glass in a gold rim with cut corners.
local small = Glass.Panel(UIParent)
small:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 10, -10)
small:SetSize(200, 300)
local big = Glass.Panel(UIParent, { big = true })
big:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 10, -10)
big:SetSize(1600, 650)
local function TopAlpha(panel) return panel.glass.topStrip._gradient[3][4] end
local function FootAlpha(panel) return panel.glass.bottomStrip._gradient[2][4] end
suite.check("a big panel's glass is about 93% at the top", TopAlpha(big) > 0.93 and TopAlpha(big) < 0.94, TopAlpha(big))
suite.near("and 95% at its foot", FootAlpha(big), 0.95)
suite.near("a small panel's foot is 88%", FootAlpha(small), 0.88)
local topColor = big.glass.topStrip._gradient[3]
local footColor = big.glass.bottomStrip._gradient[2]
suite.check("the glass is lighter at the top", topColor[1] > footColor[1], topColor[1])
local rimTop = big.rim.topStrip._gradient[3]
suite.check("the rim is bright gold at the top", Same(rimTop, "rimTop") and Near(rimTop[4], 0.95))
local rimFoot = big.rim.bottomStrip._gradient[2]
suite.check("and dimmer at the foot", rimFoot[4] < rimTop[4] and rimFoot[1] < rimTop[1])
suite.check("a dark line lies inside the rim", Same(big.dark.topStrip._gradient[3], "rimDark")
    and Near(big.dark.topStrip._gradient[3][4], 0.70))
suite.check("corners are cut, in our own art", big.glass.corners[1]:GetTexture():find("cut_fill") ~= nil)
local rimCut = big.rim.corners[1]:GetWidth()
local darkCut = big.dark.corners[1]:GetWidth()
local glassCut = big.glass.corners[1]:GetWidth()
suite.check("each shape's cut is a little smaller inside the last", rimCut > darkCut and darkCut > glassCut,
    rimCut .. " " .. darkCut .. " " .. glassCut)
suite.check("a big window's cut is bigger than a small one's", rimCut > small.rim.corners[1]:GetWidth())
local shown = 0
for _, tex in ipairs(big.glass.segments) do if tex:IsShown() then shown = shown + 1 end end
suite.check("the glass's body bends at the light band and the middle", shown == 4, shown)
suite.check("a bright line along the glass's top", Same(big.topLight._color, "topLight")
    and Near(big.topLight._color[4], 0.25))
suite.check("the grain is our own art", big.grain:GetTexture():find("grain") ~= nil)
suite.check("a panel has a shadow round it", big.shadow and #big.shadow == 23, big.shadow and #big.shadow)
suite.check("that follows the cut corners", big.shadow[1]:GetTexture():find("shadow_cut") ~= nil)

-- The shadow's pieces each cover ground outside the panel and none sits
-- under it (the glass would show it through as a dark patch).
big:ClearAllPoints()
big:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
big:SetSize(400, 300)
local bl, bb, bw, bh = env.Rect(big)
local flat, under, area = 0, 0, 0
for _, tex in ipairs(big.shadow) do
    local l, b, w, h = env.Rect(tex)
    if not (w and h and w > 0 and h > 0) then
        flat = flat + 1
    else
        area = area + w * h
        local ox = math.min(l + w, bl + bw) - math.max(l, bl)
        local oy = math.min(b + h, bb + bh) - math.max(b, bb)
        if ox > 0.01 and oy > 0.01 then under = under + 1 end
    end
end
suite.check("every shadow piece has a size", flat == 0, flat)
suite.check("no shadow piece sits under the panel", under == 0, under)
local reach = 2 * Theme.S(26)
local wantArea = (bw + 2 * reach) * (bh + 2 * reach) - bw * bh
suite.near("the shadow covers the ring round the panel", area, wantArea, 0.5)
local left, right, top, bottom = big.grain:GetTexCoord()
local gl, gb, gw, gh = env.Rect(big.grain)
suite.near("the grain tiles one texel to a screen pixel", (right - left) * 128, gw / Glass.Pixel(big), 0.01)
suite.near("down as well as across", (bottom - top) * 128, gh / Glass.Pixel(big), 0.01)
local rimPx = Glass.Px(big, 2)
suite.near("the grain's middle runs right to the dark line", gl, bl + 2 * rimPx, 0.01)
local tl, _, tw = env.Rect(big.grains[1])
local cutAt = big.glass.corners[1]:GetWidth()
suite.near("its top strip keeps off the cut corners", tl, bl + 2 * rimPx + cutAt, 0.01)
local tLeft = big.grains[1]:GetTexCoord()
suite.near("and lines up with the middle's speckle", tLeft * 128 * Glass.Pixel(big), cutAt, 0.01)
suite.check("the rim has a shade under it", big.backing ~= nil and big.backing.bottomStrip._gradient[2][4] > 0.3)
suite.check("the cut corners at the foot hold a little shade", big.cutShades and #big.cutShades == 2
    and big.cutShades[1]:GetTexture():find("cut_fill") ~= nil)
big:SetSquareTop(true)
suite.check("a pop-up can square its top corners", big.rim.corners[1]:GetTexture() == nil
    and big.grains[1]:GetTexCoord() == 0)
big:SetSquareTop(false)
suite.check("and cut them again", big.rim.corners[1]:GetTexture():find("cut_fill") ~= nil)

local drop = Glass.Panel(UIParent, { squareTop = true })
drop:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 10, -10)
drop:SetSize(300, 200)
suite.check("a drop-down's top corners are square", drop.rim.corners[1]:GetTexture() == nil
    and drop.glass.corners[1]:GetTexture() == nil)
suite.check("its foot is still cut", drop.glass.corners[3]:GetTexture():find("cut_fill") ~= nil)
suite.check("a drop-down has a gold line on top", drop.goldTop ~= nil and drop.goldTop._gradient ~= nil)
suite.check("a plain panel has no gold line", small.goldTop == nil)

-- A line cut into the glass: dark over a faint light.
local etch = Glass.Etch(UIParent)
suite.check("an etched line is dark on top", Same(etch.dark._color, "etchDark"))
suite.check("over a faint light one", Same(etch.light._color, "etchLight") and etch.light._color[4] < 0.1)

-- Money.
local function Plain(copper) return env.Plain(Glass.Coins(copper)) end
suite.check("gold and silver, no copper", Plain(193000) == "19g 30s", Plain(193000))
suite.check("only copper", Plain(5) == "5c", Plain(5))
suite.check("silver and copper", Plain(349) == "3s 49c", Plain(349))
suite.check("one silver, no copper", Plain(100) == "1s 0c", Plain(100))
suite.check("big gold has commas", Plain(12340000) == "1,234g 0s", Plain(12340000))
suite.check("nil for a string", Glass.Coins("5") == nil)
local secret = setmetatable({}, { __add = function() error("secret") end })
suite.check("nil for a secret", Glass.Coins(secret) == nil)
suite.check("gold words are gold", Glass.Coins(193000):find(Theme.Code("gold"), 1, true) == 1)
suite.check("whole gold only", env.Plain(Glass.Gold(1593456)) == "159g", env.Plain(Glass.Gold(1593456)))
suite.check("under a gold, as coins", env.Plain(Glass.Gold(4250)) == "42s 50c", env.Plain(Glass.Gold(4250)))
suite.check("short gold", Glass.Short(100000) == "10g", Glass.Short(100000))
suite.check("short silver", Glass.Short(4500) == "45s", Glass.Short(4500))
suite.check("short copper", Glass.Short(12) == "12c", Glass.Short(12))
suite.check("short of nothing", Glass.Short(0) == "0c", Glass.Short(0))
_G.GOLD_AMOUNT_SYMBOL = "G"
suite.check("short uses the game's letter", Glass.Short(52000) == "5G", Glass.Short(52000))
_G.GOLD_AMOUNT_SYMBOL = nil

-- Buttons fit their words, in any language.
local long = "Использовать аукционный дом игры"
local button = Glass.Button(UIParent, long)
suite.check("a button is wider than its words", button:GetWidth() > button.label:GetStringWidth())

-- Bronze Plate in glass: dark faces with gold words, the main one bronze,
-- never solid gold (the owner, 2026-12-10). Square, with a bevel lit from
-- above (the new look, 2026-12-15).
local function Face(b) return b.faceTop._gradient[3] end
suite.check("a plain button has a dark face", Same(Face(button), "plateTop"))
suite.check("in a thin gold edge", Same(button.rim._color, "buttonEdge") and Near(button.rim._color[4], 0.38)
    and #button.rims == 4 and Same(button.rims[4]._color, "buttonEdge"))
suite.check("lit inside its top", Same(button.bevelTop._color, "bevelLight"))
suite.check("and dark inside its foot", Same(button.bevelBottom._color, "bevelDark"))
suite.check("and gold words", Same(button.label._textColor, "accent"))
suite.check("with a shadow under them", button.label._shadowColor and button.label._shadowColor[4] == 1)
button:GetScript("OnEnter")(button)
suite.check("under the mouse its edge lights", Same(button.rim._color, "buttonEdgeLit"))
suite.check("its face lights a step", Same(Face(button), "plateLitTop"))
suite.check("and its words brighten", Same(button.label._textColor, "accentHi"))
button:GetScript("OnMouseDown")(button)
suite.check("held, its face sinks", Same(Face(button), "plateDownTop"))
suite.check("and its words dim", Same(button.label._textColor, "downText"))
suite.check("and its top goes dark", Same(button.bevelTop._color, "bevelDark"))
button:GetScript("OnMouseUp")(button)
suite.check("let go, it comes back up", Same(Face(button), "plateLitTop"))
button:GetScript("OnLeave")(button)
suite.check("then goes back", Same(button.label._textColor, "accent") and Same(button.rim._color, "buttonEdge"))
local main = Glass.Button(UIParent, "Buy Now", { main = true })
suite.check("the main button is bronze", Same(Face(main), "bronzeTop")
    and Same(main.faceBottom._gradient[2], "bronzeBottom"))
local face = Face(main)
suite.check("not solid gold", face[1] < 0.6 and face[2] < 0.5 and face[3] < 0.3, face[1])
suite.check("with light words", Same(main.label._textColor, "mainText"))
suite.check("and no glow round it", main.glow == nil)
main:GetScript("OnEnter")(main)
suite.check("its face lights under the mouse", Same(Face(main), "bronzeLitTop"))
main:GetScript("OnLeave")(main)
suite.check("and goes back", Same(Face(main), "bronzeTop"))
main:Disable()
suite.check("a disabled button fades its words", Same(main.label._textColor, "mainText")
    and Near(main.label._textColor[4], Glass.DIM))
suite.near("and the rest", main.rim._color[4], C.bronzeEdge[4] * Glass.DIM)
-- Its edge is four lines, not a fill under the face: gold under a faded
-- face showed through as olive.
local _, _, mw, mh = env.Rect(main)
local filled = 0
for _, line in ipairs(main.rims) do
    local _, _, w, h = env.Rect(line)
    if w and h and w > mw / 2 and h > mh / 2 then filled = filled + 1 end
end
suite.check("nothing gold lies under the face", filled == 0, filled)
main:Enable()
suite.check("enabled, it is whole again", Near(main.rim._color[4], C.bronzeEdge[4]))
local pick = Glass.Button(UIParent, "8 Hours")
pick:SetPicked(true)
suite.check("a picked button is bronze too", Same(Face(pick), "pickedTop") and Same(pick.label._textColor, "mainText"))
pick:SetPicked(false)
suite.check("and plain when let go", Same(Face(pick), "plateTop"))

-- A button with a picture for its words: our bold X on the small buttons
-- that take a thing away, in the label's place and color in every state.
do
    local function Tinted(b, key, dim)
        local v, t = b.mark._vertex, b.label._textColor
        for i = 1, 4 do if not Near(v[i], t[i]) then return false end end
        return Same(v, key) and Near(v[4], (C[key][4] or 1) * (dim or 1))
    end
    local function Offset(b)
        local bx, by, bw, bh = env.Rect(b)
        local mx, my, mw, mh = env.Rect(b.mark)
        return mx + mw / 2 - bx - bw / 2, my + mh / 2 - by - bh / 2
    end
    local opts = { width = Theme.sizes.rowButton, height = Theme.sizes.rowButton,
        size = Theme.sizes.fontSmall, mark = "close_x" }
    local take = Glass.Button(UIParent, "x", opts)
    take:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
    suite.check("a take-away button wears the close gem's X", take.mark
        and take.mark:GetTexture():find("close_x") ~= nil and take.mark:IsShown())
    suite.check("not the typed letter", not take.label:IsShown())
    local _, _, takeW, takeH = env.Rect(take)
    suite.check("in a button of the same size", Near(takeW, opts.width) and Near(takeH, opts.height))
    local x, y = Offset(take)
    suite.check("in its middle", math.abs(x) < 1e-6 and math.abs(y) < 1e-6)
    suite.check("in the words' gold", Tinted(take, "accent"))
    take:GetScript("OnEnter")(take)
    suite.check("brighter under the mouse", Tinted(take, "accentHi"))
    take:GetScript("OnMouseDown")(take)
    suite.check("the held words' color while held", Tinted(take, "downText"))
    x, y = Offset(take)
    suite.check("and it drops as the words do", math.abs(x) < 1e-6 and math.abs(y + Glass.Px(take, 2)) < 1e-6, y)
    take:GetScript("OnMouseUp")(take)
    x, y = Offset(take)
    suite.check("let go, it is back", math.abs(y) < 1e-6 and Tinted(take, "accentHi"), y)
    take:GetScript("OnLeave")(take)
    take:Disable()
    suite.check("faded on a button that can't be pressed", Tinted(take, "accent", Glass.DIM))
    take:Enable()
    suite.check("and whole again after", Tinted(take, "accent"))
    suite.check("a button with words has no picture", pick.mark == nil and pick.label:IsShown())
    local hasArt = Glass.HasArt
    Glass.HasArt = function() return false end
    local typed = Glass.Button(UIParent, "x", opts)
    suite.check("without the art, the typed x stays", typed.mark == nil and typed.label:IsShown()
        and typed.label:GetText() == "x")
    Glass.HasArt = hasArt
end

-- Switches: a groove with a diamond knob, gold up to the knob when on.
local switch = Glass.Switch(UIParent, "Test:")
suite.check("a switch that is off has a grey knob", switch.knob:GetTexture():find("knob_off") ~= nil)
suite.check("and no gold in its groove", not switch.fill:IsShown())
local _, _, _, offX = switch.knob:GetPoint(1)
local changed
switch.OnChange = function(on) changed = on end
switch:GetScript("OnClick")(switch)
suite.check("a click turns it on", switch:IsOn() and changed == true)
suite.check("with a gold knob", switch.knob:GetTexture():find("knob_on") ~= nil)
suite.check("and the groove lit gold up to it", switch.fill:IsShown())
local _, _, _, onX = switch.knob:GetPoint(1)
suite.check("the knob moves right", onX > offX, tostring(onX) .. " " .. tostring(offX))
switch:SetOn(false)
suite.check("SetOn turns it off quietly", not switch:IsOn() and changed == true)

-- Rows.
local row1 = Glass.Row(UIParent, 1)
local row2 = Glass.Row(UIParent, 2)
-- Most rows are never picked nor under the mouse: what they show then is
-- made the first time it is needed.
suite.check("a new row has only its band and line", row1.picked == nil and row1.pickedEdge == nil and row1.hover == nil)
suite.check("odd rows have no band", not row1.band:IsShown())
suite.check("even rows are a touch lighter", row2.band:IsShown())
suite.check("with a dark line under each", Same(row1.line._color, "rowLine"))
row1:SetPicked(true)
suite.check("a picked row has its gold edge", row1.pickedEdge:IsShown())
suite.check("and a bronze wash", row1.picked[1]:IsShown() and Same(row1.picked[1]._gradient[2], "rowPickedFrom"))
row1:GetScript("OnEnter")(row1)
suite.check("a picked row does not also light up", not (row1.hover and row1.hover[1]:IsShown()))
row2:GetScript("OnEnter")(row2)
suite.check("the row under the mouse lights up", row2.hover[1]:IsShown())
suite.check("with no gold edge", not (row2.pickedEdge and row2.pickedEdge:IsShown()))
row2:GetScript("OnLeave")(row2)
suite.check("and goes dark again", not row2.hover[1]:IsShown())
row1:SetPicked(false)
suite.check("let go, the wash goes", not row1.picked[1]:IsShown() and not row1.pickedEdge:IsShown())

-- Boxes: sunk into the glass, a gold line under while typing.
local box = Glass.Input(UIParent, { icon = "magnifier" })
suite.check("a box is a dark well", Same(box.well._color, "input"))
suite.check("with no gold line at rest", not box.focusLine[1]:IsShown())
box:GetScript("OnEditFocusGained")(box)
suite.check("a box in use has a gold line", box.focusLine[1]:IsShown() and box.focusLine[2]:IsShown())
box:GetScript("OnEditFocusLost")(box)
suite.check("and loses it after", not box.focusLine[1]:IsShown())

-- The search glass and the menu's chevron at the gem marks' weight
-- (2026-12-21): drawn 32 across, each under the name it had. The glass's
-- strokes are 4 pixels of 32 (3 squares of 24), and it keeps its size.
do
    local function Row(name, y)
        local file = io.open(lfs_cwd .. "/Media/" .. name .. ".tga", "rb")
        local data = file and file:read("*a") or ""
        if file then file:close() end
        if #data < 18 + 32 * 32 * 4 then return 0, 0 end
        local width = data:byte(13) + data:byte(14) * 256
        local solid = 0
        for x = 0, 31 do
            solid = solid + data:byte(18 + (y * width + x) * 4 + 4) / 255
        end
        return width, solid
    end
    -- Across the ring's middle: two walls of 4.
    local width, solid = Row("magnifier", 12)
    suite.check("the search glass is 32 across", width == 32, width)
    suite.near("its ring is the family's weight", solid, 8, 0.6)
    -- Across the chevron above its point: one arm, 5 wide on the slant,
    -- the drop-down's weight on the screen in a smaller square.
    width, solid = Row("arrow_right", 11)
    suite.check("the menu's chevron is 32 across", width == 32, width)
    suite.near("its arm is the family's weight", solid, 5 * math.sqrt(2), 0.6)
    suite.near("the search glass keeps its size", box.icon:GetWidth() * Theme.PIXELS_PER_UNIT, 26, 0.01)
    suite.near("both ways", box.icon:GetHeight() * Theme.PIXELS_PER_UNIT, 26, 0.01)
end

-- The emblem and gems.
local emblem = Glass.Emblem(UIParent)
suite.check("the emblem says B, in our bold art", emblem.letter:GetTexture():find("emblem_b") ~= nil)
suite.check("the emblem has no glow at rest", not emblem.glow:IsShown())
suite.check("its fill is dark", Near(emblem.fill._vertex[1], 0x12 / 255) and Near(emblem.fill._vertex[4], 1))
suite.check("its diamond is pale gold, lit from the top", emblem.ring._gradient ~= nil)
emblem:GetScript("OnEnter")(emblem)
suite.check("the mouse lights it", emblem.glow:IsShown())
emblem:GetScript("OnLeave")(emblem)
suite.check("and the light goes with the mouse", not emblem.glow:IsShown())
emblem:SetLit(true)
emblem:GetScript("OnEnter")(emblem)
emblem:GetScript("OnLeave")(emblem)
suite.check("lit (its menu open), it stays lit after the mouse leaves", emblem.glow:IsShown())
emblem:SetLit(false)
suite.check("unlit, the light goes", not emblem.glow:IsShown())
local gem = Glass.Gem(UIParent, "close")
suite.check("the close gem has its bold X", gem.mark:GetTexture():find("close_x") ~= nil)
suite.near("the X is drawn two thirds of the gem's width", gem.mark:GetWidth() / gem:GetWidth(), 0.66)
suite.check("the close gem is a dark red at its rim", gem.fill:GetTexture():find("disc") ~= nil
    and Near(gem.fill._vertex[1], 0x8E / 255) and Near(gem.fill._vertex[2], 0x33 / 255))
suite.check("lit a calm red in its body", gem.light:GetTexture():find("gem_light") ~= nil
    and Near(gem.light._vertex[1], 0xC2 / 255) and Near(gem.light._vertex[2], 0x58 / 255))
local fold = Glass.Gem(UIParent, "fold")
suite.check("the fold gem is faint glass, lit the same way", fold.light:GetTexture():find("gem_light") ~= nil
    and fold.fill._vertex[4] < fold.light._vertex[4])
fold:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
-- The gem marks (2026-12-21): a bar with round ends over the whole gem, in
-- the close X's white, on a smoky dark disc a pixel wider than the gem.
suite.check("its bar is our round-ended art", fold.mark:GetTexture():find("mark_fold") ~= nil)
local _, _, foldW, foldH = env.Rect(fold)
local _, _, markW, markH = env.Rect(fold.mark)
suite.check("drawn over the whole gem", math.abs(markW - foldW) < 1e-6 and math.abs(markH - foldH) < 1e-6)
suite.check("in the close X's white", Near(fold.mark._vertex[1], C.gemMark[1]) and Near(fold.mark._vertex[3], C.gemMark[3]))
local _, _, backW = env.Rect(fold.backing)
suite.check("a smoky dark disc under it", fold.backing:GetTexture():find("disc") ~= nil
    and fold.backing._vertex[1] < 0.05 and Near(fold.backing._vertex[4], 0.45))
suite.near("a pixel wider than the gem each side", backW - foldW, 2 * Glass.Px(fold, 1), 1e-6)
local backLayer, backSub = fold.backing:GetDrawLayer()
local fillLayer, fillSub = fold.fill:GetDrawLayer()
suite.check("under the gem's own disc", backLayer == "BACKGROUND" and fillLayer == "BACKGROUND"
    and (backSub or 0) < (fillSub or 0))
suite.check("none under the red close gem", gem.backing == nil)
local lock = Glass.Gem(UIParent, "lock")
suite.check("the lock gem shows the open padlock, the bar's state now",
    lock.mark:GetTexture():find("mark_lock_open") ~= nil and lock.backing ~= nil)
suite.check("in the close X's white", Near(lock.mark._vertex[1], C.gemMark[1]))
lock:GetScript("OnEnter")(lock)
suite.check("under the mouse its ring lights, the padlock stays white", Near(lock.mark._vertex[1], C.gemMark[1])
    and Near(lock.ring._vertex[2], 0xE2 / 255))
lock:GetScript("OnLeave")(lock)

-- A client not restarted since the marks came keeps the old dash and the
-- gold padlock.
do
    local hasArt = Glass.HasArt
    Glass.HasArt = function() return false end
    local old = Glass.Gem(UIParent, "fold")
    suite.near("without the art, the old dash is 16 by 3", old.mark:GetWidth() * Theme.PIXELS_PER_UNIT, 16, 0.01)
    old:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
    local _, oldBottom, _, oldH = env.Rect(old)
    local _, dashBottom, _, dashH = env.Rect(old.mark)
    suite.near("its top 19 pixels down, on a whole pixel",
        oldBottom + oldH - dashBottom - dashH, Glass.Px(old, 19), 1e-6)
    local oldLock = Glass.Gem(UIParent, "lock")
    suite.check("and the old padlock in gold", oldLock.mark:GetTexture():find("lock_open") ~= nil
        and oldLock.mark:GetTexture():find("mark_lock_open") == nil and Near(oldLock.mark._vertex[1], C.accent[1]))
    oldLock:GetScript("OnEnter")(oldLock)
    suite.check("which brightens under the mouse", Near(oldLock.mark._vertex[1], C.accentHi[1]))
    Glass.HasArt = hasArt
end
local _, _, ringW = env.Rect(fold.ring)
local _, _, innerW = env.Rect(fold.innerRing)
suite.check("its ring lies outside it, two pixels wide", ringW > innerW and innerW > foldW, ringW)
suite.check("it has no edge of its own", gem.ring._vertex[4] == 0)
gem:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
local _, _, gemW = env.Rect(gem)
local _, _, outW = env.Rect(gem.outline)
suite.check("a thin dark ring round it", gem.outline:GetTexture():find("disc") ~= nil and outW > gemW, outW)
suite.check("and a light inside its top", gem.shine:GetTexture():find("gem_shine") ~= nil)
gem:GetScript("OnEnter")(gem)
suite.check("a gold edge under the mouse", gem.ring._vertex[4] == 1 and Near(gem.ring._vertex[2], 0xE2 / 255))
gem:GetScript("OnLeave")(gem)
suite.check("and none after", gem.ring._vertex[4] == 0)

-- A glow round a thin line is as faint as the mockups' blurred shadow: a
-- 3 pixel line blurred by 5 pixels peaks near a quarter of the color.
local holder = CreateFrame("Frame", nil, UIParent)
local thin = holder:CreateTexture()
local glow = Glass.LineGlow(holder, thin, "accent", 5, "ARTWORK", 0, 3)
suite.near("a thin line's glow is faint", glow[1]._vertex[4], 3 / (5 * math.sqrt(2 * math.pi)), 0.001)
local thick = Glass.LineGlow(holder, thin, "accent", 5, "ARTWORK", 0, 40)
suite.near("a wide line's glow tops out at the color", thick[1]._vertex[4], 1, 0.001)

-- Every word on the glass has the five addons' word shadow: 0.6, a little
-- firmer (0.7) under gold words, one pixel down and right.
do
    local parent = CreateFrame("Frame", nil, UIParent)
    parent.CreateFontString = function()
        local fs = env.Stub and env.Stub() or CreateFrame("Frame")
        fs.SetShadowColor = function(self, r, g, b, a) self._shadow = { r, g, b, a } end
        fs.SetShadowOffset = function(self, x, y) self._offset = { x, y } end
        return fs
    end
    local words = Glass.Text(parent, nil, "muted")
    suite.check("a word has a soft shadow down and right", words._shadow and words._shadow[4] == 0.6
        and words._offset[1] == 1 and words._offset[2] == -1)
    local plain = Glass.Text(parent)
    suite.check("words with no color named have it too", plain._shadow and plain._shadow[4] == 0.6)
    local gold = Glass.Text(parent, nil, "accent")
    suite.check("gold words have a firmer one", gold._shadow and gold._shadow[4] == 0.7)
    suite.check("the five addons' strengths", C.wordShadow[4] == 0.6 and C.wordShadowGold[4] == 0.7)
end

suite.done()
