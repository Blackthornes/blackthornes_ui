-- A Quantity the player typed jumps to "all that's left" after each post,
-- so the next Post click (or wheel turn) lists the whole rest.
--
-- Steps: 20 Copper Bar in bags. Pick it, type Quantity 5, price 3s 50c,
-- click Post. The auction goes up (15 left). Click Post again.
-- Expected: 5 again (as the form shows the player's 5, and as Tradeskills'
-- own drawer keeps a chosen quantity for the visit). Got: 15.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("sell_quantity_kept")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
end })
local Sell, Selling, Window = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end

fake.Bag(0, 1, 2840, 20)
fake.Open()
Window:SelectTab("sell")
Click(Sell.bags.rows[1])
env.RunTimers(1)
fake.commodities[2840] = { { unitPrice = 360, quantity = 40, auctionID = 1 } }
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)

env.Type(Sell.quantityBox, "5")
env.Type(Sell.price.boxes[2], "3")
env.Type(Sell.price.boxes[3], "50")
suite.check("form: 5 at 3s 50c", Selling.quantity == 5 and Selling.price == 350, tostring(Selling.quantity) .. " " .. tostring(Selling.price))

Click(Sell.postButton)
local post = fake.Called("PostCommodity")
suite.check("first Post lists 5", post and post[3] == 5, post and post[3])

-- The game takes 5 from the bags and says the auction went up.
fake.bags[0][1].count = 15
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 101)
env.RunTimers(0.5)
fake.commodities[2840] = { { unitPrice = 350, quantity = 5, auctionID = 101, numOwnerItems = 5, containsOwnerItem = true },
    { unitPrice = 360, quantity = 40, auctionID = 1 } }
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)

suite.check("price typed is kept after the post", Selling.price == 350, Selling.price)
suite.check("the Quantity box still says 5 after the post", Sell.quantityBox:GetText() == "5", Sell.quantityBox:GetText())

fake.calls = {}
env.RunTimers(4)
Click(Sell.postButton)
post = fake.Called("PostCommodity")
suite.check("second Post lists 5 again, not the rest", post and post[3] == 5, post and post[3])

suite.done()
