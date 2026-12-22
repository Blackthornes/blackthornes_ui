--------------------------------------------------------------------------------
-- UI/AuctionBuyPane.lua: the Buy tab's right side (the new look,
-- 2026-12-15: bui-look-ideas 3-ah-buy-nobars), and the Bids tab's, for the
-- item bid on. One pane that moves to the tab in view (Pane:ShowOn); each
-- tab keeps its own item (AuctionBuying:Use).
--
-- The item picked, big, with its icon framed in its quality, and
-- Tradeskills' value each at the right (only when Tradeskills is loaded).
-- Under them, with Tradeskills, the Sell tab's price line (its own copy,
-- UI/SellGraph.lua), its views ending under "each" (2026-12-17). Under it
-- the same Listed Now list as Sell. For a commodity: its prices
-- (Price Each, Available, the player's own marked Yours); a buy of N lights
-- the rows it takes from. The strip: Quantity: with Max, Total: and Buy
-- Now. For an item: each auction (Buyout, Bid, Time Left), and the strip's
-- Bid: with its Bid button and Buy Now. Each buy or bid is two clicks; the
-- second reads Confirm. Logic/AuctionBuying.lua does the asking and the
-- buying. Over the strip, Tradeskills' warning when a shopping list item
-- costs well over what the list said. With Tradeskills' "Show Percent of
-- Value:" on, each price level and listing shows its percent of the
-- Auction Value.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local Pane = ns.NewModule("AuctionBuyPane")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S
local Buying = ns.AuctionBuying

local function Buy() return ns.AuctionBuy end
local function Window() return ns.AuctionWindow end
local function TS() return ns.Read and ns.Read.Tradeskills end

-- Is the pane in view, on the tab it moved to last?
local function InView() return Buying.tab == Pane.tab and Buying.InView() end

local PCT_WIDTH = S(110)

-- Where things sit, in the mockup's pixels from the pane's top left (the
-- line before it); the strip from the window's foot, as on Sell.
local INNER = S(20)             -- the list and the strip start here
local ICON, ICON_LEFT, ICON_TOP = S(76), S(30), S(18)
local NAME_LEFT, NAME_TOP = S(128), S(34)
local STAR, STAR_GAP = S(30), S(20) -- the star after the name
local VALUE_MID = S(56)         -- Tradeskills' value each, by the name
local GRAPH_TOP = S(118)        -- the price line, a little under the icon
local GRAPH_GAP = S(20)         -- from the line's foot to the rows
local BID_WIDTH, TIME_WIDTH = S(240), S(190)
local WARN_GAP = S(18)

--------------------------------------------------------------------------------
-- Tradeskills' "Show Percent of Value:" on each price level and listing:
-- the price as a percent of the item's Auction Value, green under 90%,
-- white to 110%, red over. Hovering the row shows "Auction Value:".
--------------------------------------------------------------------------------

local function PercentColor(percent)
    if percent < 90 then return "good" end
    if percent > 110 then return "bad" end
    return "text"
end

--- Fills a row's percent cell for `price` against `value`; the row keeps the
--- value for its hover.
local function FillPercent(row, price, value)
    local percent = Pane.percentOn and TS().Percent(price, value) or nil
    row.valueEach = percent and value or nil
    row.cells.pct:SetText(percent and (percent .. "%") or "")
    if percent then row.cells.pct:SetTextColor(Theme.Unpack(PercentColor(percent))) end
end

local function PercentEnter(row)
    local tip = rawget(_G, "GameTooltip")
    if not (tip and row.valueEach) then return end
    tip:SetOwner(row, "ANCHOR_RIGHT")
    local words = TS():Words("Auction Value:")
    if tip.AddDoubleLine then
        tip:AddDoubleLine(words, Glass.Coins(row.valueEach) or "", 1, 0.82, 0, 1, 1, 1)
    else
        tip:AddLine(words .. " " .. (Glass.Coins(row.valueEach) or ""))
    end
    tip:Show()
end

local function PercentLeave(row)
    local tip = rawget(_G, "GameTooltip")
    if tip and row.valueEach then tip:Hide() end
end
local function Big(n)
    local fn = rawget(_G, "BreakUpLargeNumbers")
    if type(fn) == "function" then
        local ok, text = pcall(fn, n)
        if ok then return text end
    end
    return tostring(n)
end

local function TimeLeft(band)
    if type(band) ~= "number" then return "" end
    local words = rawget(_G, "AUCTION_TIME_LEFT" .. (band + 1))
    return type(words) == "string" and words or ""
end

--------------------------------------------------------------------------------
-- Building
--------------------------------------------------------------------------------

local function Strip() return ns.AuctionSell.STRIP end

-- The strip along the pane's foot: a line over it, its blocks' middles
-- at the Sell strip's.
local function NewStrip(view)
    local Sell = ns.AuctionSell
    local strip = CreateFrame("Frame", nil, view)
    strip:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", INNER, -ns.AuctionBuy.SPLIT_FOOT)
    strip:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, -ns.AuctionBuy.SPLIT_FOOT)
    strip:SetHeight(Sell.FOOT_LINE)
    local line = Sell.HLine(strip)
    line:SetPoint("TOPLEFT", strip, "TOPLEFT", 0, 0)
    line:SetPoint("TOPRIGHT", strip, "TOPRIGHT", 0, 0)
    return strip
