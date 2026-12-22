-- A Tradeskills list's Search All while ours covers the game's window.
-- Tradeskills names a list's search after its SearchMany returns, and
-- SearchMany sends at once when the channel is free: the search is out
-- before it is named. It must still be taken as ours and shown on Buy.
-- And a Confirm the game never answers gives Buy Now back.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_listsend")

local ts
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    ts = tsfake.New()
    -- As Tradeskills with the channel free: the search goes out inside
    -- the call (ShoppingLists:SearchMany, AHQueue:Request).
    function ts.ShoppingLists:SearchMany(itemIDs)
        local keys = {}
        for _, id in ipairs(itemIDs) do keys[#keys + 1] = C_AuctionHouse.MakeItemKey(id) end
        C_AuctionHouse.SearchForItemKeys(keys, {})
        return true
    end
    _G.BlackthornesTS = ts
end })
local Search, Window, Buying, Pane = ns.AuctionSearch, ns.AuctionWindow, ns.AuctionBuying, ns.AuctionBuyPane

local function Row(id) return { itemKey = C_AuctionHouse.MakeItemKey(id), totalQuantity = 30, minPrice = 340 } end

fake.Open()
env.RunTimers(2)
Window:SelectTab("bids")

-- 1. Search All, the channel free.
fake.calls = {}
ts.ShoppingLists:SearchMany({ 2770, 2589 }, { [2770] = 12, [2589] = 3 }, 1)
suite.check("the list's search went out once", fake.Count("SearchForItemKeys") == 1)
suite.check("it is taken as ours", Search:IsOurs() and Search.adopted ~= nil)
suite.check("Buy comes up", Window.current == "buy", Window.current)
fake.browse = { Row(2770), Row(2589) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.2)
suite.check("both items show on Buy", #Search:Results() == 2, #Search:Results())
suite.check("nothing more was sent", fake.Count("SearchForItemKeys") == 1)

-- 2. Someone else's search that just went out is not taken by a claim for
-- other items.
env.RunTimers(5)
C_AuctionHouse.SearchForItemKeys({ C_AuctionHouse.MakeItemKey(2852) }, {})
ns.AuctionSearch.TakeClaim({ items = { 2770 } })
suite.check("a claim for other items takes nothing", not Search:IsOurs())

-- 3. Confirm, and the game says nothing.
local Buy = ns.AuctionBuy
Buy:Pick({ itemID = 2589, itemKey = C_AuctionHouse.MakeItemKey(2589), commodity = true, name = "Linen Cloth" })
for _ = 1, 10 do env.RunTimers(0.5) end
fake.commodities[2589] = { { unitPrice = 20, quantity = 80, auctionID = 1 } }
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
Buying:SetQuantity(5)
Buying:BuyNow()
env.Fire("COMMODITY_PRICE_UPDATED", 20, 100)
suite.check("Confirm is up", Buying.armed == "confirm")
env.RunTimers(0.6)     -- Confirm's half second
Buying:BuyNow()
suite.check("the buy went to the game", Buying.armed == "buying")
for _ = 1, 30 do env.RunTimers(0.5) end
suite.check("no answer: Buy Now comes back", Buying.armed == nil, tostring(Buying.armed))

suite.done()
