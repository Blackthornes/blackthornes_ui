-- A fake Tradeskills for the auction house tools tests: just the calls
-- Read/Tradeskills.lua makes for Ready to Sell, Auctions, Lists and Snipe,
-- each one noting that it ran.

local fake = {}

--- Tradeskills' words: `words` holds a language's, any other key is itself.
--- Its Format takes values by place ("%1$s of %2$s"), as Tradeskills' does.
function fake.Words(words)
    local function Format(key, ...)
        local values = { ... }
        local text = words[key] or key
        if not text:find("%%%d+%$") then return text:format(...) end
        return (text:gsub("%%(%d+)%$(%a)", function(place, kind)
            return ("%" .. kind):format(values[tonumber(place)])
        end))
    end
    return setmetatable(words, { __index = function(_, key)
        if key == "Format" then return Format end
        return key
    end })
end

function fake.New()
    local calls, config = {}, { postDuration = 2 }
    fake.calls, fake.config = calls, config
    fake.labels, fake.states, fake.notes, fake.asking = {}, {}, {}, {}
    fake.ignored, fake.queueable, fake.printed = {}, {}, nil
    -- The posting guard, as Ready to Sell has it: fake.farBelow[id] (a
    -- fifth of its usual price), fake.vendor[id] (what a vendor pays),
    -- fake.market[id] (its market value), config.postAnyway (Bypass
    -- Disallowed Postings).
    fake.farBelow, fake.vendor, fake.market = {}, {}, {}
    local function Note(...) calls[#calls + 1] = { ... } end

    local ts = { L = fake.Words({}) }
    ts.Print = function(text) fake.printed = text end
    ts.Config = {
        Get = function(_, key) return config[key] end,
        Set = function(_, key, value) config[key] = value Note("Set", key, value) end,
    }
    ts.Profit = { OVERCUT_HELP = "Lists over the cheapest when its stack is small." }

    local panel = { view = "auctions", shownLines = {}, waitingLines = {},
        listAllLabel = "List Next (2 left)", listAllCount = 2, refreshes = 0 }
    panel.empty = { GetText = function() return fake.emptyText end }
    function panel:SetView(view) self.view = view Note("SetView", view) self:Refresh() end
    function panel:Refresh() self.refreshes = self.refreshes + 1 end
    function panel:RedoRow() end
    function panel:ListNext() Note("ListNext") end
    function panel:ListRow(line, shift) Note("ListRow", line.itemID, shift) end
    function panel:QueueableRows() return fake.queueable end
    function panel:QueueAll() Note("QueueAll") end
    function panel:SellAllWaiting() Note("SellAllWaiting") end
    panel._PostLabel = function(line) return fake.labels[line.itemID] or "List" end
    panel._RowNote = function(line)
        local note = fake.notes[line.itemID]
        if note then return note[1], note[2], note[3] end
    end
    panel.HoldsBack = function(line) return line.held ~= nil end
    panel.AnywayQuantity = function(line) return line.held and line.count or line.postQuantity end
    panel.TrendShort = function(id) return fake.trends and fake.trends[id] end
    -- The drawer's own row card.
    panel._ShowRowTooltip = function(owner, line)
        GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
        GameTooltip:AddLine(line.label or "")
        GameTooltip:AddLine("In bags " .. tostring(line.count))
        GameTooltip:AddLine(("Listing %d of %d"):format(line.postQuantity or 0, line.count or 0))
        GameTooltip:Show()
        Note("ShowRowTooltip", line.itemID, owner)
    end
    ts.PostPanel = panel
    ts.KeepBox = { Open = function(_, line, anchor) Note("KeepBox", line.itemID, anchor) end }
    ts.PricesUI = { ShowItem = function(_, id, link) Note("ShowItem", id, link) end }

    ts.Posting = {
        Request = function(_, ...) Note("Request", ...) end,
        RowState = function(_, id, link) return fake.states[link or id] or fake.states[id] end,
        -- As Tradeskills' own: the item, and its random suffix when it has one.
        RowKey = function(id, link)
            local suffix = type(link) == "string" and link:match("item:%d+::::::(%d+)")
            return suffix and (id .. ":" .. suffix) or id
        end,
        AskingFor = function(_, id, link) return fake.asking[link or id] or fake.asking[id] end,
        AcceptConfirm = function(_, asking) Note("AcceptConfirm", asking) end,
        SkipConfirm = function(_, asking) Note("SkipConfirm", asking) end,
        SetIgnored = function(_, id, on) fake.ignored[#fake.ignored + 1] = id Note("SetIgnored", id, on) end,
        GetIgnored = function() return fake.ignored end,
        IsIgnored = function(_, id)
            for _, x in ipairs(fake.ignored) do if x == id then return true end end
            return false
        end,
        FarUnderUsual = function(self, id, price, byHand)
            if byHand or type(price) ~= "number" or self:PostsAnyway() then return false end
            local below, vendor = fake.farBelow[id], fake.vendor[id]
            return below ~= nil and price < below and not (vendor and price < vendor)
        end,
        GetPriceFloor = function(_, id, byHand)
            local vendor, below = fake.vendor[id], not byHand and fake.farBelow[id] or nil
            if below and (not vendor or below > vendor) then
                return below, "that is a fraction of what it normally sells for", "market"
            end
            if vendor then return vendor, "a vendor pays more than that", "vendor" end
            return nil
        end,
        PostsAnyway = function() return config.postAnyway == true end,
        MarketAndLowest = function(_, id)
            local market = fake.market[id]
            return market and tostring(market) or "none", "none", market
        end,
        NormalisePrice = function(_, price, commodity)
            if commodity == false then return math.floor(price / 100) * 100 end
            return math.floor(price)
        end,
        SetChosenPrice = function(_, id, price, link) Note("SetChosenPrice", id, price, link) end,
        SetChosenQuantity = function(_, id, n) Note("SetChosenQuantity", id, n) end,
        ClearChosenQuantity = function(_, id) Note("ClearChosenQuantity", id) end,
    }
    ts.SisterKeeps = { SellAnyway = function(_, id) Note("SellAnyway", id) end }
    ts.HiddenItemsWindow = { Toggle = function(_, anchor) Note("ToggleHidden", anchor) end }
    fake.scanWatchers = {}
    ts.Prices = { WatchScans = function(_, fn) fake.scanWatchers[#fake.scanWatchers + 1] = fn return true end }
    -- Tradeskills' lone-low rule (Data/Prices.lua IsLoneLow), as its
    -- Summarise answers it: only the sixth value, the lone listing's price.
    function ts.Prices:Summarise(listings, reference)
        fake.summarised = listings
        table.sort(listings, function(a, b) return a.unitPrice < b.unitPrice end)
        local total = 0
        for _, listing in ipairs(listings) do total = total + (listing.quantity or 1) end
        local first, second = listings[1], listings[2]
        local lone
        if first and second and not first.isOwn then
            local quantity = first.quantity or 1
            local half = quantity > 1 and quantity * 2 >= total
            if not half and first.unitPrice < second.unitPrice / 3
                and not (reference and reference > 0 and first.unitPrice >= reference / 3) then
                lone = first.unitPrice
            end
        end
        return nil, nil, total, nil, nil, lone, nil
    end
    -- fake.scanAge[itemID]: seconds since the item's last scan.
    fake.scanAge = {}
    function ts.Prices:GetAge(id) return fake.scanAge[id] end
    ts.Util = ts.Util or {}
    -- Items in ts.oneEach never stack: their buyout is left whole.
    ts.oneEach = {}
    function ts.Util.UnitPriceFromStack(itemID, total, quantity)
        if ts.oneEach[itemID] or not quantity or quantity <= 1 then return total end
        return math.floor(total / quantity)
    end
    function ts.Util.FormatAge(seconds)
        if seconds < 60 then return "just now" end
        if seconds < 3600 then return ("%dm"):format(math.floor(seconds / 60)) end
        if seconds < 86400 then return ("%dh"):format(math.floor(seconds / 3600)) end
        return ("%dd"):format(math.floor(seconds / 86400))
    end
    function ts.Util.FormatAgeAgo(seconds)
        return ts.Util.FormatAge(seconds) .. (seconds < 60 and "" or " ago")
    end
    ts.Recipes = ts.Recipes or {}
    fake.names = {}
    function ts.Recipes:GetCharacterName(who) return fake.names[who] end
    function ts.Prices:GetScanValue(id, kind) return kind == "market" and fake.market[id] or nil end
    -- The Sell tab's price graph: fake.priceWindow(itemID, seconds, link)
    -- gives what PriceGraph:Window would; nil means Tradeskills can't say.
    fake.priceWindow = nil
    ts.PriceGraph = {
        Window = function(_, itemID, seconds, now, link)
            Note("PriceWindow", itemID, seconds, link)
            if fake.priceWindow then return fake.priceWindow(itemID, seconds, link) end
        end,
    }

    -- Your auctions, as Tradeskills judges them.
    fake.auctionRows = {}
    ts.MyAuctions = {
        Rows = function() return fake.auctionRows, { up = #fake.auctionRows, undercut = 0, worth = 0, alts = 0, read = true } end,
        CancelNext = function() Note("CancelNext") return true end,
        -- The first row of yours undercut, as Tradeskills picks it.
        NextUndercut = function(_, rows)
            for _, row in ipairs(rows or fake.auctionRows) do
                if row.mine and row.state == "undercut" and not row.cancelling then return row end
            end
        end,
        CanCheckPlaces = function() return fake.canCheck ~= false end,
        CheckPlaces = function() Note("CheckPlaces") end,
        OnRead = function() end,
        Cancel = function() end,
        NotePlaces = function() end,
        NoteMore = function() end,
    }
    ts.AuctionsView = {
        PlaceText = function(row)
            if row.ahead then
                return row.ahead > 0 and ("|cffffb347%d ahead of you|r"):format(row.ahead) or "|cff6fcf6fFirst in line|r"
            end
            if (row.more or 0) > 0 then return ("|cffffb347%d more at your price|r"):format(row.more) end
            return nil
        end,
        BadgeText = function(row)
            if row.alt then return "Log in to cancel", "dim" end
            if row.state == "cheapest" then return "Cheapest", "profit" end
            if row.state == "unknown" then return "Unknown", "muted" end
            return nil
        end,
    }
    -- Shopping lists: the queue's needs and your own lists.
    fake.queueLines, fake.lists = {}, {}
    local lists = { version = 0 }
    local function Line(id, want, have)
        local need = math.max(0, want - (have or 0))
        local unit = fake.unit and fake.unit[id]
        return { itemID = id, want = want, have = have or 0, need = need, unit = unit, cost = unit and unit * need or nil }
    end
    lists.QueueLines = function() return fake.queueLines end
    lists.Readable = function()
        local out = {}
        for i, list in ipairs(fake.lists) do out[#out + 1] = { index = i, list = list } end
        return out
    end
    lists.Lines = function(_, index)
        local out = {}
        for _, item in ipairs((fake.lists[index] or {}).items or {}) do out[#out + 1] = Line(item.id, item.want, fake.have and fake.have[item.id]) end
        return out
    end
    lists.Linked = function() return {} end
    lists.Total = function(lines)
        local total = 0
        for _, line in ipairs(lines) do if (line.need or 0) > 0 and line.cost then total = total + line.cost end end
        return total, 0
    end
    lists.CanSearch = function(line) return (line.need or 0) > 0 end
    lists.Searchable = function(lines)
        local ids = {}
        for _, line in ipairs(lines) do if (line.need or 0) > 0 then ids[#ids + 1] = line.itemID end end
        return ids
    end
    lists.Make = function(_, name)
        if not name or name == "" then return nil, "Give the list a name." end
        fake.lists[#fake.lists + 1] = { name = name, id = #fake.lists + 1, items = {} }
        Note("Make", name)
        return #fake.lists
    end
    lists.Rename = function(_, index, name) fake.lists[index].name = name Note("Rename", index, name) return true end
    lists.Delete = function(_, index) table.remove(fake.lists, index) Note("Delete", index) return true end
    lists.SaveQueue = function(_, name) Note("SaveQueue", name) return lists.Make(nil, name) end
    lists.ResolveItem = function(text) return fake.names and fake.names[text] or tonumber(text) end
    lists.Add = function(_, index, id, want)
        table.insert(fake.lists[index].items, { id = id, want = want })
        Note("Add", index, id, want)
        return true
    end
    lists.Remove = function(_, index, id)
        for i, item in ipairs(fake.lists[index].items) do
            if item.id == id then table.remove(fake.lists[index].items, i) Note("Remove", index, id) return true end
        end
        return false
    end
    lists.SetWant = function(_, index, id, want)
        for _, item in ipairs(fake.lists[index].items) do if item.id == id then item.want = want end end
        Note("SetWant", index, id, want)
        return true
    end
    lists.Export = function(_, index) return "BTS-LIST:" .. tostring(fake.lists[index].name) end
    lists.Import = function(_, text) Note("Import", text) return lists.Make(nil, "Pasted") end
    -- The names Add Item: suggests, as ShoppingLists keeps its index: built
    -- over frames (fake.namesBuilt false holds it, done kept in
    -- fake.namesDone), then names holding what was typed, best first.
    fake.suggestNames, fake.namesBuilt, fake.namesDone = {}, true, nil
    lists.BuildNames = function(_, done)
        Note("BuildNames")
        if not fake.namesBuilt then fake.namesDone = done end
    end
    lists.Suggest = function(_, text, most)
        Note("Suggest", text)
        local found = {}
        if not fake.namesBuilt or type(text) ~= "string" then return found end
        local wanted = text:lower()
        for _, entry in ipairs(fake.suggestNames) do
            if entry.name:lower():find(wanted, 1, true) and #found < (most or 6) then
                found[#found + 1] = { id = entry.id, name = entry.name, rank = 2, lower = entry.name:lower() }
            end
        end
        return found
    end
    ts.ShoppingLists = lists
    -- Buy Sets, kept as plainly as Tradeskills' ListSets keeps its run.
    ts.ShoppingListsView = { Refresh = function() end }
    -- How Tradeskills' Add Item: box reads what was typed.
    function ts.ShoppingListsView.SplitCount(text)
        if type(text) ~= "string" then return "", 1 end
        text = text:gsub("^%s+", ""):gsub("%s+$", "")
        local name, count = text:match("^(.-)%s+[xX%*]?(%d+)$")
        if name and name ~= "" then return name, tonumber(count) end
        count, name = text:match("^(%d+)%s*[xX%*]?%s+(.+)$")
        if name then return name, tonumber(count) end
        return text, 1
    end
    function ts.ShoppingListsView.ParseAdd(text)
        if type(text) ~= "string" then return nil end
        text = text:gsub("^%s+", ""):gsub("%s+$", "")
        local id = lists.ResolveItem(text)
        if id then return id, 1 end
        local name, count = ts.ShoppingListsView.SplitCount(text)
        if name ~= text then
            id = lists.ResolveItem(name)
            if id then return id, count end
        end
        local best = lists:Suggest(name, 1)[1]
        if best then return best.id, count end
        return nil
    end
    local sets = { run = nil }
    function sets:RunFor(key) if self.run and self.run.key == key then return self.run end end
    function sets:Start(key, limit)
        Note("StartSets", key, limit)
        self.run = { key = key, limit = limit, phase = "reading" }
        ts.ShoppingListsView:Refresh(true)
    end
    function sets:Active()
        local run = self.run
        if not (run and run.phase == "ready") then return nil end
        for i, row in ipairs(run.rows) do
            if row.state and row.state ~= "todo" and row.state ~= "got" then return i end
        end
        for i, row in ipairs(run.rows) do if row.state == "todo" then return i end end
    end
    function sets:Press(i) Note("PressSet", i) end
    function sets:Stop()
        Note("StopSets")
        self.run = nil
        ts.ShoppingListsView:Refresh(true)
    end
    ts.ListSets = sets
    ts.BuyQuantity = {
        Want = function(_, id, n) Note("Want", id, n) end,
        WantMany = function(_, counts) Note("WantMany", counts) end,
    }
    ts.ListRulesUI = { Toggle = function(_, index, anchor) Note("ToggleRules", index, anchor) end }

    -- Snipe: the deal hunter and its view, as Tradeskills keeps them.
    config.snipeTab, config.snipeCap, config.snipePct = true, 50000, 60
    local snipe = { running = false, spent = 0, finds = {}, version = 0, pending = nil, armed = nil }
    function snipe:Cap() return config.snipeCap or 0 end
    function snipe:ConfirmOver() return config.snipeConfirmOver or 0 end
    function snipe:Percent() return config.snipePct or 50 end
    function snipe:Watch() return config.snipeWatch or "priced" end
    function snipe:ListChoice() return config.snipeList end
    function snipe:IsRunning() return self.running end
    function snipe:Spent() return self.spent end
    function snipe:Finds() return self.finds end
    function snipe:Progress()
        if not (self.running and fake.pass) then return nil end
        return fake.pass[1], fake.pass[2], 180
    end
    function snipe:Start() self.running = true Note("Start") ts.SnipeView:Changed() end
    function snipe:Stop() self.running = false Note("Stop") ts.SnipeView:Changed() end
    function snipe:Restart() Note("Restart") end
    function snipe:ReadySoon() Note("ReadySoon") end
    function snipe:Ignore(find) Note("Ignore", find.itemID) end
    function snipe:Buy(find) Note("Buy", find.itemID) self.pending = { find = find, phase = "asking" } end
    function snipe:Pay() Note("Pay", self.pending and self.pending.find.itemID) end
    function snipe:BuyNext() Note("BuyNext") end
    function snipe:OnBrowseResults() end
    snipe.Profit = function(find) return (find.worth or 0) - (find.price or 0) end
    snipe.Deal = function(price, worth)
        if not (price and worth and worth > 0) then return nil end
        return math.floor((1 - price / worth) * 100 + 0.5)
    end
    ts.Snipe = snipe

    local view = { sortKey = "deal", sortDown = true, held = nil, newCount = 0 }
    function view:Changed() Note("Changed") end
    function view:SortedFinds()
        local rows = {}
        for _, find in ipairs(snipe.finds) do rows[#rows + 1] = find end
        if self.held then
            local kept = {}
            for _, id in ipairs(self.held) do
                for _, find in ipairs(rows) do if find.itemID == id then kept[#kept + 1] = find end end
            end
            self.newCount = #rows - #kept
            return kept
        end
        self.newCount = 0
        return rows
    end
    function view:Hold(on)
        if on then
            self.held = {}
            for _, find in ipairs(snipe.finds) do self.held[#self.held + 1] = find.itemID end
        else
            self.held = nil
        end
        Note("Hold", on)
    end
    function view:SortBy(key) self.sortKey = key Note("SortBy", key) self:Changed() end
    function view:Toggle() if snipe.running then snipe:Stop() else snipe:Start() end end
    function view:BuyTop() snipe:BuyNext() end
    function view:BuyState()
        if snipe.pending then return fake.topText or "Asking", fake.topText ~= nil end
        return "Buy It", #snipe.finds > 0
    end
    function view:RowBuy(find) Note("RowBuy", find.itemID) end
    view.RowBuyState = function(find)
        local pending = snipe.pending
        if pending and pending.find == find then
            if snipe.armed == pending then return "Confirm", true end
            if pending.phase == "expired" then return "Check Price Again", true end
            if pending.phase == "quoted" and not pending.item and pending.fromClick then return "Pay 1g 20s", true end
            if pending.phase == "quoted" or pending.phase == "planned" then return "Buy 20 for 1g 20s", true end
            return "Checking", false
        end
        return "Buy", pending == nil
    end
    view.ClickRow = function(find, _, mouse) Note("ClickRow", find.itemID, mouse) end
    view.HoldShare = function() return fake.holdShare end
    view.ProgressText = function()
        if not (snipe.running and fake.pass) then return nil end
        return ("Checked %d of %d. A full pass takes about 3m."):format(fake.pass[1], fake.pass[2])
    end
    function view:EmptyText() return "Nothing to snipe yet. Scan the auction house first." end
    function view:Summary()
        if snipe:Cap() <= 0 then return "Set a Spending Cap first." end
        return ("Spent: %d of %d"):format(snipe.spent, snipe:Cap())
    end
    function view:ListOptions()
        local options = { { value = 0, text = "All Lists" } }
        for i, list in ipairs(fake.lists) do options[#options + 1] = { value = list.id or i, text = list.name } end
        return options
    end
    ts.SnipeView = view
    panel.ShowsSnipe = function() return config.snipeTab == true end

    -- Favors: the steps toward a favor goal.
    fake.favorSteps, fake.favorLeft, fake.favorPlan, fake.favorKind = {}, 0, nil, {}
    local favors = { pending = nil }
    function favors:Steps() return fake.favorSteps, fake.favorLeft, fake.favorPlan end
    favors.NextStep = function(steps)
        for _, step in ipairs(steps or {}) do if not step.done then return step end end
    end
    favors.Kind = function(step) return fake.favorKind[step.itemID] or "buy" end
    function favors:BuyNext() Note("FavorBuyNext") end
    ts.FavorsView = favors
    panel.ShowsFavors = function() return fake.favorPlan ~= nil end

    fake.ts = ts
    return ts
end

--- Tradeskills' Sale Total still to list, as UI/SaleTotal.lua works it out.
function fake.SaleLeft(lines)
    local total, count = 0, 0
    for _, line in ipairs(lines) do
        if not line.held and not line.noted then
            count = count + 1
            total = total + (line.postTotal or 0)
        end
    end
    return total, count
end

--- A falling week of prices up to `now`: one an hour from 7 days ago, 400
--- down to 352, with how many were up each hour.
function fake.Week(now)
    local points, listed = {}, {}
    for i = 0, 167 do
        local t = now - (167 - i) * 3600
        points[#points + 1] = { t = t, p = 400 - math.floor(i * 48 / 167) }
        listed[#listed + 1] = { t = t, q = 100 + i }
    end
    return { kind = "hourly", tracked = true, seconds = 7 * 86400, now = now, points = points, listed = listed, prices = #points }
end

--- Did a call named `name` run? Gives the first one's values.
function fake.Called(name)
    for _, call in ipairs(fake.calls) do
        if call[1] == name then return call end
    end
end

function fake.Count(name)
    local n = 0
    for _, call in ipairs(fake.calls) do if call[1] == name then n = n + 1 end end
    return n
end

function fake.Clear()
    for i = #fake.calls, 1, -1 do fake.calls[i] = nil end
end

--- The drawer works its rows out again (as its Refresh does), with `lines`.
function fake.SetLines(lines, waiting)
    local panel = fake.ts.PostPanel
    panel.shownLines = lines
    panel.waitingLines = waiting or {}
    panel:Refresh()
end

return fake
