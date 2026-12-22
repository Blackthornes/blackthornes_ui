-- A double-click went straight through Confirm: the first click armed it and
-- the second, a moment later, spent the gold. Buy Now on a piece of gear and
-- on Bids, Bid, Cancel on Auctions, Delete on Lists, and Buy Now on a
-- commodity when the game's price came between the two clicks.
--
-- A click on Confirm within half a second of the click before it is part of
-- a double-click. It buys nothing and starts the wait again, and Confirm is
-- grey until the wait is over.
--
-- Also: a bid of the buyout or more armed Confirm on the other button. The
-- one clicked still read Bid, and a click on it bought the item out.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_confirm_twice")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.UnitGUID = function(unit) return unit == "player" and "Player-1-0001" or nil end
    _G.BlackthornesTS = tsfake.New()
end })
local Own, OwnUI, Window = ns.AuctionOwn, ns.AuctionOwnTabs, ns.AuctionWindow
local Buying, Pane, Lists = ns.AuctionBuying, ns.AuctionBuyPane, ns.AuctionLists

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Label(button) return env.Plain(button.label._text) end
-- The game sends no click to a button that is off.
local function Click(button)
    if button:IsEnabled() == false then return end
    button:GetScript("OnClick")(button, "LeftButton")
end
local function Grey(button) return button.waiting == true end

--- Clicks `button` twice at once, then twice more a quarter second apart
--- (a run of clicks), then once after a pause. `count` says how often the
--- thing was done.
local function Twice(tag, button, plain, count)
    local before = count()
    Click(button)
    suite.check(tag .. ": the first click reads Confirm", Label(button) == "Confirm")
    Click(button)
    suite.check(tag .. ": a double-click does nothing", count() == before and Label(button) == "Confirm")
    suite.check(tag .. ": Confirm is grey", Grey(button))
    env.RunTimers(0.3)
    Click(button)
    env.RunTimers(0.3)
    Click(button)
    suite.check(tag .. ": nor does a run of clicks", count() == before and Label(button) == "Confirm")
    suite.check(tag .. ": still grey", Grey(button))
    env.RunTimers(0.6)
    suite.check(tag .. ": then Confirm lights up", Label(button) == "Confirm" and not Grey(button)
        and button:IsEnabled())
    Click(button)
    suite.check(tag .. ": a click on it does it once", count() == before + 1)
    suite.check(tag .. ": and it is let go", Label(button) == plain and not Grey(button), Label(button))
end

local function Placed() return fake.Count("PlaceBid") end

--------------------------------------------------------------------------------
-- Buy: a piece of gear
--------------------------------------------------------------------------------

tsfake.lists = {
    { name = "Tailoring", id = 1, items = { { id = 2589, want = 20 } } },
    { name = "Raid Night", id = 2, items = { { id = 2592, want = 5 } } },
}
fake.Open()
local listings = { { auctionID = 77, itemKey = Key(2852), quantity = 1, minBid = 10000, buyoutAmount = 250000, timeLeft = 2 } }
local function ShowGear()
    Buying:Load({ itemKey = Key(2852), itemID = 2852, commodity = false, name = "Copper Chain Pants" })
    env.RunTimers(2.5)
    C_AuctionHouse.GetNumItemSearchResults = function() return #listings end
    C_AuctionHouse.GetItemSearchResultInfo = function(_, i) return listings[i] end
    env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
    env.RunTimers(0.2)
    Buying:Pick(77)
    Pane:FillBid()
end
ShowGear()
Twice("Buy, Buy Now", Pane.buyoutButton, "Buy Now", Placed)
suite.check("for the buyout", fake.Called("PlaceBid")[2] == 250000)
ShowGear()
Twice("Buy, Bid", Pane.bidButton, "Bid", Placed)
suite.check("for the bid", fake.Called("PlaceBid")[2] == 10000)

-- From one button to the other: the other's own first click.
ShowGear()
Click(Pane.bidButton)
env.RunTimers(1)
Click(Pane.buyoutButton)
suite.check("Bid, then Buy Now: Confirm moves over, grey", Label(Pane.bidButton) == "Bid" and not Grey(Pane.bidButton)
    and Label(Pane.buyoutButton) == "Confirm" and Grey(Pane.buyoutButton))
Buying:Cancel()

-- A bid of the buyout or more.
local function Over(tag, bid, buyout, money, fill)
    local before = Placed()
    money:SetCopper(300000)
    if fill then fill() end
    Click(bid)
    suite.check(tag .. ": a bid over the buyout: Bid reads Confirm", Label(bid) == "Confirm" and Label(buyout) == "Buy Now",
        Label(bid) .. " / " .. Label(buyout))
    env.RunTimers(1)
    Click(bid)
    suite.check(tag .. ": and it pays the buyout, no more", Placed() == before + 1
        and fake.Called("PlaceBid")[2] == 250000)
    suite.check(tag .. ": and it is let go", Label(bid) == "Bid" and Label(buyout) == "Buy Now")
