--------------------------------------------------------------------------------
-- UI/AuctionLists.lua: the Lists tab, Tradeskills' shopping lists in our
-- auction house (shown only when Tradeskills is loaded), in the Buy and Sell
-- look (2026-12-22).
--
-- Left: every list, as Tradeskills keeps them: what the craft queue needs,
-- the crates in your bags, your own lists and your other account's, with New
-- List and Paste a List above. Right: the list picked, its tools (Rename,
-- Copy, Rules, Delete; Save as a list for the queue) and a row per item
-- (Have, Want, Cost, Search, and an x on your own lists; a click on a heading
-- sorts it, as Tradeskills sorts a group). The foot: Add Item: and Spend Up
-- To: with Buy Sets on your own lists, then Total: and Search All. Buy Sets
-- is Tradeskills' own: its rows (Buy, then Confirm) take the items' place,
-- Sets That Fit: joins the foot and Search All reads Stop.
--
-- Search looks the item up on our Buy tab and opens it there; Search All
-- looks up every item still needed. Tradeskills' own code keeps the lists
-- (Read/Tradeskills.lua); this file only draws them.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local Lists = ns.NewModule("AuctionLists")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S

-- Which list and item a Want box holds a number for.
local function WantKey(group, line)
    return tostring(group and group.index) .. ":" .. tostring(line and line.itemID)
end

local function TS() return ns.Read and ns.Read.Tradeskills end
local function Window() return ns.AuctionWindow end

-- Where things sit, in the mockup's pixels from the window's top left (the
-- foot from its foot), as on Buy and Sell.
local SPLIT = S(500)            -- the line down between the lists and the items
local PICKER_LEFT, PICKER_RIGHT, PICKER_TOP = S(20), S(484), S(208)
local LEFT, RIGHT, TOP = S(520), S(2860), S(202)    -- the items
local WORDS_LEFT, TOOLS_RIGHT = S(534), S(2846)     -- the list's name and its tools
local HEAD_MIDDLE = S(148)      -- the middle of their row
local FOOT_GAP = S(4)           -- between the rows and the foot's line
local BUTTON = S(52)
local BUTTON_GAP = S(12)
local ADD_BOX = S(470)
local SPEND_LEFT = S(1200)      -- Spend Up To:, or further right after longer words

local function Big(n)
    local fn = rawget(_G, "BreakUpLargeNumbers")
    if type(fn) == "function" then
        local ok, text = pcall(fn, n)
        if ok then return text end
    end
    return tostring(n)
end

local function ItemInfo(itemID)
    local name, _, quality = ns.ItemInfo(itemID)
    if not name then ns.WaitForItem("lists", itemID) end
    return name, quality, ns.ItemIcon(itemID)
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

local function Say(text)
    if type(text) == "string" and text ~= "" then ns.Print(text) end
end

--------------------------------------------------------------------------------
-- The picked list
--------------------------------------------------------------------------------

function Lists:Picked()
    for _, group in ipairs(self.groups or {}) do
        if group.key == self.pickedKey then return group end
    end
    return self.groups and self.groups[1] or nil
end

--------------------------------------------------------------------------------
-- Item rows
--------------------------------------------------------------------------------

-- What an item still costs; nil when you have enough or it has no price.
local function CostOf(line)
    return (line.need or 0) > 0 and line.cost or nil
end

local function MakeItemRow(row)
    local ts = TS()
    row.costCoins = ns.AuctionSell.NewCoins(row)
    local remove = Glass.Button(row, "x",
        { width = Z.rowButton, height = Z.rowButton, size = Z.fontSmall, mark = "close_x" })
    remove:SetPoint("RIGHT", row, "RIGHT", -Z.rowPad, 0)
    remove:SetScript("OnClick", function()
        local group = Lists:Picked()
        if row.data and group and group.own then
            TS():RemoveItem(group.index, row.data.itemID)
            Lists:Draw()
        end
    end)
    Hover(remove, ts:Words("Take this off the list."))
    row.remove = remove

    local search = Glass.Button(row, ts:Words("Search"), { height = Z.rowButton, size = Z.fontSmall })
    search:SetPoint("RIGHT", remove, "LEFT", -S(12), 0)
    search:SetScript("OnClick", function()
        if row.data then
            TS():Want(row.data.itemID, row.data.need)
            ns.AuctionBuy:SearchItems({ row.data.itemID }, Lists.ForQueue())
        end
    end)
    row.search = search

    -- How many you want, a box on your own lists.
    local want = Glass.Input(row, { numeric = true, width = S(130), height = Z.rowButton, size = Z.fontSmall })
    want:SetJustifyH("RIGHT")
    want:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    want:HookScript("OnEditFocusLost", function(self)
        local group = Lists:Picked()
        local n = tonumber(self:GetText())
        -- Only for the item the number was typed for: a scroll or a redraw
        -- can hand the row another item while the box has the keyboard.
        local typedFor = row.wantFor
        if not (row.data and group and typedFor and typedFor.key == WantKey(group, row.data)) then return end
        if group.own and n and n > 0 and n ~= row.data.want then
            TS():SetWant(group.index, row.data.itemID, n)
            Lists:Draw()
        end
    end)
    row.want = want
end

