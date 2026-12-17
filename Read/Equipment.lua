--------------------------------------------------------------------------------
-- Read/Equipment.lua: Equipment's number on the bar.
--
--   equipment.upgrades  "1 upgrade": slots with better gear in your bags
--                       (UI:ReadBags(), the list Equipment keeps for My
--                       Gear's Ready Now card), never read in a fight; a
--                       click opens My Gear, where Put It On is
--
-- And what our auction house's Buy tab reads (Upgrades Only):
--   Equipment:CanJudge()       can Equipment say what is an upgrade?
--   Equipment:IsUpgrade(item)  Compare:IsUpgrade(item): true for gear this
--                              character can wear now that beats what is
--                              worn (the green arrow in the bags), by item
--                              ID or link; nil when Equipment can't say
--
-- Every call into Equipment is here and goes through ns.Read.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local Read, Readouts, Theme = ns.Read, ns.Readouts, ns.Theme

local G = "BlackthornesEquipment"
local Equipment = {}
Read.Equipment = Equipment

function Equipment:Present()
    return type(_G[G]) == "table"
end

--- { upgrades = n|nil }
function Equipment:Values()
    if not self:Present() then return nil end
    local owned = Read.Call(G, "UI.ReadBags")
    local ok, count = pcall(function()
        if type(owned) ~= "table" then return nil end
        local n = 0
        for _, list in pairs(owned) do
            if type(list) == "table" and type(list[1]) == "table" and list[1].where == "bags" then n = n + 1 end
        end
        return n
    end)
    return { upgrades = ok and count or nil }
end

--- Can Equipment say what is an upgrade? (Its Compare:IsUpgrade, which
--- Tradeskills' green arrow asks too.)
function Equipment:CanJudge()
    if not self:Present() then return false end
    return type(Read.Field(G, "Compare.IsUpgrade")) == "function"
end

--- Is `item` (an item ID or link) gear this character can wear now that
--- beats what is worn? True or false, or nil when Equipment can't say.
function Equipment:IsUpgrade(item)
    if not self:CanJudge() then return nil end
    return Read.Call(G, "Compare.IsUpgrade", item) == true
end

local function Words(key) return Read.Words(G, key) end

function Equipment:Open(key)
    Read.Call(G, "GearWindow.Open", key)
end

function Equipment:Windows()
    if not self:Present() then return {} end
    local list = {}
    for _, page in ipairs({
        { "gear", "My Gear" }, { "find", "Find Upgrades" }, { "quest", "Upgrade Quest" },
        { "instances", "Dungeons" }, { "training", "Training" },
    }) do
        local key = page[1]
        list[#list + 1] = { label = Words(page[2]), open = function() Equipment:Open(key) end }
    end
    return list
end

Readouts.Register({
    key = "equipment.upgrades", group = "equipment", order = 1, calm = true,
    label = L["My Gear:"],
    read = function()
        local v = Equipment:Values()
        local n = v and v.upgrades
        if not n or n <= 0 then return nil end
        if n == 1 then return Readouts.Number(L["1 upgrade"], "good") end
        return Readouts.Format("%d upgrades", Theme.Paint("good", n))
    end,
    window = function() return Read.Field(G, "MyGear.page") end,
    hover = function() return Words("My Gear") end,
    click = function() Equipment:Open("gear") end,
    events = { "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "ACTIVE_TALENT_GROUP_CHANGED" },
})
