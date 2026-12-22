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

--- Tradeskills, when it can judge your auctions (undercut, cheapest).
local function TSAuctions()
    local ts = ns.Read and ns.Read.Tradeskills
    if ts and ts:HasAuctions() then return ts end
    return nil
end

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

-- The game's quality color, poor, rare and epic a lighter shade on the
-- glass (Theme.QualityColor).
local function QualityColor(quality)
    local r, g, b = Theme.QualityColor(quality or 1)
    if r then return r, g, b end
    return Theme.Unpack("text")
end

local function SortRows(rows, sort, kind)
    for i, row in ipairs(rows) do row.order = i end
    table.sort(rows, function(a, b)
        -- Sold ones first, as the game's own window lists them. Another
        -- character's row has no sold mark, which counts as not sold.
        if kind == "auctions" and (a.sold or false) ~= (b.sold or false) then return a.sold == true end
        if (a.alt or false) ~= (b.alt or false) then return not a.alt end
        if not sort then
            -- Tradeskills' order: undercut first, then the cheapest.
            if a.tsOrder and b.tsOrder and a.tsOrder ~= b.tsOrder then return a.tsOrder < b.tsOrder end
            return a.order < b.order
        end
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

local function Columns(kind, withTS)
    local cols = {
        { key = "name", label = L["Item"], sort = true, y = withTS and Z.rowTwoLift or nil },
        { key = "count", label = L["Count"], width = S(140), align = "RIGHT", sort = true },
        { key = "time", label = L["Time Left"], width = S(220), align = "RIGHT", sort = true },
    }
    if kind == "bids" then cols[#cols + 1] = { key = "mark", label = "", width = S(170), align = "RIGHT" } end
    if kind == "auctions" and withTS then cols[#cols + 1] = { key = "mark", label = "", width = S(260), align = "RIGHT" } end
    cols[#cols + 1] = { key = "bid", label = L["Bid"], width = S(250), align = "RIGHT", sort = true }
    cols[#cols + 1] = { key = "buyout", label = L["Buyout"], width = S(250), align = "RIGHT", sort = true }
    return cols
end

-- Tradeskills' color names in ours.
local MARK_COLORS = { profit = "good", loss = "bad", warn = "warn", muted = "muted", dim = "muted", accent = "accent" }

--- The line under the name, for Tradeskills' detail.
local function MakeDetail(row)
    local detail = Glass.Text(row, Z.fontSmall, "muted")
    detail:SetPoint("LEFT", row.cells.name, "LEFT", 0, -Z.rowTwoStep)
    detail:SetPoint("RIGHT", row.cells.name, "RIGHT", 0, -Z.rowTwoStep)
    detail:SetJustifyH("LEFT")
    detail:SetWordWrap(true)
    row.detail = detail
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
        if data.badge then
            cells.mark:SetText(data.badge)
            cells.mark:SetTextColor(Theme.Unpack(MARK_COLORS[data.badgeColor] or "muted"))
        else
            cells.mark:SetText(data.outbid and L["Outbid"] or "")
            cells.mark:SetTextColor(Theme.Unpack("bad"))
        end
    end
    if row.detail then
        row.detail:SetText(data.tsDetail or "")
        row.owner:SetCellY(row, "name", data.tsDetail and Z.rowTwoLift or 0)
    end
    cells.bid:SetText(Glass.Coins(data.bid) or "")
    -- A buyout picked on Bids is red when it costs more than you have.
    cells.buyout:SetText(Glass.Coins(data.buyout, nil, row.isPicked and data.short and "bad" or nil) or "")
end

function OwnUI:Build(kind, page)
    local tab = { kind = kind, page = page }
    self.tabs[kind] = tab
    local ts = kind == "auctions" and TSAuctions() or nil
    tab.ts = ts ~= nil
    local list = Glass.List(page, {
        icon = true,
        rowHeight = ts and Z.rowTwo or nil,
        iconSize = ts and Z.iconTwo or nil,
        columns = Columns(kind, ts ~= nil),
        make = ts and MakeDetail or nil,
        fill = Fill,
        onClick = function(row, data)
            if ns.CallGlobal("IsModifiedClick") and data.link then
                ns.CallGlobal("HandleModifiedItemClick", data.link)
                return
            end
            if kind == "auctions" and (data.sold or data.alt) then return end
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
        if ts then self:BuildTSFoot(tab, page, ts) end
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

local function Hover(button, words)
    button:HookScript("OnEnter", function(self)
        local tip = rawget(_G, "GameTooltip")
        if type(tip) ~= "table" then return end
        tip:SetOwner(self, "ANCHOR_TOP")
        tip:SetText(words, 1, 1, 1, 1, true)
        tip:Show()
    end)
    button:HookScript("OnLeave", TipLeave)
end

--- Tradeskills' Cancel Next and Check Places, at the foot's left.
function OwnUI:BuildTSFoot(tab, page, ts)
    local cancelNext = Glass.Button(page, ts:Words("Cancel Next"), {
        height = S(64), size = S(27),
        onClick = function()
            ts:CancelNext()
            OwnUI:DrawSoon("auctions")
        end,
    })
    cancelNext:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", S(420), S(28))
    Hover(cancelNext, ts:Words("Cancels the auction undercut the most. It comes back in the mail."))
    tab.cancelNext = cancelNext
    local checkPlaces = Glass.Button(page, ts:Words("Check Places"), {
        height = S(64), size = S(27),
        onClick = function()
            ts:CheckPlaces()
            OwnUI:DrawSoon("auctions")
        end,
    })
    checkPlaces:SetPoint("LEFT", cancelNext, "RIGHT", S(16), 0)
    Hover(checkPlaces, ts:Words("Looks up each of your auctions to see how many sell before yours."))
    tab.checkPlaces = checkPlaces
end

--- A row for an auction on another character, as Tradeskills last saw it.
local function AltRow(t, order, ts)
    local name, _, quality = ns.ItemInfo(t.link or t.itemID)
    if not name then
        name = type(t.link) == "string" and t.link:match("%[(.-)%]") or nil
        if not name then ns.WaitForItem("auctions", t.itemID) end
    end
    local icon = ns.ItemIcon(t.itemID)
    local count = tonumber(t.quantity) or 1
    local badge, color = ts:AuctionBadge(t)
    return { alt = true, name = name or "", quality = quality, icon = icon, link = t.link,
        count = count, buyout = (tonumber(t.unit) or 0) * count, tsOrder = order,
        tsDetail = ts:AuctionDetail(t), badge = badge, badgeColor = color }
end

--- Puts Tradeskills' judgment on our rows, adds your other characters'
--- auctions, and says how many are undercut.
function OwnUI:Judge(tab, rows)
    local ts = tab.ts and TSAuctions()
    if not ts then return 0 end
    local tsRows = ts:AuctionRows() or {}
    local byID = {}
    for i, t in ipairs(tsRows) do
        if t.mine and t.auctionID then byID[t.auctionID] = { row = t, order = i } end
    end
    for _, row in ipairs(rows) do
        local found = byID[row.auctionID]
        local t = found and found.row
        row.tsOrder = found and found.order or nil
        row.tsDetail = t and ts:AuctionDetail(t) or nil
        row.badge, row.badgeColor = nil, nil
        if t then
            row.badge, row.badgeColor = ts:AuctionBadge(t)
            if not row.badge and t.state == "undercut" and t.gap then
                row.badge, row.badgeColor = ts:Format("%s under", Glass.Coins(t.gap) or ""), "loss"
            end
        end
    end
    for i, t in ipairs(tsRows) do
        if t.alt then rows[#rows + 1] = AltRow(t, i, ts) end
    end
    return ts:UndercutCount(tsRows), ts
end

function OwnUI:DrawSoon(kind)
    ns.Coalesce("auctionOwn.draw." .. kind, 0.1, function()
        if Window():Showing(kind) then OwnUI:Draw(kind) end
    end)
end

function OwnUI:Picked(kind)
    local tab = self.tabs[kind]
    if not tab or not tab.picked then return nil end
    for _, row in ipairs(Own:Rows(kind)) do
        if row.auctionID == tab.picked then return row end
    end
    return nil
end

--- Has the player gold to bid or pay `amount` on a row of Bids? Their own
--- bid, while it is the highest, is paid already.
function OwnUI.CanPay(row, amount)
    local Buying = ns.AuctionBuying
    return Buying.CanPay(Buying.Cost(row, amount, not row.outbid))
end

function OwnUI:Draw(kind)
    local tab = self.tabs[kind]
    if not tab then return end
    local rows = {}
    for i, row in ipairs(Own:Rows(kind)) do rows[i] = row end
    local undercut, ts = 0, nil
    if kind == "auctions" then undercut, ts = self:Judge(tab, rows) end
    SortRows(rows, tab.sort, kind)
    local list = tab.list
    if Own:State(kind) == "waiting" and #rows == 0 then
        list.emptyText = L["Searching"]
    elseif Own:State(kind) == "done" then
        list.emptyText = kind == "bids" and L["You have no bids."] or L["You have nothing up for sale."]
    else
        list.emptyText = nil
    end
    local picked = self:Picked(kind)
    if not picked then tab.picked = nil end
    if kind == "bids" and picked then
        picked.short = (picked.buyout or 0) > 0 and not OwnUI.CanPay(picked, picked.buyout)
    end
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
        tab.cancel:SetWaiting(confirming and Own:Held())
        if can then tab.cancel:Enable() else tab.cancel:Disable() end
        if tab.cancelNext and ts then
            tab.cancelNext:SetLabel(undercut > 0 and ts:Format("Cancel next (%d)", undercut) or ts:Words("Cancel Next"))
            tab.cancelNext:SetEnabled(undercut > 0)
            tab.checkPlaces:SetEnabled(ts:CanCheckPlaces())
        end
    else
        local here = picked ~= nil and armed and armed.auctionID == picked.auctionID
        tab.bid:SetLabel(here and armed.kind == "bid" and L["Confirm"] or L["Bid"])
        tab.buyout:SetLabel(here and armed.kind == "buyout" and L["Confirm"] or L["Buy Now"])
        tab.bid:SetWaiting(here and armed.kind == "bid" and Own:Held())
        tab.buyout:SetWaiting(here and armed.kind == "buyout" and Own:Held())
        local amount = tab.money:GetCopper() or 0
        local canBid = picked ~= nil and amount > 0
        local canBuy = picked ~= nil and (picked.buyout or 0) > 0 and not picked.short
        local short = canBid and not OwnUI.CanPay(picked, amount)
        tab.money:SetBad(short)
        canBid = canBid and not short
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
    -- A name the game loads late fills an auction on another character.
    ns.OnItemLoaded("auctions", function()
        if Window():Showing("auctions") then OwnUI:Draw("auctions") end
    end)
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
    -- Gold came or went: what you can pay for changed.
    Window():On("PLAYER_MONEY", function()
        if Window():Showing("bids") then OwnUI:DrawSoon("bids") end
    end)
    ns.OnAuctionHouseClosed(function()
        for _, tab in pairs(OwnUI.tabs) do tab.picked = nil end
    end)
    local ts = TSAuctions()
    if ts then ts:WatchAuctions(function() OwnUI:DrawSoon("auctions") end) end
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
