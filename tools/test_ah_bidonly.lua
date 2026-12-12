-- Sell: Price Each starts at the lowest buyout. A listing with only a bid
-- (no buyout) is shown in Listed Now, but its bid is never the price to
-- post at.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_bidonly")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Sell, Selling, Window = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end

fake.Bag(1, 1, 2852, 1)
fake.Open()
Window:SelectTab("sell")
Click(Sell.bags.rows[1])
env.RunTimers(2.5)

-- The cheapest listing has a 1 silver bid and no buyout.
fake.items[2852] = {
    { auctionID = 31, quantity = 1, minBid = 100, timeLeft = 2 },
    { auctionID = 32, quantity = 1, minBid = 15000, buyoutAmount = 19000, timeLeft = 2 },
}
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.RunTimers(0.2)
suite.check("both listings show", #Selling.listings == 2, #Selling.listings)
suite.check("Price Each is the lowest buyout, not the bid", Selling.price == 19000, Selling.price)

-- Only bids up: nothing to start from, so the price stays as it was.
Selling:Pick(nil)
Click(Sell.bags.rows[1])
env.RunTimers(2.5)
local before = Selling.price
fake.items[2852] = {
    { auctionID = 31, quantity = 1, minBid = 100, timeLeft = 2 },
    { auctionID = 33, quantity = 1, bidAmount = 250, minBid = 260, timeLeft = 2 },
}
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.RunTimers(0.2)
suite.check("only bids listed: no bid becomes the price", Selling.price == before
    and Selling.price ~= 100 and Selling.price ~= 250 and Selling.price ~= 260, Selling.price)

suite.done()