end

-- A block of the strip: its label over it, `x` in from the strip's left.
local function Place(strip, block, x)
    block:SetPoint("LEFT", strip, "BOTTOMLEFT", x, ns.AuctionSell.MIDDLE)
end

-- Buy Now at the strip's right end, as Post is on Sell.
local function MainButton(strip, label, onClick)
    local k = Strip()
    local button = Glass.Button(strip, label, {
        main = true, width = k.POST_WIDTH, height = k.POST_HEIGHT, size = S(27), onClick = onClick,
    })
    button:SetPoint("RIGHT", strip, "BOTTOMRIGHT", -k.STRIP_PAD, ns.AuctionSell.MIDDLE)
    return button
end

-- The rows of Listed Now under the name (and the price line), down to the
-- strip's line (or to the warning over it).
local function PlaceList(list, view, warn)
    local Sell = ns.AuctionSell
    list:ClearAllPoints()
    list:SetPoint("TOPLEFT", view, "TOPLEFT", INNER, -(Sell.LISTED_TOP + (Pane.lineRoom or 0)))
    if warn and warn:IsShown() then
        list:SetPoint("BOTTOMRIGHT", warn, "TOPRIGHT", 0, WARN_GAP)
    else
        list:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0,
            Sell.FOOT_LINE - ns.AuctionBuy.SPLIT_FOOT + Glass.Px(view, 2))
    end
end

-- Searching, or Nothing found., under the rows as on Sell.
local function NewNote(list)
    local note = Glass.Text(list.body, Z.fontTab, "muted")
    note:SetJustifyH("CENTER")
    note:Hide()
    return note
end

local function DrawNote(note, list, text)
    note:SetText(text or "")
    note:SetShown((text or "") ~= "")
    local drop = #list.data * ns.AuctionSell.LISTED_ROW + ns.AuctionSell.NOTE_DROP
    note:ClearAllPoints()
    note:SetPoint("TOPLEFT", list.body, "TOPLEFT", 0, -drop)
    note:SetPoint("TOPRIGHT", list.body, "TOPRIGHT", 0, -drop)
end

--- The item picked, big: its icon in its quality's edge and its name, at
--- the top of `pane`.
function Pane.NewHead(pane)
    local head = {}
    local holder = CreateFrame("Frame", nil, pane)
    holder:SetSize(ICON, ICON)
    holder:SetPoint("TOPLEFT", pane, "TOPLEFT", ICON_LEFT, -ICON_TOP)
    local icon = holder:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", holder, "TOPLEFT", Glass.Pixel(holder), -Glass.Pixel(holder))
    icon:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -Glass.Pixel(holder), Glass.Pixel(holder))
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    head.holder, head.icon, head.iconEdge = holder, icon, Glass.IconEdges(holder)
    local name = Glass.Text(pane, Z.fontItem, "text")
    name:SetPoint("TOPLEFT", pane, "TOPLEFT", NAME_LEFT, -NAME_TOP)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(true)
    head.name = name
    return head
end

--- Puts an item on a head, its name in `width`.
function Pane.FillHead(head, item)
    head.icon:SetTexture(item.icon)
    head.iconEdge:SetQuality(item.quality)
    head.name:SetText(item.name or "")
    local r, g, b = Theme.QualityColor(item.quality or 1)
    if r then head.name:SetTextColor(r, g, b) else head.name:SetTextColor(Theme.Unpack("text")) end
