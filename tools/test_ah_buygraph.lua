-- Tradeskills' price line on the Buy tab: the Sell tab's line (7 Day,
-- 14 Day, 30 Day, the price at its end) under the picked item's name, the
-- rows moved down by its room, its views ending under "each". Its own copy:
-- the Sell tab's line stays where it was. No line and no room without
-- Tradeskills' reader. Read again only when the item changes, a scan ends
-- or listings come in, never on a quantity typed.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_buygraph")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
    _G.BlackthornesTS_API = { version = 1, GetPrice = function() return 392 end }
end })
local Buy, Pane, Buying, Window, Sell = ns.AuctionBuy, ns.AuctionBuyPane, ns.AuctionBuying, ns.AuctionWindow,
    ns.AuctionSell
local ts = _G.BlackthornesTS
local S = ns.Theme.S

local DAY, HOUR = 86400, 3600
local NOW = os.time({ year = 2026, month = 12, day = 10, hour = 16, min = 0, sec = 0 })

local function Key(id, suffix) return C_AuctionHouse.MakeItemKey(id, 0, suffix) end
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Wait() env.RunTimers(2.5) end
local function Text(fs) return env.Plain(fs._text) end
local function Near(a, b, room) return a and b and math.abs(a - b) <= (room or 1) end

local function Week()
    local points, listed = {}, {}
    for i = 0, 167 do
        local t = NOW - 7 * DAY + (i + 1) * HOUR
        points[#points + 1] = { t = t, p = 400 - math.floor(i * 48 / 167) }
        listed[#listed + 1] = { t = t, q = 100 + i }
    end
    return { kind = "hourly", tracked = true, seconds = 7 * DAY, now = NOW, points = points, listed = listed, prices = #points }
end

local asked = {}
tsfake.priceWindow = function(itemID, seconds, link)
    asked[#asked + 1] = { itemID = itemID, seconds = seconds, link = link }
    return Week()
end

fake.Open()
Buy:Search()
Wait()
fake.browse = {
    { itemKey = Key(2840), totalQuantity = 3425, minPrice = 349 },
    { itemKey = Key(2852, 1), totalQuantity = 3, minPrice = 19000 },
}
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
local function ResultRow(name)
    for _, row in ipairs(Buy.results.rows) do
        if row:IsShown() and row.data and row.data.name == name then return row end
    end
end
fake.commodities[2840] = {
    { unitPrice = 349, quantity = 20, auctionID = 1 },
    { unitPrice = 360, quantity = 200, auctionID = 2 },
}

-- A commodity picked: its week is read and drawn under the name.
Click(ResultRow("Copper Bar"))
Wait()
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
env.Layout()
local graph = Pane.graph
suite.check("the Buy tab has its own line", graph and graph ~= ns.SellGraph and graph.frame ~= ns.SellGraph.frame)
suite.check("picking reads the item's week", asked[1] and asked[1].itemID == 2840 and asked[1].seconds == 7 * DAY
    and asked[1].link == nil)
suite.check("the line shows", graph.frame:IsVisible() and graph.dot:IsShown())
suite.check("the views", Text(graph.tabs[1].text) == "7 Day" and Text(graph.tabs[3].text) == "30 Day")
suite.check("the price at its end", Text(graph.now) == "3s 52c", Text(graph.now))
suite.check("no price of yours on Buy", not graph.yours:IsShown() and not (graph.dashes[1] and graph.dashes[1]:IsShown()))

local pane = Pane.pane
suite.check("under the icon, with room under it", graph.frame:GetTop() < Pane.holder:GetBottom() - S(20)
    and Near(graph.frame:GetLeft(), Pane.holder:GetLeft()))
local prices = Pane.prices
local listTop = pane:GetTop() - prices:GetTop()
suite.check("the rows move down by the line's room", Near(listTop, Sell.LISTED_TOP + ns.SellGraph.HEIGHT + S(20)),
    tostring(listTop))
suite.check("the rows start under the line", prices:GetTop() <= graph.frame:GetBottom())

-- The views end under "each", and the line runs from the icon to them.
local right = 0
for _, tab in ipairs(graph.tabs) do right = math.max(right, tab:GetLeft() + tab.text:GetStringWidth()) end
suite.check("the views end under each", Near(right, Pane.value:GetRight()), right .. " " .. Pane.value:GetRight())
suite.check("the line is wider than Sell's room needs", graph:Width() > S(700), tostring(graph:Width()))

-- A quantity typed or a row clicked draws the pane, never the line.
local before = #asked
Pane:SetQuantity(40)
Click(Pane.prices.rows[2])
suite.check("a quantity reads nothing", #asked == before)

-- Hover: the day, the price and how many were up.
local plot = graph.plot
local point = graph.placed[12]
env.cursorX = (plot:GetLeft() + point.x) * plot:GetEffectiveScale()
plot:GetScript("OnEnter")(plot)
suite.check("the hover shows", GameTooltip:IsOwned(plot) and graph.hoverDot:IsShown())
plot:GetScript("OnLeave")(plot)
suite.check("leaving puts it away", not graph.hoverDot:IsShown() and plot:GetScript("OnUpdate") == nil)

-- 30 Day on Buy: read again and kept, and Sell's line takes it too.
Click(graph.tabs[3])
suite.check("30 Day reads 30 days", asked[#asked].seconds == 30 * DAY and ns.DB().sellGraphDays == 30)
before = #asked

-- New listings for the item draw it again a moment later.
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(1)
suite.check("listings coming in draw it again", #asked == before + 1, #asked - before)

-- A scan that ends draws it again; with the tab hidden, nothing is read.
before = #asked
for _, fn in ipairs(tsfake.scanWatchers) do fn() end
env.RunTimers(1)
suite.check("a scan draws it again, once", #asked == before + 1, #asked - before)

-- Gear with a random suffix: read with its own link once the auctions come.
fake.items[2852] = {
    { auctionID = 11, quantity = 1, minBid = 15000, buyoutAmount = 19000, timeLeft = 3,
        itemLink = "|cff1eff00|Hitem:2852::::::1|h[Copper Chain Pants of the Monkey]|h|r" },
}
before = #asked
Click(ResultRow("Copper Chain Pants"))
env.RunTimers(0.1)
suite.check("a suffix waits for its link", #asked == before and not graph.frame:IsShown())
local itemTop = pane:GetTop() - Pane.auctions:GetTop()
suite.check("the room stays while it waits", Near(itemTop, Sell.LISTED_TOP + ns.SellGraph.HEIGHT + S(20)),
    tostring(itemTop))
Wait()
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852, 1))
env.RunTimers(0.1)
suite.check("then read with the link", asked[#asked].itemID == 2852 and asked[#asked].link
    and asked[#asked].link:find("of the Monkey", 1, true) and graph.frame:IsShown())

-- Sell's own line is where it was, and takes the view picked on Buy.
Window:SelectTab("sell")
fake.Bag(0, 1, 2840, 20)
ns.SellBags:Read()
ns.AuctionSelling:Pick(ns.SellBags:ByItem(2840))
env.RunTimers(2.5)
env.Layout()
suite.check("Sell's line keeps 30 Day", ns.SellGraph.days == 30 and asked[#asked].seconds == 30 * DAY)
suite.check("Sell's line keeps its width", ns.SellGraph:Width() == ns.SellGraph.WIDTH)
before = #asked
for _, fn in ipairs(tsfake.scanWatchers) do fn() end
env.RunTimers(1)
suite.check("with Buy hidden, a scan reads only Sell's line", #asked == before + 1, #asked - before)

-- Back on Buy: the view picked on Sell, and what that scan brought.
Click(ns.SellGraph.tabs[2])
before = #asked
Window:SelectTab("buy")
suite.check("back on Buy, the line is read again in Sell's view", #asked == before + 1
    and asked[#asked].seconds == 14 * DAY and graph.days == 14)

-- Lists: one item searched lands on Buy with it picked, and its line.
fake.browse = { { itemKey = Key(2770), totalQuantity = 80, minPrice = 120 } }
fake.commodities[2770] = { { unitPrice = 120, quantity = 80, auctionID = 21 } }
Buy:SearchItems({ 2770 }, true)
env.RunTimers(0.1)
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
Wait()
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
env.RunTimers(0.1)
suite.check("a list's one item lands with its line", Buying.item and Buying.item.itemID == 2770
    and asked[#asked].itemID == 2770 and graph.frame:IsShown())

-- Without Tradeskills' reader: no line, and the rows stay where they were.
ts.PriceGraph = nil
Click(ResultRow("Copper Ore") or ResultRow("Copper Bar"))
Wait()
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", Buying.item.itemID)
env.RunTimers(0.1)
env.Layout()
suite.check("no reader, no line", not graph.frame:IsShown())
listTop = pane:GetTop() - prices:GetTop()
suite.check("and the rows where they were", Near(listTop, Sell.LISTED_TOP), tostring(listTop))

-- Closing hides it.
fake.Close()
suite.check("closing hides it", not graph.frame:IsVisible())

-- The game's own auction house picked: ours stays shut, and a scan there
-- reads nothing for either line.
ts.PriceGraph = { Window = function(_, ...) return tsfake.priceWindow(...) end }
ns.DB().useGameAH = true
fake.Open()
before = #asked
for _, fn in ipairs(tsfake.scanWatchers) do fn() end
env.RunTimers(1)
suite.check("with the game's window, a scan reads nothing", not Window.frame:IsShown() and #asked == before,
    #asked - before)
fake.Close()
ns.DB().useGameAH = false

suite.done()
