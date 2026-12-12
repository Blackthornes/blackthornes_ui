-- Buy: the auction house closed and opened again starts with an empty right
-- side. The last visit's item, its prices and a Buy Now that does nothing
-- are gone.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_reopen")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Buy, Pane, Buying, Window = ns.AuctionBuy, ns.AuctionBuyPane, ns.AuctionBuying, ns.AuctionWindow

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Wait() env.RunTimers(2.5) end

local function PickCopper()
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
end

fake.Open()
PickCopper()
suite.check("an item is picked with its prices", Pane.holder:IsShown() and #Pane.prices.data == 2
    and Pane.buyButton:IsEnabled())

fake.Close()
env.RunTimers(1)
suite.check("closed: our window is gone", not Window.frame:IsShown())
fake.Open()
env.RunTimers(1)
suite.check("opened again on Buy", Window.frame:IsShown() and Window.current == "buy")
suite.check("the right side is empty", not Pane.holder:IsShown() and not Pane.name:IsShown()
    and not Pane.commodity:IsShown() and not Pane.item:IsShown())
suite.check("no row is marked as picked", Buy.picked == nil)

-- Picking again works as before.
PickCopper()
suite.check("a new pick shows", Pane.holder:IsShown() and env.Plain(Pane.name._text) == "Copper Bar"
    and #Pane.prices.data == 2)

-- Closed from another tab, opened again, then back to Buy.
Window:SelectTab("sell")
fake.Close()
env.RunTimers(1)
fake.Open()
env.RunTimers(1)
Window:SelectTab("buy")
suite.check("back on Buy after a visit that ended on Sell: empty", not Pane.holder:IsShown())

suite.done()
