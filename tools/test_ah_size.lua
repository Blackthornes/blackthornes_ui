-- "Window Size:" in Settings: our auction house at a share of its whole
-- size, 100 to 50. 100 is the size it always had. The window's top left
-- corner stays put, its spot is kept right, and its thin lines are still
-- whole screen pixels.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_size")

local function Load(saved)
    return env.Load(nil, { before = function()
        fake.Install(env)
        _G.BlackthornesUIDB = saved
    end })
end
local function Near(a, b) return math.abs(a - b) < 0.01 end
-- The window's left, top, width and height on the screen.
local function Spot(frame)
    local l, b, w, h = env.Rect(frame)
    return l, b + h, w, h
end
local function Says(frame) return ("%.1f %.1f %.1f %.1f"):format(Spot(frame)) end

-- A save from before the setting: nothing moves.
local ns = Load({ windowSpots = {} })
local Window, Glass = ns.AuctionWindow, ns.Glass
fake.Open()
env.RunTimers(1)
local frame = Window.frame
local left, top, width, height = Spot(frame)
suite.check("an old save opens at today's size", ns.DB().auctionHouseSize == 100
    and Near(width, Window.WIDTH) and Near(height, Window.HEIGHT), Says(frame))

-- The Settings window's row, clicked while the auction house is open.
ns.Settings:Show()
local row = ns.Settings.steppers[1]
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
suite.check("the row says 100%, with no more to add", env.Plain(row.number._text) == "100%"
    and not row.plus:IsEnabled() and row.minus:IsEnabled())
Click(row.minus)
suite.check("minus makes the open window a tenth smaller", env.Plain(row.number._text) == "90%"
    and Near(select(3, Spot(frame)), width * 0.9), Says(frame))
local l, t = Spot(frame)
suite.check("its top left corner stays put", Near(l, left) and Near(t, top), Says(frame))
for _ = 1, 9 do Click(row.minus) end
suite.check("50% is the smallest", ns.DB().auctionHouseSize == 50 and not row.minus:IsEnabled()
    and row.plus:IsEnabled())
l, t = Spot(frame)
suite.check("still the same corner", Near(l, left) and Near(t, top), Says(frame))
suite.check("a window never dragged keeps no spot", ns.DB().windowSpots.auctionHouse == nil)

-- Every thin line in the window is a whole number of screen pixels.
local function Whole(what, region, size)
    local pixels = size / Glass.Pixel(region)
    suite.check(what .. " is whole pixels at 50%", pixels > 0.99 and Near(pixels, math.floor(pixels + 0.5)),
        ("%.3f pixels"):format(pixels))
end
local function Lines()
    Whole("the light along the glass", frame, frame.topLight:GetHeight())
    Whole("a button's edge", frame.gameAH, frame.gameAH.edgeWidth)
    Whole("a tab's shade", Window.tabButtons.buy, Window.tabButtons.buy.shade:GetHeight())
    local heading = ns.AuctionBuy.results.heading
    Whole("the line under a heading", heading.line, heading.line.dark:GetHeight())
end
Lines()
-- An icon that is not whole pixels across rounds apart from its edge.
local holder = Glass.ItemIcon(frame, ns.Theme.sizes.icon)
for size = 90, 50, -10 do
    Window:SetSize(size)
    Whole("an item icon at " .. size .. "%", holder, holder:GetWidth())
end

-- The plus: both bars one thickness, and in the middle of the button.
local function Pixels(region, size) return math.floor(size / Glass.Pixel(region) + 0.5) end
local across, up, down = unpack(row.plus.mark.bars)
local thick, long, side = Pixels(row, across:GetHeight()), Pixels(row, across:GetWidth()), Pixels(row, row.plus:GetWidth())
suite.check("the plus is even", Near(up:GetWidth(), across:GetHeight()) and Near(up:GetHeight(), down:GetHeight())
    and Near(up:GetHeight() * 2 + across:GetHeight(), across:GetWidth()))
