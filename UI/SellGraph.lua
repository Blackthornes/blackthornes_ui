--------------------------------------------------------------------------------
-- UI/SellGraph.lua: the small price line by the item's name on the Sell tab
-- (the new look, 2026-12-15), and its copy under the name on the Buy tab
-- (UI/AuctionBuyPane.lua, 2026-12-17).
--
-- One thin line: the cheapest price of the item picked over 7, 14 or 30
-- days, from Tradeskills (its PriceGraph:Window, read in
-- Read/Tradeskills.lua), with a dark edge under it so it reads on the
-- glass and a dot where it ends now. Your price is a dotted gold line
-- across. At the line's right end the two prices are named, each at its own
-- height: the price now in white and yours in gold. Beside them, 7 Day,
-- 14 Day and 30 Day, the one picked in bright gold with a short gold bar.
-- There is no box round it. Hover: the day and hour, the price and
-- Available:, in the game's own tooltip.
--
-- Without Tradeskills, or one without the reader, there is no line. Drawn
-- when an item is picked, a view is clicked, a scan ends or new listings
-- come in; typing a price moves only your line unless the scale has to
-- change. Nothing runs on a timer: the mouse is read only while it is over
-- the line.
--
-- ns.SellGraph is the Sell tab's line; Graph:New makes another with its own
-- frames and width (the Buy tab's). The view picked is one for both.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local Graph = ns.NewModule("SellGraph")
local Theme, Glass = ns.Theme, ns.Glass
local S = Theme.S

local function TS() return ns.Read and ns.Read.Tradeskills end

local DAY = 86400
local HOUR = 3600

-- The views, in days, in the order shown.
Graph.VIEWS = { 7, 14, 30 }

Graph.refreshKey = "sellGraph.refresh"

-- Another line shares the functions and the CAPITAL values, never the Sell
-- line's frames or state.
local Shared = { __index = function(_, key)
    local value = rawget(Graph, key)
    if type(value) == "function" or (type(key) == "string" and key:match("^%u[%u_]*$")) then return value end
end }

--- Another line, for another tab: `key` keeps its redraws apart.
function Graph:New(key)
    return setmetatable({ refreshKey = key }, Shared)
end

-- Sizes are the mockup's pixels (Theme.S turns them into game units).
Graph.WIDTH, Graph.HEIGHT = S(900), S(84)   -- the line's own room (Sell's width)
local ROOM_TOP, ROOM_BOTTOM = S(12), S(10)  -- the line keeps clear of these
local EDGE = S(2)               -- where your price runs when it is off the scale
local LINE, UNDER = S(2.5), S(6)            -- the line, and the dark edge under it
local DASH, DASH_STEP, DASH_THICK = S(3), S(10), S(2)
local DOT, DOT_RING = S(10), S(15)
local HOVER_DOT = S(9)
local PRICE_LEFT = S(8)         -- from the line's room to the prices
local END_ROOM = S(48)          -- the newest price's dot stops this far short, so the dots run on to the prices
local PRICE_ROOM = S(26)        -- the two prices keep this far apart
local VIEWS_LEFT = S(150)       -- from the line's end to the views
local VIEW_STEP = S(30)
local VIEW_BAR, VIEW_BAR_HEIGHT, VIEW_BAR_LEFT = S(3), S(20), S(14)
local WORDS = Theme.sizes.fontSmall

Graph.MAX_POINTS = 170          -- past this, each step keeps its low and high

local DAY_KEYS = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }

--------------------------------------------------------------------------------
-- Words and numbers
--------------------------------------------------------------------------------

local function Big(n)
    local fn = rawget(_G, "BreakUpLargeNumbers")
    if type(fn) == "function" then
        local ok, text = pcall(fn, n)
        if ok and type(text) == "string" then return text end
    end
    return tostring(n)
end

--- A view's name: 7 Day and 14 Day in Tradeskills' words, 30 Day in ours.
function Graph.ViewWords(days)
    if days == 30 then return L["30 Day"] end
    local ts = TS()
    local key = days .. " Day"
    return ts and ts:Words(key) or key
end

local function DayWords(t)
    local ok, w = pcall(date, "%w", t)
    local key = DAY_KEYS[(ok and tonumber(w) or 0) + 1] or "Sun"
    local ts = TS()
    return ts and ts:Words(key) or key
