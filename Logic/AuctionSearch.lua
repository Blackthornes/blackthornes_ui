--------------------------------------------------------------------------------
-- Logic/AuctionSearch.lua: the Buy tab's searches.
--
-- Every browse and favorites search waits behind the gate (ns.Gate()). The
-- game keeps one set of browse results for whoever asked last, so a search
-- sent by anyone else (Tradeskills' scan, the game's own window, another
-- addon) is noticed through a hook on SendBrowseQuery and SearchForFavorites:
-- from then until we ask again, the results are not ours and never fill our
-- list. Ours are copied when they come, so our list keeps them. A search
-- Tradeskills sends for the player (Alt-click, its tabs, a list's Search)
-- is taken as ours when it goes out (see "Tradeskills' searches").
--
--   AuctionSearch:Browse({ text, category, filters, minLevel, maxLevel, sort })
--   AuctionSearch:Favorites(sort)    AuctionSearch:More()
--   AuctionSearch:Results()          -- our copy: { itemKey, itemID, count, price, mine, name, quality, icon, commodity }
--   AuctionSearch:State()            -- "idle", "waiting" or "done"
--   AuctionSearch.ours           -- the search showing is ours
--   AuctionSearch:Categories()       -- the game's AuctionCategories as { name, filters, children, depth }
--   AuctionSearch:FilterGroups()     -- { { category, name, filters = { { filter, name } } } }
--   AuctionSearch:DefaultFilters()   -- { [filter] = on }
--   AuctionSearch:ToggleFavorite(itemKey)  AuctionSearch:IsFavorite(itemKey)  AuctionSearch:HasFavorites()
--   AuctionSearch.OnChange = function(what) end   -- "results", "names", "state", "favorites", "adopted",
--                                                 -- "more" (an ask for more ended with no answer)
--   AuctionSearch.askingMore     -- more of the search is on its way
--   AuctionSearch.moreLost       -- the last ask for more had no answer
--   AuctionSearch.adopted        -- the Tradeskills search taken last: { itemID, name } or { items }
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
local Call, Priority = ns.AHCall, ns.AHPriority

--- A value from the game's Enum tables, or `fallback`.
function Search.EnumValue(group, key, fallback)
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
        { sortOrder = Search.EnumValue("AuctionHouseSortOrder", first, first == "Price" and 0 or 1), reverseSort = sort.reverse == true },
        { sortOrder = Search.EnumValue("AuctionHouseSortOrder", second, second == "Price" and 0 or 1), reverseSort = false },
    }
end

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

-- Seconds a search of ours that went out is given to answer before it is
-- asked once more.
Search.ANSWER_WAIT = 6

-- No answer is coming: the rows from before show again, or none.
local function Settle()
    Search.state = (#Search.results > 0) and "done" or "idle"
    Tell("state")
end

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
    Search.moreSent, Search.moreRetried, Search.moreLost = nil, false, false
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
            -- The game says nothing when a request is lost: with no answer
            -- by then, it is asked once more, then given up.
            ns.After(Search.ANSWER_WAIT, function()
                if token == Search.token and not Search:AskAgain() then Search:GiveUp() end
            end)
            return true
        end,
        onGiveUp = function()
            if token == Search.token and Search.state == "waiting" then Settle() end
        end,
    })
    Tell("state")
end

--- Searches the auction house. q: text, category (from Categories()),
--- filters ({ [filter] = on }), minLevel, maxLevel, sort ({ key, reverse }).
function Search:Browse(q)
    q = q or {}
    local query = BuildQuery(q)
    Ask("browse", function()
        local api = Api()
        api.SendBrowseQuery(query)
    end)
end

--- Searches the player's favorites.
function Search:Favorites(sort)
    local sorts = Sorts(sort)
    Ask("favorites", function()
        local api = Api()
        api.SearchForFavorites(sorts)
    end)
end

