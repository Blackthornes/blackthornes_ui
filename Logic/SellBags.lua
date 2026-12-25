--------------------------------------------------------------------------------
-- Logic/SellBags.lua: what in the player's bags can go on the auction house,
-- for the Sell tab's In Your Bags list.
--
-- One row per item (stacks added up), only what the game says can be sold
-- (C_AuctionHouse.IsSellItemValid, asked quietly). Forever takes an item in
-- the bags, not an item ID, for GetItemCommodityStatus, so every question is
-- asked with the item's place in the bags.
--
--   SellBags:Read()          -- { key, itemKey, itemID, name, quality, icon, link, count, location, commodity }
--   SellBags:Find(key[, orLocked])  -- a place in the bags that holds that item now, or nil
--   SellBags:Held(key)       -- how many of it the bags hold, whatever the game says of selling it
--   SellBags.Key(itemKey)    -- "itemID:level:suffix:pet"
--------------------------------------------------------------------------------

local _, ns = ...

local Bags = ns.NewModule("SellBags")

local function Api() return rawget(_G, "C_AuctionHouse") end

local function Call(t, name, ...)
    local fn = type(t) == "table" and t[name]
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
    return nil
end

function Bags.Key(itemKey)
    if type(itemKey) ~= "table" or not itemKey.itemID then return nil end
    return table.concat({ itemKey.itemID, itemKey.itemLevel or 0, itemKey.itemSuffix or 0, itemKey.battlePetSpeciesID or 0 }, ":")
end

local function LastBag()
    local bags = tonumber(rawget(_G, "NUM_BAG_SLOTS")) or 4
    local reagent = tonumber(rawget(_G, "NUM_REAGENTBAG_SLOTS")) or 0
    return bags + reagent
end

local function Location(bag, slot)
    local maker = rawget(_G, "ItemLocation")
    if type(maker) ~= "table" or type(maker.CreateFromBagAndSlot) ~= "function" then return nil end
    local ok, loc = pcall(maker.CreateFromBagAndSlot, maker, bag, slot)
    if ok then return loc end
    return nil
end

local function NameFrom(link)
    local name = ns.ItemInfo(link)
    if type(name) == "string" and name ~= "" then return name end
    return type(link) == "string" and link:match("%[(.-)%]") or nil
end

-- Calls fn(bag, slot, info, location) for each sellable item in the bags,
-- or with `any` for every item.
local function Each(fn, any)
    local container = rawget(_G, "C_Container")
    local api = Api()
    for bag = 0, LastBag() do
        local slots = tonumber(Call(container, "GetContainerNumSlots", bag)) or 0
        for slot = 1, slots do
            local info = Call(container, "GetContainerItemInfo", bag, slot)
            if type(info) == "table" and info.itemID then
                local loc = Location(bag, slot)
                if loc and (any or Call(api, "IsSellItemValid", loc, false) == true) then
                    if fn(bag, slot, info, loc) then return end
                end
            end
        end
    end
end

--- Every item in the bags the auction house takes, one row each.
function Bags:Read()
    local api = Api()
    local enum = rawget(_G, "Enum")
    local commodityStatus = type(enum) == "table" and type(enum.ItemCommodityStatus) == "table"
        and enum.ItemCommodityStatus.Commodity or 2
    local rows, byKey = {}, {}
    Each(function(bag, slot, info, loc)
        local itemKey = Call(api, "GetItemKeyFromItem", loc)
        if type(itemKey) ~= "table" then itemKey = { itemID = info.itemID, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 } end
        local key = Bags.Key(itemKey)
        local row = byKey[key]
        if not row then
            row = {
                key = key,
                itemKey = itemKey,
                itemID = info.itemID,
                name = NameFrom(info.hyperlink),
                quality = info.quality,
                icon = info.iconFileID,
                link = info.hyperlink,
                count = 0,
                location = loc,
                bag = bag,
                slot = slot,
                commodity = Call(api, "GetItemCommodityStatus", loc) == commodityStatus,
            }
            byKey[key] = row
            rows[#rows + 1] = row
        end
        row.count = row.count + (tonumber(info.stackCount) or 1)
    end)
    table.sort(rows, function(a, b)
        if (a.name or "") ~= (b.name or "") then return (a.name or "") < (b.name or "") end
        return a.key < b.key
    end)
    self.rows, self.byKey = rows, byKey
    return rows
end

-- Is a locked stack of `itemID` truly in use? Only on the cursor, or while
-- the game's own Sell tab lists several at once. The game's own Sell slot
-- locks the stack put in it too (a right-click in the bags at the auction
-- house), but the game lists from that very stack, so that lock never
-- stops a listing.
local function InUse(itemID)
    local cursor = rawget(_G, "GetCursorInfo")
    if type(cursor) == "function" then
        local ok, kind, id = pcall(cursor)
        if ok and kind == "item" and id == itemID then return true end
    end
    local multisell = rawget(_G, "AuctionHouseMultisellProgressFrame")
    if type(multisell) == "table" and type(multisell.IsShown) == "function" then
        local ok, shown = pcall(multisell.IsShown, multisell)
        if ok and shown then return true end
    end
    return false
end

--- A place in the bags that holds the item `key` now, or nil. An unlocked
--- stack first. With `orLocked`, a locked one when no other holds it,
--- unless it is truly in use (on the cursor, or the game listing several):
--- then nil and true.
function Bags:Find(key, orLocked)
    local api = Api()
    local found, locked, lockedID
    Each(function(bag, slot, info, loc)
        local itemKey = Call(api, "GetItemKeyFromItem", loc)
        local here = Bags.Key(type(itemKey) == "table" and itemKey or { itemID = info.itemID })
        if here ~= key then return end
        if not info.isLocked then
            found = loc
            return true
        end
        if not locked then locked, lockedID = loc, info.itemID end
    end)
    if found then return found end
    if orLocked and locked then
        if InUse(lockedID) then return nil, true end
        return locked
    end
    return nil
end

--- How many of the item `key` the bags hold. While the auction house is
--- busy the game can say a stack it still holds can't be sold, so that is
--- not asked.
function Bags:Held(key)
    local api, held = Api(), 0
    Each(function(bag, slot, info, loc)
        local itemKey = Call(api, "GetItemKeyFromItem", loc)
        if Bags.Key(type(itemKey) == "table" and itemKey or { itemID = info.itemID }) == key then
            held = held + (tonumber(info.stackCount) or 1)
        end
    end, true)
    return held
end

--- Drops the last read: the bags changed while nobody looked. The next one
--- to ask for a row reads them again.
function Bags:Forget()
    self.rows, self.byKey = nil, nil
end

--- The first row of `itemID` (any level or suffix), or nil.
function Bags:ByItem(itemID)
    for _, row in ipairs(self.rows or self:Read()) do
        if row.itemID == itemID then return row end
    end
    return nil
end

--- The row for the item at bag, slot, from the last read.
function Bags:At(bag, slot)
    for _, row in ipairs(self.rows or self:Read()) do
        if row.bag == bag and row.slot == slot then return row end
    end
    local api = Api()
    local loc = Location(bag, slot)
    local itemKey = loc and Call(api, "GetItemKeyFromItem", loc)
    local key = Bags.Key(itemKey)
    return key and self.byKey and self.byKey[key] or nil
end
