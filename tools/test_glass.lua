-- The glass look: the Theme's values are the mockups', and the pieces are
-- built from them.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("glass")

local ns = env.Load()
local Theme, Glass = ns.Theme, ns.Glass
local C = Theme.colors

local function Near(a, b) return math.abs(a - b) <= 1 / 255 + 1e-9 end
suite.check("gold is #E6BC5C", Near(C.accent[1], 0xE6 / 255) and Near(C.accent[2], 0xBC / 255) and Near(C.accent[3], 0x5C / 255))
suite.check("bright gold is #FFE2A0", Near(C.accentHi[2], 0xE2 / 255) and Near(C.accentHi[3], 0xA0 / 255))
suite.check("panels are 88% glass", C.bodyAlpha == 0.88)
suite.check("big windows are 95%", C.bigAlpha == 0.95)
suite.check("the edge is white at 13%", C.edge[4] == 0.13 and C.edge[1] == 1)
suite.check("the body starts at rgb 30,35,43", Near(C.bodyTop[1], 30 / 255) and Near(C.bodyTop[3], 43 / 255))
suite.check("an unknown key is white", select(4, Theme.Unpack("nope")) == 1)

-- One screen pixel.
_G.GetPhysicalScreenSize = function() error("no") end
suite.check("a pixel is 1 unit when the client can't say", Glass.Pixel(UIParent) == 1)
_G.GetPhysicalScreenSize = function() return 3840, 2160 end
env.uiScale = 1
suite.near("a pixel at scale 1 on 4K", Glass.Pixel(UIParent), 768 / 2160)
env.uiScale = 0.5
suite.near("a pixel at scale 0.5 on 4K", Glass.Pixel(UIParent), 768 / 2160 / 0.5)
env.uiScale = 1

-- Panels.
local function BodyAlpha(panel)
    local strip = panel.glass.topStrip
    return strip._color and strip._color[4]
end
local small = Glass.Panel(UIParent)
small:SetSize(200, 300)
suite.check("a panel's body is 88%", BodyAlpha(small) == 0.88, BodyAlpha(small))
local big = Glass.Panel(UIParent, { big = true })
suite.check("a big panel's body is 95%", BodyAlpha(big) == 0.95, BodyAlpha(big))
suite.check("a panel has a shadow round it", big.shadow and #big.shadow == 23, big.shadow and #big.shadow)
suite.check("the sheen is no taller than the panel", small.sheen._height <= 300)

-- The shadow's pieces each cover ground outside the panel and none sits
-- under it (the glass would show it through as a dark patch).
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
local reach, dropBy = Theme.sizes.shadowReach, Theme.sizes.shadowDrop
local wantArea = (bw + 2 * reach) * (bh + 2 * reach) - bw * bh
suite.near("the shadow covers the ring round the panel", area, wantArea, 0.5)

-- The body's upper gradient reaches 55% of the way down once sized.
local upper = big.glass.upper
local _, ub, _, uh = env.Rect(upper)
suite.near("the upper body ends at 55%", (bb + bh) - ub, bh * 0.55, 0.5)
local corner = small.glass.corners[1]
suite.check("corners are our own art", corner:GetTexture():find("corner_fill") ~= nil)
local drop = Glass.Panel(UIParent, { squareTop = true })
suite.check("a drop-down's top corners are square", drop.glass.corners[1]:GetTexture() == nil)
suite.check("a drop-down has a gold line on top", drop.goldTop ~= nil and drop.goldTop._gradient ~= nil)
suite.check("a plain panel has no gold line", small.goldTop == nil)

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
-- never solid gold (the owner, 2026-12-10).
local function Same(color, key)
    local want = C[key]
    return color and math.abs(color[1] - want[1]) < 1e-6 and math.abs(color[2] - want[2]) < 1e-6
        and math.abs(color[3] - want[3]) < 1e-6
end
suite.check("a plain button has a dark face", Same(button.glass.topStrip._color, "plateTop"))
suite.check("and gold words", Same(button.label._textColor, "accent"))
suite.check("with a shadow under them", button.label._shadowColor and button.label._shadowColor[4] == 1)
button:GetScript("OnEnter")(button)
suite.check("under the mouse its edge lights gold", Same(button.glass.edges[#button.glass.edges]._color, "accent"))
suite.check("and its words brighten", Same(button.label._textColor, "accentHi"))
button:GetScript("OnLeave")(button)
suite.check("then go back", Same(button.label._textColor, "accent")
    and Same(button.glass.edges[#button.glass.edges]._color, "buttonEdge"))
local main = Glass.Button(UIParent, "Buy Now", { main = true })
suite.check("the main button is bronze", Same(main.glass.topStrip._color, "bronzeTop"))
local face = main.glass.topStrip._color
suite.check("not solid gold", face[1] < 0.5 and face[2] < 0.5 and face[3] < 0.5, face[1])
suite.check("with bright gold words", Same(main.label._textColor, "accentHi"))
suite.check("and no glow round it", main.glow == nil)
main:GetScript("OnEnter")(main)
suite.check("its face lights under the mouse", Same(main.glass.topStrip._color, "bronzeLitTop"))
main:GetScript("OnLeave")(main)
suite.check("and goes back", Same(main.glass.topStrip._color, "bronzeTop"))
main:Disable()
suite.check("a disabled button greys its words", main.label._textColor[1] == C.disabled[1])
main:Enable()
local switch = Glass.Switch(UIParent, "Test:")
switch:SetOn(true)
suite.check("a switch that is on is bronze, not solid gold", Same(switch.track.glass.topStrip._color, "bronzeTop"))

-- Rows.
local row1 = Glass.Row(UIParent, 1)
local row2 = Glass.Row(UIParent, 2)
suite.check("odd rows have no band", not row1.band:IsShown())
suite.check("even rows are a touch lighter", row2.band:IsShown())
row1:SetPicked(true)
suite.check("a picked row has its gold edge", row1.pickedEdge:IsShown())
row1:GetScript("OnEnter")(row1)
suite.check("a picked row does not also light up", not row1.hover[1]:IsShown())
row2:GetScript("OnEnter")(row2)
suite.check("the row under the mouse lights up", row2.hover[1]:IsShown())
row2:GetScript("OnLeave")(row2)
suite.check("and goes dark again", not row2.hover[1]:IsShown())

-- Boxes.
local box = Glass.Input(UIParent, { icon = "magnifier" })
box:GetScript("OnEditFocusGained")(box)
suite.check("a box in use has a gold edge", box.glass.edges[1]._vertex[1] == C.inputFocus[1])
box:GetScript("OnEditFocusLost")(box)
suite.check("and loses it after", box.glass.edges[1]._vertex[1] == C.inputEdge[1])

-- The emblem and gems.
local emblem = Glass.Emblem(UIParent)
suite.check("the emblem says B, in our bold art", emblem.letter:GetTexture():find("emblem_b") ~= nil)
local gem = Glass.Gem(UIParent, "close")
suite.check("the close gem has its bold X", gem.mark:GetTexture():find("close_x") ~= nil)
suite.near("the X is drawn two thirds of the gem's width", gem.mark:GetWidth() / gem:GetWidth(), 0.66)
suite.check("the close gem is a calm red", Near(gem.fill._vertex[1], 168 / 255) and Near(gem.fill._vertex[2], 62 / 255))
suite.check("it has no edge of its own", gem.ring._vertex[4] == 0)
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

suite.done()
