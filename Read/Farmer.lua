--------------------------------------------------------------------------------
-- Read/Farmer.lua: Farmer's numbers on the bar.
--
--   farmer.hour   gold an hour (TrackerUI:PerHour(), nil until the session
--                 has run a few minutes, when it says Farmer's own "Kills &
--                 Loot"); always first, and a click shows or hides Kills &
--                 Loot as Farmer's own switch does
--   farmer.ranks  Farmer's own word "Rankings"; a click opens that tab
--   farmer.level  "Level 25 in 1h 04m" (XP:Summary(): level, cap, toLevel
--                 in seconds), hidden at the cap; a click opens Grind to 60
--
-- The bar's XP line reads Farmer:ReadyXP() (XP:Summary().readyXP): the XP
-- from quests ready to hand in.
--
-- Every call into Farmer is here and goes through ns.Read, inside a pcall.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local Read, Readouts, Glass, Theme = ns.Read, ns.Readouts, ns.Glass, ns.Theme

local G = "BlackthornesFarmer"
local Farmer = {}
Read.Farmer = Farmer

local function F() return _G[G] end

function Farmer:Present()
    return type(F()) == "table"
end

-- Each number asked for on its own: a readout asks only for what it shows.
local function PerHour()
    local perHour = Read.Number((Read.Call(G, "TrackerUI.PerHour")))
    return perHour and perHour >= 0 and math.floor(perHour) or nil
end

-- The next level and the seconds to it, or nil.
local function NextLevel()
    local summary = Read.Call(G, "XP.Summary")
    local nextLevel, seconds
    pcall(function()
        if type(summary) ~= "table" then return end
        local level = Read.Number(summary.level)
        local cap = Read.Number(summary.cap) or 60
        local toLevel = Read.Number(summary.toLevel)
        if level and level < cap and toLevel and toLevel > 0 then
            nextLevel, seconds = level + 1, toLevel
        end
    end)
    return nextLevel, seconds
end

--- { perHour = copper|nil, nextLevel = n|nil, toLevelSeconds = n|nil }
function Farmer:Values()
    if not self:Present() then return nil end
    local nextLevel, seconds = NextLevel()
    return { perHour = PerHour(), nextLevel = nextLevel, toLevelSeconds = seconds }
end

--- XP from quests ready to hand in, or nil.
function Farmer:ReadyXP()
    if not self:Present() then return nil end
    local summary = Read.Call(G, "XP.Summary")
    local ready
    pcall(function()
        if type(summary) == "table" then ready = Read.Number(summary.readyXP) end
    end)
    if ready and ready > 0 then return ready end
    return nil
end

local function Words(key) return Read.Words(G, key) end

--- Shows Kills & Loot, or hides it, as Farmer's own switch does.
function Farmer:ToggleKillsAndLoot()
    local f = F()
    if not f then return end
    local hidden = Read.Field(G, "db.trackerHidden") == true
    Read.Call(G, "SettingsUI.SetTrackerShown", hidden)
end

--- Opens Farmer's window on a tab.
function Farmer:OpenTab(tab)
    if not self:Present() then return end
    Read.Call(G, "UI.Show")
    Read.Call(G, "UI.ShowTab", tab)
end

--- Opens the Grind tab on Grind to 60 (when that's switched on in Farmer).
function Farmer:OpenGrindTo60()
    if not self:Present() then return end
    if Read.Call(G, "LevelUp.IsOn") then
        Read.Call(G, "Grinding.SetGives", "levelup")
    end
    self:OpenTab("grind")
end

function Farmer:Windows()
    if not self:Present() then return {} end
    local list = {}
    local function Add(label, open) list[#list + 1] = { label = label, open = open } end
    local function Tab(key) return function() Farmer:OpenTab(key) end end
    Add(Words("Search"), Tab("search"))
    Add(Words("Rankings"), Tab("rankings"))
    Add(Words("Grind"), Tab("grind"))
    if Read.Call(G, "SavedFarms.On") then Add(Words("Farms"), Tab("farms")) end
    Add(Words("Stats"), Tab("stats"))
    if Read.Call(G, "ZoneBoard.IsOn") and Read.Field(G, "ZoneBoardUI") then
        Add(Words("Zone Board"), function() Read.Call(G, "ZoneBoardUI.Toggle") end)
    end
    Add(Words("Kills & Loot"), function() Farmer:ToggleKillsAndLoot() end)
    if Read.Field(G, "FishingPanel") then
        Add(Words("Fishing"), function() Read.Call(G, "FishingPanel.Toggle") end)
    end
    return list
end

-- "%s an hour" with the coins in their colors; the words keep the bar's.
local function AnHour(copper)
    -- With gold to show, copper only makes the number longer.
    if copper >= 10000 then copper = math.floor(copper / 100) * 100 end
    local coins = Glass.Coins(copper)
    if not coins then return nil end
    return Readouts.Format("%s an hour", coins)
end

local function White(words)
    return type(words) == "string" and Theme.Paint("text", words) or nil
end

Readouts.Register({
    key = "farmer.hour", group = "farmer", order = 1,
    label = L["Kills & Loot:"],
    read = function()
        if not Farmer:Present() then return nil end
        local perHour = PerHour()
        return perHour and AnHour(perHour) or White(Words("Kills & Loot"))
    end,
    window = function() return Read.Field(G, "TrackerUI.frame") end,
    hover = function() return Words("Kills & Loot") end,
    click = function() Farmer:ToggleKillsAndLoot() end,
    clock = true,
    events = { "LOOT_CLOSED", "CHAT_MSG_MONEY", "CHAT_MSG_LOOT" },
})

Readouts.Register({
    key = "farmer.ranks", group = "farmer", order = 2,
    label = L["Rankings:"],
    read = function()
        if not Farmer:Present() then return nil end
        return White(Words("Rankings"))
    end,
    window = function() return Read.Field(G, "UI.rankingsView") end,
    click = function() Farmer:OpenTab("rankings") end,
})

Readouts.Register({
    key = "farmer.level", group = "farmer", order = 3,
    label = L["Grind to 60:"],
    read = function()
        if not Farmer:Present() then return nil end
        local nextLevel, seconds = NextLevel()
        if not nextLevel then return nil end
        local time = ns.Duration(seconds)
        return time and Readouts.Format("Level %d in %s", nextLevel, Theme.Paint("text", time)) or nil
    end,
    window = function() return Read.Field(G, "UI.grindView") end,
    hover = function() return Words("Grind to 60") end,
    click = function() Farmer:OpenGrindTo60() end,
    clock = true,
    events = { "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP" },
})

-- Both numbers fall with every minute nothing is looted or killed, with no
-- game event. They are read again when the mouse goes over them (clock,
-- above), when the player moves, 10 seconds apart at most, and when Farmer
-- draws Kills & Loot again: its timer paused or reset, the panel cleared.
ns.RegisterEvent("PLAYER_STARTED_MOVING", function()
    ns.Coalesce("farmer.clock", 10, function()
        Readouts:Refresh("farmer.hour")
        Readouts:Refresh("farmer.level")
    end)
end)

local heard = false
local function HearFarmer()
    if heard then return end
    local panel = Read.Field(G, "TrackerUI")
    local hook = rawget(_G, "hooksecurefunc")
    if type(panel) ~= "table" or type(panel.Refresh) ~= "function" or type(hook) ~= "function" then return end
    heard = pcall(hook, panel, "Refresh", function() Readouts:RefreshSoon("farmer.hour") end)
end
ns.RegisterEvent("PLAYER_LOGIN", HearFarmer)
ns.RegisterEvent("ADDON_LOADED", HearFarmer)
