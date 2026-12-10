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
suite.check("a panel has a shadow", big.shadow and #big.shadow == 8)
suite.check("the sheen is no taller than the panel", small.sheen._height <= 300)
local corner = small.glass.corners[1]
suite.check("corners are our own art", corner:GetTexture():find("corner_fill") ~= nil)
local drop = Glass.Panel(UIParent, { squareTop = true })
suite.check("a drop-down's top corners are square", drop.glass.corners[1]:GetTexture() == nil)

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

-- Buttons fit their words, in any language.
local long = "Использовать аукционный дом игры"
local button = Glass.Button(UIParent, long)
suite.check("a button is wider than its words", button:GetWidth() > button.label:GetStringWidth())
local main = Glass.Button(UIParent, "Buy Now", { main = true })
suite.check("the main button is gold", main.glass.topStrip._color[1] == C.accentHi[1])
suite.check("the main button has dark words", main.label._textColor[1] == C.ink[1])
suite.check("the main button glows", main.glow and #main.glow == 8)
main:Disable()
suite.check("a disabled button greys its words", main.label._textColor[1] == C.disabled[1])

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
suite.check("the emblem says B", emblem.letter:GetText() == "B")
local gem = Glass.Gem(UIParent, "close")
suite.check("the close gem has its X", gem.mark:GetTexture():find("cross") ~= nil)

suite.done()
