-- The auction house scenes for tools/preview.py, with mockups 11 and 12's
-- made-up items. tools/preview.py adds these to tools/preview_scenes.lua's.

local scenes = {}

-- The window's box in the mockups, taken out of the picture behind ours.
local WINDOW = { 24, 72, 2904, 1252 }

-- Mockup 11's items: name, quality, available, price, percent of value.
local ITEMS = {
    { "Copper Rod", 1, 111, 29, 82 }, { "Plans: Copper Chain Vest", 2, 68, 48, 61 },
    { "Copper Bracers", 2, 104, 50, 95 }, { "Rough Copper Bomb", 1, 668, 60, 120 },
    { "Plans: Gemmed Copper Gauntlets", 2, 21, 100, 77 }, { "Large Copper Bomb", 1, 115, 184, 104 },
    { "Copper Chain Pants", 2, 224, 190, 88 }, { "Plans: Runed Copper Breastplate", 2, 24, 197, 71 },
    { "Copper Chain Belt", 2, 178, 200, 93 }, { "Copper Mace", 1, 9, 200, 110 },
    { "Rough Copper Vest", 2, 14, 200, 64 }, { "Handful of Copper Bolts", 1, 5041, 240, 97 },
    { "Copper Ore", 1, 10467, 250, 89 }, { "Copper Tube", 1, 2138, 316, 102 },
    { "Copper Bar", 1, 3425, 349, 89 }, { "Runed Copper Belt", 2, 69, 370, 115 },
    { "Runed Copper Bracers", 2, 68, 394, 99 },
}

local CATEGORIES = { "Weapons", "Armor", "Containers", "Consumables",
    { "Trade Goods", { "Metal & Stone", "Parts", "Cloth", "Leather", "Herbs" } },
    "Ammo", "Recipes", "Quest Items", "Miscellaneous" }

-- Loads the addon over the fake auction house with mockup 11's items.
local function Load(env, withTS, locale)
    local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
    local tsfake = withTS and dofile(lfs_cwd .. "/tools/fake_ts_ah.lua") or nil
    local values = {}
    local ns = env.Load(locale, { before = function()
        fake.Install(env)
        local cats = {}
        for i, c in ipairs(CATEGORIES) do
            if type(c) == "table" then
                local children = {}
                for j, name in ipairs(c[2]) do children[j] = { name = name, filters = { { classID = 7, subClassID = j } } } end
                cats[i] = { name = c[1], filters = { { classID = 7 } }, subCategories = children }
            else
                cats[i] = { name = c, filters = { { classID = 100 + i } } }
            end
        end
        _G.AuctionCategories = cats
        for i, item in ipairs(ITEMS) do
            local id = 9000 + i
            fake.info[id] = { name = item[1], quality = item[2], icon = "Interface\\Icons\\INV_Misc_Bag_10", commodity = item[2] == 1, vendor = 5 }
            values[id] = math.floor(item[4] * 100 / item[5] + 0.5)
        end
        _G.BlackthornesTS = { Prices = { WatchScans = function() return true end }, UI = { TriggerScan = function() end }, Scanner = {} }
        if tsfake then
            local ts = tsfake.New()
            ts.UI, ts.Scanner = _G.BlackthornesTS.UI, _G.BlackthornesTS.Scanner
            _G.BlackthornesTS = ts
            if withTS ~= true then withTS(ts, tsfake, fake) end
        end
        _G.BlackthornesTS_API = { version = 1, GetPrice = function(id) return values[id] end }
    end })
    fake.Open()
    return ns, fake, tsfake
end

local function ShowBuy(env)
    local ns, fake = Load(env)
    local Buy, Search = ns.AuctionBuy, ns.AuctionSearch
    Buy.category = Search:Categories()[5].children[1]
    Buy.box:SetText("copper")
    Buy:Search()
    env.RunTimers(0.1)
    fake.browse = {}
    for i, item in ipairs(ITEMS) do
        fake.browse[i] = { itemKey = C_AuctionHouse.MakeItemKey(9000 + i), totalQuantity = item[3], minPrice = item[4] }
    end
    env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    env.RunTimers(0.1)
    return ns, fake
end

scenes["ah-buy"] = {
    mockup = "11-glass-gold-ah-buy.png",
    crop = { 0, 60, 2930, 1270 },
    clear = { WINDOW },
    build = function(env)
        local ns, fake = ShowBuy(env)
        local Buy = ns.AuctionBuy
        for _, row in ipairs(Buy.results.rows) do
            if row.data and row.data.name == "Copper Bar" then Buy:Pick(row.data) end
        end
        env.RunTimers(2)
        fake.commodities[9015] = {
            { unitPrice = 349, quantity = 20, auctionID = 1 }, { unitPrice = 350, quantity = 200, auctionID = 2 },
            { unitPrice = 355, quantity = 1205, auctionID = 3 }, { unitPrice = 360, quantity = 2000, auctionID = 4 },
        }
        env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 9015)
        ns.AuctionBuyPane.quantityBox:GetScript("OnEditFocusGained")(ns.AuctionBuyPane.quantityBox)
        for _, row in ipairs(Buy.results.rows) do
            if row.data and row.data.name == "Copper Ore" then row:GetScript("OnEnter")(row) end
        end
        Buy.box:GetScript("OnEditFocusGained")(Buy.box)
        env.RunTimers(0.1)
        ns.AuctionBuyPane:DrawCommodity()
    end,
}

-- A search from Tradeskills' craft queue: the box filled with what the
-- queue still needs, and Tradeskills' warning over Buy Now.
scenes["ah-buy-warn"] = {
    mockup = "11-glass-gold-ah-buy.png",
    crop = { 0, 60, 2930, 1270 },
    clear = { WINDOW },
    build = function(env)
        local ns, fake = Load(env, function(ts)
            ts.Scanner.ExpectSearch = function() end
            ts.BuyQuantity = {
                Want = function() end, WantMany = function() end,
                WantFor = function(_, id) return { itemID = id, quantity = 1400 } end,
                StillNeeded = function(_, _, fallback) return fallback end,
                OnShoppingList = function() return true end,
                Judge = function(_, _, quantity, live)
                    local estimate = quantity * 300
                    return { live = live, estimate = estimate, more = live - estimate,
                        percent = math.floor((live - estimate) / estimate * 100 + 0.5) }
                end,
            }
        end)
        local Buy, Search = ns.AuctionBuy, ns.AuctionSearch
        ns.Read.Tradeskills.onSearch({ itemID = 9015, name = "Copper Bar" })
        C_AuctionHouse.SendBrowseQuery({ searchString = "Copper Bar" })
        fake.browse = { { itemKey = C_AuctionHouse.MakeItemKey(9015), totalQuantity = 3425, minPrice = 349 } }
        env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
        env.RunTimers(2)
        fake.commodities[9015] = {
            { unitPrice = 349, quantity = 20, auctionID = 1 }, { unitPrice = 350, quantity = 200, auctionID = 2 },
            { unitPrice = 355, quantity = 1205, auctionID = 3 }, { unitPrice = 360, quantity = 2000, auctionID = 4 },
        }
        env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 9015)
        env.RunTimers(0.1)
        ns.AuctionBuyPane:DrawCommodity()
    end,
}

-- Tradeskills' "Show Percent of Value:" on: each price level's percent.
scenes["ah-buy-percent"] = {
    mockup = "11-glass-gold-ah-buy.png",
    crop = { 0, 60, 2930, 1270 },
    clear = { WINDOW },
    build = function(env)
        local ns, fake = Load(env, function(ts, tsfake)
            tsfake.config.percentOfValue = true
            ts.ItemTooltip = { AuctionValue = function(_, id) if id == 9015 then return 392 end end }
        end)
        local Buy, Search = ns.AuctionBuy, ns.AuctionSearch
        Buy.box:SetText("copper")
        Buy:Search()
        env.RunTimers(0.1)
        fake.browse = { { itemKey = C_AuctionHouse.MakeItemKey(9015), totalQuantity = 3425, minPrice = 349 } }
        env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
        env.RunTimers(0.1)
        for _, row in ipairs(Buy.results.rows) do
            if row.data and row.data.itemID == 9015 then Buy:Pick(row.data) end
        end
        env.RunTimers(2)
        fake.commodities[9015] = {
            { unitPrice = 349, quantity = 20, auctionID = 1 }, { unitPrice = 380, quantity = 200, auctionID = 2 },
            { unitPrice = 399, quantity = 1205, auctionID = 3 }, { unitPrice = 450, quantity = 2000, auctionID = 4 },
        }
        env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 9015)
        env.RunTimers(0.1)
        ns.AuctionBuyPane:DrawCommodity()
    end,
}

