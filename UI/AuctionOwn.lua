--------------------------------------------------------------------------------
-- UI/AuctionOwn.lua: the Auctions and Bids tabs, in the Buy and Sell look
-- (2026-12-22): the list left of the line down, the row picked right of it.
--
-- Auctions: what the player has up (Item, Count, Time Left, Bid, Buyout),
-- sold ones first and marked Sold. The one picked shows everyone's listings
-- of the item, the player's row lit with how many sell before it, and Cancel
-- with what it costs; the second click reads Confirm and cancels it. With
-- Tradeskills it opens on the auction undercut the most, a second line says
-- the price each and the place in line, and Check Places and Cancel Next
-- are at the foot.
-- Bids: the auctions the player bid on, Outbid when someone bid more. The
-- one picked opens the Buy pane (UI/AuctionBuyPane.lua) with its listing
-- picked, to bid more, buy it out, or buy another.
--
-- Each list is asked for when its tab shows, and again after a cancel, a
-- listing or a bid while it shows. Logic/AuctionOwn.lua does the asking;
-- Logic/AuctionBuying.lua reads the item's listings.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local OwnUI = ns.NewModule("AuctionOwnTabs")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S
local Own = ns.AuctionOwn
local Buying = ns.AuctionBuying

local function Window() return ns.AuctionWindow end

-- Where things sit, in the mockup's pixels from the window's top left (the
-- foot from its foot), as on Buy.
local HEADER_LINE, EDGE = S(100), S(6)
local LEFT, RIGHT, TOP = S(20), S(1700), S(106) -- the list
local FOOT_GAP = S(4)           -- between the rows and the foot's line
local FOOT_BUTTON, FOOT_BUTTON_GAP = S(56), S(14)
local LISTED_TOP = S(118)       -- everyone's listings, under the icon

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

-- Seconds left to sort by: Tradeskills' own count, or where the game's
-- band starts.
local BAND_FROM = { [0] = 0, 1800, 7200, 43200 }
local function Left(row)
    return row.left or BAND_FROM[row.timeLeft]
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
        local x, y = a[sort.key], b[sort.key]
        if sort.key == "time" then x, y = Left(a), Left(b) end
        if sort.key == "name" then x, y = x or "", y or "" end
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
-- The list
--------------------------------------------------------------------------------

local function Columns(twoLines)
    return {
        { key = "name", label = L["Item"], sort = true, y = twoLines and Z.rowTwoLift or nil },
        { key = "count", label = L["Count"], width = S(140), align = "RIGHT", sort = true },
        { key = "time", label = L["Time Left"], width = S(180), align = "RIGHT", sort = true },
        { key = "mark", label = "", width = S(240), align = "RIGHT" },
        { key = "bid", label = L["Bid"], width = S(230), align = "RIGHT", sort = true },
        { key = "buyout", label = L["Buyout"], width = S(230), align = "RIGHT", sort = true },
    }
end

-- Tradeskills' color names in ours.
local MARK_COLORS = { profit = "good", loss = "bad", warn = "warn", muted = "muted", dim = "muted", accent = "accent" }

-- The two money columns, and the line under the name.
local function Make(row, list)
    row.bidCoins, row.buyoutCoins = ns.AuctionSell.NewCoins(row), ns.AuctionSell.NewCoins(row)
    if list.rowHeight ~= Z.rowTwo then return end
    local detail = Glass.Text(row, Z.fontSmall, "muted")
    detail:SetPoint("LEFT", row.cells.name, "LEFT", 0, -Z.rowTwoStep)
    detail:SetPoint("RIGHT", row.cells.name, "RIGHT", 0, -Z.rowTwoStep)
    detail:SetJustifyH("LEFT")
    detail:SetWordWrap(true)
    row.detail = detail
end

-- How wide the words are on one line. They may wrap, and then the game's
-- plain width is never more than the room they have.
local function OneLine(text)
    if Glass.Shrunk(text) then return Glass.TextWidth(text) end
    local ok, width = pcall(text.GetUnboundedStringWidth or text.GetStringWidth, text)
    return ok and tonumber(width) or 0
end

