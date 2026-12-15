-- The XP line along the bar's bottom edge, on a dark track: gold for XP
-- earned, quests ready to hand in next in a dimmer striped gold (from
-- Farmer, left out without it), the game's rested blue after that, a dark
-- tick every 10%. Out of sight at the level cap.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("xpline")

local readyXP = nil
local ns = env.Load(nil, { before = function()
    _G.BlackthornesFarmer = {
        L = setmetatable({}, { __index = function(_, k) return k end }),
        XP = { Summary = function() return { level = 24, cap = 60, toLevel = 3600, readyXP = readyXP } end },
        TrackerUI = { PerHour = function() return nil end },
    }
end })
local XPLine, Bar, Glass, Z = ns.XPLine, ns.Bar, ns.Glass, ns.Theme.sizes
suite.check("XPLine loads", type(XPLine) == "table")

local function Near(a, b) return math.abs(a - b) < 1e-9 end
local e, q, r = XPLine.Fill(500, 1000, 200)
suite.check("half earned, rested to 70%", e == 0.5 and q == 0.5 and Near(r, 0.7), e .. " " .. q .. " " .. r)
e, q, r = XPLine.Fill(500, 1000, 200, 100)
suite.check("ready to hand in comes before rested", e == 0.5 and Near(q, 0.6) and Near(r, 0.8), e .. " " .. q .. " " .. r)
e, q, r = XPLine.Fill(900, 1000, 500, 300)
suite.check("ready and rested stop at the end", e == 0.9 and q == 1 and r == 1, e .. " " .. q .. " " .. r)
e, q, r = XPLine.Fill(0, 0, 0)
suite.check("no XP to earn: nothing", e == 0 and q == 0 and r == 0)
e, q, r = XPLine.Fill(300, 1000, nil, nil)
suite.check("nothing ready, no rested: both end where earned does", e == 0.3 and q == 0.3 and r == 0.3)
e, q, r = XPLine.Fill(1200, 1000, 0)
suite.check("more than the most: full", e == 1 and q == 1 and r == 1)

-- The line on the bar.
local line = XPLine.earned
suite.check("the line is shown below the cap", line and line:IsVisible())
local _, _, trackW = env.Rect(XPLine.track)
local _, _, earnedW = env.Rect(line)
local px = Glass.Pixel(Bar.frame)
suite.near("earned is half the track", earnedW, trackW * 0.5, px)
suite.near("the track runs to where the bar fades", trackW, select(3, env.Rect(Bar.frame)) - Z.barFade, 0.01)
local bl, bb = env.Rect(Bar.frame)
local _, lb, _, lh = env.Rect(XPLine.track)
suite.near("the track lies along the bar's foot", lb, bb, 0.01)
suite.near("the line is six pixels tall at 4K", lh, Glass.Px(Bar.frame, 6), 0.01)
suite.check("the track is dark", XPLine.track._color and XPLine.track._color[1] == 0 and XPLine.track._color[4] > 0.5)
suite.check("earned runs light gold to deep gold", line._gradient ~= nil)
suite.check("nothing ready: no striped part", not XPLine.ready:IsVisible() and not XPLine.stripes:IsVisible())

-- A dark tick every 10%.
suite.check("nine ticks", #XPLine.ticks == 9 and XPLine.ticks[9]:IsVisible())
local tl, _, tw = env.Rect(XPLine.ticks[3])
local trackL = env.Rect(XPLine.track)
suite.near("a tick at 30%", tl + tw / 2, trackL + trackW * 0.3, px)

-- The bright tip where earned ends.
local tipL, _, tipW = env.Rect(XPLine.tip)
suite.check("the tip shows", XPLine.tip:IsVisible())
suite.near("the tip sits on earned's end", tipL + tipW, trackL + earnedW + px, 0.01)

env.rested = 200
env.Fire("UPDATE_EXHAUSTION")
env.RunTimers(1)
local rl, rb, rw, rh = env.Rect(XPLine.rested)
local el = env.Rect(line)
suite.check("rested is shown", XPLine.rested:IsVisible())
suite.near("rested starts where earned ends", rl, el + earnedW, 0.01)
suite.near("rested is 20% of the track", rw, trackW * 0.2, px)
suite.near("rested keeps a pixel in from the track's foot", rb - lb, px, 0.01)
suite.check("rested is the game's blue", XPLine.rested._color[3] > XPLine.rested._color[1])

-- Quests ready to hand in, from Farmer.
readyXP = 100
env.Fire("QUEST_LOG_UPDATE")
env.RunTimers(1)
local ql, _, qw = env.Rect(XPLine.ready)
suite.check("ready to hand in is shown", XPLine.ready:IsVisible() and XPLine.stripes:IsVisible())
suite.near("it starts where earned ends", ql, el + earnedW, 0.01)
suite.near("it is 10% of the track", qw, trackW * 0.1, px)
suite.check("it is striped", XPLine.stripes._texture and XPLine.stripes._texture:find("stripes") ~= nil)
rl = env.Rect(XPLine.rested)
suite.near("rested comes after it", rl, ql + qw, 0.01)
_G.BlackthornesFarmer = nil
env.Fire("QUEST_LOG_UPDATE")
env.RunTimers(1)
suite.check("without Farmer the striped part is left out", not XPLine.ready:IsVisible())
rl = env.Rect(XPLine.rested)
suite.near("and rested comes straight after earned", rl, el + earnedW, 0.01)

env.xp = 750
env.Fire("PLAYER_XP_UPDATE", "player")
env.RunTimers(1)
_, _, earnedW = env.Rect(line)
suite.near("more XP grows the line", earnedW, trackW * 0.75, px)

-- Out of sight at the cap, when XP is turned off, and when XP can't be read.
env.level = 60
env.Fire("PLAYER_LEVEL_UP", 60)
env.RunTimers(1)
suite.check("at the cap the line is out of sight", not XPLine.track:IsVisible())
env.level = 24
env.Fire("PLAYER_XP_UPDATE", "player")
env.RunTimers(1)
suite.check("below the cap it is back", XPLine.track:IsVisible())

env.xpOff = true
env.Fire("PLAYER_XP_UPDATE", "player")
env.RunTimers(1)
suite.check("XP turned off: out of sight", not XPLine.track:IsVisible())
env.xpOff = false

_G.UnitXP = function() error("secret") end
local ok = pcall(function()
    env.Fire("PLAYER_XP_UPDATE", "player")
    env.RunTimers(1)
end)
suite.check("XP that raises is no error", ok)
suite.check("XP that raises: out of sight", not XPLine.track:IsVisible())

suite.done()
