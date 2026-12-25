-- The item search (the pane's prices for the row picked on Buy) is lost:
-- the game drops it (AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED) or nothing
-- answers: it is asked once more.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("itemsearch_lost")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
end })
local Buy, Pane, Buying = ns.AuctionBuy, ns.AuctionBuyPane, ns.AuctionBuying
local Key, Click = env.Key, env.Click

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

-- 2. Nothing answers at all, for a piece of gear.
fake.browse = { { itemKey = Key(2852), totalQuantity = 2, minPrice = 19000 } }
Buy:Search()
env.RunTimers(2.5)
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
for _, r in ipairs(Buy.results.rows) do if r:IsShown() and r.data and r.data.itemID == 2852 then row = r end end
fake.calls = {}
Click(row)
env.RunTimers(2.5)
suite.check("picking asks for the auctions", fake.Count("SendSearchQuery") == 1)
env.RunTimers(30)
suite.check("no answer: the auctions are asked again", fake.Count("SendSearchQuery") == 2,
    "sent " .. fake.Count("SendSearchQuery") .. "; state " .. tostring(Buying.state) .. ", rows " .. #Buying:Rows())