suite.check("and in the middle of its button", (long - thick) % 2 == 0 and (side - long) % 2 == 0,
    ("%d %d %d"):format(thick, long, side))

-- Set Default on Window Locations: the first spot, on the screen the same
-- place at any size.
ns.ResetSpots()
l, t = Spot(frame)
suite.check("Set Default puts a smaller window in the same first spot", Near(l, left) and Near(t, top), Says(frame))

-- Dragged, then another size: the spot kept is where the window is.
frame:GetScript("OnDragStart")(frame)
frame:ClearAllPoints()
frame:SetPoint("CENTER", UIParent, "CENTER", 200, -100)
frame:GetScript("OnDragStop")(frame)
left, top = Spot(frame)
ns.Settings:Show()
Click(row.plus)
Click(row.plus)
l, t = Spot(frame)
suite.check("a dragged window keeps its corner too", Near(l, left) and Near(t, top), Says(frame))

-- After a reload: the same size in the same place.
local function Copy(from)
    local to = {}
    for k, v in pairs(from) do to[k] = type(v) == "table" and Copy(v) or v end
    return to
end
ns = Load(Copy(ns.DB()))
Window, Glass = ns.AuctionWindow, ns.Glass
fake.Open()
env.RunTimers(1)
frame = Window.frame
l, t, width = Spot(frame)
suite.check("a reload keeps the size", ns.DB().auctionHouseSize == 70 and Near(width, Window.WIDTH * 0.7), Says(frame))
suite.check("and the spot", Near(l, left) and Near(t, top), Says(frame))

-- Folded, the strip's corner stays as well.
Window:SetFolded(true)
Window:SetSize(100)
l, t = Spot(frame)
suite.check("a folded window keeps its corner", Near(l, left) and Near(t, top), Says(frame))
Window:SetFolded(false)

-- Another size picked before the auction house was opened this session.
ns = Load({ auctionHouseSize = 100, windowSpots = { auctionHouse = { "CENTER", "CENTER", 40, -60 } } })
ns.AuctionWindow:SetSize(50)
fake.Open()
env.RunTimers(1)
l, t, width, height = Spot(ns.AuctionWindow.frame)
suite.check("a kept spot holds its middle", Near(l + width / 2, env.SCREEN_W / 2 + 40)
    and Near(t - height / 2, env.SCREEN_H / 2 - 60), Says(ns.AuctionWindow.frame))

-- A screen the window is made smaller for: the size is a share of that.
local wide, tall = env.SCREEN_W, env.SCREEN_H
env.SCREEN_W, env.SCREEN_H = 768 * 16 / 9, 768
ns = Load()
fake.Open()
env.RunTimers(1)
frame = ns.AuctionWindow.frame
width = select(3, Spot(frame))
ns.AuctionWindow:SetSize(50)
suite.check("the first step counts on a small screen too", Near(select(3, Spot(frame)), width / 2), Says(frame))
env.SCREEN_W, env.SCREEN_H = wide, tall

-- Straight from 100 to 50 on a 1080p screen, where the rim is as wide at
-- both: the grain in the glass is measured again all the same.
local across4k, down4k = env.PHYSICAL_W, env.PHYSICAL_H
env.PHYSICAL_W, env.PHYSICAL_H = 1920, 1080
ns = Load()
fake.Open()
env.RunTimers(1)
frame = ns.AuctionWindow.frame
local function Grain() return frame.grain._texCoord[2] end
ns.AuctionWindow:SetSize(50)
local straight = Grain()
ns.AuctionWindow:SetSize(60)
ns.AuctionWindow:SetSize(50)
suite.check("the grain fits after a big jump", Near(straight, Grain()), straight .. " " .. Grain())
env.PHYSICAL_W, env.PHYSICAL_H = across4k, down4k

-- A number no one picked (a save changed by hand) stays in range.
ns = Load({ auctionHouseSize = 5 })
suite.check("never under 50%", ns.AuctionWindow:Size() == 50)
ns = Load({ auctionHouseSize = "x" })
suite.check("words read as 100%", ns.AuctionWindow:Size() == 100)

suite.done()