local function FillItemRow(row, line)
    local group = Lists:Picked()
    local own = group ~= nil and group.own == true
    local name, quality, icon = ItemInfo(line.itemID)
    row.icon:SetTexture(icon)
    row.cells.name:SetText(name or ("#" .. tostring(line.itemID)))
    row.cells.name:SetTextColor(QualityColor(quality))
    row.cells.have:SetText(Big(line.have or 0))
    row.want:SetShown(own)
    row.want:ClearAllPoints()
    row.want:SetPoint("RIGHT", row.cells.want, "RIGHT", 0, 0)
    if own then
        local key = WantKey(group, line)
        local focused = row.want:HasFocus()
        local typedFor = row.wantFor
        if focused and not (typedFor and typedFor.key == key) then
            -- Another item now: what was typed is kept for the item it was
            -- typed for, never saved on this one.
            row.wantFor = nil
            local n = tonumber(row.want:GetText())
            row.want:ClearFocus()
            if typedFor and n and n > 0 and n ~= typedFor.want then
                TS():SetWant(typedFor.index, typedFor.itemID, n)
                ns.Coalesce("lists.draw", 0, function() Lists:Draw() end)
            end
            focused = false
        end
        if not focused then
            row.want:SetText(tostring(line.want or 0))
            row.wantFor = { key = key, index = group.index, itemID = line.itemID, want = line.want }
        end
        row.cells.want:SetText("")
    else
        row.cells.want:SetText(Big(line.want or 0))
    end
    local ts = TS()
    ns.AuctionSell.CoinsIn(row.costCoins, row.cells.cost, CostOf(line), Lists.costTrim)
    if (line.need or 0) <= 0 then
        row.cells.cost:SetText(ts:Words("Got"))
        row.cells.cost:SetTextColor(Theme.Unpack("good"))
    elseif line.cost then
        row.cells.cost:SetText("")
    else
        row.cells.cost:SetText(ts:Words("no price"))
        row.cells.cost:SetTextColor(Theme.Unpack("muted"))
    end
    row.search:SetShown(ts:CanSearchLine(line))
    row.remove:SetShown(own)
end

--------------------------------------------------------------------------------
-- Buy Sets rows: each item, how many to buy, what it costs, and Buy (then
-- Confirm once the game gave its price), Got or Only N Up, in Tradeskills'
-- words. The row to do next has the gold button.
--------------------------------------------------------------------------------

--- Is that row's Confirm too soon after a click on its button?
function Lists.SetHeld(index)
    local hold = Lists.setHold
    return hold ~= nil and hold.index == index and ns.ConfirmHeld(hold)
end

local function MakeSetRow(row)
    local ts = TS()
    local press = Glass.Button(row, ts:Words("Confirm"), { height = Z.rowButton, size = Z.fontSmall })
    local confirmWidth = press:GetWidth()
    press:SetLabel(ts:Words("Buy"))
    press.fixedWidth = math.max(confirmWidth, press:GetWidth())
    press:SetLabel(ts:Words("Buy"))
    press:SetPoint("RIGHT", row, "RIGHT", -Z.rowPad, 0)
    press:SetScript("OnClick", function()
        if not row.setIndex then return end
        -- The game's price can come between the two clicks of a double-click.
        local early = row.asking or (row.quoted and Lists.SetHeld(row.setIndex))
        Lists.setHold = { index = row.setIndex }
        ns.HoldConfirm(Lists.setHold, function() Lists:Draw() end)
        if not early then TS():PressSet(row.setIndex) end
        Lists:Draw()
    end)
    row.press = press
    local tag = Glass.Text(row, Z.fontSmall, "good")
    tag:SetPoint("CENTER", press, "CENTER", 0, 0)
    row.tag = tag
    row.costCoins = ns.AuctionSell.NewCoins(row)
end

local function FillSetRow(row, data)
    local ts = TS()
    local name, quality, icon = ItemInfo(data.itemID)
    local got = data.state == "got"
    row.icon:SetTexture(icon)
    row.cells.name:SetText(name or ("#" .. tostring(data.itemID)))
    if got then
        row.cells.name:SetTextColor(Theme.Unpack("muted"))
    else
        row.cells.name:SetTextColor(QualityColor(quality))
    end
    row.cells.buy:SetText(Big(data.buy or 0))
    row.cells.buy:SetTextColor(Theme.Unpack(got and "muted" or "text"))
    ns.AuctionSell.CoinsIn(row.costCoins, row.cells.cost, data.cost or 0, Lists.setTrim, got and "muted" or nil)
    row.setIndex, row.quoted = data.index, data.state == "quoted"
    -- The game's answer is on its way: the button is grey, and hears clicks.
    row.asking = not row.quoted and data.state ~= "todo"
    row.press:Hide()
    row.tag:Hide()
    if got then
        row.tag:SetText(ts:Words("Got"))
        row.tag:SetTextColor(Theme.Unpack("good"))
        row.tag:Show()
        return
    end
    if not data.state then return end   -- nothing of this one to buy
    if data.short and not data.active then
        row.tag:SetText(ts:Format("Only %d Up", data.buy or 0))
        row.tag:SetTextColor(Theme.Unpack("bad"))
        row.tag:Show()
        return
    end
    local quoted = row.quoted
    row.press:SetLabel(ts:Words(quoted and "Confirm" or "Buy"))
    row.press:SetWaiting(row.asking or (quoted and Lists.SetHeld(data.index)))
    row.press:SetStyle(data.active and "main" or "plain")
    row.press:Show()
end

