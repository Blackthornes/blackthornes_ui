-- The wheel on Sell posts "with the form's amount" (the owner, 2026-12-11).
-- After the first turn's auction goes up, the amount is "all that's left",
-- so the second turn lists the rest in one go.
--
-- Steps (Tradeskills, Mouse Wheel on): 20 Copper Bar, pick it, Quantity 5,
-- price 3s 93c. Turn the wheel: 5 go up. Turn again a moment later.
-- Expected: 5 again. Got: 15.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("sell_wheel_amount")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Sell, Selling, Window, Wheel = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow, ns.AuctionWheel
tsfake.config.mouseWheelListing = true

fake.Bag(0, 1, 2840, 20)
fake.Open()
Window:SelectTab("sell")
env.RunTimers(2.5)
suite.check("the wheel lists on Sell", Wheel:Job() == "list", Wheel:Job())

Selling:Pick(ns.SellBags:ByItem(2840))
env.Type(Sell.quantityBox, "5")
Selling:SetPrice(393, true)
fake.calls = {}
env.time = env.time + 1
suite.check("a turn is ours", Wheel:PostTurn() == true)
local post = fake.Called("PostCommodity")
suite.check("first turn lists 5", post and post[3] == 5, post and post[3])

fake.bags[0][1].count = 15
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 1)
env.RunTimers(0.5)
env.time = env.time + 1
fake.calls = {}
Wheel:PostTurn()
post = fake.Called("PostCommodity")
suite.check("second turn lists 5 again, with the form's amount", post and post[3] == 5, post and post[3])

suite.done()
