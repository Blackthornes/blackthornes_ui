--------------------------------------------------------------------------------
-- Logic/AuctionSearch.lua: the Buy tab's searches.
--
-- Every browse and favorites search waits behind the gate (ns.Gate()). The
-- game keeps one set of browse results for whoever asked last, so a search
-- sent by anyone else (Tradeskills' scan, the game's own window, another
-- addon) is noticed through a hook on SendBrowseQuery and SearchForFavorites:
-- from then until we ask again, the results are not ours and never fill our
-- list. Ours are copied when they come, so our list keeps them.
--
--   AuctionSearch:Browse({ text, category, filters, minLevel, maxLevel, sort })
--   AuctionSearch:Favorites(sort)    AuctionSearch:More()
--   AuctionSearch:Results()          -- our copy: { itemKey, itemID, count, price, mine, name, quality, icon, commodity }
--   AuctionSearch:State()            -- "idle", "waiting" or "done"
--   AuctionSearch:IsOurs()
--   AuctionSearch:Categories()       -- the game's AuctionCategories as { name, filters, implicitFilter, children, depth }
--   AuctionSearch:FilterGroups()     -- { { category, name, filters = { { filter, name } } } }
--   AuctionSearch:DefaultFilters()   -- { [filter] = on }
--   AuctionSearch:ToggleFavorite(itemKey)  AuctionSearch:IsFavorite(itemKey)  AuctionSearch:HasFavorites()
--   AuctionSearch.OnChange = function(what) end   -- "results", "names", "state", "favorites"
--
-- Price and Name sort on the server; the Buy tab sorts Available and Value
-- itself.
--------------------------------------------------------------------------------

local _, ns = ...

local Search = ns.NewModule("AuctionSearch")

local KEY = "bui.browse"
local MORE_KEY = "bui.browseMore"

Search.results = {}
Search.state = "idle"
Search.token = 0
Search.ours = false
Search.waitingNames = {}

local function Api() return rawget(_G, "C_AuctionHouse") end

local function Call(name, ...)
    local api = Api()
    local fn = type(api) == "table" and api[name]
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
    return nil
end

local function Enum_(group, key, fallback)
    local enum = rawget(_G, "Enum")
    local t = type(enum) == "table" and enum[group]
    local value = type(t) == "table" and t[key]
    if value == nil then return fallback end
    return value
end

local function Tell(what)
    if Search.OnChange then
        local ok, err = pcall(Search.OnChange, what)
        if not ok then ns.Debug("search redraw:", tostring(err)) end
    end
end

local function Priority(kind)
    local gate = ns.Gate()
    local p = type(gate.PRIORITY) == "table" and gate.PRIORITY[kind]
    return p or ({ urgent = 10, normal = 50, scan = 90 })[kind]
end

--------------------------------------------------------------------------------
-- The game's lists
--------------------------------------------------------------------------------

local function Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = Copy(v) end
    return out
end