end

--- The room a head's name has, `taken` of the pane's width used at its
--- right. A name too long for one line wraps a size smaller, so its two
--- lines stay clear of the headings under it. Gives back how far it runs.
function Pane.FitHead(head, pane, taken)
    local name = head.name
    local width = math.max(S(200), (pane:GetWidth() or 0) - NAME_LEFT - Strip().STRIP_PAD - (taken or 0))
    name:SetWidth(width)
    Theme.Font(name, Z.fontItem)
    local measure = name.GetUnboundedStringWidth or name.GetStringWidth
    local function Full()
        local ok, full = pcall(measure, name)
        return ok and tonumber(full) or 0
    end
    local full = Full()
    if full > width then
        Theme.Font(name, Z.fontTab)
        full = Full()
    end
    return math.min(full, width)
end

--- Moves the pane to `slot` on the tab `tab` (a frame that is all its own),
--- with that tab's item as it was left.
Pane.typedBids = {}
function Pane:ShowOn(tab, slot)
    local old, typed = self.tab, self.bidMoney and self.bidMoney:GetCopper()
    self.tab, self.slot = tab, slot
    Buying:Use(tab)
    if not self.pane then self:Build(slot) end
    if old ~= tab then
        if old then self.typedBids[old] = typed end
        self.bidMoney:SetCopper(self.typedBids[tab] or 0)
        self.pane:SetParent(slot)
        self.pane:ClearAllPoints()
        self.pane:SetAllPoints(slot)
    end
    self:NextBid()
    self:Draw()
    -- A scan, or a view picked on Sell, while the pane was away.
    if self.graph.item then self.graph:Refresh() end
end

--- Its tab goes out of view.
function Pane:Leave()
    Buying:Cancel()
    if self.graph then self.graph:HoverStop() end
end

function Pane:Build(slot)
    local pane = CreateFrame("Frame", nil, slot)
    pane:SetAllPoints(slot)
    self.pane = pane

    local head = Pane.NewHead(pane)
    self.head = head
    self.holder, self.icon, self.iconEdge, self.name = head.holder, head.icon, head.iconEdge, head.name
    local name = self.name

    -- The star after it: a click makes the item a favorite, or takes it out.
    -- It hears clicks a little past its points.
    local star = CreateFrame("Button", nil, pane)
    star:SetSize(STAR + S(16), STAR + S(16))
    star:SetScript("OnClick", function()
        local item = Buying.item
        if item then ns.AuctionSearch:ToggleFavorite(item.itemKey) end
    end)
    local mark = star:CreateTexture(nil, "ARTWORK")
    mark:SetSize(STAR, STAR)
    mark:SetPoint("CENTER", star, "CENTER", 0, 0)
    star.mark = mark
    star:SetScript("OnEnter", function(self) self.over = true; Pane:DrawStar() end)
    star:SetScript("OnLeave", function(self) self.over = false; Pane:DrawStar() end)
    self.star = star

    -- Tradeskills' value each, at the right of the name.
    local value = CreateFrame("Frame", nil, pane)
    value:SetSize(1, Z.fontRow)
    value:SetPoint("RIGHT", pane, "TOPRIGHT", -Strip().STRIP_PAD, -VALUE_MID)
    local valueText = Glass.Text(value, Z.fontRow, "text")
    valueText:SetPoint("RIGHT", value, "RIGHT", 0, 0)
    valueText:SetJustifyH("RIGHT")
    local valueLabel = Glass.Text(value, Z.fontHeading, "label")
    valueLabel:SetPoint("RIGHT", valueText, "LEFT", -S(14), 0)
    valueLabel:SetText(L["Value:"])
    value:Hide()
    self.valueRow, self.value, self.valueLabel = value, valueText, valueLabel

    -- Tradeskills' price line under the icon: Sell's line, its own copy.
    local graph = ns.SellGraph:New("buyGraph.refresh")
    graph:Build(pane)
    graph.frame:SetPoint("TOPLEFT", pane, "TOPLEFT", ICON_LEFT, -GRAPH_TOP)
    self.graph = graph
    self.lineRoom = self:LineRoom()

    self:BuildCommodity(pane)
    self:BuildItem(pane)
end

--- The price line's room over the rows: kept whenever Tradeskills can
--- draw it, so the rows don't jump while it reads.
function Pane:LineRoom()
    local ts = TS()
    if not (ts and ts:HasPriceGraph()) then return 0 end
    return ns.SellGraph.HEIGHT + GRAPH_GAP