-- An item's listings with the percent on.
scenes["ah-buy-item-percent"] = {
    mockup = "11-glass-gold-ah-buy.png",
    crop = { 0, 60, 2930, 1270 },
    clear = { WINDOW },
    build = function(env)
        local ns, fake = Load(env, function(ts, tsfake)
            tsfake.config.percentOfValue = true
            ts.ItemTooltip = { AuctionValue = function(_, id) if id == 9007 then return 20000 end end }
        end)
        _G.UnitGUID = function(unit) return unit == "player" and "Player-1-0001" or nil end
        local Buy = ns.AuctionBuy
        Buy.box:SetText("tube")
        Buy:Search()
        env.RunTimers(0.1)
        fake.browse = { { itemKey = C_AuctionHouse.MakeItemKey(9007), totalQuantity = 4, minPrice = 18500 } }
        env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
        env.RunTimers(0.1)
        for _, row in ipairs(Buy.results.rows) do
            if row.data and row.data.itemID == 9007 then Buy:Pick(row.data) end
        end
        env.RunTimers(2)
        local key = C_AuctionHouse.MakeItemKey(9007)
        fake.items[9007] = {
            { auctionID = 1, itemKey = key, quantity = 1, minBid = 15000, buyoutAmount = 18500, timeLeft = 3 },
            { auctionID = 2, itemKey = key, quantity = 1, minBid = 16000, bidAmount = 17000, buyoutAmount = 21000, timeLeft = 2 },
            { auctionID = 3, itemKey = key, quantity = 1, minBid = 20000, buyoutAmount = 24000, timeLeft = 1 },
            { auctionID = 4, itemKey = key, quantity = 1, minBid = 18000, timeLeft = 0, bidder = "Player-1-0001" },
        }
        env.Fire("ITEM_SEARCH_RESULTS_UPDATED", key)
        env.RunTimers(0.1)
        ns.AuctionBuyPane:DrawItem()
    end,
}

-- Mockup 12's bags: name, quality, count, value each.
local BAGS = {
    { 15, 20, 392 }, { 13, 37, 281 }, { 4, 6, 58 }, { 7, 1, 216 }, { 6, 4, 190 }, { 14, 2, 309 }, { 16, 1, 322 },
}

scenes["ah-sell"] = {
    mockup = "12-glass-gold-ah-sell.png",
    crop = { 0, 60, 2930, 1270 },
    clear = { WINDOW },
    build = function(env)
        local ns, fake = Load(env)
        local values = {}
        for i, b in ipairs(BAGS) do
            local id = 9000 + b[1]
            fake.Bag(math.floor((i - 1) / 16), (i - 1) % 16 + 1, id, b[2])
            values[id] = b[3]
        end
        _G.BlackthornesTS_API.GetPrice = function(id) return values[id] end
        local Window, Sell = ns.AuctionWindow, ns.AuctionSell
        Window:SelectTab("sell")
        Sell.bagSort = nil
        for _, row in ipairs(Sell.bags.rows) do
            if row.data and row.data.name == "Copper Bar" then Sell:Pick(row.data) end
        end
        env.RunTimers(2)
        fake.commodities[9015] = {
            { unitPrice = 349, quantity = 20 }, { unitPrice = 350, quantity = 200 }, { unitPrice = 355, quantity = 1205 },
            { unitPrice = 360, quantity = 2000 }, { unitPrice = 375, quantity = 40, containsOwnerItem = true, numOwnerItems = 40 },
            { unitPrice = 399, quantity = 360 },
        }
        env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 9015)
        ns.AuctionSelling:SetPrice(348, true)
        Sell:FillForm()
        local box = Sell.price.boxes[3]
        box:GetScript("OnEditFocusGained")(box)
        env.RunTimers(0.1)
    end,
}

-- Tradeskills' Ready to Sell on our Sell tab (no mockup of its own: drawn
-- over mockup 12's world, beside its Sell tab).
local function Line(n, count, most, price, extra)
    local line = { itemID = 9000 + n, label = ITEMS[n][1], count = most, maxQuantity = most,
        postQuantity = count, unitPrice = price, postTotal = count * price }
    for k, v in pairs(extra or {}) do line[k] = v end
    return line
end

scenes["ah-ready"] = {
    mockup = "12-glass-gold-ah-sell.png",
    crop = { 0, 60, 2930, 1270 },
    clear = { WINDOW },
    build = function(env)
        local ns, fake, tsfake = Load(env, true)
        for i, b in ipairs(BAGS) do
            fake.Bag(math.floor((i - 1) / 16), (i - 1) % 16 + 1, 9000 + b[1], b[2])
        end
        local wait = Line(16, 1, 1, 370, { butlerWait = { short = "Equipment backup set" } })
        local lines = {
            Line(15, 20, 25, 348),
            Line(13, 37, 37, 249),
            Line(7, 1, 1, 21000, { atALoss = true }),
            Line(4, 6, 6, 60),
            Line(6, 4, 4, 184),
            Line(14, 2, 2, 316, { held = "Keep on Hand: 2" }),
            wait,
        }
        tsfake.notes[9013] = { "Price checked", "profit", false }
        tsfake.trends = { [9004] = "|cff4fd18b|TInterface\\Buttons\\Arrow-Up-Up:12:12|t12%|r" }
        tsfake.ignored = { 1, 2 }
        tsfake.labels[9016] = "Sell Anyway"
        _G.BlackthornesTS.Posting.GetIgnored = function() return tsfake.ignored end
        -- The Tradeskills button and the Potential Sale Total, as Tradeskills has them.
        _G.BlackthornesTS.UI.OpenFullHere = function() end
        _G.BlackthornesTS.SaleTotal = {
            listed = 6960, listings = 1,
            Left = function(rows)
                local total, count = 0, 0
                for _, row in ipairs(rows) do
                    if not row.held and not row.noted then count = count + 1 total = total + (row.postTotal or 0) end
                end
                return total, count
            end,
        }
        tsfake.SetLines(lines, { wait })
        local Window = ns.AuctionWindow
        Window:UpdateScan()
        Window:SelectTab("sell")
        env.RunTimers(0.2)
        local first = ns.AuctionReady.list.rows[1]
        first:GetScript("OnClick")(first, "LeftButton")
        env.RunTimers(2)
        fake.commodities[9015] = {
            { unitPrice = 349, quantity = 20 }, { unitPrice = 350, quantity = 200 }, { unitPrice = 355, quantity = 1205 },
            { unitPrice = 360, quantity = 2000 }, { unitPrice = 375, quantity = 40, containsOwnerItem = true, numOwnerItems = 40 },
        }
        env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 9015)
        env.RunTimers(0.2)
    end,
}

-- Buy Sets under way on a list of your own (over mockup 11's world).
scenes["ah-lists-sets"] = {
    mockup = "11-glass-gold-ah-buy.png",
    crop = { 0, 60, 2930, 1270 },
    clear = { WINDOW },
    build = function(env)
        local ns, fake, tsfake = Load(env, function(ts, tsfake)
            tsfake.unit = { [9015] = 349, [9013] = 250 }
            tsfake.lists = {
                { name = "Blacksmithing to 125", id = 1, items = { { id = 9015, want = 3 }, { id = 9013, want = 2 },
                    { id = 9012, want = 1 }, { id = 9014, want = 1 } } },
            }
        end)
        local Window, Lists = ns.AuctionWindow, ns.AuctionLists
        Window:SelectTab("lists")
        env.RunTimers(0.2)
        local row = Lists.picker.rows[2]
        row:GetScript("OnClick")(row, "LeftButton")
        env.RunTimers(0.2)
        local ts = _G.BlackthornesTS
        ts.ListSets.run = { key = 1, phase = "ready", sets = 12, total = 251400, rows = {
            { itemID = 9015, buy = 36, cost = 12600, quote = 12564, state = "got" },
            { itemID = 9013, buy = 24, cost = 6000, state = "quoted", quote = 6024 },
            { itemID = 9012, buy = 12, cost = 2880, state = "todo" },
            { itemID = 9014, buy = 9, cost = 2844, state = "todo", short = true },
        } }
        Lists:Draw()
    end,
}

-- Tradeskills' shopping lists on the Lists tab (over mockup 11's world).
scenes["ah-lists"] = {
    mockup = "11-glass-gold-ah-buy.png",
    crop = { 0, 60, 2930, 1270 },
    clear = { WINDOW },
    build = function(env)
        local ns, fake, tsfake = Load(env, function(ts, tsfake)
            tsfake.unit = { [9015] = 349, [9013] = 250, [9014] = 316, [9012] = 240 }
            tsfake.have = { [9013] = 12 }
            tsfake.queueLines = {
                { itemID = 9015, want = 40, have = 6, need = 34, unit = 349, cost = 11866 },
                { itemID = 9014, want = 6, have = 0, need = 6, unit = 316, cost = 1896 },
            }
            tsfake.lists = {
                { name = "Blacksmithing to 125", id = 1, items = { { id = 9015, want = 60 }, { id = 9013, want = 40 },
                    { id = 9012, want = 20 }, { id = 9014, want = 10 }, { id = 9011, want = 5 } } },
                { name = "Bombs for raid night", id = 2, items = { { id = 9006, want = 20 } } },
            }
        end)
        local Window, Lists = ns.AuctionWindow, ns.AuctionLists
        Window:SelectTab("lists")
        env.RunTimers(0.2)
        local row = Lists.picker.rows[2]
        row:GetScript("OnClick")(row, "LeftButton")
        env.RunTimers(0.2)
    end,
}

