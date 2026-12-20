--------------------------------------------------------------------------------
-- Logic/BuyUpgrades.lua: the answers behind the Buy tab's Upgrades Only
-- switch.
--
-- Each row is asked of Blackthornes Equipment (Read/Equipment.lua, its
-- Compare:IsUpgrade): gear this character can wear now that beats what is
-- worn, the same answer as Equipment's green arrow in the bags. The switch
-- shows only while Equipment can answer.
--
-- A random suffix ("of the Monkey") shares its item ID with every other
-- suffix, so it is asked by a link to that very copy, built from what
-- Tradeskills has seen of the suffix (Read/Tradeskills.lua, TS:SuffixLink).
-- Without one it can't be told, and it stays out until a search shows
-- Tradeskills the suffix.
--
-- Answers are kept by item and suffix, and forgotten when one could change:
-- gear put on or taken off, a level, talents, the auction house closing.
-- An item the game hasn't loaded is asked once it has; one the game can't
-- find, or that loads with no name a few times over, is left out, so the
-- list never draws itself over and over (as ns.WaitForItem). A long list is asked
-- a few dozen rows a frame, so no frame stalls, and the Buy tab is told
-- once the answers are in (BuyUpgrades.OnChange).
--
--   BuyUpgrades:Shown()       can Equipment judge? (the switch shows)
--   BuyUpgrades:Answer(row)   true, false, or nil while not known yet
--   BuyUpgrades:Ask(rows)     asks each row not known yet; true while some
--                             are still being asked
--   BuyUpgrades:Forget()
--   BuyUpgrades.OnChange = function() end
--------------------------------------------------------------------------------

local _, ns = ...

local Upgrades = ns.NewModule("BuyUpgrades")

-- Rows asked in one frame.
Upgrades.PER_FRAME = 30

-- Times an item may come back unloaded before it is left out.
Upgrades.MOST_TRIES = 3

local known = {}        -- [key] = true or false
local untold = {}       -- [key] = true: a suffix Tradeskills hasn't seen
local loading = {}      -- [itemID] = { [key] = true }: waits for the game
local tries = {}        -- [itemID] = times it was asked and wasn't loaded
local queue, head = {}, 1
local queued = {}       -- [key] = true while in the queue
local running = false
local changed = false

local function Equipment() return ns.Read and ns.Read.Equipment end
local function TS() return ns.Read and ns.Read.Tradeskills end

--- Can Equipment judge upgrades? The switch shows only then.
function Upgrades:Shown()
    local equipment = Equipment()
    return equipment ~= nil and equipment:CanJudge() == true
end

local function SuffixOf(row)
    local key = row.itemKey
    return type(key) == "table" and tonumber(key.itemSuffix) or 0
end

--- The key an answer is kept under: item and suffix.
function Upgrades.KeyOf(row)
    return (tonumber(row.itemID) or 0) .. ":" .. SuffixOf(row)
end

-- Only gear can be an upgrade. A row whose name hasn't come yet can't be
-- told apart; it is asked once the name is in (the Buy tab redraws then).
local function Kind(row)
    if row.waiting or row.equipment == nil and row.commodity == nil then return "unknown" end
    if row.commodity == true or row.equipment == false then return "other" end
    return "gear"
end

local function Tell()
    if Upgrades.OnChange then
        local ok, err = pcall(Upgrades.OnChange)
        if not ok then ns.Debug("upgrades redraw:", tostring(err)) end
    end
end

--- True for an upgrade, false for anything else, nil while not known yet.
function Upgrades:Answer(row)
    if type(row) ~= "table" then return false end
    local kind = Kind(row)
    if kind == "other" then return false end
    if kind == "unknown" then return nil end
    local key = Upgrades.KeyOf(row)
    if untold[key] then return false end
    return known[key]
end

