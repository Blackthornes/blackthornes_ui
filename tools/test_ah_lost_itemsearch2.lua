-- As test_itemsearch_lost, but nothing answers at all (no drop event).
local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("itemsearch_noanswer")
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
fake.browse = { { itemKey = Key(2852), totalQuantity = 2, minPrice = 19000 } }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
local row
for _, r in ipairs(Buy.results.rows) do if r:IsShown() and r.data and r.data.itemID == 2852 then row = r end end
fake.calls = {}
Click(row)
env.RunTimers(2.5)
suite.check("picking asks for the auctions", fake.Count("SendSearchQuery") == 1)
env.RunTimers(30)
suite.check("no answer: the auctions are asked again", fake.Count("SendSearchQuery") == 2,
    "sent " .. fake.Count("SendSearchQuery") .. "; state " .. tostring(Buying.state) .. ", rows " .. #Buying:Rows())