-- Names as you type in Add Item: on your own list.
scenes["ah-lists-suggest"] = {
    mockup = "11-glass-gold-ah-buy.png",
    crop = { 0, 60, 2930, 1270 },
    clear = { WINDOW },
    build = function(env)
        local ns, fake, tsfake = Load(env, function(ts, tsfake)
            tsfake.unit = { [9015] = 349, [9013] = 250, [9014] = 316 }
            tsfake.queueLines = {}
            tsfake.lists = {
                { name = "Blacksmithing to 125", id = 1, items = { { id = 9015, want = 60 }, { id = 9013, want = 40 },
                    { id = 9014, want = 10 } } },
            }
            tsfake.suggestNames = {
                { id = 9015, name = "Copper Bar" }, { id = 9013, name = "Copper Ore" },
                { id = 9001, name = "Copper Rod" }, { id = 9014, name = "Copper Tube" },
                { id = 9010, name = "Copper Mace" }, { id = 9007, name = "Copper Chain Pants" },
            }
        end)
        local Window, Lists = ns.AuctionWindow, ns.AuctionLists
        Window:SelectTab("lists")
        env.RunTimers(0.2)
        local row = Lists.picker.rows[2]
        row:GetScript("OnClick")(row, "LeftButton")
        env.RunTimers(0.2)
        local box = Lists.addBox
        box:SetFocus()
        box:GetScript("OnEditFocusGained")(box)
        box:SetText("copper 20")
        box:GetScript("OnTextChanged")(box, true)
        env.RunTimers(0.2)
        box:GetScript("OnArrowPressed")(box, "DOWN")
        box:GetScript("OnArrowPressed")(box, "DOWN")
        local hover = Lists.suggest.list.rows[4]
        hover:GetScript("OnEnter")(hover)
    end,
}

-- Tradeskills' Snipe on the Snipe tab, running, one buy waiting for a click.
scenes["ah-snipe"] = {
    mockup = "11-glass-gold-ah-buy.png",
    crop = { 0, 60, 2930, 1270 },
    clear = { WINDOW },
    build = function(env)
        local ns, fake, tsfake = Load(env, function(ts, tsfake)
            local snipe, view = ts.Snipe, ts.SnipeView
            snipe.running, snipe.spent = true, 12400
            tsfake.config.snipeCap, tsfake.config.snipeConfirmOver = 50000, 20000
            tsfake.pass = { 412, 1240 }
            snipe.finds = {
                { itemID = 9015, price = 210, worth = 349, qty = 20, kind = "priced" },
                { itemID = 9013, price = 150, worth = 250, qty = 20, kind = "priced", fromScan = true },
                { itemID = 9008, price = 9800, worth = 19700, qty = 1, kind = "priced" },
                { itemID = 9014, price = 205, worth = 316, qty = 5, left = 3, kind = "priced" },
                { itemID = 9012, price = 168, worth = 240, qty = 10, kind = "priced" },
                { itemID = 9017, price = 260, worth = 394, qty = 1, kind = "priced" },
            }
            snipe.pending = { find = snipe.finds[1], phase = "quoted", total = 4200, count = 20, auto = true }
            tsfake.holdShare = 0.6
            view.RowBuyState = function(find)
                if snipe.pending.find == find then return "Buy 20 for 42s", true end
                return "Buy", false
            end
            view.BuyState = function() return "Buy Copper Bar x20 for 42s", true end
            view.Summary = function() return "Spent: 1g 24s of 5g" end
            view.ProgressText = function() return "Checked 412 of 1240. A full pass takes about 3m." end
        end)
        local Window = ns.AuctionWindow
        Window:SelectTab("snipe")
        env.RunTimers(0.3)
    end,
}

-- Snipe stopped, watching My Lists, with List: shown.
scenes["ah-snipe-lists"] = {
    mockup = "11-glass-gold-ah-buy.png",
    crop = { 0, 60, 2930, 1270 },
    clear = { WINDOW },
    build = function(env)
        local ns = Load(env, function(ts, tsfake)
            local snipe, view = ts.Snipe, ts.SnipeView
            tsfake.config.snipeWatch, tsfake.config.snipeList = "lists", 2
            tsfake.lists = { { name = "Blacksmithing to 125", id = 1, items = {} },
                { name = "Bombs for raid night", id = 2, items = {} } }
            snipe.finds = {
                { itemID = 9006, price = 150, worth = 184, qty = 20, kind = "lists" },
                { itemID = 9004, price = 52, worth = 60, qty = 20, kind = "lists" },
            }
            view.Summary = function() return "Spent: 0c of 5g" end
            view.ProgressText = function() return nil end
        end)
        ns.AuctionWindow:SelectTab("snipe")
        env.RunTimers(0.3)
    end,
}

-- Tradeskills' favor goal on the Favors tab.
scenes["ah-favors"] = {
    mockup = "11-glass-gold-ah-buy.png",
    crop = { 0, 60, 2930, 1270 },
    clear = { WINDOW },
    build = function(env)
        local ns = Load(env, function(ts, tsfake)
            tsfake.favorPlan = { goal = 40, have = 12, gold = 32400 }
            tsfake.favorSteps = {
                { itemID = 9003, count = 1, price = 9000, done = true, crate = true },
                { itemID = 9015, count = 20, price = 7000, done = true },
                { itemID = 9003, count = 1, price = 9000, done = false, crate = true },
                { itemID = 9015, count = 20, price = 7000, done = false },
                { itemID = 9003, count = 1, price = 9000, done = false, crate = true },
                { itemID = 9015, count = 20, price = 7000, done = false },
            }
            tsfake.favorLeft = 4
        end)
        ns.AuctionWindow:SelectTab("favors")
        env.RunTimers(0.3)
    end,
}

-- Lists, Snipe and Favors with German or Russian words (Tradeskills' own,
-- tools/fake_ts_words.lua), long names, long lists, big money, nothing on
-- them, and a list being named or copied.
local TabWords = dofile(lfs_cwd .. "/tools/fake_ts_words.lua")
local LONG_NAMES = {
    [9015] = { deDE = "Zauberrolle: Waffe - Schwacher Wildtiertöter", ruRU = "Наголенники из грубой клепаной кожи" },
    [9008] = { deDE = "Pläne: Runenverzierte Kupferbrustplatte", ruRU = "Чертеж: рунная медная кираса" },
}

local function TabScene(tab, opts, build)
    return {
        mockup = "11-glass-gold-ah-buy.png",
        crop = { 0, 60, 2930, 1270 },
        clear = { WINDOW },
        build = function(env)
            env.money = opts.money or 1246018
            local ns, fake, tsfake = Load(env, function(ts, tsfake, fake)
                if opts.locale then ts.L = tsfake.Words(TabWords[opts.locale]) end
                for id, names in pairs(LONG_NAMES) do
                    if names[opts.locale or ""] then fake.info[id].name = names[opts.locale] end
                end
                build(ts, tsfake, ts.L)
            end, opts.locale)
            ns.AuctionWindow:SelectTab(tab)
            env.RunTimers(0.3)
            if opts.after then opts.after(env, ns, tsfake) end
        end,
    }
end

local function OwnList(count)
    return function(ts, tsfake)
        tsfake.unit, tsfake.have = {}, { [9013] = 1200 }
        local items = {}
        for i = 1, count do
            local id = 9001 + (i * 7) % 18
            tsfake.unit[id] = 349 + i * 61137
            items[i] = { id = id, want = i * 5 }
        end
        tsfake.unit[9014] = nil
        tsfake.queueLines = {}
        tsfake.lists = { { name = "Blacksmithing to 125", id = 1, items = items } }
        for i = 2, count do tsfake.lists[i] = { name = "Bombs for raid night " .. i, id = i, items = {} } end
    end
end

local function PickList(index, thenDo)
    return function(env, ns)
        local Lists = ns.AuctionLists
        local row = Lists.picker.rows[index]
        row:GetScript("OnClick")(row, "LeftButton")
        env.RunTimers(0.2)
        if thenDo then thenDo(Lists, env) end
        env.RunTimers(0.2)
    end
end

scenes["ah-lists-de"] = TabScene("lists", { locale = "deDE", money = 1234567890,
    after = PickList(2, function(Lists) Lists:Delete() end) }, OwnList(30))
scenes["ah-lists-ru"] = TabScene("lists", { locale = "ruRU", after = PickList(2) }, OwnList(6))
scenes["ah-lists-copy-ru"] = TabScene("lists", { locale = "ruRU",
    after = PickList(2, function(Lists) Lists:StartNaming("copy") end) }, OwnList(6))
scenes["ah-lists-new"] = TabScene("lists", {
    after = PickList(2, function(Lists) Lists:StartNaming("new") end) }, OwnList(6))
