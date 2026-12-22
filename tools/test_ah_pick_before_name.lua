-- A list's Search for a material whose item key info the game has not
-- loaded yet: the row comes with no name, so FillName leaves
-- row.commodity nil. autoPick opens it at once, AuctionBuying:Load takes
-- it as a non-commodity, and the game's answer
-- (COMMODITY_SEARCH_RESULTS_UPDATED) is ignored by OnCommodities. When the
-- name arrives the row turns commodity, but the prices were thrown away:
-- the pane stays empty and Buy Now stays dead.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("pick_before_name")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Lists, Window, Buy, Pane, Buying = ns.AuctionLists, ns.AuctionWindow, ns.AuctionBuy, ns.AuctionBuyPane, ns.AuctionBuying
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Row(id, n, p) return { itemKey = C_AuctionHouse.MakeItemKey(id), totalQuantity = n, minPrice = p } end

tsfake.unit = { [2589] = 120 }
tsfake.queueLines = { { itemID = 2589, want = 20, have = 0, need = 20, unit = 120, cost = 2400 } }

fake.Open()
env.RunTimers(16)
Window:SelectTab("lists")
env.Layout()
Click(Lists.items.rows[1].search)
env.RunTimers(2.5)
fake.unknownNames[2589] = true              -- the game has not loaded its key info yet
fake.browse = { Row(2589, 400, 118) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.3)
suite.check("Linen Cloth opens in the pane", Buying.item and Buying.item.itemID == 2589)
env.RunTimers(2.5)
suite.check("its prices are asked for", fake.Called("SendSearchQuery") and fake.Called("SendSearchQuery")[1] == 2589)
-- The game answers with the commodity's prices; a moment later the name.
fake.commodities[2589] = { { unitPrice = 118, quantity = 400, auctionID = 9 } }
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
fake.unknownNames[2589] = nil
env.Fire("ITEM_KEY_ITEM_INFO_RECEIVED", 2589)
env.RunTimers(0.5)
suite.check("the pane shows Linen Cloth's prices and Buy Now works",
    #Buying:Rows() == 1 and Pane.commodity:IsShown() and Pane.buyButton:IsEnabled(),
    "rows " .. #Buying:Rows() .. ", commodity view " .. tostring(Pane.commodity:IsShown())
    .. ", item view " .. tostring(Pane.item:IsShown()) .. ", Buy Now enabled " .. tostring(Pane.buyButton:IsEnabled())
    .. ", item.commodity " .. tostring(Buying.item and Buying.item.commodity))
