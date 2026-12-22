--------------------------------------------------------------------------------
-- UI/AuctionSnipe.lua: the Snipe tab, Tradeskills' deal hunter in our
-- auction house (shown only while Tradeskills shows its Snipe tab), in the
-- Buy and Sell look (2026-12-22).
--
-- Left of the line down: Snipe's settings, Tradeskills' own saved keys
-- (Spending Cap:, Double Check Over:, Snipe Below:, Watch:, List: on My
-- Lists, Snipe Sound:). Right: the finds as Snipe's own list orders them, a
-- Buy button and an x on each. The foot: what was spent, how far the pass is
-- (the gold along the foot's line too), Start Sniping or Stop, and Buy It,
-- the one bronze button, which says what the deal waiting comes to.
--
-- Snipe searches and buys (Read/Tradeskills.lua); this file only draws it.
-- The list holds still while the mouse is on it, as the drawer's does, so a
-- row never moves under a click; new finds wait and are counted.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local Snipe = ns.NewModule("AuctionSnipe")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S

local function TS() return ns.Read and ns.Read.Tradeskills end
local function Window() return ns.AuctionWindow end

-- Where things sit, in the mockup's pixels from the window's top left (the
-- foot from its foot), as on Buy and Sell.
local SPLIT = S(780)            -- the line down between the settings and the finds
local PANE_LEFT, PANE_TOP, PANE_WIDTH = S(6), S(104), S(760)
local PAD = S(28)
local LIST_LEFT, RIGHT, LIST_TOP = S(800), S(2860), S(106)
local WORDS_LEFT = S(814)       -- what was spent, and the pass under it
local WORDS_STEP = S(17)        -- each this far from the foot's middle
local WORDS_GAP = S(40)
local FOOT_GAP = S(4)           -- between the rows and the foot's line
local PASS = S(6)               -- the pass line's thickness
local BUTTON = S(52)
local BUTTON_GAP = S(14)
local GAP = S(26)
local WATCH_WASH = 0.16         -- the gold over the picked Watch: choice

local function ItemInfo(itemID)
    local name, link, quality = ns.ItemInfo(itemID)
    if not name then ns.WaitForItem("snipe", itemID) end
    return name, quality, ns.ItemIcon(itemID), link
end

-- The game's quality color, poor, rare and epic a lighter shade on the
-- glass (Theme.QualityColor).
local function QualityColor(quality)
    local r, g, b = Theme.QualityColor(quality)
    if r then return r, g, b end
    return Theme.Unpack("text")
end

local function Tip(owner, words)
    local tip = rawget(_G, "GameTooltip")
    if type(tip) ~= "table" or not words then return end
    tip:SetOwner(owner, "ANCHOR_TOP")
    tip:SetText(words, 1, 1, 1, 1, true)
    tip:Show()
end

local function TipLeave()
    local tip = rawget(_G, "GameTooltip")
    if type(tip) == "table" then tip:Hide() end
end

local function Hover(control, words)
    if not words then return end
    control:HookScript("OnEnter", function(self) Tip(self, words) end)
    control:HookScript("OnLeave", TipLeave)
end

local function Typing(boxes)
    for _, box in ipairs(boxes) do
        if box.HasFocus and box:HasFocus() then return true end
    end
    return false
end

--- Greys out a box (or a MoneyInput's three) and stops typing in it.
local function Lock(boxes, locked)
    for _, box in ipairs(boxes) do
        box:EnableMouse(not locked)
        if locked then box:ClearFocus() end
        box:SetAlpha(locked and 0.5 or 1)
    end
end

--------------------------------------------------------------------------------
-- Rows
--------------------------------------------------------------------------------

Snipe.trim = {}     -- coin columns left off at the right of each money column

local function MakeRow(row)
    local ts = TS()
    local ignore = Glass.Button(row, "x",
        { width = Z.rowButton, height = Z.rowButton, size = Z.fontSmall, mark = "close_x" })
    ignore:SetPoint("RIGHT", row, "RIGHT", -Z.rowPad, 0)
    ignore:SetScript("OnClick", function()
        if row.data then TS():SnipeIgnore(row.data) end
    end)
    Hover(ignore, ts:Words("Hides this from Snipe. Restore it in Settings."))
    row.ignore = ignore

    local buy = Glass.Button(row, ts:Words("Buy"), { height = S(44), size = Z.fontSmall })
    buy:SetPoint("RIGHT", ignore, "LEFT", -S(12), 0)
    buy:SetScript("OnClick", function()
        if row.data then TS():SnipeRowBuy(row.data) end
    end)
    row.buy = buy

    -- How long a material's price holds, a thin gold line under Buy.
    local hold = buy:CreateTexture(nil, "OVERLAY")
    Glass.Fill(hold, "accentHi")
    hold:SetHeight(S(3))
    hold:SetPoint("BOTTOMLEFT", buy, "BOTTOMLEFT", S(6), S(4))
    hold:Hide()
    row.hold = hold

    local detail = Glass.Text(row, Z.fontSmall, "muted")
    detail:SetPoint("LEFT", row.cells.name, "LEFT", 0, -Z.rowTwoStep)
    detail:SetPoint("RIGHT", row.cells.name, "RIGHT", 0, -Z.rowTwoStep)
    detail:SetJustifyH("LEFT")
    row.detail = detail
    local NewCoins = ns.AuctionSell.NewCoins
    row.worthCoins, row.priceCoins, row.dealCoins = NewCoins(row), NewCoins(row), NewCoins(row)
end

local function FillRow(row, find)
    local ts = TS()
    local name, quality, icon = ItemInfo(find.itemID)
    row.icon:SetTexture(icon)
    row.iconEdge:SetQuality(quality)
    row.cells.name:SetText(name or ts:Words("that item"))
    row.cells.name:SetTextColor(QualityColor(quality))

    local CoinsIn, trim = ns.AuctionSell.CoinsIn, Snipe.trim
    CoinsIn(row.worthCoins, row.cells.average, find.worth, trim.worth)
    CoinsIn(row.priceCoins, row.cells.price, find.price, trim.price)
    local deal, profit = ts:SnipeDeal(find)
    CoinsIn(row.dealCoins, row.cells.deal, profit, trim.profit, "good")
    row.cells.deal:SetText(deal)
    row.cells.deal:SetTextColor(Theme.Unpack("good"))

    local qty = ts:SnipeQuantity(find)
    if find.fromScan then
        local scan = Theme.Paint("accent", ts:Words("Last Scan"))
        qty = qty ~= "" and (qty .. "   " .. scan) or scan
    end
    row.detail:SetText(qty)
    row.owner:SetCellY(row, "name", qty ~= "" and Z.rowTwoLift or 0)

    local text, can = ts:SnipeRowState(find)
    row.buy:SetLabel(text)
    row.buy:SetEnabled(can)
    row.ignore:SetShown(find.kind ~= "lists")
    Snipe:DressHold(row)
end

local function RowEnter(row, find)
    local ts = TS()
    -- Hold the list still while the mouse is on it.
    if not ts:SnipeHeld() then
        ts:SnipeHold(true)
        Snipe:DrawSoon()
    end
    local tip = rawget(_G, "GameTooltip")
    if type(tip) ~= "table" then return end
    tip:SetOwner(row, "ANCHOR_LEFT")
    if type(tip.SetItemByID) == "function" then pcall(tip.SetItemByID, tip, find.itemID) end
    local line = ts:SnipeHover(find)
    if line then tip:AddLine(line, 1, 1, 1, true) end
    if find.fromScan then tip:AddLine(ts:Words("From your last scan. Snipe checks it first."), 1, 1, 1, true) end
    tip:Show()
end

local function RowLeave()
    TipLeave()
    -- Let the list go once the mouse has left it (not when it moved onto a
    -- row's own button).
    ns.Coalesce("auctionSnipe.leave", 0.1, function()
        if Snipe.finds and not Snipe.finds:IsMouseOver() and TS():SnipeHeld() then
            TS():SnipeHold(false)
            Snipe:Draw()
        end
    end)
end

--------------------------------------------------------------------------------
-- Building
--------------------------------------------------------------------------------

--- The gold over the picked Watch: choice: a faint wash and a left edge,
--- as on a picked row, so the bronze is Buy It's alone.
local function DressWatch(button, picked)
    if picked and not button.wash then
        local wash = button:CreateTexture(nil, "ARTWORK", nil, 7)
        Glass.Fill(wash, "accent")
        wash:SetAlpha(WATCH_WASH)
        wash:SetAllPoints(button)
        local edge = button:CreateTexture(nil, "OVERLAY")
        Glass.Vertical(edge, "pickedEdgeTop", "pickedEdgeBottom")
        edge:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
        edge:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, 0)
        edge:SetWidth(S(5))
        button.wash, button.washEdge = wash, edge
    end
    if button.wash then
        button.wash:SetShown(picked)
        button.washEdge:SetShown(picked)
    end
    button:SetStyle(picked and "chosen" or "plain", button.lit)
end

local function Label(parent, text)
    local label = Glass.Text(parent, Z.fontRow, "label")
    label:SetJustifyH("LEFT")
    label:SetWordWrap(true)
    label:SetWidth(PANE_WIDTH - 2 * PAD)
    label:SetText(text)
    return label
end

function Snipe:BuildPane(page)
    local ts = TS()
    local pane = CreateFrame("Frame", nil, page)
    pane:SetPoint("TOPLEFT", page, "TOPLEFT", PANE_LEFT, -PANE_TOP)
    pane:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", PANE_LEFT + PANE_WIDTH, ns.AuctionSell.FOOT_LINE + FOOT_GAP)
    self.pane = pane

    -- Spending Cap:
    local capLabel = Label(pane, ts:Words("Spending Cap:"))
    capLabel:SetPoint("TOPLEFT", pane, "TOPLEFT", PAD, -PAD)
    local cap = Glass.MoneyInput(pane)
    cap:SetPoint("TOPLEFT", capLabel, "BOTTOMLEFT", 0, -S(10))
    cap.OnChange = function(copper) TS():SetSnipeCap(copper) end
    self.cap = cap

    -- Double Check Over: a buy this big or bigger takes a second click.
    local confirmLabel = Label(pane, ts:Words("Double Check Over:"))
    confirmLabel:SetPoint("TOPLEFT", cap, "BOTTOMLEFT", 0, -GAP)
    local confirm = Glass.MoneyInput(pane)
    confirm:SetPoint("TOPLEFT", confirmLabel, "BOTTOMLEFT", 0, -S(10))
    confirm.OnChange = function(copper) TS():SetSnipeConfirmOver(copper) end
    self.confirm = confirm

    -- Snipe Below: 10 to 95, and "% of worth".
    local belowLabel = Label(pane, ts:Words("Snipe Below:"))
    belowLabel:SetPoint("TOPLEFT", confirm, "BOTTOMLEFT", 0, -GAP)
    local pct = Glass.Input(pane, { numeric = true, width = S(110) })
    pct:SetPoint("TOPLEFT", belowLabel, "BOTTOMLEFT", 0, -S(10))
    pct:SetJustifyH("RIGHT")
    pct:SetMaxLetters(2)
    pct:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    pct:HookScript("OnEditFocusLost", function(self)
        local n = tonumber(self:GetText())
        if n then TS():SetSnipePercent(n) end
        self:SetText(tostring(TS():SnipePercent()))
    end)
    self.pct = pct
    local sign = Glass.Text(pane, Z.fontRow, "muted")
    sign:SetPoint("LEFT", pct, "RIGHT", S(12), 0)
    sign:SetText(ts:Words("% of worth"))
    self.sign = sign

    -- Watch: four choices, two to a line.
    local watchLabel = Label(pane, ts:Words("Watch:"))
    watchLabel:SetPoint("TOPLEFT", pct, "BOTTOMLEFT", 0, -GAP)
    local half = math.floor((PANE_WIDTH - 2 * PAD - S(12)) / 2)
    self.watchButtons = {}
    for i, option in ipairs(ts:SnipeWatchOptions()) do
        local button = Glass.Button(pane, option.text, { width = half, height = BUTTON, size = Z.fontSmall })
        button.label:SetWidth(half - S(16))
        button.label:SetWordWrap(true)
        local line = math.floor((i - 1) / 2)
        local x = ((i - 1) % 2) * (half + S(12))
        button:SetPoint("TOPLEFT", watchLabel, "BOTTOMLEFT", x, -S(10) - line * (BUTTON + S(12)))
        button:SetScript("OnClick", function()
            TS():SetSnipeWatch(option.value)
            Snipe:Draw()
        end)
        button.value = option.value
        self.watchButtons[i] = button
    end
    local lastWatch = self.watchButtons[#self.watchButtons]

    -- Snipe Sound: under Watch:.
    local sound = Glass.Switch(pane, ts:Words("Snipe Sound:"))
    sound:SetPoint("TOPLEFT", watchLabel, "BOTTOMLEFT", 0, -S(10) - 2 * (BUTTON + S(12)) - GAP + S(12))
    sound:SetWidth(PANE_WIDTH - 2 * PAD)
    sound.OnChange = function(on) TS():SetSnipeSound(on) end
    self.sound = sound

    -- List: on My Lists only. All Lists, then each list.
    local listLabel = Label(pane, ts:Words("List:"))
    listLabel:SetPoint("TOPLEFT", sound, "BOTTOMLEFT", 0, -GAP)
    self.listLabel = listLabel
    local picker = Glass.List(pane, {
        noHeading = true,
        rowHeight = S(50),
        fontSize = Z.fontSmall,
        columns = { { key = "name", label = "" } },
        fill = function(row, option)
            row.cells.name:SetText(option.text)
            row.cells.name:SetTextColor(Theme.Unpack(option.value == Snipe.listPick and "accentHi" or "label"))
        end,
        onClick = function(_, option)
            TS():SetSnipeList(option.value)
            Snipe:Draw()
        end,
    })
    picker:SetPoint("TOPLEFT", listLabel, "BOTTOMLEFT", -S(10), -S(10))
    picker:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -PAD + S(10), 0)
    picker:SetPicked(function(option) return option.value == Snipe.listPick end)
    self.picker = picker
    self.lastWatch = lastWatch
end

function Snipe:Build(page)
    self.page = page
    local ts = TS()
    local Sell = ns.AuctionSell
    local k = Sell.STRIP
    Sell.NewLines(page, SPLIT)
    self:BuildPane(page)

    local finds = Glass.List(page, {
        icon = true,
        headingAtName = true,
        iconSize = Z.iconTwo,
        rowHeight = Z.rowTwo,
        columns = {
            { key = "name", label = ts:Words("Item"), sort = true },
            { key = "average", label = ts:Words("Average"), width = S(250), align = "RIGHT", sort = true },
            { key = "price", label = ts:Words("Price"), width = S(250), align = "RIGHT", sort = true },
            { key = "deal", label = ts:Words("Under Average"), width = S(300), align = "RIGHT", sort = true },
            { key = "act", label = "", width = S(400) },
        },
        make = MakeRow,
        fill = FillRow,
        onClick = function(row, find, mouse)
            if ns.CallGlobal("IsModifiedClick") then
                local _, _, _, link = ItemInfo(find.itemID)
                if link then ns.CallGlobal("HandleModifiedItemClick", link) end
                return
            end
            TS():SnipeClickRow(find, mouse)
        end,
        onEnter = RowEnter,
        onLeave = RowLeave,
    })
    finds:SetPoint("TOPLEFT", page, "TOPLEFT", LIST_LEFT, -LIST_TOP)
    finds:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", RIGHT, Sell.FOOT_LINE + FOOT_GAP)
    Sell.CenterEmpty(finds, page, LIST_LEFT, RIGHT)
    finds.OnSort = function(key) TS():SnipeSortBy(key) end
    finds:SetPicked(function(find) return TS():SnipeBusy(find) end)
    self.finds = finds

    -- "3 new" while the list holds still; a click lets it go.
    local newer = Glass.Button(page, "", { height = S(40), size = Z.fontSmall })
    newer:SetPoint("TOPRIGHT", page, "TOPLEFT", RIGHT - S(18), -(LIST_TOP + S(5)))
    newer:SetScript("OnClick", function()
        TS():SnipeHold(false)
        Snipe:Draw()
    end)
    newer:Hide()
    self.newer = newer

    -- The foot: Buy It, Start Sniping or Stop, then what was spent with the
    -- pass under it.
    local buyTop = Glass.Button(page, ts:Words("Buy It"), { main = true, height = k.POST_HEIGHT })
    buyTop:SetPoint("RIGHT", page, "BOTTOMLEFT", RIGHT - k.STRIP_PAD, Sell.MIDDLE)
    buyTop:SetScript("OnClick", function()
        TS():SnipeBuyTop()
        Snipe:Draw()
    end)
    self.buyTop = buyTop
    local go = Glass.Button(page, ts:Words("Start Sniping"), { height = k.MAX_HEIGHT })
    go:SetPoint("RIGHT", buyTop, "LEFT", -BUTTON_GAP, 0)
    go:SetScript("OnClick", function()
        TS():SnipeToggle()
        Snipe:Draw()
    end)
    self.go = go

    local summary = Glass.Text(page, Z.fontRow, "text")
    summary:SetJustifyH("LEFT")
    self.summary = summary
    local pass = Glass.Text(page, Z.fontSmall, "muted")
    pass:SetPoint("LEFT", page, "BOTTOMLEFT", WORDS_LEFT, Sell.MIDDLE - WORDS_STEP)
    pass:SetJustifyH("LEFT")
    self.pass = pass
    -- How far the pass is, in gold over the foot's line.
    local fill = CreateFrame("Frame", nil, page)
    fill:SetFrameLevel((page:GetFrameLevel() or 1) + 10)
    local gold = fill:CreateTexture(nil, "ARTWORK")
    gold:SetAllPoints(fill)
    Glass.Fill(gold, "accent")
    fill:SetHeight(PASS)
    fill:SetPoint("TOPLEFT", page, "BOTTOMLEFT", LIST_LEFT, Sell.FOOT_LINE + S(1))
    fill:Hide()
    self.fill = fill

    -- Times a material's price: runs only while one is held for a click.
    local timer = CreateFrame("Frame", nil, page)
    local since = 0
    timer:SetScript("OnUpdate", function(frame, elapsed)
        since = since + (elapsed or 0)
        if since < 0.2 then return end
        since = 0
        if not Snipe:DressHold() then frame:Hide() end
    end)
    timer:Hide()
    self.timer = timer
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------

--- The gold line under the Buy button of the row being paid for. Returns
--- true while one shows.
function Snipe:DressHold(only)
    local finds = self.finds
    if not finds then return false end
    local share, find = TS():SnipeHoldShare()
    local on = false
    for _, row in ipairs(finds.rows or {}) do
        if not only or row == only then
            -- A row being filled (`only`) shows right after.
            if share and (only or row:IsShown()) and row.data == find then
                local width = (row.buy:GetWidth() or 0) - S(12)
                row.hold:SetWidth(math.max(1, width * share))
                row.hold:Show()
                on = true
            else
                row.hold:Hide()
            end
        end
    end
    if on and self.timer and not self.timer:IsShown() then self.timer:Show() end
    return on
end

--- The settings, from Tradeskills' saved keys. A box being typed in is left
--- alone.
function Snipe:DrawPane()
    local ts = TS()
    local running = ts:SnipeRunning()
    local watch = ts:SnipeWatch()
    if not Typing(self.cap.boxes) then self.cap:SetCopper(ts:SnipeCap()) end
    if not Typing(self.confirm.boxes) then self.confirm:SetCopper(ts:SnipeConfirmOver()) end
    if not Typing({ self.pct }) then self.pct:SetText(tostring(ts:SnipePercent())) end
    -- The cap holds while Snipe runs; Snipe Below has no say on Below Vendor.
    Lock(self.cap.boxes, running)
    Lock({ self.pct }, running or watch == "vendor")
    self.sign:SetAlpha((running or watch == "vendor") and 0.5 or 1)
    for _, button in ipairs(self.watchButtons) do DressWatch(button, button.value == watch) end
    local listing = watch == "lists"
    self.listLabel:SetShown(listing)
    self.picker:SetShown(listing)
    if listing then
        self.listPick = ts:SnipeList() or 0
        self.picker:SetData(ts:SnipeListOptions())
    end
    self.sound:SetOn(ts:SnipeSound())
end

--- Column headings: Below Vendor shows what a vendor pays and the profit,
--- My Lists the most you'll pay and the deal.
function Snipe:DrawHeadings()
    local ts = TS()
    local finds = self.finds
    if not finds.headings then return end
    local watch = ts:SnipeWatch()
    local average, deal = ts:Words("Average"), ts:Words("Under Average")
    if watch == "vendor" then
        average, deal = ts:Words("Vendor"), ts:Words("Profit")
    elseif watch == "lists" then
        average = (ts:Words("Most I'll Pay:"):gsub("%s*[:\239\188\154]+%s*$", ""))
        deal = ts:Words("Deal")
    end
    finds.headings.average.text:SetText(average)
    finds.headings.deal.text:SetText(deal)
    local key, down = ts:SnipeSort()
    finds:SetSort(key, down)
end

function Snipe:DrawFoot()
    local ts = TS()
    local summary, line = ts:SnipeSummary()
    self.summary:SetText(summary)
    self.pass:SetText(line or "")
    self.summary:ClearAllPoints()
    self.summary:SetPoint("LEFT", self.page, "BOTTOMLEFT", WORDS_LEFT,
        ns.AuctionSell.MIDDLE + (line and WORDS_STEP or 0))
    -- Up to Start Sniping, wherever Buy It's words put it.
    local room = RIGHT - ns.AuctionSell.STRIP.STRIP_PAD - (self.buyTop:GetWidth() or 0) - BUTTON_GAP
        - (self.go:GetWidth() or 0) - WORDS_GAP - WORDS_LEFT
    self.summary:SetWidth(math.max(1, room))
    self.pass:SetWidth(math.max(1, room))
    local checked, total = ts:SnipeProgress()
    self.fill:SetShown(checked ~= nil and checked > 0)
    if checked and checked > 0 then
        self.fill:SetWidth(math.max(1, (RIGHT - LIST_LEFT) * math.min(1, checked / total)))
    end
end

function Snipe:Draw()
    if not self.page or not Window():Showing("snipe") then return end
    local ts = TS()
    self:DrawPane()
    self:DrawHeadings()

    local rows = ts:SnipeFinds()
    local CoinTrim, trim = ns.AuctionSell.CoinTrim, self.trim
    trim.worth, trim.price = CoinTrim(rows, "worth"), CoinTrim(rows, "price")
    trim.profit = CoinTrim(rows, function(find) return (select(2, ts:SnipeDeal(find))) end)
    self.finds:SetData(rows)
    self.finds:SetEmpty(#rows == 0 and ts:SnipeEmpty() or nil)
    local waiting = ts:SnipeHeld() and ts:SnipeNewCount() or 0
    if waiting > 0 then self.newer:SetLabel(ts:Format("%d new", waiting)) end
    self.newer:SetShown(waiting > 0)

    self.go:SetLabel(ts:Words(ts:SnipeRunning() and "Stop" or "Start Sniping"))
    local label, can = ts:SnipeTop()
    self.buyTop:SetLabel(label)
    self.buyTop:SetWidth(math.max(ns.AuctionSell.STRIP.POST_WIDTH, self.buyTop:GetWidth() or 0))
    self.buyTop:SetEnabled(can)
    self:DrawFoot()
end

function Snipe:DrawSoon()
    ns.Coalesce("auctionSnipe.draw", 0.05, function() Snipe:Draw() end)
end

-- A name the game loads late takes the place of "that item".
ns.OnItemLoaded("snipe", function()
    if Snipe.finds and Window():Showing("snipe") then Snipe.finds:Refresh() end
end)

-- Hooked once each (the same function, so never added twice).
local function Moved()
    if Window():Showing("snipe") then Snipe:DrawSoon() end
end

local function Passed()
    if Window():Showing("snipe") then
        ns.Coalesce("auctionSnipe.pass", 0.2, function() Snipe:DrawFoot() end)
    end
end

local function Hook()
    local ts = TS()
    ts:WatchSnipe(Moved)
    ts:WatchSnipePass(Passed)
end

function Snipe:Show()
    local ts = TS()
    Hook()
    -- The drawer's own Snipe list stands down while ours shows: the drawer
    -- stands on a view with no wheel job (Logic/AuctionWheel.lua).
    ts:SnipeSeen(true)
    self:Draw()
end

function Snipe:Hide()
    TipLeave()
    local ts = TS()
    if ts then ts:SnipeSeen(false) end
    if self.timer then self.timer:Hide() end
end

Window():RegisterTab("snipe", {
    order = 7,
    label = function() return TS():Words("Snipe") end,
    when = function() return TS() ~= nil and TS():ShowsSnipe() end,
    build = function(page) Snipe:Build(page) end,
    show = function() Snipe:Show() end,
    hide = function() Snipe:Hide() end,
})
