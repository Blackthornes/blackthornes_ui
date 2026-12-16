-- Listed Now shows a bid-only listing's bid in its price column, with no
-- mark, and a click on it makes Price Each that bid. The 12-12 fix keeps a
-- bid from being the starting price ("its bid shows, but is never the price
-- to post at"); the row click still takes it.
--
-- Steps: pick Copper Chain Pants. Listed Now: a 1s bid-only listing (top),
-- then 1g 90s buyout. Click the top row (the "cheapest") to match it.
-- Expected: Price Each is not a bid (stays, or takes the lowest buyout).
-- Got: Price Each 1s.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("sell_bidonly_click")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Sell, Selling, Window = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow
local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Text(fs) return env.Plain(fs._text) end

fake.Bag(1, 1, 2852, 1)
fake.Open()
Window:SelectTab("sell")
Click(Sell.bags.rows[1])
env.RunTimers(2.5)
fake.items[2852] = {
    { auctionID = 31, quantity = 1, minBid = 100, timeLeft = 2 },
    { auctionID = 32, quantity = 1, minBid = 15000, buyoutAmount = 19000, timeLeft = 2 },
}
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.RunTimers(0.2)
suite.check("starts at the lowest buyout", Selling.price == 19000, Selling.price)
local top = Sell.listed.rows[1]
suite.check("the top row reads as a plain price, no bid mark", Text(top.coins[1]) == "" and Text(top.coins[2]) == "1s"
    and Text(top.cells.words) == "", Text(top.coins[2]) .. " | " .. Text(top.cells.words))
suite.check("your price lands after the buyout, a bid is not a price to beat",
    Sell.listed.data[3] and Sell.listed.data[3].yours and Text(Sell.listed.rows[3].before) == "1 sell before yours")
Click(top)
suite.check("a click on a bid-only listing does not make Price Each its bid", Selling.price ~= 100,
    "Price Each " .. tostring(Selling.price) .. ", box " .. Sell.price:GetCopper())

suite.done()
