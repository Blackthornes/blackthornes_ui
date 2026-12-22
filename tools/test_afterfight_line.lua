-- A calm readout (Equipment's upgrades) that first shows after a fight came
-- without its gold line while its window was open: AfterFight read it and
-- placed it, but never looked at which windows are open. The line came with
-- the next loot.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("afterfight_line")

local page, ready
local ns = env.Load(nil, { before = function()
    _G.UnitGUID = function(unit) return unit == "player" and "Player-1-0001" or nil end
    page = CreateFrame("Frame", nil, UIParent)
    page:Show()
    _G.BlackthornesEquipment = {
        L = setmetatable({}, { __index = function(_, k) return k end }),
        MyGear = { page = page },
        UI = { ReadBags = function() return ready and { [1] = { { where = "bags" } } } or {} end },
    }
end })
local function Wait() for _ = 1, 6 do env.RunTimers(0.5) end end
local function Widget() return ns.Readouts.widgets["equipment.upgrades"] end
Wait()
suite.check("no upgrades: no readout", not (Widget() and Widget():IsVisible()))

env.inCombat = true
env.Fire("PLAYER_REGEN_DISABLED")
ready = true
env.Fire("BAG_UPDATE_DELAYED")
Wait()
suite.check("an upgrade looted in the fight waits", not (Widget() and Widget():IsVisible()))

env.inCombat = false
env.Fire("PLAYER_REGEN_ENABLED")
Wait()
suite.check("after the fight it shows", Widget():IsVisible())
suite.check("with the gold line, My Gear being open", Widget().open == true)

suite.done()
