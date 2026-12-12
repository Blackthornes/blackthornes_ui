--------------------------------------------------------------------------------
-- UI/AuctionBuy.lua: the Buy tab (mockup 11).
--
-- Top: the star (searches favorites), the search box, Filter and Search.
-- Left: the game's categories, Favorites first; a click picks one, opens
-- its children and searches in it. Middle: the results, with Item,
-- Available, Price and Value (price over Tradeskills' value, only when
-- Tradeskills is loaded). Right: the item pane (UI/AuctionBuyPane.lua).
--
-- Price and Item sort on the server (a new search); Available and Value
-- sort the rows here. A right-click marks a favorite; a modified click hands
-- the item to the game (a link in chat). Nothing redraws while the tab is
-- out of view. A search Tradeskills sends for the player (Alt-click, its
-- tabs) shows here (Buy:ShowTaken).
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local Buy = ns.NewModule("AuctionBuy")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S
local Search = ns.AuctionSearch

Buy.sort = { key = "price", reverse = false }
Buy.localSort = nil
Buy.category = nil
Buy.favoritesPicked = false

local function Window() return ns.AuctionWindow end
local function TS() return ns.Read and ns.Read.Tradeskills end

--- Is the same item behind both keys?
function Buy.SameKey(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    return a.itemID == b.itemID and (a.itemLevel or 0) == (b.itemLevel or 0)
        and (a.itemSuffix or 0) == (b.itemSuffix or 0)
        and (a.battlePetSpeciesID or 0) == (b.battlePetSpeciesID or 0)
end

local function QualityColor(quality)
    local colors = rawget(_G, "ITEM_QUALITY_COLORS")
    local c = type(colors) == "table" and colors[quality or 1]
    if type(c) == "table" and c.r then return c.r, c.g, c.b end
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
    local field = sort.key == "value" and "percent" or "count"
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
    local rows, covered, pickedGone = {}, 0, false
    for _, row in ipairs(Search:Results()) do
        if self.forList and hasValue and Covered(ts, row.itemID) then
            covered = covered + 1
            if self.picked and self.picked.itemID == row.itemID then pickedGone = true end
        else
            row.value = hasValue and ts:Price(row.itemID) or nil
            row.percent = nil
            if row.value and row.price then row.percent = math.floor(row.price / row.value * 100 + 0.5) end
            row.favorite = Search:IsFavorite(row.itemKey)
            rows[#rows + 1] = row
        end
    end
    if self.localSort then SortRows(rows, self.localSort) end
    local state = Search:State()
    if state == "waiting" then
        list.emptyText = L["Searching"]
    elseif state == "done" and #rows == 0 and covered > 0 then
        list.emptyText = ts:Words("That's everything on the list.")
    elseif state == "done" then
        list.emptyText = L["Nothing found."]
    else
        list.emptyText = nil
    end
    list:SetData(state == "waiting" and {} or rows)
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

--- Searches for exactly these items on Buy (a shopping list's Search and
--- Search All). One item opens in the pane once it is found. `forList`: the
--- search is for a Tradeskills list, so what it has all of drops off.
function Buy:SearchItems(itemIDs, forList)
    if type(itemIDs) ~= "table" or #itemIDs == 0 then return false end
    local window = ns.AuctionWindow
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
    Search:Items(itemIDs)
    self:DrawCategories()
    self:DrawStar()
    return true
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
    self.localSort = nil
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

local function FillResult(row, data)
    if not row.star then
        local star = row:CreateTexture(nil, "OVERLAY", nil, 2)
        star:SetSize(S(20), S(20))
        star:SetPoint("CENTER", row.iconHolder, "TOPLEFT", S(2), -S(2))
        Glass.Art(star, "star_fill", "accentHi")
        row.star = star
    end
    row.star:SetShown(data.favorite == true)
    row.icon:SetTexture(data.icon)
    local cells = row.cells
    cells.name:SetText(data.name or "")
    cells.name:SetTextColor(QualityColor(data.quality))
    local big = rawget(_G, "BreakUpLargeNumbers")
    cells.count:SetText(type(big) == "function" and big(data.count or 0) or tostring(data.count or 0))
    cells.price:SetText(Glass.Coins(data.price) or "")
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
        Buy:Redraw()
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
end

local function FillCategory(row, data)
    local cell = row.cells.name
    local picked = (data.favorites and Buy.favoritesPicked) or (data.node ~= nil and data.node == Buy.category)
    local depth = data.depth or 1
    local size = depth > 1 and S(23) or Z.fontRow
    local color = picked and "text" or (depth > 1 and "subLabel" or "label")
    Theme.Font(cell, size, color)
    local pad = Z.rowPad + (depth - 1) * S(24)
    if not row.star then
        local star = row:CreateTexture(nil, "ARTWORK")
        star:SetSize(S(24), S(24))
        star:SetPoint("LEFT", row, "LEFT", Z.rowPad, 0)
        Glass.Art(star, "star_fill", "accentHi")
        row.star = star
    end
    row.star:SetShown(data.favorites == true)
    if data.favorites then pad = Z.rowPad + S(24) + S(10) end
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

local function FiltersChanged()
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
    self:DrawFilterButton()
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
    for _, group in ipairs(Search:FilterGroups()) do
        if group.name ~= "" then
            local heading = Glass.Text(menu, Z.fontHeading, "accentHi")
            heading:SetPoint("TOPLEFT", menu, "TOPLEFT", pad, -y - S(8))
            heading:SetText(group.name)
            y = y + S(44)
        end
        for _, f in ipairs(group.filters) do
            local switch = Glass.Switch(menu, f.name)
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
        y = y + S(10)
    end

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
    Glass.Art(self.star.mark, self.favoritesPicked and "star_fill" or "star", "accentHi")
end

function Buy:Build(page)
    self.page = page
    self.filters = Search:DefaultFilters()

    -- The search row.
    local star = Glass.Button(page, "", { width = S(56), onClick = function() Buy:SearchFavorites() end })
    star:SetPoint("TOPLEFT", page, "TOPLEFT", S(420), -S(88))
    local mark = star:CreateTexture(nil, "ARTWORK")
    mark:SetSize(S(28), S(28))
    mark:SetPoint("CENTER", star, "CENTER", 0, 0)
    star.mark = mark
    self.star = star
    self:DrawStar()

    local box = Glass.Input(page, { icon = "magnifier", width = S(1000) })
    box:SetPoint("LEFT", star, "RIGHT", S(14), 0)
    box:SetScript("OnEnterPressed", function() Buy:Search() end)
    self.box = box

    local filter = Glass.Button(page, L["Filter"], { onClick = function() Buy:ToggleMenu() end })
    filter:SetPoint("LEFT", box, "RIGHT", S(14), 0)
    self.filterButton = filter

    local search = Glass.Button(page, L["Search"], { main = true, width = S(190), onClick = function() Buy:Search() end })
    search:SetPoint("LEFT", filter, "RIGHT", S(14), 0)
    self.searchButton = search

    -- The categories, and a faint line beside them.
    local cats = Glass.List(page, {
        noHeading = true,
        columns = { { key = "name" } },
        rowHeight = S(52),
        rowInset = S(10),
        rowOpts = { noBand = true, noLine = true },
        fill = FillCategory,
        onClick = CategoryClick,
    })
    cats:SetPoint("TOPLEFT", page, "TOPLEFT", S(14), -S(160))
    cats:SetSize(S(370), S(950))
    cats:SetPicked(function(data)
        if data.favorites then return Buy.favoritesPicked end
        return data.node ~= nil and data.node == Buy.category
    end)
    self.cats = cats
    local divider = page:CreateTexture(nil, "BORDER")
    Glass.Fill(divider, "paneEdge")
    divider:SetPoint("TOPLEFT", page, "TOPLEFT", S(396), -S(160))
    divider:SetSize(Glass.Pixel(page), S(950))

    -- The results.
    local results = Glass.List(page, {
        icon = true,
        columns = {
            { key = "name", label = L["Item"], sort = true },
            { key = "count", label = L["Available"], width = S(170), align = "RIGHT", sort = true },
            { key = "price", label = L["Price"], width = S(250), align = "RIGHT", sort = true },
            { key = "value", label = L["Value"], width = S(150), align = "RIGHT", sort = true },
        },
        fill = FillResult,
        onClick = ResultClick,
        onEnter = ResultEnter,
        onLeave = ResultLeave,
        onScrollEnd = function() Search:More() end,
    })
    results:SetPoint("TOPLEFT", page, "TOPLEFT", S(410), -S(160))
    results:SetSize(S(1490), S(950))
    results:SetSort(self.sort.key, self.sort.reverse)
    results.OnSort = function(key, reverse) Buy:OnSort(key, reverse) end
    results:SetPicked(function(data) return Buy.picked ~= nil and Buy.SameKey(Buy.picked.itemKey, data.itemKey) end)
    self.results = results

    -- The item pane.
    local pane = Glass.Pane(page)
    pane:SetPoint("TOPLEFT", page, "TOPLEFT", S(1924), -S(160))
    pane:SetSize(S(930), S(950))
    self.pane = pane

    self:BuildMenu(page)
    self:DrawCategories()
    if self.OnBuilt then self.OnBuilt(page) end
end

function Buy:Show()
    self:DrawCategories()
    self:Redraw()
    -- The right side from what is picked now: nothing after the auction
    -- house was closed and opened again.
    if self.OnShown then self.OnShown() end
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
    Search.OnChange = function(what)
        if what == "adopted" then
            Buy:ShowTaken(Search.adopted)
            return
        end
        if Window():Showing("buy") then Buy:Redraw() end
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
    ns.RegisterEvent("AUCTION_HOUSE_CLOSED", function()
        Buy.askedThisVisit = false
        Buy.picked = nil
        Buy.favoritesPicked = false
        Buy.forList = false
        if Buy.menu then Buy.menu:Hide() end
    end)
end

Window():RegisterTab("buy", {
    order = 1,
    label = L["Buy"],
    build = function(page) Buy:Build(page) end,
    show = function() Buy:Show() end,
    hide = function() Buy:Hide() end,
})
