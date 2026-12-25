--------------------------------------------------------------------------------
-- UI/AuctionReady.lua: Tradeskills' Ready to Sell on our Sell tab (the new
-- look, 2026-12-15).
--
-- When Tradeskills is loaded, the Sell tab's narrow list on the left is its
-- Ready to Sell: each row an icon, the name, one note under it (Tradeskills'
-- price line or its note) and the count at the right. A click picks a row.
-- List (Tradeskills' own words for what the click does: List, Check Price,
-- List It, Sell Anyway) and a quiet x that hides the item show only under
-- the mouse, on the name line, in the count's place; a name always leaves
-- room for them, so no row grows under the mouse. List Next sits at the
-- foot, beside your gold.
--
-- Tradeskills' switches (Hide Losses, Overcutting, Crafted Only, Show
-- Waiting) run in one row across the top, with Waiting: n, Sell All
-- Waiting, Queue All (n) when Queue From Sell List has crafts to queue, and
-- Hidden (n) at the right end.
--
-- Tradeskills' own code works it all out (Read/Tradeskills.lua); this file
-- only draws it. A click on a row puts the item in our post form at
-- Tradeskills' price; a right-click opens Tradeskills' Keep on This
-- Character box. The hover is Tradeskills' own card, and Shift held over
-- List on a row it holds back reads List Anyway.
--------------------------------------------------------------------------------

local _, ns = ...

local Ready = ns.NewModule("AuctionReady")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S

local function TS() return ns.Read and ns.Read.Tradeskills end
local function Window() return ns.AuctionWindow end
local function Selling() return ns.AuctionSelling end
local function Sell() return ns.AuctionSell end

-- A row, in the mockup's pixels from the rail's left edge.
Ready.ROW = Z.rowTwo            -- a row with one line of name and one of note
local NAME_LINE, NOTE_LINE = S(30), S(26)
local ICON, ICON_LEFT, ICON_TOP = Z.iconTwo, S(12), S(12)
local TEXT_LEFT, NAME_TOP, NOTE_TOP = S(72), S(6), S(37)
local SIDE = S(14)              -- from the rail's right edge to the count
local COUNT_TOP = S(8)
local LIST_HEIGHT, LIST_TOP = Z.rowButton, S(6)
local LIST_RIGHT = S(64)        -- from the rail's right edge to List's right
local NAME_GAP = S(14)          -- between the name and List
-- The X is as wide as the thinner one it took over from.
local CROSS, CROSS_HIT = S(12), S(36)
local CROSS_RIGHT, CROSS_MID = S(35), S(24)
local SKIP_GAP = S(10)
-- The top row.
local ROW_LEFT = S(34)
local SWITCH_GAP = S(48)
local SPLIT_GAP = S(40)         -- each side of the line before Waiting:
local WAIT_GAP = S(22)
local BUTTON_GAP = S(16)
local TOP_BUTTON = S(50)
local HIDDEN_RIGHT = S(30)

-- Tradeskills' color names in ours.
local COLORS = { profit = "good", loss = "bad", warn = "waiting", muted = "muted", accent = "accent", dim = "muted" }
local function Color(key) return COLORS[key] or key or "muted" end

--- Is Tradeskills here with what Ready to Sell needs?
function Ready:Active()
    local ts = TS()
    return ts ~= nil and ts:HasSell()
end

-- The game's quality color, poor, rare and epic a lighter shade on the
-- glass (Theme.QualityColor).
local function QualityColor(itemID)
    local _, _, quality = ns.ItemInfo(itemID)
    local r, g, b = Theme.QualityColor(quality)
    if r then return r, g, b end
    return Theme.Unpack("text")
end

local function ItemName(line)
    if type(line.label) == "string" and line.label ~= "" then return line.label end
    local name = ns.ItemInfo(line.itemID)
    if not name then ns.WaitForItem("ready", line.itemID) end
    return name or ""
end

--------------------------------------------------------------------------------
-- Measuring a row
--------------------------------------------------------------------------------

