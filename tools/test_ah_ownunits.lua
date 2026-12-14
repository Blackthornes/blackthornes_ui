-- A commodity price level holds the player's own units AND other sellers'
-- units (the game groups commodity listings by unit price: quantity counts
-- every seller, numOwnerItems the player's share). Tradeskills' own buy box
-- (BuyQuantity.CostUp / UnitsUpTo / LiveListings) counts quantity minus
-- numOwnerItems as buyable. Our Buy pane drops the whole level.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("mixed_own_row")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = { Prices = { WatchScans = function() return true end } }
    _G.BlackthornesTS_API = { version = 1, GetPrice = function() return nil end }
end })
local Buy, Pane, Buying = ns.AuctionBuy, ns.AuctionBuyPane, ns.AuctionBuying
local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end

fake.Open()
Buy:Search()
env.RunTimers(2.5)
fake.browse = { { itemKey = Key(2840), totalQuantity = 250, minPrice = 100 } }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
local row
for _, r in ipairs(Buy.results.rows) do if r:IsShown() and r.data and r.data.itemID == 2840 then row = r end end
Click(row)
env.RunTimers(2.5)

-- Case 1: the only price level holds 5 of the player's and 195 of others'.
fake.commodities[2840] = {
    { unitPrice = 100, quantity = 200, numOwnerItems = 5, containsOwnerItem = true, auctionID = 1, totalNumberOfOwners = 2 },
}
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
suite.check("Buy Now is usable for the 195 others listed", Pane.buyButton:IsEnabled(),
    "quantity box '" .. tostring(Pane.quantityBox:GetText()) .. "', button disabled")
suite.check("195 can be bought at 1s", Buying:Buyable() == 195, Buying:Buyable())
