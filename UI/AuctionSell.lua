--------------------------------------------------------------------------------
-- UI/AuctionSell.lua: the Sell tab (mockup 12).
--
-- Left: In Your Bags (what the auction house takes, with Count and
-- Tradeskills' value each). Middle: the item picked, Quantity: with Max,
-- Price Each:, Starting Bid: (items only), Duration: in the game's words,
-- Deposit:, Total: and Post. Right: Listed Now, the item's listings, the
-- player's own marked Yours; a click on one takes its price.
--
-- An item dropped on the pane, or handed over by the game's own window
-- (its SetPostItem), is picked. Logic/AuctionSelling.lua does the asking and
-- the posting. With Tradeskills: Price History opens its Prices tab on the
-- item, and a price or count typed is kept as its own for List Next.
-- Under Total, UI/SellGraph.lua draws the item's price over 7, 14 or 30
-- days from Tradeskills.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local Sell = ns.NewModule("AuctionSell")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S
local Selling, Bags = ns.AuctionSelling, ns.SellBags

local function Window() return ns.AuctionWindow end
local function TS() return ns.Read and ns.Read.Tradeskills end

local LABEL_WIDTH = S(210)
local NAME_WIDTH = S(860) - S(28) - S(80) - S(20) - S(28)
local FORM_TOP = S(150)
local FORM_STEP = S(90)

local function Big(n)
    local fn = rawget(_G, "BreakUpLargeNumbers")
    if type(fn) == "function" then
        local ok, text = pcall(fn, n)
        if ok then return text end
    end
    return tostring(n)
end

local function QualityColor(quality)
    local colors = rawget(_G, "ITEM_QUALITY_COLORS")
    local c = type(colors) == "table" and colors[quality or 1]
    if type(c) == "table" and c.r then return c.r, c.g, c.b end
    return Theme.Unpack("text")
end

local function FormRow(parent, label, height)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(height or Z.input)
    local text = Glass.Text(row, Z.fontRow, "label")
    text:SetPoint("LEFT", row, "LEFT", 0, 0)
    text:SetWidth(LABEL_WIDTH - S(12))
    text:SetWordWrap(true)
    text:SetText(label)
    row.label = text
    return row
end

--------------------------------------------------------------------------------
-- In Your Bags
--------------------------------------------------------------------------------

local function SortBags(rows, sort)
    if not sort then return end
    local field = sort.key
    for i, row in ipairs(rows) do row.order = i end
    table.sort(rows, function(a, b)
        local x, y = a[field], b[field]
        if field == "name" then x, y = x or "", y or "" end
        if x == nil and y == nil then return a.order < b.order end
        if x == nil then return false end
        if y == nil then return true end
        if x == y then return a.order < b.order end
        if sort.reverse then return x > y end
        return x < y
    end)
end

function Sell:DrawBags(read)
    local list = self.bags
    if not list then return end
    local rows = read and Bags:Read() or (Bags.rows or Bags:Read())
    local ts = TS()
    local hasValue = ts ~= nil and ts:Present()
    list:ShowColumn("value", hasValue)
    local shown = {}
    for i, row in ipairs(rows) do
        row.value = hasValue and ts:Price(row.itemID) or nil
        shown[i] = row
    end
    SortBags(shown, self.bagSort)
    list:SetData(shown)
end

local function FillBag(row, data)
    row.icon:SetTexture(data.icon)
    row.cells.name:SetText(data.name or "")
    row.cells.name:SetTextColor(QualityColor(data.quality))
    row.cells.count:SetText(Big(data.count or 0))
    row.cells.value:SetText(Glass.Coins(data.value) or "")
end

local function BagEnter(row, data)
    local tip = rawget(_G, "GameTooltip")
    if type(tip) ~= "table" then return end
    tip:SetOwner(row, "ANCHOR_RIGHT")
    if type(tip.SetBagItem) == "function" and data.bag then
        pcall(tip.SetBagItem, tip, data.bag, data.slot)
    elseif type(tip.SetHyperlink) == "function" and data.link then
        pcall(tip.SetHyperlink, tip, data.link)
    end
    tip:Show()
end

local function TipLeave()
    local tip = rawget(_G, "GameTooltip")
    if type(tip) == "table" then tip:Hide() end
end

--------------------------------------------------------------------------------
-- The pane
--------------------------------------------------------------------------------

function Sell:BuildPane(page)
    local pane = Glass.Pane(page)
    pane:SetPoint("TOPLEFT", page, "TOPLEFT", S(1036), -S(90))
    pane:SetSize(S(860), S(1020))
    pane:EnableMouse(true)
    self.pane = pane

    -- An item dropped anywhere on the pane is picked.
    local function Drop()
        local cursor = rawget(_G, "C_Cursor")
        local loc = cursor and type(cursor.GetCursorItem) == "function" and cursor.GetCursorItem()
        if not loc then return end
        ns.CallGlobal("ClearCursor")
        Sell:PickFromGame(loc)
    end
    pane:SetScript("OnReceiveDrag", Drop)
    pane:SetScript("OnMouseUp", Drop)

    local holder = CreateFrame("Button", nil, pane)
    holder:SetSize(S(80), S(80))
    holder:SetPoint("TOPLEFT", pane, "TOPLEFT", S(28), -S(26))
    local icon = holder:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", holder, "TOPLEFT", Glass.Pixel(holder), -Glass.Pixel(holder))
    icon:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -Glass.Pixel(holder), Glass.Pixel(holder))
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local well = holder:CreateTexture(nil, "BACKGROUND")
    well:SetAllPoints(holder)
    Glass.Fill(well, "input")
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        Glass.Line(holder, side, "iconEdge", "OVERLAY")
    end
    holder:SetScript("OnReceiveDrag", Drop)
    holder:SetScript("OnClick", Drop)
    self.holder, self.icon = holder, icon
    local name = Glass.Text(pane, Z.fontItem, "text")
    name:SetPoint("LEFT", holder, "RIGHT", S(20), 0)
    name:SetWidth(NAME_WIDTH)
    name:SetWordWrap(true)
    self.name = name

    -- Price History: Tradeskills' Prices tab on the item picked.
    local ts = TS()
    local history = Glass.Button(pane, ts and ts:Words("Price History") or "", {
        height = S(46), size = Z.fontSmall,
        onClick = function()
            local item = Selling.item
            if item then TS():OpenPriceHistory(item.itemID, item.link) end
        end,
    })
    history:SetPoint("RIGHT", pane, "TOPRIGHT", -S(28), -(S(26) + S(40)))
    history:Hide()
    self.historyButton = history

    -- Quantity: with Max.
    local quantity = FormRow(pane, L["Quantity:"])
    local box = Glass.Input(quantity, { numeric = true, width = S(150) })
    box:SetPoint("LEFT", quantity, "LEFT", LABEL_WIDTH, 0)
    box:SetMaxLetters(6)
    box:SetScript("OnTextChanged", function(self, byPlayer)
        if byPlayer then
            Selling:SetQuantity(tonumber(self:GetText()) or 0)
            Sell:KeepSoon("quantity")
        end
    end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    local max = Glass.Button(quantity, L["Max"], { onClick = function()
        Selling:Max()
        Sell:FillForm()
    end })
    max:SetPoint("LEFT", box, "RIGHT", S(12), 0)
    self.quantityRow, self.quantityBox, self.maxButton = quantity, box, max

    -- Price Each:
    local priceRow = FormRow(pane, L["Price Each:"])
    local price = Glass.MoneyInput(priceRow)
    price:SetPoint("LEFT", priceRow, "LEFT", LABEL_WIDTH, 0)
    price:SetWidth(S(420))
    price.OnChange = function(copper)
        Selling:SetPrice(copper, true)
        Sell:KeepSoon("price")
    end
    self.priceRow, self.price = priceRow, price

    -- Starting Bid: (items only).
    local bidRow = FormRow(pane, L["Starting Bid:"])
    local bid = Glass.MoneyInput(bidRow)
    bid:SetPoint("LEFT", bidRow, "LEFT", LABEL_WIDTH, 0)
    bid:SetWidth(S(420))
    bid.OnChange = function(copper) Selling:SetBid(copper) end
    self.bidRow, self.bid = bidRow, bid

    -- Duration: in the game's words.
    local durationRow = FormRow(pane, L["Duration:"])
    self.durationButtons = {}
    local anchor
    for _, d in ipairs(Selling:Durations()) do
        local button = Glass.Button(durationRow, d.label, { onClick = function() Selling:SetDuration(d.value) end })
        if anchor then
            button:SetPoint("LEFT", anchor, "RIGHT", S(10), 0)
        else
            button:SetPoint("LEFT", durationRow, "LEFT", LABEL_WIDTH, 0)
        end
        button.value = d.value
        anchor = button
        self.durationButtons[#self.durationButtons + 1] = button
    end
    self.durationRow = durationRow

    local depositRow = FormRow(pane, L["Deposit:"], S(30))
    local deposit = Glass.Text(depositRow, Z.fontRow, "text")
    deposit:SetPoint("LEFT", depositRow, "LEFT", LABEL_WIDTH, 0)
    self.depositRow, self.deposit = depositRow, deposit

    local totalRow = FormRow(pane, L["Total:"], S(36))
    local total = Glass.Text(totalRow, S(30), "text")
    total:SetPoint("LEFT", totalRow, "LEFT", LABEL_WIDTH, 0)
    self.totalRow, self.total = totalRow, total

    local post = Glass.Button(pane, L["Post"], {
        main = true, height = S(64), size = S(27),
        onClick = function() Selling:Post() end,
    })
    post:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", S(28), S(28))
    post:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -S(28), S(28))
    self.postButton = post

    -- The price graph between Total and Post (with Tradeskills).
    ns.SellGraph:Build(pane, Drop)
end

-- Lays the form rows out from the top; Starting Bid only for an item.
function Sell:LayoutForm()
    local rows = { self.quantityRow, self.priceRow }
    local item = Selling.item
    local withBid = item ~= nil and not item.commodity
    self.bidRow:SetShown(withBid)
    if withBid then rows[#rows + 1] = self.bidRow end
    rows[#rows + 1] = self.durationRow
    rows[#rows + 1] = self.depositRow
    rows[#rows + 1] = self.totalRow
    for i, row in ipairs(rows) do
        local y = FORM_TOP + (i - 1) * FORM_STEP
        -- Each row is laid from its top, centred on its first line as the
        -- mockup's rows are.
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.pane, "TOPLEFT", S(28), -y)
        row:SetPoint("TOPRIGHT", self.pane, "TOPRIGHT", -S(28), -y)
    end
    -- The graph starts a little under Total and runs down to Post.
    local totalTop = FORM_TOP + (#rows - 1) * FORM_STEP
    ns.SellGraph:SetTop(totalTop + S(36) + S(50))
end

-- Does a money input hold the keyboard while showing `copper`? Then the
-- player is typing it. A focused input showing anything else lets go of
-- the keyboard, so it can be written.
local function TypingMoney(input, copper)
    local focused = false
    for _, b in ipairs(input.boxes) do focused = focused or b:HasFocus() end
    if not focused then return false end
    if (input:GetCopper() or 0) == (copper or 0) then return true end
    for _, b in ipairs(input.boxes) do
        if b:HasFocus() then b:ClearFocus() end
    end
    return false
end

--- Puts the values into the boxes. A box the player is typing in keeps it;
--- any other change (another item, Max, a listing clicked, a listing gone
--- up) is written in, so the boxes always show what Post sends.
function Sell:FillForm()
    if not self.pane then return end
    local box = self.quantityBox
    local quantity = Selling.quantity or 0
    local typing = box:HasFocus() and (tonumber(box:GetText()) or 0) == quantity
    if not typing then
        if box:HasFocus() then box:ClearFocus() end
        box:SetText(quantity > 0 and tostring(quantity) or "")
    end
    if not TypingMoney(self.price, Selling.price) then
        if Selling.price then self.price:SetCopper(Selling.price) else self.price:Clear() end
    end
    if not TypingMoney(self.bid, Selling.bid) then
        if Selling.bid then self.bid:SetCopper(Selling.bid) else self.bid:Clear() end
    end
    self:DrawForm()
end

--- The parts that follow from the values: duration, deposit, total, Post.
function Sell:DrawForm()
    if not self.pane then return end
    local duration = Selling:Duration()
    for _, button in ipairs(self.durationButtons) do button:SetPicked(button.value == duration) end
    local deposit = Selling:Deposit()
    self.deposit:SetText(deposit and (Glass.Coins(deposit) or "") or "")
    local total = Selling:Total()
    self.total:SetText(total and (Glass.Coins(total) or "") or "")
    if Selling:CanPost() then self.postButton:Enable() else self.postButton:Disable() end
    if Selling.item then self.maxButton:Enable() else self.maxButton:Disable() end
    ns.SellGraph:SetYourPrice(Selling.item and Selling.price)
end

function Sell:DrawItem()
    if not self.pane then return end
    local item = Selling.item
    self.icon:SetShown(item ~= nil)
    self.name:SetShown(item ~= nil)
    if item then
        self.icon:SetTexture(item.icon)
        self.name:SetText(item.name or "")
        self.name:SetTextColor(QualityColor(item.quality))
    end
    local ts = TS()
    local history = item ~= nil and ts ~= nil and ts:HasPriceHistory()
    self.historyButton:SetShown(history)
    self.name:SetWidth(history and (NAME_WIDTH - self.historyButton:GetWidth() - S(20)) or NAME_WIDTH)
    for _, row in ipairs({ self.quantityRow, self.priceRow, self.durationRow, self.depositRow, self.totalRow }) do
        row:SetShown(item ~= nil)
    end
    if not item then self.bidRow:Hide() end
    self:LayoutForm()
    ns.SellGraph:SetItem(item)
    self:FillForm()
    if self.bags then self.bags:Refresh() end
end

--- A price or count the player typed is kept as Tradeskills' own for the
--- item this visit, so its List and List Next use it (a moment after the
--- last key, so it is told once).
function Sell:KeepSoon(what)
    local item = Selling.item
    local ts = TS()
    if not (item and ts and ts:HasSell()) then return end
    self.keep = self.keep or {}
    self.keep[what] = item.itemID
    ns.Coalesce("auctionSell.keep", 0.4, function()
        local keep = Sell.keep or {}
        Sell.keep = nil
        local now = Selling.item
        if not now then return end
        if keep.price == now.itemID then ts:KeepPrice(now.itemID, Selling.price, now.commodity) end
        if keep.quantity == now.itemID then ts:KeepQuantity(now.itemID, Selling.quantity, Selling:Available()) end
    end)
end

--------------------------------------------------------------------------------
-- Listed Now
--------------------------------------------------------------------------------

function Sell:DrawListings()
    local list = self.listed
    if not list then return end
    if not Selling.item then
        list.emptyText = nil
        list:SetData({})
        return
    end
    if Selling.state == "waiting" then
        list.emptyText = L["Searching"]
        list:SetData({})
    else
        list.emptyText = L["Nothing found."]
        list:SetData(Selling:Listings())
    end
end

--------------------------------------------------------------------------------
-- Building the page
--------------------------------------------------------------------------------

function Sell:Build(page)
    self.page = page

    local bags = Glass.List(page, {
        icon = true,
        columns = {
            { key = "name", label = L["In Your Bags"], sort = true },
            { key = "count", label = L["Count"], width = S(110), align = "RIGHT", sort = true },
            { key = "value", label = L["Value"], width = S(220), align = "RIGHT", sort = true },
        },
        fill = FillBag,
        onClick = function(row, data)
            if ns.CallGlobal("IsModifiedClick") and data.link then
                ns.CallGlobal("HandleModifiedItemClick", data.link)
                return
            end
            Sell:Pick(data)
        end,
        onEnter = BagEnter,
        onLeave = TipLeave,
    })
    bags:SetPoint("TOPLEFT", page, "TOPLEFT", S(16), -S(90))
    bags:SetSize(S(1000), S(1020))
    bags:SetSort("name", false)
    bags.OnSort = function(key, reverse)
        Sell.bagSort = { key = key, reverse = reverse }
        Sell:DrawBags(false)
    end
    bags:SetPicked(function(data) return Selling.item ~= nil and Selling.item.key == data.key end)
    self.bags = bags
    ns.AuctionReady:Build(page)

    self:BuildPane(page)

    local listed = Glass.List(page, {
        columns = {
            { key = "price", label = L["Listed Now"] },
            { key = "mine", label = "", width = S(140), align = "RIGHT" },
            { key = "count", label = L["Available"], width = S(200), align = "RIGHT" },
        },
        fill = function(row, data)
            row.cells.price:SetText(Glass.Coins(data.price) or "")
            row.cells.mine:SetText((data.mine or (data.mineCount or 0) > 0) and L["Yours"] or "")
            row.cells.mine:SetTextColor(Theme.Unpack("accentHi"))
            row.cells.count:SetText(Big(data.count or 0))
        end,
        onClick = function(row, data)
            -- A bid-only listing's price is a bid, never one to post at.
            if not data.price or data.bidOnly then return end
            Selling:SetPrice(data.price, true)
            Sell:FillForm()
        end,
    })
    listed:SetPoint("TOPLEFT", page, "TOPLEFT", S(1916), -S(90))
    listed:SetSize(S(944), S(1020))
    self.listed = listed

    self:DrawItem()
end

function Sell:Pick(row)
    Selling:Pick(row)
end

--- Picks the item at an ItemLocation (dropped on the pane, or from the
--- game's own window).
function Sell:PickFromGame(location)
    if type(location) ~= "table" then return end
    local bag, slot
    if type(location.GetBagAndSlot) == "function" then
        local ok, b, s = pcall(location.GetBagAndSlot, location)
        if ok then bag, slot = b, s end
    end
    local window = Window()
    if window.frame and window.frame:IsShown() and window.current ~= "sell" then window:SelectTab("sell") end
    Bags:Read()
    local row = bag and Bags:At(bag, slot)
    if row then
        Selling:Pick(row)
        self:DrawBags(false)
    end
end

--- Tradeskills' Ready to Sell stands in for In Your Bags when it is loaded.
function Sell:ShowsReady()
    local ready = ns.AuctionReady
    if not ready:Active() then return false end
    ready:Build(self.page)
    return ready.built == true
end

function Sell:Show()
    local ready = self:ShowsReady()
    self.bags:SetShown(not ready)
    if ready then
        Bags:Read()
        ns.AuctionReady:Show()
    else
        ns.AuctionReady:Hide()
        self:DrawBags(true)
    end
    self:DrawItem()
    self:DrawListings()
end

function Sell:Hide()
    TipLeave()
    ns.SellGraph:HoverStop()
    ns.AuctionReady:Hide()
end

function Sell:OnLoad()
    Selling.OnChange = function(what)
        if not Window():Showing("sell") then return end
        if what == "item" then
            Sell:DrawItem()
            Sell:DrawListings()
        elseif what == "listings" then
            Sell:DrawListings()
            Sell:FillForm()
            ns.SellGraph:RefreshSoon()
        elseif what == "bags" then
            if ns.AuctionReady.shown then ns.AuctionReady.list:Refresh() else Sell:DrawBags(false) end
        else
            Sell:FillForm()
        end
    end
    local function BagsChanged()
        ns.Coalesce("auctionSell.bags", 0.2, function()
            if not Window():Showing("sell") then return end
            if ns.AuctionReady.shown then Bags:Read() else Sell:DrawBags(true) end
        end)
    end
    ns.RegisterEvent("BAG_UPDATE_DELAYED", BagsChanged)
    ns.RegisterEvent("BAG_UPDATE", BagsChanged)
end

Window():RegisterTab("sell", {
    order = 2,
    label = L["Sell"],
    build = function(page) Sell:Build(page) end,
    show = function() Sell:Show() end,
    hide = function() Sell:Hide() end,
})
