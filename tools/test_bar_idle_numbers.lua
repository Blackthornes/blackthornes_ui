-- Gold an hour and "Level 25 in 1h 04m" stood still on the bar when nothing
-- was looted and no XP came in. Both fall with every minute: an hour after
-- the last loot the bar still read three times what Farmer itself said.
--
-- Now they are read again when the mouse goes over them, when Farmer draws
-- Kills & Loot again (its timer paused or reset, the panel cleared), and
-- every 10 seconds at most while the player is on the move. Nothing runs
-- while the player stands still.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("bar_idle_numbers")

local start, gold, reads = 0, 100000, 0
local ns = env.Load(nil, { before = function()
    start = env.time
    _G.BlackthornesFarmer = {
        L = setmetatable({}, { __index = function(_, k) return k end }),
        db = { trackerHidden = false },
        UI = {},
        LevelUp = { IsOn = function() return true end },
        TrackerUI = {
            PerHour = function()
                reads = reads + 1
                return gold / math.max(60, env.time - start) * 3600
            end,
            Refresh = function() end,
        },
        XP = { Summary = function()
            return { level = 24, cap = 60, toLevel = 3 * math.max(60, env.time - start) }
        end },
    }
end })
local Readouts = ns.Readouts
local function Bar(key) return env.Plain(Readouts.widgets[key].text._text) end
local function Idle(minutes) for _ = 1, minutes do env.RunTimers(60) end end
local function Over(key) Readouts.widgets[key]:GetScript("OnEnter")(Readouts.widgets[key]) end
local function Away(key) Readouts.widgets[key]:GetScript("OnLeave")(Readouts.widgets[key]) end

env.time = env.time + 1800
env.Fire("LOOT_CLOSED")
env.Fire("PLAYER_XP_UPDATE", "player")
env.RunTimers(1)
suite.check("half an hour in", Bar("farmer.hour") == "19g 97s an hour" and Bar("farmer.level") == "Level 25 in 1h 30m",
    Bar("farmer.hour") .. " | " .. Bar("farmer.level"))

-- Standing still, nothing is read.
reads = 0
Idle(30)
suite.check("standing still reads nothing", reads == 0, reads)

-- The mouse over each one.
Over("farmer.hour")
suite.check("the mouse over gold an hour", Bar("farmer.hour") == "9g 99s an hour", Bar("farmer.hour"))
Away("farmer.hour")
Over("farmer.level")
suite.check("the mouse over the time to the next level", Bar("farmer.level") == "Level 25 in 3h 00m", Bar("farmer.level"))
Away("farmer.level")

-- Farmer draws Kills & Loot again: its timer was reset, say.
start = env.time - 600
BlackthornesFarmer.TrackerUI:Refresh()
env.RunTimers(0.5)
suite.check("Farmer drew it again", Bar("farmer.hour") == "60g 0s an hour" or Bar("farmer.hour") == "59g 95s an hour",
    Bar("farmer.hour"))

-- On the move after a rest: both, and at most once every 10 seconds.
Idle(50)
env.Fire("PLAYER_STARTED_MOVING")
env.RunTimers(10.1)
suite.check("moving: gold an hour", Bar("farmer.hour") == "9g 97s an hour", Bar("farmer.hour"))
suite.check("moving: the time to the next level", Bar("farmer.level") == "Level 25 in 3h 01m", Bar("farmer.level"))
reads = 0
for _ = 1, 40 do
    env.Fire("PLAYER_STARTED_MOVING")
    env.RunTimers(0.5)
end
suite.check("20 seconds of stops and starts: two reads each", reads <= 5, reads)

suite.done()
