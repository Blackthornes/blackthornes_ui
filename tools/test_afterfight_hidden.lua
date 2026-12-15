-- A calm readout (Equipment's upgrades) that waited out a fight is not read
-- after the fight when the bar was turned off meanwhile: nobody can see it,
-- and the read is costly. The bar reads it again when it shows.
local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("afterfight_hidden")
local reads = 0
local ns = env.Load(nil, { before = function()
    _G.BlackthornesEquipment = {
        L = setmetatable({}, { __index = function(_, k) return k end }),
        UI = { ReadBags = function() reads = reads + 1; return { [1] = { { where = "bags" } } } end },
    }
end })
env.RunTimers(1)
env.inCombat = true
env.Fire("PLAYER_REGEN_DISABLED")
env.Fire("BAG_UPDATE_DELAYED")      -- loot in the fight: the calm readout waits
for _ = 1, 4 do env.RunTimers(0.5) end
-- The bar goes out of sight (Show the Bar off) before the fight ends.
ns.DB().bar.shown = false
ns.Bar:Apply()
reads = 0
env.inCombat = false
env.Fire("PLAYER_REGEN_ENABLED")
for _ = 1, 4 do env.RunTimers(0.5) end
suite.check("nothing is read for a bar nobody can see", reads == 0, reads .. " bag reads")
suite.done()
