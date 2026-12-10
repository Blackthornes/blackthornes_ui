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

local function Pack(...)
    return { n = select("#", ...), ... }
end

--- Finds _G[globalName], walks `path` ("TrackerUI.PerHour") and calls its
--- last part as a method on the table holding it, with the extra values.
--- Gives the call's values, or nil when any part is missing or raises.
function Read.Call(globalName, path, ...)
    local args = Pack(...)
    local out = Pack(pcall(function()
        local owner = _G[globalName]
        if type(owner) ~= "table" then return nil end
        local parts = {}
        for part in path:gmatch("[^%.]+") do parts[#parts + 1] = part end
        for i = 1, #parts - 1 do
            owner = owner[parts[i]]
            if type(owner) ~= "table" then return nil end
        end
        local fn = owner[parts[#parts]]
        if type(fn) ~= "function" then return nil end
        return fn(owner, unpack(args, 1, args.n))
    end))
    if not out[1] then return nil end
    return unpack(out, 2, out.n)
end

--- Reads a field: _G[globalName] then each part of `path`, or nil.
function Read.Field(globalName, path)
    local ok, value = pcall(function()
        local node = _G[globalName]
        for part in path:gmatch("[^%.]+") do
            if type(node) ~= "table" then return nil end
            node = node[part]
        end
        return node
    end)
    if ok then return value end
    return nil
end

--- The value when it is a plain number that can be added to, else nil (a
--- secret value from inside a dungeon raises when touched).
function Read.Number(value)
    if type(value) ~= "number" then return nil end
    local ok, sum = pcall(function() return value + 0 end)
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