--- Buy Sets: works out the sets for the picked list, up to what was typed
--- in Spend Up To:. Nothing happens until a number is typed.
function Lists:StartSets()
    local group = self:Picked()
    if not (group and group.own) then return end
    local copper = self.spendBox:GetCopper()
    if copper <= 0 then
        self.spendBox.gold:SetFocus()
        return
    end
    self.spend[group.key] = copper
    TS():StartBuySets(group.index, copper)
    self:Draw()
end

Lists.spend = {}    -- what was typed in Spend Up To:, by list (this session)

--------------------------------------------------------------------------------
-- Sorting a list by its headings, as Tradeskills sorts a group: a click on a
-- heading sorts by it, biggest first (names A to Z), the next click turns
-- it round, the third goes back to the list's own order. Kept per list for
-- the session.
--------------------------------------------------------------------------------

Lists.sorts = {}

local SORTS = {
    name = function(line) return (ItemInfo(line.itemID) or ""):lower() end,
    have = function(line) return line.have or 0 end,
    want = function(line) return line.want or 0 end,
    cost = function(line) return CostOf(line) or 0 end,
}

--- A sorted copy of `lines` for `group`, or `lines` in the list's own order.
function Lists:Sorted(group, lines)
    local sort = group and self.sorts[group.key]
    local value = sort and SORTS[sort.key]
    if not value then return lines end
    local copy, keys = {}, {}
    for index, line in ipairs(lines) do
        copy[index] = line
        keys[line] = value(line)
    end
    table.sort(copy, function(a, b)
        local x, y = keys[a], keys[b]
        if x == y then return (a.itemID or 0) < (b.itemID or 0) end
        if sort.ascending then return x < y end
        return x > y
    end)
    return copy
end

--- A click on the heading `key`.
function Lists:SortBy(key)
    local group = self:Picked()
    if not (group and SORTS[key]) then return end
    local sort = self.sorts[group.key]
    if not sort or sort.key ~= key then
        self.sorts[group.key] = { key = key, ascending = key == "name" }
    elseif sort.ascending == (key == "name") then
        sort.ascending = not sort.ascending
    else
        self.sorts[group.key] = nil
    end
    self:Draw()
end

local function ItemEnter(row, line)
    local tip = rawget(_G, "GameTooltip")
    if type(tip) ~= "table" then return end
    tip:SetOwner(row, "ANCHOR_RIGHT")
    if type(tip.SetItemByID) == "function" then pcall(tip.SetItemByID, tip, line.itemID) end
    tip:Show()
end

--------------------------------------------------------------------------------
-- Building
--------------------------------------------------------------------------------

