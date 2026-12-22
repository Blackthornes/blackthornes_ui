-- The Bids tab in the Buy and Sell look: a bid picked opens the Buy pane
-- beside the list with its own listing picked, ready to bid on at once. The
-- pane moves between Buy and Bids, and each keeps its own item.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_bids_look")

local ME = "Player-1-0001"
local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Text(fs) return env.Plain(fs._text or "") end
local function Steps(n) for _ = 1, n do env.RunTimers(0.5) end end

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.UnitGUID = function(unit) return unit == "player" and ME or nil end
end })
local Window, OwnUI, Pane, Buying, Buy = ns.AuctionWindow, ns.AuctionOwnTabs, ns.AuctionBuyPane, ns.AuctionBuying, ns.AuctionBuy
env.money = 10 ^ 7

local function Ids()
    local out = {}
    for _, row in ipairs(Buying:Rows()) do out[#out + 1] = tostring(row.auctionID) end
    return table.concat(out, " ")
end

--------------------------------------------------------------------------------
-- 1. Bids alone: Buy was never opened
--------------------------------------------------------------------------------

ns.DB().openLastTab, ns.DB().lastTab = true, "bids"
fake.bids = {
    { auctionID = 31, itemKey = Key(2852), minBid = 41000, bidAmount = 40000, buyoutAmount = 52500, timeLeft = 2, bidder = "Player-1-0002" },
    { auctionID = 32, itemKey = Key(2852), minBid = 900, bidAmount = 850, timeLeft = 3, bidder = ME },
}
fake.Open()
Steps(4)
env.Fire("BIDS_UPDATED")
env.RunTimers(0.2)
local tab = OwnUI.tabs.bids
suite.check("it opened on Bids, with Buy never built", Window.current == "bids" and Buy.pane == nil)
suite.check("nothing is picked by itself, and nothing asked", not tab.slot:IsVisible() and fake.Count("SendSearchQuery") == 0)
Click(tab.list.rows[1])
suite.check("a pick opens the pane beside the list", Pane.pane:IsVisible() and Text(Pane.name) == "Copper Chain Pants")
suite.check("with its own listing there and picked at once", Ids() == "31" and Buying:PickedRow().auctionID == 31)
suite.check("the bid starts at the lowest the game takes", Pane.bidMoney:GetCopper() == 41000)
suite.check("both buttons work before the others come", Pane.bidButton:IsEnabled() and Pane.buyoutButton:IsEnabled())
Steps(4)
suite.check("one search asks for the others", fake.Count("SendSearchQuery") == 1)

--------------------------------------------------------------------------------
-- 2. The others come in
--------------------------------------------------------------------------------

fake.items[2852] = {
    { auctionID = 50, quantity = 1, buyoutAmount = 48000, minBid = 39000, timeLeft = 3 },
    { auctionID = 51, quantity = 1, buyoutAmount = 55000, minBid = 45000, timeLeft = 2 },
}
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.RunTimers(0.1)
suite.check("the answer left yours out: it stays, by its price", Ids() == "50 31 51", Ids())
suite.check("and stays picked", Buying.picked == 31)
table.insert(fake.items[2852], 2, { auctionID = 31, quantity = 1, buyoutAmount = 52500, minBid = 43000, bidAmount = 42000,
    timeLeft = 2, bidder = "Player-1-0003" })
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.RunTimers(0.1)
suite.check("an answer with yours in it shows it once", Ids() == "50 31 51", Ids())
suite.check("as the game has it now", Buying:PickedRow().minBid == 43000)

-- The bids come in again, outbid once more: the pane hears of it.
fake.bids[1].minBid, fake.bids[1].bidAmount = 45000, 44000
env.Fire("BIDS_UPDATED")
env.RunTimers(0.2)
suite.check("a bid that changed is changed in the pane", Buying:PickedRow().minBid == 45000 and Ids() == "50 31 51")

-- The cheapest one instead.
Click(Pane.auctions.rows[1])
suite.check("another of its listings can be picked", Buying.picked == 50 and tab.picked == 31)
Click(Pane.buyoutButton)
env.RunTimers(0.6)
Click(Pane.buyoutButton)
suite.check("and bought, in two clicks", fake.Called("PlaceBid")[1] == 50 and fake.Called("PlaceBid")[2] == 48000)
table.remove(fake.items[2852], 1)
env.Fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 50)
Steps(8)
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.Fire("BIDS_UPDATED")
env.RunTimers(0.2)
suite.check("your bid is still there after it", Ids() == "31 51" and tab.picked == 31, Ids())
Click(tab.list.rows[1])
suite.check("a click on your bid picks its listing again, with no new search", Buying.picked == 31
    and Pane.bidMoney:GetCopper() == 45000)

--------------------------------------------------------------------------------
-- 3. Each tab keeps its own item
--------------------------------------------------------------------------------

env.Type(Pane.bidMoney.gold, "5")
Click(Pane.bidButton)
suite.check("Bid reads Confirm", Text(Pane.bidButton.label) == "Confirm")
Window:SelectTab("buy")
Steps(4)
suite.check("on Buy the pane is empty, and nothing is armed", not Pane.pane:IsVisible() and Buying.item == nil
    and Buying.armed == nil)