scenes["ah-lists-empty"] = TabScene("lists", { after = PickList(2) }, function(ts, tsfake)
    tsfake.queueLines, tsfake.lists = {}, { { name = "Blacksmithing to 125", id = 1, items = {} } }
end)
scenes["ah-lists-sets-ru"] = TabScene("lists", { locale = "ruRU", after = function(env, ns)
    PickList(2)(env, ns)
    _G.BlackthornesTS.ListSets.run = { key = 1, phase = "ready", sets = 1200, total = 123456789, rows = {
        { itemID = 9015, buy = 3600, cost = 12345600, quote = 12564, state = "got" },
        { itemID = 9013, buy = 2400, cost = 98765432, state = "quoted", quote = 6024 },
        { itemID = 9012, buy = 12, cost = 2880, state = "todo" },
        { itemID = 9014, buy = 9, cost = 2844, state = "todo", short = true },
    } }
    ns.AuctionLists:Draw()
end }, OwnList(6))

-- Snipe running on Below Vendor or My Lists, a long name waiting for its click.
local function SnipeRun(opts)
    return function(ts, tsfake, words)
        local snipe, view = ts.Snipe, ts.SnipeView
        snipe.running, snipe.spent = opts.running ~= false, 1234567
        tsfake.config.snipeCap, tsfake.config.snipeConfirmOver = 123456789, 20000
        tsfake.config.snipeWatch = opts.watch
        tsfake.pass = { 1012, 1240 }
        tsfake.lists = {}
        for i = 1, opts.lists or 0 do tsfake.lists[i] = { name = "Bombs for raid night " .. i, id = i, items = {} } end
        for i = 1, opts.finds or 0 do
            snipe.finds[i] = { itemID = 9001 + (i * 7) % 18, price = 98 * i * i * i * 77, worth = 197 * i * i * i * 77,
                qty = i % 3 == 0 and 1 or 20, left = i % 4 == 0 and 3 or nil, fromScan = i % 5 == 0,
                kind = opts.watch or "priced" }
        end
        if (opts.finds or 0) > 0 then
            snipe.finds[2].itemID = 9015
            snipe.pending = { find = snipe.finds[2], phase = "quoted", total = 4200, count = 20, auto = true }
            view.BuyState = function() return opts.top, true end
            tsfake.holdShare = 0.6
        end
        view.ProgressText = function()
            return snipe.running and words["Checked %d of %d. A full pass takes about %s."]:format(1012, 1240, "3m") or nil
        end
        view.EmptyText = function() return words["Nothing to snipe yet. Scan the auction house first."] end
    end
end

scenes["ah-snipe-de"] = TabScene("snipe", { locale = "deDE", money = 1234567890 }, SnipeRun({ watch = "vendor", finds = 14,
    top = "Zauberrolle: Waffe - Schwacher Wildtiertöter x20 für 1234g 56s 78c kaufen" }))
scenes["ah-snipe-lists-ru"] = TabScene("snipe", { locale = "ruRU" }, SnipeRun({ watch = "lists", lists = 12, finds = 3,
    top = "Купить Наголенники из грубой клепаной кожи x20 за 1234g 56s 78c" }))
scenes["ah-snipe-empty-ru"] = TabScene("snipe", { locale = "ruRU" }, SnipeRun({ running = false }))

local function FavorGoal(opts)
    return function(ts, tsfake)
        tsfake.favorPlan = { goal = 40, have = opts.done and 40 or 12, gold = 32412345, reached = opts.reached }
        tsfake.favorSteps = {}
        for i = 1, opts.steps do
            local crate = i % 2 == 1
            tsfake.favorSteps[i] = { itemID = crate and 9008 or 9015, count = crate and 1 or 20,
                price = i % 5 == 0 and 0 or 1234 * i * i * i, done = opts.done or i < 3, crate = crate }
        end
        tsfake.favorLeft = opts.done and 0 or opts.steps
    end
end

scenes["ah-favors-de"] = TabScene("favors", { locale = "deDE", money = 1234567890 }, FavorGoal({ steps = 26 }))
scenes["ah-favors-done-ru"] = TabScene("favors", { locale = "ruRU" }, FavorGoal({ steps = 6, done = true }))
scenes["ah-favors-empty"] = TabScene("favors", {}, FavorGoal({ steps = 0, reached = true }))