end

--- How many the quantity takes from this price row: none, some or all.
function Pane.TakenFrom(data)
    local left = Buying.quantity or 0
    for _, row in ipairs(Buying:Rows()) do
        if left <= 0 then return 0 end
        local can = row.mine and 0 or Buying.BuyableOf(row)
        if row == data then return math.min(left, can) end
        left = left - can
    end
    return 0
end

-- Price Each in coin columns, the percent, Available in gold on a row the
-- quantity takes from ("17 of 188" when it takes only part), and Yours.
local function FillPrice(row, data)
    ns.AuctionSell.FillListed(row, data)
    FillPercent(row, data.price, Pane.valueEach)
    local count = row.cells.count
    count:SetWordWrap(false)
    Theme.Font(count, Z.fontRow)
    if not row.isPicked then return end
    count:SetTextColor(Theme.Unpack("accentHi"))
    local taken = Pane.TakenFrom(data)
    if taken > 0 and taken < (data.count or 0) then
        count:SetText(L.Format("%s of %s", Big(taken), Big(data.count)))
        -- Long numbers on both sides drop a size rather than wrap or cut.
        local room = count:GetWidth() or 0
        if room > 0 and (count:GetStringWidth() or 0) > room then Theme.Font(count, Z.fontSmall) end
    end
end

