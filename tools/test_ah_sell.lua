-- The Sell tab: In Your Bags, the item's listings, the form and Post.
-- Post goes from the click, with the game's confirm in the same click when
-- it asks for one.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_sell")

local values = { [2840] = 392, [2852] = 21600 }
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = { Prices = { WatchScans = function() return true end } }
    _G.BlackthornesTS_API = { version = 1, GetPrice = function(id) return values[id] end }
end })
local Sell, Selling, Window = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Wait() env.RunTimers(2.5) end
local function Text(fs) return env.Plain(fs._text) end
local function RowWith(list, key, text)
    for _, row in ipairs(list.rows) do
        if row:IsShown() and Text(row.cells[key]) == text then return row end
    end
end

fake.Bag(0, 1, 2840, 20)
fake.Bag(0, 2, 2840, 5)
fake.Bag(1, 1, 2852, 1)
fake.Bag(1, 2, 2770, 37)
fake.Bag(2, 1, 2589, 10, { soulbound = true })

fake.Open()
suite.check("Sell is the second tab", Window.order[2].key == "sell")
Window:SelectTab("sell")
local page = Window.pages.sell
suite.check("the Sell page shows", page:IsShown())
suite.check("the headings", env.HasText(page, "In Your Bags") and env.HasText(page, "Count")
    and env.HasText(page, "Listed Now") and env.HasText(page, "Available"))

