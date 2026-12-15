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
-- Tradeskills' price; a right-click opens Tradeskills' Keep on This
-- Character box. The hover is Tradeskills' own card, the price line ends
-- with its trend, and Shift held over List on a row it holds back reads
-- List Anyway.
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
    local _, _, quality = ns.ItemInfo(itemID)
    local colors = rawget(_G, "ITEM_QUALITY_COLORS")
    local color = type(colors) == "table" and quality and colors[quality]
    if type(color) == "table" and color.r then return color.r, color.g, color.b end
    return Theme.Unpack("text")
end

local function Icon(itemID)
    return ns.ItemIcon(itemID)
end

local function ItemName(line)
    if type(line.label) == "string" and line.label ~= "" then return line.label end
    local name = ns.ItemInfo(line.itemID)
    if not name then ns.WaitForItem("ready", line.itemID) end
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
    -- Shift held over List on a row Tradeskills holds back: it reads List
    -- Anyway and its hover says what a click does then.
    list:HookScript("OnEnter", function() Ready:ShiftOver(row, true) end)
    list:HookScript("OnLeave", function() Ready:ShiftOver(row, false) end)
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

    row.list:SetLabel(Ready:ShiftOn(row) and ts:Words("List Anyway") or ts:LineButton(line))
    row.list:SetEnabled(line.unitPrice ~= nil)
    row.skip:SetShown(ts:LineState(line) == "asking")
end

local function RowEnter(row, line)
    local tip = rawget(_G, "GameTooltip")
    if type(tip) ~= "table" then return end
    -- Tradeskills' own card, beside the row like our other hovers.
    if TS():ShowLineCard(row, line) then
        if type(tip.SetAnchorType) == "function" and pcall(tip.SetAnchorType, tip, "ANCHOR_RIGHT") then
            tip:Show()
        end
        return
    end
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
-- The Shift look
--------------------------------------------------------------------------------

--- Is the Shift look on for `row`: the mouse on its List button, Shift
--- held, and Tradeskills holding the row back?
function Ready:ShiftOn(row)
    return row ~= nil and self.shiftRow == row and row.data ~= nil
        and ns.CallGlobal("IsShiftKeyDown") and TS():HoldsBack(row.data) or false
end

--- The mouse came onto (or left) a row's List button.
function Ready:ShiftOver(row, over)
    if over then
        self.shiftRow = row
    elseif self.shiftRow == row then
        self.shiftRow = nil
    end
    self:DrawShift(row)
end

--- Redraws the List button's words and, while the mouse is on it, its hover.
function Ready:DrawShift(row)
    if not (row and row.data) then return end
    local ts = TS()
    local on = self:ShiftOn(row)
    row.list:SetLabel(on and ts:Words("List Anyway") or ts:LineButton(row.data))
    local tip = rawget(_G, "GameTooltip")
    if type(tip) ~= "table" then return end
    if self.shiftRow ~= row then
        if row.shiftTip then
            row.shiftTip = nil
            tip:Hide()
        end
        return
    end
    if not on then
        if row.shiftTip then
            row.shiftTip = nil
            tip:Hide()
        end
        return
    end
    local line = row.data
    local whole = ts:AnywayQuantity(line)
    tip:SetOwner(row.list, "ANCHOR_TOP")
    tip:AddLine(ts:Words("List Anyway"), 1, 1, 1)
    tip:AddLine(ts:Format("List %d of %d at %s each.", whole, whole, Glass.Coins(line.unitPrice or 0) or ""), 0.9, 0.9, 0.9, true)
    tip:AddLine(ts:Words("Lists it even though Tradeskills would hold it back. Only this one."), Theme.Unpack("accent"))
    tip:Show()
    row.shiftTip = true
end

function Ready:ShiftChanged()
    if self.shiftRow then self:DrawShift(self.shiftRow) end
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
        onClick = function(row, line, mouse)
            -- Right-click: Tradeskills' Keep on This Character box.
            if mouse == "RightButton" then
                TipLeave()
                TS():OpenKeepBox(line, row)
                return
            end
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
--- The bag row a line is for. Tradeskills prices one copy of an item with a
--- random suffix ("of the Monkey") and says where it sits and its link:
--- that copy, found by its place, else by its link; else the first of the
--- item.
local function RowFor(bags, line)
    local row = line.bag and line.slot and bags:At(line.bag, line.slot) or nil
    if row and row.itemID == line.itemID then return row end
    if type(line.link) == "string" then
        for _, other in ipairs(bags.rows or {}) do
            if other.itemID == line.itemID and other.link == line.link then return other end
        end
    end
    return bags:ByItem(line.itemID)
end

function Ready:Pick(line)
    local bags = ns.SellBags
    bags:Read()
    local row = RowFor(bags, line)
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
    if window.frame and window.frame:IsShown() then window:UpdateWorthSoon() end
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
    -- A name the game loads late fills its row.
    ns.OnItemLoaded("ready", function()
        if Ready.shown and Ready.list then Ready.list:Refresh() end
    end)
    self:Hook()
    ns.RegisterEvent("MODIFIER_STATE_CHANGED", function() Ready:ShiftChanged() end)
end