local function Fill(row, data, tab)
    row.icon:SetTexture(data.icon)
    row.iconEdge:SetQuality(data.quality)
    local cells = row.cells
    cells.name:SetText(data.name or "")
    cells.name:SetTextColor(QualityColor(data.quality))
    cells.count:SetText(Big(data.count or 1))
    cells.count:SetTextColor(Theme.Unpack("muted"))
    cells.time:SetText(data.sold and L["Sold"] or data.leftText or TimeLeft(data.timeLeft))
    cells.time:SetTextColor(Theme.Unpack(data.sold and "good" or "text"))
    if data.badge then
        cells.mark:SetText(data.badge)
        cells.mark:SetTextColor(Theme.Unpack(MARK_COLORS[data.badgeColor] or "muted"))
    else
        cells.mark:SetText(data.outbid and L["Outbid"] or "")
        cells.mark:SetTextColor(Theme.Unpack("bad"))
    end
    if row.detail then
        row.detail:SetText(data.detail or "")
        -- One line: with a long name and a big price, the rest waits.
        if data.detailShort and OneLine(row.detail) > row.detail:GetWidth() then
            row.detail:SetText(data.detailShort)
        end
        row.owner:SetCellY(row, "name", data.detail and Z.rowTwoLift or 0)
    end
    cells.bid:SetText("")
    cells.buyout:SetText("")
    local CoinsIn = ns.AuctionSell.CoinsIn
    CoinsIn(row.bidCoins, cells.bid, data.bid, tab.bidTrim)
    -- A buyout picked on Bids is red when it costs more than you have.
    CoinsIn(row.buyoutCoins, cells.buyout, data.buyout, tab.buyoutTrim, row.isPicked and data.short and "bad" or nil)
end

function OwnUI:Build(kind, page)
    local Sell, Buy = ns.AuctionSell, ns.AuctionBuy
    local tab = { kind = kind, page = page }
    self.tabs[kind] = tab
    local ts = kind == "auctions" and TSAuctions() or nil
    tab.ts = ts ~= nil

    -- The lines of Buy: under the tabs, before the right side, over the foot.
    local top = Glass.Etch(page)
    top:SetPoint("TOPLEFT", page, "TOPLEFT", EDGE, -HEADER_LINE)
    top:SetPoint("TOPRIGHT", page, "TOPRIGHT", -EDGE, -HEADER_LINE)
    local split = Glass.Etch(page, true)
    split:SetPoint("TOPLEFT", page, "TOPLEFT", Buy.PANE_LEFT, -HEADER_LINE)
    split:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", Buy.PANE_LEFT, Buy.SPLIT_FOOT)
    local foot = Sell.HLine(page)
    foot:SetPoint("TOPLEFT", page, "BOTTOMLEFT", LEFT, Sell.FOOT_LINE)
    foot:SetPoint("TOPRIGHT", page, "BOTTOMLEFT", RIGHT, Sell.FOOT_LINE)

    local list = Glass.List(page, {
        icon = true,
        headingAtName = true,
        thinBar = true,
        rowHeight = ts and Z.rowTwo or nil,
        iconSize = ts and Z.iconTwo or nil,
        columns = Columns(ts ~= nil),
        make = Make,
        fill = function(row, data) Fill(row, data, tab) end,
        onClick = function(row, data)
            if ns.CallGlobal("IsModifiedClick") and data.link then
                ns.CallGlobal("HandleModifiedItemClick", data.link)
                return
            end
            if data.sold or data.alt then return end
            OwnUI:Pick(kind, data)
        end,
        onEnter = Tip,
        onLeave = TipLeave,
    })
    list:SetPoint("TOPLEFT", page, "TOPLEFT", LEFT, -TOP)
    list:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", RIGHT, Sell.FOOT_LINE + FOOT_GAP)
    list:SetPicked(function(data) return data.auctionID ~= nil and data.auctionID == tab.picked end)
    list.OnSort = function(key, reverse)
        tab.sort = { key = key, reverse = reverse }
        OwnUI:Draw(kind)
    end
    tab.list = list
    -- Searching, or nothing up, larger and in the middle.
    Sell.CenterEmpty(list, page, LEFT, RIGHT)

    -- The right side, all its own.
    local slot = CreateFrame("Frame", nil, page)
    slot:SetPoint("TOPLEFT", page, "TOPLEFT", Buy.PANE_LEFT, -HEADER_LINE)
    slot:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -LEFT, Buy.SPLIT_FOOT)
    slot:Hide()
    tab.slot = slot
    if kind == "auctions" then
        self:BuildYours(tab, slot)
        if ts then self:BuildTSFoot(tab, page, ts) end
    end
