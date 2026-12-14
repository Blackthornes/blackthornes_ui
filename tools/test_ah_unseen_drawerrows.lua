-- Tradeskills' drawer is faded with its mouse off while ours is open
-- (AH:Cover, on open and a moment after). Its Sell list makes a row button
-- the first time it has that many lines (UI/Widgets.lua AcquireRow), and
-- each row carries its own buttons (the price field, the List button). Its
-- Refresh keeps running under ours (Read/Tradeskills.lua says so: that is
-- how Ready to Sell stays current). A line added after we covered it (loot
-- in the bags, a scan pricing an item) makes a new row that takes clicks,
-- unseen, wherever ours does not cover the drawer (ours folded or dragged).
-- The drawer is covered again only when its view is switched
-- (AuctionWheel:PlaceDrawer), never for a new row.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_drawerrows")

local drawer
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
    drawer = env.New("Frame", UIParent, "BlackthornesTSPostPanel")
    drawer:EnableMouse(true)
    drawer:SetAlpha(1)
    _G.BlackthornesTSPostPanel = drawer
end })
local Window = ns.AuctionWindow

-- The drawer's Sell list, with the rows it had when the house opened.
local list = env.New("Frame", drawer)
local first = env.New("Button", list)

fake.Open()
env.RunTimers(1)
suite.check("the drawer is faded with its rows' mouse off", drawer:GetAlpha() == 0
    and not first:IsMouseClickEnabled())

-- Loot comes in: Tradeskills' Refresh has one more line, so one more row,
-- with its List button.
local row = env.New("Button", list)
local listButton = env.New("Button", row)
env.Fire("BAG_UPDATE_DELAYED")
env.RunTimers(1)

-- The player folds ours to its top strip.
Window:SetFolded(true)
env.RunTimers(1)
suite.check("the new row takes no clicks unseen", not row:IsMouseClickEnabled())
suite.check("nor its List button", not listButton:IsMouseClickEnabled())

suite.done()
