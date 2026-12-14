--------------------------------------------------------------------------------
-- UI/AuctionBuyPane.lua: the Buy tab's right side (mockup 11's pane).
--
-- The item picked, big, with its icon. For a commodity: its prices (Price
-- Each, Available, the player's own marked Yours), Quantity:, Total:,
-- Value: (Tradeskills' value each, only when Tradeskills is loaded) and Buy
-- Now. For an item: each auction (Buyout, Bid, Time Left), Bid: and the Bid
-- and Buy Now buttons. Each buy or bid is two clicks; the second reads
-- Confirm. Logic/AuctionBuying.lua does the asking and the buying. Over
-- Buy Now, Tradeskills' warning when a shopping list item costs well over
-- what the list said. With Tradeskills' "Show Percent of Value:" on, each
-- price level and listing shows its percent of the Auction Value.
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

local LABEL_WIDTH = S(210)
local PCT_WIDTH = S(110)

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
local FORM_TOP = S(470)
local FORM_STEP = S(78)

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

-- A form row: its label on the left, its value from LABEL_WIDTH on. Its
-- height is its value's (a box, or a line of words), as the mockup lays
-- each row out from its top.
local function FormRow(parent, y, label, height)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(height or Z.input)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", S(28), -y)
    row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -S(28), -y)
    local text = Glass.Text(row, Z.fontRow, "label")
    text:SetPoint("LEFT", row, "LEFT", 0, 0)
    text:SetWidth(LABEL_WIDTH - S(12))
    text:SetWordWrap(true)
    text:SetText(label)
    row.label = text
    return row
end

--------------------------------------------------------------------------------
-- Building
--------------------------------------------------------------------------------

function Pane:Build(pane)
    self.pane = pane

    local holder = CreateFrame("Frame", nil, pane)
    holder:SetSize(S(80), S(80))
    holder:SetPoint("TOPLEFT", pane, "TOPLEFT", S(28), -S(26))
    local icon = holder:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", holder, "TOPLEFT", Glass.Pixel(holder), -Glass.Pixel(holder))
    icon:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -Glass.Pixel(holder), Glass.Pixel(holder))
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        Glass.Line(holder, side, "iconEdge", "OVERLAY")
    end
    self.holder, self.icon = holder, icon
    local name = Glass.Text(pane, Z.fontItem, "text")
    name:SetPoint("LEFT", holder, "RIGHT", S(20), 0)
    name:SetWidth(S(930) - S(28) - S(80) - S(20) - S(28))
    name:SetWordWrap(true)
    self.name = name

    self:BuildCommodity(pane)
    self:BuildItem(pane)
    self:Draw()
end

