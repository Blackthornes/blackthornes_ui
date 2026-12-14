-- The item search (the pane's prices for the row picked on Buy) is lost:
-- the game drops it (AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED) or nothing
-- answers. 12-13 made our browse searches ask once more
-- (AuctionSearch:AskAgain); the pane's SendSearchQuery has no such net.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("itemsearch_lost")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = { Prices = { WatchScans = function() return true end } }
    _G.BlackthornesTS_API = { version = 1, GetPrice = function() return nil end }
end })
local Buy, Pane, Buying = ns.AuctionBuy, ns.AuctionBuyPane, ns.AuctionBuying
local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end

fake.Open()
Buy:Search()
env.RunTimers(2.5)
fake.browse = { { itemKey = Key(2840), totalQuantity = 250, minPrice = 100 } }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
local row
for _, r in ipairs(Buy.results.rows) do if r:IsShown() and r.data and r.data.itemID == 2840 then row = r end end

-- 1. The game drops it.
fake.calls = {}
Click(row)
env.RunTimers(2.5)
suite.check("picking asks for the prices", fake.Count("SendSearchQuery") == 1)
env.Fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
env.RunTimers(15)
env.RunTimers(15)
suite.check("a dropped price search is asked again", fake.Count("SendSearchQuery") == 2,
    "SendSearchQuery sent " .. fake.Count("SendSearchQuery") .. " time(s); pane state " .. tostring(Buying.state)
    .. ", rows " .. #Buying:Rows() .. ", Buy Now enabled " .. tostring(Pane.buyButton:IsEnabled()))
