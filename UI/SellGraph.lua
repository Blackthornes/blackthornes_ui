--------------------------------------------------------------------------------
-- UI/SellGraph.lua: the price graph under Total on the Sell tab.
--
-- One line: the cheapest price of the item picked over 7, 14 or 30 days,
-- from Tradeskills (its PriceGraph:Window, read in Read/Tradeskills.lua).
-- Red when it fell over that time, green when it rose, gold when it held.
-- Top left: a triangle and how much it moved. Top right: 7 Day, 14 Day and
-- 30 Day, underlined as the window's tabs are. On the right only three
-- prices: the high, the low, and your price on a bronze tag with a dashed
-- gold line across. Faint bars along the bottom: how many were up when a
-- scan saw it. Hover: the day and hour, the price and Available:.
--
-- Without Tradeskills, or one without the reader, there is no graph and the
-- pane looks as it did. Drawn when an item is picked, a view is clicked, a
-- scan ends or new listings come in; typing a price moves only your line
-- unless the scale has to change. Nothing runs on a timer: the mouse is read
-- only while it is over the graph.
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

-- Sizes are the mockup's pixels (Theme.S turns them into game units).
local WIDTH = S(804)            -- the pane less its two sides
local BOTTOM = S(900)           -- where the graph ends on the pane, above Post
local SIDE = S(28)
local HEADER = S(14)            -- the middle of the top line, from the top
local TAB_LINE = S(33)          -- the picked view's underline, from the top
local TAB_GAP = S(30)
local TAB_UNDER = S(4)          -- how far the underline runs past the words
local ARROW = S(19)             -- the triangle's texture (its mark is 14 wide)
local CHANGE_AT = S(22)         -- the percent, right of the triangle
local PLOT_LEFT, PLOT_TOP, PLOT_BOTTOM = S(16), S(52), S(46)
local WELL_TOP, WELL_BOTTOM = S(36), S(36)
local ROOM_TOP, ROOM_BOTTOM = S(10), S(34)  -- the line keeps clear of these
local GUTTER, GUTTER_PAD, GUTTER_TEXT = S(110), S(32), S(22)
local TAG_LEFT, TAG_HEIGHT, TAG_PAD = S(12), S(30), S(10)
local TAG_ROOM = S(32)          -- how far the high and low keep off your tag
local TICK = S(21)              -- the middle of the day names, from the bottom
local SMALL, TABS, CHANGE, PRICE = S(20), S(22), S(25), S(25)
local LINE, EDGE, GLOW = S(3), S(6), S(10)
local DASH, DASH_STEP, DASH_THICK = S(9), S(15), S(2)
local DOT, DOT_RING, HALO = S(10), S(14), S(36)
local HOVER_PAD, HOVER_GAP = S(14), S(16)
local MIN_HEIGHT = S(170)       -- shorter than this, the graph stays hidden

Graph.MAX_POINTS = 170          -- past this, each step keeps its low and high
local BAR_SHARE = 0.30          -- the bars reach this much of the plot
local FILL_ALPHA = 0.20         -- the shade under the line, at the plot's top
local GLOW_ALPHA = 0.16
local HALO_ALPHA = 0.45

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

--- Money in its two largest coins ("12g 35s", "2s 41c"), for the right edge.
local function Coins2(copper)
    if copper >= 10000 then copper = math.floor(copper / 100 + 0.5) * 100 end
    return Glass.Coins(copper) or ""
end

--- Local midnight or noon of the day `back` days before `t`'s day.
local function DayAt(t, back, hour)
    local ok, parts = pcall(date, "*t", t)
    if ok and type(parts) == "table" then
        parts.day = parts.day - back
        parts.hour, parts.min, parts.sec = hour, 0, 0
        parts.isdst = nil
        local done, at = pcall(time, parts)
        if done and type(at) == "number" then return at end
    end
    return t - (t % DAY) - back * DAY + hour * HOUR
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

