--------------------------------------------------------------------------------
-- UI/AuctionReady.lua: Tradeskills' Ready to Sell on our Sell tab.
--
-- When Tradeskills is loaded, the Sell tab's left column shows its Ready to
-- Sell list in place of In Your Bags: each row with List (Tradeskills' own
-- words for what the click does: List, Check Price, List It, Sell Anyway)
-- and the x that hides an item, then List Next at the foot, with Queue All
-- when Queue From Sell List has crafts to queue. Above it, Tradeskills'
-- switches (Hide Losses, Overcutting, Crafted Only), Hidden (n) and, while
-- something waits, Butler's waiting strip.
--
-- Tradeskills' own code works it all out (Read/Tradeskills.lua); this file
-- only draws it. A click on a row puts the item in our post form at
-- Tradeskills' price.
--------------------------------------------------------------------------------

local _, ns = ...

local Ready = ns.NewModule("AuctionReady")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S

local function TS() return ns.Read and ns.Read.Tradeskills end
local function Window() return ns.AuctionWindow end
local function Selling() return ns.AuctionSelling end

local LEFT, TOP = S(16), S(90)
local WIDTH, HEIGHT = S(1000), S(1020)
local GAP = S(18)
local ROW = S(88)
local FOOT = S(84)
local BUTTON = S(46)
local HIDE = S(42)

-- Tradeskills' color names in ours.
local COLORS = { profit = "good", loss = "bad", warn = "warn", muted = "muted", accent = "accent", dim = "muted" }
local function Color(key) return COLORS[key] or key or "muted" end

--- Is Tradeskills here with what Ready to Sell needs?
function Ready:Active()
    local ts = TS()
    return ts ~= nil and ts:HasSell()
end

local function QualityColor(itemID)
    local _, _, quality = ns.CallGlobal("GetItemInfo", itemID)
    local colors = rawget(_G, "ITEM_QUALITY_COLORS")
    local color = type(colors) == "table" and quality and colors[quality]
    if type(color) == "table" and color.r then return color.r, color.g, color.b end
    return Theme.Unpack("text")
end

local function Icon(itemID)
    local item = rawget(_G, "C_Item")
    if type(item) == "table" and type(item.GetItemIconByID) == "function" then
        local ok, icon = pcall(item.GetItemIconByID, itemID)
        if ok and icon then return icon end
    end
    local icon = ns.CallGlobal("GetItemIcon", itemID)
    return icon
end

local function ItemName(line)
    if type(line.label) == "string" and line.label ~= "" then return line.label end
    local name = ns.CallGlobal("GetItemInfo", line.itemID)
    return name or ""
end

--------------------------------------------------------------------------------
-- Rows
--------------------------------------------------------------------------------

local function MakeRow(row)
    local name = row.cells.name
    local detail = Glass.Text(row, Z.fontSmall, "muted")
    detail:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -S(6))
    detail:SetPoint("TOPRIGHT", name, "BOTTOMRIGHT", 0, -S(6))
    detail:SetJustifyH("LEFT")
    detail:SetWordWrap(true)
    row.detail = detail

    local hide = Glass.Button(row, "x", { width = HIDE, height = HIDE, size = Z.fontSmall })
    hide:SetPoint("RIGHT", row, "RIGHT", -Z.rowPad, 0)
    hide:SetScript("OnClick", function() if row.data then TS():HideLine(row.data) end end)
    row.hide = hide

    local list = Glass.Button(row, TS():Words("List"), { height = BUTTON, size = Z.fontSmall })
    list:SetPoint("RIGHT", hide, "LEFT", -S(12), 0)
    list:SetScript("OnClick", function()
        if not row.data then return end
        local shift = ns.CallGlobal("IsShiftKeyDown") and true or false
        TS():ListLine(row.data, shift)
        Ready:DrawSoon()
    end)
    row.list = list

    local skip = Glass.Button(row, TS():Words("Skip"), { height = BUTTON, size = Z.fontSmall })
    skip:SetPoint("RIGHT", list, "LEFT", -S(10), 0)
    skip:SetScript("OnClick", function() if row.data then TS():SkipLine(row.data) end end)
    skip:Hide()
    row.skip = skip
end

local function FillRow(row, line)
    local ts = TS()
    row.icon:SetTexture(Icon(line.itemID))
    row.cells.name:SetText(ItemName(line))
    if line.held then
        row.cells.name:SetTextColor(Theme.Unpack("muted"))
    elseif line.atALoss then
        row.cells.name:SetTextColor(Theme.Unpack("bad"))
    else
        row.cells.name:SetTextColor(QualityColor(line.itemID))
    end

    local text, color = ts:LineDetail(line)
    local note, noteColor, replaces = ts:LineNote(line)
    if note and replaces then
        text, color = tostring(note), Color(noteColor)
    elseif note then
        text = text .. "   " .. Theme.Paint(Color(noteColor), tostring(note))
    end
    row.detail:SetText(text)
    row.detail:SetTextColor(Theme.Unpack(Color(color)))

    row.list:SetLabel(ts:LineButton(line))
    row.list:SetEnabled(line.unitPrice ~= nil)
    row.skip:SetShown(ts:LineState(line) == "asking")