-- Asks Equipment about one row: true or false, "untold" for a suffix with
-- no link, or nil while the game loads the item.
local function Judge(row)
    local id = tonumber(row.itemID)
    if not id then return false end
    if not ns.ItemInfo(id) then return nil end      -- asks the game to load it
    local item = id
    local suffix = SuffixOf(row)
    if suffix ~= 0 then
        local ts = TS()
        item = ts and ts:SuffixLink(id, suffix) or nil
        if not item then return "untold" end
    end
    local equipment = Equipment()
    return equipment ~= nil and equipment:IsUpgrade(item) == true
end

local Step

local function Schedule()
    if running then return end
    running = true
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" and pcall(timer.After, 0, Step) then return end
    running = false
end

function Step()
    running = false
    local done = 0
    while head <= #queue and done < Upgrades.PER_FRAME do
        local row = queue[head]
        head = head + 1
        local key = Upgrades.KeyOf(row)
        if queued[key] then
            queued[key] = nil
            done = done + 1
            local ok, answer = pcall(Judge, row)
            if not ok then answer = false end
            if answer == nil then
                local id = tonumber(row.itemID)
                -- One try per load of the item, however many suffixes wait on it.
                if not loading[id] then tries[id] = (tries[id] or 0) + 1 end
                if tries[id] > Upgrades.MOST_TRIES then
                    known[key] = false
                    changed = true
                else
                    loading[id] = loading[id] or {}
                    loading[id][key] = true
                end
            elseif answer == "untold" then
                untold[key] = true
                changed = true
            else
                known[key] = answer == true
                changed = true
            end
        end
    end
    if head <= #queue then
        Schedule()
        return
    end
    queue, head = {}, 1
    if changed then
        changed = false
        Tell()
    end
end

local function Loading(row)
    local list = loading[tonumber(row.itemID)]
    return list ~= nil and list[Upgrades.KeyOf(row)] == true
end

--- Asks every row whose answer isn't known yet, a few dozen a frame. True
--- while some are still being asked.
function Upgrades:Ask(rows)
    if not self:Shown() then return false end
    for _, row in ipairs(rows or {}) do
        if Kind(row) == "gear" then
            local key = Upgrades.KeyOf(row)
            if known[key] == nil and not untold[key] and not queued[key] and not Loading(row) then
                queued[key] = true
                queue[#queue + 1] = row
            end
        end
    end
    if head <= #queue then Schedule() end
    return head <= #queue
end

--- Forgets every answer, so the next draw asks again.
function Upgrades:Forget()
    known, untold, loading, tries = {}, {}, {}, {}
    queue, head, queued = {}, 1, {}
    changed = false
end

function Upgrades:OnLoad()
    -- An item the game has loaded is asked again. One it can't find is
    -- left out.
    ns.RegisterEvent("GET_ITEM_INFO_RECEIVED", function(_, itemID, success)
        itemID = tonumber(itemID)
        if not (itemID and loading[itemID]) then return end
        if success == false then
            for key in pairs(loading[itemID]) do known[key] = false end
        end
        loading[itemID] = nil
        ns.Coalesce("buyUpgrades.loaded", 0.1, Tell)
    end)
    -- A search shows Tradeskills a suffix: the suffixes it hadn't seen are
    -- asked again.
    ns.RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED", function()
        if not next(untold) then return end
        ns.Coalesce("buyUpgrades.suffixes", 0.5, function()
            if not next(untold) then return end
            untold = {}
            Tell()
        end)
    end)
    -- What is worn, the level or the talents changed: every answer may have.
    -- A moment later, so Equipment has seen the change first.
    local function Changed()
        if not next(known) and not next(untold) then return end
        ns.Coalesce("buyUpgrades.changed", 0.5, function()
            Upgrades:Forget()
            Tell()
        end)
    end
    for _, event in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "ACTIVE_TALENT_GROUP_CHANGED",
        "CHARACTER_POINTS_CHANGED" }) do
        ns.RegisterEvent(event, Changed)
    end
    ns.OnAuctionHouseClosed(function() Upgrades:Forget() end)
end
