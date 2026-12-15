--------------------------------------------------------------------------------
-- Read/Pets.lua: how your pet feels, on the bar.
--
--   pets.pet  "Pet: Happy", for a hunter with a pet out, read as Pets reads
--             it (PetStatus:Read(), in Pets' own words for happy, content
--             and unhappy); a click opens the Pet tab or closes it
--
-- Every call into Pets is here and goes through ns.Read.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local Read, Readouts, Theme = ns.Read, ns.Readouts, ns.Theme

local G = "BlackthornesPets"
local Pets = {}
Read.Pets = Pets

-- The color of each happiness (1 unhappy, 2 content, 3 happy).
local COLORS = { [1] = "bad", [2] = "text", [3] = "good" }

function Pets:Present()
    return type(_G[G]) == "table"
end

--- { happiness = 1|2|3|nil, word = Pets' word for it }
function Pets:Values()
    if not self:Present() then return nil end
    local status = Read.Call(G, "PetStatus.Read")
    local out = {}
    pcall(function()
        if type(status) ~= "table" or not status.exists then return end
        if status.class and status.class ~= "HUNTER" then return end
        local happiness = Read.Number(status.happiness)
        local names = Read.Field(G, "PetStatus.HAPPINESS")
        local entry = happiness and type(names) == "table" and names[happiness]
        if type(entry) == "table" and type(entry.name) == "string" then
            out.happiness, out.word = happiness, entry.name
        end
    end)
    return out
end

function Pets:Windows()
    if not self:Present() then return {} end
    local list = {}
    local tabs = Read.Call(G, "PetsTabs.Tabs")
    if type(tabs) ~= "table" then return list end
    for _, tab in ipairs(tabs) do
        if type(tab) == "table" and tab.key ~= "settings" and type(tab.text) == "string" then
            local key = tab.key
            list[#list + 1] = { label = tab.text, open = function() Read.Call(G, "PetsTabs.Open", key) end }
        end
    end
    return list
end

Readouts.Register({
    key = "pets.pet", group = "pets", order = 1,
    label = L["Pet:"],
    read = function()
        local v = Pets:Values()
        if not (v and v.happiness) then return nil end
        return L.Format("Pet: %s", Theme.Paint(COLORS[v.happiness] or "text", v.word))
    end,
    hover = function() return Read.Words(G, "Pet") end,
    click = function() Read.Call(G, "PetsTabs.Toggle") end,
    -- The Pets window shown now, of whichever tab.
    window = function()
        local _, window = Read.Call(G, "PetsTabs.Current")
        if type(window) ~= "table" then return nil end
        if type(window.IsVisible) == "function" then return window end
        return type(window.frame) == "table" and window.frame or nil
    end,
    events = { "UNIT_PET", "UNIT_HAPPINESS", "PET_UI_UPDATE" },
})