end
ShowGear()
Over("Buy", Pane.bidButton, Pane.buyoutButton, Pane.bidMoney, function() Pane:DrawItem() end)

--------------------------------------------------------------------------------
-- Buy: a commodity, the game's price between the two clicks
--------------------------------------------------------------------------------

local function Bought() return fake.Count("ConfirmCommoditiesPurchase") end
fake.commodities = fake.commodities or {}
fake.commodities[2840] = { { quantity = 40, unitPrice = 349 } }
Buying:Load({ itemKey = Key(2840), itemID = 2840, commodity = true, name = "Copper Bar" })
env.RunTimers(2.5)
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.2)
Buying:SetQuantity(20)
Pane:DrawCommodity()
local buys = Bought()
Click(Pane.buyButton)
env.RunTimers(0.1)
env.Fire("COMMODITY_PRICE_UPDATED", 349, 6980)
suite.check("a commodity: Confirm, grey", Label(Pane.buyButton) == "Confirm" and Grey(Pane.buyButton))
env.RunTimers(0.1)
Click(Pane.buyButton)
suite.check("a double-click buys nothing", Bought() == buys and Buying.armed == "confirm")
env.RunTimers(0.6)
suite.check("then Confirm lights up", Label(Pane.buyButton) == "Confirm" and not Grey(Pane.buyButton))
Click(Pane.buyButton)
suite.check("and a click buys it", Bought() == buys + 1)
-- The game's price took its time: Confirm is ready at once.
Buying:OnBought()
env.RunTimers(2.5)
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.2)
Buying:SetQuantity(20)
Pane:DrawCommodity()
Click(Pane.buyButton)
env.RunTimers(1)
env.Fire("COMMODITY_PRICE_UPDATED", 349, 6980)
suite.check("a price that took a second: ready at once", Label(Pane.buyButton) == "Confirm" and not Grey(Pane.buyButton))
Click(Pane.buyButton)
suite.check("one click buys it", Bought() == buys + 2)

-- Clicks while the price is on its way count too: the button is grey, and
-- still hears them.
local function Ask()
    Buying:OnBought()
    env.RunTimers(2.5)
    env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
    env.RunTimers(0.2)
    Buying:SetQuantity(20)
    Pane:DrawCommodity()
    Click(Pane.buyButton)
end
Ask()
for _ = 1, 3 do
    env.RunTimers(0.2)
    Click(Pane.buyButton)
end
suite.check("the price on its way: grey", Label(Pane.buyButton) == "Buy Now" and Grey(Pane.buyButton))
env.Fire("COMMODITY_PRICE_UPDATED", 349, 6980)
env.RunTimers(0.1)
Click(Pane.buyButton)
suite.check("a run of clicks that ends on Confirm buys nothing", Bought() == buys + 2 and Buying.armed == "confirm")

-- A slow first price that is not the total on the screen waits as well.
Buying:Cancel()
Ask()
env.RunTimers(1)
env.Fire("COMMODITY_PRICE_UPDATED", 5000, 100000)
suite.check("a slow price, and not the total shown: grey", Label(Pane.buyButton) == "Confirm" and Grey(Pane.buyButton))
Buying:Cancel()
Ask()
env.Fire("COMMODITY_PRICE_UPDATED", 349, 6980)

-- The game can answer Confirm with a new price in place of a sale. The
-- second click of a double-click is not a yes to that one.
env.RunTimers(0.6)
Click(Pane.buyButton)
suite.check("Confirm goes to the game", Bought() == buys + 3)
env.RunTimers(0.1)
env.Fire("COMMODITY_PRICE_UPDATED", 900, 18000)
suite.check("a new price: Confirm, grey", Label(Pane.buyButton) == "Confirm" and Grey(Pane.buyButton))
env.RunTimers(0.1)
Click(Pane.buyButton)
suite.check("the second click doesn't buy at it", Bought() == buys + 3 and Buying.armed == "confirm")
env.RunTimers(0.6)
suite.check("then it lights up", not Grey(Pane.buyButton))

-- The price moves under a Confirm that is lit: a click on its way was for
-- the old total. The same total again changes nothing.
env.Fire("COMMODITY_PRICE_UPDATED", 900, 18000)
suite.check("the same price again: still lit", not Grey(Pane.buyButton))
env.Fire("COMMODITY_PRICE_UPDATED", 950, 19000)
suite.check("a new total waits half a second", Grey(Pane.buyButton))
Click(Pane.buyButton)
suite.check("a click right then buys nothing", Bought() == buys + 3)
Buying:Cancel()

--------------------------------------------------------------------------------
-- Bids and Auctions
--------------------------------------------------------------------------------

