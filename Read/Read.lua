--------------------------------------------------------------------------------
-- Read: how this addon reads the five Blackthornes addons.
--
-- Every read of a sister goes through Read.Call, inside a pcall. A missing
-- addon, a module not built yet, a renamed call or a secret value gives nil,
-- which hides that one readout and nothing else. Each sister has its own
-- file here (Read/Farmer.lua and the rest), so a rename in a sister breaks
-- one file, not the bar.
--
-- Each read file is ns.Read.<Name> with:
--   :Present()  is the addon loaded?
--   :Values()   a table of its numbers, or nil
--   :Windows()  { { label, open }, ... } for the emblem menu, labels in the
--               sister's own words (its L table), so each language is free
--------------------------------------------------------------------------------

local _, ns = ...

local Read = {}
ns.Read = Read

-- The read file for each addon's key in the shared list, which is also its
-- readouts' group.
Read.FILES = {
    farmer = "Farmer", tradeskills = "Tradeskills", equipment = "Equipment",
    pets = "Pets", butler = "Butler",
}

-- Each path's parts, split the first time it is asked for: the calls below
-- come with every bag, loot and money event.
local split = {}
local function Parts(path)
    local parts = split[path]
    if not parts then
        parts = {}
        for part in path:gmatch("[^%.]+") do parts[#parts + 1] = part end
        split[path] = parts
    end
    return parts
end

local function Reach(globalName, path, ...)
    local owner = _G[globalName]
    if type(owner) ~= "table" then return nil end
    local parts = Parts(path)
    for i = 1, #parts - 1 do
        owner = owner[parts[i]]
        if type(owner) ~= "table" then return nil end
    end
    local fn = owner[parts[#parts]]
    if type(fn) ~= "function" then return nil end
    return fn(owner, ...)
end

--- What a pcall gave, without its ok: nil when it raised.
function Read.Results(ok, ...)
    if ok then return ... end
    return nil
end
local Results = Read.Results

--- Finds _G[globalName], walks `path` ("TrackerUI.PerHour") and calls its
--- last part as a method on the table holding it, with the extra values.
--- Gives the call's values, or nil when any part is missing or raises.
function Read.Call(globalName, path, ...)
    return Results(pcall(Reach, globalName, path, ...))
end

local function Walk(globalName, path)
    local node = _G[globalName]
    for _, part in ipairs(Parts(path)) do
        if type(node) ~= "table" then return nil end
        node = node[part]
    end
    return node
end

--- Reads a field: _G[globalName] then each part of `path`, or nil.
function Read.Field(globalName, path)
    local ok, value = pcall(Walk, globalName, path)
    if ok then return value end
    return nil
end

local function Plain(value) return value + 0 end

--- The value when it is a plain number that can be added to, else nil (a
--- secret value from inside a dungeon raises when touched).
function Read.Number(value)
    if type(value) ~= "number" then return nil end
    local ok, sum = pcall(Plain, value)
    if not ok or sum ~= sum then return nil end
    return sum
end

--- A sister's own words for `key` (its L table), or the key itself.
function Read.Words(globalName, key)
    local ok, text = pcall(function()
        local L = _G[globalName] and _G[globalName].L
        return L and L[key]
    end)
    if ok and type(text) == "string" and text ~= "" then return text end
    return key
end

--- Runs a sister's function from a click, quietly.
function Read.Run(fn, ...)
    if type(fn) ~= "function" then return false end
    return (pcall(fn, ...))
end