--- How many lines `text` takes at `width` in the measuring words `fs`.
local function Lines(fs, text, width)
    if text == nil or text == "" then return 0 end
    fs:SetWidth(width)
    fs:SetText(text)
    local ok, lines = pcall(fs.GetNumLines, fs)
    if ok and type(lines) == "number" and lines >= 1 then return lines end
    local words = fs:GetStringWidth() or 0
    return math.max(1, math.ceil(words / math.max(1, width) - 0.001))
end

--- The row's note: Tradeskills' note when it has one (in place of the
--- price line, or after it), else its price line. Text and color key.
function Ready:NoteFor(line)
    local ts = TS()
    local text, color = ts:LineDetail(line)
    local note, noteColor, replaces = ts:LineNote(line)
    if note and replaces then return tostring(note), Color(noteColor) end
    if note then return text .. "   " .. Theme.Paint(Color(noteColor), tostring(note)), Color(color) end
    return text, Color(color)
end

--- The List button's words for a row, and the widest they get (List
--- Anyway while Shift is held on a row Tradeskills holds back).
function Ready:ListWords(line)
    local ts = TS()
    local words = ts:LineButton(line)
    local widest = words
    if ts:HoldsBack(line) then
        local anyway = ts:Words("List Anyway")
        self.measureButton:SetText(anyway)
        local a = self.measureButton:GetStringWidth() or 0
        self.measureButton:SetText(words)
        if a > (self.measureButton:GetStringWidth() or 0) then widest = anyway end
    end
    return words, widest
end

--- A row's shape at `width`: the name's width, its lines and the note's,
--- the row's height, and the note.
function Ready:Shape(line, width)
    local railText = width - TEXT_LEFT - SIDE
    local _, widest = self:ListWords(line)
    self.measureButton:SetText(widest)
    local button = math.max(Z.button, (self.measureButton:GetStringWidth() or 0) + 2 * Z.buttonPad)
    local nameWidth = math.max(S(80), width - LIST_RIGHT - button - NAME_GAP - TEXT_LEFT)
    local nameLines = math.max(1, Lines(self.measureName, ItemName(line), nameWidth))
    local note, color = self:NoteFor(line)
    local noteLines = Lines(self.measureNote, note, railText)
    local height = Ready.ROW + (nameLines - 1) * NAME_LINE + math.max(0, noteLines - 1) * NOTE_LINE
    return {
        width = width, nameWidth = nameWidth, nameLines = nameLines, noteWidth = railText,
        note = note, color = color, height = height,
    }
end

--------------------------------------------------------------------------------
-- Rows
--------------------------------------------------------------------------------

