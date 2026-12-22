-- Blackthornes UI -- Core/Init.lua
-- The addon's namespace, events, saved data and slash command.
--
-- Blackthornes UI is the sixth Blackthornes addon: a glass bar along the top
-- of the screen with the other five addons' numbers on it, and an auction
-- house window of its own. It changes nothing in the other five. It reads
-- their globals inside a pcall, one read file each (Read/), and when one is
-- missing its numbers just don't show.
--
-- The client is WoW: Forever (## Interface: 16001), a retail engine. Every
-- client value is read inside a pcall, and every event is registered through
-- ns.RegisterEvent, since registering one the client does not know raises.

local ADDON, ns = ...

_G.BlackthornesUI = ns
ns.ADDON = ADDON

local L = ns.L

--------------------------------------------------------------------------------
-- Version
--------------------------------------------------------------------------------

-- The newest version in CHANGELOG.md. The release PR that writes that
-- section changes this line too, and tools/check_release.py refuses a tag it
-- does not match. Played straight from the repository there is no packager
-- to fill in the TOC's version, so this is the one shown.
ns.RELEASED_VERSION = "1.8.0"

--- A TOC field of this addon, or nil. Never raises.
local function GetMeta(field)
    local addons = rawget(_G, "C_AddOns")
    if type(addons) == "table" and type(addons.GetAddOnMetadata) == "function" then
        local ok, value = pcall(addons.GetAddOnMetadata, ADDON, field)
        if ok then return value end
    end
    local old = rawget(_G, "GetAddOnMetadata")
    if type(old) == "function" then
        local ok, value = pcall(old, ADDON, field)
        if ok then return value end
    end
    return nil
end

-- The TOC carries @project-version@, which the release packager rewrites to
-- the tag it is building, "v1.0.0" say. Running straight from the repository
-- the keyword arrives unsubstituted, so the version is the changelog's newest.
local function ReadVersion()
    local value = GetMeta("Version")
    if type(value) ~= "string" or value == "" or value:find("@", 1, true) then
        return ns.RELEASED_VERSION
    end
    -- Tags start with a "v"; the version itself does not.
    return (value:gsub("^[vV]", ""))
end

ns.VERSION = ReadVersion()

--- The chat prefix, in the Theme's gold once UI/Theme.lua has loaded.
local function Prefix()
    local Theme = ns.Theme
    local code = Theme and Theme.Code and ns.Try(Theme.Code, "accent")
    return (code or "") .. "Blackthornes UI" .. (code and "|r" or "") .. ": "
end

--------------------------------------------------------------------------------
-- Small helpers
--------------------------------------------------------------------------------

--- Calls fn(...) in a pcall and hands back its first value, or nil.
function ns.Try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if ok then return value end
    return nil
end

--- A global function by name, or nil. Never raises.
function ns.Global(name)
    local value = rawget(_G, name)
    return value
end

--- Calls a global function by name inside a pcall; all its values, or nil.
function ns.CallGlobal(name, ...)
    local fn = rawget(_G, name)
    if type(fn) ~= "function" then return nil end
    local results = { pcall(fn, ...) }
    if not results[1] then return nil end
    return unpack(results, 2, table.maxn(results))
end

function ns.Print(...)
    local frame = rawget(_G, "DEFAULT_CHAT_FRAME")
    if not frame then return end
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
    pcall(frame.AddMessage, frame, Prefix() .. table.concat(parts, " "))
end

function ns.Debug(...)
    if ns.db and ns.db.debug then ns.Print(...) end
end

--- Seconds since the client started, or 0 when it can't say.
function ns.Now()
    return tonumber(ns.CallGlobal("GetTime")) or 0
end

--------------------------------------------------------------------------------
-- Modules
--------------------------------------------------------------------------------

ns.modules = {}
ns.moduleOrder = {}

--- A table that hears OnLoad (saved data is in) and OnLogin (the world is
--- there), in the order the files were loaded.
function ns.NewModule(name)
    assert(type(name) == "string", "module name must be a string")
    assert(not ns.modules[name], "two modules named " .. name)
    local module = { moduleName = name }
    ns.modules[name] = module
    ns.moduleOrder[#ns.moduleOrder + 1] = module
    ns[name] = module
    return module
end

local function RunAll(method)
    for _, module in ipairs(ns.moduleOrder) do
        local fn = module[method]
        if type(fn) == "function" then
            local ok, err = pcall(fn, module)
            if not ok then
                local handler = ns.CallGlobal("geterrorhandler")
                if type(handler) == "function" then pcall(handler, err) end
            end
        end
    end
end
ns.RunAll = RunAll

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------

local eventFrame = CreateFrame("Frame", "BlackthornesUIEventFrame")
ns.eventFrame = eventFrame

local handlers = {}
local unknown = {}

--- Calls fn(event, ...) each time the event fires. Any number of handlers
--- may share an event; one that raises does not stop the rest. Returns
--- false when this client does not know the event.
function ns.RegisterEvent(event, fn)
    if type(fn) ~= "function" or type(event) ~= "string" then return false end
    local list = handlers[event]
    if not list then
        if unknown[event] then return false end
        local ok = pcall(eventFrame.RegisterEvent, eventFrame, event)
        if not ok then
            unknown[event] = true
            return false
        end
        list = {}
        handlers[event] = list
    end
    list[#list + 1] = fn
    return true
end

--- Hears `event` for one unit alone. The game sends nothing for the others,
--- so a raid's buffs cost nothing.
function ns.RegisterUnitEvent(event, unit, fn)
    local frame = CreateFrame("Frame")
    local ok = type(frame.RegisterUnitEvent) == "function"
        and pcall(frame.RegisterUnitEvent, frame, event, unit)
    if not ok then
        return ns.RegisterEvent(event, function(name, who, ...)
            if who == unit then fn(name, who, ...) end
        end)
    end
    frame:SetScript("OnEvent", function(_, name, ...) ns.Try(fn, name, ...) end)
    return true
end

--- Stops one handler hearing the event.
function ns.UnregisterEvent(event, fn)
    local list = handlers[event]
    if not list then return end
    for i = #list, 1, -1 do
        if list[i] == fn then table.remove(list, i) end
    end
end

--- Did this client know the event when it was registered?
function ns.KnowsEvent(event)
    return handlers[event] ~= nil and not unknown[event]
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do
        local fn = list[i]
        if fn then
            local ok, err = pcall(fn, event, ...)
            if not ok then
                local handler = ns.CallGlobal("geterrorhandler")
                if type(handler) == "function" then pcall(handler, err) end
            end
        end
    end
end)

--------------------------------------------------------------------------------
-- Coalescing: a burst of events does the work once
--------------------------------------------------------------------------------

local pending = {}

--- Runs fn once, `seconds` after the first ask under `key`. Asks that come
--- while one is waiting are folded into it. Nothing repeats on a timer.
function ns.Coalesce(key, seconds, fn)
    if pending[key] then return false end
    local timer = rawget(_G, "C_Timer")
    if type(timer) ~= "table" or type(timer.After) ~= "function" then
        pcall(fn)
        return true
    end
    pending[key] = true
    local ok = pcall(timer.After, seconds or 0, function()
        pending[key] = nil
        local done, err = pcall(fn)
        if not done then
            local handler = ns.CallGlobal("geterrorhandler")
            if type(handler) == "function" then pcall(handler, err) end
        end
    end)
    if not ok then
        pending[key] = nil
        pcall(fn)
    end
    return true
end

--- Is work waiting under `key`?
function ns.IsPending(key)
    return pending[key] == true
end

--------------------------------------------------------------------------------
-- Confirm on the same button
--------------------------------------------------------------------------------

-- A click on Confirm this soon after the click before it is part of a
-- double-click or a quick run of clicks, not a yes. Each one starts the
-- wait again, and Confirm is grey until it is over.
ns.CONFIRM_WAIT = 0.5

--- Runs fn once, `seconds` from now.
function ns.After(seconds, fn)
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        pcall(timer.After, seconds, function() ns.Try(fn) end)
    end
end

local function Clock()
    local clock = rawget(_G, "GetTime")
    return type(clock) == "function" and clock() or 0
end

--- Starts Confirm's wait. `armed` is the table that remembers what Confirm
--- is for; `lit` runs when the wait is over, to draw the button again.
function ns.HoldConfirm(armed, lit)
    armed.at = Clock()
    ns.After(ns.CONFIRM_WAIT + 0.01, lit)
end

--- Is Confirm still waiting? A click now is not a yes.
function ns.ConfirmHeld(armed)
    return armed ~= nil and armed.at ~= nil and Clock() - armed.at < ns.CONFIRM_WAIT
end

--------------------------------------------------------------------------------
-- Items: what the game knows of one, and names that come in late
--------------------------------------------------------------------------------
-- Forever has no GetItemInfo global, only C_Item.GetItemInfo, so every look at
-- an item goes through here. An item the game has not loaded yet answers nil:
-- the game is asked to load it, and GET_ITEM_INFO_RECEIVED says when it has.
-- A list that drew an item without its name asks to hear of it
-- (ns.WaitForItem), and is drawn again once, for a burst of loads.

local function ItemApi(name)
    local item = rawget(_G, "C_Item")
    local fn = type(item) == "table" and item[name]
    if type(fn) == "function" then return fn end
    return nil
end

--- GetItemInfo's values for an item (its ID, link or name), or nil while the
--- game has not loaded it (it is asked to).
function ns.ItemInfo(item)
    if item == nil or item == "" then return nil end
    local fn = ItemApi("GetItemInfo")
    if fn then
        local results = { pcall(fn, item) }
        if results[1] and type(results[2]) == "string" and results[2] ~= "" then
            return unpack(results, 2, table.maxn(results))
        end
    end
    local load = ItemApi("RequestLoadItemDataByID")
    if load then pcall(load, item) end
    return nil
end

--- An item's icon by its ID. The game knows it before the item has loaded.
function ns.ItemIcon(itemID)
    local fn = ItemApi("GetItemIconByID")
    if fn then
        local ok, icon = pcall(fn, itemID)
        if ok and icon then return icon end
    end
    return (select(10, ns.ItemInfo(itemID)))
end

-- [key] = { [itemID] = true }: items a list drew without their names.
local itemWaits = {}
-- [key] = fn: draws that list again.
local itemRedraws = {}
-- [itemID] = loads heard while a list waited for it, so an item that never
-- gives a name can't keep a list drawing itself over and over. Loads nobody
-- waits for (every item any addon asks the game for) are not kept.
local itemLoads = {}
local MOST_LOADS = 3

--- List `key` drew `itemID` without its name. Once the game has loaded it,
--- the list's redraw (ns.OnItemLoaded) runs.
function ns.WaitForItem(key, itemID)
    itemID = tonumber(itemID)
    if not itemID then return end
    local waits = itemWaits[key]
    if not waits then
        waits = {}
        itemWaits[key] = waits
    end
    waits[itemID] = true
end

--- fn() draws list `key` again, once an item it drew without a name loads.
function ns.OnItemLoaded(key, fn)
    itemRedraws[key] = fn
end

local function ItemLoaded(_, itemID, success)
    itemID = tonumber(itemID)
    if not itemID then return end
    local loads
    for key, waits in pairs(itemWaits) do
        if waits[itemID] then
            waits[itemID] = nil
            if not loads then
                loads = (itemLoads[itemID] or 0) + 1
                itemLoads[itemID] = loads
            end
            local redraw = itemRedraws[key]
            if redraw and success ~= false and loads <= MOST_LOADS then
                ns.Coalesce("itemLoaded." .. key, 0.1, redraw)
            end
        end
    end
end
ns.RegisterEvent("GET_ITEM_INFO_RECEIVED", ItemLoaded)

--------------------------------------------------------------------------------
-- Mute All Sounds
--------------------------------------------------------------------------------

--- True while the player has every Blackthornes sound off. The state lives
--- on the shared board the five addons keep (`_G.BlackthornesSharedChoices`,
--- each addon's `muteSounds` and `muteSoundsAt`, the newest winning). This
--- addon has no switch of its own for it.
function ns.Muted()
    local board = rawget(_G, "BlackthornesSharedChoices")
    if type(board) ~= "table" then return false end
    local readers = type(board.muteReaders) == "table" and board.muteReaders or {}
    local on = type(board.mute) == "table" and board.mute.on == true
    local newest = type(board.mute) == "table" and tonumber(board.mute.at) or 0
    for _, read in pairs(readers) do
        local ok, value, at = pcall(read)
        at = tonumber(at)
        if ok and at and at > newest then
            newest = at
            on = value == true
        end
    end
    return on
end

--------------------------------------------------------------------------------
-- The auction house closing
--------------------------------------------------------------------------------

-- The game says the auction house closed in two ways (AUCTION_HOUSE_CLOSED,
-- or the auctioneer's interaction ending) and may send only one. Logic/
-- AuctionHouse.lua hears both and runs these once per visit, so whatever a
-- visit left behind is cleared either way. Never register
-- AUCTION_HOUSE_CLOSED anywhere else (tools/test_ah_closeways.lua).
local closers = {}

--- fn() runs once each time the auction house closes.
function ns.OnAuctionHouseClosed(fn)
    if type(fn) == "function" then closers[#closers + 1] = fn end
end

--- Runs every close (Logic/AuctionHouse.lua calls it once per visit).
function ns.AuctionHouseClosed()
    for _, fn in ipairs(closers) do ns.Try(fn) end
end

--------------------------------------------------------------------------------
-- The one playing
--------------------------------------------------------------------------------

--- The character playing, as its GUID, or nil when the client won't say.
--- Nil means "not sure who is playing": write nothing for anyone.
function ns.PlayerKey()
    local ok, guid = pcall(function() return UnitGUID("player") end)
    if not ok or type(guid) ~= "string" then return nil end
    -- A secret value joins without a word but raises when compared, so the
    -- compare is the test, and it stays inside the pcall.
    local plain, filled = pcall(function() return guid ~= "" end)
    if not (plain and filled) then return nil end
    return guid
end

--------------------------------------------------------------------------------
-- Saved data
--------------------------------------------------------------------------------

-- Never rename a key here: players' saves keep them.
ns.DEFAULTS = {
    debug = false,
    bar = {
        -- "Show the Bar:"
        shown = true,
        -- [readout key] = true when the player turned that readout off.
        hidden = {},
        -- "Unlock Bar:" (off to start). Where the player left the bar
        -- (spot = { point, relativePoint, x, y } on UIParent) and its length
        -- (width) have no default: with no spot it fits along the top.
        -- Never rename these keys.
        unlocked = false,
    },
    -- "Use the Game's Auction House:"; ours is on unless this is ticked.
    useGameAH = false,
    -- "Open on the Last Tab:" (off to start). The tab used last is kept as
    -- lastTab, with no default. Never rename these keys.
    openLastTab = false,
    -- Where each window was dragged: [key] = { point, relativePoint, x, y }.
    windowSpots = {},
    -- Auctions sold since the player last looked, per character GUID.
    soldSeen = {},
    -- The Sell tab's Duration: 1, 2 or 3 (2, 8 or 24 hours on Forever).
    sellDuration = 2,
    -- The Sell tab's price graph: 7, 14 or 30 days.
    sellGraphDays = 7,
}

local function Fill(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then target[key] = {} end
            Fill(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
end

function ns.LoadSavedVariables()
    local db = rawget(_G, "BlackthornesUIDB")
    if type(db) ~= "table" then
        db = {}
        _G.BlackthornesUIDB = db
    end
    Fill(db, ns.DEFAULTS)
    ns.db = db
    return db
end

--- The account save, with every default filled in.
function ns.DB()
    return ns.db or ns.LoadSavedVariables()
end

--------------------------------------------------------------------------------
-- Slash command
--------------------------------------------------------------------------------

ns.commands = {}

--- /bui <name> runs fn(rest). With no name, /bui opens Settings.
function ns.RegisterCommand(name, fn)
    ns.commands[name] = fn
end

function ns.HandleSlash(input)
    input = tostring(input or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local name, rest = input:match("^(%S+)%s*(.*)$")
    name = name and name:lower()
    local fn = name and ns.commands[name]
    if fn then
        local ok, err = pcall(fn, rest)
        if not ok then ns.Print(tostring(err)) end
        return
    end
    if ns.Settings and ns.Settings.Toggle then
        ns.Settings:Toggle()
    end
end

_G.SLASH_BLACKTHORNESUI1 = "/bui"
if type(rawget(_G, "SlashCmdList")) == "table" then
    _G.SlashCmdList.BLACKTHORNESUI = ns.HandleSlash
end

--------------------------------------------------------------------------------
-- Start up
--------------------------------------------------------------------------------

local loaded, loggedIn = false, false

ns.RegisterEvent("ADDON_LOADED", function(_, name)
    if name ~= ADDON or loaded then return end
    loaded = true
    ns.LoadSavedVariables()
    RunAll("OnLoad")
end)

ns.RegisterEvent("PLAYER_LOGIN", function()
    if loggedIn then return end
    if not loaded then
        loaded = true
        ns.LoadSavedVariables()
        RunAll("OnLoad")
    end
    loggedIn = true
    RunAll("OnLogin")
end)

--------------------------------------------------------------------------------
-- Window spots
--------------------------------------------------------------------------------

-- Each window kept, with the spot it was first given.
local keptWindows = {}

--- Lets the player drag `frame` and keeps where it was left, as
--- db.windowSpots[key] = { point, relativePoint, x, y } (never rename).
--- Puts it back there now when a spot is kept.
function ns.KeepSpot(frame, key)
    local first = { pcall(frame.GetPoint, frame, 1) }
    keptWindows[key] = { frame = frame, first = first[1] and first[2] and
        { first[2], first[3], first[4], first[5], first[6] } or nil }
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local ok, point, _, relativePoint, x, y = pcall(self.GetPoint, self, 1)
        local db = ns.DB()
        if ok and point and db and type(db.windowSpots) == "table" then
            db.windowSpots[key] = { point, relativePoint, x, y }
        end
    end)
    local db = ns.DB()
    local spot = db and type(db.windowSpots) == "table" and db.windowSpots[key]
    if type(spot) == "table" and spot[1] then
        frame:ClearAllPoints()
        frame:SetPoint(spot[1], rawget(_G, "UIParent"), spot[2] or spot[1], tonumber(spot[3]) or 0, tonumber(spot[4]) or 0)
        return true
    end
    return false
end

--- Every window of ours back in its first spot, and every kept spot gone,
--- those of windows not built yet too ("Window Locations: Set Default"
--- in the five addons' Settings). Nothing else changes.
function ns.ResetSpots()
    local db = ns.DB()
    local spots = db and db.windowSpots
    if type(spots) == "table" then
        for key in pairs(spots) do spots[key] = nil end
    end
    for _, kept in pairs(keptWindows) do
        local first = kept.first
        if first then
            pcall(function()
                kept.frame:ClearAllPoints()
                kept.frame:SetPoint(first[1], first[2], first[3], first[4], first[5])
            end)
        end
    end
end

--- Has PLAYER_LOGIN run the modules yet?
function ns.LoggedIn()
    return loggedIn
end

ns.L = L
