-- A fake auction house for the tests: C_AuctionHouse as the retail client
-- has it (the calls this addon makes), the game's AuctionHouseFrame, its
-- categories and filter names, bags with items, and the cursor.
--
--   local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
--   local ns = env.Load(nil, { before = function() fake.Install(env) end })
--   fake.Open()                 -- the player talks to the auctioneer
--   fake.calls                  -- every call made, { name, args... }
--   fake.Called("SendBrowseQuery") -> the last call's args, or nil
--
-- State to set in a test: fake.browse (BrowseResultInfo list),
-- fake.commodities[itemID] (CommoditySearchResultInfo list),
-- fake.items[itemID] (ItemSearchResultInfo list), fake.owned, fake.bids,
-- fake.bags[bag][slot] = { itemID, count, link, quality, icon, commodity },
-- fake.info[itemID] = { name, quality, icon, commodity, vendor }.

local fake = {}

local function Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = Copy(v) end
    return out
end

function fake.Install(env)
    fake.env = env
    fake.calls = {}
    fake.browse = {}
    fake.browseFull = true
    fake.commodities = {}
    fake.items = {}
    fake.owned = {}
    fake.bids = {}
    fake.favorites = {}
    fake.bags = { [0] = {}, [1] = {}, [2] = {}, [3] = {}, [4] = {} }
    fake.info = {
        [2840] = { name = "Copper Bar", quality = 1, icon = 133217, commodity = true, vendor = 10 },
        [2770] = { name = "Copper Ore", quality = 1, icon = 134566, commodity = true, vendor = 5 },
        [2852] = { name = "Copper Chain Pants", quality = 2, icon = 134583, commodity = false, vendor = 60 },
        [2589] = { name = "Linen Cloth", quality = 1, icon = 132889, commodity = true, vendor = 13 },
    }
    fake.postNeedsConfirm = false
    fake.depositEach = 3
    fake.cancelCost = 45

    local function Note(name, ...)
        fake.calls[#fake.calls + 1] = { name = name, args = { ... } }
    end

    _G.Enum = _G.Enum or {}
    Enum.AuctionHouseSortOrder = { Price = 0, Name = 1, Level = 2, Bid = 3, Buyout = 4, TimeRemaining = 5 }
    Enum.AuctionHouseFilter = { None = 0, UncollectedOnly = 1, UsableOnly = 2, CurrentExpansionOnly = 3,
        UpgradesOnly = 4, ExactMatch = 5, PoorQuality = 6, CommonQuality = 7, UncommonQuality = 8,
        RareQuality = 9, EpicQuality = 10, LegendaryQuality = 11, ArtifactQuality = 12 }
    Enum.AuctionHouseFilterCategory = { Uncategorized = 0, Equipment = 1, Rarity = 2 }
    Enum.ItemCommodityStatus = { Unknown = 0, Item = 1, Commodity = 2 }
    Enum.AuctionHouseTimeLeftBand = { Short = 0, Medium = 1, Long = 2, VeryLong = 3 }
    Enum.AuctionStatus = { Active = 0, Sold = 1 }
    Enum.PlayerInteractionType = { Auctioneer = 21 }
    local F = Enum.AuctionHouseFilter

    _G.AUCTION_HOUSE_FILTER_STRINGS = {
        [F.UncollectedOnly] = "Uncollected Only", [F.UsableOnly] = "Usable Only",
        [F.UpgradesOnly] = "Upgrades Only", [F.PoorQuality] = "Poor", [F.CommonQuality] = "Common",
        [F.UncommonQuality] = "Uncommon", [F.RareQuality] = "Rare", [F.EpicQuality] = "Epic",
        [F.LegendaryQuality] = "Legendary",
    }
    _G.AUCTION_HOUSE_DEFAULT_FILTERS = {
        [F.UncollectedOnly] = false, [F.UsableOnly] = false, [F.UpgradesOnly] = false,
        [F.PoorQuality] = true, [F.CommonQuality] = true, [F.UncommonQuality] = true,
        [F.RareQuality] = true, [F.EpicQuality] = true, [F.LegendaryQuality] = true,
    }
    _G.GetAHFilterCategoryName = function(category)
        return ({ [0] = "", [1] = "Equipment", [2] = "Rarity" })[category] or ""
    end
    _G.AUCTION_DURATION_ONE, _G.AUCTION_DURATION_TWO, _G.AUCTION_DURATION_THREE = "2 Hours", "8 Hours", "24 Hours"
    _G.AUCTION_TIME_LEFT1, _G.AUCTION_TIME_LEFT2 = "Short", "Medium"
    _G.AUCTION_TIME_LEFT3, _G.AUCTION_TIME_LEFT4 = "Long", "Very Long"
    _G.ITEM_QUALITY_COLORS = {
        [0] = { r = 0.62, g = 0.62, b = 0.62 }, [1] = { r = 1, g = 1, b = 1 },
        [2] = { r = 0.12, g = 1, b = 0 }, [3] = { r = 0, g = 0.44, b = 0.87 }, [4] = { r = 0.64, g = 0.21, b = 0.93 },
    }

    local function Category(name, filters, children, implicit)
        return { name = name, filters = filters, subCategories = children, implicitFilter = implicit }
    end
    _G.AuctionCategories = {
        Category("Weapons", { { classID = 2 } }, {
            Category("One-Handed", { { classID = 2, subClassID = 0 } }),
        }),
        Category("Trade Goods", { { classID = 7 } }, {
            Category("Metal & Stone", { { classID = 7, subClassID = 7 } }),
            Category("Cloth", { { classID = 7, subClassID = 5 } }),
        }),
        Category("WoW Token", { { classID = 18 } }),
    }
    _G.AuctionCategories[3].flags = { WOW_TOKEN_FLAG = true }

    -- Forever has no GetItemInfo global: only C_Item's. An item in
    -- fake.unloaded answers nil until fake.LoadItem(id), as the game does
    -- before it has loaded one; asking records a load request.
    fake.unloaded = {}
    fake.loadAsked = {}
    _G.GetItemInfo = nil
    _G.C_Item = {
        GetItemInfo = function(item)
            local id = tonumber(item) or tonumber(tostring(item):match("item:(%d+)"))
            local info = id and fake.info[id]
            if not info or fake.unloaded[id] then return nil end
            return info.name, "|cffffffff|Hitem:" .. id .. "|h[" .. info.name .. "]|h|r", info.quality,
                1, 1, "Trade Goods", "Metal & Stone", 20, "", info.icon, info.vendor
        end,
        RequestLoadItemDataByID = function(item)
            local id = tonumber(item) or tonumber(tostring(item):match("item:(%d+)"))
            if id then fake.loadAsked[id] = (fake.loadAsked[id] or 0) + 1 end
        end,
        GetItemIconByID = function(id) return fake.info[id] and fake.info[id].icon end,
        GetItemQualityColor = function(q)
            local c = ITEM_QUALITY_COLORS[q] or ITEM_QUALITY_COLORS[1]
            return c.r, c.g, c.b
        end,
    }

    -- Bags.
    _G.NUM_BAG_SLOTS = 4
    _G.C_Container = {
        GetContainerNumSlots = function(bag) return fake.bags[bag] and 16 or 0 end,
        GetContainerItemInfo = function(bag, slot)
            local item = fake.bags[bag] and fake.bags[bag][slot]
            if not item then return nil end
            local info = fake.info[item.itemID] or {}
            return { itemID = item.itemID, stackCount = item.count or 1, iconFileID = info.icon,
                quality = info.quality, hyperlink = item.link or ("|cffffffff|Hitem:" .. item.itemID .. "|h[" .. tostring(info.name) .. "]|h|r"),
                isLocked = item.locked == true }
        end,
    }
    _G.ItemLocation = {
        CreateFromBagAndSlot = function(_, bag, slot)
            local loc = { bagID = bag, slotIndex = slot }
            function loc:GetBagAndSlot() return self.bagID, self.slotIndex end
            function loc:IsValid() return fake.bags[self.bagID] and fake.bags[self.bagID][self.slotIndex] ~= nil end
            function loc:IsBagAndSlot() return true end
            return loc
        end,
    }
    local function ItemAt(location)
        if type(location) ~= "table" then return nil end
        return fake.bags[location.bagID] and fake.bags[location.bagID][location.slotIndex]
    end
    fake.ItemAt = ItemAt
    fake.cursor = nil
    _G.C_Cursor = { GetCursorItem = function() return fake.cursor end }
    _G.ClearCursor = function() fake.cursor = nil end
    _G.HandleModifiedItemClick = function(link) Note("HandleModifiedItemClick", link); return true end
    _G.IsModifiedClick = function() return fake.modified == true end

    -- The game's own window, with its close button at the title bar's
    -- right end and the title bar's words, raised over the window as the
    -- game's are.
    local frame = env.GameFrame("AuctionHouseFrame", 10, 300, 800, 540)
    frame:EnableMouse(true)
    frame:SetAlpha(1)
    frame._shown = false
    frame._level = 3
    local close = env.New("Button", frame, "AuctionHouseFrameCloseButton")
    close._rect = { 10 + 800 - 30, 300 + 540 - 28, 26, 26 }
    close._level = 510
    frame.CloseButton = close
    _G.AuctionHouseFrameCloseButton = close
    local title = env.New("Frame", frame)
    title._rect = { 10 + 60, 300 + 540 - 24, 680, 20 }
    title._level = 512
    frame.TitleContainer = title
    -- Its Sell slot locks the stack it holds in the bags, and lets go of the
    -- one it held before, as retail's item display does (C_Item.LockItem).
    function frame:SetPostItem(location)
        Note("Game:SetPostItem", location)
        local held = ItemAt(fake.gameHeld)
        if held then held.locked = nil end
        local item = ItemAt(location)
        if item then item.locked = true end
        fake.gameHeld = item and location or nil
    end

    -- The auction house calls.
    local AH = {}
    _G.C_AuctionHouse = AH
    fake.ready = true
    AH.IsThrottledMessageSystemReady = function() return fake.ready end
    AH.CloseAuctionHouse = function() Note("CloseAuctionHouse") end
    AH.SendBrowseQuery = function(query) Note("SendBrowseQuery", Copy(query)) end
    AH.SearchForFavorites = function(sorts) Note("SearchForFavorites", Copy(sorts)) end
    AH.SearchForItemKeys = function(keys, sorts) Note("SearchForItemKeys", Copy(keys), Copy(sorts)) end
    AH.RequestMoreBrowseResults = function() Note("RequestMoreBrowseResults") end
    AH.HasFullBrowseResults = function() return fake.browseFull end
    AH.GetBrowseResults = function() return Copy(fake.browse) end
    AH.HasFavorites = function() return next(fake.favorites) ~= nil end
    AH.IsFavoriteItem = function(key) return fake.favorites[key.itemID] == true end
    AH.SetFavoriteItem = function(key, on) Note("SetFavoriteItem", key.itemID, on); fake.favorites[key.itemID] = on or nil end
    -- Forever's own groups, as its Filter menu shows them (2026-12-17): no
    -- Upgrades Only, and Legendary under Rarity. fake.gameUpgrades puts the
    -- game's Upgrades Only back, for a client that offers it.
    AH.GetFilterGroups = function()
        local first = { F.UncollectedOnly, F.UsableOnly }
        if fake.gameUpgrades then first[#first + 1] = F.UpgradesOnly end
        return {
            { category = Enum.AuctionHouseFilterCategory.Uncategorized, filters = first },
            { category = Enum.AuctionHouseFilterCategory.Rarity, filters = { F.PoorQuality, F.CommonQuality,
                F.UncommonQuality, F.RareQuality, F.EpicQuality, F.LegendaryQuality } },
        }
    end
    AH.MakeItemKey = function(itemID, itemLevel, itemSuffix, pet)
        return { itemID = itemID, itemLevel = itemLevel or 0, itemSuffix = itemSuffix or 0, battlePetSpeciesID = pet or 0 }
    end
    fake.unknownNames = {}
    AH.GetItemKeyInfo = function(key)
        local info = fake.info[key.itemID]
        if not info or fake.unknownNames[key.itemID] then return nil end
        return { itemID = key.itemID, itemName = info.name, quality = info.quality, iconFileID = info.icon,
            isCommodity = info.commodity, isEquipment = not info.commodity, isPet = false, battlePetSpeciesID = 0 }
    end
    AH.SendSearchQuery = function(key, sorts, separate) Note("SendSearchQuery", key.itemID, Copy(sorts), separate) end
    AH.GetNumCommoditySearchResults = function(id) return #(fake.commodities[id] or {}) end
    AH.GetCommoditySearchResultInfo = function(id, i) return Copy((fake.commodities[id] or {})[i]) end
    AH.HasFullCommoditySearchResults = function() return true end
    AH.RequestMoreCommoditySearchResults = function(id) Note("RequestMoreCommoditySearchResults", id) end
    AH.GetNumItemSearchResults = function(key) return #(fake.items[key.itemID] or {}) end
    AH.GetItemSearchResultInfo = function(key, i) return Copy((fake.items[key.itemID] or {})[i]) end
    AH.HasFullItemSearchResults = function() return true end
    AH.RequestMoreItemSearchResults = function(key) Note("RequestMoreItemSearchResults", key.itemID) end
    AH.StartCommoditiesPurchase = function(id, qty) Note("StartCommoditiesPurchase", id, qty) end
    AH.ConfirmCommoditiesPurchase = function(id, qty) Note("ConfirmCommoditiesPurchase", id, qty) end
    AH.CancelCommoditiesPurchase = function() Note("CancelCommoditiesPurchase") end
    AH.PlaceBid = function(id, amount) Note("PlaceBid", id, amount) end
    AH.GetItemCommodityStatus = function(location)
        local item = ItemAt(location)
        if not item then return Enum.ItemCommodityStatus.Unknown end
        local info = fake.info[item.itemID]
        return (info and info.commodity) and Enum.ItemCommodityStatus.Commodity or Enum.ItemCommodityStatus.Item
    end
    AH.IsSellItemValid = function(location)
        local item = ItemAt(location)
        return item ~= nil and not item.soulbound
    end
    AH.GetItemKeyFromItem = function(location)
        local item = ItemAt(location)
        -- A random suffix ("of the Monkey") is part of the key, as in the
        -- game: fake.Bag(bag, slot, id, count, { suffix = n, link = ... }).
        return item and AH.MakeItemKey(item.itemID, item.level, item.suffix) or nil
    end
    AH.GetAvailablePostCount = function(location)
        local item = ItemAt(location)
        if not item then return 0 end
        local total = 0
        for bag = 0, 4 do
            for _, other in pairs(fake.bags[bag]) do
                if other.itemID == item.itemID then total = total + (other.count or 1) end
            end
        end
        return total
    end
    AH.CalculateCommodityDeposit = function(id, duration, qty) return fake.depositEach * qty * duration end
    AH.CalculateItemDeposit = function(location, duration, qty) return fake.depositEach * 10 * qty * duration end
    AH.PostCommodity = function(location, duration, qty, unit)
        Note("PostCommodity", location, duration, qty, unit)
        return fake.postNeedsConfirm
    end
    AH.PostItem = function(location, duration, qty, bid, buyout)
        Note("PostItem", location, duration, qty, bid, buyout)
        return fake.postNeedsConfirm
    end
    AH.ConfirmPostCommodity = function(location, duration, qty, unit) Note("ConfirmPostCommodity", location, duration, qty, unit) end
    AH.ConfirmPostItem = function(location, duration, qty, bid, buyout) Note("ConfirmPostItem", location, duration, qty, bid, buyout) end
    AH.QueryOwnedAuctions = function(sorts) Note("QueryOwnedAuctions", Copy(sorts)) end
    AH.GetNumOwnedAuctions = function() return #fake.owned end
    AH.GetOwnedAuctionInfo = function(i) return Copy(fake.owned[i]) end
    AH.CancelAuction = function(id) Note("CancelAuction", id) end
    AH.GetCancelCost = function() return fake.cancelCost end
    AH.QueryBids = function(sorts, ids) Note("QueryBids", Copy(sorts), Copy(ids)) end
    AH.GetNumBids = function() return #fake.bids end
    AH.GetBidInfo = function(i) return Copy(fake.bids[i]) end
    AH.GetQuoteDurationRemaining = function() return 30 end
end

--- The player talks to the auctioneer: the game shows its window, then
--- tells every addon.
--- The game finishes loading an item: it answers, and says so.
function fake.LoadItem(id, success)
    fake.unloaded[id] = nil
    fake.env.Fire("GET_ITEM_INFO_RECEIVED", id, success ~= false)
end

function fake.Open()
    _G.AuctionHouseFrame._shown = true
    fake.env.Fire("AUCTION_HOUSE_SHOW")
    fake.env.RunTimers(0.1)
end

--- The auction house closes (walking away, Escape on the game's window).
function fake.Close()
    _G.AuctionHouseFrame._shown = false
    fake.env.Fire("AUCTION_HOUSE_CLOSED")
    fake.env.RunTimers(0.1)
end

--- The args of the last call to `name`, or nil.
function fake.Called(name)
    for i = #fake.calls, 1, -1 do
        if fake.calls[i].name == name then return fake.calls[i].args end
    end
    return nil
end

--- How many calls to `name`.
function fake.Count(name)
    local n = 0
    for _, call in ipairs(fake.calls) do
        if call.name == name then n = n + 1 end
    end
    return n
end

--- A bag item: fake.Bag(0, 1, 2840, 20).
function fake.Bag(bag, slot, itemID, count, extra)
    local item = { itemID = itemID, count = count or 1 }
    for k, v in pairs(extra or {}) do item[k] = v end
    fake.bags[bag][slot] = item
    return item
end

return fake
