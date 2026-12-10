-- A fake Tradeskills for the auction house tools tests: just the calls
-- Read/Tradeskills.lua makes for Ready to Sell, Auctions, Lists and Snipe,
-- each one noting that it ran.

local fake = {}

function fake.New()
    local calls, config = {}, { postDuration = 2 }
    fake.calls, fake.config = calls, config
    fake.labels, fake.states, fake.notes, fake.asking = {}, {}, {}, {}
    fake.ignored, fake.queueable, fake.printed = {}, {}, nil
    local function Note(...) calls[#calls + 1] = { ... } end

    local ts = { L = setmetatable({}, { __index = function(_, key) return key end }) }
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
    ts.PostPanel = panel

    ts.Posting = {
        Request = function(_, ...) Note("Request", ...) end,
        RowState = function(_, id) return fake.states[id] end,
        AskingFor = function(_, id) return fake.asking[id] end,
        AcceptConfirm = function(_, asking) Note("AcceptConfirm", asking) end,
        SkipConfirm = function(_, asking) Note("SkipConfirm", asking) end,
        SetIgnored = function(_, id, on) fake.ignored[#fake.ignored + 1] = id Note("SetIgnored", id, on) end,
        GetIgnored = function() return fake.ignored end,
        FarUnderUsual = function(_, id) return fake.farUnder == id end,
    }
    ts.SisterKeeps = { SellAnyway = function(_, id) Note("SellAnyway", id) end }
    ts.HiddenItemsWindow = { Toggle = function(_, anchor) Note("ToggleHidden", anchor) end }
    ts.Prices = { WatchScans = function() return true end }

    -- Your auctions, as Tradeskills judges them.
    fake.auctionRows = {}
    ts.MyAuctions = {
        Rows = function() return fake.auctionRows, { up = #fake.auctionRows, undercut = 0, worth = 0, alts = 0, read = true } end,
        CancelNext = function() Note("CancelNext") return true end,
        CanCheckPlaces = function() return fake.canCheck ~= false end,
        CheckPlaces = function() Note("CheckPlaces") end,
        OnRead = function() end,
        Cancel = function() end,
        NotePlaces = function() end,
        NoteMore = function() end,
    }
    ts.AuctionsView = {
        DetailTexts = function(row)
            if row.state == "undercut" then return { ("%d @ %d  cheapest %d  %d under"):format(row.quantity, row.unit, row.rival, row.gap) } end
            if row.alt then return { ("%s  %d @ %d"):format(row.who, row.quantity, row.unit) } end
            return { ("%d @ %d"):format(row.quantity or 1, row.unit or 0) }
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
    ts.ShoppingLists = lists
    ts.ListRulesUI = { Toggle = function(_, index, anchor) Note("ToggleRules", index, anchor) end }

    fake.ts = ts
    return ts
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
