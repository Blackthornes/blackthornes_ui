-- The XP line along the bar's bottom edge: gold for XP earned, soft blue
-- for rested XP, out of sight at the level cap.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("xpline")

local ns = env.Load()
local XPLine, Bar = ns.XPLine, ns.Bar
suite.check("XPLine loads", type(XPLine) == "table")

local e, r = XPLine.Fill(500, 1000, 200)
suite.check("half earned, rested to 70%", e == 0.5 and math.abs(r - 0.7) < 1e-9, tostring(e) .. " " .. tostring(r))
e, r = XPLine.Fill(900, 1000, 500)
suite.check("rested stops at the end", e == 0.9 and r == 1, tostring(e) .. " " .. tostring(r))
e, r = XPLine.Fill(0, 0, 0)
suite.check("no XP to earn: nothing", e == 0 and r == 0, tostring(e) .. " " .. tostring(r))
e, r = XPLine.Fill(300, 1000, nil)
suite.check("no rested XP: rested ends where earned does", e == 0.3 and r == 0.3, tostring(e) .. " " .. tostring(r))
e, r = XPLine.Fill(1200, 1000, 0)
suite.check("more than the most: full", e == 1 and r == 1, tostring(e) .. " " .. tostring(r))

-- The line on the bar.
local line = XPLine.earned
suite.check("the line is shown below the cap", line and line:IsVisible())
local _, _, trackW = env.Rect(XPLine.track)
local _, _, earnedW = env.Rect(line)
suite.near("earned is half the track", earnedW, trackW * 0.5, 0.01)
local bl, bb = env.Rect(Bar.frame)
local _, lb, _, lh = env.Rect(XPLine.track)
suite.near("the line sits one pixel above the bar's bottom", lb - bb, ns.Glass.Pixel(Bar.frame), 0.01)
suite.near("the line is as tall as the theme says", lh, ns.Theme.sizes.xpLine, 0.01)

env.rested = 200
env.Fire("UPDATE_EXHAUSTION")
env.RunTimers(1)
local rl, _, rw = env.Rect(XPLine.rested)
local el = env.Rect(line)
suite.check("rested is shown", XPLine.rested:IsVisible())
suite.near("rested starts where earned ends", rl, el + earnedW, 0.01)
suite.near("rested is 20% of the track", rw, trackW * 0.2, 0.01)

env.xp = 750
env.Fire("PLAYER_XP_UPDATE", "player")
env.RunTimers(1)
_, _, earnedW = env.Rect(line)
suite.near("more XP grows the line", earnedW, trackW * 0.75, 0.01)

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
