-- A commodity picked on Buy starts at a quantity of 1, as the game's own
-- buy window does, never at the whole first price row. A player who picked
-- an item and pressed Buy Now and Confirm without looking bought every one
-- on the first row. After a buy it is 1 again, as in the game's window.
-- A price row clicked, Max or a number typed still set it.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_buy_starts_one")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.UnitGUID = function(unit) return unit == "player" and "Player-1-0001" or nil end
end })
local Buy, Pane, Buying = ns.AuctionBuy, ns.AuctionBuyPane, ns.AuctionBuying

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
-- A click on Confirm, once its half second is over.
local function Confirm(button)
    env.RunTimers(0.6)
    Click(button)
end
local function Wait() env.RunTimers(2.5) end
local function Label(button) return env.Plain(button.label._text) end

fake.Open()
Buy:Search()
Wait()
fake.browse = {
    { itemKey = Key(2840), totalQuantity = 220, minPrice = 349 },
    { itemKey = Key(2770), totalQuantity = 40, minPrice = 100 },
}
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
local function ResultRow(id)
    for _, row in ipairs(Buy.results.rows) do
        if row:IsShown() and row.data and row.data.itemID == id then return row end
    end
end

-- The player picks a commodity whose cheapest row holds 20.
Click(ResultRow(2840))
Wait()
fake.commodities[2840] = {
    { unitPrice = 349, quantity = 20, auctionID = 1 },
    { unitPrice = 350, quantity = 200, auctionID = 2 },
}
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
suite.check("a commodity starts at 1", Buying.quantity == 1, Buying.quantity)
suite.check("the box shows 1", Pane.quantityBox:GetText() == "1", Pane.quantityBox:GetText())
suite.check("the total is for one", env.Plain(Pane.total._text) == "3s 49c", env.Plain(Pane.total._text))
suite.check("the first row reads 1 of 20", env.Plain(Pane.prices.rows[1].cells.count._text) == "1 of 20",
    env.Plain(Pane.prices.rows[1].cells.count._text))
suite.check("Buy Now is ready", Pane.buyButton:IsEnabled() and Label(Pane.buyButton) == "Buy Now")

-- Buy Now and Confirm without looking buy one, not the row.
Click(Pane.buyButton)
local start = fake.Called("StartCommoditiesPurchase")
suite.check("Buy Now asks the price of one", start and start[1] == 2840 and start[2] == 1,
    start and tostring(start[2]))
env.Fire("COMMODITY_PRICE_UPDATED", 349, 349)
Confirm(Pane.buyButton)
local confirm = fake.Called("ConfirmCommoditiesPurchase")
suite.check("Confirm buys one", confirm and confirm[2] == 1, confirm and tostring(confirm[2]))

-- After a buy the box is 1 again, as the game's window puts it.
fake.commodities[2840] = {
    { unitPrice = 349, quantity = 19, auctionID = 1 },
    { unitPrice = 350, quantity = 200, auctionID = 2 },
}
env.Fire("COMMODITY_PURCHASE_SUCCEEDED")
Wait()
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
suite.check("after a buy it is 1 again", Buying.quantity == 1 and Pane.quantityBox:GetText() == "1",
    Buying.quantity)

-- The player's own ways to set it still work.
Click(Pane.prices.rows[2])
suite.check("a price row still takes everything up to it", Buying.quantity == 219, Buying.quantity)
env.Type(Pane.quantityBox, "7")
suite.check("a typed number still sets it", Buying.quantity == 7, Buying.quantity)
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
suite.check("and new prices leave it be", Buying.quantity == 7, Buying.quantity)

-- Another item starts at 1 again.
Click(ResultRow(2770))
Wait()
fake.commodities[2770] = { { unitPrice = 100, quantity = 40, auctionID = 5 } }
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
env.RunTimers(0.1)
suite.check("another item starts at 1", Buying.quantity == 1, Buying.quantity)

-- Nothing to buy (all the player's own): the box stays empty, as before.
Click(ResultRow(2840))
Wait()
fake.commodities[2840] = {
    { unitPrice = 349, quantity = 20, auctionID = 1, numOwnerItems = 20, containsOwnerItem = true },
}
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
suite.check("only your own: nothing to start at", Buying.quantity == 0 and Pane.quantityBox:GetText() == "",
    Buying.quantity)
suite.check("only your own: Buy Now waits", not Pane.buyButton:IsEnabled())

suite.done()
