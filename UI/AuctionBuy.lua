--------------------------------------------------------------------------------
-- UI/AuctionBuy.lua: the Buy tab (the new look, 2026-12-15: bui-look-ideas
-- 3-ah-buy-nobars).
--
-- Top: the star (searches favorites), the search box, Filter and Search.
-- Left: the game's categories, Favorites first; a click picks one, opens
-- its children and searches in it. Middle: the results, tall rows with
-- Item, Available, Price in coin columns and Value (price over
-- Tradeskills' value, only when Tradeskills is loaded). Right, once an
-- item is picked: the item pane (UI/AuctionBuyPane.lua).
--
-- Price and Item sort on the server (a new search); Available and Value
-- sort the rows here. A right-click marks a favorite; a modified click hands
-- the item to the game (a link in chat). Nothing redraws while the tab is
-- out of view. A search Tradeskills sends for the player (Alt-click, its
-- tabs) shows here (Buy:ShowTaken).
--
-- Upgrades Only (in the Filter menu, only while Blackthornes Equipment is
-- loaded) keeps the rows Equipment calls an upgrade for this character
-- (Logic/BuyUpgrades.lua). It works on the list as it is, so it takes
-- effect at once, and only on the player's own searches, like the game's
-- filters: not on Favorites or a Tradeskills list's search.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local Buy = ns.NewModule("AuctionBuy")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S
local Search = ns.AuctionSearch
local Upgrades = ns.BuyUpgrades

-- Where things sit, in the mockup's pixels from the window's top left
-- (bui-look-ideas 3-ah-buy-nobars); the line over your gold and the
-- strip count from the window's foot, as on Sell.
local HEADER_LINE, EDGE = S(100), S(6)
local SEARCH_MID = S(148)       -- the middle of the search row
local STAR_LEFT, STAR_SIZE = S(322), S(56)
local BOX_LEFT, BOX_WIDTH, BOX_HEIGHT = S(392), S(1050), S(56)
local FILTER_LEFT, FILTER_WIDTH = S(1458), S(130)
local SEARCH_LEFT, SEARCH_WIDTH = S(1600), S(190)
local BUTTON_HEIGHT = S(52)
Buy.BODY_LINE = S(196)          -- the line under the search row
Buy.SPLIT_FOOT = S(21)          -- the lines down stop this far from the foot

-- The categories.
local CATS_LEFT, CATS_WIDTH, CATS_TOP = S(20), S(270), S(206)
local CAT_ROW, SUB_ROW = S(50), S(44)
local CAT_PAD, SUB_PAD, SUB_STEP = S(24), S(46), S(22)
local FAV_STAR, FAV_STAR_LEFT, FAV_TEXT = S(22), S(20), S(52)
local CATS_SPLIT = S(300)

-- The results.
local RESULTS_LEFT, RESULTS_RIGHT, RESULTS_TOP = S(316), S(1700), S(202)
local RESULT_ROW = S(58)
local RESULT_ICON, RESULT_ICON_LEFT, RESULT_ICON_GAP = S(42), S(16), S(16)
local RESULT_NAME = Z.fontRow
local AVAILABLE_WIDTH, PRICE_WIDTH, VALUE_WIDTH = S(200), S(360), S(182)
local COIN_COLUMN = S(78)
local NOTE_TOP = S(560)         -- Searching and Nothing found.
local GLINT_WIDTH, GLINT_DROP = S(320), S(50)
local RIGHT_PAD = S(20)
Buy.PANE_LEFT = S(1716)         -- the line before the item picked

Buy.sort = { key = "price", reverse = false }
Buy.localSort = nil
Buy.category = nil
Buy.favoritesPicked = false
Buy.upgradesOnly = false
-- The list reads Searching (Redraw), with the gold line under it.
Buy.searching = false
-- How many times the results were drawn anew (Judge).
Buy.drawn = 0

-- Seconds Upgrades Only waits, once nothing is being asked, for rows whose
-- name or item hasn't come, before it says what it has.
Buy.JUDGE_WAIT = 5

local function Window() return ns.AuctionWindow end

-- A value from the game's Enum tables, or nil.
local function Enum_(group, key)
    local enum = rawget(_G, "Enum")
    local t = type(enum) == "table" and enum[group]
    return type(t) == "table" and t[key] or nil
end
local function TS() return ns.Read and ns.Read.Tradeskills end

--- Is the same item behind both keys?
function Buy.SameKey(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    return a.itemID == b.itemID and (a.itemLevel or 0) == (b.itemLevel or 0)
        and (a.itemSuffix or 0) == (b.itemSuffix or 0)
        and (a.battlePetSpeciesID or 0) == (b.battlePetSpeciesID or 0)
end

-- The game's quality color, poor, rare and epic a lighter shade on the
-- glass (Theme.QualityColor).
local function QualityColor(quality)
    local r, g, b = Theme.QualityColor(quality or 1)
    if r then return r, g, b end
    return Theme.Unpack("text")
end

--- The item's link, for a modified click, or nil.
function Buy:Link(data)
    local _, link = ns.ItemInfo(data.itemID)
    return type(link) == "string" and link or nil
end

--------------------------------------------------------------------------------
-- Searching
--------------------------------------------------------------------------------

function Buy:Query()
    return {
        text = self.box and self.box:GetText() or "",
        category = self.category,
        filters = self.filters,
        minLevel = tonumber(self.minLevel and self.minLevel:GetText() or ""),
        maxLevel = tonumber(self.maxLevel and self.maxLevel:GetText() or ""),
        sort = self.sort,
    }
end

--- Searches with the words, the category, the filters and the sort.
function Buy:Search()
    self.favoritesPicked = false
    self.forList = false
    if self.box then self.box:ClearFocus() end
    -- The menu would lie over the prices found.
    if self.menu then self.menu:Hide() end
    Search:Browse(self:Query())
    self:DrawCategories()
    self:DrawStar()
end

--- Searches the player's favorites.
function Buy:SearchFavorites()
    self.favoritesPicked = true
    self.forList = false
    self.category = nil
    Search:Favorites(self.sort)
    self:DrawCategories()
    self:DrawStar()
end

-- A heading was clicked.
function Buy:OnSort(key, reverse)
    if key == "price" or key == "name" then
        self.sort = { key = key, reverse = reverse }
        self.localSort = nil
        -- A list's Search or Search All showing: the same items again, in
        -- the new order. The box is empty then, or holds one item's name.
        local items = not self.favoritesPicked and Search:ItemsShown() or nil
        if self.favoritesPicked then
            self:SearchFavorites()
        elseif items then
            Search:Items(items, self.sort)
        else
            self:Search()
        end
    else
        self.localSort = { key = key, reverse = reverse }
        self:Redraw()
    end
end

--------------------------------------------------------------------------------
-- The results
--------------------------------------------------------------------------------

local function SortRows(rows, sort)
    local field = sort.key == "value" and "percent" or sort.key
    for i, row in ipairs(rows) do row.order = i end
    table.sort(rows, function(a, b)
        local x, y = a[field], b[field]
        if x == nil and y == nil then return a.order < b.order end
        if x == nil then return false end
        if y == nil then return true end
        if x == y then return a.order < b.order end
        if sort.reverse then return x > y end
        return x < y
    end)
end

-- The row's value, its price in percent of it, and whether it is a
-- favorite, asked once for each time the results are drawn anew.
local function Judge(row)
    if row.judged == Buy.drawn then return end
    row.judged = Buy.drawn
    local value = Buy.hasValue and TS():Price(row.itemID) or nil
    row.value, row.percent = value, nil
    if value and row.price then row.percent = math.floor(row.price / value * 100 + 0.5) end
    row.favorite = Search:IsFavorite(row.itemKey)
end

-- A Tradeskills list's search: has the list all it needs of this item now
-- (bought here, or in the bags), as Tradeskills counts it?
local function Covered(ts, itemID)
    local needed = ts:StillNeeded(itemID)
    return needed ~= nil and needed < 1
end

--- Redraws the results from our copy of the last search. After a Tradeskills
--- list's search, an item the list has all it needs of drops off, so no
--- extras are bought.
function Buy:Redraw()
    local list = self.results
    if not list then return end
    local ts = TS()
    local hasValue = ts ~= nil and ts:Present()
    list:ShowColumn("value", hasValue)
    local upgrades = self:UpgradesShown()
    local rows, covered, pickedGone, unknown = {}, 0, false, {}
    for _, row in ipairs(Search:Results()) do
        local answer = upgrades and Upgrades:Answer(row)
        if self.forList and hasValue and Covered(ts, row.itemID) then
            covered = covered + 1
            if self.picked and self.picked.itemID == row.itemID then pickedGone = true end
        elseif upgrades and answer ~= true then
            -- Not an upgrade, or not known yet: asked below.
            if answer == nil then unknown[#unknown + 1] = row end
            if answer == false and self.picked and Buy.SameKey(self.picked.itemKey, row.itemKey) then pickedGone = true end
        else
            rows[#rows + 1] = row
        end
    end
    -- What a row's price is of its value and whether it is a favorite are
    -- asked as it is drawn (Judge), so a long list asks only for the rows in
    -- view; a sort by value needs them all.
    self.drawn = self.drawn + 1
    self.hasValue = hasValue
    if self.localSort then
        if self.localSort.key == "value" then
            for _, row in ipairs(rows) do Judge(row) end
        end
        SortRows(rows, self.localSort)
    end
    local state = Search:State()
    -- While a search waits, the old rows aren't shown: nothing is asked.
    local asking = upgrades and state ~= "waiting" and Upgrades:Ask(unknown)
    -- Upgrades Only can leave the list short: the rest of the search is
    -- asked for, one page at a time, while the rows still fit.
    if upgrades and state == "done" and not asking and #rows < math.max(1, list.visible or 0) then
        Search:More()
    end
    -- Rows not judged yet (being asked, or a name or the item still on its
    -- way) or more of the search on its way: still a search, not "Nothing
    -- found." yet. Rows only waiting for the game are waited for a few
    -- seconds a page of answers (JUDGE_WAIT), so the list can't read
    -- Searching for good.
    local more = Search.askingMore == true
    local coming = #unknown > 0 and self.judgedFor ~= Buy.JudgeStamp()
    if upgrades and state == "done" and #rows == 0 and coming then self:WaitForJudging() end
    local judging = upgrades and state == "done" and (asking or more or coming)
    self.searching = state == "waiting" or (judging and #rows == 0)
    if self.searching then
        list.emptyText = L["Searching"]
    elseif state == "done" and #rows == 0 and covered > 0 then
        list.emptyText = ts:Words("That's everything on the list.")
    elseif state == "done" then
        list.emptyText = L["Nothing found."]
    else
        list.emptyText = nil
    end
    list:SetData(state == "waiting" and {} or rows)
    self:DrawNote()
    if pickedGone then self:Pick(nil) end
    -- A shopping list's Search: its item opens in the pane once it is found.
    if self.autoPick and state == "done" then
        local want = self.autoPick
        self.autoPick = nil
        for _, row in ipairs(rows) do
            if row.itemID == want then self:Pick(row) break end
        end
    end
end

-- The search and how many rows it has: a new page of answers is waited
-- for afresh.
function Buy.JudgeStamp()
    return tostring(Search.token) .. ":" .. #(Search:Results() or {})
end

--- Upgrades Only has rows waiting for the game: once JUDGE_WAIT has gone
--- by on these answers, it stops waiting for them and says what it has.
function Buy:WaitForJudging()
    local stamp = Buy.JudgeStamp()
    if self.judgeWaitFor == stamp then return end
    self.judgeWaitFor = stamp
    local timer = rawget(_G, "C_Timer")
    if not (type(timer) == "table" and type(timer.After) == "function") then
        self.judgedFor = stamp
        return
    end
    timer.After(Buy.JUDGE_WAIT, function()
        if Buy.JudgeStamp() ~= stamp then return end
        Buy.judgedFor = stamp
        if Buy:UpgradesShown() and Window():Showing("buy") then Buy:Redraw() end
    end)
end

--- Searches for exactly these items on Buy (a shopping list's Search and
--- Search All). One item opens in the pane once it is found. `forList`: the
--- search is for a Tradeskills list, so what it has all of drops off.
function Buy:SearchItems(itemIDs, forList)
    if type(itemIDs) ~= "table" or #itemIDs == 0 then return false end
    local window = ns.AuctionWindow
    -- This is the visit's first search on Buy, in place of the favorites'.
    self.askedThisVisit = true
    if window.current ~= "buy" then window:SelectTab("buy") end
    self.favoritesPicked = false
    self.forList = forList == true
    self.category = nil
    self.autoPick = #itemIDs == 1 and itemIDs[1] or nil
    if self.box then
        local name = #itemIDs == 1 and ns.ItemInfo(itemIDs[1]) or nil
        self.box:SetText(name or "")
        self.box:ClearFocus()
    end
    self:ByPrice()
    Search:Items(itemIDs)
    self:DrawCategories()
    self:DrawStar()
    return true
end

--- A search that comes by price: Price is marked, whichever heading was
--- clicked before.
function Buy:ByPrice()
    self.sort = { key = "price", reverse = false }
    self.localSort = nil
    if self.results then self.results:SetSort("price", false) end
end

--- Tradeskills just searched for the player (Alt-click, its tabs, a list's
--- Search) and our search took its answer: Buy comes up showing it, and
--- one item opens in the pane once it is found.
function Buy:ShowTaken(claim)
    if type(claim) ~= "table" then return end
    local window = Window()
    if not (window and window.frame and window.frame:IsShown()) then return end
    if window.folded then window:SetFolded(false) end
    if window.current ~= "buy" then window:SelectTab("buy") end
    self.favoritesPicked = false
    -- Tradeskills says what each search is for (BuyQuantity:Want), afresh
    -- every time: only an item one of its lists wants can drop off.
    self.forList = true
    self.category = nil
    -- Tradeskills asks the game for no order, so the rows are put in it here.
    self:ByPrice()
    self.localSort = self.sort
    local items = claim.items
    self.autoPick = claim.itemID or (items and #items == 1 and items[1]) or nil
    if self.box then
        local name = claim.name
        if not name and self.autoPick then name = ns.ItemInfo(self.autoPick) end
        self.box:SetText(type(name) == "string" and name or "")
        self.box:ClearFocus()
    end
    self:DrawCategories()
    self:DrawStar()
    self:Redraw()
end

--- Where Searching and Nothing found. sit: across the room the results
--- have (all the way right while no item is picked), with a faint gold
--- line under Searching. The headings show only over rows.
function Buy:DrawNote()
    local list = self.results
    if not (list and self.page) then return end
    list.heading:SetShown(#list.data > 0)
    local note = list.empty
    local wide = not (ns.AuctionBuying and ns.AuctionBuying:ItemOf("buy"))
    note:ClearAllPoints()
    note:SetPoint("TOPLEFT", self.page, "TOPLEFT", RESULTS_LEFT, -NOTE_TOP)
    if wide then
        note:SetPoint("TOPRIGHT", self.page, "TOPRIGHT", -RIGHT_PAD, -NOTE_TOP)
    else
        note:SetPoint("TOPRIGHT", self.page, "TOPLEFT", RESULTS_RIGHT, -NOTE_TOP)
    end
    local searching = note:IsShown() and self.searching == true
    self.glint:SetShown(searching)
    if searching then
        self.glint:ClearAllPoints()
        self.glint:SetPoint("TOP", note, "TOP", 0, -GLINT_DROP)
    end
end

local function MakeResult(row)
    Theme.Font(row.cells.name, RESULT_NAME, "text")
    Theme.Font(row.cells.count, Z.fontRow, "muted")
    ns.AuctionSell.MakeCoins(row)
    row.coinInset, row.coinColumn = 0, COIN_COLUMN
    local star = row:CreateTexture(nil, "OVERLAY", nil, 2)
    star:SetSize(S(18), S(18))
    star:SetPoint("CENTER", row.iconHolder, "TOPLEFT", S(2), -S(2))
    Glass.Art(star, "star_fill", "accentHi")
    row.star = star
end

local function FillResult(row, data)
    Judge(data)
    row.star:SetShown(data.favorite == true)
    row.icon:SetTexture(data.icon)
    row.iconEdge:SetQuality(data.quality)
    local cells = row.cells
    cells.name:SetText(data.name or "")
    cells.name:SetTextColor(QualityColor(data.quality))
    local big = rawget(_G, "BreakUpLargeNumbers")
    cells.count:SetText(type(big) == "function" and big(data.count or 0) or tostring(data.count or 0))
    -- The price in coin columns, so prices line up down the list.
    cells.price:SetText("")
    ns.AuctionSell.FillCoins(row, data.price)
    if data.percent then
        cells.value:SetText(data.percent .. "%")
        local key = data.percent < 90 and "good" or (data.percent > 110 and "bad" or "muted")
        cells.value:SetTextColor(Theme.Unpack(key))
    else
        cells.value:SetText("")
    end
end

local function ResultClick(row, data, mouse)
    if mouse == "RightButton" then
        Search:ToggleFavorite(data.itemKey)
        return
    end
    if ns.CallGlobal("IsModifiedClick") then
        local link = Buy:Link(data)
        if link then ns.CallGlobal("HandleModifiedItemClick", link) end
        return
    end
    Buy:Pick(data)
end

local function ResultEnter(row, data)
    local tip = rawget(_G, "GameTooltip")
    if type(tip) ~= "table" then return end
    tip:SetOwner(row, "ANCHOR_RIGHT")
    local key = data.itemKey
    if type(tip.SetItemKey) == "function" then
        pcall(tip.SetItemKey, tip, key.itemID, key.itemLevel, key.itemSuffix)
    elseif type(tip.SetItemByID) == "function" then
        pcall(tip.SetItemByID, tip, key.itemID)
    end
    tip:Show()
end

local function ResultLeave()
    local tip = rawget(_G, "GameTooltip")
    if type(tip) == "table" then tip:Hide() end
end

--- Picks an item: the pane shows its auctions.
function Buy:Pick(data)
    self.picked = data
    if self.results then self.results:Refresh() end
    if self.OnPick then self.OnPick(data) end
end

--------------------------------------------------------------------------------
-- Categories
--------------------------------------------------------------------------------

local function IsOpen(node)
    local at = Buy.category
    while at do
        if at == node then return true end
        at = at.parent
    end
    return false
end

local function CategoryRows()
    local rows = { { favorites = true, name = L["Favorites"] } }
    local function Add(nodes)
        for _, node in ipairs(nodes) do
            rows[#rows + 1] = { node = node, name = node.name, depth = node.depth }
            if IsOpen(node) then Add(node.children) end
        end
    end
    Add(Search:Categories())
    return rows
end

function Buy:DrawCategories()
    if not self.cats then return end
    self.cats:SetData(CategoryRows())
    self:DrawHint()
end

function Buy:DrawHint()
    local hint, box = self.hint, self.box
    if not (hint and box) then return end
    local name = not self.favoritesPicked and self.category and self.category.name or nil
    local typing = box.HasFocus and box:HasFocus()
    hint:SetText(name or "")
    hint:SetShown(name ~= nil and not typing and (box:GetText() or "") == "")
end

-- A category's row: the top ones taller, their children smaller and
-- muted, the one picked in bright gold on the bronze.
local function CategoryHeight(data)
    return (data.depth or 1) > 1 and SUB_ROW or CAT_ROW
end

local function FillCategory(row, data)
    local cell = row.cells.name
    local picked = (data.favorites and Buy.favoritesPicked) or (data.node ~= nil and data.node == Buy.category)
    local depth = data.depth or 1
    local size = depth > 1 and Z.fontHeading or Z.fontRow
    local color = picked and "accentHi" or (depth > 1 and "muted" or "label")
    Theme.Font(cell, size, color)
    local pad = depth > 1 and (SUB_PAD + (depth - 2) * SUB_STEP) or CAT_PAD
    if not row.star then
        local star = row:CreateTexture(nil, "ARTWORK")
        star:SetSize(FAV_STAR, FAV_STAR)
        star:SetPoint("LEFT", row, "LEFT", FAV_STAR_LEFT, 0)
        Glass.Art(star, "star_fill", "accentHi")
        row.star = star
    end
    row.star:SetShown(data.favorites == true)
    if data.favorites then
        pad = FAV_TEXT
        Glass.Art(row.star, "star_fill", picked and "accentHi" or "text", picked and 1 or 0.85)
    end
    cell:ClearAllPoints()
    cell:SetPoint("LEFT", row, "LEFT", pad, 0)
    cell:SetPoint("RIGHT", row, "RIGHT", -S(10), 0)
    cell:SetText(data.name)
end

local function CategoryClick(row, data)
    if data.favorites then
        Buy:SearchFavorites()
        return
    end
    if Buy.category == data.node then
        Buy.category = data.node.parent
    else
        Buy.category = data.node
    end
    Buy:Search()
end

--------------------------------------------------------------------------------
-- The Filter menu
--------------------------------------------------------------------------------

--- Is Upgrades Only at work on the list showing? Only on the player's own
--- searches, and only while Equipment can judge.
function Buy:UpgradesShown()
    if not (self.upgradesOnly and Upgrades:Shown()) then return false end
    if self.forList or self.favoritesPicked then return false end
    return Search.lastKind == "browse"
end

--- Turns Upgrades Only on or off. The list changes at once.
function Buy:SetUpgradesOnly(on)
    self.upgradesOnly = on == true
    if self.upgradesSwitch then self.upgradesSwitch:SetOn(self.upgradesOnly) end
    self:DrawFilterButton()
    if Window():Showing("buy") then self:Redraw() end
end

local function FiltersChanged()
    if Buy.upgradesOnly then return true end
    local defaults = Search:DefaultFilters()
    for filter, on in pairs(Buy.filters or {}) do
        if (defaults[filter] == true) ~= (on == true) then return true end
    end
    if Buy.minLevel and Buy.minLevel:GetText() ~= "" then return true end
    if Buy.maxLevel and Buy.maxLevel:GetText() ~= "" then return true end
    return false
end

function Buy:DrawFilterButton()
    if self.filterButton then self.filterButton:SetPicked(FiltersChanged()) end
end

function Buy:ResetFilters()
    self.filters = Search:DefaultFilters()
    for _, switch in ipairs(self.switches or {}) do switch:SetOn(self.filters[switch.filter]) end
    if self.minLevel then self.minLevel:SetText("") end
    if self.maxLevel then self.maxLevel:SetText("") end
    if self.upgradesOnly then
        self:SetUpgradesOnly(false)
    else
        self:DrawFilterButton()
    end
end

-- A switch's label ends in a colon, each language in its own way. The
-- game's filter names come without one.
local function SwitchLabel(words)
    return L.Format("%s:", words)
end

function Buy:BuildMenu(page)
    -- As solid as the window, so the results under it don't show through.
    local menu = Glass.Panel(page, { big = true })
    menu:SetFrameLevel((page:GetFrameLevel() or 1) + 30)
    menu:SetWidth(S(560))
    menu:SetPoint("TOPLEFT", self.filterButton, "BOTTOMLEFT", 0, -S(8))
    menu:EnableMouse(true)
    menu:Hide()
    self.menu = menu
    self.switches = {}
    local pad = S(24)
    local y = S(20)
    -- Ours, under the game's own switches at the top (Usable Only), while
    -- Equipment can judge. It stands in for the game's Upgrades Only, if a
    -- client ever offers that one.
    local ours = Upgrades:Shown()
    local gameUpgrades = Enum_("AuctionHouseFilter", "UpgradesOnly")
    local function AddUpgrades()
        local switch = Glass.Switch(menu, SwitchLabel(L["Upgrades Only"]))
        switch:SetPoint("TOPLEFT", menu, "TOPLEFT", pad, -y)
        switch:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -pad, -y)
        switch:SetOn(self.upgradesOnly)
        switch.OnChange = function(on) Buy:SetUpgradesOnly(on) end
        self.upgradesSwitch = switch
        y = y + Z.switchRow
    end
    for _, group in ipairs(Search:FilterGroups()) do
        if group.name ~= "" then
            if ours and not self.upgradesSwitch then AddUpgrades() end
            local heading = Glass.Text(menu, Z.fontHeading, "accentHi")
            heading:SetPoint("TOPLEFT", menu, "TOPLEFT", pad, -y - S(8))
            heading:SetText(group.name)
            y = y + S(44)
        end
        for _, f in ipairs(group.filters) do
            if not (ours and gameUpgrades ~= nil and f.filter == gameUpgrades) then
                local switch = Glass.Switch(menu, SwitchLabel(f.name))
                switch:SetPoint("TOPLEFT", menu, "TOPLEFT", pad, -y)
                switch:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -pad, -y)
                switch.filter = f.filter
                switch:SetOn(self.filters[f.filter])
                switch.OnChange = function(on)
                    Buy.filters[f.filter] = on
                    Buy:DrawFilterButton()
                end
                self.switches[#self.switches + 1] = switch
                y = y + Z.switchRow
            end
        end
        if ours and not self.upgradesSwitch and group.name == "" then AddUpgrades() end
        y = y + S(10)
    end
    if ours and not self.upgradesSwitch then AddUpgrades() end

    local width = S(110)
    local maxLevel = Glass.Input(menu, { numeric = true, width = width })
    maxLevel:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -pad, -y)
    local dash = Glass.Text(menu, Z.fontRow, "muted")
    dash:SetPoint("RIGHT", maxLevel, "LEFT", -S(10), 0)
    dash:SetText("-")
    local minLevel = Glass.Input(menu, { numeric = true, width = width })
    minLevel:SetPoint("RIGHT", dash, "LEFT", -S(10), 0)
    local label = Glass.Text(menu, Z.fontRow, "label")
    label:SetPoint("LEFT", menu, "LEFT", pad, 0)
    label:SetPoint("TOP", maxLevel, "TOP", 0, 0)
    label:SetPoint("BOTTOM", maxLevel, "BOTTOM", 0, 0)
    label:SetPoint("RIGHT", minLevel, "LEFT", -S(12), 0)
    label:SetWordWrap(true)
    label:SetText(L["Level Range:"])
    for _, box in ipairs({ minLevel, maxLevel }) do
        box:SetMaxLetters(2)
        box:SetScript("OnTextChanged", function() Buy:DrawFilterButton() end)
        -- Enter keeps the level and stops typing. The menu stays open and
        -- nothing searches until Search (the owner's pick, 2026-12-10).
        box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        box:SetScript("OnTabPressed", function(self)
            self:ClearFocus()
            local other = self == minLevel and maxLevel or minLevel
            other:SetFocus()
        end)
    end
    self.minLevel, self.maxLevel = minLevel, maxLevel
    y = y + Z.input + S(20)

    local reset = Glass.Button(menu, L["Reset"], { onClick = function() Buy:ResetFilters() end })
    reset:SetPoint("TOPLEFT", menu, "TOPLEFT", pad, -y)
    self.resetButton = reset
    y = y + Z.button + S(24)
    menu:SetHeight(y)
end

function Buy:ToggleMenu()
    if not self.menu then return end
    self.menu:SetShown(not self.menu:IsShown())
end

--------------------------------------------------------------------------------
-- Building the page
--------------------------------------------------------------------------------

function Buy:DrawStar()
    if not self.star then return end
    -- Pale until the search is your favorites, then gold.
    local picked = self.favoritesPicked
    Glass.Art(self.star.mark, picked and "star_fill" or "star", picked and "accentHi" or "text", picked and 1 or 0.85)
end

-- A line cut into the glass across the page, `y` down from its top.
local function Across(page, y, left, right)
    local line = Glass.Etch(page)
    line:SetPoint("TOPLEFT", page, "TOPLEFT", left, -y)
    if right then
        line:SetPoint("TOPRIGHT", page, "TOPLEFT", right, -y)
    else
        line:SetPoint("TOPRIGHT", page, "TOPRIGHT", -EDGE, -y)
    end
    return line
end

function Buy:Build(page)
    self.page = page
    self.filters = Search:DefaultFilters()
    local Sell = ns.AuctionSell

    Across(page, HEADER_LINE, EDGE)

    -- The search row.
    local star = Glass.Button(page, "", {
        width = STAR_SIZE, height = STAR_SIZE,
        onClick = function() Buy:SearchFavorites() end,
    })
    star:SetPoint("LEFT", page, "TOPLEFT", STAR_LEFT, -SEARCH_MID)
    local mark = star:CreateTexture(nil, "ARTWORK")
    mark:SetSize(S(26), S(26))
    mark:SetPoint("CENTER", star, "CENTER", 0, 0)
    star.mark = mark
    self.star = star
    self:DrawStar()

    local box = Glass.Input(page, { icon = "magnifier", width = BOX_WIDTH, height = BOX_HEIGHT, size = Z.fontRow })
    box:SetPoint("LEFT", page, "TOPLEFT", BOX_LEFT, -SEARCH_MID)
    box:SetScript("OnEnterPressed", function() Buy:Search() end)
    self.box = box
    -- An empty box shows the category picked, faint, where the words go.
    local hint = Glass.Text(box, Z.fontRow, "muted")
    hint:SetPoint("LEFT", box, "LEFT", Z.inputPad + S(26) + S(12), 0)
    hint:SetPoint("RIGHT", box, "RIGHT", -Z.inputPad, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(false)
    self.hint = hint
    box:HookScript("OnTextChanged", function() Buy:DrawHint() end)
    box:HookScript("OnEditFocusGained", function() Buy:DrawHint() end)
    box:HookScript("OnEditFocusLost", function() Buy:DrawHint() end)

    local filter = Glass.Button(page, L["Filter"], {
        width = FILTER_WIDTH, height = BUTTON_HEIGHT,
        onClick = function() Buy:ToggleMenu() end,
    })
    filter:SetPoint("LEFT", page, "TOPLEFT", FILTER_LEFT, -SEARCH_MID)
    self.filterButton = filter

    local search = Glass.Button(page, L["Search"], {
        main = true, width = SEARCH_WIDTH, height = BUTTON_HEIGHT,
        onClick = function() Buy:Search() end,
    })
    search:SetPoint("LEFT", page, "TOPLEFT", SEARCH_LEFT, -SEARCH_MID)
    self.searchButton = search
    Across(page, Buy.BODY_LINE, EDGE)

    -- The categories, a line down beside them, and a line over your gold.
    local cats = Glass.List(page, {
        noHeading = true,
        columns = { { key = "name" } },
        rowHeight = SUB_ROW,
        heightOf = CategoryHeight,
        clip = true,
        thinBar = true,
        rowOpts = { noBand = true, noLine = true },
        fill = FillCategory,
        onClick = CategoryClick,
    })
    cats:SetPoint("TOPLEFT", page, "TOPLEFT", CATS_LEFT, -CATS_TOP)
    cats:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", CATS_LEFT, Sell.FOOT_LINE + Glass.Px(page, 2))
    cats:SetWidth(CATS_WIDTH)
    cats:SetPicked(function(data)
        if data.favorites then return Buy.favoritesPicked end
        return data.node ~= nil and data.node == Buy.category
    end)
    self.cats = cats
    local split = Glass.Etch(page, true)
    split:SetPoint("TOPLEFT", page, "TOPLEFT", CATS_SPLIT, -Buy.BODY_LINE)
    split:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", CATS_SPLIT, Buy.SPLIT_FOOT)
    local goldLine = Glass.Etch(page)
    goldLine:SetPoint("TOPLEFT", page, "BOTTOMLEFT", CATS_LEFT, Sell.FOOT_LINE)
    goldLine:SetPoint("TOPRIGHT", page, "BOTTOMLEFT", CATS_SPLIT, Sell.FOOT_LINE)

    -- The results: taller rows, each item's icon framed in its quality.
    local results = Glass.List(page, {
        icon = true,
        iconSize = RESULT_ICON,
        iconLeft = RESULT_ICON_LEFT,
        iconGap = RESULT_ICON_GAP,
        headingAtName = true,
        rowHeight = RESULT_ROW,
        thinBar = true,
        columns = {
            { key = "name", label = L["Item"], sort = true },
            { key = "count", label = L["Available"], width = AVAILABLE_WIDTH, align = "RIGHT", sort = true },
            { key = "price", label = L["Price"], width = PRICE_WIDTH, align = "RIGHT", sort = true },
            { key = "value", label = L["Value"], width = VALUE_WIDTH, align = "RIGHT", sort = true },
        },
        make = MakeResult,
        fill = FillResult,
        onClick = ResultClick,
        onEnter = ResultEnter,
        onLeave = ResultLeave,
        onScrollEnd = function() Search:More() end,
    })
    results:SetPoint("TOPLEFT", page, "TOPLEFT", RESULTS_LEFT, -RESULTS_TOP)
    results:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", RESULTS_RIGHT, Buy.SPLIT_FOOT)
    results:SetSort(self.sort.key, self.sort.reverse)
    results.OnSort = function(key, reverse) Buy:OnSort(key, reverse) end
    results:SetPicked(function(data) return Buy.picked ~= nil and Buy.SameKey(Buy.picked.itemKey, data.itemKey) end)
    self.results = results
    -- Searching and Nothing found., larger and centred (DrawNote).
    local note = results.empty
    Theme.Font(note, Z.fontTab, "muted")
    note:SetJustifyH("CENTER")
    local glint = CreateFrame("Frame", nil, page)
    glint:SetSize(GLINT_WIDTH, Glass.Px(page, 3))
    -- Bright in the middle, fading to nothing at both ends.
    local left = glint:CreateTexture(nil, "ARTWORK")
    left:SetPoint("TOPLEFT", glint, "TOPLEFT")
    left:SetPoint("BOTTOMRIGHT", glint, "BOTTOM")
    Glass.Horizontal(left, "accent", "accentHi", 0, 0.92)
    local right = glint:CreateTexture(nil, "ARTWORK")
    right:SetPoint("TOPRIGHT", glint, "TOPRIGHT")
    right:SetPoint("BOTTOMLEFT", glint, "BOTTOM")
    Glass.Horizontal(right, "accentHi", "accent", 0.92, 0)
    glint:Hide()
    self.glint = glint

    -- The item picked (UI/AuctionBuyPane.lua), right of a line down.
    local pane = Glass.Pane(page)
    pane:SetPoint("TOPLEFT", page, "TOPLEFT", Buy.PANE_LEFT, -Buy.BODY_LINE)
    pane:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -RIGHT_PAD, Buy.SPLIT_FOOT)
    self.pane = pane

    self:BuildMenu(page)
    self:DrawCategories()
end

function Buy:Show()
    self:DrawCategories()
    -- The right side from what is picked now: nothing after the auction
    -- house was closed and opened again. Before the results, which may pick
    -- an item for it.
    if self.OnShown then self.OnShown() end
    self:Redraw()
    if not self.askedThisVisit then
        self.askedThisVisit = true
        if Search:State() == "idle" and Search:HasFavorites() then self:SearchFavorites() end
    end
end

function Buy:Hide()
    if self.menu then self.menu:Hide() end
    ResultLeave()
    if self.OnHidden then pcall(self.OnHidden) end
end

function Buy:OnLoad()
    Upgrades.OnChange = function()
        if Buy:UpgradesShown() and Window():Showing("buy") then Buy:Redraw() end
    end
    Search.OnChange = function(what)
        if what == "adopted" then
            Buy:ShowTaken(Search.adopted)
            return
        end
        if Window():Showing("buy") then
            Buy:Redraw()
            if what == "favorites" and Buy.OnFavorites then Buy.OnFavorites() end
        end
    end
    -- After a list's search: a buy, or the bags filling, may cover an item.
    -- Tradeskills counts the buy on the same event, so ours looks a moment on.
    local function Recount()
        if not (Buy.forList and Window():Showing("buy")) then return end
        ns.Coalesce("auctionBuy.recount", 0.2, function()
            if Buy.forList and Window():Showing("buy") then Buy:Redraw() end
        end)
    end
    for _, event in ipairs({ "COMMODITY_PURCHASE_SUCCEEDED", "AUCTION_HOUSE_PURCHASE_COMPLETED",
        "BAG_UPDATE_DELAYED" }) do
        ns.RegisterEvent(event, Recount)
    end
    ns.OnAuctionHouseClosed(function()
        Buy.askedThisVisit = false
        Buy.picked = nil
        Buy.favoritesPicked = false
        Buy.forList = false
        if Buy.menu then Buy.menu:Hide() end
        -- The rows of the last search are let go with it: a big one held
        -- about a megabyte until the next visit.
        if Buy.results then Buy.results:SetData({}) end
    end)
end

Window():RegisterTab("buy", {
    order = 1,
    label = L["Buy"],
    build = function(page) Buy:Build(page) end,
    show = function() Buy:Show() end,
    hide = function() Buy:Hide() end,
})