-- In Your Bags: what the auction house takes, one row each, stacks added.
local bags = Sell.bags
suite.check("three items, the soulbound one left out", #bags.data == 3, #bags.data)
suite.check("sorted by name", Text(bags.rows[1].cells.name) == "Copper Bar" and Text(bags.rows[3].cells.name) == "Copper Ore")
suite.check("stacks added up", Text(bags.rows[1].cells.count) == "25")
suite.check("value each from Tradeskills", Text(bags.rows[1].cells.value) == "3s 92c")
suite.check("the form waits for a pick", not Sell.quantityRow:IsShown() and not Sell.postButton:IsEnabled())

-- Picking a commodity: its listings through the gate; all of it; Tradeskills' value until listings come.
Click(bags.rows[1])
Wait()
suite.check("picking asks for its listings", fake.Called("SendSearchQuery")[1] == 2840)
suite.check("the item shows big", Text(Sell.name) == "Copper Bar")
suite.check("the picked row is marked", bags.rows[1].isPicked)
suite.check("quantity: all of a commodity", Sell.quantityBox:GetText() == "25")
suite.check("price: Tradeskills' value first", Sell.price:GetCopper() == 392)
suite.check("no starting bid for a commodity", not Sell.bidRow:IsShown())
suite.check("waiting for listings says so", Text(Sell.listed.empty) == "Searching" and Sell.listed.empty:IsShown())

fake.commodities[2840] = {
    { unitPrice = 340, quantity = 40, auctionID = 1, numOwnerItems = 40, containsOwnerItem = true },
    { unitPrice = 349, quantity = 20, auctionID = 2 },
    { unitPrice = 350, quantity = 200, auctionID = 3 },
}
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
local listed = Sell.listed
suite.check("listed now", #listed.data == 3)
suite.check("yours marked", Text(listed.rows[1].cells.mine) == "Yours" and Text(listed.rows[2].cells.mine) == "")
suite.check("price: the lowest that is not yours", Sell.price:GetCopper() == 349, Sell.price:GetCopper())

Click(listed.rows[3])
suite.check("a listing's price is taken", Sell.price:GetCopper() == 350)
env.Type(Sell.price.boxes[3], "45")
suite.check("typed price", Selling.price == 345, Selling.price)
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
suite.check("new listings keep the typed price", Selling.price == 345)
env.Type(Sell.quantityBox, "5")
suite.check("typed quantity", Selling.quantity == 5)
Click(Sell.maxButton)
suite.check("Max: all there is", Sell.quantityBox:GetText() == "25")
env.Type(Sell.quantityBox, "26")
suite.check("more than there is: Post waits", not Sell.postButton:IsEnabled())
env.Type(Sell.quantityBox, "25")

-- Duration, in the game's words; the middle one first.
local d = Sell.durationButtons
suite.check("three durations in the game's words", Text(d[1].label) == "2 Hours" and Text(d[3].label) == "24 Hours")
suite.check("the middle one first", d[2].style == "picked" and d[1].style == "plain")
Click(d[3])
suite.check("a click picks one and keeps it", d[3].style == "picked" and ns.DB().sellDuration == 3)
suite.check("deposit from the game", Text(Sell.deposit) == "2s 25c", Text(Sell.deposit))
suite.check("total", Text(Sell.total) == "86s 25c", Text(Sell.total))
suite.check("Post ready", Sell.postButton:IsEnabled())

-- Post: from the click, with the confirm in the same click when asked.
fake.postNeedsConfirm = true
ns.AHQueue.lastListing = 0
Click(Sell.postButton)
local post = fake.Called("PostCommodity")
suite.check("Post lists it", post and post[2] == 3 and post[3] == 25 and post[4] == 345)
local confirm = fake.Called("ConfirmPostCommodity")
suite.check("the confirm goes in the same click, same values", confirm and confirm[2] == 3 and confirm[3] == 25 and confirm[4] == 345)
suite.check("the gate hears of the listing", ns.AHQueue.lastListing > 0)
fake.postNeedsConfirm = false

-- After it went up: the bags are read again; gone from the bags, the pane empties.
fake.bags[0][1], fake.bags[0][2] = nil, nil
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 99)
env.RunTimers(0.5)
suite.check("bags read again", #bags.data == 2)
suite.check("all of it posted: the form waits", Selling.item == nil and not Sell.postButton:IsEnabled())

-- An item: one at a time, Starting Bid shown, gear to the copper.
Click(RowWith(bags, "name", "Copper Chain Pants"))
Wait()
suite.check("an item asks for its listings", fake.Called("SendSearchQuery")[1] == 2852)
suite.check("quantity: one item", Sell.quantityBox:GetText() == "1")
suite.check("starting bid shows for an item", Sell.bidRow:IsShown())
fake.items[2852] = {
    { auctionID = 11, quantity = 1, minBid = 15000, buyoutAmount = 19001, timeLeft = 3 },
    { auctionID = 12, quantity = 1, minBid = 15000, buyoutAmount = 18000, timeLeft = 3, containsOwnerItem = true },
}
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.RunTimers(0.1)
suite.check("price: the lowest buyout not yours, to the copper", Selling.price == 19001, Selling.price)
env.Type(Sell.bid.boxes[1], "1")
env.Type(Sell.bid.boxes[2], "50")
Click(Sell.postButton)
post = fake.Called("PostItem")
suite.check("an item posts with its starting bid and price", post and post[3] == 1 and post[4] == 15000 and post[5] == 19001)
suite.check("no confirm unless asked", fake.Count("ConfirmPostItem") == 0)
env.Type(Sell.bid.boxes[1], "2")
Click(Sell.postButton)
post = fake.Called("PostItem")
suite.check("a starting bid over the price is left off", post[4] == nil and post[5] == 19001)
fake.postNeedsConfirm = true
Click(Sell.postButton)
confirm = fake.Called("ConfirmPostItem")
suite.check("an item's confirm, same values", confirm and confirm[3] == 1 and confirm[5] == 19001)
fake.postNeedsConfirm = false

-- An item dropped on the pane is picked.
fake.cursor = ItemLocation:CreateFromBagAndSlot(1, 2)
Sell.pane:GetScript("OnReceiveDrag")(Sell.pane)
suite.check("a dropped item is picked", Selling.item and Selling.item.itemID == 2770)
suite.check("the cursor is cleared", fake.cursor == nil)

-- The game's own window handing an item over picks it in ours.
Window:SelectTab("buy")
_G.AuctionHouseFrame:SetPostItem(ItemLocation:CreateFromBagAndSlot(1, 1))
suite.check("the game's SetPostItem opens Sell with it", Window.current == "sell" and Selling.item and Selling.item.itemID == 2852)

-- Without Tradeskills there is no Value column and no starting price.
_G.BlackthornesTS, _G.BlackthornesTS_API = nil, nil
Sell:DrawBags(true)
suite.check("no Tradeskills, no Value column", not bags.headings.value:IsShown())

-- Closing forgets the item.
fake.Close()
suite.check("closing forgets the item", Selling.item == nil)

suite.done()