end

local function RowEnter(row, line)
    local tip = rawget(_G, "GameTooltip")
    if type(tip) ~= "table" then return end
    tip:SetOwner(row, "ANCHOR_RIGHT")
    if line.link and type(tip.SetHyperlink) == "function" then
        pcall(tip.SetHyperlink, tip, line.link)
    elseif type(tip.SetItemByID) == "function" then
        pcall(tip.SetItemByID, tip, line.itemID)
    end
    local hover = TS():LineHover(line)
    if hover and type(tip.AddLine) == "function" then
        pcall(tip.AddLine, tip, " ")
        pcall(tip.AddLine, tip, hover, 1, 1, 1, true)
    end
    tip:Show()
end

local function TipLeave()
    local tip = rawget(_G, "GameTooltip")
    if type(tip) == "table" then tip:Hide() end
end

--------------------------------------------------------------------------------
-- The switches and the waiting strip
--------------------------------------------------------------------------------

local function SwitchWidth(switch)
    local words = switch.label:GetStringWidth() or 0
    return math.ceil(words + Z.rowPad + Z.switchWidth)
end

local function MakeSwitch(parent, which)
    local ts = TS()
    local label, hover = ts:SwitchWords(which)
    local switch = Glass.Switch(parent, label, { size = Z.fontSmall })
    switch.which = which
    switch.OnChange = function(on) TS():SetSwitch(which, on) Ready:DrawSoon() end
    if hover then
        switch:HookScript("OnEnter", function(self)
            local tip = rawget(_G, "GameTooltip")
            if type(tip) ~= "table" then return end
            tip:SetOwner(self, "ANCHOR_TOP")
            tip:SetText(hover, 1, 1, 1, 1, true)
            tip:Show()
        end)
        switch:HookScript("OnLeave", TipLeave)
    end
    return switch
end

--- Lays `parts` left to right from (0, -top) in the column, wrapping when a
--- line is full. Gives the height used.
local function Flow(parts, top)
    local x, line, lines = 0, 0, 0
    for _, part in ipairs(parts) do
        if part:IsShown() then
            local width = part:GetWidth() or 0
            if x > 0 and x + width > WIDTH then
                x, line = 0, line + 1
            end
            part:ClearAllPoints()
            part:SetPoint("TOPLEFT", Ready.page, "TOPLEFT", LEFT + x, -(top + line * Z.switchRow))
            x = x + width + GAP * 2
            lines = line + 1
        end
    end
    return lines * Z.switchRow
end

--------------------------------------------------------------------------------
-- Building and drawing
--------------------------------------------------------------------------------

