-- The game's Classic layout (Edit Mode) puts the player frame and the target
-- frame at the top left. The target frame shows only while something is
-- targeted. The bar is fitted at login with no target, so it runs over the
-- spot where the target frame comes up. When the player picks a target, the
-- bar should step aside, as it does for the buffs.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("bar_target")

local W, H = env.SCREEN_W, env.SCREEN_H
local game = {}
local ns = env.Load(nil, {
    before = function()
        game.minimap = env.GameFrame("MinimapCluster", W - 200, H - 220, 200, 220)
        game.buffs = env.GameFrame("BuffFrame", W - 600, H - 90, 380, 88)
        -- Classic layout: both unit frames along the top left.
        game.player = env.GameFrame("PlayerFrame", 0, H - 104, 232, 100)
        game.target = env.GameFrame("TargetFrame", 250, H - 104, 232, 100)
        game.target._shown = false   -- nothing targeted at login
    end,
})
local Bar, TopEdge = ns.Bar, ns.TopEdge
local frame = Bar.frame

local function Edges()
    local l, _, w = env.Rect(frame)
    return l, l + w
end

local left, right = Edges()
suite.check("at login the bar starts after the player frame", math.abs(left - (232 + TopEdge.GAP)) < 0.01, left)

-- The player targets a mob: the game shows the target frame and says so.
game.target._shown = true
env.Fire("PLAYER_TARGET_CHANGED")
env.RunTimers(1)
left, right = Edges()
local overlap = left < 250 + 232 and right > 250
suite.check("with a target up, the bar no longer runs over the target frame", not overlap,
    ("bar %.0f..%.0f, target frame 250..482"):format(left, right))

suite.done()