-- A Tradeskills scan running at 42%, over a Buy list long enough to scroll.
local function ScanScene(status, finished)
    return {
        mockup = "11-glass-gold-ah-buy.png",
        crop = { 0, 60, 2930, 1270 },
        clear = { WINDOW },
        build = function(env)
            local ns, fake = Load(env, function(ts)
                ts.Scanner = {
                    isScanning = status ~= nil,
                    GetScanStatus = function() return status end,
                    CanFullScan = function() return true end,
                }
                ts.UI = { TriggerScan = function() end }
                ts.Util = { Comma = function(n) return tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") end }
            end)
            local Buy, Search = ns.AuctionBuy, ns.AuctionSearch
            Buy.category = Search:Categories()[5].children[1]
            Buy.box:SetText("copper")
            Buy:Search()
            env.RunTimers(0.1)
            fake.browse = {}
            for n = 0, 1 do
                for i, item in ipairs(ITEMS) do
                    fake.browse[#fake.browse + 1] = { itemKey = C_AuctionHouse.MakeItemKey(9000 + i), totalQuantity = item[3] + n, minPrice = item[4] + n }
                end
            end
            env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
            env.RunTimers(0.1)
            ns.AuctionWindow:UpdateScan()
            if finished then ns.AuctionWindow:ScanFinished({ items = finished }) end
        end,
    }
end
scenes["ah-scan"] = ScanScene({ text = "Scanning page 4 (3 read)", fraction = 0.42 })
scenes["ah-scan-done"] = ScanScene(nil, 12408)

-- The price graph under Total (mockup bui-sell-price-graph): made-up prices
-- shaped like the mockup's, a player who scans in the evenings.
local GRAPH_NOW = os.time({ year = 2026, month = 12, day = 10, hour = 16, min = 22, sec = 0 })
local DAY = 86400

local function GraphAt(month, day, hour)
    return os.time({ year = 2026, month = month, day = day, hour = hour, min = 0, sec = 0 })
end

-- Hourly prices over a week, with how many were up each hour.
local function GraphWeek()
    local start = GRAPH_NOW - 7 * DAY
    local keys = { { start, 368 }, { GraphAt(12, 4, 21), 386 }, { GraphAt(12, 6, 20), 358 },
        { GraphAt(12, 7, 22), 333 }, { GraphAt(12, 8, 22), 302 }, { GraphAt(12, 9, 21), 318 },
        { GRAPH_NOW, 328 } }
    local function Base(t)
        for i = 1, #keys - 1 do
            local a, b = keys[i], keys[i + 1]
            if t >= a[1] and t <= b[1] then
                local f = (t - a[1]) / (b[1] - a[1])
                f = 0.5 - 0.5 * math.cos(math.pi * f)
                return a[2] + (b[2] - a[2]) * f
            end
        end
        return keys[#keys][2]
    end
    local seed = 7
    local function Rand()
        seed = (seed * 1103515245 + 12345) % 2147483648
        return seed / 2147483648
    end
    local points, listed, q = {}, {}, 760
    for back = 7, 0, -1 do
        local d = os.date("*t", GRAPH_NOW - back * DAY)
        local hours = { 17, 18, 19, 20, 21, 22, 23 }
        if d.wday == 1 or d.wday == 7 then hours = { 10, 11, 12, 13, 18, 19, 20, 21, 22, 23 } end
        if back == 0 then hours = { 9, 10, 11, 12, 13, 14, 15, 16 } end
        for _, h in ipairs(hours) do
            local t = os.time({ year = d.year, month = d.month, day = d.day, hour = h, min = 0, sec = 0 })
            if t > start and t <= GRAPH_NOW then
                local p = math.floor(Base(t) + (Rand() * 2 - 1) * 5 + 0.5)
                q = math.max(320, math.min(1180, q + math.floor(Rand() * 181) - 90))
                points[#points + 1] = { t = t, p = math.max(304, math.min(384, p)) }
                listed[#listed + 1] = { t = t, q = q }
            end
        end
    end
    points[1].p, points[#points].p = 368, 328
    return { kind = "hourly", tracked = true, seconds = 7 * DAY, now = GRAPH_NOW,
        points = points, listed = listed, prices = #points }
end

-- One price a day, for an item nobody crafts: `days` shown, the first
-- `have` of them missing (the first weeks after the update).
local function GraphDaily(days, first, last, have)
    have = have or days
    local points = {}
    for i = 0, have - 1 do
        local t = i == have - 1 and GRAPH_NOW or (GRAPH_NOW - (have - 1 - i) * DAY - 16 * 3600 + 7 * 3600)
        local f = i / math.max(1, have - 1)
        points[#points + 1] = { t = t, p = math.floor(first + (last - first) * f ^ 1.3 + 5 * math.sin(i * 1.7) + 0.5), market = true }
    end
    points[1].p, points[#points].p = first, last
    return { kind = "market", tracked = false, seconds = days * DAY, now = GRAPH_NOW,
        points = points, listed = {}, prices = #points }
end

-- Tradeskills' German words the graph borrows.
local TS_DE = { ["7 Day"] = "7 Tage", ["14 Day"] = "14 Tage", Mon = "Mo", Tue = "Di", Wed = "Mi",
    Thu = "Do", Fri = "Fr", Sat = "Sa", Sun = "So" }

-- Where a time sits across the plot, for the hover scene.
local function GraphX(graph, t)
    return graph.X(graph.geo, t)
end

local function GraphScene(opts)
    return {
        mockup = "12-glass-gold-ah-sell.png",
        crop = { 1050, 60, 1990, 1270 },
        clear = { WINDOW },
        build = function(env)
            local ns, fake, tsfake = Load(env, function(ts)
                if opts.german then
                    ts.L = setmetatable(TS_DE, { __index = function(_, key) return key end })
                end
            end, opts.german and "deDE" or nil)
            tsfake.priceWindow = function(_, seconds)
                local days = math.floor(seconds / DAY + 0.5)
                if opts.one then
                    return { seconds = seconds, now = GRAPH_NOW, points = { { t = GRAPH_NOW, p = 328 } }, listed = {}, prices = 1 }
                end
                if opts.daily then return GraphDaily(days, opts.daily[1], opts.daily[2], opts.daily[3]) end
                return GraphWeek()
            end
            for i, b in ipairs(BAGS) do
                fake.Bag(math.floor((i - 1) / 16), (i - 1) % 16 + 1, 9000 + b[1], b[2])
            end
            ns.DB().sellGraphDays = opts.days or 7
            local Window, Sell = ns.AuctionWindow, ns.AuctionSell
            Window:SelectTab("sell")
            ns.SellBags:Read()
            ns.AuctionSelling:Pick(ns.SellBags:ByItem(opts.gear and 9016 or 9015))
            env.RunTimers(2)
            ns.AuctionSelling:SetPrice(opts.price or 317, true)
            Sell:FillForm()
            env.Layout()
            if opts.hover then
                local graph = ns.SellGraph
                local plot = graph.plot
                local scale = plot:GetEffectiveScale() or 1
                env.cursorX = ((plot:GetLeft() or 0) + GraphX(graph, opts.hover)) * scale
                plot:GetScript("OnEnter")(plot)
            end
        end,
    }
end


scenes["ah-sell-graph"] = GraphScene({})
scenes["ah-sell-graph-hover"] = GraphScene({ hover = GraphAt(12, 7, 21) })
scenes["ah-sell-graph-14"] = GraphScene({ days = 14, daily = { 216, 259 }, price = 250 })
scenes["ah-sell-graph-30"] = GraphScene({ days = 30, daily = { 365, 323, 12 }, price = 317 })
scenes["ah-sell-graph-one"] = GraphScene({ one = true })
scenes["ah-sell-graph-gear"] = GraphScene({ gear = true })
scenes["ah-sell-graph-de"] = GraphScene({ german = true })


-- The new Sell tab (the new look, 2026-12-15) over the mockup's own
-- picture: bui-look-ideas 2-ah-sell-nobars and its states.
local LOOK_RAIL = {
    -- name, quality, count, note, note color
    { "Red Wolf Meat", 1, 20, "Used to level your Cooking", "muted" },
    { "Scorpok Pincer", 1, 6, "For A Boar's Vitality", "muted" },
    { "Basilisk Brain", 1, 4, "A Boar's Vitality needs 8 more", "muted" },
    { "Vulture Gizzard", 1, 12, "The Basilisk's Bite needs 10 more", "muted" },
    { "Abjurer's Boots of the Channeler", 2, 1, "An upgrade for Aldric, +12%", "muted" },
    { "Star Ruby", 2, 3, "Waiting", "warn" },
    { "Tender Wolf Meat", 1, 7, "Used to level your Cooking", "muted" },
    { "Moon Harvest Pumpkin", 1, 2, "Waiting", "warn" },
}
local LOOK_RAIL_DE = { "Rotes Wolfsfleisch", "Scorpokzange", "Basiliskenhirn", "Geiermagen",
    "Beschwörerstiefel des Kanalisierers", "Sternrubin", "Zartes Wolfsfleisch", "Mondernte-Kürbis" }
local LOOK_NOTES_DE = { "Brauchst du zum Leveln von Kochen", "Für Die Kraft des Ebers",
    "Die Kraft des Ebers braucht noch 8", "Der Biss des Basilisken braucht noch 10",
    "Eine Verbesserung für Aldric, +12%", "Wartet", "Brauchst du zum Leveln von Kochen", "Wartet" }
local LOOK_LISTED = { { 250, 2 }, { 393, 1 }, { 394, 188 }, { 395, 168 }, { 399, 18 }, { 400, 4 },
    { 409, 48 }, { 410, 4, true }, { 415, 13 }, { 425, 16 }, { 434, 7 }, { 435, 26 }, { 497, 1 },
    { 4875, 20 } }
local LOOK_NOW = os.time({ year = 2026, month = 12, day = 15, hour = 21, min = 0, sec = 0 })

-- A week of prices shaped like the mockup's line, ending at 3s 94c.
local function LookWeek()
    local shape = { 386, 388, 387, 391, 390, 392, 394, 393, 396, 395, 397, 388, 394, 396, 395, 398 }
    local points, listed = {}, {}
    for i, p in ipairs(shape) do
        local t = LOOK_NOW - 7 * DAY + (i - 1) * (7 * DAY / 15)
        points[#points + 1] = { t = t, p = p }
        listed[#listed + 1] = { t = t, q = 300 + i * 7 }
    end
    points[#points].p = 394
    return { kind = "hourly", tracked = true, seconds = 7 * DAY, now = LOOK_NOW,
        points = points, listed = listed, prices = #points }
end

local LOOK_DE = { ["Ready to Sell"] = "Bereit zum Verkauf", ["List"] = "Einstellen",
    ["List Next"] = "Nächste einstellen", ["Sell All Waiting"] = "Alle wartenden verkaufen",
    ["Hide Losses:"] = "Verluste ausblenden:", ["Overcutting:"] = "Überbieten:",
    ["Crafted Only:"] = "Nur Hergestelltes:", ["Show Waiting:"] = "Wartende zeigen:",
    ["Waiting: %d"] = "Wartet: %d", ["Hidden (%d)"] = "Ausgeblendet (%d)", ["7 Day"] = "7 Tage",
    ["14 Day"] = "14 Tage", ["30 Day"] = "30 Tage", ["List Next (2 left)"] = "Nächste einstellen",
    ["Potential Sale Total:"] = "Möglicher Verkaufswert:", ["Lists"] = "Listen", ["Snipe"] = "Schnappen" }

-- `locale` draws another client's words (BUI's own; Tradeskills' stay English).
-- `guard` draws Ready to Sell's checks over Post (the bait guard,
-- 2026-12-21): "far" (far under its usual price), "confirm" (Post asked),
-- "vendor" (a vendor pays more) or "own" (the player's own price, far
-- under); `words` are Tradeskills' words in that client.
local function LookScene(state, german, locale, guard, words)
    -- "deposit": gear nobody else sells, with a deposit in gold.
    local deposit = state == "deposit"
    if deposit then state = "nobody" end
    return {
        mockup = state == "list" and not german and not locale and "2-ah-sell-nobars.png"
            or ("states/s-ah-sell-" .. ((german or locale) and "de" or state) .. ".png"),
        crop = { 0, 50, 2890, 1240 },
        clear = { { 2, 60, 2879, 1231 } },
        stack = true,
        build = function(env)
            env.money = 1195892
            local ns, fake, tsfake = Load(env, function(ts)
                if words then
                    ts.L = setmetatable(words, { __index = function(_, key) return key end })
                end
                if german then
                    if not words then ts.L = setmetatable(LOOK_DE, { __index = function(_, key) return key end }) end
                    -- The game's own words in a German client.
                    _G.AUCTION_DURATION_ONE, _G.AUCTION_DURATION_TWO, _G.AUCTION_DURATION_THREE =
                        "2 Stunden", "8 Stunden", "24 Stunden"
                end
            end, german and "deDE" or locale)
            local lines, waiting = {}, {}
            if state ~= "empty" then
                for i, r in ipairs(LOOK_RAIL) do
                    local id = 9100 + i
                    fake.info[id] = { name = german and LOOK_RAIL_DE[i] or r[1], quality = r[2],
                        icon = "Interface\\Icons\\INV_Misc_Bag_10", commodity = i ~= 5, vendor = 5 }
                    fake.Bag(math.floor((i - 1) / 16), (i - 1) % 16 + 1, id, r[3])
                    local line = { itemID = id, label = german and LOOK_RAIL_DE[i] or r[1], count = r[3],
                        maxQuantity = r[3], postQuantity = 1, unitPrice = 392, postTotal = 392 }
                    tsfake.notes[id] = { german and LOOK_NOTES_DE[i] or r[4], r[5], true }
                    lines[#lines + 1] = line
                    if r[4] == "Waiting" then waiting[#waiting + 1] = line end
                end
            end
            if german then tsfake.labels = setmetatable({}, { __index = function() return "Einstellen" end }) end
            tsfake.ignored = {}
            for i = 1, 118 do tsfake.ignored[i] = 20000 + i end
            _G.BlackthornesTS.Posting.GetIgnored = function() return tsfake.ignored end
            _G.BlackthornesTS.PostPanel.listAllLabel = german and "Nächste einstellen" or "List Next"
            tsfake.config.overcutting = true
            tsfake.config.postShowWaiting = true
            _G.BlackthornesTS.UI.OpenFullHere = function() end
            _G.BlackthornesTS.SaleTotal = { listed = 0, listings = 0,
                Left = function() return 431009, 6 end }
            -- Gear nobody else sells has no price history, as in the mockup.
            tsfake.priceWindow = function(itemID)
                if state == "nobody" and itemID == 9105 then return nil end
                return LookWeek()
            end
            if state == "empty" then fake.emptyText = nil end
            tsfake.SetLines(lines, state == "empty" and {} or waiting)
            local Window = ns.AuctionWindow
            Window:UpdateScan()
            Window:SelectTab("sell")
            Window.frame:ClearAllPoints()
            Window.frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", ns.Theme.S(2), -ns.Theme.S(60))
            env.RunTimers(0.2)
            if state ~= "empty" then
                local pick = state == "nobody" and 5 or 1
                ns.AuctionReady:Pick(lines[pick])
                env.RunTimers(2)
                local id = 9100 + pick
                if state == "nobody" then
                    ns.AuctionSelling:SetPrice(12500, true)
                    fake.items = fake.items or {}
                else
                    local rows = {}
                    for _, l in ipairs(LOOK_LISTED) do
                        rows[#rows + 1] = { unitPrice = l[1], quantity = l[2], containsOwnerItem = l[3] or nil,
                            numOwnerItems = l[3] and l[2] or nil }
                    end
                    fake.commodities[id] = rows
                    env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", id)
                    ns.AuctionSelling:SetPrice(state == "lowest" and 249 or 392, true)
                    ns.AuctionSelling:SetQuantity(1)
                end
                if state == "nobody" then
                    env.Fire("ITEM_SEARCH_RESULTS_UPDATED")
                    ns.AuctionSelling:OnListings({})
                    ns.AuctionSelling:SetPrice(12500, true)
                end
                if deposit then ns.AuctionSelling.Deposit = function() return 123456 end end
                if guard then
                    tsfake.farBelow[id], tsfake.market[id] = 1000, 5000
                    if guard == "vendor" then tsfake.vendor[id] = 300 end
                    ns.AuctionSelling:SetPrice(249, true, guard == "own")
                end
                ns.AuctionSell:FillForm()
                env.RunTimers(0.2)
                if guard == "confirm" then
                    local post = ns.AuctionSell.postButton
                    post:GetScript("OnClick")(post, "LeftButton")
                end
                local box = ns.AuctionSell.price.boxes[3]
                box:GetScript("OnEditFocusGained")(box)
            end
            env.Layout()
            if state == "list" then
                local row = ns.AuctionReady.list.rows[4]
                row._mouseOver = true
                row:GetScript("OnEnter")(row)
                local tip = rawget(_G, "GameTooltip")
                if tip then tip:Hide() end
            end
            env.RunTimers(0.1)
        end,
    }
end

scenes["ah-sell-look"] = LookScene("list")
scenes["ah-sell-look-lowest"] = LookScene("lowest")
scenes["ah-sell-look-nobody"] = LookScene("nobody")
scenes["ah-sell-look-empty"] = LookScene("empty")
scenes["ah-sell-look-de"] = LookScene("list", true)
-- German with gear picked: Starting Bid in the strip with the long words.
scenes["ah-sell-look-nobody-de"] = LookScene("nobody", true)
-- The same with a deposit in gold, silver and copper.
scenes["ah-sell-look-deposit-de"] = LookScene("deposit", true)
-- The longest words of the other languages.
scenes["ah-sell-look-ru"] = LookScene("lowest", false, "ruRU")
scenes["ah-sell-look-empty-ru"] = LookScene("empty", false, "ruRU")
scenes["ah-sell-look-fr"] = LookScene("list", false, "frFR")
scenes["ah-sell-look-zh"] = LookScene("list", false, "zhCN")
-- Ready to Sell's checks over Post, and the longest of Tradeskills' words.
scenes["ah-sell-guard-far"] = LookScene("lowest", false, nil, "far")
scenes["ah-sell-guard-confirm"] = LookScene("lowest", false, nil, "confirm")
scenes["ah-sell-guard-vendor"] = LookScene("lowest", false, nil, "vendor")
scenes["ah-sell-guard-own"] = LookScene("lowest", false, nil, "own")
local GUARD_DE = { ["Far under its usual price"] = "Weit unter dem üblichen Preis",
    ["Your own price, %d%% under market value."] = "Dein eigener Preis, %d%% unter dem Marktwert.",
    ["A vendor pays more: %s each."] = "Ein Händler zahlt mehr: %s pro Stück." }
for key, words in pairs(LOOK_DE) do GUARD_DE[key] = GUARD_DE[key] or words end
scenes["ah-sell-guard-confirm-de"] = LookScene("lowest", true, nil, "confirm", GUARD_DE)
scenes["ah-sell-guard-own-es"] = LookScene("lowest", false, "esES", "own",
    { ["Your own price, %d%% under market value."] = "Tu propio precio, %d%% por debajo del valor de mercado." })
scenes["ah-sell-guard-vendor-ru"] = LookScene("lowest", false, "ruRU", "vendor",
    { ["A vendor pays more: %s each."] = "Торговец платит больше: %s за штуку." })

-- The new Buy tab (the new look, 2026-12-15) over the mockup's own
-- picture: bui-look-ideas 3-ah-buy-nobars and its states.
local BUY_LOOK = {
    -- name, quality, available, price, percent of value
    { "Moon Harvest Pumpkin", 1, 41, 113, 88 }, { "Vulture Gizzard", 1, 112, 185, 93 },
    { "Snickerfang Jowl", 1, 64, 240, 97 }, { "Red Wolf Meat", 1, 516, 250, 64 },
    { "Scorpok Pincer", 1, 36, 275, 102 }, { "Basilisk Brain", 1, 58, 320, 84 },
    { "Tender Wolf Meat", 1, 205, 410, 108 }, { "Star Ruby", 2, 9, 11200, 79 },
}
local RUBY_TIERS = { { 11200, 3 }, { 11450, 2 }, { 12000, 4 } }
local GEAR = { "Abjurer's Boots of the Channeler", 2, 6, 48000, 92 }
local GEAR_AUCTIONS = {
    { auctionID = 31, quantity = 1, minBid = 39000, buyoutAmount = 48000, timeLeft = 3 },
    { auctionID = 32, quantity = 1, minBid = 41000, bidAmount = 40000, buyoutAmount = 52500, timeLeft = 2,
        bidder = "Player-1-0001" },
    { auctionID = 33, quantity = 1, minBid = 45000, buyoutAmount = 55000, timeLeft = 2 },
    { auctionID = 34, quantity = 1, minBid = 50000, buyoutAmount = 61000, timeLeft = 1, containsOwnerItem = true },
    { auctionID = 35, quantity = 1, minBid = 30000, timeLeft = 0 },
    { auctionID = 36, quantity = 1, minBid = 58000, buyoutAmount = 74900, timeLeft = 3 },
}
local BUY_DE = { ["Potential Sale Total:"] = "Möglicher Verkaufswert:", ["Lists"] = "Listen", ["Snipe"] = "Schnappen" }

-- `opts.name`: the gear's name; `opts.total`: a Total to draw in copper;
-- the price line: `opts.days` the view, `opts.daily` { first, last } one
-- price a day (else the hourly week), `opts.one` one price so far,
-- `opts.noscans` nothing yet, `opts.hover` a time to hover, `opts.noreader`
-- a Tradeskills without the line's reader; `opts.money` the player's gold,
-- `opts.favorite` the item picked is a favorite.
local function BuyLookScene(state, german, locale, opts)
    opts = opts or {}
    local mockup = state == "list" and "3-ah-buy-nobars.png" or ("states/s-ah-buy-" .. state .. ".png")
    if state == "gear" or german or locale then mockup = "3-ah-buy-nobars.png" end
    return {
        mockup = mockup,
        crop = { 0, 50, 2890, 1240 },
        clear = { { 2, 60, 2879, 1231 } },
        stack = true,
        build = function(env)
            env.money = opts.money or 1195892
            local ns, fake, tsfake = Load(env, function(ts)
                if opts.noreader then ts.PriceGraph = nil end
                if german then
                    local words = {}
                    for key, word in pairs(BUY_DE) do words[key] = word end
                    for key, word in pairs(TS_DE) do words[key] = word end
                    ts.L = setmetatable(words, { __index = function(_, key) return key end })
                end
            end, german and "deDE" or locale)
            tsfake.priceWindow = function(_, seconds)
                local days = math.floor(seconds / DAY + 0.5)
                if opts.noscans then
                    return { seconds = seconds, now = GRAPH_NOW, points = {}, listed = {}, prices = 0 }
                end
                if opts.one then
                    return { seconds = seconds, now = GRAPH_NOW, points = { { t = GRAPH_NOW, p = 328 } }, listed = {}, prices = 1 }
                end
                if opts.daily then return GraphDaily(days, opts.daily[1], opts.daily[2]) end
                return GraphWeek()
            end
            ns.DB().sellGraphDays = opts.days or 7
            _G.BlackthornesTS.UI.OpenFullHere = function() end
            _G.BlackthornesTS.SaleTotal = { listed = 0, listings = 0, Left = function() return 431009, 6 end }
            for i, item in ipairs(BUY_LOOK) do
                local id = 9200 + i
                fake.info[id] = { name = item[1], quality = item[2], icon = "Interface\\Icons\\INV_Misc_Bag_10",
                    commodity = true, vendor = 5 }
            end
            fake.info[9209] = { name = opts.name or GEAR[1], quality = GEAR[2], icon = "Interface\\Icons\\INV_Misc_Bag_10",
                commodity = false, vendor = 5 }
            _G.BlackthornesTS_API.GetPrice = function(id)
                local item = id == 9209 and GEAR or BUY_LOOK[id - 9200]
                if item then return math.floor(item[4] * 100 / item[5] + 0.5) end
            end
            local Window, Buy, Search = ns.AuctionWindow, ns.AuctionBuy, ns.AuctionSearch
            Window:UpdateScan()
            Window:SelectTab("buy")
            Window.frame:ClearAllPoints()
            Window.frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", ns.Theme.S(2), -ns.Theme.S(60))
            Buy.category = Search:Categories()[5]
            Buy.box:SetText(({ searching = "wolf meat", empty = "mithril spurs" })[state] or "")
            Buy:Search()
            env.RunTimers(0.1)
            if state ~= "searching" then
                fake.browse = {}
                if state ~= "empty" then
                    for i, item in ipairs(BUY_LOOK) do
                        fake.browse[i] = { itemKey = C_AuctionHouse.MakeItemKey(9200 + i),
                            totalQuantity = item[3], minPrice = item[4] }
                    end
                    if state == "gear" then
                        fake.browse[#fake.browse + 1] = { itemKey = C_AuctionHouse.MakeItemKey(9209),
                            totalQuantity = GEAR[3], minPrice = GEAR[4] }
                    end
                end
                env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
                env.RunTimers(0.1)
            else
                Buy.box:GetScript("OnEditFocusGained")(Buy.box)
            end
            if state == "gear" then
                for _, row in ipairs(Buy.results.rows) do
                    if row.data and row.data.itemID == 9209 then Buy:Pick(row.data) end
                end
                env.RunTimers(2)
                fake.items[9209] = GEAR_AUCTIONS
                env.Fire("ITEM_SEARCH_RESULTS_UPDATED", C_AuctionHouse.MakeItemKey(9209))
                env.RunTimers(0.1)
                ns.AuctionBuying:Pick(31)
                ns.AuctionBuyPane:FillBid()
            end
            if state == "list" or state == "ruby" then
                local want = state == "ruby" and "Star Ruby" or "Red Wolf Meat"
                for _, row in ipairs(Buy.results.rows) do
                    if row.data and row.data.name == want then Buy:Pick(row.data) end
                end
                env.RunTimers(2)
                local id = state == "ruby" and 9208 or 9204
                local rows = {}
                for _, l in ipairs(state == "ruby" and RUBY_TIERS or LOOK_LISTED) do
                    rows[#rows + 1] = { unitPrice = l[1], quantity = l[2], containsOwnerItem = l[3] or nil,
                        numOwnerItems = l[3] and l[2] or nil, auctionID = #rows + 1 }
                end
                fake.commodities[id] = rows
                env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", id)
                env.RunTimers(0.1)
                local Pane = ns.AuctionBuyPane
                Pane:SetQuantity(state == "ruby" and 1 or 20)
                Pane.quantityBox:GetScript("OnEditFocusGained")(Pane.quantityBox)
                if opts.total then
                    ns.AuctionBuying.Total = function() return opts.total, true end
                    Pane:DrawCommodity()
                end
            end
            if opts.favorite then Search:ToggleFavorite(ns.AuctionBuying.item.itemKey) end
            env.Layout()
            env.RunTimers(0.1)
            if opts.hover then
                local graph = ns.AuctionBuyPane.graph
                local plot = graph.plot
                env.cursorX = ((plot:GetLeft() or 0) + GraphX(graph, opts.hover)) * (plot:GetEffectiveScale() or 1)
                plot:GetScript("OnEnter")(plot)
            end
            return ns, fake, tsfake
        end,
    }
end

-- Auctions and Bids in the same look (2026-12-22, bui-deep-review
-- 3-auctions and 4-bids), after a visit to Buy with gear picked there.
-- `opts`: german, locale, many (a long list), empty, confirm, plain (no
-- Tradeskills), money.
local OWN_ITEMS = { [9301] = { "Star Ruby", 2, false }, [9302] = { "Scorpok Pincer", 1, true },
    [9303] = { "Red Wolf Meat", 1, true }, [9304] = { "Abjurer's Boots of the Channeler", 2, false },
    [9305] = { "Tender Wolf Meat", 1, false } }
local OWN_DE = { ["Cancel Next"] = "Nächste abbrechen", ["Check Places"] = "Plätze prüfen", ["Cheapest"] = "Am günstigsten",
    ["Unknown"] = "Unbekannt", ["Log in to cancel"] = "Zum Abbrechen einloggen", ["%s under"] = "%s drunter",
    ["Scanned %s"] = "Gescannt %s" }
local function OwnLook(kind, opts)
    opts = opts or {}
    local base = BuyLookScene("gear", opts.german, opts.locale, { days = 7, daily = { 46000, 52100 }, money = opts.money or 1246018 })
    return {
        mockup = base.mockup, crop = base.crop, clear = base.clear, stack = true,
        build = function(env)
            local ns, fake = base.build(env)
            local ts = _G.BlackthornesTS
            _G.UnitGUID = function(unit) return unit == "player" and "Player-1-0001" or nil end
            for id, item in pairs(OWN_ITEMS) do
                fake.info[id] = { name = item[1], quality = item[2], icon = "Interface\\Icons\\INV_Misc_Bag_10",
                    commodity = item[3], vendor = 5 }
            end
            local function Words(key) return opts.german and OWN_DE[key] or key end
            for key, words in pairs(opts.german and OWN_DE or {}) do ts.L[key] = words end
            local Key = C_AuctionHouse.MakeItemKey
            local judged = {
                { auctionID = 2, mine = true, itemID = 9302, quantity = 40, unit = 280, state = "undercut", rival = 270, gap = 10, left = 25300 },
                { auctionID = 3, mine = true, itemID = 9303, quantity = 20, unit = 348, state = "cheapest", left = 72100, ahead = opts.places and 0 or nil },
                { auctionID = 4, mine = true, itemID = 9304, quantity = 1, unit = 37000, state = "unknown", left = 3700 },
                { alt = true, who = "Brannoc", itemID = 9301, quantity = 1, unit = 19500, state = "unknown", left = 40000 },
            }
            if opts.empty then
                fake.owned, fake.bids, judged = {}, {}, {}
            else
                fake.owned = {
                    { auctionID = 1, itemKey = Key(9301), status = 1, quantity = 1, timeLeft = 3, buyoutAmount = 21000 },
                    { auctionID = 2, itemKey = Key(9302), status = 0, quantity = 40, timeLeft = 2, buyoutAmount = 280 },
                    { auctionID = 3, itemKey = Key(9303), status = 0, quantity = 20, timeLeft = 3, buyoutAmount = 348 },
                    { auctionID = 4, itemKey = Key(9304), status = 0, quantity = 1, timeLeft = 1, bidAmount = 31000, buyoutAmount = 37000 },
                }
                fake.bids = {
                    { auctionID = 32, itemKey = Key(9209), minBid = 41000, bidAmount = 40000, buyoutAmount = 52500, timeLeft = 2, bidder = "Player-1-0002" },
                    { auctionID = 12, itemKey = Key(9301), minBid = 9800, bidAmount = 9500, buyoutAmount = 11200, timeLeft = 3, bidder = "Player-1-0001" },
                    { auctionID = 13, itemKey = Key(9305), quantity = 5, minBid = 1900, bidAmount = 1800, timeLeft = 1, bidder = "Player-1-0001" },
                }
                for i = 1, opts.many and 5 or 0 do
                    for _, t in ipairs({ unpack(judged, 1, 4) }) do
                        local copy = {}
                        for k, v in pairs(t) do copy[k] = v end
                        if copy.auctionID then
                            local own = {}
                            for k, v in pairs(fake.owned[copy.auctionID]) do own[k] = v end
                            copy.auctionID = copy.auctionID + 100 * i
                            own.auctionID = copy.auctionID
                            copy.state = copy.state == "undercut" and "cheapest" or copy.state
                            fake.owned[#fake.owned + 1] = own
                        end
                        judged[#judged + 1] = copy
                    end
                end
            end
            ts.MyAuctions.Rows = function() return judged end
            ts.MyAuctions.CanCheckPlaces = function() return not opts.empty end
            ts.Prices.GetAge = function() return 7300 end
            ts.Recipes.GetCharacterName = function(_, who) return who end
            local badge = ts.AuctionsView.BadgeText
            ts.AuctionsView.BadgeText = function(row)
                local text, color = badge(row)
                return text and Words(text), color
            end
            ts.SaleTotal, ts.UI.OpenFullHere = nil, nil
            if opts.plain then ts.MyAuctions = nil end
            local Window, OwnUI = ns.AuctionWindow, ns.AuctionOwnTabs
            Window:UpdateScan()
            if Window.UpdateWorth then Window:UpdateWorth() end
            Window:SelectTab(kind)
            for _ = 1, 4 do env.RunTimers(0.5) end
            env.Fire(kind == "bids" and "BIDS_UPDATED" or "OWNED_AUCTIONS_UPDATED")
            env.RunTimers(0.1)
            local tab = OwnUI.tabs[kind]
            if not opts.empty and (kind == "bids" or opts.plain) then
                local row = tab.list.rows[kind == "bids" and 1 or 2]
                row:GetScript("OnClick")(row, "LeftButton")
            end
            for _ = 1, 4 do env.RunTimers(0.5) end
            fake.commodities[9302] = {
                { unitPrice = 270, quantity = 60 }, { unitPrice = 280, quantity = 40, numOwnerItems = 40, containsOwnerItem = true },
                { unitPrice = 285, quantity = 20 }, { unitPrice = 300, quantity = 112 }, { unitPrice = 310, quantity = 44 },
                { unitPrice = 325, quantity = 200 }, { unitPrice = 340, quantity = 18 }, { unitPrice = 350, quantity = 76 },
                { unitPrice = 399, quantity = 5 }, { unitPrice = 450, quantity = 31 },
            }
            env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 9302)
            -- Outbid on the one bid on, as the list says.
            for _, row in ipairs(fake.items[9209]) do
                if row.auctionID == 32 then row.bidder = "Player-1-0002" end
            end
            env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(9209))
            if opts.confirm then tab.cancel:GetScript("OnClick")(tab.cancel, "LeftButton") end
            env.Layout()
            env.RunTimers(0.6)
        end,
    }
end
scenes["ah-auctions"] = OwnLook("auctions")
scenes["ah-auctions-places"] = OwnLook("auctions", { places = true })
scenes["ah-auctions-empty"] = OwnLook("auctions", { empty = true })
scenes["ah-auctions-many-de"] = OwnLook("auctions", { german = true, many = true, confirm = true })
scenes["ah-auctions-plain-ru"] = OwnLook("auctions", { locale = "ruRU", plain = true })
scenes["ah-bids"] = OwnLook("bids")
scenes["ah-bids-de"] = OwnLook("bids", { german = true, money = 30000 })
scenes["ah-bids-empty"] = OwnLook("bids", { empty = true })

scenes["ah-buy-look"] = BuyLookScene("list")
-- The price line on Buy (2026-12-17): 30 Day, a hover, one price, no scans.
scenes["ah-buy-look-line-30"] = BuyLookScene("list", false, nil, { days = 30, daily = { 392, 250 } })
scenes["ah-buy-look-line-hover"] = BuyLookScene("list", false, nil, { hover = GraphAt(12, 7, 21) })
scenes["ah-buy-look-line-one"] = BuyLookScene("list", false, nil, { one = true })
scenes["ah-buy-look-line-noscans"] = BuyLookScene("list", false, nil, { noscans = true })
scenes["ah-buy-look-line-none"] = BuyLookScene("list", false, nil, { noreader = true })
scenes["ah-buy-look-line-de"] = BuyLookScene("list", true, nil, { days = 14, daily = { 216, 259 } })
scenes["ah-buy-look-ruby"] = BuyLookScene("ruby")
scenes["ah-buy-look-searching"] = BuyLookScene("searching")
scenes["ah-buy-look-empty"] = BuyLookScene("empty")
-- Gear (one auction a row: Buyout, Bid, Time Left) and German.
scenes["ah-buy-look-gear"] = BuyLookScene("gear")
scenes["ah-buy-look-de"] = BuyLookScene("list", true)
scenes["ah-buy-look-gear-de"] = BuyLookScene("gear", true)
-- The longest words of the other languages.
scenes["ah-buy-look-ru"] = BuyLookScene("ruby", false, "ruRU")
scenes["ah-buy-look-list-ru"] = BuyLookScene("list", false, "ruRU")
scenes["ah-buy-look-gear-ru"] = BuyLookScene("gear", false, "ruRU")
scenes["ah-buy-look-fr"] = BuyLookScene("ruby", false, "frFR")
scenes["ah-buy-look-gear-es"] = BuyLookScene("gear", false, "esES")
scenes["ah-buy-look-zh"] = BuyLookScene("ruby", false, "zhCN")
-- A long gear name beside Value, and a Total in the thousands of gold.
scenes["ah-buy-look-longname-ru"] = BuyLookScene("gear", false, "ruRU",
    { name = "Сапоги заклинателя Каналов из древних Пещер Приливов" })
scenes["ah-buy-look-bigtotal-de"] = BuyLookScene("list", true, nil, { total = 123456789, money = 987654321 })
-- More than you have: Total (gear's Buyout and Bid) red, the buttons grey;
-- and a favorite's gold star by the name.
scenes["ah-buy-look-cantpay"] = BuyLookScene("list", false, nil, { money = 1100, favorite = true })
scenes["ah-buy-look-gear-cantpay"] = BuyLookScene("gear", false, nil, { money = 1100, favorite = true })

-- Buy's Upgrades Only (2026-12-17): an Armor search with the Filter menu
-- open. `state`: "today" (no Equipment, the menu as it was), "off", "on",
-- "closed" (on, the menu shut); with the menu shut, "none" (on, nothing an
-- upgrade) and "asking" (on, the answers still coming).
local ARMOR = {
    -- name, quality, available, price, an upgrade
    { "Moccasins of the White Hare", 3, 4, 4720, true }, { "Phoenix Bindings", 3, 26, 11890 },
    { "The Queen's Jewel", 3, 8, 20000 }, { "Harbinger Boots", 3, 6, 39900 },
    { "Thunderbrow Ring", 3, 12, 55000, true }, { "Troll's Bane Leggings", 3, 4, 82000, true },
    { "Plains Ring", 3, 8, 89000 }, { "Petrolspill Leggings", 3, 9, 140000 },
    { "Mantle of Thieves", 3, 4, 149990 },
}
local function UpgradesScene(state, locale)
    return {
        mockup = "3-ah-buy-nobars.png",
        crop = { 0, 50, 2890, 1240 },
        clear = { { 2, 60, 2879, 1231 } },
        stack = true,
        build = function(env)
            env.money = 1195892
            local ns, fake = Load(env, function()
                if state ~= "today" then
                    _G.BlackthornesEquipment = { Compare = { IsUpgrade = function(_, id)
                        if state == "none" then return false end
                        local item = ARMOR[(tonumber(id) or 0) - 9300]
                        return item ~= nil and item[5] == true
                    end } }
                end
            end, locale)
            _G.BlackthornesTS.SaleTotal = { listed = 0, listings = 0, Left = function() return 431009, 6 end }
            for i, item in ipairs(ARMOR) do
                fake.info[9300 + i] = { name = item[1], quality = item[2], icon = "Interface\\Icons\\INV_Misc_Bag_10",
                    commodity = false, vendor = 5 }
            end
            local Window, Buy, Search = ns.AuctionWindow, ns.AuctionBuy, ns.AuctionSearch
            Window:UpdateScan()
            Window:SelectTab("buy")
            Window.frame:ClearAllPoints()
            Window.frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", ns.Theme.S(2), -ns.Theme.S(60))
            Buy.category = Search:Categories()[2]
            if state ~= "today" and state ~= "off" then Buy:SetUpgradesOnly(true) end
            Buy:Search()
            env.RunTimers(0.1)
            fake.browse = {}
            for i, item in ipairs(ARMOR) do
                fake.browse[i] = { itemKey = C_AuctionHouse.MakeItemKey(9300 + i), totalQuantity = item[3], minPrice = item[4] }
            end
            env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
            if state ~= "asking" then env.RunTimers(0.1) end
            if state ~= "closed" and state ~= "none" and state ~= "asking" then Buy:ToggleMenu() end
            env.Layout()
        end,
    }
end
scenes["ah-buy-upgrades-today"] = UpgradesScene("today")
scenes["ah-buy-upgrades-off"] = UpgradesScene("off")
scenes["ah-buy-upgrades-on"] = UpgradesScene("on")
scenes["ah-buy-upgrades-closed"] = UpgradesScene("closed")
scenes["ah-buy-upgrades-none"] = UpgradesScene("none")
scenes["ah-buy-upgrades-asking"] = UpgradesScene("asking")
scenes["ah-buy-upgrades-de"] = UpgradesScene("on", "deDE")
scenes["ah-buy-upgrades-ru"] = UpgradesScene("on", "ruRU")
scenes["ah-buy-upgrades-fr"] = UpgradesScene("on", "frFR")
scenes["ah-buy-upgrades-zh"] = UpgradesScene("on", "zhCN")
scenes["ah-buy-upgrades-es"] = UpgradesScene("on", "esES")

return scenes
