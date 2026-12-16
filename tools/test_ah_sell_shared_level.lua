-- A commodity price level can hold the player's own units and a rival's
-- (the game groups commodity listings by unit price: quantity counts every
-- seller, numOwnerItems the player's share). The Sell form took any level
-- with one unit of the player's as "yours", skipped it, and started Price
-- Each at the next level up, above the rival.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_sell_shared_level")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Sell, Selling, Window = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Text(fs) return env.Plain(fs._text) end

fake.Bag(0, 1, 2840, 20)
fake.Open()
env.RunTimers(1)
Window:SelectTab("sell")
Click(Sell.bags.rows[1])
env.RunTimers(1)
suite.check("picking asks for the listings", fake.Count("SendSearchQuery") == 1)

-- 340c: 10 of the player's and 40 of a rival's. 360c: a rival's only.
fake.commodities[2840] = {
    { unitPrice = 340, quantity = 50, numOwnerItems = 10, containsOwnerItem = true, auctionID = 1, totalNumberOfOwners = 2 },
    { unitPrice = 360, quantity = 30, numOwnerItems = 0, containsOwnerItem = false, auctionID = 2, totalNumberOfOwners = 1 },
}
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
suite.check("Price Each starts at the rival's lowest, the shared level", Selling.price == 340,
    "Price Each " .. tostring(Selling.price))
local first = Sell.listed.rows[1]
suite.check("the shared level still shows the player's part as Yours", Text(first.cells.words) == "Yours",
    "first row reads " .. tostring(Text(first.cells.words)))
suite.check("only the rival's part sells before yours", Text(Sell.listed.rows[2].before) == "40 sell before yours",
    Text(Sell.listed.rows[2].before))

-- A level that is all the player's is still skipped.
fake.commodities[2840] = {
    { unitPrice = 330, quantity = 10, numOwnerItems = 10, containsOwnerItem = true, auctionID = 3, totalNumberOfOwners = 1 },
    { unitPrice = 360, quantity = 30, numOwnerItems = 0, containsOwnerItem = false, auctionID = 2, totalNumberOfOwners = 1 },
}
Selling:Pick(nil)
Click(Sell.bags.rows[1])
env.RunTimers(1)
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
suite.check("a level all the player's is skipped", Selling.price == 360, "Price Each " .. tostring(Selling.price))

suite.done()
