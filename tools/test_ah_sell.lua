-- The Sell tab: In Your Bags, the item's listings with your price dropped
-- in where it lands, the strip and Post. Post goes from the click, with the
-- game's confirm in the same click when it asks for one.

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
local function Same(fs, key)
    local r, g, b = fs:GetTextColor()
    local R, G, B = ns.Theme.Unpack(key)
    return math.abs(r - R) < 0.01 and math.abs(g - G) < 0.01 and math.abs(b - B) < 0.01
end
local function RowWith(list, key, text)
    for _, row in ipairs(list.rows) do
        local cell = row[key] or (row.cells and row.cells[key])
        if row:IsShown() and cell and Text(cell) == text then return row end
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
suite.check("the headings", Text(Sell.railTitle) == "In Your Bags"
    and env.HasText(page, "Price Each") and env.HasText(page, "Available"))
suite.check("no Price History button", not env.HasText(page, "Price History"))
suite.check("gold sits on the strip's line on Sell", select(5, Window.frame.gold:GetPoint(1)) == Sell.MIDDLE)

-- In Your Bags: what the auction house takes, one row each, stacks added.
local bags = Sell.bags
suite.check("three items, the soulbound one left out", #bags.data == 3, #bags.data)
suite.check("the count beside the title", Text(Sell.railCount) == "3")
suite.check("sorted by name", Text(bags.rows[1].name) == "Copper Bar" and Text(bags.rows[3].name) == "Copper Ore")
suite.check("stacks added up", Text(bags.rows[1].count) == "25")
suite.check("value each from Tradeskills, under the name", Text(bags.rows[1].detail) == "3s 92c")
suite.check("the form waits for a pick", Sell.quantityBox:GetText() == "" and not Sell.maxButton:IsEnabled()
    and not Sell.postButton:IsEnabled())
suite.check("no deposit or total before a pick", Text(Sell.deposit) == "" and Text(Sell.total) == "")

-- Picking a commodity: its listings through the gate; all of it; Tradeskills' value until listings come.
Click(bags.rows[1])
Wait()
suite.check("picking asks for its listings", fake.Called("SendSearchQuery")[1] == 2840)
suite.check("the item shows big", Text(Sell.name) == "Copper Bar")
suite.check("the picked row is marked", bags.rows[1].isPicked)
suite.check("quantity: all of a commodity", Sell.quantityBox:GetText() == "25")
suite.check("price: Tradeskills' value first", Sell.price:GetCopper() == 392)
suite.check("no starting bid for a commodity", not Sell.bidRow:IsShown())
suite.check("waiting for listings says so", Text(Sell.listedNote) == "Searching" and Sell.listedNote:IsShown())
suite.check("no row of yours while searching", #Sell.listed.data == 0)

fake.commodities[2840] = {
    { unitPrice = 340, quantity = 40, auctionID = 1, numOwnerItems = 40, containsOwnerItem = true },
    { unitPrice = 349, quantity = 20, auctionID = 2 },
    { unitPrice = 350, quantity = 200, auctionID = 3 },
}
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
local listed = Sell.listed
suite.check("the note goes once listings come", not Sell.listedNote:IsShown())
suite.check("price: the lowest that is not yours", Sell.price:GetCopper() == 349, Sell.price:GetCopper())
suite.check("listed now, with your price dropped in", #listed.data == 4, #listed.data)
suite.check("own listings say Yours, muted", Text(listed.rows[1].cells.words) == "Yours"
    and Same(listed.rows[1].cells.words, "muted")
    and Text(listed.rows[2].cells.words) == "")
local mine = listed.rows[3]
suite.check("your price lands after the ones at your price", listed.data[3].yours and listed.data[3].price == 349)
suite.check("your row says so", Text(mine.cells.words) == "Your Price" and Text(mine.before) == "20 sell before yours")
suite.check("your row glows", mine.glow[1]:IsShown() and not listed.rows[2].glow[1]:IsShown())
suite.check("your count is how many you list", Text(mine.cells.count) == "25")
suite.check("price in gold, silver and copper columns", Text(listed.rows[2].coins[1]) == ""
    and Text(listed.rows[2].coins[2]) == "3s" and Text(listed.rows[2].coins[3]) == "49c")

Click(mine)
suite.check("a click on your row changes nothing", Sell.price:GetCopper() == 349)
suite.check("your words and the count are the same size", mine.before._fontSize == mine.cells.words._fontSize)
Click(listed.rows[4])
suite.check("a listing's price is taken", Sell.price:GetCopper() == 350)
suite.check("your row moves with your price", listed.data[4].yours and Text(listed.rows[4].before) == "220 sell before yours")
env.Type(Sell.price.boxes[3], "45")
suite.check("typed price", Selling.price == 345, Selling.price)
suite.check("under them all but yours: Yours sells first", listed.data[2].yours
    and Text(listed.rows[2].before) == "Yours sells first")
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
suite.check("the list empties with it", #listed.data == 0 and not Sell.listedNote:IsShown())

-- An item: one at a time, Starting Bid shown, gear to the copper.
Click(RowWith(bags, "name", "Copper Chain Pants"))
Wait()
suite.check("an item asks for its listings", fake.Called("SendSearchQuery")[1] == 2852)
suite.check("quantity: one item", Sell.quantityBox:GetText() == "1")
local top = Sell.iconEdge.lines.TOP
suite.check("an Uncommon item's icon is framed in green", top._color[2] == 1 and top._color[1] < 0.2
    and top:GetHeight() > ns.Glass.Px(Sell.holder, 1))
local function Gaps(blocks)
    local gaps = {}
    for i = 1, #blocks - 1 do
        local l, _, w = env.Rect(blocks[i])
        gaps[i] = env.Rect(blocks[i + 1]) - (l + w)
    end
    return gaps
end
local gaps = Gaps({ Sell.quantityRow, Sell.priceRow, Sell.bidRow, Sell.durationRow, Sell.depositRow, Sell.totalRow })
local even = true
for _, g in ipairs(gaps) do even = even and math.abs(g - gaps[1]) < 1 and g >= ns.Theme.S(20) - 0.01 end
suite.check("with Starting Bid the strip's gaps stay even, Total's too", even, table.concat(gaps, ", "))
local pantsRow = RowWith(bags, "name", "Copper Chain Pants")
suite.check("its bag row's icon too", pantsRow.edge.lines.LEFT._color[2] == 1)
local oreEdge = RowWith(bags, "name", "Copper Ore").edge.lines.TOP
suite.check("a common item keeps the faint edge", oreEdge._color[1] == oreEdge._color[2] and oreEdge._color[4] < 0.5)
suite.check("starting bid shows for an item", Sell.bidRow:IsShown())
fake.items[2852] = {
    { auctionID = 11, quantity = 1, minBid = 15000, buyoutAmount = 19001, timeLeft = 3 },
    { auctionID = 12, quantity = 1, minBid = 15000, buyoutAmount = 18000, timeLeft = 3, containsOwnerItem = true },
}
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.RunTimers(0.1)
suite.check("price: the lowest buyout not yours, to the copper", Selling.price == 19001, Selling.price)
fake.items[2852] = {}
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.RunTimers(0.1)
suite.check("nobody else sells it: your row and Nothing found. under it", #listed.data == 1 and listed.data[1].yours
    and Text(Sell.listedNote) == "Nothing found." and Sell.listedNote:IsShown())
fake.items[2852] = {
    { auctionID = 11, quantity = 1, minBid = 15000, buyoutAmount = 19001, timeLeft = 3 },
    { auctionID = 12, quantity = 1, minBid = 15000, buyoutAmount = 18000, timeLeft = 3, containsOwnerItem = true },
}
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.RunTimers(0.1)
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

-- Without Tradeskills there is no value line and no starting price.
_G.BlackthornesTS, _G.BlackthornesTS_API = nil, nil
Sell:DrawBags(true)
suite.check("no Tradeskills, no value line", Text(bags.rows[1].detail) == "")

-- Buy lines your gold up with its strip too; off both it goes back to its
-- corner.
Window:SelectTab("buy")
suite.check("gold at the strip's middle on Buy", select(5, Window.frame.gold:GetPoint(1)) == Sell.MIDDLE)
Window:SelectTab("auctions")
suite.check("gold back in its corner off Sell and Buy", select(5, Window.frame.gold:GetPoint(1)) ~= Sell.MIDDLE)
Window:SelectTab("buy")

-- Closing forgets the item.
fake.Close()
suite.check("closing forgets the item", Selling.item == nil)

suite.done()