suite.check("the results have the whole width", Buy.pane:IsShown() == false)
fake.browse = { { itemKey = Key(2840), totalQuantity = 250, minPrice = 100 } }
Buy:Search()
Steps(4)
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
Click(Buy.results.rows[1])
Steps(4)
fake.commodities[2840] = { { unitPrice = 100, quantity = 250, numOwnerItems = 0 } }
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
Pane:SetQuantity(7)
suite.check("Buy shows its own item", Text(Pane.name) == "Copper Bar" and Pane.commodity:IsVisible())
local left = env.Rect(Pane.pane)
Window:SelectTab("bids")
suite.check("back on Bids the bid is there, its listing picked", Text(Pane.name) == "Copper Chain Pants"
    and Buying.picked == 31 and Pane.item:IsVisible())
suite.check("with the bid typed", Pane.bidMoney:GetCopper() == 55000, Pane.bidMoney:GetCopper())
suite.check("and Confirm is not armed", Text(Pane.bidButton.label) == "Bid" and Buying.armed == nil)
suite.check("the pane is in the same column", math.abs(env.Rect(Pane.pane) - left) < 0.5)
Window:SelectTab("buy")
suite.check("and Buy has its item and number back", Text(Pane.name) == "Copper Bar" and Buying.quantity == 7
    and Pane.quantityBox:GetText() == "7")

--------------------------------------------------------------------------------
-- 4. An answer still on its way when the tab changes is asked for again
--------------------------------------------------------------------------------

Window:SelectTab("bids")
Click(tab.list.rows[2])
local asked = fake.Count("SendSearchQuery")
Window:SelectTab("buy")
Steps(6)
suite.check("a search not sent yet is dropped with its tab", fake.Count("SendSearchQuery") == asked,
    fake.Count("SendSearchQuery") - asked)
Window:SelectTab("bids")
Steps(6)
suite.check("and asked when it shows again", fake.Count("SendSearchQuery") == asked + 1)
suite.check("for the same bid", Buying.picked == 32 and tab.picked == 32)

--------------------------------------------------------------------------------
-- 5. A bid placed: the boxes go on to the next bid the game takes
--------------------------------------------------------------------------------

local function Listing31()
    for _, listing in ipairs(fake.items[2852]) do if listing.auctionID == 31 then return listing end end
end
Listing31().minBid = 45000
Click(tab.list.rows[1])
Steps(4)
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.RunTimers(0.1)
Click(tab.list.rows[1])
suite.check("the boxes start at the lowest bid", Pane.bidMoney:GetCopper() == 45000, Pane.bidMoney:GetCopper())
Click(Pane.bidButton)
env.RunTimers(0.6)
Click(Pane.bidButton)
suite.check("a bid is placed", fake.Called("PlaceBid")[1] == 31 and fake.Called("PlaceBid")[2] == 45000)
fake.bids[1].minBid, fake.bids[1].bidAmount, fake.bids[1].bidder = 47000, 45000, ME
Listing31().minBid = 47000
env.Fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 31)
Steps(2)
env.Fire("BIDS_UPDATED")
env.RunTimers(0.2)
suite.check("it stays picked with the next bid in the boxes", Buying.picked == 31 and Pane.bidMoney:GetCopper() == 47000,
    Pane.bidMoney:GetCopper())
suite.check("and Bid can be clicked", Pane.bidButton:IsEnabled())
env.Type(Pane.bidMoney.gold, "6")
local typed = Pane.bidMoney:GetCopper()
fake.bids[1].minBid = 48000
env.Fire("BIDS_UPDATED")
env.RunTimers(0.2)
suite.check("a bid being typed is left as it is", Pane.bidMoney:GetCopper() == typed)

--------------------------------------------------------------------------------
-- 6. Bought, then away before the game answers
--------------------------------------------------------------------------------

for _, away in ipairs({ "auctions", "bids" }) do
    Window:SelectTab("buy")
    fake.items[2852] = {
        { auctionID = 90, quantity = 1, buyoutAmount = 8000, timeLeft = 1 },
        { auctionID = 91, quantity = 1, buyoutAmount = 9000, timeLeft = 1 },
    }
    Buy:Pick({ itemKey = Key(2852), itemID = 2852, name = "Copper Chain Pants", commodity = false })
    Steps(4)
    env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
    env.RunTimers(0.2)
    Buying:Pick(90)
    Click(Pane.buyoutButton)
    env.RunTimers(0.6)
    Click(Pane.buyoutButton)
    Window:SelectTab(away)
    table.remove(fake.items[2852], 1)
    env.RunTimers(0.2)
    env.Fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 90)
    Steps(4)
    asked = fake.Count("SendSearchQuery")
    Window:SelectTab("buy")
    Steps(6)
    suite.check("back from " .. away .. ": the listings are asked for again", fake.Count("SendSearchQuery") == asked + 1,
        fake.Count("SendSearchQuery") - asked)
    env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
    env.RunTimers(0.2)
    suite.check("and the one bought is gone", Ids() == "91" and Buying:PickedRow() == nil, Ids())
end
Window:SelectTab("bids")

--------------------------------------------------------------------------------
-- 7. A bid that is gone, and leaving
--------------------------------------------------------------------------------

Click(tab.list.rows[2])
suite.check("the other bid is picked", tab.picked == 32)
table.remove(fake.bids, 2)
env.Fire("BIDS_UPDATED")
env.RunTimers(0.2)
suite.check("a bid that is gone empties the pane", tab.picked == nil and not Pane.pane:IsVisible() and Buying.item == nil)
Click(tab.list.rows[1])
fake.Close()
fake.Open()
Steps(4)
suite.check("after closing nothing is picked", tab.picked == nil and not Pane.pane:IsVisible())

suite.done()
