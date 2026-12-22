-- The Auctions and Bids tabs: asked for when shown, cancel and bid in two
-- clicks, asked again after a change while shown.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_own")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.UnitGUID = function(unit) return unit == "player" and "Player-1-0001" or nil end
end })
local Own, OwnUI, Window = ns.AuctionOwn, ns.AuctionOwnTabs, ns.AuctionWindow
local Buying, Pane = ns.AuctionBuying, ns.AuctionBuyPane

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
-- A click on Confirm, once its half second is over.
local function Confirm(button)
    env.RunTimers(0.6)
    Click(button)
end
local function Wait() env.RunTimers(2.5) end
local function Text(fs) return env.Plain(fs._text) end
local function Label(button) return Text(button.label) end

fake.Open()
suite.check("four tabs in order", Window.order[1].key == "buy" and Window.order[2].key == "sell"
    and Window.order[3].key == "auctions" and Window.order[4].key == "bids")
suite.check("tabs named", env.HasText(Window.frame, "Auctions") and env.HasText(Window.frame, "Bids"))
suite.check("nothing asked before the tab shows", fake.Count("QueryOwnedAuctions") == 0 and fake.Count("QueryBids") == 0)

-- Auctions.
fake.owned = {
    { auctionID = 21, itemKey = Key(2840), status = 0, quantity = 20, timeLeft = 2, buyoutAmount = 350 },
    { auctionID = 22, itemKey = Key(2852), status = 1, quantity = 1, timeLeft = 3, buyoutAmount = 19000 },
    { auctionID = 23, itemKey = Key(2770), status = 0, quantity = 5, timeLeft = 0, bidAmount = 1200, buyoutAmount = 1500 },
}
Window:SelectTab("auctions")
Wait()
suite.check("showing asks for the auctions through the gate", fake.Count("QueryOwnedAuctions") == 1)
local tab = OwnUI.tabs.auctions
suite.check("waiting says so", Text(tab.list.empty) == "Searching")
env.Fire("OWNED_AUCTIONS_UPDATED")
env.RunTimers(0.1)
local list = tab.list
suite.check("three auctions", #list.data == 3)
suite.check("sold first", list.data[1].auctionID == 22)
suite.check("sold marked", Text(list.rows[1].cells.time) == "Sold")
suite.check("time left in the game's words", Text(list.rows[2].cells.time) == "Long")
-- A commodity's buyout comes as the price of one: the row shows the stack.
suite.check("buyout in coins, for the whole stack", env.CoinsText({ coins = list.rows[2].buyoutCoins }) == "70s")
suite.check("a bid shows", env.CoinsText({ coins = list.rows[3].bidCoins }) == "12s")
suite.check("nothing picked: no Cancel and no cost", not tab.cancel:IsVisible() and not tab.cost:IsVisible())

Click(list.rows[1])
suite.check("a sold one can't be picked", tab.picked == nil)
Click(list.rows[2])
suite.check("picked", tab.picked == 21 and list.rows[2].isPicked)
suite.check("the cost shows", tab.cost:IsVisible() and Text(tab.cost) == "45c" and Text(tab.costLabel) == "Cost:")
suite.check("Cancel ready", tab.cancel:IsEnabled() and Label(tab.cancel) == "Cancel")
Click(tab.cancel)
suite.check("Cancel arms Confirm", Label(tab.cancel) == "Confirm" and fake.Count("CancelAuction") == 0)
Click(list.rows[3])
suite.check("another pick lets it go", Label(tab.cancel) == "Cancel")
Click(list.rows[2])
Click(tab.cancel)
Confirm(tab.cancel)
suite.check("Confirm cancels it", fake.Called("CancelAuction") and fake.Called("CancelAuction")[1] == 21)
suite.check("back to Cancel", Label(tab.cancel) == "Cancel")

table.remove(fake.owned, 1)
env.Fire("AUCTION_CANCELED", 21)
-- A moment longer: the picked item's own search goes out first.
for _ = 1, 7 do env.RunTimers(0.5) end
suite.check("a cancel asks again", fake.Count("QueryOwnedAuctions") == 2)
env.Fire("OWNED_AUCTIONS_UPDATED")
suite.check("the cancelled one is gone and let go", #list.data == 2 and tab.picked == nil)

-- Sort by a heading, sold still first.
Click(list.headings.buyout)
suite.check("sorted by buyout, sold first", list.data[1].sold and list.data[2].auctionID == 23)

-- Hidden, a listing does not ask; shown again, it does.
Window:SelectTab("buy")
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 99)
Wait()
suite.check("hidden: not asked", fake.Count("QueryOwnedAuctions") == 2)
Window:SelectTab("auctions")
Wait()
suite.check("shown again: asked", fake.Count("QueryOwnedAuctions") == 3)

-- Bids.
fake.bids = {
    { auctionID = 31, itemKey = Key(2852), minBid = 16000, bidAmount = 15500, buyoutAmount = 20000, timeLeft = 1, bidder = "Player-1-0002" },
    { auctionID = 32, itemKey = Key(2840), minBid = 500, bidAmount = 450, timeLeft = 3, bidder = "Player-1-0001" },
}
Window:SelectTab("bids")
Wait()
suite.check("showing asks for the bids", fake.Count("QueryBids") == 1)
env.Fire("BIDS_UPDATED")
env.RunTimers(0.1)
local btab = OwnUI.tabs.bids
local blist = btab.list
suite.check("two bids", #blist.data == 2)
suite.check("outbid marked", Text(blist.rows[1].cells.mark) == "Outbid" and Text(blist.rows[2].cells.mark) == "")
suite.check("nothing picked: no bidding", not (Pane.pane and Pane.pane:IsVisible()))
Click(blist.rows[1])
suite.check("bid starts at the lowest the game takes", Pane.bidMoney:GetCopper() == 16000)
Click(Pane.bidButton)
suite.check("Bid arms Confirm", Label(Pane.bidButton) == "Confirm" and fake.Count("PlaceBid") == 0)
Confirm(Pane.bidButton)
suite.check("Confirm bids", fake.Called("PlaceBid")[1] == 31 and fake.Called("PlaceBid")[2] == 16000)
Click(Pane.buyoutButton)
suite.check("Buy Now arms Confirm", Label(Pane.buyoutButton) == "Confirm" and fake.Count("PlaceBid") == 1)
Confirm(Pane.buyoutButton)
suite.check("Confirm buys it out", fake.Called("PlaceBid")[2] == 20000)
Click(blist.rows[2])
suite.check("no buyout: Buy Now waits", not Pane.buyoutButton:IsEnabled())
env.Fire("BID_ADDED", 31)
for _ = 1, 7 do env.RunTimers(0.5) end
suite.check("a bid asks again", fake.Count("QueryBids") == 2)

-- An error drops an armed Confirm.
Click(Pane.bidButton)
env.Fire("AUCTION_HOUSE_SHOW_ERROR", 1)
suite.check("an error lets it go", Buying.armed == nil and Label(Pane.bidButton) == "Bid")

-- Closing forgets everything.
fake.Close()
suite.check("closing forgets", #Own:Rows("auctions") == 0 and #Own:Rows("bids") == 0)

suite.done()