end

local function DayNumber(t)
    local ok, d = pcall(date, "%d", t)
    return ok and tonumber(d) or 1
end

--- The hour as the game's clock shows it: "21:00" on a 24 hour clock, else
--- "9 PM" in the game's own words for AM and PM.
function Graph.HourWords(t)
    local ok, h = pcall(date, "%H", t)
    local hour = ok and tonumber(h) or 0
    local military = false
    local cvar = rawget(_G, "GetCVarBool")
    if type(cvar) == "function" then
        local done, on = pcall(cvar, "timeMgrUseMilitaryTime")
        military = done and on == true
    end
    if military then return ("%02d:00"):format(hour) end
    local am, pm = rawget(_G, "TIMEMANAGER_AM"), rawget(_G, "TIMEMANAGER_PM")
    if type(am) ~= "string" or am == "" then am = "AM" end
    if type(pm) ~= "string" or pm == "" then pm = "PM" end
    local twelve = hour % 12
    if twelve == 0 then twelve = 12 end
    return twelve .. " " .. (hour < 12 and am or pm)
end

--- Money in its two largest coins ("12g 35s", "2s 41c").
local function Coins2(copper)
    if copper >= 10000 then copper = math.floor(copper / 100 + 0.5) * 100 end
    return Glass.Coins(copper) or ""
end

--------------------------------------------------------------------------------
-- What to draw (no frames here, so the tests can check it)
--------------------------------------------------------------------------------

