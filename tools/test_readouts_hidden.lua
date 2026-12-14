-- With "Show the Bar:" off, nothing on the bar can be seen, yet every
-- readout is still read on its events. The calm one, Equipment's upgrades,
-- runs Equipment's UI:ReadBags (a judge of every bag item against the gear
-- worn, and of the alts' spare gear) on every BAG_UPDATE_DELAYED: each loot
-- while farming. CLAUDE.md: "Skip hidden frames."

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("readouts_hidden")

local reads = 0
local ns = env.Load(nil, { before = function()
    _G.BlackthornesEquipment = {
        L = setmetatable({}, { __index = function(_, k) return k end }),
        UI = { ReadBags = function() reads = reads + 1; return { [1] = { { where = "bags" } } } end },
    }
end })

-- The player turns the bar off.
ns.DB().bar.shown = false
ns.Bar:Apply()
suite.check("the bar is out of sight", not ns.Bar.frame:IsShown())

reads = 0
for _ = 1, 5 do
    env.Fire("BAG_UPDATE_DELAYED")   -- five loots
    env.RunTimers(1)
end
suite.check("nothing is read for a bar nobody can see", reads == 0, reads .. " bag reads")

suite.done()