--- Shows List and the x (in the count's place) while the mouse is on the
--- row or on either of them; the Skip question stays up on its own.
function Ready:ShowActions(row)
    local over = row.data ~= nil and (row:IsMouseOver() or row.list:IsMouseOver() or row.hide:IsMouseOver())
    local asking = row.data ~= nil and TS():LineState(row.data) == "asking"
    local shown = over or asking
    row.list:SetShown(shown)
    row.hide:SetShown(shown)
    row.skip:SetShown(asking)
    row.count:SetShown(not shown)
    row:SetHover(over)
end

local function MakeRow(row)
    local holder = CreateFrame("Frame", nil, row)
    holder:SetSize(ICON, ICON)
    holder:SetPoint("TOPLEFT", row, "TOPLEFT", ICON_LEFT, -ICON_TOP)
    local icon = holder:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", holder, "TOPLEFT", Glass.Pixel(holder), -Glass.Pixel(holder))
    icon:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -Glass.Pixel(holder), Glass.Pixel(holder))
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.edge = Glass.IconEdges(holder)
    row.icon = icon

    local name = Glass.Text(row, Z.fontRow, "text")
    name:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_LEFT, -NAME_TOP)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(true)
    row.name = name

    local detail = Glass.Text(row, Z.fontSmall, "muted")
    detail:SetJustifyH("LEFT")
    detail:SetWordWrap(true)
    row.detail = detail

    local count = Glass.Text(row, Z.fontHeading, "muted")
    count:SetPoint("TOPRIGHT", row, "TOPRIGHT", -SIDE, -COUNT_TOP)
    count:SetJustifyH("RIGHT")
    row.count = count

    -- The quiet x: hides the item from Ready to Sell.
    local hide = CreateFrame("Button", nil, row)
    hide:SetSize(CROSS_HIT, CROSS_HIT)
    hide:SetPoint("CENTER", row, "TOPRIGHT", -CROSS_RIGHT, -CROSS_MID)
    local cross = hide:CreateTexture(nil, "ARTWORK")
    cross:SetSize(CROSS, CROSS)
    cross:SetPoint("CENTER", hide, "CENTER", 0, 0)
    Glass.Art(cross, "close_x", "text", 0.55)
    hide.cross = cross
    hide:SetScript("OnClick", function()
        if not row.data then return end
        TS():HideLine(row.data)
        Ready:DrawSoon()
    end)
    hide:SetScript("OnEnter", function(self) Glass.Art(self.cross, "close_x", "text", 0.95) Ready:ShowActions(row) end)
    hide:SetScript("OnLeave", function(self) Glass.Art(self.cross, "close_x", "text", 0.55) Ready:ShowActions(row) end)
    hide:Hide()
    row.hide = hide

    local list = Glass.Button(row, TS():Words("List"), { height = LIST_HEIGHT, size = Z.fontSmall })
    list:SetPoint("TOPRIGHT", row, "TOPRIGHT", -LIST_RIGHT, -LIST_TOP)
    list:SetScript("OnClick", function()
        if not row.data then return end
        local shift = ns.CallGlobal("IsShiftKeyDown") and true or false
        TS():ListLine(row.data, shift)
        Ready:DrawSoon()
    end)
    -- Shift held over List on a row Tradeskills holds back: it reads List
    -- Anyway and its hover says what a click does then.
    list:HookScript("OnEnter", function() Ready:ShiftOver(row, true) Ready:ShowActions(row) end)
    list:HookScript("OnLeave", function() Ready:ShiftOver(row, false) Ready:ShowActions(row) end)
    list:Hide()
    row.list = list

    local skip = Glass.Button(row, TS():Words("Skip"), { height = LIST_HEIGHT, size = Z.fontSmall })
    skip:SetPoint("RIGHT", list, "LEFT", -SKIP_GAP, 0)
    skip:SetScript("OnClick", function() if row.data then TS():SkipLine(row.data) end end)
    skip:Hide()
    row.skip = skip

    -- List and the x stay while the mouse is on them.
    row:HookScript("OnEnter", function(self) Ready:ShowActions(self) end)
    row:HookScript("OnLeave", function(self) Ready:ShowActions(self) end)
end

-- Each line's shape from when the list last asked how tall it is, which it
-- does right before it fills the row.
local shapes = setmetatable({}, { __mode = "k" })

local function FillRow(row, line)
    local ts = TS()
    local list = row.owner
    local width = list:RowWidth()
    local shape = shapes[line]
    if not (shape and shape.width == width) then shape = Ready:Shape(line, width) end
    row.icon:SetTexture(ns.ItemIcon(line.itemID))
    row.edge:SetQuality(select(3, ns.ItemInfo(line.itemID)))
    row.name:SetWidth(shape.nameWidth)
    row.name:SetText(ItemName(line))
    if line.held then
        row.name:SetTextColor(Theme.Unpack("muted"))
    elseif line.atALoss then
        row.name:SetTextColor(Theme.Unpack("bad"))
    else
        row.name:SetTextColor(QualityColor(line.itemID))
    end

    row.detail:ClearAllPoints()
    row.detail:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_LEFT, -(NOTE_TOP + (shape.nameLines - 1) * NAME_LINE))
    row.detail:SetWidth(shape.noteWidth)
    row.detail:SetText(shape.note or "")
    row.detail:SetTextColor(Theme.Unpack(shape.color))

    row.count:SetText(tostring(line.count or line.maxQuantity or ""))
    row.count:SetTextColor(Theme.Unpack(row.isPicked and "accentHi" or "muted"))

    row.list:SetLabel(Ready:ShiftOn(row) and ts:Words("List Anyway") or ts:LineButton(line))
    row.list:SetEnabled(line.unitPrice ~= nil)
    Ready:ShowActions(row)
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
    if self.shiftRow ~= row or not on then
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
-- The top row
--------------------------------------------------------------------------------