end

--------------------------------------------------------------------------------
-- Auctions: the one picked, among everyone's
--------------------------------------------------------------------------------

function OwnUI:BuildYours(tab, slot)
    local Sell, Buy = ns.AuctionSell, ns.AuctionBuy
    local k = Sell.STRIP
    tab.head = ns.AuctionBuyPane.NewHead(slot)

    local listed = Sell.NewListed(slot, { onScrollEnd = function() Buying:More() end })
    listed:SetPoint("TOPLEFT", slot, "TOPLEFT", LEFT, -LISTED_TOP)
    listed:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", 0, Sell.FOOT_LINE - Buy.SPLIT_FOOT + FOOT_GAP)
    listed:SetPicked(function(data) return data.picked == true end)
    tab.listed = listed
    local note = Glass.Text(listed.body, Z.fontTab, "muted")
    note:SetJustifyH("CENTER")
    note:Hide()
    tab.note = note

    local line = Sell.HLine(slot)
    line:SetPoint("TOPLEFT", slot, "BOTTOMLEFT", LEFT, Sell.FOOT_LINE - Buy.SPLIT_FOOT)
    line:SetPoint("TOPRIGHT", slot, "BOTTOMRIGHT", 0, Sell.FOOT_LINE - Buy.SPLIT_FOOT)
    local middle = Sell.MIDDLE - Buy.SPLIT_FOOT
    local cost = Sell.Block(slot, L["Cost:"])
    cost:SetWidth(S(300))
    cost:SetPoint("LEFT", slot, "BOTTOMLEFT", LEFT + k.STRIP_PAD, middle)
    local text = Glass.Text(cost, Z.fontRow, "text")
    text:SetPoint("LEFT", cost, "LEFT", 0, 0)
    tab.cost, tab.costLabel = text, cost.label
    local cancel = Glass.Button(slot, L["Cancel"], {
        main = true, width = k.POST_WIDTH, height = k.POST_HEIGHT, size = S(27),
        onClick = function() Own:Cancel(tab.picked) end,
    })
    cancel:SetPoint("RIGHT", slot, "BOTTOMRIGHT", -k.STRIP_PAD, middle)
    tab.cancel = cancel
end