--- At most MAX_POINTS points: past that, the span is cut in even steps and
--- each step keeps its lowest and highest, in time order, so the line keeps
--- its shape and its high and low. The newest point is always kept as is.
function Graph.Thin(points, from, seconds)
    local max = Graph.MAX_POINTS
    if #points <= max then return points end
    local steps = math.floor(max / 2)
    local step = seconds / steps
    local out = {}
    local key, low, high
    local function Keep()
        if not low then return end
        if low == high then
            out[#out + 1] = low
        elseif low.t < high.t then
            out[#out + 1] = low
            out[#out + 1] = high
        else
            out[#out + 1] = high
            out[#out + 1] = low
        end
    end
    for index = 1, #points - 1 do
        local point = points[index]
        local k = math.floor((point.t - from) / step)
        if k ~= key then
            Keep()
            key, low, high = k, point, point
        else
            if point.p < low.p then low = point end
            if point.p > high.p then high = point end
        end
    end
    Keep()
    out[#out + 1] = points[#points]
    return out
end

--- The scale: the lowest and highest price, and the range drawn. Your price
--- joins the range when it is near it, so its line shows.
function Graph.Range(points, your)
    local lo, hi = math.huge, 0
    for _, point in ipairs(points) do
        if point.p < lo then lo = point.p end
        if point.p > hi then hi = point.p end
    end
    local rangeLo, rangeHi, yourIn = lo, hi, false
    if type(your) == "number" and your > 0 then
        local near = math.max(hi - lo, hi * 0.1) * 0.5
        if your >= lo - near and your <= hi + near then
            rangeLo, rangeHi, yourIn = math.min(lo, your), math.max(hi, your), true
        end
    end
    return lo, hi, rangeLo, rangeHi, yourIn
end

--- Height in the line's room (from its bottom) of a price.
local function Y(geo, price)
    local band = Graph.HEIGHT - ROOM_TOP - ROOM_BOTTOM
    if geo.rangeHi <= geo.rangeLo then return ROOM_BOTTOM + band / 2 end
    local share = (price - geo.rangeLo) / (geo.rangeHi - geo.rangeLo)
    return ROOM_BOTTOM + math.max(0, math.min(1, share)) * band
end
Graph.Y = Y

local function X(geo, t)
    local share = (t - geo.from) / geo.seconds
    return math.max(0, math.min(1, share)) * ((geo.width or Graph.WIDTH) - END_ROOM)
end
Graph.X = X

--- Where the two prices at the right end sit: each at its own height, kept
--- `room` apart, the higher price above. Gives the now price's height and
--- yours (nil without yours).
function Graph.Labels(nowY, yourY, nowPrice, yourPrice, room, top)
    if not yourY then return nowY, nil end
    if math.abs(nowY - yourY) >= room then return nowY, yourY end
    local mid = (nowY + yourY) / 2
    local up, down = mid + room / 2, mid - room / 2
    -- Kept inside the line's room.
    if up > top then up, down = top, top - room end
    if down < 0 then up, down = room, 0 end
    if nowPrice > yourPrice or (nowPrice == yourPrice and nowY >= yourY) then
        return up, down
    end
    return down, up
end

--- 7, 14 or 30 from a saved value; 7 for anything else.
function Graph.ViewDays(value)
    for _, days in ipairs(Graph.VIEWS) do
        if value == days then return days end
    end
    return 7
end

--------------------------------------------------------------------------------
-- Building
--------------------------------------------------------------------------------

local function Disc(parent, layer, sublevel, size, key)
    local tex = parent:CreateTexture(nil, layer, nil, sublevel)
    tex:SetTexture(Theme.Media("disc"))
    tex:SetSize(size, size)
    tex:SetVertexColor(Theme.Unpack(key))
    tex:Hide()
    return tex
end

local function NewLine(parent, sublevel, thickness, key)
    if type(parent.CreateLine) ~= "function" then return nil end
    local ok, line = pcall(parent.CreateLine, parent, nil, "ARTWORK", nil, sublevel)
    if not ok or not line then return nil end
    line:SetThickness(thickness)
    line:SetColorTexture(Theme.Unpack(key))
    return line
end

local function TipHide(line)
    local tip = rawget(_G, "GameTooltip")
    if type(tip) == "table" and line.tipOwned then
        line.tipOwned = nil
        tip:Hide()
    end
end

--- The line's own width (Sell's unless the tab fits it).
function Graph:Width()
    return self.width or Graph.WIDTH
end

--- Builds the line on `parent`, hidden; the tab places `self.frame`.
--- `onDrop` is the tab's own drop, so an item let go over the line is
--- still picked.
function Graph:Build(parent, onDrop)
    if self.frame then return end
    self.days = Graph.ViewDays(ns.DB().sellGraphDays)

    local frame = CreateFrame("Frame", nil, parent)
    frame:Hide()
    self.frame = frame

    -- The line's own room: the mouse is read here, and a drop picks.
    local plot = CreateFrame("Frame", nil, frame)
    plot:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    plot:EnableMouse(true)
    if onDrop then
        plot:SetScript("OnReceiveDrag", onDrop)
        plot:SetScript("OnMouseUp", onDrop)
    end
    plot:SetScript("OnEnter", function() self:HoverStart() end)
    plot:SetScript("OnLeave", function() self:HoverStop() end)
    self.plot = plot

    self.segments, self.dashes = {}, {}
    self.ring = Disc(plot, "OVERLAY", 1, DOT_RING, "graphDot")
    self.dot = Disc(plot, "OVERLAY", 2, DOT, "priceLine")
    self.hoverDot = Disc(plot, "OVERLAY", 3, HOVER_DOT, "accentHi")

    self.now = Glass.Text(frame, WORDS, "text")
    self.now:SetJustifyH("LEFT")
    self.yours = Glass.Text(frame, WORDS, "accentHi")
    self.yours:SetJustifyH("LEFT")

    -- Tradeskills' own words when there is nothing to draw yet.
    local empty = Glass.Text(frame, WORDS, "muted")
    empty:SetPoint("LEFT", plot, "LEFT", 0, 0)
    empty:SetJustifyH("LEFT")
    empty:SetWordWrap(true)
    empty:Hide()
    self.empty = empty

    -- 7 Day, 14 Day and 30 Day, one under another.
    self.tabs = {}
    local bar = frame:CreateTexture(nil, "ARTWORK")
    bar:SetSize(VIEW_BAR, VIEW_BAR_HEIGHT)
    Glass.Vertical(bar, "goldLight", "goldDeep")
    self.viewBar = bar
    for index, days in ipairs(Graph.VIEWS) do
        local tab = CreateFrame("Button", nil, frame)
        tab:SetHeight(VIEW_STEP)
        local text = Glass.Text(tab, WORDS, "muted")
        text:SetPoint("LEFT", tab, "LEFT", 0, 0)
        tab.text, tab.days = text, days
        tab:SetScript("OnClick", function() self:SetDays(days) end)
        tab:SetScript("OnEnter", function(me)
            if me.days ~= self.days then me.text:SetTextColor(Theme.Unpack("label")) end
        end)
        tab:SetScript("OnLeave", function() self:PaintTabs() end)
        self.tabs[index] = tab
    end
    self:Lay()

    -- A scan that ends draws the line again.
    local ts = TS()
    if ts and ts.WatchScans then
        ns.Try(ts.WatchScans, ts, function() self:RefreshSoon() end)
    end
end

--- Sizes the frame, the line's room and the views from the width.
function Graph:Lay()
    local width = self:Width()
    self.frame:SetSize(width + VIEWS_LEFT + S(120), Graph.HEIGHT)
    self.plot:SetSize(width, Graph.HEIGHT)
    self.empty:SetWidth(width)
    for index, tab in ipairs(self.tabs) do
        tab:ClearAllPoints()
        tab:SetPoint("TOPLEFT", self.frame, "TOPLEFT", width + VIEWS_LEFT, -(index - 1) * VIEW_STEP)
    end
end

--- Fits the line to `room`, from the frame's left to where the views end:
--- the views end there in every language and the line takes the rest.
--- Draws again only when the width moved.
function Graph:Fit(room)
    if not self.frame then return end
    local widest = 0
    for _, tab in ipairs(self.tabs) do
        tab.text:SetText(Graph.ViewWords(tab.days))
        widest = math.max(widest, tab.text:GetStringWidth() or 0)
    end
    local width = math.max(S(200), room - VIEWS_LEFT - widest)
    if math.abs(width - self:Width()) < 0.01 then return end
    self.width = width
    self:Lay()
    if self.frame:IsShown() and self.window then self:Place() end
end

--------------------------------------------------------------------------------
-- What the tabs call
--------------------------------------------------------------------------------

--- The item picked (or nil): reads its prices and draws.
function Graph:SetItem(item)
    self.item = item
    self:Refresh()
end

--- The price typed in Price Each:. Moves only your line and price, unless
--- the scale has to change.
function Graph:SetYourPrice(copper)
    copper = type(copper) == "number" and copper > 0 and copper or nil
    if copper == self.your then return end
    self.your = copper
    if not (self.frame and self.frame:IsShown() and self.geo) then return end
    local geo = self:Measure()
    local old = self.geo
    if geo and geo.rangeLo == old.rangeLo and geo.rangeHi == old.rangeHi and geo.yourIn == old.yourIn then
        self.geo = geo
        self:PlaceYour()
    else
        self:Place()
    end
end

function Graph:SetDays(days)
    days = Graph.ViewDays(days)
    if days == self.days then return end
    self.days = days
    ns.DB().sellGraphDays = days
    self:Refresh()
end

--- Draws again a moment after a scan or new listings, if it is up.
function Graph:RefreshSoon()
    ns.Coalesce(self.refreshKey, 0.5, function()
        if self.frame and self.frame:IsVisible() then self:Refresh() end
    end)
end

function Graph:Hide()
    if not self.frame then return end
    self:HoverStop()
    self.frame:Hide()
    self.window, self.geo = nil, nil
end

--- Reads the item's prices for the view picked and draws them. No item or
--- no Tradeskills reader: no line.
function Graph:Refresh()
    if not self.frame then return end
    -- The view picked on the other tab's line counts here too.
    self.days = Graph.ViewDays(ns.DB().sellGraphDays)
    local item = self.item
    local ts = TS()
    if not (item and type(item.itemID) == "number" and ts and ts:HasPriceGraph()) then
        self:Hide()
        return
    end
    local window = ts:PriceWindow(item.itemID, self.days * DAY, item.link)
    if not window then
        self:Hide()
        return
    end
    self.window = window
    self.frame:Show()
    self:Place()
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------

function Graph:PaintTabs()
    for _, tab in ipairs(self.tabs) do
        tab.text:SetText(Graph.ViewWords(tab.days))
        tab:SetWidth(math.max(S(20), tab.text:GetStringWidth() or 0))
        local picked = tab.days == self.days
        tab.text:SetTextColor(Theme.Unpack(picked and "accentHi" or "muted"))
        if picked then
            self.viewBar:ClearAllPoints()
            self.viewBar:SetPoint("RIGHT", tab, "LEFT", -(VIEW_BAR_LEFT - VIEW_BAR), 0)
        end
    end
end

--- The scale for this window and your price.
function Graph:Measure()
    local window = self.window
    if not (window and window.kind) then return nil end
    local points = Graph.Thin(window.points, window.now - window.seconds, window.seconds)
    local lo, hi, rangeLo, rangeHi, yourIn = Graph.Range(window.points, self.your)
    return {
        points = points, lo = lo, hi = hi, rangeLo = rangeLo, rangeHi = rangeHi, yourIn = yourIn,
        from = window.now - window.seconds, seconds = window.seconds, width = self:Width(),
    }
end

local function HideFrom(pool, first)
    for index = first, #pool do
        local piece = pool[index]
        if piece.Hide then
            piece:Hide()
        else
            for _, part in pairs(piece) do part:Hide() end
        end
    end
end

--- Draws the whole line for the window read last.
function Graph:Place()
    if not self.frame then return end
    self:PaintTabs()
    local geo = self:Measure()
    self.geo = geo
    self.placed = nil
    local drawn = geo ~= nil
    self.ring:SetShown(drawn)
    self.dot:SetShown(drawn)
    self.now:SetShown(drawn)
    self.empty:SetShown(not drawn)
    if not drawn then
        HideFrom(self.segments, 1)
        HideFrom(self.dashes, 1)
        self.yours:Hide()
        self:PlaceEmpty()
        return
    end
    self:PlaceLine(geo)
    self:PlaceYour()
end

function Graph:Segment(index)
    local segment = self.segments[index]
    if segment then return segment end
    segment = {
        under = NewLine(self.plot, 1, UNDER, "priceLineUnder"),
        line = NewLine(self.plot, 2, LINE, "priceLine"),
    }
    self.segments[index] = segment
    return segment
end

function Graph:PlaceLine(geo)
    local plot = self.plot
    local placed = {}
    for index, point in ipairs(geo.points) do
        placed[index] = { x = X(geo, point.t), y = Y(geo, point.p), t = point.t, p = point.p, market = point.market }
    end
    self.placed = placed
    local used = 0
    for index = 1, #placed - 1 do
        local a, c = placed[index], placed[index + 1]
        used = index
        local segment = self:Segment(index)
        for _, name in ipairs({ "under", "line" }) do
            local line = segment[name]
            if line then
                line:SetStartPoint("BOTTOMLEFT", plot, a.x, a.y)
                line:SetEndPoint("BOTTOMLEFT", plot, c.x, c.y)
                line:Show()
            end
        end
    end
    HideFrom(self.segments, used + 1)

    -- Now: a light dot in a dark ring, at the end of the line.
    local last = placed[#placed]
    for _, dot in ipairs({ self.ring, self.dot }) do
        dot:ClearAllPoints()
        dot:SetPoint("CENTER", plot, "BOTTOMLEFT", last.x, last.y)
    end
end

--- Your price: the dotted gold line across, then the two prices at the
--- right end, kept apart.
function Graph:PlaceYour()
    local geo = self.geo
    if not geo then return end
    local plot = self.plot
    local width = self:Width()
    local yourY
    local count = 0
    if self.your then
        if geo.yourIn then
            yourY = Y(geo, self.your)
        else
            -- Off the scale: your price runs along the top or bottom edge,
            -- clear of the line's highest or lowest point.
            yourY = self.your > geo.hi and Graph.HEIGHT - EDGE or EDGE
        end
        local x = 0
        while x < width do
            count = count + 1
            local dash = self.dashes[count]
            if not dash then
                dash = plot:CreateTexture(nil, "ARTWORK", nil, 0)
                Glass.Fill(dash, "priceYours")
                dash:SetHeight(DASH_THICK)
                self.dashes[count] = dash
            end
            dash:ClearAllPoints()
            dash:SetPoint("LEFT", plot, "BOTTOMLEFT", x, yourY)
            dash:SetWidth(math.min(DASH, width - x))
            dash:Show()
            x = x + DASH_STEP
        end
    end
    HideFrom(self.dashes, count + 1)

    local last = self.placed and self.placed[#self.placed]
    local nowPrice = last and last.p or geo.hi
    local nowY, yoursAt = Graph.Labels(last and last.y or Y(geo, nowPrice), yourY, nowPrice,
        self.your or 0, PRICE_ROOM, Graph.HEIGHT)
    self.now:SetText(Coins2(nowPrice))
    self.now:ClearAllPoints()
    self.now:SetPoint("LEFT", plot, "BOTTOMRIGHT", PRICE_LEFT, nowY)
    self.yours:SetShown(yoursAt ~= nil)
    if yoursAt then
        self.yours:SetText(Coins2(self.your))
        self.yours:ClearAllPoints()
        self.yours:SetPoint("LEFT", plot, "BOTTOMRIGHT", PRICE_LEFT, yoursAt)
    end
end

--- Tradeskills' own words for a line with nothing to draw yet. It has no
--- 30 day line of its own, so the words for that one are ours.
function Graph:PlaceEmpty()
    local ts = TS()
    local window = self.window
    local key
    if self.days == 30 and not (window and (window.prices or 0) == 1) then
        self.empty:SetText(L["No scans in the last 30 days. Scan the auction house to start the line."])
        return
    end
    if window and (window.prices or 0) == 1 then
        key = "One price so far. Scan again later to draw the line."
    elseif self.days == 7 then
        key = "No scans in the last 7 days. Scan the auction house to start the line."
    else
        key = "No scans in the last 14 days. Scan the auction house to start the line."
    end
    self.empty:SetText(ts and ts:Words(key) or key)
end

--------------------------------------------------------------------------------
-- Hover
--------------------------------------------------------------------------------

function Graph:HoverStart()
    if not self.placed then return end
    self.plot:SetScript("OnUpdate", function() self:HoverMove() end)
    self:HoverMove()
end

function Graph:HoverStop()
    if not self.plot then return end
    self.plot:SetScript("OnUpdate", nil)
    self.hoverIndex = nil
    self.hoverDot:Hide()
    TipHide(self)
end

--- The point nearest the mouse; draws its hover when it changes.
function Graph:HoverMove()
    local placed = self.placed
    if not placed or #placed == 0 then return end
    local cursor = rawget(_G, "GetCursorPosition")
    local ok, cx = pcall(cursor)
    if not ok or type(cx) ~= "number" then return end
    local scale = self.plot:GetEffectiveScale() or 1
    local left = self.plot:GetLeft() or 0
    local x = cx / scale - left
    -- The nearest by x: the points run left to right.
    local lo, hi = 1, #placed
    while hi - lo > 1 do
        local mid = math.floor((lo + hi) / 2)
        if placed[mid].x < x then lo = mid else hi = mid end
    end
    local index = math.abs(placed[lo].x - x) <= math.abs(placed[hi].x - x) and lo or hi
    if index ~= self.hoverIndex then self:DrawHover(index) end
end

--- How many were up in the hour of `t`, or nil when no scan counted them.
function Graph:ListedAt(t)
    local best, gap
    for _, entry in ipairs(self.window and self.window.listed or {}) do
        local d = math.abs(entry.t - t)
        if d < HOUR and (not gap or d < gap) then best, gap = entry.q, d end
    end
    return best
end

--- The words for a point: when, the price, and how many were up.
function Graph:HoverWords(point)
    local when = DayWords(point.t) .. " "
        .. (point.market and tostring(DayNumber(point.t)) or Graph.HourWords(point.t))
    local up = not point.market and self:ListedAt(point.t) or nil
    return when, Glass.Coins(point.p) or "",
        up and (L["Available:"] .. " " .. Big(math.floor(up + 0.5))) or nil
end

function Graph:DrawHover(index)
    local point = self.placed and self.placed[index]
    if not point then return end
    self.hoverIndex = index
    local plot = self.plot
    self.hoverDot:ClearAllPoints()
    self.hoverDot:SetPoint("CENTER", plot, "BOTTOMLEFT", point.x, point.y)
    self.hoverDot:Show()

    local tip = rawget(_G, "GameTooltip")
    if type(tip) ~= "table" then return end
    local when, price, up = self:HoverWords(point)
    tip:SetOwner(plot, "ANCHOR_NONE")
    tip:ClearAllPoints()
    tip:SetPoint("BOTTOM", plot, "BOTTOMLEFT", point.x, Graph.HEIGHT + S(8))
    tip:SetText(when, 1, 1, 1)
    tip:AddLine(price, 1, 1, 1)
    if up then tip:AddLine(up, Theme.Unpack("muted")) end
    tip:Show()
    self.tipOwned = true
end