function Lists:Build(page)
    self.page = page
    local ts = TS()
    local Sell = ns.AuctionSell
    local k = Sell.STRIP
    Sell.NewLines(page, SPLIT, true)

    local newList = Glass.Button(page, ts:Words("New List"), { height = BUTTON })
    newList:SetPoint("LEFT", page, "TOPLEFT", PICKER_LEFT, -HEAD_MIDDLE)
    newList:SetScript("OnClick", function() Lists:StartNaming("new") end)
    Hover(newList, ts:Words("Make a list, then add items to it."))
    self.newList = newList
    local paste = Glass.Button(page, ts:Words("Paste a List"), { height = BUTTON })
    paste:SetPoint("LEFT", newList, "RIGHT", BUTTON_GAP, 0)
    paste:SetScript("OnClick", function() Lists:StartNaming("paste") end)
    Hover(paste, ts:Words("Makes a new list from a line someone copied with Copy."))
    self.paste = paste

    local picker = Glass.List(page, {
        noHeading = true,
        columns = {
            { key = "name", label = "" },
            { key = "count", label = "", width = S(130), align = "RIGHT" },
        },
        fill = function(row, group)
            row.cells.name:SetText(group.name)
            row.cells.name:SetTextColor(Theme.Unpack(group.key == Lists.pickedKey and "accentHi" or "label"))
            row.cells.count:SetText(#group.lines > 0 and Big(#group.lines) or "")
            row.cells.count:SetTextColor(Theme.Unpack("muted"))
        end,
        onClick = function(_, group)
            Lists.pickedKey = group.key
            Lists.naming = nil
            Lists.armedDelete = nil
            Lists:Draw()
        end,
    })
    picker:SetPoint("TOPLEFT", page, "TOPLEFT", PICKER_LEFT, -PICKER_TOP)
    picker:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", PICKER_RIGHT, Sell.FOOT_LINE + FOOT_GAP)
    picker:SetPicked(function(group) return group.key == Lists.pickedKey end)
    self.picker = picker

    -- The picked list's name, or the naming row in its place.
    local title = Glass.Text(page, Z.fontItem, "text")
    title:SetPoint("LEFT", page, "TOPLEFT", WORDS_LEFT, -HEAD_MIDDLE)
    title:SetJustifyH("LEFT")
    self.title = title

    local nameLabel = Glass.Text(page, Z.fontRow, "label")
    nameLabel:SetPoint("LEFT", page, "TOPLEFT", WORDS_LEFT, -HEAD_MIDDLE)
    nameLabel:SetText(ts:Words("List Name:"))
    self.nameLabel = nameLabel
    local nameBox = Glass.Input(page, { width = S(720), height = BUTTON, size = Z.fontRow })
    nameBox:SetPoint("LEFT", nameLabel, "RIGHT", S(18), 0)
    nameBox:SetScript("OnEnterPressed", function() Lists:FinishNaming() end)
    nameBox:SetScript("OnEscapePressed", function() Lists:StopNaming() end)
    self.nameBox = nameBox
    local make = Glass.Button(page, ts:Words("Make List"), { main = true, height = BUTTON })
    make:SetPoint("LEFT", nameBox, "RIGHT", S(14), 0)
    make:SetScript("OnClick", function() Lists:FinishNaming() end)
    self.make = make
    local cancel = Glass.Button(page, ts:Words("Cancel"), { height = BUTTON })
    cancel:SetScript("OnClick", function() Lists:StopNaming() end)
    self.cancel = cancel
    self.namingParts = { nameLabel, nameBox, make, cancel }

    -- The list's tools, at the right end of its name.
    local function Tool(words, hover, onClick)
        local button = Glass.Button(page, ts:Words(words), { height = BUTTON })
        button:SetScript("OnClick", onClick)
        Hover(button, hover and ts:Words(hover) or nil)
        return button
    end
    self.tools = {
        rename = Tool("Rename", nil, function() Lists:StartNaming("rename") end),
        copy = Tool("Copy", "Gives you a line of text to paste in chat or Discord. Paste a list turns it back into a list.",
            function() Lists:StartNaming("copy") end),
        rules = Tool("Rules", "Set prices and amounts for everything on this list.", function(button)
            local group = Lists:Picked()
            if group and group.own then TS():ToggleRules(group.index, button) end
        end),
        delete = Tool("Delete", "Deletes this list. Click twice to be sure.", function() Lists:Delete() end),
        save = Tool("Save as a list", "Saves a copy of what the queue needs now as a list you can change.",
            function() Lists:StartNaming("save") end),
    }

    local items = Glass.List(page, {
        icon = true,
        headingAtName = true,
        columns = {
            { key = "name", label = L["Item"], sort = true },
            { key = "have", label = ts:Words("Have"), width = S(160), align = "RIGHT", sort = true },
            { key = "want", label = L["Want"], width = S(180), align = "RIGHT", sort = true },
            { key = "cost", label = L["Cost"], width = S(250), align = "RIGHT", sort = true },
            { key = "act", label = "", width = S(300) },
        },
        make = MakeItemRow,
        fill = FillItemRow,
        onClick = function(_, line)
            if ns.CallGlobal("IsModifiedClick") then
                local _, link = ns.ItemInfo(line.itemID)
                -- Linked in chat, not added to the list it is already on.
                Lists.ownClick = true
                if link then ns.CallGlobal("HandleModifiedItemClick", link) end
                Lists.ownClick = nil
            end
        end,
        onEnter = ItemEnter,
        onLeave = TipLeave,
    })
    items.OnSort = function(key) Lists:SortBy(key) end
    items:SetPoint("TOPLEFT", page, "TOPLEFT", LEFT, -TOP)
    items:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", RIGHT, Sell.FOOT_LINE + FOOT_GAP)
    Sell.CenterEmpty(items, page, LEFT, RIGHT)
    self.items = items

    -- Buy Sets under way: its rows in the items' place.
    local sets = Glass.List(page, {
        icon = true,
        headingAtName = true,
        columns = {
            { key = "name", label = L["Item"] },
            { key = "buy", label = ts:Words("Buy"), width = S(180), align = "RIGHT" },
            { key = "cost", label = L["Cost"], width = S(250), align = "RIGHT" },
            { key = "act", label = "", width = S(300) },
        },
        make = MakeSetRow,
        fill = FillSetRow,
        onEnter = ItemEnter,
        onLeave = TipLeave,
    })
    sets:SetPoint("TOPLEFT", page, "TOPLEFT", LEFT, -TOP)
    sets:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", RIGHT, Sell.FOOT_LINE + FOOT_GAP)
    sets:Hide()
    self.sets = sets

    -- The foot. Add Item: on your own lists.
    local addRow = Sell.Block(page, ts:Words("Add Item:"))
    addRow:SetPoint("LEFT", page, "BOTTOMLEFT", WORDS_LEFT, Sell.MIDDLE)
    self.addRow = addRow
    local addBox = Glass.Input(addRow, { width = ADD_BOX, height = k.BOX_HEIGHT, size = Z.fontRow })
    addBox:SetPoint("LEFT", addRow, "LEFT", 0, 0)
    addBox:SetScript("OnEnterPressed", function() Lists:AddTyped() end)
    Hover(addBox, ts:Words("Type a name, or Shift-click an item"))
    self.addBox = addBox
    local add = Glass.Button(addRow, ts:Words("Add"), { height = k.MAX_HEIGHT })
    add:SetWidth(math.max(k.MAX_WIDTH, add:GetWidth()))
    add:SetPoint("LEFT", addBox, "RIGHT", k.MAX_GAP, 0)
    add:SetScript("OnClick", function() Lists:AddTyped() end)
    self.add = add
    addRow:SetWidth(ADD_BOX + k.MAX_GAP + add:GetWidth())
    self:BuildSuggest(page)

    -- Spend Up To: and Buy Sets, on your own lists with something wanted.
    local spendRow = Sell.Block(page, ts:Words("Spend Up To:"))
    spendRow:SetPoint("LEFT", page, "BOTTOMLEFT",
        math.max(SPEND_LEFT, WORDS_LEFT + addRow:GetWidth() + k.BLOCK_GAP), Sell.MIDDLE)
    self.spendRow = spendRow
    local spendBox = Glass.MoneyInput(spendRow, k.MONEY)
    spendBox:SetPoint("LEFT", spendRow, "LEFT", 0, 0)
    spendBox.OnChange = function(copper)
        local group = Lists:Picked()
        if group then Lists.spend[group.key] = copper > 0 and copper or nil end
    end
    spendBox.OnEnter = function() Lists:StartSets() end
    self.spendBox = spendBox
    local buySets = Glass.Button(spendRow, ts:Words("Buy Sets"), { height = k.MAX_HEIGHT })
    buySets:SetPoint("LEFT", spendBox, "RIGHT", k.MAX_GAP, 0)
    buySets:SetScript("OnClick", function() Lists:StartSets() end)
    self.buySets = buySets
    spendRow:SetWidth(spendBox:GetWidth() + k.MAX_GAP + buySets:GetWidth())

    -- Sets That Fit:, in their place while Buy Sets runs.
    local fitRow = Sell.Block(page, ts:Words("Sets That Fit:"))
    fitRow:SetPoint("LEFT", page, "BOTTOMLEFT", WORDS_LEFT, Sell.MIDDLE)
    fitRow:SetWidth(S(300))
    fitRow:Hide()
    self.fitRow = fitRow
    local fit = Glass.Text(fitRow, k.TOTAL_SIZE, "accentHi")
    fit:SetPoint("LEFT", fitRow, "LEFT", 0, 0)
    self.fit = fit

    local searchAll = Glass.Button(page, ts:Words("Search All"),
        { main = true, width = k.POST_WIDTH, height = k.POST_HEIGHT, size = S(27) })
    searchAll:SetPoint("RIGHT", page, "BOTTOMLEFT", RIGHT - k.STRIP_PAD, Sell.MIDDLE)
    -- It reads Stop while Buy Sets runs on the list, as Tradeskills' does.
    searchAll:SetScript("OnClick", function()
        local group = Lists:Picked()
        if group and group.own and TS():BuySetsRun(group.index) then
            TS():StopBuySets()
            Lists:Draw()
            return
        end
        Lists:SearchAll()
    end)
    self.searchAll = searchAll
    self.totalRow = Sell.NewTotal(page, searchAll)
    self.total = self.totalRow.text

    self:HookShiftClick()
end

--------------------------------------------------------------------------------
-- Shift-click an item anywhere while one of your lists shows: it goes in the
-- Add Item: box, as Tradeskills' own list takes it.
--------------------------------------------------------------------------------

--- Is a chat box being typed in?
local function ChatOpen()
    local util = rawget(_G, "ChatFrameUtil")
    local get = type(util) == "table" and type(util.GetActiveWindow) == "function" and util.GetActiveWindow
        or rawget(_G, "ChatEdit_GetActiveWindow")
    if type(get) ~= "function" then return false end
    local ok, box = pcall(get)
    return ok and box ~= nil and box ~= false
end

--- The link of a Shift-click. Not while chat is being typed in (the link is
--- for chat) unless Add Item: has the keyboard, not while a list's name is
--- typed, and not from the list's own rows.
function Lists.TakeLink(link)
    if Lists.ownClick or type(link) ~= "string" or not link:find("|Hitem:", 1, true) then return end
    local box = Lists.addBox
    if not (box and Window():Showing("lists") and box:IsVisible()) then return end
    if ns.CallGlobal("IsShiftKeyDown") ~= true then return end
    if not box:HasFocus() then
        if ChatOpen() then return end
        if Lists.nameBox and Lists.nameBox:IsShown() and Lists.nameBox:HasFocus() then return end
    end
    box:SetText(link)
    box:SetFocus()
end

--- Listens after the game's own handling, never in its place. The bags and
--- chat links go through HandleModifiedItemClick, and some of the game's
--- lists put a link straight into chat, by its old call or its newer one.
function Lists:HookShiftClick()
    local hook = rawget(_G, "hooksecurefunc")
    if self.hooked or type(hook) ~= "function" then return end
    self.hooked = true
    local function Heard(link) Lists.TakeLink(link) end
    for _, name in ipairs({ "HandleModifiedItemClick", "ChatEdit_InsertLink" }) do
        if type(rawget(_G, name)) == "function" then pcall(hook, name, Heard) end
    end
    local util = rawget(_G, "ChatFrameUtil")
    if type(util) == "table" and type(util.InsertLink) == "function" then
        pcall(hook, util, "InsertLink", Heard)
    end
end

--------------------------------------------------------------------------------
-- Naming (New List, Rename, Save as a list), Copy and Paste
--------------------------------------------------------------------------------

function Lists:StartNaming(mode)
    local group = self:Picked()
    self.naming = mode
    self.armedDelete = nil
    local ts = TS()
    local text = ""
    if mode == "rename" and group then text = group.name end
    if mode == "copy" and group and group.own then text = ts:ExportList(group.index) or "" end
    self.nameBox:SetText(text)
    local words = { new = "Make List", rename = "Save", save = "Save", paste = "Make List" }
    self.make:SetLabel(ts:Words(words[mode] or "Make List"))
    self.nameLabel:SetText(ts:Words(mode == "paste" and "Paste a copied list here"
        or mode == "copy" and "Press Ctrl+C to copy, then Escape" or "List Name:"))
    self:Draw()
    self.nameBox:SetFocus()
    if mode == "copy" and self.nameBox.HighlightText then self.nameBox:HighlightText() end
end

function Lists:FinishNaming()
    local mode = self.naming
    local ts = TS()
    local text = self.nameBox:GetText() or ""
    local group = self:Picked()
    local ok, why
    if mode == "new" then
        ok, why = ts:MakeList(text)
        if ok then self.pickedIndex = ok end
    elseif mode == "rename" and group and group.own then
        ok, why = ts:RenameList(group.index, text)
    elseif mode == "save" then
        ok, why = ts:SaveQueue(text)
        if ok then self.pickedIndex = ok end
    elseif mode == "paste" then
        ok, why = ts:ImportList(text)
        if ok then self.pickedIndex = ok end
    elseif mode == "copy" then
        ok = true
    end
    if not ok then
        Say(why)
        return
    end
    self:StopNaming()
end

--- Escape, Cancel, or done with it: the list's name and tools come back.
function Lists:StopNaming()
    if not self.naming then return end
    self.naming = nil
    self.nameBox:ClearFocus()
    self:Draw()
end

-- How long Delete reads Confirm, as Tradeskills' own does.
local DELETE_WAIT = 4

--- Delete, twice to be sure: the first click reads Confirm.
function Lists:Delete()
    local group = self:Picked()
    if not (group and group.own) then return end
    local armed = self.armedDelete
    if not armed or armed.key ~= group.key then
        armed = { key = group.key }
        self.armedDelete = armed
        ns.HoldConfirm(armed, function() if Lists.armedDelete then Lists:Draw() end end)
        ns.After(DELETE_WAIT, function()
            if Lists.armedDelete ~= armed then return end
            Lists.armedDelete = nil
            Lists:Draw()
        end)
        self:Draw()
        return
    end
    if ns.ConfirmHeld(armed) then
        ns.HoldConfirm(armed, function() if Lists.armedDelete then Lists:Draw() end end)
        return
    end
    self.armedDelete = nil
    TS():DeleteList(group.index)
    self.pickedKey = nil
    self:Draw()
end

--- Leaving the tab: Delete stops asking and Copy closes. A name half typed
--- waits, until the auction house closes.
function Lists:LetGo(closed)
    self.armedDelete = nil
    if self.naming and (closed or self.naming == "copy") then
        self.naming = nil
        self.nameBox:ClearFocus()
    end
end

--- Add, Enter in Add Item: or a click on a suggested name: puts the item on
--- the open list, with a count typed beside the name. Enter takes the name
--- picked with Up and Down, else the best one for the words typed.
function Lists:AddTyped(entry)
    local group = self:Picked()
    if not (group and group.own) then return end
    local picked = entry or (self.suggestions and self.suggestions[self.pick or 0])
    local ok, why = TS():AddItem(group.index, self.addBox:GetText() or "", picked and picked.id)
    self:ClearSuggestions()
    if not ok then
        Say(why)
        return
    end
    self.addBox:SetText("")
    self:Draw()
    -- From the keyboard: keep it in the box for the next name.
    if not entry and self.addBox:IsVisible() then self.addBox:SetFocus() end
end

--------------------------------------------------------------------------------
-- Names as you type in Add Item:, as Tradeskills' own box suggests them
-- (the same index and order, at most its six): a moment after the last key
-- they show above the box, over the list. Up and Down walk them, Tab fills
-- one in, Enter or a click puts it on the list, Escape puts them away.
--------------------------------------------------------------------------------

local SUGGEST_DELAY = 0.15  -- after the last key, as Tradeskills waits
local SUGGEST_PAD = Theme.sizes.popPad
local SUGGEST_UP = S(46)

function Lists:BuildSuggest(page)
    local box = self.addBox
    -- As solid as the window, so the rows under it don't show through.
    local pop = Glass.Panel(page, { big = true })
    pop:SetFrameLevel((page:GetFrameLevel() or 1) + 30)
    -- Over the box and its label.
    pop:SetPoint("BOTTOMLEFT", box, "TOPLEFT", 0, SUGGEST_UP)
    pop:SetPoint("BOTTOMRIGHT", self.addRow, "TOPRIGHT", 0, SUGGEST_UP)
    pop:SetHeight(Z.row + 2 * SUGGEST_PAD)
    pop:EnableMouse(true)
    pop:Hide()
    local list = Glass.List(pop, {
        noHeading = true,
        icon = true,
        columns = { { key = "name", label = "" } },
        fill = function(row, entry)
            local _, quality, icon = ItemInfo(entry.id)
            row.icon:SetTexture(icon)
            row.cells.name:SetText(entry.name)
            row.cells.name:SetTextColor(QualityColor(quality))
        end,
        onClick = function(_, entry) Lists:AddTyped(entry) end,
        onEnter = function(row, entry) ItemEnter(row, { itemID = entry.id }) end,
        onLeave = TipLeave,
    })
    list:SetPoint("TOPLEFT", pop, "TOPLEFT", SUGGEST_PAD, -SUGGEST_PAD)
    list:SetPoint("TOPRIGHT", pop, "TOPRIGHT", -SUGGEST_PAD, -SUGGEST_PAD)
    list:SetHeight(Z.row)
    list:SetPicked(function(entry)
        return Lists.suggestions ~= nil and Lists.suggestions[Lists.pick or 0] == entry
    end)
    pop.list = list
    self.suggest = pop

    box:SetScript("OnTextChanged", function(_, userInput)
        if userInput then Lists.pick = nil end
        Lists:SuggestSoon()
    end)
    box:HookScript("OnEditFocusGained", function()
        local ts = TS()
        if ts and ts:CanSuggest() then ts:BuildNames() end
    end)
    box:HookScript("OnEditFocusLost", function(edit)
        -- A click on a name lands after the box lets go of the keyboard.
        local timer = rawget(_G, "C_Timer")
        if type(timer) == "table" and type(timer.After) == "function" then
            timer.After(0.2, function()
                if not edit:HasFocus() then Lists:ClearSuggestions() end
            end)
        end
    end)
    box:SetScript("OnArrowPressed", function(_, key)
        if key == "UP" then Lists:MovePick(-1) elseif key == "DOWN" then Lists:MovePick(1) end
    end)
    box:SetScript("OnTabPressed", function(edit)
        local best = Lists.suggestions and (Lists.suggestions[Lists.pick or 0] or Lists.suggestions[1])
        if not best then return end
        local _, count = TS():SplitCount(edit:GetText() or "")
        edit:SetText(count > 1 and ("%s %d"):format(best.name, count) or best.name)
        edit:SetCursorPosition(#(edit:GetText() or ""))
    end)
    box:SetScript("OnEscapePressed", function(edit)
        if Lists.suggestions then return Lists:ClearSuggestions() end
        edit:SetText("")
        edit:ClearFocus()
    end)
    self.addRow:HookScript("OnHide", function() Lists:ClearSuggestions() end)
end

--- Looks the typed words up a moment after the last key.
function Lists:SuggestSoon()
    self.suggestToken = (self.suggestToken or 0) + 1
    local token = self.suggestToken
    local function Run()
        if token == Lists.suggestToken then Lists:UpdateSuggestions() end
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then timer.After(SUGGEST_DELAY, Run) else Run() end
end

function Lists:ClearSuggestions()
    self.suggestions, self.pick = nil, nil
    if self.suggest then self.suggest:Hide() end
end

function Lists:UpdateSuggestions()
    local ts, box = TS(), self.addBox
    if not (ts and box and box:IsVisible() and box:HasFocus() and ts:CanSuggest()) then
        return self:ClearSuggestions()
    end
    local name = ts:SplitCount(box:GetText() or "")
    if name == "" or name:find("|H", 1, true) or name:match("^%d+$") then return self:ClearSuggestions() end
    -- The index may still be on its way: look again once it is in.
    ts:BuildNames(function() Lists:UpdateSuggestions() end)
    local found = ts:Suggest(name)
    if #found == 0 then return self:ClearSuggestions() end
    self.suggestions, self.pick = found, nil
    self:DrawSuggestions()
end

function Lists:DrawSuggestions()
    local pop = self.suggest
    if not pop then return end
    local found = self.suggestions or {}
    pop.list:SetHeight(#found * Z.row)
    pop:SetHeight(#found * Z.row + 2 * SUGGEST_PAD)
    pop.list:SetData(found)
    pop:Show()
end

--- Up and Down walk the names, round the ends; none picked means Enter
--- takes the best.
function Lists:MovePick(step)
    local found = self.suggestions
    if not found or #found == 0 then return end
    local pick = (self.pick or 0) + step
    if pick < 1 then pick = #found elseif pick > #found then pick = 1 end
    self.pick = pick
    self.suggest.list:Refresh()
end

function Lists:SearchAll()
    local group = self:Picked()
    if not group then return end
    local ids = TS():SearchableIDs(group.lines)
    if #ids == 0 then
        Say(TS():Words("Nothing on this list to look for on the auction house."))
        return
    end
    local counts = {}
    for _, line in ipairs(group.lines or {}) do
        if line.itemID and (line.need or 0) > 0 then counts[line.itemID] = line.need end
    end
    TS():WantMany(counts)
    ns.AuctionBuy:SearchItems(ids, Lists.ForQueue())
end

--- Is the list picked one that follows the craft queue? Only then does an
--- item drop off Buy once the queue has all it needs: Tradeskills counts
--- what is still short from the queue, and a list of the player's own can
--- want an item the queue does not.
function Lists.ForQueue()
    local group = Lists:Picked()
    return not (group and group.own == true)
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------

function Lists:Draw()
    if not self.page or not Window():Showing("lists") then return end
    local ts = TS()
    self.groups = ts:ListGroups()
    -- A list just made or saved is picked by its index.
    if self.pickedIndex then
        for _, group in ipairs(self.groups) do
            if group.own and group.index == self.pickedIndex then self.pickedKey = group.key end
        end
        self.pickedIndex = nil
    end
    local group = self:Picked()
    self.pickedKey = group and group.key or nil
    self.picker:SetData(self.groups)

    local naming = self.naming ~= nil
    for _, part in ipairs(self.namingParts) do part:SetShown(naming) end
    -- Copy makes nothing, so it has only Cancel.
    local making = naming and self.naming ~= "copy"
    self.make:SetShown(making)
    self.cancel:SetPoint("LEFT", making and self.make or self.nameBox, "RIGHT", making and BUTTON_GAP or S(14), 0)
    self.title:SetShown(not naming)
    self.title:SetText(group and group.name or "")

    -- The tools for this kind of list, right to left from the window's edge.
    -- Buy Sets under way on this list: its rows show, and the tools wait.
    local run = group and group.own and ts:BuySetsRun(group.index) or nil
    local shown = {}
    if not naming and group and not run then
        if group.own then shown = { "delete", "rules", "copy", "rename" } end
        if group.queue and #group.lines > 0 then shown = { "save" } end
    end
    for _, button in pairs(self.tools) do button:Hide() end
    -- Its word first: the row is laid out by how wide it is.
    local armed = self.armedDelete
    local confirming = armed ~= nil and group ~= nil and armed.key == group.key
    self.tools.delete:SetLabel(ts:Words(confirming and "Confirm" or "Delete"))
    self.tools.delete:SetWaiting(confirming and ns.ConfirmHeld(armed))
    local right = TOOLS_RIGHT
    for _, key in ipairs(shown) do
        local button = self.tools[key]
        button:ClearAllPoints()
        button:SetPoint("RIGHT", self.page, "TOPLEFT", right, -HEAD_MIDDLE)
        button:Show()
        right = right - (button:GetWidth() or 0) - BUTTON_GAP
    end
    self.title:SetPoint("RIGHT", self.page, "TOPLEFT", right - S(18), -HEAD_MIDDLE)

    local lines = group and group.lines or {}
    local sort = group and self.sorts[group.key]
    self.items:SetSort(sort and sort.key or nil, sort ~= nil and not sort.ascending)
    self.costTrim = ns.AuctionSell.CoinTrim(lines, CostOf)
    self.items:SetData(self:Sorted(group, lines))
    -- Another list starts at its first row.
    if self.shownKey ~= self.pickedKey then
        self.shownKey = self.pickedKey
        self.items:ScrollToTop()
    end
    self.items:SetEmpty(#lines == 0 and (group and group.own and ts:Words("Make a list, then add items to it.")
        or ts:Words("That's everything on the list.")) or nil)

    local own = group ~= nil and group.own == true
    self.addRow:SetShown(own and not run)

    -- Spend Up To: and Buy Sets, on your own lists with something wanted.
    local wanted = false
    for _, line in ipairs(lines) do if (line.want or 0) > 0 then wanted = true end end
    local spending = own and not run and not naming and wanted and ts:HasBuySets()
    self.spendRow:SetShown(spending)
    if spending and self.spendFor ~= group.key then
        -- Empty, not 0: nothing happens until a number is typed.
        self.spendFor = group.key
        local copper = self.spend[group.key]
        if copper then self.spendBox:SetCopper(copper) else self.spendBox:Clear() end
    end
    if not spending then self.spendFor = nil end

    local ready = run ~= nil and run.phase == "ready"
    self.items:SetShown(not ready)
    self.sets:SetShown(ready)
    if ready then
        local rows = {}
        for i, row in ipairs(run.rows) do
            rows[i] = { index = i, itemID = row.itemID, buy = row.buy, cost = row.cost,
                state = row.state, short = row.short, active = i == run.active }
        end
        self.setTrim = ns.AuctionSell.CoinTrim(rows, "cost")
        self.sets:SetData(rows)
    end
    self.fit:SetText(ready and Big(run.sets) or "")
    self.fitRow:SetShown(ready)

    local total = ready and run.total or ts:ListTotal(lines)
    self.total:SetText(Glass.Coins(total, ns.AuctionSell.TOTAL_COIN) or "")
    self.totalRow:Fit()
    self.totalRow:SetShown(total > 0)
    self.searchAll:SetLabel(ts:Words(run and "Stop" or "Search All"))
    -- One bronze button at a time: Make List or the set to buy has it first.
    self.searchAll:SetStyle((run or making) and "plain" or "main")
    self.searchAll:SetEnabled(run ~= nil or #ts:SearchableIDs(lines) > 0)
end

function Lists:DrawSoon()
    ns.Coalesce("auctionLists.draw", 0.1, function() Lists:Draw() end)
end

function Lists:OnLoad()
    -- A name the game loads late takes the place of the item's number.
    ns.OnItemLoaded("lists", function()
        if not Window():Showing("lists") then return end
        if Lists.items then Lists.items:Refresh() end
        if Lists.sets and Lists.sets:IsShown() then Lists.sets:Refresh() end
        if Lists.suggest and Lists.suggest:IsShown() then Lists.suggest.list:Refresh() end
    end)
    ns.RegisterEvent("BAG_UPDATE_DELAYED", function()
        if Window():Showing("lists") then Lists:DrawSoon() end
    end)
    ns.OnAuctionHouseClosed(function() Lists:LetGo(true) end)
    -- Buy Sets moves on its own (the game's price, a buy going through).
    ns.RegisterEvent("AUCTION_HOUSE_SHOW", function()
        local ts = TS()
        if ts then ts:WatchBuySets(Lists.SetsMoved) end
    end)
end

function Lists.SetsMoved()
    if Window():Showing("lists") then Lists:DrawSoon() end
end

Window():RegisterTab("lists", {
    order = 5,
    label = function() return TS():Words("Lists") end,
    when = function() return TS() ~= nil and TS():HasLists() end,
    build = function(page) Lists:Build(page) end,
    show = function()
        Lists:Draw()
    end,
    hide = function()
        TipLeave()
        Lists:ClearSuggestions()
        Lists:LetGo()
    end,
})