local function Walk(list, depth, parent)
    local out = {}
    if type(list) ~= "table" then return out end
    for _, node in ipairs(list) do
        local token = type(node.flags) == "table" and node.flags.WOW_TOKEN_FLAG
        if type(node) == "table" and type(node.name) == "string" and not token then
            local item = {
                name = node.name,
                filters = Copy(node.filters) or {},
                implicitFilter = node.implicitFilter,
                depth = depth,
                parent = parent,
            }
            item.children = Walk(node.subCategories, depth + 1, item)
            out[#out + 1] = item
        end
    end
    return out
end

--- The game's categories, the token left out.
function Search:Categories()
    if not self.categories or #self.categories == 0 then
        self.categories = Walk(rawget(_G, "AuctionCategories"), 1, nil)
    end
    return self.categories
end

--- The game's filter groups, named by the game.
function Search:FilterGroups()
    if self.groups and #self.groups > 0 then return self.groups end
    local strings = rawget(_G, "AUCTION_HOUSE_FILTER_STRINGS")
    local groups = {}
    for _, group in ipairs(Call("GetFilterGroups") or {}) do
        local name = ns.Try(ns.CallGlobal, "GetAHFilterCategoryName", group.category)
        local out = { category = group.category, name = type(name) == "string" and name or "", filters = {} }
        for _, filter in ipairs(group.filters or {}) do
            local words = type(strings) == "table" and strings[filter]
            if type(words) == "string" and words ~= "" then
                out.filters[#out.filters + 1] = { filter = filter, name = words }
            end
        end
        if #out.filters > 0 then groups[#groups + 1] = out end
    end
    self.groups = groups
    return groups
end

--- The game's own starting filters: { [filter] = on }.
function Search:DefaultFilters()
    local out = {}
    local defaults = rawget(_G, "AUCTION_HOUSE_DEFAULT_FILTERS")
    for _, group in ipairs(self:FilterGroups()) do
        for _, f in ipairs(group.filters) do
            local on = type(defaults) == "table" and defaults[f.filter]
            out[f.filter] = on == true
        end
    end
    return out
end

--------------------------------------------------------------------------------
-- Sending
--------------------------------------------------------------------------------

local SERVER_SORTS = { price = "Price", name = "Name" }

local function Sorts(sort)
    sort = sort or {}
    local first = SERVER_SORTS[sort.key] or "Price"
    local second = first == "Price" and "Name" or "Price"
    return {
        { sortOrder = Enum_("AuctionHouseSortOrder", first, first == "Price" and 0 or 1), reverseSort = sort.reverse == true },
        { sortOrder = Enum_("AuctionHouseSortOrder", second, second == "Price" and 0 or 1), reverseSort = false },
    }
end
Search.Sorts = Sorts

local function BuildQuery(q)
    local filters = {}
    for filter, on in pairs(q.filters or {}) do
        if on then filters[#filters + 1] = filter end
    end
    table.sort(filters)
    local classes = {}
    if q.category then
        for _, f in ipairs(q.category.filters or {}) do classes[#classes + 1] = Copy(f) end
    end
    return {
        searchString = q.text or "",
        sorts = Sorts(q.sort),
        minLevel = tonumber(q.minLevel) or 0,
        maxLevel = tonumber(q.maxLevel) or 0,
        filters = filters,
        itemClassFilters = classes,
    }
end
Search.BuildQuery = BuildQuery

-- Sends through the gate under one key, so a newer search replaces one still
-- waiting. kind is "browse" or "favorites".
local function Ask(kind, send)
    Search.token = Search.token + 1
    local token = Search.token
    Search.state = "waiting"
    Search.lastKind = kind
    Search.lastSend = send
    Search.retried = false
    Search.askingMore = false
    ns.Gate():Request({
        name = "our auction search",
        key = KEY,
        priority = Priority("urgent"),
        send = function()
            if token ~= Search.token then return true end
            Search.sending = true
            local ok, err = pcall(send)
            Search.sending = false
            if not ok then error(err, 0) end
            Search.ours = true
            Search.sentToken = token
            return true
        end,
        onGiveUp = function()
            if token == Search.token and Search.state == "waiting" then
                Search.state = (#Search.results > 0) and "done" or "idle"
                Tell("state")
            end
        end,
    })
    Tell("state")
end

--- Searches the auction house. q: text, category (from Categories()),
--- filters ({ [filter] = on }), minLevel, maxLevel, sort ({ key, reverse }).
function Search:Browse(q)
    q = q or {}
    local query = BuildQuery(q)
    self.lastQuery = q
    Ask("browse", function()
        local api = Api()
        api.SendBrowseQuery(query)
    end)
end

--- Searches the player's favorites.
function Search:Favorites(sort)
    local sorts = Sorts(sort)
    self.lastQuery = { favorites = true, sort = sort }
    Ask("favorites", function()
        local api = Api()
        api.SearchForFavorites(sorts)
    end)
end

--- Searches for exactly these items (a shopping list's Search and Search
--- All), sorted by price.
function Search:Items(itemIDs)
    local keys = {}
    for _, id in ipairs(itemIDs or {}) do
        local key = Call("MakeItemKey", id)
        if key then keys[#keys + 1] = key end
    end
    if #keys == 0 then return false end
    local sorts = Sorts(nil)
    self.lastQuery = { items = itemIDs }
    Ask("items", function()
        local api = Api()
        api.SearchForItemKeys(keys, sorts)
    end)
    return true
end

--- The rest of our results, once, while the game says there are more.
function Search:More()
    if not self.ours or self.state ~= "done" or self.askingMore then return false end
    if Call("HasFullBrowseResults") ~= false then return false end
    local token = self.token
    self.askingMore = true
    ns.Gate():Request({
        name = "more of our auction search",
        key = MORE_KEY,
        priority = Priority("normal"),
        send = function()
            if token ~= Search.token or not Search.ours then
                Search.askingMore = false
                return true
            end
            local api = Api()
            api.RequestMoreBrowseResults()
            return true
        end,
        onGiveUp = function() Search.askingMore = false end,
    })
    return true
end

--------------------------------------------------------------------------------
-- Reading
--------------------------------------------------------------------------------

-- One row from a BrowseResultInfo. The name may not be known yet.
local function Read(info)
    local key = info.itemKey
    if type(key) ~= "table" then return nil end
    local row = {
        itemKey = Copy(key),
        itemID = key.itemID,
        count = tonumber(info.totalQuantity) or 0,
        price = tonumber(info.minPrice),
        mine = info.containsOwnerItem == true,
    }
    Search:FillName(row)
    return row
end

--- Puts the game's name, quality and icon on `row`; marks it waiting when
--- the game does not know them yet.
function Search:FillName(row)
    local info = Call("GetItemKeyInfo", row.itemKey)
    if type(info) == "table" and type(info.itemName) == "string" then
        row.name = info.itemName
        row.quality = info.quality
        row.icon = info.iconFileID
        row.commodity = info.isCommodity == true
        row.equipment = info.isEquipment == true
        row.waiting = nil
        return true
    end
    row.waiting = true
    if row.itemID then self.waitingNames[row.itemID] = true end
    return false
end

local function ReadAll()
    local list = Call("GetBrowseResults")
    local rows = {}
    for _, info in ipairs(type(list) == "table" and list or {}) do
        local row = type(info) == "table" and Read(info)
        if row then rows[#rows + 1] = row end
    end
    return rows
end

function Search:OnResults(added)
    if not self.ours then
        -- Ours was taken by someone else's search before its answer came:
        -- ask once more, then keep what we had.
        if self.state == "waiting" and not self.retried and self.lastSend and self.sentToken == self.token then
            self.retried = true
            local send, kind = self.lastSend, self.lastKind
            Ask(kind, send)
            self.retried = true
        end
        return
    end
    self.results = ReadAll()
    self.state = "done"
    if added then self.askingMore = false end
    Tell("results")
end

function Search:Results() return self.results end
function Search:State() return self.state end
function Search:IsOurs() return self.ours == true end

function Search:OnNames(itemID)
    if not (itemID and self.waitingNames[itemID]) then return end
    self.waitingNames[itemID] = nil
    for _, row in ipairs(self.results) do
        if row.itemID == itemID and row.waiting then self:FillName(row) end
    end
    ns.Coalesce("auctionSearch.names", 0.05, function() Tell("names") end)
end

--------------------------------------------------------------------------------
-- Favorites
--------------------------------------------------------------------------------

function Search:IsFavorite(itemKey)
    return type(itemKey) == "table" and Call("IsFavoriteItem", itemKey) == true
end

function Search:ToggleFavorite(itemKey)
    if type(itemKey) ~= "table" then return false end
    local on = not self:IsFavorite(itemKey)
    local api = Api()
    if type(api) ~= "table" or type(api.SetFavoriteItem) ~= "function" then return false end
    api.SetFavoriteItem(itemKey, on)
    Tell("favorites")
    return on
end

function Search:HasFavorites()
    return Call("HasFavorites") == true
end

--------------------------------------------------------------------------------
-- Visits
--------------------------------------------------------------------------------

function Search:Reset()
    self.token = self.token + 1
    self.results = {}
    self.state = "idle"
    self.ours = false
    self.askingMore = false
    self.lastSend = nil
    self.waitingNames = {}
    ns.Try(function() ns.Gate():Cancel(KEY, true) end)
    ns.Try(function() ns.Gate():Cancel(MORE_KEY, true) end)
end

function Search:OnLoad()
    local api = Api()
    local hook = rawget(_G, "hooksecurefunc")
    if type(api) == "table" and type(hook) == "function" then
        for _, name in ipairs({ "SendBrowseQuery", "SearchForFavorites", "SearchForItemKeys" }) do
            if type(api[name]) == "function" then
                pcall(hook, api, name, function()
                    if not Search.sending then Search.ours = false end
                end)
            end
        end
    end
    ns.RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function() Search:OnResults(false) end)
    ns.RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function() Search:OnResults(true) end)
    ns.RegisterEvent("ITEM_KEY_ITEM_INFO_RECEIVED", function(_, itemID) Search:OnNames(itemID) end)
    ns.RegisterEvent("AUCTION_HOUSE_FAVORITES_UPDATED", function() Tell("favorites") end)
    ns.RegisterEvent("AUCTION_HOUSE_CLOSED", function() Search:Reset() end)
end