function Pane:BuildCommodity(pane)
    local view = CreateFrame("Frame", nil, pane)
    view:SetAllPoints(pane)
    self.commodity = view

    local list = ns.AuctionSell.NewListed(view, {
        extra = { { key = "pct", label = "", width = PCT_WIDTH, align = "RIGHT" } },
        clip = false,
        onEnter = PercentEnter,
        onLeave = PercentLeave,
        fill = FillPrice,
        onClick = function(row, data)
            if data.mine then return end
            local index
            for i, other in ipairs(Buying:Rows()) do
                if other == data then index = i end
            end
            if index then Pane:SetQuantity(Buying:QuantityTo(index)) end
        end,
        onScrollEnd = function() Buying:More() end,
    })
    list:SetPicked(function(data)
        -- The rows the quantity takes from.
        local left = Buying.quantity
        for _, row in ipairs(Buying:Rows()) do
            if left <= 0 then return false end
            if row == data then return not row.mine end
            if not row.mine then left = left - Buying.BuyableOf(row) end
        end
        return false
    end)
    self.prices = list
    self.pricesNote = NewNote(list)

    local k = Strip()
    local strip = NewStrip(view)
    self.commodityStrip = strip

    -- Quantity: with Max.
    local quantity = ns.AuctionSell.Block(strip, L["Quantity:"])
    local box = Glass.Input(quantity, { numeric = true, width = k.QUANTITY_BOX, height = k.BOX_HEIGHT, size = Z.fontRow })
    box:SetPoint("LEFT", quantity, "LEFT", 0, 0)
    box:SetMaxLetters(6)
    box:SetScript("OnTextChanged", function(self, byPlayer)
        if byPlayer then
            Buying:SetQuantity(tonumber(self:GetText()) or 0)
            Pane.typedQuantity = Buying.quantity
            Pane:DrawCommodity()
        end
    end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    local max = Glass.Button(quantity, L["Max"], {
        width = k.MAX_WIDTH, height = k.MAX_HEIGHT,
        onClick = function()
            Pane:SetQuantity(Buying:MostFor(tonumber(ns.CallGlobal("GetMoney")) or 0))
        end,
    })
    max:SetPoint("LEFT", box, "RIGHT", k.MAX_GAP, 0)
    quantity:SetWidth(k.QUANTITY_BOX + k.MAX_GAP + k.MAX_WIDTH)
    Place(strip, quantity, k.STRIP_PAD)
    self.quantityRow, self.quantityBox, self.maxButton = quantity, box, max

    local buy = MainButton(strip, L["Buy Now"], function() Buying:BuyNow() end)
    self.buyButton = buy

    -- Total: by Buy Now, large.
    self.totalRow = ns.AuctionSell.NewTotal(strip, buy)
    self.total = self.totalRow.text

    -- Tradeskills' warning when a shopping list item costs well over what
    -- the list said, over the strip.
    local warn = Glass.Text(view, Z.fontSmall, "warn")
    warn:SetPoint("BOTTOMLEFT", strip, "TOPLEFT", 0, WARN_GAP)
    warn:SetPoint("BOTTOMRIGHT", strip, "TOPRIGHT", -k.STRIP_PAD, WARN_GAP)
    warn:SetJustifyH("LEFT")
    warn:SetWordWrap(true)
    warn:Hide()
    self.warn = warn
    PlaceList(list, view, warn)
end

--- Tradeskills' words for a costly buy, the sums in coin colors.
function Pane.WarnText(quantity, warning)
    local ts = TS()
    local words = ts and ts:Format("Buying %d costs %s. The shopping list expected %s, so that's %s more (%d%% over).",
        quantity, "\001", "\002", "\003", warning.percent)
    if type(words) ~= "string" then return nil end
    local sums = { ["\001"] = warning.live, ["\002"] = warning.estimate, ["\003"] = warning.more }
    local out = {}
    local at = 1
    while true do
        local from, to, mark = words:find("([\001\002\003])", at)
        local text = words:sub(at, (from or 0) - 1)
        if text ~= "" then out[#out + 1] = Theme.Paint("warn", text) end
        if not from then break end
        out[#out + 1] = Glass.Coins(sums[mark]) or ""
        at = to + 1
    end
    return table.concat(out)
end

-- Buyout and Bid in coin columns, as Price Each is, less the columns no
-- row uses (Sell.CoinTrim).
local COIN_COLUMN = S(72)

local function MakeAuction(row)
    row.bidCoins = ns.AuctionSell.NewCoins(row)
end

--- What bidding or paying `amount` on a listing takes from your gold.
function Pane.Cost(data, amount)
    return Buying.Cost(data, amount, data.mineBid)
end

-- One listing: its buyout (per item when it holds a stack; a listing with
-- its own link, a random suffix, has its own value), the percent, the
-- bid, the time left and Yours or Your Bid.
local function FillAuction(row, data)
    row.cells.price:SetText("")
    row.coinInset, row.coinColumn = -(Pane.buyoutTrim or 0) * COIN_COLUMN, COIN_COLUMN
    -- The one picked is red when it costs more than you have.
    local short = row.isPicked and not Buying.CanPay(Pane.Cost(data, data.buyout))
    ns.AuctionSell.FillCoins(row, data.buyout, short and "bad" or nil)
    for _, tex in ipairs(row.glow) do tex:Hide() end
    row.before:Hide()
    local each = data.buyout and data.buyout > 0 and Buying.item
        and TS():UnitPrice(Buying.item.itemID, data.buyout, data.count or 1) or nil
    local value = Pane.percentOn and Buying.item
        and (data.link and TS():AuctionValue(Buying.item.itemID, data.link) or Pane.valueEach) or nil
    FillPercent(row, each, value)
    row.cells.bid:SetText("")
    ns.AuctionSell.CoinsIn(row.bidCoins, row.cells.bid, data.bid or data.minBid, Pane.bidTrim)
    row.cells.time:SetText(TimeLeft(data.timeLeft))
    row.cells.time:SetTextColor(Theme.Unpack("muted"))
    local words = row.cells.words
    words:SetWordWrap(false)
    words:SetText(data.mine and L["Yours"] or (data.mineBid and L["Your Bid"] or ""))
    words:SetTextColor(Theme.Unpack("muted"))
end

function Pane:BuildItem(pane)
    local view = CreateFrame("Frame", nil, pane)
    view:SetAllPoints(pane)
    self.item = view

    local list = ns.AuctionSell.NewListed(view, {
        priceLabel = L["Buyout"],
        extra = { { key = "pct", label = "", width = PCT_WIDTH, align = "RIGHT" } },
        columns = {
            { key = "bid", label = L["Bid"], width = BID_WIDTH, align = "RIGHT" },
            { key = "time", label = L["Time Left"], width = TIME_WIDTH, align = "RIGHT" },
            { key = "gap", label = "", width = S(20) },
            { key = "words", label = "" },
        },
        clip = false,
        make = MakeAuction,
        onEnter = PercentEnter,
        onLeave = PercentLeave,
        fill = FillAuction,
        onClick = function(row, data)
            if data.mine then return end
            Buying:Pick(data.auctionID)
            Pane:FillBid()
        end,
        onScrollEnd = function() Buying:More() end,
    })
    list:SetPicked(function(data) return data.auctionID == Buying.picked end)
    self.auctions = list
    self.auctionsNote = NewNote(list)

    local k = Strip()
    local strip = NewStrip(view)
    self.itemStrip = strip

    -- Bid: in gold, silver and copper, then its Bid button.
    local bidRow = ns.AuctionSell.Block(strip, L["Bid:"])
    local money = Glass.MoneyInput(bidRow, k.MONEY)
    money:SetPoint("LEFT", bidRow, "LEFT", 0, 0)
    money.OnChange = function()
        if Buying.armed == "bid" then Buying:Cancel() end
        Pane:DrawItem()
    end
    self.bidMoney = money
    local bid = Glass.Button(bidRow, L["Bid"], {
        height = k.MAX_HEIGHT,
        onClick = function()
            -- Sent, not only armed: the boxes are free for the next bid.
            if Buying:Bid("bid", Pane.bidMoney:GetCopper()) and not Buying.armed then Pane.bidMoney:ClearFocus() end
        end,
    })
    bid:SetPoint("LEFT", money, "RIGHT", k.MAX_GAP, 0)
    -- As wide as its longer word, so Confirm doesn't move it.
    bid.fixedWidth = math.max(bid:GetWidth() or 0, Pane.ButtonWidth(bid, L["Confirm"]))
    bid:SetLabel(L["Bid"])
    bidRow:SetWidth(money:GetWidth() + k.MAX_GAP + bid:GetWidth())
    Place(strip, bidRow, k.STRIP_PAD)
    self.bidRow, self.bidButton = bidRow, bid

    self.buyoutButton = MainButton(strip, L["Buy Now"], function() Buying:Bid("buyout") end)
    PlaceList(list, view)
end

--- How wide a button is with `words` on it.
function Pane.ButtonWidth(button, words)
    local old = button.label:GetText()
    button.label:SetText(words)
    local width = (button.label:GetStringWidth() or 0) + 2 * Z.buttonPad
    button.label:SetText(old)
    return math.max(width, Z.button)
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------

function Pane:SetQuantity(n)
    Buying:SetQuantity(n)
    if self.quantityBox then self.quantityBox:SetText(tostring(Buying.quantity)) end
    self:DrawCommodity()
end

--- The bid boxes start at the lowest bid the game takes.
function Pane:FillBid()
    local row = Buying:PickedRow()
    if self.bidMoney then self.bidMoney:SetCopper(row and (row.minBid or row.bid) or 0) end
    self:DrawItem()
end

--- After a bid the boxes go on to the next one the game takes, once it is
--- known. A bid the player has typed or is typing since stays as it is.
function Pane:NextBid()
    local row = Buying:PickedRow()
    local sent = row and Buying.sentBids[row.auctionID]
    if not (sent and self.bidMoney and (row.minBid or 0) > sent.amount) then return end
    local now = self.bidMoney:GetCopper()
    if self.bidMoney:HasFocus() or (now ~= 0 and now ~= sent.amount and now ~= sent.filled) then
        Buying.sentBids[row.auctionID] = nil
    elseif now ~= row.minBid then
        sent.filled = row.minBid
        -- A Confirm was for the amount before.
        if Buying.armed == "bid" then Buying:Cancel() end
        self.bidMoney:SetCopper(row.minBid)
    end
end

--- Works out whether the percent shows, and the item's Auction Value.
function Pane:UpdatePercent(list)
    local ts = TS()
    local item = Buying.item
    self.percentOn = ts ~= nil and ts:PercentOn() == true and item ~= nil
    self.valueEach = self.percentOn and ts:AuctionValue(item.itemID) or nil
    list:ShowColumn("pct", self.percentOn)
end

function Pane:DrawCommodity()
    if not self.prices then return end
    self:UpdatePercent(self.prices)
    self.prices:SetData(Buying:Rows())
    local box = self.quantityBox
    if box then
        -- A box with the keyboard keeps what is being typed; any other
        -- change (a price row clicked, a new item, a buy) is written in, so
        -- the box always shows the number Buy Now uses.
        local typing = box.HasFocus and box:HasFocus() and self.typedQuantity == Buying.quantity
        if not typing then
            if box.HasFocus and box:HasFocus() then box:ClearFocus() end
            box:SetText(Buying.quantity > 0 and tostring(Buying.quantity) or "")
        end
    end
    local total, enough = Buying:Total()
    local quote = Buying.quote
    if Buying.armed == "confirm" and quote and quote.total then total = quote.total end
    -- More than you have: Total in red, and Buy Now grey.
    local pays = Buying.quantity <= 0 or Buying.CanPay(total)
    self.total:SetText(Buying.quantity > 0
        and (Glass.Coins(total, ns.AuctionSell.TOTAL_COIN, not pays and "bad" or nil) or "") or "")
    self.totalRow:Fit()

    local ts = TS()
    local warning = ts and Buying.item and Buying.quantity > 0 and total and total > 0
        and ts:BuyWarning(Buying.item.itemID, Buying.quantity, total) or nil
    local words = warning and Pane.WarnText(Buying.quantity, warning)
    self.warn:SetText(words or "")
    if self.warn:IsShown() ~= (words ~= nil) then
        self.warn:SetShown(words ~= nil)
        PlaceList(self.prices, self.commodity, self.warn)
    end
    DrawNote(self.pricesNote, self.prices, self:ListNote())

    local button = self.buyButton
    local armed = Buying.armed
    button:SetLabel(armed == "confirm" and L["Confirm"] or L["Buy Now"])
    -- While the game's answer is on its way it is grey, and hears the clicks.
    local can = pays and (armed ~= nil or (Buying.quantity > 0 and enough))
    button:SetWaiting(Buying:Held())
    if can then button:Enable() else button:Disable() end
end

function Pane:DrawItem()
    if not self.auctions then return end
    self:UpdatePercent(self.auctions)
    local rows = Buying:Rows()
    local Trim = ns.AuctionSell.CoinTrim
    self.buyoutTrim, self.bidTrim = Trim(rows, "buyout"), Trim(rows, "bid", "minBid")
    self.auctions:SetData(rows)
    DrawNote(self.auctionsNote, self.auctions, self:ListNote())
    local row = Buying:PickedRow()
    local armed = Buying.armed
    self.bidButton:SetLabel(armed == "bid" and L["Confirm"] or L["Bid"])
    self.buyoutButton:SetLabel(armed == "buyout" and L["Confirm"] or L["Buy Now"])
    self.bidButton:SetWaiting(armed == "bid" and Buying:Held())
    self.buyoutButton:SetWaiting(armed == "buyout" and Buying:Held())
    local amount = self.bidMoney:GetCopper() or 0
    local canBid = row ~= nil and not row.mine and amount > 0
    local canBuy = row ~= nil and not row.mine and (row.buyout or 0) > 0
    local short = canBid and not Buying.CanPay(Pane.Cost(row, amount))
    self.bidMoney:SetBad(short)
    canBid = canBid and not short
    canBuy = canBuy and Buying.CanPay(Pane.Cost(row, row.buyout))
    if canBid then self.bidButton:Enable() else self.bidButton:Disable() end
    if canBuy then self.buyoutButton:Enable() else self.buyoutButton:Disable() end
end

--- Searching while the auctions are asked for, Nothing found. when none
--- came back.
function Pane:ListNote()
    if Buying.state == "waiting" then return L["Searching"] end
    if Buying.state == "done" and #(Buying:Rows() or {}) == 0 then return L["Nothing found."] end
    return nil
end

--- Tradeskills' value each, at the right of the name; the name wraps
--- short of it.
function Pane:DrawValue()
    local ts = TS()
    local item = Buying.item
    local each = ts and ts:Present() and item and ts:Price(item.itemID) or nil
    self.valueRow:SetShown(each ~= nil)
    local taken = STAR_GAP + STAR
    if each then
        self.value:SetText((Glass.Coins(each) or "") .. " " .. Theme.Paint("muted", L["each"]))
        taken = taken + (self.value:GetStringWidth() or 0) + S(14)
            + (self.valueLabel:GetStringWidth() or 0) + S(40)
    end
    local ends = Pane.FitHead(self.head, self.pane, taken)
    self.star:ClearAllPoints()
    self.star:SetPoint("CENTER", self.name, "LEFT", ends + STAR_GAP + STAR / 2, 0)
end

--- The star: gold for a favorite, an outline for the rest, lighter under
--- the mouse.
function Pane:DrawStar()
    local item = Buying.item
    if not (self.star and item) then return end
    local on = ns.AuctionSearch:IsFavorite(item.itemKey)
    Glass.Art(self.star.mark, on and "star_fill" or "star", on and "accentHi" or (self.star.over and "text" or "muted"))
end

function Pane:Draw()
    if not self.pane then return end
    local item = Buying.item
    local shown = item ~= nil
    -- Nothing picked: the pane and its line stand back, and the results'
    -- words have the room (Buy:DrawNote).
    self.slot:SetShown(shown)
    self.pane:SetShown(shown)
    self.holder:SetShown(shown)
    self.name:SetShown(shown)
    self.star:SetShown(shown and type(item.itemKey) == "table")
    self.commodity:SetShown(shown and item.commodity == true)
    self.item:SetShown(shown and item.commodity ~= true)
    if self.tab == "buy" then Buy():DrawNote() end
    if not shown then return end
    Pane.FillHead(self.head, item)
    self:DrawValue()
    self:DrawStar()
    self:DrawLine()
    self:DrawGoods()
end

--- The item's prices or listings, and the buttons under them.
function Pane:DrawGoods()
    if Buying.item.commodity then self:DrawCommodity() else self:DrawItem() end
end

--- The link a random suffix ("of the Monkey") needs, from its auctions;
--- false while they haven't come. nil for anything else.
local function SuffixLink(item)
    local key = item.itemKey
    local suffix = type(key) == "table" and tonumber(key.itemSuffix) or 0
    if item.commodity or not suffix or suffix == 0 then return nil end
    for _, row in ipairs(Buying:Rows() or {}) do
        if type(row.link) == "string" then return row.link end
    end
    return false
end

--- The price line for the item picked, its views ending under "each". It
--- reads Tradeskills only when the item (or its link) changes; a scan or
--- new listings draw it again a moment later (Pane:OnLoad).
function Pane:DrawLine()
    local graph = self.graph
    local room = self:LineRoom()
    if room ~= self.lineRoom then
        self.lineRoom = room
        PlaceList(self.prices, self.commodity, self.warn)
        PlaceList(self.auctions, self.item)
    end
    local fit = (self.pane:GetWidth() or 0) - ICON_LEFT - Strip().STRIP_PAD
    if fit ~= self.lineFit then
        self.lineFit = fit
        graph:Fit(fit)
    end
    local item = Buying.item
    local link = item and SuffixLink(item)
    if item == self.lineItem and link == self.lineLink then return end
    self.lineItem, self.lineLink = item, link
    if link == false then
        graph:SetItem(nil)
    else
        graph:SetItem(item and { itemID = item.itemID, link = link } or nil)
    end
end

--- Shows `data`'s auctions. `known`: a listing of it we have already (the
--- player's bid), picked and ready to bid on at once.
function Pane:Pick(data, known)
    Buying:Load(data, known)
    if self.bidMoney then self.bidMoney:Clear() end
    if known then self:FillBid() end
    self:Draw()
end

function Pane:OnLoad()
    local buy = Buy()
    buy.OnPick = function(data) Pane:Pick(data) end
    buy.OnFavorites = function() Pane:DrawStar() end
    buy.OnHidden = function() Pane:Leave() end
    buy.OnShown = function() Pane:ShowOn("buy", buy.pane) end
    ns.OnAuctionHouseClosed(function() Pane.typedBids = {} end)
    Buying.OnChange = function(what)
        if not InView() then return end
        if what == "rows" and Buying.item and not Buying.item.commodity and Buying.picked == nil then
            if Pane.bidMoney then Pane.bidMoney:Clear() end
        end
        if what == "rows" then Pane:NextBid() end
        Pane:Draw()
        -- Listings that came in may be new prices on the line.
        if what == "rows" and Pane.graph and Buying.state == "done" then Pane.graph:RefreshSoon() end
    end
    -- Gold came or went: what you can pay for changed.
    Window():On("PLAYER_MONEY", function()
        ns.Coalesce("auctionBuy.money", 0.1, function()
            if InView() and Buying.item then Pane:DrawGoods() end
        end)
    end)
    -- Tradeskills' "Show Percent of Value:" turned on or off.
    ns.RegisterEvent("AUCTION_HOUSE_SHOW", function()
        local ts = TS()
        if ts and ts.WatchConfig then ns.Try(ts.WatchConfig, ts, Pane.ConfigChanged) end
    end)
end

function Pane.ConfigChanged()
    if InView() and Buying.item then Pane:Draw() end
end
