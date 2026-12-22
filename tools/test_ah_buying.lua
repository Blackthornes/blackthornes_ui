-- The Buy tab's pane: the item's prices or auctions, Quantity, Total, and
-- buying or bidding in two clicks. Nothing is spent without the Confirm
-- click, and a quote that is changed, left or never answered is dropped.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_buying")

local values = { [2840] = 392 }
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = { Prices = { WatchScans = function() return true end } }
    _G.BlackthornesTS_API = { version = 1, GetPrice = function(id) return values[id] end }
    _G.UnitGUID = function(unit) return unit == "player" and "Player-1-0001" or nil end
end })
local Buy, Pane, Buying, Window = ns.AuctionBuy, ns.AuctionBuyPane, ns.AuctionBuying, ns.AuctionWindow

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
-- A click on Confirm, once its half second is over.
local function Confirm(button)
    env.RunTimers(0.6)
    Click(button)
end
local function Wait() env.RunTimers(2.5) end
local function Label(button) return env.Plain(button.label._text) end

fake.Open()
Buy:Search()
Wait()
fake.browse = {
    { itemKey = Key(2840), totalQuantity = 3425, minPrice = 349 },
    { itemKey = Key(2852), totalQuantity = 2, minPrice = 19000 },
}
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
local function ResultRow(name)
    for _, row in ipairs(Buy.results.rows) do
        if row:IsShown() and row.data and row.data.name == name then return row end
    end
end

-- Picking a commodity asks for its prices through the gate.
suite.check("the pane is empty before a pick", not Pane.holder:IsShown())
Click(ResultRow("Copper Bar"))
Wait()
suite.check("picking asks for its auctions", fake.Called("SendSearchQuery") and fake.Called("SendSearchQuery")[1] == 2840)
suite.check("the item shows big", env.Plain(Pane.name._text) == "Copper Bar" and Pane.holder:IsShown())
suite.check("the picked row is marked", ResultRow("Copper Bar").isPicked)
suite.check("the commodity side shows", Pane.commodity:IsShown() and not Pane.item:IsShown())
suite.check("Tradeskills' value by the name", Pane.valueRow:IsShown())
-- A long name wraps before the value words, never under them.
Buying.item.name = "Beschwörerstiefel des Kanalisierers der uralten Gezeitenhöhlen"
Pane:Draw()
env.Layout()
local nameLeft, _, nameWidth = env.Rect(Pane.name)
local labelLeft = env.Rect(Pane.valueLabel)
suite.check("a long name stops before Value", nameLeft + nameWidth <= labelLeft - ns.Theme.S(20),
    (nameLeft + nameWidth) .. " > " .. labelLeft)
suite.check("and wraps", Pane.name._wordWrap ~= false)
suite.check("a name on two lines is a size smaller", Pane.name._fontSize < ns.Theme.sizes.fontItem, Pane.name._fontSize)
Buying.item.name = "Copper Bar"
Pane:Draw()
suite.check("a short name is full size again", Pane.name._fontSize == ns.Theme.sizes.fontItem, Pane.name._fontSize)