function Ready:Build(page)
    if self.built or not self:Active() then return end
    self.built = true
    self.page = page
    local ts = TS()

    self.switches = {}
    for _, which in ipairs({ "losses", "overcut", "crafted" }) do
        local switch = MakeSwitch(page, which)
        switch:SetWidth(SwitchWidth(switch))
        self.switches[#self.switches + 1] = switch
    end
    local hidden = Glass.Button(page, ts:Format("Hidden (%d)", 0), { height = BUTTON, size = Z.fontSmall })
    hidden:SetScript("OnClick", function(button) TS():ToggleHidden(button) end)
    self.hidden = hidden

    local waitCount = CreateFrame("Frame", nil, page)
    waitCount:SetHeight(Z.switchRow)
    waitCount.text = Glass.Text(waitCount, Z.fontSmall, "warn")
    waitCount.text:SetPoint("LEFT", waitCount, "LEFT", 0, 0)
    self.waitCount = waitCount
    local showWaiting = MakeSwitch(page, "waiting")
    self.showWaiting = showWaiting
    local sellWaiting = Glass.Button(page, ts:Words("Sell All Waiting"), { height = BUTTON, size = Z.fontSmall })
    sellWaiting:SetScript("OnClick", function() TS():SellAllWaiting() Ready:DrawSoon() end)
    self.sellWaiting = sellWaiting

    local list = Glass.List(page, {
        icon = true,
        rowHeight = ROW,
        columns = {
            { key = "name", label = ts:Words("Ready to Sell"), y = S(16) },
            { key = "act", label = "", width = S(330) },
        },
        make = MakeRow,
        fill = FillRow,
        onClick = function(row, line)
            if ns.CallGlobal("IsModifiedClick") and line.link then
                ns.CallGlobal("HandleModifiedItemClick", line.link)
                return
            end
            Ready:Pick(line)
        end,
        onEnter = RowEnter,
        onLeave = TipLeave,
    })
    list:SetPicked(function(line)
        local item = Selling().item
        return item ~= nil and item.itemID == line.itemID
    end)
    self.list = list

    local listNext = Glass.Button(page, ts:Words("List Next"), { main = true, height = S(60) })
    listNext:SetPoint("BOTTOMRIGHT", page, "TOPLEFT", LEFT + WIDTH, -(TOP + HEIGHT))
    listNext:SetScript("OnClick", function() TS():ListNext() Ready:DrawSoon() end)
    self.listNext = listNext

    local queueAll = Glass.Button(page, ts:Format("Queue All (%d)", 0), { height = S(60) })
    queueAll:SetPoint("RIGHT", listNext, "LEFT", -S(14), 0)
    queueAll:SetScript("OnClick", function() TS():QueueAll() Ready:DrawSoon() end)
    queueAll:Hide()
    self.queueAll = queueAll

    self.parts = { list, listNext, queueAll, waitCount, showWaiting, sellWaiting, hidden }
    for _, switch in ipairs(self.switches) do self.parts[#self.parts + 1] = switch end
    self:Hide()
end

--- Lays the strips and the list under them.
function Ready:Lay()
    local ts = TS()
    for _, switch in ipairs(self.switches) do
        switch:SetOn(ts:SwitchOn(switch.which))
        local usable = ts:SwitchUsable(switch.which)
        switch:SetAlpha(usable and 1 or 0.4)
        switch:EnableMouse(usable)
    end
    local hiddenCount = ts:HiddenCount()
    self.hidden:SetShown(hiddenCount > 0)
    if hiddenCount > 0 then self.hidden:SetLabel(ts:Format("Hidden (%d)", hiddenCount)) end

    local strip = {}
    for _, switch in ipairs(self.switches) do strip[#strip + 1] = switch end
    strip[#strip + 1] = self.hidden
    local used = Flow(strip, TOP)

    local waiting = ts:WaitingCount()
    local waitShown = waiting > 0
    for _, part in ipairs({ self.waitCount, self.showWaiting, self.sellWaiting }) do part:SetShown(waitShown) end
    if waitShown then
        self.waitCount.text:SetText(ts:Format("Waiting: %d", waiting))
        self.waitCount:SetWidth(math.ceil((self.waitCount.text:GetStringWidth() or 0) + S(4)))
        self.showWaiting:SetOn(ts:SwitchOn("waiting"))
        self.showWaiting:SetWidth(SwitchWidth(self.showWaiting))
        used = used + Flow({ self.waitCount, self.showWaiting, self.sellWaiting }, TOP + used)
    end

    local listTop = TOP + used + S(10)
    self.list:ClearAllPoints()
    self.list:SetPoint("TOPLEFT", self.page, "TOPLEFT", LEFT, -listTop)
    self.list:SetSize(WIDTH, HEIGHT - (listTop - TOP) - FOOT)
end

function Ready:Draw()
    if not self.built or not self.shown then return end
    if not self:Active() then return end
    local ts = TS()
    self:Lay()
    local lines = ts:SellLines() or {}
    self.list:SetData(lines)
    self.list:SetEmpty(#lines == 0 and (ts:SellEmptyText() or "") or nil)

    local label, can = ts:ListNextButton()
    self.listNext:SetLabel(label)
    self.listNext:SetEnabled(can)
    local queue = ts:QueueAllCount()
    self.queueAll:SetShown(queue > 0)
    if queue > 0 then self.queueAll:SetLabel(ts:Format("Queue All (%d)", queue)) end
    Window():UpdateWorth()
end

function Ready:DrawSoon()
    ns.Coalesce("auctionReady.draw", 0.05, function() Ready:Draw() end)
end

function Ready:Show()
    if not self.built then return end
    self.shown = true
    for _, part in ipairs(self.parts) do part:Show() end
    self:Hook()
    TS():KeepSellView()
    self:Draw()
end

function Ready:Hide()
    self.shown = false
    TipLeave()
    for _, part in ipairs(self.parts or {}) do part:Hide() end
end

--- Puts a Ready to Sell item in our post form, at Tradeskills' price and
--- amount.
function Ready:Pick(line)
    local bags = ns.SellBags
    bags:Read()
    local row = bags:ByItem(line.itemID)
    if not row then return end
    local selling = Selling()
    selling:Pick(row)
    if line.postQuantity then selling:SetQuantity(line.postQuantity) end
    if line.unitPrice then selling:SetPrice(line.unitPrice, true) end
    ns.AuctionSell:FillForm()
    self.list:Refresh()
end

local function Changed()
    if Ready.shown then Ready:DrawSoon() end
    local window = Window()
    if window.frame and window.frame:IsShown() then window:UpdateWorth() end
end

--- Hears the drawer work its rows out (once; again later if Tradeskills was
--- not in yet).
function Ready:Hook()
    local ts = TS()
    if not (ts and ts:Present()) then return end
    ts:WatchSell(Changed)
    ts:After("PostPanel", "RedoRow", Changed)
end

function Ready:OnLoad()
    self:Hook()
end