--- The move from the first price to the last, as a whole percent, and the
--- color it draws in: "good" up 1% or more, "bad" down 1% or more, else
--- "accent" (it held).
function Graph.Change(points)
    local first, last = points[1].p, points[#points].p
    local pct = first > 0 and (last - first) / first * 100 or 0
    if pct >= 1 then return math.floor(pct + 0.5), "good", "up" end
    if pct <= -1 then return math.floor(-pct + 0.5), "bad", "down" end
    return 0, "accent", nil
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

--- Where the day names go, as { t, words }: each day's name in the middle
--- of its part of the span (7 Day, a day with 12 hours or more shown), or
--- every 2 or 5 days at noon back from today with its date (14 and 30 Day).
function Graph.Ticks(days, now)
    local from = now - days * DAY
    local out = {}
    if days <= 7 then
        for back = days + 1, 0, -1 do
            local start, finish = DayAt(now, back, 0), DayAt(now, back - 1, 0)
            local a, b = math.max(start, from), math.min(finish, now)
            if b - a >= 12 * HOUR then
                local mid = a + (b - a) / 2
                out[#out + 1] = { t = mid, words = DayWords(mid) }
            end
        end
        return out
    end
    local every = days <= 14 and 2 or 5
    local first = DayAt(now, 0, 12) <= now and 0 or 1
    for back = first + math.floor(days / every) * every, first, -every do
        local t = DayAt(now, back, 12)
        if t >= from and t <= now then
            out[#out + 1] = { t = t, words = DayWords(t) .. " " .. DayNumber(t) }
        end
    end
    return out
end

--- Which step along the bottom a time falls in: a time on a step's end
--- belongs to that step, so the newest scan stays inside the plot.
function Graph.BarKey(t, from, step)
    return math.max(0, math.ceil((t - from) / step) - 1)
end

--- How many were up for each step along the bottom: { t (the step's
--- middle), q (the average) }, steps of 4 hours on 7 Day and longer on
--- longer views, and the most in any step.
function Graph.Bars(listed, from, seconds)
    local step = math.max(4 * HOUR, seconds / 42)
    local sums, counts, keys = {}, {}, {}
    for _, entry in ipairs(listed or {}) do
        if entry.t >= from then
            local k = Graph.BarKey(entry.t, from, step)
            if not sums[k] then keys[#keys + 1] = k end
            sums[k] = (sums[k] or 0) + entry.q
            counts[k] = (counts[k] or 0) + 1
        end
    end
    table.sort(keys)
    local out, most = {}, 0
    for _, k in ipairs(keys) do
        local q = sums[k] / counts[k]
        if q > most then most = q end
        out[#out + 1] = { key = k, t = from + (k + 0.5) * step, q = q }
    end
    return out, most, step
end

--------------------------------------------------------------------------------
-- Building
--------------------------------------------------------------------------------

local function Disc(parent, sublevel, size)
    local tex = parent:CreateTexture(nil, "OVERLAY", nil, sublevel)
    tex:SetTexture(Theme.Media("disc"))
    tex:SetSize(size, size)
    tex:Hide()
    return tex
end

--- Builds the graph on the Sell pane, hidden. `onDrop` is the pane's own
--- drop, so an item let go over the graph is still picked.
function Graph:Build(pane, onDrop)
    if self.frame then return end
    local db = ns.DB()
    self.days = Graph.ViewDays(db.sellGraphDays)

    local frame = CreateFrame("Frame", nil, pane)
    frame:SetWidth(WIDTH)
    frame:SetHeight(MIN_HEIGHT)
    frame:SetPoint("TOPLEFT", pane, "TOPLEFT", SIDE, -(BOTTOM - MIN_HEIGHT))
    frame:Hide()
    self.frame, self.pane = frame, pane
    local level = frame:GetFrameLevel()

    -- The dark well behind the plot, like the price boxes.
    local well = CreateFrame("Frame", nil, frame)
    well:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -WELL_TOP)
    well:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, WELL_BOTTOM)
    well:SetFrameLevel(level + 1)
    Glass.RoundRect(well, { radius = Theme.sizes.radiusSmall, top = "graphWell", bottom = "graphWell", edge = false })
    self.well = well

    -- Everything else is drawn on one frame over the well.
    local art = CreateFrame("Frame", nil, frame)
    art:SetAllPoints(frame)
    art:SetFrameLevel(level + 2)
    self.art = art

    local plot = CreateFrame("Frame", nil, art)
    plot:SetPoint("TOPLEFT", art, "TOPLEFT", PLOT_LEFT, -PLOT_TOP)
    plot:SetPoint("BOTTOMRIGHT", art, "BOTTOMRIGHT", -GUTTER, PLOT_BOTTOM)
    plot:EnableMouse(true)
    plot:SetScript("OnEnter", function() Graph:HoverStart() end)
    plot:SetScript("OnLeave", function() Graph:HoverStop() end)
    if onDrop then
        plot:SetScript("OnReceiveDrag", onDrop)
        plot:SetScript("OnMouseUp", onDrop)
    end
    self.plot = plot

    -- The move: a triangle and a percent.
    local arrow = art:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture(Theme.Media("arrow_up"))
    arrow:SetSize(ARROW, ARROW)
    arrow:SetPoint("CENTER", art, "TOPLEFT", S(7), -HEADER)
    self.arrow = arrow
    local change = Glass.Text(art, CHANGE, "muted")
    self.change = change

    -- 7 Day, 14 Day and 30 Day, underlined like the window's tabs.
    self.tabs = {}
    for index, days in ipairs(Graph.VIEWS) do
        local tab = CreateFrame("Button", nil, art)
        tab:SetHeight(S(40))
        local text = Glass.Text(tab, TABS, "tab")
        text:SetPoint("CENTER", tab, "CENTER", 0, 0)
        text:SetJustifyH("CENTER")
        tab.text, tab.days = text, days
        tab:SetScript("OnClick", function() Graph:SetDays(days) end)
        tab:SetScript("OnEnter", function(self)
            if Graph.days ~= self.days then self.text:SetTextColor(Theme.Unpack("label")) end
        end)
        tab:SetScript("OnLeave", function() Graph:PaintTabs() end)
        self.tabs[index] = tab
    end
    local underline = art:CreateTexture(nil, "ARTWORK", nil, 4)
    Glass.Fill(underline, "accentHi")
    underline:SetHeight(Theme.sizes.tabLine)
    self.underline = underline
    Glass.LineGlow(art, underline, "accent", S(6), "ARTWORK", 3, Theme.sizes.tabLine)

    -- The bottom of the plot, and faint lines at the high and the low.
    local px = Glass.Pixel(art)
    local base = art:CreateTexture(nil, "BORDER", nil, 2)
    Glass.Fill(base, "graphBase")
    base:SetHeight(px)
    base:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", 0, 0)
    base:SetPoint("BOTTOMRIGHT", plot, "BOTTOMRIGHT", 0, 0)
    self.guides = {}
    for i = 1, 2 do
        local guide = art:CreateTexture(nil, "BORDER", nil, 0)
        Glass.Fill(guide, "graphGuide")
        guide:SetHeight(px)
        guide:Hide()
        self.guides[i] = guide
    end

    -- The now dot, and the hover's line and dot.
    local halo = art:CreateTexture(nil, "OVERLAY", nil, 1)
    halo:SetTexture(Theme.Media("bump"))
    halo:SetSize(HALO, HALO)
    halo:Hide()
    self.halo = halo
    self.nowRing = Disc(art, 2, DOT_RING)
    self.nowDot = Disc(art, 3, DOT)
    local hoverLine = art:CreateTexture(nil, "OVERLAY", nil, 0)
    Glass.Fill(hoverLine, "graphHover")
    hoverLine:SetWidth(px)
    hoverLine:Hide()
    self.hoverLine = hoverLine
    self.hoverRing = Disc(art, 4, DOT_RING)
    self.hoverDot = Disc(art, 5, DOT)
    self.hoverRing:SetVertexColor(Theme.Unpack("graphDot"))
    self.hoverDot:SetVertexColor(Theme.Unpack("text"))
    self.nowRing:SetVertexColor(Theme.Unpack("graphDot"))

    -- The high and the low, and your price on a bronze tag.
    self.high = Glass.Text(art, SMALL, "text")
    self.low = Glass.Text(art, SMALL, "text")
    self.high:SetAlpha(0.9)
    self.low:SetAlpha(0.9)
    local tag = CreateFrame("Frame", nil, art)
    tag:SetFrameLevel(level + 4)
    tag:SetHeight(TAG_HEIGHT)
    Glass.RoundRect(tag, { radius = S(5), top = "bronzeTop", bottom = "bronzeBottom", edge = "bronzeEdge" })
    local shine = tag:CreateTexture(nil, "BORDER", nil, 2)
    Glass.Fill(shine, "bronzeShine")
    shine:SetHeight(px)
    shine:SetPoint("TOPLEFT", tag, "TOPLEFT", S(3), -px)
    shine:SetPoint("TOPRIGHT", tag, "TOPRIGHT", -S(3), -px)
    tag.text = Glass.Text(tag, SMALL, "text")
    tag.text:SetPoint("LEFT", tag, "LEFT", TAG_PAD, 0)
    tag:Hide()
    self.tag = tag

    -- When nothing can be drawn yet: Tradeskills' own words.
    local empty = Glass.Text(art, TABS, "muted")
    empty:SetJustifyH("CENTER")
    empty:SetWordWrap(true)
    empty:Hide()
    self.empty = empty

    -- The hover card.
    local card = CreateFrame("Frame", nil, art)
    card:SetFrameLevel(level + 8)
    Glass.Halo(card, "shadow", S(8), S(6))
    Glass.RoundRect(card, { radius = Theme.sizes.radiusSmall, top = "bodyTop", bottom = "bodyBottom",
        topAlpha = 0.96, bottomAlpha = 0.96, edge = "edge" })
    card.when = Glass.Text(card, SMALL, "muted")
    card.when:SetPoint("TOPLEFT", card, "TOPLEFT", HOVER_PAD, -S(14))
    card.price = Glass.Text(card, PRICE, "text")
    card.price:SetPoint("TOPLEFT", card, "TOPLEFT", HOVER_PAD, -S(42))
    card.up = Glass.Text(card, SMALL, "label")
    card.up:SetPoint("TOPLEFT", card, "TOPLEFT", HOVER_PAD, -S(73))
    card:Hide()
    self.card = card

    self.segments, self.bars, self.dashes, self.ticks = {}, {}, {}, {}
    self.canFill = nil

    local ts = TS()
    if ts and ts.WatchScans then
        ns.Try(ts.WatchScans, ts, function() Graph:RefreshSoon() end)
    end
end

--- 7, 14 or 30 from a saved value; 7 for anything else.
function Graph.ViewDays(value)
    for _, days in ipairs(Graph.VIEWS) do
        if value == days then return days end
    end
    return 7
end

--------------------------------------------------------------------------------
-- What the Sell tab calls
--------------------------------------------------------------------------------

--- Where the graph starts on the pane, `top` units down (under Total). It
--- runs down to just above Post.
function Graph:SetTop(top)
    if not self.frame then return end
    local height = BOTTOM - top
    self.height = height
    self.frame:ClearAllPoints()
    self.frame:SetPoint("TOPLEFT", self.pane or self.frame:GetParent(), "TOPLEFT", SIDE, -top)
    self.frame:SetHeight(math.max(height, 1))
end

--- The item picked (or nil): reads its prices and draws.
function Graph:SetItem(item)
    self.item = item
    self:Refresh()
end

--- The price typed in Price Each:. Moves only your line and tag, unless
--- the scale or the right edge has to change.
function Graph:SetYourPrice(copper)
    copper = type(copper) == "number" and copper > 0 and copper or nil
    if copper == self.your then return end
    self.your = copper
    if not (self.frame and self.frame:IsShown() and self.geo) then return end
    local geo = self:Measure()
    local old = self.geo
    if geo and geo.rangeLo == old.rangeLo and geo.rangeHi == old.rangeHi
        and geo.yourIn == old.yourIn and geo.gutter == old.gutter then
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
    ns.Coalesce("sellGraph.refresh", 0.5, function()
        if Graph.frame and Graph.frame:IsVisible() then Graph:Refresh() end
    end)
end

function Graph:Hide()
    if not self.frame then return end
    self:HoverStop()
    self.frame:Hide()
    self.window, self.geo = nil, nil
end

--- Reads the item's prices for the view picked and draws them. No item,
--- no Tradeskills reader, or too little room: no graph.
function Graph:Refresh()
    if not self.frame then return end
    local item = self.item
    local ts = TS()
    if not (item and type(item.itemID) == "number" and ts and ts:HasPriceGraph())
        or (self.height or 0) < MIN_HEIGHT then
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
    local x = 0
    for index = #self.tabs, 1, -1 do
        local tab = self.tabs[index]
        tab.text:SetText(Graph.ViewWords(tab.days))
        local width = tab.text:GetStringWidth() or 0
        tab:SetWidth(math.max(S(20), width))
        tab:ClearAllPoints()
        tab:SetPoint("RIGHT", self.art, "TOPRIGHT", -x, -HEADER)
        local picked = tab.days == self.days
        tab.text:SetTextColor(Theme.Unpack(picked and "text" or "tab"))
        if picked then
            self.underline:ClearAllPoints()
            self.underline:SetPoint("TOPRIGHT", self.art, "TOPRIGHT", -(x - TAB_UNDER), -TAB_LINE)
            self.underline:SetWidth(width + 2 * TAB_UNDER)
        end
        x = x + width + TAB_GAP
    end
end

--- The scale and the room this window and your price need.
function Graph:Measure()
    local window = self.window
    if not (window and window.kind) then return nil end
    local points = Graph.Thin(window.points, window.now - window.seconds, window.seconds)
    local lo, hi, rangeLo, rangeHi, yourIn = Graph.Range(window.points, self.your)
    -- The right edge is as wide as its widest price needs.
    local tag = self.tag.text
    local gutter = GUTTER
    local widest = 0
    for _, value in ipairs({ lo, hi }) do
        self.low:SetText(Coins2(value))
        widest = math.max(widest, self.low:GetStringWidth() or 0)
    end
    gutter = math.max(gutter, widest + GUTTER_PAD)
    local tagWidth = 0
    if self.your then
        tag:SetText(Coins2(self.your))
        tagWidth = (tag:GetStringWidth() or 0) + 2 * TAG_PAD
        gutter = math.max(gutter, TAG_LEFT + tagWidth + S(4))
    end
    gutter = math.floor(gutter + 0.5)
    local height = self.height or MIN_HEIGHT
    return {
        points = points, lo = lo, hi = hi, rangeLo = rangeLo, rangeHi = rangeHi,
        yourIn = yourIn, gutter = gutter, tagWidth = tagWidth,
        plotW = WIDTH - PLOT_LEFT - gutter, plotH = height - PLOT_TOP - PLOT_BOTTOM,
        from = window.now - window.seconds, seconds = window.seconds,
    }
end

--- Height in the plot (from its bottom) of a price.
local function Y(geo, price)
    local band = geo.plotH - ROOM_TOP - ROOM_BOTTOM
    if geo.rangeHi <= geo.rangeLo then return ROOM_BOTTOM + band / 2 end
    return ROOM_BOTTOM + (price - geo.rangeLo) / (geo.rangeHi - geo.rangeLo) * band
end
Graph.Y = Y

local function X(geo, t)
    local share = (t - geo.from) / geo.seconds
    return math.max(0, math.min(1, share)) * geo.plotW
end
Graph.X = X

--- Whether this client can bend a texture's corner (for the shade under the
--- line). Without it the line is drawn with no shade.
function Graph:CanFill(tex)
    if self.canFill == nil then
        self.canFill = type(tex.SetVertexOffset) == "function"
            and pcall(tex.SetVertexOffset, tex, 1, 0, 0) == true
    end
    return self.canFill
end

local function NewLine(art, sublevel, thickness)
    if type(art.CreateLine) ~= "function" then return nil end
    local ok, line = pcall(art.CreateLine, art, nil, "ARTWORK", nil, sublevel)
    if not ok or not line then return nil end
    line:SetThickness(thickness)
    return line
end

function Graph:Segment(index)
    local segment = self.segments[index]
    if segment then return segment end
    local art = self.art
    segment = {
        fill = art:CreateTexture(nil, "ARTWORK", nil, -6),
        glow = NewLine(art, 1, GLOW),
        edge = NewLine(art, 2, EDGE),
        line = NewLine(art, 3, LINE),
    }
    if segment.glow then pcall(segment.glow.SetBlendMode, segment.glow, "ADD") end
    self.segments[index] = segment
    return segment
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

--- Draws the whole graph for the window read last.
function Graph:Place()
    if not self.frame then return end
    self:PaintTabs()
    local geo = self:Measure()
    self.geo = geo
    self.placed = nil
    local plot = self.plot
    plot:ClearAllPoints()
    plot:SetPoint("TOPLEFT", self.art, "TOPLEFT", PLOT_LEFT, -PLOT_TOP)
    plot:SetPoint("BOTTOMRIGHT", self.art, "BOTTOMRIGHT", -(geo and geo.gutter or GUTTER), PLOT_BOTTOM)

    local drawn = geo ~= nil
    self.arrow:SetShown(false)
    self.change:SetShown(drawn)
    self.high:SetShown(drawn)
    self.low:SetShown(drawn)
    self.halo:SetShown(drawn)
    self.nowRing:SetShown(drawn)
    self.nowDot:SetShown(drawn)
    self.empty:SetShown(not drawn)
    self:HoverStop()
    if not drawn then
        for _, guide in ipairs(self.guides) do guide:Hide() end
        HideFrom(self.segments, 1)
        HideFrom(self.bars, 1)
        HideFrom(self.dashes, 1)
        self.tag:Hide()
        self:PlaceTicks(nil)
        self:PlaceEmpty()
        return
    end

    -- The move, top left.
    local n, key, way = Graph.Change(self.window.points)
    self.lineKey = key
    self.change:SetText(n .. "%")
    self.change:SetTextColor(Theme.Unpack(way and key or "muted"))
    self.change:ClearAllPoints()
    self.change:SetPoint("LEFT", self.art, "TOPLEFT", way and CHANGE_AT or 0, -HEADER)
    if way then
        self.arrow:SetVertexColor(Theme.Unpack(key))
        if way == "up" then self.arrow:SetTexCoord(0, 1, 0, 1) else self.arrow:SetTexCoord(0, 1, 1, 0) end
        self.arrow:Show()
    end

    -- The high and low guides.
    local values = { geo.hi, geo.lo }
    for i, guide in ipairs(self.guides) do
        local y = Y(geo, values[i])
        guide:ClearAllPoints()
        guide:SetPoint("LEFT", plot, "BOTTOMLEFT", 0, y)
        guide:SetPoint("RIGHT", plot, "BOTTOMRIGHT", 0, y)
        guide:SetShown(i == 1 or geo.lo < geo.hi)
    end

    self:PlaceBars(geo)
    self:PlaceLine(geo)
    self:PlaceYour()
    self:PlaceTicks(geo)
end

--- How many were up, as faint bars along the bottom (hourly prices only).
function Graph:PlaceBars(geo)
    local count = 0
    self.barKeys = {}
    if self.window.kind == "hourly" then
        local bars, most, step = Graph.Bars(self.window.listed, geo.from, geo.seconds)
        local width = geo.plotW * step / geo.seconds
        for _, bar in ipairs(bars) do
            if most > 0 and bar.q > 0 then
                count = count + 1
                local tex = self.bars[count]
                if not tex then
                    tex = self.art:CreateTexture(nil, "BORDER", nil, 1)
                    self.bars[count] = tex
                end
                Glass.Fill(tex, "graphBar")
                local x = X(geo, bar.t)
                tex:ClearAllPoints()
                tex:SetPoint("BOTTOMLEFT", self.plot, "BOTTOMLEFT", x - width * 0.34, S(2))
                tex:SetSize(math.max(1, width * 0.68), math.max(1, bar.q / most * geo.plotH * BAR_SHARE))
                tex:Show()
                self.barKeys[count] = bar.key
            end
        end
        self.barStep = step
    end
    HideFrom(self.bars, count + 1)
end

--- The price line: a soft glow, a dark edge and the line, with a shade
--- under it that fades down, and the now dot at its end.
function Graph:PlaceLine(geo)
    local plot, key = self.plot, self.lineKey
    local placed = {}
    for index, point in ipairs(geo.points) do
        placed[index] = { x = X(geo, point.t), y = Y(geo, point.p), t = point.t, p = point.p, market = point.market }
    end
    self.placed = placed
    local r, g, b = Theme.Unpack(key)
    local used = 0
    for index = 1, #placed - 1 do
        local a, c = placed[index], placed[index + 1]
        used = index
        local segment = self:Segment(index)
        for _, name in ipairs({ "glow", "edge", "line" }) do
            local line = segment[name]
            if line then
                line:SetStartPoint("BOTTOMLEFT", plot, a.x, a.y)
                line:SetEndPoint("BOTTOMLEFT", plot, c.x, c.y)
                line:Show()
            end
        end
        if segment.glow then segment.glow:SetColorTexture(r, g, b, GLOW_ALPHA) end
        if segment.edge then segment.edge:SetColorTexture(Theme.Unpack("graphEdge")) end
        if segment.line then segment.line:SetColorTexture(r, g, b, 1) end

        local fill = segment.fill
        if self:CanFill(fill) and c.x - a.x > 0.01 then
            local top = math.max(a.y, c.y)
            local alpha = FILL_ALPHA * (math.min(1, top / geo.plotH)) ^ 1.5
            Glass.Vertical(fill, key, key, alpha, 0)
            fill:ClearAllPoints()
            fill:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", a.x, 0)
            fill:SetSize(c.x - a.x, math.max(0.01, top))
            -- The lower top corner comes down to the line.
            pcall(fill.SetVertexOffset, fill, 1, 0, a.y < c.y and -(c.y - a.y) or 0)
            pcall(fill.SetVertexOffset, fill, 3, 0, c.y < a.y and -(a.y - c.y) or 0)
            fill:Show()
        else
            fill:Hide()
        end
    end
    HideFrom(self.segments, used + 1)

    -- Now: a dot with a soft ring, at the end of the line.
    local last = placed[#placed]
    self.halo:ClearAllPoints()
    self.halo:SetPoint("CENTER", plot, "BOTTOMLEFT", last.x, last.y)
    self.halo:SetVertexColor(r, g, b, HALO_ALPHA)
    for _, dot in ipairs({ self.nowRing, self.nowDot }) do
        dot:ClearAllPoints()
        dot:SetPoint("CENTER", plot, "BOTTOMLEFT", last.x, last.y)
    end
    self.nowDot:SetVertexColor(r, g, b, 1)
end

--- Your price: the dashed line across and the bronze tag, then the high
--- and low kept clear of it.
function Graph:PlaceYour()
    local geo = self.geo
    if not geo then return end
    local plot, tag = self.plot, self.tag
    local yourY
    local count = 0
    if self.your then
        if geo.yourIn then
            yourY = Y(geo, self.your)
            local x = 0
            while x < geo.plotW do
                count = count + 1
                local dash = self.dashes[count]
                if not dash then
                    dash = self.art:CreateTexture(nil, "ARTWORK", nil, -1)
                    Glass.Fill(dash, "graphDash")
                    dash:SetHeight(DASH_THICK)
                    self.dashes[count] = dash
                end
                dash:ClearAllPoints()
                dash:SetPoint("LEFT", plot, "BOTTOMLEFT", x, yourY)
                dash:SetWidth(math.min(DASH, geo.plotW - x))
                dash:Show()
                x = x + DASH_STEP
            end
        else
            -- Off the scale: the tag waits at the top or the bottom.
            yourY = self.your > geo.hi and geo.plotH - TAG_HEIGHT / 2 or TAG_HEIGHT / 2
        end
        tag.text:SetText(Coins2(self.your))
        tag:SetWidth(geo.tagWidth)
        tag:ClearAllPoints()
        tag:SetPoint("LEFT", plot, "BOTTOMRIGHT", TAG_LEFT, yourY)
        tag:Show()
    else
        tag:Hide()
    end
    HideFrom(self.dashes, count + 1)

    -- The high and the low, kept off the tag.
    local highY, lowY = Y(geo, geo.hi), Y(geo, geo.lo)
    if yourY then
        -- Each moves off the tag on its own side of your price, so the
        -- three still read from high to low.
        local function Clear(y, value)
            if math.abs(y - yourY) >= TAG_ROOM then return y end
            if value >= self.your then return yourY + TAG_ROOM end
            return yourY - TAG_ROOM
        end
        highY, lowY = Clear(highY, geo.hi), Clear(lowY, geo.lo)
    end
    self.high:SetText(Coins2(geo.hi))
    self.high:ClearAllPoints()
    self.high:SetPoint("LEFT", plot, "BOTTOMRIGHT", GUTTER_TEXT, highY)
    self.low:SetText(Coins2(geo.lo))
    self.low:ClearAllPoints()
    self.low:SetPoint("LEFT", plot, "BOTTOMRIGHT", GUTTER_TEXT, lowY)
    self.low:SetShown(geo.lo < geo.hi)
end

--- The day names along the bottom.
function Graph:PlaceTicks(geo)
    local count = 0
    if geo then
        local window = self.window
        local days = math.floor(window.seconds / DAY + 0.5)
        for _, tick in ipairs(Graph.Ticks(days, window.now)) do
            count = count + 1
            local text = self.ticks[count]
            if not text then
                text = Glass.Text(self.art, SMALL, "muted")
                text:SetJustifyH("CENTER")
                self.ticks[count] = text
            end
            text:SetText(tick.words)
            local x = PLOT_LEFT + X(geo, tick.t)
            local half = (text:GetStringWidth() or 0) / 2
            text:ClearAllPoints()
            text:SetPoint("CENTER", self.art, "BOTTOMLEFT", x, TICK)
            -- A name that would run off the pane's side is left out.
            text:SetShown(x - half >= -SIDE / 2 and x + half <= WIDTH)
        end
    end
    HideFrom(self.ticks, count + 1)
end

--- Tradeskills' own words for a graph with nothing to draw yet.
function Graph:PlaceEmpty()
    local ts = TS()
    local window = self.window
    local key
    if window and (window.prices or 0) == 1 then
        key = "One price so far. Scan again later to draw the line."
    elseif self.days == 7 then
        key = "No scans in the last 7 days. Scan the auction house to start the line."
    else
        key = "No scans in the last 14 days. Scan the auction house to start the line."
    end
    local plotW = WIDTH - PLOT_LEFT - GUTTER
    self.empty:SetText(ts and ts:Words(key) or key)
    self.empty:SetWidth(plotW)
    self.empty:ClearAllPoints()
    self.empty:SetPoint("CENTER", self.plot, "CENTER", GUTTER / 2, 0)
end

--------------------------------------------------------------------------------
-- Hover
--------------------------------------------------------------------------------

function Graph:HoverStart()
    if not self.placed then return end
    self.plot:SetScript("OnUpdate", function() Graph:HoverMove() end)
    self:HoverMove()
end

function Graph:HoverStop()
    if not self.plot then return end
    self.plot:SetScript("OnUpdate", nil)
    self.hoverIndex = nil
    self.hoverLine:Hide()
    self.hoverRing:Hide()
    self.hoverDot:Hide()
    self.card:Hide()
    for _, bar in ipairs(self.bars) do Glass.Fill(bar, "graphBar") end
end

--- The point nearest the mouse; draws its card when it changes.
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

function Graph:DrawHover(index)
    local point = self.placed[index]
    local geo = self.geo
    if not (point and geo) then return end
    self.hoverIndex = index
    local plot = self.plot

    self.hoverLine:ClearAllPoints()
    self.hoverLine:SetPoint("TOP", plot, "TOPLEFT", point.x, S(6))
    self.hoverLine:SetPoint("BOTTOM", plot, "BOTTOMLEFT", point.x, 0)
    self.hoverLine:Show()
    for _, dot in ipairs({ self.hoverRing, self.hoverDot }) do
        dot:ClearAllPoints()
        dot:SetPoint("CENTER", plot, "BOTTOMLEFT", point.x, point.y)
        dot:Show()
    end

    -- The bar for that time stands out.
    local hot = self.barStep and Graph.BarKey(point.t, geo.from, self.barStep)
    for i, bar in ipairs(self.bars) do
        Glass.Fill(bar, self.barKeys[i] == hot and "graphBarHot" or "graphBar")
    end

    local card = self.card
    local when = DayWords(point.t) .. " "
        .. (point.market and tostring(DayNumber(point.t)) or Graph.HourWords(point.t))
    card.when:SetText(when)
    card.price:SetText(Glass.Coins(point.p) or "")
    local up = not point.market and self:ListedAt(point.t)
    card.up:SetShown(up ~= nil and up ~= false)
    if up then card.up:SetText(L["Available:"] .. " " .. Big(math.floor(up + 0.5))) end
    local width = math.max(card.when:GetStringWidth() or 0, card.price:GetStringWidth() or 0,
        up and card.up:GetStringWidth() or 0) + 2 * HOVER_PAD
    card:SetSize(width, up and S(104) or S(76))
    card:ClearAllPoints()
    local x = point.x + HOVER_GAP
    if x + width > geo.plotW then x = point.x - HOVER_GAP - width end
    card:SetPoint("TOPLEFT", plot, "TOPLEFT", x, S(4))
    card:Show()
end
