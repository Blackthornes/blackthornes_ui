-- A commodity's price that moves while the player is buying: a new price
-- from the game while the button reads Confirm shows as the new total, and
-- one that answers the Confirm click brings Confirm back with it. Nothing
-- is bought at a price the player has not seen.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_requote")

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
local function Total() return env.Plain(Pane.total._text) end

fake.Open()
Buy:Search()
Wait()
fake.browse = { { itemKey = Key(2840), totalQuantity = 220, minPrice = 349 } }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
Click(Buy.results.rows[1])
Wait()
fake.commodities[2840] = {
    { unitPrice = 349, quantity = 20, auctionID = 1 },
    { unitPrice = 350, quantity = 200, auctionID = 2 },
}
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)

-- The price moves while the button reads Confirm.
Click(Pane.buyButton)
env.Fire("COMMODITY_PRICE_UPDATED", 349, 6980)
suite.check("the first price shows on Confirm", Label(Pane.buyButton) == "Confirm" and Total() == "69s 80c", Total())
env.Fire("COMMODITY_PRICE_UPDATED", 500, 10000)
suite.check("a new price while Confirm shows is the new total", Total() == "1g 0s", Total())
suite.check("the button still reads Confirm", Label(Pane.buyButton) == "Confirm" and Pane.buyButton:IsEnabled())
suite.check("nothing bought yet", fake.Count("ConfirmCommoditiesPurchase") == 0)

-- The game answers the Confirm click with a new price, not a sale.
Confirm(Pane.buyButton)
suite.check("Confirm buys", fake.Count("ConfirmCommoditiesPurchase") == 1)
env.Fire("COMMODITY_PRICE_UPDATED", 600, 12000)
suite.check("a new price after Confirm brings Confirm back", Buying.armed == "confirm"
    and Label(Pane.buyButton) == "Confirm" and Pane.buyButton:IsEnabled(), Buying.armed)
suite.check("with the new total", Total() == "1g 20s", Total())
suite.check("and it was not bought again", fake.Count("ConfirmCommoditiesPurchase") == 1)
Confirm(Pane.buyButton)
suite.check("the next click buys at the price shown", fake.Count("ConfirmCommoditiesPurchase") == 2)
env.Fire("COMMODITY_PURCHASE_SUCCEEDED")
Wait()
suite.check("bought: back to Buy Now", Label(Pane.buyButton) == "Buy Now" and Buying.armed == nil)
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)

-- A new price keeps the quote alive as long as the game keeps it.
Click(Pane.buyButton)
env.Fire("COMMODITY_PRICE_UPDATED", 349, 6980)
env.RunTimers(20)
env.Fire("COMMODITY_PRICE_UPDATED", 350, 7000)
env.RunTimers(20)
suite.check("a fresh price is not dropped by the old one's clock", Buying.armed == "confirm", Buying.armed)
env.RunTimers(15)
suite.check("it runs out on its own clock", Buying.armed == nil, Buying.armed)

-- The game can't give a price: the button comes back.
Click(Pane.buyButton)
env.Fire("COMMODITY_PRICE_UNAVAILABLE")
suite.check("no price to give: back to Buy Now", Buying.armed == nil and Label(Pane.buyButton) == "Buy Now"
    and Pane.buyButton:IsEnabled(), Buying.armed)

-- A price with no buy under way is not ours.
env.Fire("COMMODITY_PRICE_UPDATED", 349, 6980)
suite.check("a price nobody asked for arms nothing", Buying.armed == nil)

suite.done()
