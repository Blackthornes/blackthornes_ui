-- The Quantity box on Buy keeps the keyboard after a number is typed (the
-- game leaves it there until Enter or Escape). While it has the keyboard,
-- the pane never writes the box again, so after another item is picked, or
-- after a buy, the box still reads the old number while Buy Now buys a
-- different one.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("p1_qtybox")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Buy, Pane, Buying = ns.AuctionBuy, ns.AuctionBuyPane, ns.AuctionBuying

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Wait() env.RunTimers(2.5) end
local function ResultRow(name)
    for _, row in ipairs(Buy.results.rows) do
        if row:IsShown() and row.data and row.data.name == name then return row end
    end
end

fake.Open()
Buy:Search()
Wait()
fake.browse = {
    { itemKey = Key(2840), totalQuantity = 3425, minPrice = 349 },
    { itemKey = Key(2770), totalQuantity = 900, minPrice = 120 },
}
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)

fake.commodities[2840] = {
    { unitPrice = 349, quantity = 20, auctionID = 1 },
    { unitPrice = 350, quantity = 200, auctionID = 2 },
}
fake.commodities[2770] = {
    { unitPrice = 120, quantity = 400, auctionID = 5 },
    { unitPrice = 125, quantity = 500, auctionID = 6 },
}

--------------------------------------------------------------------------------
-- 1. Another item is picked while the box still has the keyboard
--------------------------------------------------------------------------------

Click(ResultRow("Copper Bar"))
Wait()
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
local box = Pane.quantityBox
-- The player clicks in the box and types 5. No Enter: the box keeps the
-- keyboard, as the game leaves it.
box:SetFocus()
env.Type(box, "5")
suite.check("typed 5 for Copper Bar", Buying.quantity == 5 and box:GetText() == "5")

Click(ResultRow("Copper Ore"))
Wait()
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
env.RunTimers(0.1)
suite.check("Copper Ore shows in the pane", env.Plain(Pane.name._text) == "Copper Ore")
fake.calls = {}
Click(Pane.buyButton)
local start = fake.Called("StartCommoditiesPurchase")
suite.check("Buy Now asks the game for a price", start ~= nil and start[1] == 2770)
print("   box reads " .. tostring(box:GetText()) .. ", Buy Now asked for " .. tostring(start[2]))
local firstBad = tonumber(box:GetText()) ~= start[2]
Buying:Cancel()

--------------------------------------------------------------------------------
-- 2. After a buy, with the box still holding the keyboard
--------------------------------------------------------------------------------

env.Type(box, "5")
Click(Pane.buyButton)
env.Fire("COMMODITY_PRICE_UPDATED", 120, 600)
env.RunTimers(0.6)     -- Confirm's half second
Click(Pane.buyButton)
suite.check("bought 5", fake.Called("ConfirmCommoditiesPurchase")[2] == 5)
env.Fire("COMMODITY_PURCHASE_SUCCEEDED")
Wait()
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
env.RunTimers(0.1)
fake.calls = {}
Click(Pane.buyButton)
local again = fake.Called("StartCommoditiesPurchase")
print("   after the buy: box reads " .. tostring(box:GetText()) .. ", Buy Now asked for " .. tostring(again and again[2]))
suite.check("after a buy, Buy Now asks for the number the box shows",
    again ~= nil and tonumber(box:GetText()) == again[2],
    "box " .. tostring(box:GetText()) .. " vs asked " .. tostring(again and again[2]))
suite.check("another item picked: Buy Now asks for the number the box shows", not firstBad)

suite.done()