--- Everyone's listings of an item (`rows`, from AuctionBuying) with your
--- auction taken out of its price level, or its own row, and put back as
--- the one that says how many sell before it. `more`: the game has more
--- than it sent, so an auction not among them can't say how many.
function OwnUI.Among(auction, rows, commodity, more)
    local out, at = {}, nil
    -- Others' units of a material at your very price. The game does not say
    -- whose sell first, so they never count as before yours.
    local ties = 0
    if commodity then
        local left = auction.count
        for _, row in ipairs(rows) do
            local take = row.price == auction.unit and math.min(left, row.mineCount or 0) or 0
            if row.price == auction.unit then ties = ties + math.max(0, (row.count or 0) - (row.mineCount or 0)) end
            if take > 0 then
                at = #out + 1
                left = left - take
                local count, mine = row.count - take, row.mineCount - take
                if count > 0 then
                    out[at] = { price = row.price, count = count, mine = mine >= count, mineCount = mine }
                end
            else
                out[#out + 1] = row
            end
        end
    else
        for _, row in ipairs(rows) do
            if row.auctionID == auction.auctionID then
                at = #out + 1
            else
                out[#out + 1] = { price = row.buyout or row.bid or row.minBid, bidOnly = not row.buyout or nil,
                    count = row.count, mine = row.mine }
            end
        end
        if not auction.unit then
            -- Bids only: nothing sells before it.
            table.insert(out, at or #out + 1, { price = auction.bid, count = auction.count, mine = true, picked = true })
            return out
        end
        if at then
            -- The game's own order says which of two at one price is first.
            local before = 0
            for i = 1, at - 1 do
                if not (out[i].mine or out[i].bidOnly) then before = before + (out[i].count or 1) end
            end
            table.insert(out, at, { yours = true, price = auction.unit, count = auction.count, before = before })
            return out
        end
    end
    local listed, yours = ns.AuctionSell.ListedRows(out, auction.unit, auction.count)
    if yours and more and not at then
        yours.before = nil
    elseif yours and ties > 0 then
        yours.before = yours.before - ties
        local ts = TSAuctions()
        yours.tie = ts and ts:AtYourPrice(ties) or ""
    end
    return listed
end

--- The right side of Auctions: the item, its listings and Cancel.
function OwnUI:DrawYours()
    local tab = self.tabs.auctions
    if not tab then return end
    local picked = self:Picked("auctions")
    tab.slot:SetShown(picked ~= nil)
    if not picked then return end
    local Pane = ns.AuctionBuyPane
    Pane.FillHead(tab.head, picked)
    Pane.FitHead(tab.head, tab.slot)

    local rows = Buying.item and Buying:Rows() or {}
    local note = Buying.state == "waiting" and L["Searching"] or #rows == 0 and L["Nothing found."] or nil
    if not note then rows = OwnUI.Among(picked, rows, Buying:IsCommodity(), Buying:HasMore()) end
    tab.listed:SetData(note and {} or rows)
    tab.note:SetText(note or "")
    tab.note:SetShown(note ~= nil)
    tab.note:ClearAllPoints()
    tab.note:SetPoint("TOPLEFT", tab.listed.body, "TOPLEFT", 0, -ns.AuctionSell.NOTE_DROP)
    tab.note:SetPoint("TOPRIGHT", tab.listed.body, "TOPRIGHT", 0, -ns.AuctionSell.NOTE_DROP)

    local cost = Own:CancelCost(picked.auctionID)
    tab.cost:SetText(cost and Glass.Coins(cost) or "")
    local confirming = Own.armed ~= nil and Own.armed.auctionID == picked.auctionID
    tab.cancel:SetLabel(confirming and L["Confirm"] or L["Cancel"])
    tab.cancel:SetWaiting(confirming and Own:Held())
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

--- Tradeskills' Check Places and Cancel Next, at the foot's right.
function OwnUI:BuildTSFoot(tab, page, ts)
    local cancelNext = Glass.Button(page, ts:Words("Cancel Next"), {
        height = FOOT_BUTTON,
        onClick = function()
            ts:CancelNext()
            OwnUI:DrawSoon("auctions")
        end,
    })
    cancelNext:SetPoint("RIGHT", page, "BOTTOMLEFT", RIGHT, ns.AuctionSell.MIDDLE)
    Hover(cancelNext, ts:Words("Cancels the auction undercut the most. It comes back in the mail."))
    tab.cancelNext = cancelNext
    local checkPlaces = Glass.Button(page, ts:Words("Check Places"), {
        height = FOOT_BUTTON,
        onClick = function()
            ts:CheckPlaces()
            OwnUI:DrawSoon("auctions")
        end,
    })
    checkPlaces:SetPoint("RIGHT", cancelNext, "LEFT", -FOOT_BUTTON_GAP, 0)
    Hover(checkPlaces, ts:Words("Looks up each of your auctions to see how many sell before yours."))
    tab.checkPlaces = checkPlaces
end

--- The line under a name: whose it is (another character's, with how much
--- it is undercut), the price each of a stack, and its place in line or how
--- old its last scan is. For another character's also a shorter line, for
--- when that one has no room.
local function Detail(ts, t, count, unit)
    local parts = {}
    if t.alt then parts[1] = ts:AuctionWho(t) end
    if count > 1 and unit then parts[#parts + 1] = (Glass.Coins(unit) or "") .. " " .. L["each"] end
    parts[#parts + 1] = t.alt and ts:AuctionUnder(t) or not t.alt and ts:AuctionPlace(t) or ts:AuctionScanned(t)
    local short
    if t.alt then
        local under = ts:AuctionUnder(t)
        short = under and parts[1] .. "   " .. under or parts[1]
    end
    return #parts > 0 and table.concat(parts, "   ") or nil, short
end

--- A row for an auction on another character, as Tradeskills last saw it.
local function AltRow(t, order, ts)
    local name, _, quality = ns.ItemInfo(t.link or t.itemID)
    if not name then
        name = type(t.link) == "string" and t.link:match("%[(.-)%]") or nil
        if not name then ns.WaitForItem("auctions", t.itemID) end
    end
    local count = tonumber(t.quantity) or 1
    local badge, color = ts:AuctionBadge(t)
    local detail, short = Detail(ts, t, count, t.unit)
    return { alt = true, name = name or "", quality = quality, icon = ns.ItemIcon(t.itemID), link = t.link,
        count = count, buyout = (tonumber(t.unit) or 0) * count, tsOrder = order, left = t.left,
        leftText = ts:AuctionLeft(t), detail = detail, detailShort = short, badge = badge, badgeColor = color }
end

--- Puts Tradeskills' judgment on our rows, adds your other characters'
--- auctions, and gives back its rows.
function OwnUI:Judge(tab, rows)
    local ts = tab.ts and TSAuctions()
    if not ts then return nil end
    local tsRows = ts:AuctionRows() or {}
    local byID = {}
    for i, t in ipairs(tsRows) do
        if t.mine and t.auctionID then byID[t.auctionID] = { row = t, order = i } end
    end
    for _, row in ipairs(rows) do
        local found = byID[row.auctionID]
        local t = not row.sold and found and found.row or nil
        row.tsOrder = found and found.order or nil
        row.detail = t and Detail(ts, t, row.count, row.unit) or nil
        row.left, row.leftText = t and t.left or nil, t and ts:AuctionLeft(t) or nil
        row.badge, row.badgeColor = nil, nil
        if t then
            row.badge, row.badgeColor = ts:AuctionBadge(t)
            if not row.badge then row.badge, row.badgeColor = ts:AuctionUnder(t), "loss" end
        end
    end
    for i, t in ipairs(tsRows) do
        if t.alt then rows[#rows + 1] = AltRow(t, i, ts) end
    end
    return ts, tsRows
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
        if row.auctionID == tab.picked and not row.sold then return row end
    end
    return nil
end

-- The item of one of our rows, as AuctionBuying takes it.
local function ItemOf(row, commodity)
    return { itemKey = row.itemKey, itemID = type(row.itemKey) == "table" and row.itemKey.itemID or nil,
        name = row.name, quality = row.quality, icon = row.icon, commodity = commodity }
end

-- A bid of the player's as one of the item's listings.
local function ListingOf(row)
    return { auctionID = row.auctionID, count = row.count, bid = row.bid, minBid = row.minBid, buyout = row.buyout,
        timeLeft = row.timeLeft, mine = false, mineBid = not row.outbid, link = row.link }
end

--- Picks one of the player's auctions or bids: the right side shows
--- everyone's listings of its item.
function OwnUI:Pick(kind, row)
    local tab = self.tabs[kind]
    Own:Disarm()
    local same = tab.picked == row.auctionID and Buying.item ~= nil
    tab.picked, tab.opened = row.auctionID, true
    tab.shownBid = nil
    if kind == "auctions" then
        if not same then Buying:Load(ItemOf(row, row.commodity)) end
    elseif same then
        Buying:Pick(row.auctionID)
        ns.AuctionBuyPane:FillBid()
    else
        for _, own in ipairs(Own:Rows(kind)) do
            if own.auctionID == row.auctionID then tab.shownBid = own end
        end
        ns.AuctionBuyPane:Pick(ItemOf(row, false), ListingOf(row))
    end
    self:Draw(kind)
end

--- The right side follows the list: a bid that came in again is told to
--- the pane, and one that is gone empties it.
function OwnUI:Follow(kind, picked)
    local tab = self.tabs[kind]
    if not picked then
        tab.picked, tab.shownBid = nil, nil
        if Buying.tab == kind and Buying.item then
            if kind == "bids" then ns.AuctionBuyPane:Pick(nil) else Buying:Load(nil) end
        end
    elseif kind == "bids" and tab.shownBid ~= picked and Buying.item then
        local moved = tab.shownBid ~= nil and tab.shownBid.minBid ~= picked.minBid
        tab.shownBid = picked
        local item = Buying.item
        item.name, item.quality, item.icon = picked.name, picked.quality, picked.icon
        Buying:Know(ListingOf(picked))
        -- A bid placed empties the boxes: they go on to the next one.
        local Pane = ns.AuctionBuyPane
        if moved and Buying.picked == picked.auctionID and Pane.bidMoney:GetCopper() == 0 then Pane:FillBid() end
    end
end

function OwnUI:Draw(kind)
    local tab = self.tabs[kind]
    if not tab then return end
    local rows = {}
    for i, row in ipairs(Own:Rows(kind)) do rows[i] = row end
    local ts, tsRows
    if kind == "auctions" then
        ts, tsRows = self:Judge(tab, rows)
        self:OpenOnUndercut(tab, rows, ts, tsRows)
    end
    SortRows(rows, tab.sort, kind)
    local list = tab.list
    if Own:State(kind) == "waiting" and #rows == 0 then
        list.emptyText = L["Searching"]
    elseif Own:Answered(kind) then
        list.emptyText = kind == "bids" and L["You have no bids."] or L["You have nothing up for sale."]
    else
        list.emptyText = nil
    end
    local picked = self:Picked(kind)
    self:Follow(kind, picked)
    if kind == "bids" and picked then
        -- Your own bid, while it is the highest, is paid already.
        picked.short = (picked.buyout or 0) > 0
            and not Buying.CanPay(Buying.Cost(picked, picked.buyout, not picked.outbid))
    end
    local Trim = ns.AuctionSell.CoinTrim
    tab.bidTrim, tab.buyoutTrim = Trim(rows, "bid"), Trim(rows, "buyout")
    list:SetData(rows)

    if kind == "auctions" then
        self:DrawYours()
        if ts then
            local undercut = ts:UndercutCount(tsRows)
            local words = ts:Words("Cancel Next")
            tab.cancelNext:SetLabel(undercut > 0 and ("%s (%d)"):format(words, undercut) or words)
            tab.cancelNext:SetEnabled(undercut > 0)
            tab.checkPlaces:SetEnabled(ts:CanCheckPlaces())
        end
    end
end

--- With Tradeskills, Auctions opens on the auction undercut the most: once
--- a visit, and only while nothing was picked.
function OwnUI:OpenOnUndercut(tab, rows, ts, tsRows)
    if not ts or tab.opened or tab.picked or not Own:Answered("auctions") then return end
    local undercut = ts:NextUndercut(tsRows)
    for _, row in ipairs(undercut and rows or {}) do
        if row.auctionID and row.auctionID == undercut.auctionID and not row.sold then
            tab.picked, tab.opened = row.auctionID, true
            Buying:Load(ItemOf(row, row.commodity))
            return
        end
    end
end

function OwnUI:Show(kind)
    if kind == "bids" then
        ns.AuctionBuyPane:ShowOn("bids", self.tabs.bids.slot)
    else
        Buying:Use("auctions")
        -- One listed or cancelled while the tab was away: its item's
        -- listings are old too.
        if Own.stale.auctions and Buying.state == "done" then Buying:Reload() end
    end
    if Own.stale[kind] or Own:State(kind) == nil then Own:Query(kind) end
    self:Draw(kind)
end

function OwnUI:Hide(kind)
    TipLeave()
    Own:Disarm()
    if kind == "bids" then ns.AuctionBuyPane:Leave() end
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
        for _, tab in pairs(OwnUI.tabs) do tab.picked, tab.opened, tab.shownBid = nil, nil, nil end
    end)
    -- The listings of the auction picked came in.
    Buying.watch.auctions = function()
        if Window():Showing("auctions") then OwnUI:DrawYours() end
    end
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
