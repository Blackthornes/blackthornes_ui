-- Same as test_mixed_own_row, case 2: a cheaper mixed level and a dearer
-- level of others. The total shown is for the dearer level.
local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("mixed_own_row2")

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
fake.commodities[2840] = {
    { unitPrice = 100, quantity = 200, numOwnerItems = 5, containsOwnerItem = true, auctionID = 1, totalNumberOfOwners = 2 },
    { unitPrice = 150, quantity = 50, auctionID = 2 },
}
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
env.Type(Pane.quantityBox, "20")
env.RunTimers(0.1)
local total = Buying:Total(20)
suite.check("20 cost 20 x 1s = 20s (the game charges the cheapest others' units)", total == 2000,
    "our Total: " .. tostring(total) .. " (shown '" .. env.Plain(Pane.total._text) .. "')")
