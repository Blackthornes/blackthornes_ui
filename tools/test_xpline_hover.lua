-- The hover on the XP line: the level, the XP, the rested XP, and the
-- quests ready to hand in when there are some. The line lets every click
-- through, and the readouts over it keep their own room.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("xpline_hover")

local readyXP = nil
local ns = env.Load(nil, { before = function()
    _G.BlackthornesFarmer = {
        L = setmetatable({}, { __index = function(_, k) return k end }),
        XP = { Summary = function() return { level = 24, cap = 60, toLevel = 3600, readyXP = readyXP } end },
        TrackerUI = { PerHour = function() return nil end },
    }
end })
local XPLine, Bar, Theme = ns.XPLine, ns.Bar, ns.Theme
local tip = _G.GameTooltip
local hit = XPLine.hit
local function Enter() hit:GetScript("OnEnter")(hit) end
local function Leave() hit:GetScript("OnLeave")(hit) end
local function Lines()
    local out = {}
    for i, line in ipairs(tip._lines) do out[i] = env.Plain(line) end
    return table.concat(out, " | ")
end
local function Update()
    env.Fire("PLAYER_XP_UPDATE", "player")
    env.RunTimers(1)
end

env.level, env.xp, env.xpMax, env.rested = 24, 6000, 28500, 4200
Update()

-- Where it hears the mouse.
suite.check("the line hears the mouse", hit and hit:IsVisible() and hit._mouseMotion == true)
suite.check("and lets clicks through", hit._mouseClick == false)
env.Layout()
local _, lineBottom, _, lineHeight = env.Rect(XPLine.track)
local left, bottom, width, height = env.Rect(hit)
suite.check("a little past the line, above and below", bottom < lineBottom and bottom + height > lineBottom + lineHeight)
suite.check("but well short of the words", bottom + height < lineBottom + ns.Theme.sizes.bar / 3)
local widget
for _, w in pairs(ns.Readouts.widgets) do if w:IsShown() then widget = w end end
suite.check("over the readouts", widget == nil or hit:GetFrameLevel() > widget:GetFrameLevel())

-- What it says.
Enter()
suite.check("level, XP and rested", tip:IsOwned(hit) and Lines() == "Level 24 | XP: 6,000 of 28,500 | Rested: 4,200", Lines())
Leave()
suite.check("gone when the mouse leaves", not tip:IsOwned(hit) or not tip:IsShown())
env.rested = nil
env.Fire("UPDATE_EXHAUSTION")
env.RunTimers(1)
suite.check("nothing shows by itself", not tip:IsShown())
Enter()
suite.check("no rested XP: no line for it", Lines() == "Level 24 | XP: 6,000 of 28,500", Lines())
readyXP = 1350
env.Fire("QUEST_LOG_UPDATE")
env.RunTimers(1)
suite.check("a quest ready to hand in joins while you look",
    Lines() == "Level 24 | XP: 6,000 of 28,500 | Quests to Hand In: 1,350", Lines())
env.xp = 6400
Update()
suite.check("and XP keeps up", Lines():find("6,400 of 28,500", 1, true) ~= nil, Lines())

-- Another tip in the meantime is left alone.
tip:SetOwner(_G.UIParent)
tip:SetText("Something else")
Update()
suite.check("another tip is left alone", Lines() == "Something else", Lines())
Leave()
suite.check("also when the mouse leaves", Lines() == "Something else")

-- Out of sight with the line, and quiet when XP can't be read.
Enter()
env.xpOff = true
Update()
suite.check("no line: no hover", not hit:IsVisible() and not tip:IsShown())
env.xpOff = false
Update()
suite.check("back with the line", hit:IsVisible())
_G.UnitXP = function() error("secret") end
suite.check("XP that raises: no tip, no error", pcall(Enter) and not tip:IsShown())

suite.done()