local function SwitchWidth(switch)
    local words = switch.label:GetStringWidth() or 0
    return math.ceil(words + Z.rowPad + Z.switchWidth)
end

local function MakeSwitch(parent, which)
    local ts = TS()
    local label, hover = ts:SwitchWords(which)
    local switch = Glass.Switch(parent, label, { size = Z.fontHeading })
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

--- Lays the top row out from the left: the switches, a line, Waiting:,
--- Sell All Waiting and Queue All; Hidden (n) at the right end. When it
--- would run into Hidden, the gaps close up.
function Ready:LayTop()
    local row = self.top
    local parts = {}
    local function Add(part, gap) parts[#parts + 1] = { part = part, gap = gap } end
    for i, switch in ipairs(self.switches) do
        switch:SetWidth(SwitchWidth(switch))
        Add(switch, i == 1 and 0 or SWITCH_GAP)
    end
    Add(self.split, SPLIT_GAP)
    Add(self.waitCount, SPLIT_GAP)
    Add(self.sellWaiting, WAIT_GAP)
    if self.queueAll:IsShown() then Add(self.queueAll, BUTTON_GAP) end

    local used, gaps = 0, 0
    for _, p in ipairs(parts) do
        used = used + (p.part:GetWidth() or 0)
        gaps = gaps + p.gap
    end
    local right = (row:GetWidth() or 0) - HIDDEN_RIGHT
    if self.hidden:IsShown() then right = right - (self.hidden:GetWidth() or 0) - SWITCH_GAP end
    local room = right - ROW_LEFT - used
    local squeeze = gaps > 0 and math.max(0.35, math.min(1, room / gaps)) or 1
    local x = ROW_LEFT
    for _, p in ipairs(parts) do
        x = x + p.gap * squeeze
        p.part:ClearAllPoints()
        p.part:SetPoint("LEFT", row, "LEFT", x, 0)
        x = x + (p.part:GetWidth() or 0)
    end
    self.hidden:ClearAllPoints()
    self.hidden:SetPoint("RIGHT", row, "RIGHT", -HIDDEN_RIGHT, 0)
end

--------------------------------------------------------------------------------
-- Building and drawing
--------------------------------------------------------------------------------

--- Builds Ready to Sell into the Sell tab's top row and its rail.
function Ready:Build(page)
    if self.built or not self:Active() then return end
    local sell = Sell()
    if not (sell and sell.top and sell.rail) then return end
    self.built = true
    self.page = page
    local ts = TS()
    local top, rail = sell.top, sell.rail
    self.top, self.rail = top, rail

    -- Words measured for a row's height (never seen).
    self.measureName = Glass.Text(rail, Z.fontRow, "text")
    self.measureNote = Glass.Text(rail, Z.fontSmall, "text")
    self.measureButton = Glass.Text(rail, Z.fontSmall, "text")
    for _, fs in ipairs({ self.measureName, self.measureNote, self.measureButton }) do
        fs:SetAlpha(0)
        fs:SetWordWrap(true)
        fs:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, 0)
    end
    self.measureButton:SetWordWrap(false)

    self.switches = {}
    for _, which in ipairs({ "losses", "overcut", "crafted", "waiting" }) do
        self.switches[#self.switches + 1] = MakeSwitch(top, which)
    end
    self.showWaiting = self.switches[4]

    local split = Glass.Etch(top, true)
    split:SetHeight(S(40))
    self.split = split

    local waitCount = CreateFrame("Frame", nil, top)
    waitCount:SetHeight(Z.switchRow)
    waitCount.text = Glass.Text(waitCount, Z.fontHeading, "accent")
    waitCount.text:SetPoint("LEFT", waitCount, "LEFT", 0, 0)
    self.waitCount = waitCount

    local sellWaiting = Glass.Button(top, ts:Words("Sell All Waiting"), { height = TOP_BUTTON })
    sellWaiting:SetScript("OnClick", function() TS():SellAllWaiting() Ready:DrawSoon() end)
    self.sellWaiting = sellWaiting

    local queueAll = Glass.Button(top, ts:Format("Queue All (%d)", 0), { height = TOP_BUTTON })
    queueAll:SetScript("OnClick", function() TS():QueueAll() Ready:DrawSoon() end)
    queueAll:Hide()
    self.queueAll = queueAll

    local hidden = Glass.Button(top, ts:Format("Hidden (%d)", 0), { height = TOP_BUTTON })
    hidden:SetScript("OnClick", function(button) TS():ToggleHidden(button) end)
    self.hidden = hidden

    local list = Glass.List(rail, {
        noHeading = true,
        columns = {},
        rowHeight = Ready.ROW,
        heightOf = function(line, width)
            local shape = Ready:Shape(line, width)
            shapes[line] = shape
            return shape.height
        end,
        clip = true,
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
    sell:PlaceRailList(list)
    list:SetPicked(function(line)
        local item = Selling().item
        return item ~= nil and item.itemID == line.itemID
    end)
    self.list = list

    local listNext = Glass.Button(rail, ts:Words("List Next"), { height = S(60) })
    sell:PlaceRailFoot(listNext)
    listNext:SetScript("OnClick", function() TS():ListNext() Ready:DrawSoon() end)
    self.listNext = listNext

    self.parts = { list, listNext, waitCount, sellWaiting, queueAll, hidden, split }
    for _, switch in ipairs(self.switches) do self.parts[#self.parts + 1] = switch end
    self:Hide()
end

--- The switches, the waiting count and Hidden (n), then the row laid out.
function Ready:DrawTop()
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

    local waiting = ts:WaitingCount()
    self.waitCount.text:SetText(ts:Format("Waiting: %d", waiting))
    self.waitCount:SetWidth(math.ceil((self.waitCount.text:GetStringWidth() or 0) + S(4)))
    self.sellWaiting:SetEnabled(waiting > 0)

    local queue = ts:QueueAllCount()
    self.queueAll:SetShown(queue > 0)
    if queue > 0 then self.queueAll:SetLabel(ts:Format("Queue All (%d)", queue)) end
    self:LayTop()
end

function Ready:Draw()
    if not self.built or not self.shown then return end
    if not self:Active() then return end
    self.drawWanted = false
    local ts = TS()
    self:DrawTop()
    local lines = ts:SellLines() or {}
    self.list:SetData(lines)
    Sell():RailWords(ts:Words("Ready to Sell"), #lines,
        #lines == 0 and (ts:SellEmptyText() or ns.L["Nothing in your bags worth listing right now."]) or nil)

    local label, can = ts:ListNextButton()
    self.listNext:SetLabel(label)
    self.listNext:SetEnabled(can)
    -- Nothing to list: no List Next under the empty list.
    self.listNext:SetShown(#lines > 0)
    Window():UpdateWorth()
end

-- Drawn already since it was asked for (opening the tab does both): done.
local function DrawWanted()
    if Ready.drawWanted then Ready:Draw() end
end

function Ready:DrawSoon()
    self.drawWanted = true
    ns.Coalesce("auctionReady.draw", 0.05, DrawWanted)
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

--- Puts a Ready to Sell item in our post form, at Tradeskills' price and
--- amount.
function Ready:Pick(line)
    local bags = ns.SellBags
    bags:Read()
    local row = RowFor(bags, line)
    if not row then return end
    local selling = Selling()
    selling:Pick(row)
    if line.postQuantity then selling:SetQuantity(line.postQuantity) end
    -- Its own price, unless the player set it in Tradeskills: Post's
    -- guard treats it as Ready to Sell does.
    if line.unitPrice then selling:SetPrice(line.unitPrice, true, line.priceBasis == "chosen") end
    Sell():FillForm()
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
