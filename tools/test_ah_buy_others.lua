-- The Buy pane took every buy and every new bid as its own. With an item
-- left picked on Buy, a buy made elsewhere (Tradeskills' Buy Sets on Lists,
-- Snipe, the game's own window) or a bid placed on the Bids tab wiped the
-- number typed on Buy and sent a search for the pane's item, even with the
-- game's window in use.
--
-- Steps: pick Copper Bar on Buy, type 150. On the Bids tab, bid on an
-- auction. Expected: no search for Copper Bar. Got: one. A commodity is
-- bought elsewhere. Expected: Buy still says 150. Got: 20, and a search.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("buy_others")

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
-- A click on Confirm, once its half second is over.
local function Confirm(button)
    env.RunTimers(0.6)
    Click(button)
end
local function Wait() for _ = 1, 6 do env.RunTimers(0.5) end end
local function Label(button) return env.Plain(button.label._text) end

local function Run(withTS)
    local tag = withTS and "with Tradeskills: " or "without Tradeskills: "
    local ns = env.Load(nil, { before = function()
        fake.Install(env)
        _G.UnitGUID = function(unit) return unit == "player" and "Player-1-0001" or nil end
        if withTS then
            local ts = tsfake.New()
            ts.L.Format = function(key, ...) return string.format(key, ...) end
            _G.BlackthornesTS = ts
        end
    end })
    local Buy, Pane, Buying, Window, AH = ns.AuctionBuy, ns.AuctionBuyPane, ns.AuctionBuying, ns.AuctionWindow, ns.AuctionHouse
    local function Searches() return fake.Count("SendSearchQuery") end
    local function Row(name)
        for _, row in ipairs(Buy.results.rows) do
            if row:IsShown() and row.data and row.data.name == name then return row end
        end
    end

    fake.Open()
    Buy:Search()
    Wait()
    fake.browse = {
        { itemKey = Key(2840), totalQuantity = 3425, minPrice = 349 },
        { itemKey = Key(2852), totalQuantity = 2, minPrice = 19000 },
    }
    env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    env.RunTimers(0.1)
    Click(Row("Copper Bar"))
    Wait()
    fake.commodities[2840] = { { unitPrice = 349, quantity = 20, auctionID = 1 }, { unitPrice = 350, quantity = 200, auctionID = 2 } }
    env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
    env.RunTimers(0.1)
    env.Type(Pane.quantityBox, "150")
    suite.check(tag .. "150 typed on Buy", Buying.quantity == 150 and Buying.typed)

    -- 1. A bid on the Bids tab.
    fake.bids = { { auctionID = 31, itemKey = Key(2852), minBid = 16000, bidAmount = 15500, buyoutAmount = 20000, timeLeft = 1, bidder = "Player-1-0002" } }
    Window:SelectTab("bids")
    Wait()
    local before = Searches()
    env.Fire("BID_ADDED", 31)
    Wait()
    suite.check(tag .. "a bid on the Bids tab sends no search for Buy's item", Searches() == before,
        (Searches() - before) .. " searches")

    -- 2. A commodity bought somewhere else: nothing armed on Buy.
    before = Searches()
    env.Fire("COMMODITY_PURCHASE_SUCCEEDED")
    Wait()
    suite.check(tag .. "a buy made elsewhere sends no search", Searches() == before, (Searches() - before) .. " searches")
    local kept = Buying.kept.buy
    suite.check(tag .. "and keeps the number typed", kept.quantity == 150 and kept.typed, tostring(kept.quantity))
    Window:SelectTab("buy")
    Wait()
    suite.check(tag .. "back on Buy, the box still reads 150", Pane.quantityBox:GetText() == "150",
        tostring(Pane.quantityBox:GetText()))
    suite.check(tag .. "and it is the number Buy Now uses", Buying.quantity == 150 and Buying.typed)

    -- 3. Our own buy: the prices are asked again and the box starts over.
    Click(Pane.buyButton)
    env.Fire("COMMODITY_PRICE_UPDATED", 349, 52350)
    Confirm(Pane.buyButton)
    suite.check(tag .. "our Confirm buys", fake.Count("ConfirmCommoditiesPurchase") == 1 and Buying.armed == "buying")
    before = Searches()
    env.Fire("COMMODITY_PURCHASE_SUCCEEDED")
    Wait()
    suite.check(tag .. "our own buy asks the prices again", Searches() == before + 1, (Searches() - before) .. " searches")
    suite.check(tag .. "and the box starts over", Buying.quantity == 0 and not Buying.typed)
    env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
    env.RunTimers(0.1)
    env.Type(Pane.quantityBox, "150")

    -- 4. The game's window in use: buys and bids there are not ours.
    Click(Window.frame.gameAH)
    Wait()
    suite.check(tag .. "the game's window is in use", not AH:IsOurs())
    before = Searches()
    env.Fire("COMMODITY_PURCHASE_SUCCEEDED")
    env.Fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 1)
    env.Fire("BID_ADDED", 2)
    Wait()
    suite.check(tag .. "buys in the game's window send no search of ours", Searches() == before,
        (Searches() - before) .. " searches")
    suite.check(tag .. "and keep the number typed on Buy", Buying.quantity == 150 and Buying.typed)
    AH:UseGame(false)
    Wait()

    -- 5. An item: our bid and buyout on Buy ask its auctions again.
    fake.items[2852] = {
        { auctionID = 11, quantity = 1, minBid = 15000, buyoutAmount = 19000, timeLeft = 3 },
        { auctionID = 12, quantity = 1, minBid = 16000, buyoutAmount = 20000, timeLeft = 2 },
    }
    Click(Row("Copper Chain Pants"))
    Wait()
    env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
    env.RunTimers(0.1)
    Click(Pane.auctions.rows[1])
    Click(Pane.bidButton)
    Confirm(Pane.bidButton)
    suite.check(tag .. "our bid is placed", fake.Count("PlaceBid") == 1)
    before = Searches()
    env.Fire("BID_ADDED", 11)
    Wait()
    suite.check(tag .. "our own bid asks the auctions again", Searches() == before + 1, (Searches() - before) .. " searches")
    env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
    env.RunTimers(0.1)
    Click(Pane.auctions.rows[1])
    Click(Pane.buyoutButton)
    Confirm(Pane.buyoutButton)
    before = Searches()
    env.Fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 11)
    Wait()
    suite.check(tag .. "our own buyout asks the auctions again", Searches() == before + 1, (Searches() - before) .. " searches")
    env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
    env.RunTimers(0.1)

    -- 6. Someone else's buy of an auction Buy shows: the list is asked
    -- again; one Buy does not show is left alone.
    before = Searches()
    env.Fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 12)
    Wait()
    suite.check(tag .. "an auction Buy shows, bought elsewhere: asked again", Searches() == before + 1,
        (Searches() - before) .. " searches")
    env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
    env.RunTimers(0.1)
    before = Searches()
    env.Fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 99)
    env.Fire("BID_ADDED", 98)
    Wait()
    suite.check(tag .. "an auction Buy does not show: no search", Searches() == before,
        (Searches() - before) .. " searches")
    suite.check(tag .. "Buy's buttons are back", Label(Pane.bidButton) == "Bid")

    fake.Close()
    Wait()
end

Run(false)
Run(true)

suite.done()