--- Searches for exactly these items (a shopping list's Search and Search
--- All), sorted by price, or by `sort` ({ key, reverse }) after a click on
--- a heading.
function Search:Items(itemIDs, sort)
    local keys = {}
    for _, id in ipairs(itemIDs or {}) do
        local key = Call("MakeItemKey", id)
        if key then keys[#keys + 1] = key end
    end
    if #keys == 0 then return false end
    local sorts = Sorts(sort)
    self.lastQuery = { items = itemIDs }
    Ask("items", function()
        local api = Api()
        api.SearchForItemKeys(keys, sorts)
    end)
    return true
end

--- The items of the search showing, when it was for exact items (ours or
--- one of Tradeskills' that we took); else nil.
function Search:ItemsShown()
    local q = self.lastQuery
    if self.lastKind == "items" and type(q) == "table" and type(q.items) == "table" and #q.items > 0 then
        return q.items
    end
    return nil
end

--- The rest of our results, once, while the game says there are more. An
--- ask with no answer, or one the game dropped, is asked once more.
function Search:More()
    -- After an ask the game lost twice, nothing asks for more until an
    -- answer or a new search (a redraw or the list's end would ask again).
    if not self.ours or self.state ~= "done" or self.askingMore or self.moreLost then return false end
    if Call("HasFullBrowseResults") ~= false then return false end
    local token = self.token
    -- This ask: a newer one replaces it at the gate, and only the newest
    -- may say none is on its way.
    local ask = {}
    self.moreAsk = ask
    self.askingMore = true
    self.moreSent = nil
    ns.Gate():Request({
        name = "more of our auction search",
        key = MORE_KEY,
        priority = Priority("normal"),
        send = function()
            if token ~= Search.token or not Search.ours then
                -- A new search went out, or someone else's took the game's
                -- answers: none is coming for this one.
                if Search.moreAsk == ask then
                    Search.askingMore = false
                    if token == Search.token then Search.moreLost = true end
                    Tell("more")
                end
                return true
            end
            local api = Api()
            api.RequestMoreBrowseResults()
            local sent = {}
            Search.moreSent = sent
            ns.After(Search.ANSWER_WAIT, function()
                if token == Search.token and Search.moreSent == sent then Search:MoreAgain() end
            end)
            return true
        end,
        onGiveUp = function()
            -- Replaced by a newer ask, or a new search went out: that one stands.
            if Search.moreAsk ~= ask or token ~= Search.token then return end
            Search.askingMore, Search.moreLost = false, true
            Tell("more")
        end,
    })
    return true
end

--- The ask for more went out and no answer came, or the game dropped a
--- request meanwhile: asked once more, never twice.
function Search:MoreAgain()
    if not (self.askingMore and self.moreSent) then return false end
    self.askingMore, self.moreSent = false, nil
    if not self.moreRetried then
        self.moreRetried = true
        if self:More() then return true end
    end
    -- No more is on its way: a list waiting for it is drawn again, and
    -- nothing asks for more by itself until an answer comes (moreLost).
    self.moreLost = true
    Tell("more")
    return false
end

--------------------------------------------------------------------------------
-- Tradeskills' searches
--------------------------------------------------------------------------------
--
-- Tradeskills' search buttons send their own search, and while ours covers
-- the game's window its answer belongs in our Buy tab. Tradeskills says
-- which search is the player's (Read/Tradeskills.lua, TS:WatchSearches);
-- when exactly that search goes out, it is taken as ours, so no second
-- search is sent. Anything else that goes out is someone else's, as before.

-- Seconds a search Tradeskills named may wait. One item is named as it is
-- sent, so that wait is short.
Search.CLAIM_WAIT = 10

-- A list's search is named when it joins Tradeskills' queue, and may wait
-- there for its ShoppingLists.SEARCH_WAIT (30): a little over that. Change
-- both together.
Search.LIST_CLAIM_WAIT = 35

local function TS() return ns.Read and ns.Read.Tradeskills end

-- How long a search that went out unnamed may still be named by the claim
-- that comes just after it (seconds).
Search.SENT_JUST_NOW = 0.5

local Fits

-- Tradeskills named the search it is about to send: { itemID, name } or
-- { items }. A list's search is named after its call returns, and that
-- call sends at once when the channel is free: a search that just went
-- out unnamed is then the one named.
local function TakeClaim(claim)
    if not (ns.AuctionHouse and ns.AuctionHouse.covering) then return end
    claim.at = ns.Now()
    local sent = Search.unnamed
    Search.unnamed = nil
    if sent and claim.at - sent.at <= Search.SENT_JUST_NOW and Fits(claim, sent.name, sent.query) then
        Search:Adopt(claim, sent.query)
        return
    end
    Search.claim = claim
end
Search.TakeClaim = TakeClaim

-- Is `query`, sent through the game's `name` call, the search `claim` named?
function Fits(claim, name, query)
    if claim.name then
        return name == "SendBrowseQuery" and type(query) == "table" and query.searchString == claim.name
    end
    if name ~= "SearchForItemKeys" or type(query) ~= "table" or #query ~= #claim.items then return false end
    local wanted = {}
    for _, id in ipairs(claim.items) do wanted[id] = true end
    for _, key in ipairs(query) do
        if type(key) ~= "table" or not wanted[key.itemID] then return false end
    end
    return true
end

--- A search went out through the game's `name` call (hooked, after it).
function Search:OnSent(name, query)
    if self.sending then return end
    local claim = self.claim
    if claim and ns.Now() - (claim.at or 0) > (claim.items and self.LIST_CLAIM_WAIT or self.CLAIM_WAIT) then
        claim, self.claim = nil, nil
    end
    if claim and Fits(claim, name, query) then
        self:Adopt(claim, query)
        return
    end
    self.ours = false
    self.unnamed = { name = name, query = query, at = ns.Now() }
end

--- Takes the search Tradeskills just sent as ours: its answer fills our
--- list, and if another search takes the answer first, ours asks again.
function Search:Adopt(claim, query)
    self.claim = nil
    self.token = self.token + 1
    self.results = {}
    self.state = "waiting"
    self.ours = true
    self.sentToken = self.token
    self.retried = false
    self.askingMore, self.moreLost = false, false
    ns.Try(function() ns.Gate():Cancel(KEY, true) end)
    if claim.name then
        local built = BuildQuery({ text = claim.name })
        self.lastKind = "browse"
        self.lastSend = function() Api().SendBrowseQuery(built) end
    else
        local keys = Copy(query)
        local sorts = Sorts(nil)
        self.lastQuery = { items = claim.items }
        self.lastKind = "items"
        self.lastSend = function() Api().SearchForItemKeys(keys, sorts) end
    end
    self.adopted = claim
    -- A list's search Tradeskills sends again itself, and each one it sends is
    -- taken here anew: this one is given up once the next would have come. A
    -- search for one item is asked once more here when no answer comes.
    local token = self.token
    if claim.name then
        ns.After(self.ANSWER_WAIT, function()
            if token == Search.token and not Search:AskAgain() then Search:GiveUp() end
        end)
    else
        ns.After(self.ANSWER_WAIT + self.LIST_CLAIM_WAIT, function()
            if token == Search.token then Search:GiveUp() end
        end)
    end
    Tell("adopted")
end

--------------------------------------------------------------------------------
-- Reading
--------------------------------------------------------------------------------

-- One row from a BrowseResultInfo. The name may not be known yet.
local function Read(info)
    local key = info.itemKey
    if type(key) ~= "table" then return nil end
    local itemKey = {}
    for k, v in pairs(key) do itemKey[k] = v end
    local row = {
        itemKey = itemKey,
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

--- The link of one auction under `itemKey`, its random stats in it, or nil
--- when the game has none to give.
function Search:SampleLink(itemKey)
    local link = Call("GetItemKeySampleLink", itemKey)
    local ok, isItem = pcall(function() return link:find("item:", 1, true) ~= nil end)
    return ok and isItem and link or nil
end

--- Reads the game's rows in `list` onto the end of `rows`.
local function ReadInto(rows, list)
    for _, info in ipairs(type(list) == "table" and list or {}) do
        local row = type(info) == "table" and Read(info)
        if row then rows[#rows + 1] = row end
    end
    return rows
end

--- Asks the search that is out once more: its answer was taken by someone
--- else's search, the game dropped a request, or nothing answered. Never a
--- second time, and never a search that has not gone out yet.
function Search:AskAgain()
    if self.state ~= "waiting" or self.retried or not self.lastSend or self.sentToken ~= self.token then
        return false
    end
    local send, kind = self.lastSend, self.lastKind
    Ask(kind, send)
    self.retried = true
    return true
end

--- The search that is out was lost for good: stop waiting for it, so Buy
--- does not read Searching until the player searches again. A late answer
--- still fills the list. One waiting its turn at the gate still stands.
function Search:GiveUp()
    if self.state ~= "waiting" or self.sentToken ~= self.token then return end
    -- The rows from before belong to an older search: no more pages of it.
    self.moreLost = true
    Settle()
end

--- The game's answer. A page more comes with its own rows (`page`), and only
--- those are read. Reading every row again made each page slower to show
--- than the one before it.
function Search:OnResults(added, page)
    if not self.ours then
        -- Ours was taken by someone else's search before its answer came:
        -- ask once more, then keep what we had.
        if not self:AskAgain() then self:GiveUp() end
        return
    end
    -- An answer to an older search of ours while the newest still waits
    -- its turn at the gate: not the newest's answer.
    if self.sentToken ~= self.token then return end
    if added and self.state == "done" and type(page) == "table" and #page > 0 then
        ReadInto(self.results, page)
    else
        self.results = ReadInto({}, Call("GetBrowseResults"))
    end
    self.state = "done"
    -- An answer, a late one too: the rest of it may be asked for.
    self.moreLost = false
    if added then self.askingMore, self.moreSent = false, nil end
    Tell("results")
end

function Search:Results() return self.results end
function Search:State() return self.state end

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
    self.moreSent, self.moreRetried, self.moreLost = nil, false, false
    self.lastSend = nil
    self.lastKind, self.lastQuery = nil, nil
    self.waitingNames = {}
    self.claim = nil
    self.unnamed = nil
    self.adopted = nil
    ns.Try(function() ns.Gate():Cancel(KEY, true) end)
    ns.Try(function() ns.Gate():Cancel(MORE_KEY, true) end)
end

function Search:OnLoad()
    local api = Api()
    local hook = rawget(_G, "hooksecurefunc")
    if type(api) == "table" and type(hook) == "function" then
        for _, name in ipairs({ "SendBrowseQuery", "SearchForFavorites", "SearchForItemKeys" }) do
            if type(api[name]) == "function" then
                pcall(hook, api, name, function(query) Search:OnSent(name, query) end)
            end
        end
    end
    ns.RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function() Search:OnResults(false) end)
    ns.RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function(_, page) Search:OnResults(true, page) end)
    -- The game let a request go while ours was out: it may have been ours.
    ns.RegisterEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function()
        Search:AskAgain()
        Search:MoreAgain()
    end)
    ns.RegisterEvent("ITEM_KEY_ITEM_INFO_RECEIVED", function(_, itemID) Search:OnNames(itemID) end)
    ns.RegisterEvent("AUCTION_HOUSE_FAVORITES_UPDATED", function() Tell("favorites") end)
    ns.RegisterEvent("AUCTION_HOUSE_SHOW", function()
        local ts = TS()
        if ts and ts:Present() then ts:WatchSearches(TakeClaim) end
    end)
    ns.OnAuctionHouseClosed(function() Search:Reset() end)
end