function Pane:BuildCommodity(pane)
    local view = CreateFrame("Frame", nil, pane)
    view:SetAllPoints(pane)
    self.commodity = view

    local list = Glass.List(view, {
        columns = {
            { key = "price", label = L["Price Each"], width = S(300) },
            { key = "pct", label = "", width = PCT_WIDTH },
            { key = "mine", label = "", align = "RIGHT" },
            { key = "count", label = L["Available"], width = S(200), align = "RIGHT" },
        },
        onEnter = PercentEnter,
        onLeave = PercentLeave,
        fill = function(row, data)
            row.cells.price:SetText(Glass.Coins(data.price) or "")
            FillPercent(row, data.price, Pane.valueEach)
            row.cells.mine:SetText((data.mine or (data.mineCount or 0) > 0) and L["Yours"] or "")
            row.cells.mine:SetTextColor(Theme.Unpack("accentHi"))
            row.cells.count:SetText(Big(data.count or 0))
        end,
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
    list:SetPoint("TOPLEFT", view, "TOPLEFT", S(16), -S(130))
    list:SetPoint("TOPRIGHT", view, "TOPRIGHT", -S(16), -S(130))
    list:SetHeight(S(320))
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

    local quantity = FormRow(view, FORM_TOP, L["Quantity:"])
    local box = Glass.Input(quantity, { numeric = true, width = S(170) })
    box:SetPoint("LEFT", quantity, "LEFT", LABEL_WIDTH, 0)
    box:SetMaxLetters(6)
    box:SetScript("OnTextChanged", function(self, byPlayer)
        if byPlayer then
            Buying:SetQuantity(tonumber(self:GetText()) or 0)
            Pane.typedQuantity = Buying.quantity
            Pane:DrawCommodity()
        end
    end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    self.quantityBox = box

    local total = FormRow(view, FORM_TOP + FORM_STEP, L["Total:"], S(36))
    local totalText = Glass.Text(total, S(30), "text")
    totalText:SetPoint("LEFT", total, "LEFT", LABEL_WIDTH, 0)
    self.total = totalText

    local value = FormRow(view, FORM_TOP + 2 * FORM_STEP, L["Value:"], S(30))
    local valueText = Glass.Text(value, Z.fontRow, "muted")
    valueText:SetPoint("LEFT", value, "LEFT", LABEL_WIDTH, 0)
    self.valueRow, self.value = value, valueText

    local buy = Glass.Button(view, L["Buy Now"], {
        main = true, height = S(64), size = S(27),
        onClick = function() Buying:BuyNow() end,
    })
    buy:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", S(28), S(28))
    buy:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -S(28), S(28))
    self.buyButton = buy

    -- Tradeskills' warning when a shopping list item costs well over what
    -- the list said, over Buy Now.
    local warn = Glass.Text(view, Z.fontSmall, "warn")
    warn:SetPoint("BOTTOMLEFT", buy, "TOPLEFT", 0, S(20))
    warn:SetWidth(S(930) - 2 * S(28))
    warn:SetJustifyH("LEFT")
    warn:SetWordWrap(true)
    warn:Hide()
    self.warn = warn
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

function Pane:BuildItem(pane)
    local view = CreateFrame("Frame", nil, pane)
    view:SetAllPoints(pane)
    self.item = view

    local list = Glass.List(view, {
        columns = {
            { key = "buyout", label = L["Buyout"], width = S(280) },
            { key = "pct", label = "", width = PCT_WIDTH },
            { key = "bid", label = L["Bid"], align = "RIGHT" },
            { key = "time", label = L["Time Left"], width = S(190), align = "RIGHT" },
            { key = "mine", label = "", width = S(150), align = "RIGHT" },
        },
        onEnter = PercentEnter,
        onLeave = PercentLeave,
        fill = function(row, data)
            row.cells.buyout:SetText(Glass.Coins(data.buyout) or "")
            -- One listing: its buyout, per item when it holds a stack; a
            -- listing with its own link (a random suffix) has its own value.
            local each = data.buyout and data.buyout > 0 and data.buyout / math.max(1, data.count or 1) or nil
            local value = Pane.percentOn and Buying.item
                and (data.link and TS():AuctionValue(Buying.item.itemID, data.link) or Pane.valueEach) or nil
            FillPercent(row, each, value)
            row.cells.bid:SetText(Glass.Coins(data.bid or data.minBid) or "")
            row.cells.time:SetText(TimeLeft(data.timeLeft))
            local mark = data.mine and L["Yours"] or (data.mineBid and L["Your Bid"] or "")
            row.cells.mine:SetText(mark)
            row.cells.mine:SetTextColor(Theme.Unpack("accentHi"))
        end,
        onClick = function(row, data)
            if data.mine then return end
            Buying:Pick(data.auctionID)
            Pane:FillBid()
        end,
        onScrollEnd = function() Buying:More() end,
    })
    list:SetPoint("TOPLEFT", view, "TOPLEFT", S(16), -S(130))
    list:SetPoint("TOPRIGHT", view, "TOPRIGHT", -S(16), -S(130))
    list:SetHeight(S(320))
    list:SetPicked(function(data) return data.auctionID == Buying.picked end)
    self.auctions = list

    local bidRow = FormRow(view, FORM_TOP, L["Bid:"])
    local money = Glass.MoneyInput(bidRow)
    money:SetPoint("LEFT", bidRow, "LEFT", LABEL_WIDTH, 0)
    money:SetWidth(S(400))
    money.OnChange = function()
        if Buying.armed == "bid" then Buying:Cancel() end
        Pane:DrawItem()
    end
    self.bidMoney = money

    local gap = S(16)
    local bid = Glass.Button(view, L["Bid"], {
        height = S(64), size = S(27),
        onClick = function() Buying:Bid("bid", Pane.bidMoney:GetCopper()) end,
    })
    bid:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", S(28), S(28))
    bid:SetPoint("BOTTOMRIGHT", view, "BOTTOM", -gap / 2, S(28))
    self.bidButton = bid
    local buyout = Glass.Button(view, L["Buy Now"], {
        main = true, height = S(64), size = S(27),
        onClick = function() Buying:Bid("buyout") end,
    })
    buyout:SetPoint("BOTTOMLEFT", view, "BOTTOM", gap / 2, S(28))
    buyout:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -S(28), S(28))
    self.buyoutButton = buyout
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
    self.total:SetText(Buying.quantity > 0 and (Glass.Coins(total) or "") or "")

    local ts = TS()
    local warning = ts and Buying.item and Buying.quantity > 0 and total and total > 0
        and ts:BuyWarning(Buying.item.itemID, Buying.quantity, total) or nil
    local words = warning and Pane.WarnText(Buying.quantity, warning)
    self.warn:SetText(words or "")
    self.warn:SetShown(words ~= nil)

    local each = ts and ts:Present() and Buying.item and ts:Price(Buying.item.itemID) or nil
    self.valueRow:SetShown(each ~= nil)
    if each then self.value:SetText((Glass.Coins(each) or "") .. " " .. Theme.Paint("muted", L["each"])) end

    local button = self.buyButton
    local armed = Buying.armed
    button:SetLabel(armed == "confirm" and L["Confirm"] or L["Buy Now"])
    local can = (armed == "confirm") or (armed == nil and Buying.quantity > 0 and enough)
    if can then button:Enable() else button:Disable() end
end

function Pane:DrawItem()
    if not self.auctions then return end
    self:UpdatePercent(self.auctions)
    self.auctions:SetData(Buying:Rows())
    local row = Buying:PickedRow()
    local armed = Buying.armed
    self.bidButton:SetLabel(armed == "bid" and L["Confirm"] or L["Bid"])
    self.buyoutButton:SetLabel(armed == "buyout" and L["Confirm"] or L["Buy Now"])
    local canBid = row ~= nil and not row.mine and (self.bidMoney:GetCopper() or 0) > 0
    local canBuy = row ~= nil and not row.mine and (row.buyout or 0) > 0
    if canBid then self.bidButton:Enable() else self.bidButton:Disable() end
    if canBuy then self.buyoutButton:Enable() else self.buyoutButton:Disable() end
end

function Pane:Draw()
    if not self.pane then return end
    local item = Buying.item
    local shown = item ~= nil
    self.holder:SetShown(shown)
    self.name:SetShown(shown)
    self.commodity:SetShown(shown and item.commodity == true)
    self.item:SetShown(shown and item.commodity ~= true)
    if not shown then return end
    self.icon:SetTexture(item.icon)
    self.name:SetText(item.name or "")
    local colors = rawget(_G, "ITEM_QUALITY_COLORS")
    local c = type(colors) == "table" and colors[item.quality or 1]
    if type(c) == "table" and c.r then self.name:SetTextColor(c.r, c.g, c.b) else self.name:SetTextColor(Theme.Unpack("text")) end
    if item.commodity then self:DrawCommodity() else self:DrawItem() end
end

function Pane:Pick(data)
    Buying:Load(data)
    if self.bidMoney then self.bidMoney:Clear() end
    self:Draw()
end

function Pane:OnLoad()
    local buy = Buy()
    buy.OnBuilt = function() Pane:Build(buy.pane) end
    buy.OnPick = function(data) Pane:Pick(data) end
    buy.OnHidden = function() Buying:Cancel() end
    buy.OnShown = function() Pane:Draw() end
    Buying.OnChange = function(what)
        if not Window():Showing("buy") then return end
        if what == "rows" and Buying.item and not Buying.item.commodity and Buying.picked == nil then
            if Pane.bidMoney then Pane.bidMoney:Clear() end
        end
        Pane:Draw()
    end
    -- Tradeskills' "Show Percent of Value:" turned on or off.
    ns.RegisterEvent("AUCTION_HOUSE_SHOW", function()
        local ts = TS()
        if ts and ts.WatchConfig then ns.Try(ts.WatchConfig, ts, Pane.ConfigChanged) end
    end)
end

function Pane.ConfigChanged()
    if Window():Showing("buy") and Buying.item then Pane:Draw() end
end