fake.commodities[2840] = {
    { unitPrice = 349, quantity = 20, auctionID = 1 },
    { unitPrice = 350, quantity = 200, auctionID = 2 },
    { unitPrice = 355, quantity = 40, auctionID = 3, numOwnerItems = 40, containsOwnerItem = true },
    { unitPrice = 360, quantity = 2000, auctionID = 4 },
}
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
suite.check("another item's prices are not ours", #Buying:Rows() == 0)
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
local list = Pane.prices
suite.check("four price rows", #list.data == 4)
suite.check("price each in coins", env.CoinsText(list.rows[1]) == "3s 49c", env.CoinsText(list.rows[1]))
-- A Total in the thousands of gold moves left, never under Buy Now.
do
    local total, quantity = Buying.Total, Buying.quantity
    Buying.Total = function() return 123456789, true end
    Buying.quantity = 5
    Pane:DrawCommodity()
    env.Layout()
    local wide = env.TextWidth(Pane.total._text, Pane.total._fontSize)
    suite.check("a big Total ends before Buy Now", env.Rect(Pane.total) + wide + ns.Theme.S(8) <= env.Rect(Pane.buyButton),
        (env.Rect(Pane.total) + wide) .. " > " .. env.Rect(Pane.buyButton))
    suite.check("and after the Quantity block", env.Rect(Pane.totalRow) >= env.Rect(Pane.maxButton) + Pane.maxButton:GetWidth())
    Buying.Total, Buying.quantity = total, quantity
    Pane:DrawCommodity()
    env.Layout()
    local back = env.Rect(Pane.totalRow)
    suite.check("a small Total goes back to its column",
        math.abs(env.Rect(Pane.buyButton) - back - ns.AuctionSell.STRIP.TOTAL_LEFT) < 0.5)
end
suite.check("available counted", env.Plain(list.rows[4].cells.count._text) == "2,000")
suite.check("the player's own are marked Yours", env.Plain(list.rows[3].cells.words._text) == "Yours")
suite.check("quantity starts at 1, as the game's window does", Pane.quantityBox:GetText() == "1", Pane.quantityBox:GetText())
suite.check("the first row is marked", list.rows[1].isPicked and not list.rows[2].isPicked)
suite.check("its count in gold", ({ list.rows[1].cells.count:GetTextColor() })[3] < 0.7
    and ({ list.rows[2].cells.count:GetTextColor() })[3] > 0.8,
    table.concat({ list.rows[1].cells.count:GetTextColor() }, ",") .. " / " .. table.concat({ list.rows[2].cells.count:GetTextColor() }, ","))
suite.check("total for one", env.Plain(Pane.total._text) == "3s 49c", env.Plain(Pane.total._text))
env.Type(Pane.quantityBox, "20")
suite.check("total for 20", env.Plain(Pane.total._text) == "69s 80c", env.Plain(Pane.total._text))
local coinSize = tonumber(Pane.total._text:match("coin_%a+:(%d+):"))
suite.check("Total's coins smaller than its numbers", coinSize and coinSize > 0 and coinSize < Pane.total._fontSize,
    tostring(coinSize) .. " vs " .. tostring(Pane.total._fontSize))
suite.check("value each from Tradeskills", env.Plain(Pane.value._text) == "3s 92c each", env.Plain(Pane.value._text))
suite.check("Buy Now ready", Pane.buyButton:IsEnabled() and Label(Pane.buyButton) == "Buy Now")

-- A price row sets the quantity to everything up to it; own rows are skipped.
Click(list.rows[4])
suite.check("quantity to the fourth row, own left out", Pane.quantityBox:GetText() == "2220", Pane.quantityBox:GetText())
local total = Buying:Total()
suite.check("total adds each row", total == 20 * 349 + 200 * 350 + 2000 * 360, total)
Click(list.rows[3])
suite.check("own row does nothing", Pane.quantityBox:GetText() == "2220")

-- A buy that takes only part of a row says how many of how many.
env.Type(Pane.quantityBox, "120")
env.RunTimers(0.1)
suite.check("a whole row taken keeps its count", env.Plain(list.rows[1].cells.count._text) == "20")
suite.check("part of a row: 100 of 200", env.Plain(list.rows[2].cells.count._text) == "100 of 200",
    env.Plain(list.rows[2].cells.count._text))
suite.check("in gold", ({ list.rows[2].cells.count:GetTextColor() })[3] < 0.7)
suite.check("a row not taken keeps its count", env.Plain(list.rows[4].cells.count._text) == "2,000")
env.Type(Pane.quantityBox, "1520")
env.RunTimers(0.1)
local wide = list.rows[4].cells.count
suite.check("four digits on each side: 1,300 of 2,000", env.Plain(wide._text) == "1,300 of 2,000", env.Plain(wide._text))
env.Layout()
local _, _, cellWidth = env.Rect(wide)
suite.check("it fits its column on one line", wide._wordWrap == false
    and env.TextWidth(wide._text, wide._fontSize) <= cellWidth + 0.01,
    env.TextWidth(wide._text, wide._fontSize) .. " > " .. tostring(cellWidth))
env.Type(Pane.quantityBox, "20")
env.RunTimers(0.1)
suite.check("back to whole rows, the count again", env.Plain(list.rows[2].cells.count._text) == "200"
    and env.Plain(list.rows[4].cells.count._text) == "2,000")

-- Max: as many as your gold pays for, cheapest first, never your own.
env.money = 20 * 349 + 100 * 350 + 349
Click(Pane.maxButton)
suite.check("Max buys what your gold pays for", Pane.quantityBox:GetText() == "120", Pane.quantityBox:GetText())
env.money = 10 ^ 9
Click(Pane.maxButton)
suite.check("Max with plenty of gold takes all but your own", Buying.quantity == 2220, Buying.quantity)
env.Type(Pane.quantityBox, "5000")
suite.check("more than there are: Buy Now waits", not Pane.buyButton:IsEnabled())
env.Type(Pane.quantityBox, "30")
suite.check("typed quantity", Buying.quantity == 30 and Pane.buyButton:IsEnabled())

-- Buy Now asks for the price; Confirm buys.
Click(Pane.buyButton)
local start = fake.Called("StartCommoditiesPurchase")
suite.check("Buy Now asks for the price from the click", start and start[1] == 2840 and start[2] == 30)
suite.check("nothing bought yet", fake.Count("ConfirmCommoditiesPurchase") == 0)
suite.check("waiting for the price: grey", Pane.buyButton.waiting == true)
env.Fire("COMMODITY_PRICE_UPDATED", 350, 10500)
suite.check("the button reads Confirm", Label(Pane.buyButton) == "Confirm" and Pane.buyButton:IsEnabled())
suite.check("the total is the game's price", env.Plain(Pane.total._text) == "1g 5s", env.Plain(Pane.total._text))
Confirm(Pane.buyButton)
local confirm = fake.Called("ConfirmCommoditiesPurchase")
suite.check("Confirm buys", confirm and confirm[1] == 2840 and confirm[2] == 30)
local searches = fake.Count("SendSearchQuery")
env.Fire("COMMODITY_PURCHASE_SUCCEEDED")
Wait()
suite.check("bought: the prices are asked for again", fake.Count("SendSearchQuery") == searches + 1)
suite.check("bought: back to Buy Now", Label(Pane.buyButton) == "Buy Now")
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)

-- A change of quantity drops the quote.
local cancels = fake.Count("CancelCommoditiesPurchase")
Click(Pane.buyButton)
env.Fire("COMMODITY_PRICE_UPDATED", 349, 6980)
env.Type(Pane.quantityBox, "10")
suite.check("a new quantity drops the quote", fake.Count("CancelCommoditiesPurchase") == cancels + 1)
suite.check("and the button goes back", Label(Pane.buyButton) == "Buy Now")
local buys = fake.Count("ConfirmCommoditiesPurchase")
Click(Pane.buyButton)
suite.check("the next click asks again, it does not buy", fake.Count("ConfirmCommoditiesPurchase") == buys
    and fake.Count("StartCommoditiesPurchase") == 3)

-- A quote that never answers is dropped.
env.RunTimers(11)
suite.check("no answer: the quote is dropped", fake.Count("CancelCommoditiesPurchase") == cancels + 2 and Buying.armed == nil)
suite.check("no answer: back to Buy Now", Label(Pane.buyButton) == "Buy Now" and Pane.buyButton:IsEnabled())

-- A quote that runs out is dropped.
Click(Pane.buyButton)
env.Fire("COMMODITY_PRICE_UPDATED", 349, 3490)
env.RunTimers(31)
suite.check("a quote that runs out is dropped", Buying.armed == nil and fake.Count("CancelCommoditiesPurchase") == cancels + 3)

-- An error from the game resets the button.
Click(Pane.buyButton)
env.Fire("COMMODITY_PRICE_UPDATED", 349, 3490)
env.Fire("AUCTION_HOUSE_SHOW_ERROR", 1)
suite.check("an error drops the quote", Buying.armed == nil and Label(Pane.buyButton) == "Buy Now")

-- Leaving the tab drops the quote.
Click(Pane.buyButton)
env.Fire("COMMODITY_PRICE_UPDATED", 349, 3490)
Window:SetFolded(true)
suite.check("folding drops the quote", Buying.armed == nil)
Window:SetFolded(false)

-- An item: each auction with Bid, Buyout and Time Left.
fake.items[2852] = {
    { auctionID = 11, quantity = 1, minBid = 15000, bidAmount = nil, buyoutAmount = 19000, timeLeft = 3 },
    { auctionID = 12, quantity = 1, minBid = 16000, bidAmount = 15500, buyoutAmount = nil, timeLeft = 0, bidder = "Player-1-0001" },
    { auctionID = 13, quantity = 1, minBid = 20000, buyoutAmount = 25000, timeLeft = 1, containsOwnerItem = true },
}
Click(ResultRow("Copper Chain Pants"))
Wait()
suite.check("an item asks for its auctions", fake.Called("SendSearchQuery")[1] == 2852)
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2840))
suite.check("another item's auctions are not ours", #Buying:Rows() == 0)
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.RunTimers(0.1)
local auctions = Pane.auctions
suite.check("the item side shows", Pane.item:IsShown() and not Pane.commodity:IsShown())
suite.check("three auctions", #auctions.data == 3)
suite.check("buyout in coins", env.CoinsText(auctions.rows[1]) == "1g 90s", env.CoinsText(auctions.rows[1]))
suite.check("headed Buyout", env.Plain(auctions.headings.price.text._text) == "Buyout")
local function BidText(row)
    local out = {}
    for _, text in ipairs(row.bidCoins) do
        if env.Plain(text._text or "") ~= "" then out[#out + 1] = env.Plain(text._text) end
    end
    return table.concat(out, " ")
end
suite.check("bid in coins, no zero coin", BidText(auctions.rows[1]) == "1g 50s" and BidText(auctions.rows[3]) == "2g",
    BidText(auctions.rows[1]) .. " | " .. BidText(auctions.rows[3]))
-- No listing has copper: the silver column ends under each heading.
suite.check("buyout ends under its heading", select(4, auctions.rows[1].coins[2]:GetPoint(1)) == 0,
    tostring(select(4, auctions.rows[1].coins[2]:GetPoint(1))))
suite.check("bid ends under its heading", select(4, auctions.rows[1].bidCoins[2]:GetPoint(1)) == 0)
suite.check("time left in the game's words", env.Plain(auctions.rows[1].cells.time._text) == "Very Long")
suite.check("your bid marked", env.Plain(auctions.rows[2].cells.words._text) == "Your Bid")
suite.check("yours marked", env.Plain(auctions.rows[3].cells.words._text) == "Yours")
suite.check("nothing picked: no buying", not Pane.bidButton:IsEnabled() and not Pane.buyoutButton:IsEnabled())

Click(auctions.rows[3])
suite.check("your own can't be picked", Buying.picked == nil)
Click(auctions.rows[1])
suite.check("picked", Buying.picked == 11 and auctions.rows[1].isPicked)
suite.check("bid starts at the lowest bid", Pane.bidMoney:GetCopper() == 15000)
suite.check("both buttons ready", Pane.bidButton:IsEnabled() and Pane.buyoutButton:IsEnabled())

Click(Pane.bidButton)
suite.check("Bid arms Confirm", Label(Pane.bidButton) == "Confirm" and fake.Count("PlaceBid") == 0)
Confirm(Pane.bidButton)
local bid = fake.Called("PlaceBid")
suite.check("Confirm places the bid", bid and bid[1] == 11 and bid[2] == 15000)
suite.check("back to Bid", Label(Pane.bidButton) == "Bid")

Click(Pane.buyoutButton)
suite.check("Buy Now arms Confirm", Label(Pane.buyoutButton) == "Confirm" and fake.Count("PlaceBid") == 1)
Click(Pane.bidButton)
suite.check("the other button takes over", Label(Pane.bidButton) == "Confirm" and Label(Pane.buyoutButton) == "Buy Now"
    and fake.Count("PlaceBid") == 1)
Click(Pane.buyoutButton)
Confirm(Pane.buyoutButton)
bid = fake.Called("PlaceBid")
suite.check("Confirm buys it out", bid[1] == 11 and bid[2] == 19000 and fake.Count("PlaceBid") == 2)

Click(Pane.bidButton)
env.Fire("AUCTION_HOUSE_SHOW_ERROR", 1)
suite.check("an error resets the buttons", Label(Pane.bidButton) == "Bid" and Buying.armed == nil)

Click(auctions.rows[2])
suite.check("no buyout: Buy Now waits", not Pane.buyoutButton:IsEnabled())
Pane.bidMoney:SetCopper(30000)
Pane.bidMoney.OnChange(30000)
Click(Pane.bidButton)
Confirm(Pane.bidButton)
suite.check("a bid of more than the lowest", fake.Called("PlaceBid")[2] == 30000)

-- Closing the auction house mid-confirm spends nothing.
Click(ResultRow("Copper Bar"))
Wait()
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
Click(Pane.buyButton)
env.Fire("COMMODITY_PRICE_UPDATED", 349, 6980)
buys = fake.Count("ConfirmCommoditiesPurchase")
fake.Close()
suite.check("closing mid-confirm drops the quote", Buying.armed == nil and fake.Count("ConfirmCommoditiesPurchase") == buys)

suite.done()
