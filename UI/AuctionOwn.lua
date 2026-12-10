--------------------------------------------------------------------------------
-- UI/AuctionOwn.lua: the Auctions and Bids tabs.
--
-- Auctions: what the player has up (Item, Count, Time Left, Bid, Buyout),
-- sold ones first and marked Sold. Pick one, and Cancel shows what it costs;
-- the second click reads Confirm and cancels it.
-- Bids: the auctions the player bid on, Outbid when someone bid more. Pick
-- one: Bid: starts at the lowest bid the game takes; Bid and Buy Now each
-- read Confirm before they spend.
--
-- Each list is asked for when its tab shows, and again after a cancel, a
-- listing or a bid while it shows. Logic/AuctionOwn.lua does the asking.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local OwnUI = ns.NewModule("AuctionOwnTabs")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S
local Own = ns.AuctionOwn

local function Window() return ns.AuctionWindow end

OwnUI.tabs = {}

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

local function QualityColor(quality)
    local colors = rawget(_G, "ITEM_QUALITY_COLORS")
    local c = type(colors) == "table" and colors[quality or 1]
    if type(c) == "table" and c.r then return c.r, c.g, c.b end
    return Theme.Unpack("text")
end

local function SortRows(rows, sort, kind)
    for i, row in ipairs(rows) do row.order = i end
    table.sort(rows, function(a, b)
        -- Sold ones first, as the game's own window lists them.
        if kind == "auctions" and a.sold ~= b.sold then return a.sold == true end
        if not sort then return a.order < b.order end
        local field = sort.key == "time" and "timeLeft" or sort.key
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

local function Tip(row, data)
    local tip = rawget(_G, "GameTooltip")
    if type(tip) ~= "table" then return end
    tip:SetOwner(row, "ANCHOR_RIGHT")
    if data.link and type(tip.SetHyperlink) == "function" then
        pcall(tip.SetHyperlink, tip, data.link)
    elseif type(data.itemKey) == "table" and type(tip.SetItemKey) == "function" then
        pcall(tip.SetItemKey, tip, data.itemKey.itemID, data.itemKey.itemLevel, data.itemKey.itemSuffix)
    end
    tip:Show()
end

local function TipLeave()
    local tip = rawget(_G, "GameTooltip")
    if type(tip) == "table" then tip:Hide() end
end

--------------------------------------------------------------------------------
-- One tab
--------------------------------------------------------------------------------

local function Columns(kind)
    local cols = {
        { key = "name", label = L["Item"], sort = true },
        { key = "count", label = L["Count"], width = S(140), align = "RIGHT", sort = true },
        { key = "time", label = L["Time Left"], width = S(220), align = "RIGHT", sort = true },
    }
    if kind == "bids" then cols[#cols + 1] = { key = "mark", label = "", width = S(170), align = "RIGHT" } end
    cols[#cols + 1] = { key = "bid", label = L["Bid"], width = S(250), align = "RIGHT", sort = true }
    cols[#cols + 1] = { key = "buyout", label = L["Buyout"], width = S(250), align = "RIGHT", sort = true }
    return cols
end

local function Fill(row, data)
    row.icon:SetTexture(data.icon)
    local cells = row.cells
    cells.name:SetText(data.name or "")
    cells.name:SetTextColor(QualityColor(data.quality))
    cells.count:SetText(Big(data.count or 1))
    if data.sold then
        cells.time:SetText(L["Sold"])
        cells.time:SetTextColor(Theme.Unpack("good"))
    else
        cells.time:SetText(TimeLeft(data.timeLeft))
        cells.time:SetTextColor(Theme.Unpack("text"))
    end
    if cells.mark then
        cells.mark:SetText(data.outbid and L["Outbid"] or "")
        cells.mark:SetTextColor(Theme.Unpack("bad"))
    end
    cells.bid:SetText(Glass.Coins(data.bid) or "")
    cells.buyout:SetText(Glass.Coins(data.buyout) or "")
end

function OwnUI:Build(kind, page)
    local tab = { kind = kind, page = page }
    self.tabs[kind] = tab
    local list = Glass.List(page, {
        icon = true,
        columns = Columns(kind),
        fill = Fill,
        onClick = function(row, data)
            if ns.CallGlobal("IsModifiedClick") and data.link then
                ns.CallGlobal("HandleModifiedItemClick", data.link)
                return
            end
            if kind == "auctions" and data.sold then return end
            tab.picked = data.auctionID
            Own:Disarm()
            if kind == "bids" then
                tab.money:SetCopper(data.minBid or data.bid or 0)
            end
            OwnUI:Draw(kind)
        end,
        onEnter = Tip,
        onLeave = TipLeave,
    })
    list:SetPoint("TOPLEFT", page, "TOPLEFT", S(16), -S(90))
    list:SetPoint("TOPRIGHT", page, "TOPRIGHT", -S(16), -S(90))
    list:SetHeight(S(950))
    list:SetPicked(function(data) return data.auctionID == tab.picked end)
    list.OnSort = function(key, reverse)
        tab.sort = { key = key, reverse = reverse }
        OwnUI:Draw(kind)
    end
    tab.list = list

    if kind == "auctions" then
        local cancel = Glass.Button(page, L["Cancel"], {
            height = S(64), size = S(27),
            onClick = function() Own:Cancel(tab.picked) end,
        })
        cancel:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -S(28), S(28))
        tab.cancel = cancel
        local cost = Glass.Text(page, Z.fontRow, "text")
        cost:SetPoint("RIGHT", cancel, "LEFT", -S(28), 0)
        tab.cost = cost
        local label = Glass.Text(page, Z.fontRow, "label")
        label:SetPoint("RIGHT", cost, "LEFT", -S(14), 0)
        label:SetText(L["Cost:"])
        tab.costLabel = label
    else
        local buyout = Glass.Button(page, L["Buy Now"], {
            main = true, height = S(64), size = S(27),
            onClick = function() Own:Bid(OwnUI:Picked("bids"), "buyout") end,
        })
        buyout:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -S(28), S(28))
        tab.buyout = buyout
        local bid = Glass.Button(page, L["Bid"], {
            height = S(64), size = S(27),
            onClick = function() Own:Bid(OwnUI:Picked("bids"), "bid", tab.money:GetCopper()) end,
        })
        bid:SetPoint("RIGHT", buyout, "LEFT", -S(16), 0)
        tab.bid = bid
        local money = Glass.MoneyInput(page)
        money:SetWidth(S(420))
        money:SetPoint("RIGHT", bid, "LEFT", -S(28), 0)
        money.OnChange = function()
            Own:Disarm()
            OwnUI:Draw("bids")
        end
        tab.money = money
        local label = Glass.Text(page, Z.fontRow, "label")
        label:SetPoint("RIGHT", money, "LEFT", -S(14), 0)
        label:SetText(L["Bid:"])
        tab.bidLabel = label
    end
end

function OwnUI:Picked(kind)
    local tab = self.tabs[kind]
    if not tab or not tab.picked then return nil end
    for _, row in ipairs(Own:Rows(kind)) do
        if row.auctionID == tab.picked then return row end
    end
    return nil
end

function OwnUI:Draw(kind)
    local tab = self.tabs[kind]
    if not tab then return end
    local rows = {}
    for i, row in ipairs(Own:Rows(kind)) do rows[i] = row end
    SortRows(rows, tab.sort, kind)
    local list = tab.list
    if Own:State(kind) == "waiting" and #rows == 0 then
        list.emptyText = L["Searching"]
    else
        list.emptyText = nil
    end
    local picked = self:Picked(kind)
    if not picked then tab.picked = nil end
    list:SetData(rows)

    local armed = Own.armed
    if kind == "auctions" then
        local can = picked ~= nil and not picked.sold
        local cost = can and Own:CancelCost(picked.auctionID) or nil
        tab.cost:SetText(cost and (Glass.Coins(cost) or "") or "")
        tab.cost:SetShown(can)
        tab.costLabel:SetShown(can)
        local confirming = can and armed and armed.kind == "cancel" and armed.auctionID == picked.auctionID
        tab.cancel:SetLabel(confirming and L["Confirm"] or L["Cancel"])
        if can then tab.cancel:Enable() else tab.cancel:Disable() end
    else
        local here = picked ~= nil and armed and armed.auctionID == picked.auctionID
        tab.bid:SetLabel(here and armed.kind == "bid" and L["Confirm"] or L["Bid"])
        tab.buyout:SetLabel(here and armed.kind == "buyout" and L["Confirm"] or L["Buy Now"])
        local canBid = picked ~= nil and (tab.money:GetCopper() or 0) > 0
        local canBuy = picked ~= nil and (picked.buyout or 0) > 0
        if canBid then tab.bid:Enable() else tab.bid:Disable() end
        if canBuy then tab.buyout:Enable() else tab.buyout:Disable() end
        tab.money:SetShown(picked ~= nil)
        tab.bidLabel:SetShown(picked ~= nil)
    end
end

function OwnUI:Show(kind)
    if Own.stale[kind] or Own:State(kind) == nil then Own:Query(kind) end
    self:Draw(kind)
end

function OwnUI:Hide(kind)
    TipLeave()
    Own:Disarm()
end

function OwnUI:OnLoad()
    Own.IsShowing = function(kind) return Window():Showing(kind) end
    Own.OnChange = function(what)
        if what == "armed" then
            for kind in pairs(OwnUI.tabs) do
                if Window():Showing(kind) then OwnUI:Draw(kind) end
            end
        elseif Window():Showing(what) then
            OwnUI:Draw(what)
        end
    end
    ns.RegisterEvent("AUCTION_HOUSE_CLOSED", function()
        for _, tab in pairs(OwnUI.tabs) do tab.picked = nil end
    end)
end

for i, kind in ipairs({ "auctions", "bids" }) do
    Window():RegisterTab(kind, {
        order = 2 + i,
        label = kind == "bids" and L["Bids"] or L["Auctions"],
        build = function(page) OwnUI:Build(kind, page) end,
        show = function() OwnUI:Show(kind) end,
        hide = function() OwnUI:Hide(kind) end,
    })
end
