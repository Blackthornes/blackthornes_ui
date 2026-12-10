-- The price graph under Total on the Sell tab: Tradeskills' prices for the
-- item picked over 7, 14 or 30 days, the move, the high, the low and your
-- price, bars for how many were up, the hover card, and no graph at all
-- without Tradeskills' reader.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_sellgraph")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
    _G.BlackthornesTS_API = { version = 1, GetPrice = function() return 392 end }
end })
local Sell, Selling, Window, Graph = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow, ns.SellGraph
local ts = _G.BlackthornesTS
local S = ns.Theme.S

local DAY, HOUR = 86400, 3600
local NOW = os.time({ year = 2026, month = 12, day = 10, hour = 16, min = 0, sec = 0 })  -- a Thursday

local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Text(fs) return env.Plain(fs._text) end
local function Shown(pool)
    local n = 0
    for _, piece in ipairs(pool) do
        local region = piece.line or piece
        if region:IsShown() then n = n + 1 end
    end
    return n
end

-- A falling week: one price an hour from 7 days ago, 400 down to 352, with
-- how many were up each hour.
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
local answer = Week
tsfake.priceWindow = function(itemID, seconds, link)
    asked[#asked + 1] = { itemID = itemID, seconds = seconds, link = link }
    return answer(seconds)
end

fake.Bag(0, 1, 2840, 20)
fake.Bag(0, 2, 2852, 1)
fake.Open()
Window:SelectTab("sell")
local function Pick(id)
    ns.SellBags:Read()
    Selling:Pick(ns.SellBags:ByItem(id))
    env.RunTimers(2.5)
end

-- Nothing picked: no graph.
suite.check("no item, no graph", not Graph.frame:IsShown())

-- Picking an item reads its week from Tradeskills and draws it.
Pick(2840)
suite.check("picking reads the item's week", asked[#asked] and asked[#asked].itemID == 2840
    and asked[#asked].seconds == 7 * DAY)
suite.check("the graph shows", Graph.frame:IsVisible())
suite.check("7 Day is picked to start", Graph.days == 7 and ns.DB().sellGraphDays == 7)
suite.check("the views", Text(Graph.tabs[1].text) == "7 Day" and Text(Graph.tabs[2].text) == "14 Day"
    and Text(Graph.tabs[3].text) == "30 Day")
suite.check("one line piece between each two prices", Shown(Graph.segments) == 167, Shown(Graph.segments))
suite.check("it fell: drawn red", Graph.lineKey == "bad")
suite.check("the move as a percent", Text(Graph.change) == "12%", Text(Graph.change))
suite.check("with a triangle pointing down", Graph.arrow:IsShown() and select(3, Graph.arrow:GetTexCoord()) == 1)
suite.check("the high and the low", Text(Graph.high) == "4s 0c" and Text(Graph.low) == "3s 52c",
    Text(Graph.high) .. " / " .. Text(Graph.low))
suite.check("the shade under the line bends to it", Graph.segments[1].fill:IsShown()
    and Graph.segments[1].fill._vertexOffsets ~= nil)
suite.check("bars for how many were up", Shown(Graph.bars) == 42, Shown(Graph.bars))
suite.check("day names along the bottom", Shown(Graph.ticks) == 7 and Text(Graph.ticks[7]) == "Thu"
    and Text(Graph.ticks[1]) == "Fri")

-- The graph fills the room between Total and Post.
local _, _, _, _, top = Graph.frame:GetPoint(1)
suite.check("it starts under Total", math.abs(-top - (S(150) + 4 * S(90) + S(36) + S(50))) < 0.01, top)
suite.check("and runs down to Post", math.abs(Graph.height - (S(900) - (S(150) + 4 * S(90) + S(86)))) < 0.01)

-- Your price: a dashed line and a bronze tag, moved as you type.
env.Type(Sell.price.boxes[3], "70")
local places = 0
local place = Graph.Place
Graph.Place = function(...) places = places + 1 return place(...) end
suite.check("your price on the tag", Text(Graph.tag.text) == "3s 70c" and Graph.tag:IsShown(), Text(Graph.tag.text))
suite.check("with a dashed line across", Shown(Graph.dashes) > 20)
local _, _, _, _, dashY = Graph.dashes[1]:GetPoint(1)
local lineStart = Graph.segments[10].line._lineStart[4]
env.Type(Sell.price.boxes[3], "80")
local _, _, _, _, dashY2 = Graph.dashes[1]:GetPoint(1)
suite.check("typing moves your line", dashY2 > dashY)
suite.check("and only your line", places == 0 and Graph.segments[10].line._lineStart[4] == lineStart)
env.Type(Sell.price.boxes[2], "9")
env.Type(Sell.price.boxes[3], "0")
suite.check("a price far off the scale: no line, the tag at the top", Shown(Graph.dashes) == 0
    and Graph.tag:IsShown() and places >= 1)
Graph.Place = place
env.Type(Sell.price.boxes[2], "3")
env.Type(Sell.price.boxes[3], "60")

-- The high and the low keep off your tag, each on its own side.
local geo = Graph.geo
local _, _, _, _, tagY = Graph.tag:GetPoint(1)
local _, _, _, _, lowY = Graph.low:GetPoint(1)
suite.check("the low keeps off the tag, below it", tagY - lowY >= S(32) - 0.01, tagY - lowY)
suite.check("the range takes your price in", geo.yourIn and geo.rangeLo == 352)

-- Hover: the day and hour, the price and how many were up.
local plot = Graph.plot
local hourIndex = 100
local point = Week().points[hourIndex]
env.cursorX = (plot:GetLeft() + Graph.X(Graph.geo, point.t)) * plot:GetEffectiveScale()
plot:GetScript("OnEnter")(plot)
local when = os.date("*t", point.t)
local hour12 = when.hour % 12 == 0 and 12 or when.hour % 12
local day = ({ "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" })[when.wday]
suite.check("the card shows", Graph.card:IsShown() and Graph.hoverLine:IsShown() and Graph.hoverDot:IsShown())
suite.check("the day and hour", Text(Graph.card.when) == day .. " " .. hour12 .. (when.hour < 12 and " AM" or " PM"),
    Text(Graph.card.when))
suite.check("the price", Text(Graph.card.price) == Text({ _text = ns.Glass.Coins(point.p) }))
suite.check("how many were up", Text(Graph.card.up) == "Available: " .. (100 + hourIndex - 1), Text(Graph.card.up))
suite.check("its bar stands out", (function()
    for _, bar in ipairs(Graph.bars) do
        if bar:IsShown() and bar._color and math.abs(bar._color[4] - 0.16) < 0.001 then return true end
    end
end)())
suite.check("the mouse is read only while over the graph", plot:GetScript("OnUpdate") ~= nil)
plot:GetScript("OnLeave")(plot)
suite.check("leaving puts the card away", not Graph.card:IsShown() and plot:GetScript("OnUpdate") == nil)

_G.GetCVarBool = function(name) return name == "timeMgrUseMilitaryTime" end
suite.check("a 24 hour clock", Graph.HourWords(os.time({ year = 2026, month = 12, day = 7, hour = 21 })) == "21:00")
_G.GetCVarBool = nil
suite.check("a 12 hour clock", Graph.HourWords(os.time({ year = 2026, month = 12, day = 7, hour = 21 })) == "9 PM"
    and Graph.HourWords(os.time({ year = 2026, month = 12, day = 7, hour = 0 })) == "12 AM")

-- 14 Day: one price a day for an item nobody crafts, rising, no bars.
answer = function(seconds)
    local points = {}
    for i = 13, 0, -1 do points[#points + 1] = { t = NOW - i * DAY, p = 216 + (13 - i) * 3, market = true } end
    return { kind = "market", tracked = false, seconds = seconds, now = NOW, points = points, listed = {}, prices = 14 }
end
Click(Graph.tabs[2])
suite.check("14 Day reads 14 days and is kept", asked[#asked].seconds == 14 * DAY and ns.DB().sellGraphDays == 14)
suite.check("14 Day is underlined", Graph.days == 14
    and Graph.tabs[2].text._textColor[1] == select(1, ns.Theme.Unpack("text")))
suite.check("it rose: drawn green", Graph.lineKey == "good" and Text(Graph.change) == "18%")
suite.check("no bars for daily prices", Shown(Graph.bars) == 0)
suite.check("dates every second day", Text(Graph.ticks[Shown(Graph.ticks)]) == "Thu 10", Text(Graph.ticks[1]))
env.cursorX = (plot:GetLeft() + Graph.X(Graph.geo, NOW - 3 * DAY)) * plot:GetEffectiveScale()
plot:GetScript("OnEnter")(plot)
suite.check("a daily price's card: the day and date, no Available", Text(Graph.card.when) == "Mon 7"
    and not Graph.card.up:IsShown(), Text(Graph.card.when))
plot:GetScript("OnLeave")(plot)

-- A flat line held: gold, 0%, no triangle.
answer = function(seconds)
    return { kind = "market", seconds = seconds, now = NOW, prices = 2,
        points = { { t = NOW - DAY, p = 300, market = true }, { t = NOW, p = 301, market = true } }, listed = {} }
end
Graph:Refresh()
suite.check("held: gold and 0%", Graph.lineKey == "accent" and Text(Graph.change) == "0%" and not Graph.arrow:IsShown())

-- 30 Day.
Click(Graph.tabs[3])
suite.check("30 Day reads 30 days and is kept", asked[#asked].seconds == 30 * DAY and ns.DB().sellGraphDays == 30)

-- Nothing to draw yet: Tradeskills' own words.
answer = function(seconds)
    return { seconds = seconds, now = NOW, points = { { t = NOW, p = 300 } }, listed = {}, prices = 1 }
end
Graph:Refresh()
suite.check("one price so far", Graph.empty:IsShown() and Shown(Graph.segments) == 0
    and Text(Graph.empty) == "One price so far. Scan again later to draw the line.")
suite.check("the views stay", Graph.tabs[1]:IsShown() and not Graph.change:IsShown() and not Graph.tag:IsShown())
answer = function(seconds) return { seconds = seconds, now = NOW, points = {}, listed = {}, prices = 0 } end
Graph:Refresh()
suite.check("30 Day with no scans", Text(Graph.empty) == "No scans in the last 14 days. Scan the auction house to start the line.")
Click(Graph.tabs[1])
suite.check("7 Day with no scans", Text(Graph.empty) == "No scans in the last 7 days. Scan the auction house to start the line.")

-- A scan or new listings draw it again.
answer = Week
local before = #asked
for _, fn in ipairs(tsfake.scanWatchers) do fn({ items = 10 }) end
env.RunTimers(1)
suite.check("a scan draws it again", #asked == before + 1 and Shown(Graph.segments) == 167)
fake.commodities[2840] = { { unitPrice = 349, quantity = 20, auctionID = 2 } }
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(1)
suite.check("new listings draw it again", #asked == before + 2)

-- A piece of gear: Starting Bid moves the rows and the graph down.
Pick(2852)
local _, _, _, _, gearTop = Graph.frame:GetPoint(1)
suite.check("gear: the graph starts a row lower and is shorter", math.abs(gearTop - (top - S(90))) < 0.01
    and Graph.frame:IsShown() and Graph.height < S(250))

-- An item let go over the graph is still picked by the pane.
suite.check("the graph passes a drop to the pane", plot:GetScript("OnReceiveDrag") ~= nil)

-- Without the bent texture the line is drawn with no shade.
Graph.canFill = false
Graph:Refresh()
suite.check("no shade where the client can't bend a texture", not Graph.segments[1].fill:IsShown()
    and Graph.segments[1].line:IsShown())
Graph.canFill = nil

-- Many prices are thinned, keeping the high, the low and the newest.
local many = {}
for i = 1, 400 do many[i] = { t = i * HOUR, p = 1000 + (i % 37) } end
many[200].p, many[201].p = 5000, 10
many[400].p = 777
local thin = Graph.Thin(many, 0, 400 * HOUR)
local hi, lo = 0, math.huge
for _, p in ipairs(thin) do hi, lo = math.max(hi, p.p), math.min(lo, p.p) end
suite.check("thinned to the most it draws", #thin <= Graph.MAX_POINTS + 1, #thin)
suite.check("the high and the low kept", hi == 5000 and lo == 10)
suite.check("the newest kept as it is", thin[#thin] == many[400])
local ordered = true
for i = 2, #thin do ordered = ordered and thin[i].t >= thin[i - 1].t end
suite.check("still in time order", ordered)

-- What Tradeskills hands over is checked.
answer = function(seconds)
    return { kind = "hourly", seconds = seconds, now = NOW, prices = "x",
        points = { { t = NOW - HOUR, p = "lots" }, { t = NOW, p = 300 }, { t = NOW - 2 * HOUR, p = 280 } }, listed = { { t = "x" } } }
end
local window = ns.Read.Tradeskills:PriceWindow(2840, 7 * DAY)
suite.check("bad prices are left out, the rest sorted", #window.points == 2 and window.points[1].p == 280
    and #window.listed == 0 and window.prices == 2)

-- Without Tradeskills' reader, or without Tradeskills: no graph.
local reader = ts.PriceGraph
ts.PriceGraph = nil
Pick(2840)
suite.check("an older Tradeskills: no graph", not Graph.frame:IsShown())
ts.PriceGraph = reader
answer = function() return nil end
Pick(2840)
suite.check("Tradeskills can't say: no graph", not Graph.frame:IsShown())
answer = Week
_G.BlackthornesTS = nil
Pick(2840)
suite.check("no Tradeskills: no graph", not Graph.frame:IsShown())
_G.BlackthornesTS = ts
Pick(2840)
suite.check("back again with Tradeskills", Graph.frame:IsShown())

-- A saved view that is not one of the three starts on 7 Day.
suite.check("an odd saved view is 7 Day", Graph.ViewDays(9) == 7 and Graph.ViewDays(30) == 30)

fake.Close()
suite.check("closing hides it", not Graph.frame:IsVisible())

suite.done()
