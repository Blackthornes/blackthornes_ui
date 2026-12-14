-- Any auction going up re-picks the item in our Sell form and puts its
-- Quantity back to "all", even when the auction was not posted from our
-- form. AUCTION_HOUSE_AUCTION_CREATED fires for every listing (Tradeskills'
-- own Posting.lua says so): its List on a Ready to Sell row, List Next, Post
-- Crafted.
--
-- Steps (with Tradeskills): click the Copper Bar row on Ready to Sell, type
-- Quantity 5 (Tradeskills keeps 5 for it too). Click List on the Linen
-- Cloth row; Linen goes up. Expected: the form still says 5 Copper Bar.
-- Got: 25, and a Post click lists all 25 while the row beside it says 5.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("sell_created_other")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Sell, Selling, Window, Ready = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow, ns.AuctionReady
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end

fake.Bag(0, 1, 2840, 25)
fake.Bag(0, 2, 2589, 10)
tsfake.SetLines({
    { itemID = 2840, label = "Copper Bar", count = 25, postQuantity = 25, unitPrice = 380, postTotal = 9500 },
    { itemID = 2589, label = "Linen Cloth", count = 10, postQuantity = 10, unitPrice = 120, postTotal = 1200 },
})

fake.Open()
Window:SelectTab("sell")
env.RunTimers(2.5)
suite.check("Ready to Sell shows", Ready.shown and #Ready.list.data == 2)
Click(Ready.list.rows[1])
env.RunTimers(2.5)
suite.check("Copper Bar picked at Tradeskills' price", Selling.item and Selling.item.itemID == 2840 and Selling.price == 380)
env.Type(Sell.quantityBox, "5")
env.RunTimers(1)
suite.check("Tradeskills keeps 5 for it too", tsfake.Called("SetChosenQuantity") ~= nil)

-- List on the Linen Cloth row: Tradeskills lists it; the game says an auction went up.
tsfake.Clear()
fake.calls = {}
Click(Ready.list.rows[2].list)
suite.check("List on the Linen row asks Tradeskills", tsfake.Count("ListRow") == 1)
fake.bags[0][2] = nil
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 77)
env.RunTimers(0.5)

suite.check("Copper Bar is still picked", Selling.item and Selling.item.itemID == 2840)
suite.check("the form still says 5 Copper Bar after Linen went up",
    Selling.quantity == 5 and Sell.quantityBox:GetText() == "5",
    "quantity " .. tostring(Selling.quantity) .. ", box " .. tostring(Sell.quantityBox:GetText())
    .. ", searches sent for Copper Bar: " .. fake.Count("SendSearchQuery"))

suite.done()