fake.bids = { { auctionID = 31, itemKey = Key(2852), quantity = 1, timeLeft = 2, bidAmount = 9000, minBid = 9500,
    buyoutAmount = 250000 } }
fake.owned = { { auctionID = 21, itemKey = Key(2840), status = 0, quantity = 20, timeLeft = 2, buyoutAmount = 350 } }
Window:SelectTab("bids")
env.RunTimers(2.5)
env.Fire("BIDS_UPDATED")
env.RunTimers(0.2)
local bids = OwnUI.tabs.bids
Click(bids.list.rows[1])
Twice("Bids, Buy Now", Pane.buyoutButton, "Buy Now", Placed)
suite.check("Bids: for the buyout", fake.Called("PlaceBid")[2] == 250000)
Twice("Bids, Bid", Pane.bidButton, "Bid", Placed)
suite.check("Bids: for the bid", fake.Called("PlaceBid")[2] == 9500)
Over("Bids", Pane.bidButton, Pane.buyoutButton, Pane.bidMoney, function() OwnUI:Draw("bids") end)

Window:SelectTab("auctions")
env.RunTimers(2.5)
env.Fire("OWNED_AUCTIONS_UPDATED")
env.RunTimers(0.2)
local auctions = OwnUI.tabs.auctions
Click(auctions.list.rows[1])
Twice("Auctions, Cancel", auctions.cancel, "Cancel", function() return fake.Count("CancelAuction") end)

-- Leaving the tab in the middle of the wait lets go, and the wait's end
-- brings nothing back.
Click(auctions.cancel)
Window:SelectTab("bids")
env.RunTimers(1)
Window:SelectTab("auctions")
suite.check("leaving the tab lets go", Own.armed == nil and Label(auctions.cancel) == "Cancel" and not Grey(auctions.cancel))

--------------------------------------------------------------------------------
-- Lists
--------------------------------------------------------------------------------

Window:SelectTab("lists")
env.Layout()
local function Listed() return #tsfake.lists end
Click(Lists.picker.rows[2])
suite.check("Tailoring is open", env.Plain(Lists.title._text) == "Tailoring")
Twice("Lists, Delete", Lists.tools.delete, "Delete", function() return 2 - Listed() end)

--------------------------------------------------------------------------------
-- Lists: Buy Sets, the game's price between the two clicks
--------------------------------------------------------------------------------

local ts = _G.BlackthornesTS
tsfake.lists = { { name = "Tailoring", id = 1, items = { { id = 2589, want = 20 } } } }
Lists:Draw()
Click(Lists.picker.rows[2])
env.Type(Lists.spendBox.gold, "5")
Click(Lists.buySets)
local run = ts.ListSets.run
run.phase, run.sets, run.total = "ready", 1, 500
run.rows = { { itemID = 2589, buy = 20, cost = 500, state = "todo" } }
local function Set(state)
    run.rows[1].state = state
    ts.ShoppingListsView:Refresh(true)
    env.RunTimers(0.2)
end
local function Pressed() return tsfake.Count("PressSet") end
Set("todo")
local press = Lists.sets.rows[1].press
suite.check("Buy Sets: Buy", press:IsVisible() and Label(press) == "Buy" and not Grey(press))
Click(press)
suite.check("one click asks the price", Pressed() == 1)
Set("asking")
for _ = 1, 2 do
    env.RunTimers(0.2)
    Click(press)
end
suite.check("clicks while it is on its way ask nothing more", Pressed() == 1 and Grey(press))
Set("quoted")
suite.check("the price is here: Confirm, grey", Label(press) == "Confirm" and Grey(press))
Click(press)
suite.check("a double-click buys nothing", Pressed() == 1)
env.RunTimers(0.6)
suite.check("then Confirm lights up", Label(press) == "Confirm" and not Grey(press))
Click(press)
suite.check("and a click buys it", Pressed() == 2)

--------------------------------------------------------------------------------
-- Every Confirm waits: one that never says so is a new one without the wait
--------------------------------------------------------------------------------

for _, path in ipairs(env.TocFiles()) do
    local handle = io.open(lfs_cwd .. "/" .. path, "r")
    local text = handle and handle:read("*a") or ""
    if handle then handle:close() end
    local lines = {}
    for line in (text .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
    for i, line in ipairs(lines) do
        -- The Sell form keeps its own wait (tools/test_ah_sell_bait.lua).
        if line:find("SetLabel%(") and line:find('and [%w%[]*L?%[?"Confirm"') and not path:find("AuctionSell%.lua") then
            local near = table.concat(lines, "\n", i, math.min(#lines, i + 5))
            suite.check(path .. ":" .. i .. ": Confirm waits half a second", near:find("SetWaiting%(") ~= nil)
        end
    end
end

suite.done()
