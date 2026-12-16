-- The small price line beside the item's name on the Sell tab: Tradeskills'
-- prices for the item picked over 7, 14 or 30 days, your price dotted in
-- gold, both prices named at the line's right end, 7 Day, 14 Day and 30 Day
-- beside it, the hover, and no line at all without Tradeskills' reader.
-- There is no box around it and no Price History button.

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
local function Same(fs, key)
    local r, g, b = fs:GetTextColor()
    local R, G, B = ns.Theme.Unpack(key)
    return math.abs(r - R) < 0.01 and math.abs(g - G) < 0.01 and math.abs(b - B) < 0.01
end
local function Height(region)
    local _, _, _, _, y = region:GetPoint(1)
    return y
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

-- Nothing picked: no line.
suite.check("no item, no line", not Graph.frame:IsShown())

-- Picking an item reads its week from Tradeskills and draws it.
Pick(2840)
suite.check("picking reads the item's week", asked[#asked] and asked[#asked].itemID == 2840
    and asked[#asked].seconds == 7 * DAY)
suite.check("the line shows", Graph.frame:IsVisible())
suite.check("7 Day is picked to start", Graph.days == 7 and ns.DB().sellGraphDays == 7)
suite.check("the views", Text(Graph.tabs[1].text) == "7 Day" and Text(Graph.tabs[2].text) == "14 Day"
    and Text(Graph.tabs[3].text) == "30 Day")
suite.check("the picked view is gold, the others muted", Same(Graph.tabs[1].text, "accentHi")
    and Same(Graph.tabs[2].text, "muted"))
suite.check("one line piece between each two prices", Shown(Graph.segments) == 167, Shown(Graph.segments))
suite.check("a dot where the line ends", Graph.dot:IsShown() and Graph.ring:IsShown())
suite.check("a thin line, no box", math.abs(Graph.frame:GetHeight() - Graph.HEIGHT) < 0.01 and Graph.HEIGHT <= S(90), tostring(Graph.frame:GetHeight()) .. " " .. Graph.HEIGHT)
suite.check("the price now at the line's right end", Text(Graph.now) == "3s 52c", Text(Graph.now))

-- The line sits beside the item's name, at the top of the pane.
local itemLeft = Sell.name:GetLeft()
suite.check("beside the name, right of it", Graph.frame:GetLeft() > itemLeft and
    math.abs(Graph.frame:GetTop() - (Sell.name:GetTop() + S(20) - S(8))) < S(30))

-- Your price: dotted gold across, named at the right end, moved as you type.
env.Type(Sell.price.boxes[3], "70")
local places = 0
local place = Graph.Place
Graph.Place = function(...) places = places + 1 return place(...) end
suite.check("your price named in gold", Text(Graph.yours) == "3s 70c" and Graph.yours:IsShown()
    and Same(Graph.yours, "accentHi"), Text(Graph.yours))
suite.check("with dots across", Shown(Graph.dashes) > 20)
local dashY = Height(Graph.dashes[1])
local lineStart = Graph.segments[10].line._lineStart[4]
env.Type(Sell.price.boxes[3], "80")
suite.check("typing moves your line", Height(Graph.dashes[1]) > dashY)
suite.check("and only your line", places == 0 and Graph.segments[10].line._lineStart[4] == lineStart)
env.Type(Sell.price.boxes[2], "9")
env.Type(Sell.price.boxes[3], "0")
suite.check("a price far off the scale: dots along the top, its price there too", Shown(Graph.dashes) > 20
    and Height(Graph.dashes[1]) > Graph.HEIGHT * 0.8 and Graph.yours:IsShown()
    and Height(Graph.yours) > Height(Graph.now) and places >= 1)
Graph.Place = place

-- The two prices keep apart, the higher above.
env.Type(Sell.price.boxes[2], "3")
env.Type(Sell.price.boxes[3], "53")
suite.check("close prices keep apart", math.abs(Height(Graph.yours) - Height(Graph.now)) >= S(26) - 0.01)
suite.check("the higher price above", Height(Graph.yours) > Height(Graph.now))
env.Type(Sell.price.boxes[3], "51")
suite.check("a lower price of yours below", Height(Graph.yours) < Height(Graph.now))
local nowY, yourY = Graph.Labels(5, 1, 100, 90, 26, 84)
suite.check("kept inside the line's room", yourY >= 0 and nowY <= 84 and nowY - yourY >= 26)
suite.check("the range takes your price in", Graph.geo.yourIn and Graph.geo.rangeLo == 351)

-- Hover: the day and hour, the price and how many were up, in the game's card.
local plot = Graph.plot
local hourIndex = 100
local point = Week().points[hourIndex]
env.cursorX = (plot:GetLeft() + Graph.X(Graph.geo, point.t)) * plot:GetEffectiveScale()
plot:GetScript("OnEnter")(plot)
local when = os.date("*t", point.t)
local hour12 = when.hour % 12 == 0 and 12 or when.hour % 12
local day = ({ "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" })[when.wday]
local tip = _G.GameTooltip
suite.check("the card shows, with a dot on the line", tip:IsOwned(plot) and Graph.hoverDot:IsShown())
suite.check("the day and hour", env.Plain(tip._lines[1]) == day .. " " .. hour12 .. (when.hour < 12 and " AM" or " PM"),
    tostring(tip._lines[1]))
suite.check("the price", env.Plain(tip._lines[2]) == env.Plain(ns.Glass.Coins(point.p)))
suite.check("how many were up", env.Plain(tip._lines[3]) == "Available: " .. (100 + hourIndex - 1), tostring(tip._lines[3]))
suite.check("the mouse is read only while over the line", plot:GetScript("OnUpdate") ~= nil)
plot:GetScript("OnLeave")(plot)
suite.check("leaving puts the card away", not Graph.hoverDot:IsShown() and plot:GetScript("OnUpdate") == nil)

_G.GetCVarBool = function(name) return name == "timeMgrUseMilitaryTime" end
suite.check("a 24 hour clock", Graph.HourWords(os.time({ year = 2026, month = 12, day = 7, hour = 21 })) == "21:00")
_G.GetCVarBool = nil
suite.check("a 12 hour clock", Graph.HourWords(os.time({ year = 2026, month = 12, day = 7, hour = 21 })) == "9 PM"
    and Graph.HourWords(os.time({ year = 2026, month = 12, day = 7, hour = 0 })) == "12 AM")

-- 14 Day: one price a day for an item nobody crafts.
answer = function(seconds)
    local points = {}
    for i = 13, 0, -1 do points[#points + 1] = { t = NOW - i * DAY, p = 216 + (13 - i) * 3, market = true } end
    return { kind = "market", tracked = false, seconds = seconds, now = NOW, points = points, listed = {}, prices = 14 }
end
Click(Graph.tabs[2])
suite.check("14 Day reads 14 days and is kept", asked[#asked].seconds == 14 * DAY and ns.DB().sellGraphDays == 14)
suite.check("14 Day is picked", Graph.days == 14 and Same(Graph.tabs[2].text, "accentHi")
    and Same(Graph.tabs[1].text, "muted"))
suite.check("the gold mark moves to it", Height(Graph.viewBar) == Height(Graph.tabs[2]) or
    select(2, Graph.viewBar:GetPoint(1)) == Graph.tabs[2])
env.cursorX = (plot:GetLeft() + Graph.X(Graph.geo, NOW - 3 * DAY)) * plot:GetEffectiveScale()
plot:GetScript("OnEnter")(plot)
suite.check("a daily price's card: the day and date, no Available", env.Plain(tip._lines[1]) == "Mon 7"
    and tip._lines[3] == nil, tostring(tip._lines[1]))
plot:GetScript("OnLeave")(plot)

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
suite.check("the views stay, the prices go", Graph.tabs[1]:IsShown() and not Graph.now:IsShown()
    and not Graph.yours:IsShown() and not Graph.dot:IsShown())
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

-- An item let go over the line is still picked by the pane.
suite.check("the line passes a drop to the pane", plot:GetScript("OnReceiveDrag") ~= nil)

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

-- Without Tradeskills' reader, or without Tradeskills: no line.
answer = Week
local reader = ts.PriceGraph
ts.PriceGraph = nil
Pick(2840)
suite.check("an older Tradeskills: no line", not Graph.frame:IsShown())
ts.PriceGraph = reader
answer = function() return nil end
Pick(2840)
suite.check("Tradeskills can't say: no line", not Graph.frame:IsShown())
answer = Week
_G.BlackthornesTS = nil
Pick(2840)
suite.check("no Tradeskills: no line", not Graph.frame:IsShown())
_G.BlackthornesTS = ts
Pick(2840)
suite.check("back again with Tradeskills", Graph.frame:IsShown())

-- A saved view that is not one of the three starts on 7 Day.
suite.check("an odd saved view is 7 Day", Graph.ViewDays(9) == 7 and Graph.ViewDays(30) == 30)

fake.Close()
suite.check("closing hides it", not Graph.frame:IsVisible())

suite.done()
