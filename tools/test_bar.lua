-- The bar sits along the top of the screen, up to the game's frames there,
-- and follows them when they move. It never touches a game frame.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("bar")

local W, H = env.SCREEN_W, env.SCREEN_H
local game = {}
local ns = env.Load(nil, {
    before = function()
        game.minimap = env.GameFrame("MinimapCluster", W - 200, H - 220, 200, 220)
        game.buffs = env.GameFrame("BuffFrame", W - 600, H - 90, 380, 88)
        game.player = env.GameFrame("PlayerFrame", 20, H - 400, 230, 90)
    end,
})
local Bar, Theme, TopEdge = ns.Bar, ns.Theme, ns.TopEdge
local Z = Theme.sizes
suite.check("the bar is built at login", Bar and Bar.frame ~= nil)

local frame = Bar.frame
local function Edges()
    local l, b, w, h = env.Rect(frame)
    return l, l + w, b + h, h
end

local left, right, top, height = Edges()
suite.check("the bar is shown", frame:IsVisible())
suite.near("the bar's top is the screen's top", top, H)
suite.near("the bar is as tall as the theme says", height, Z.bar)
suite.near("the bar starts at the left end", left, 0)
suite.near("the bar stops a gap before the buffs", right, W - 600 - TopEdge.GAP)

-- The emblem sits at the left end, the readouts' strip right of it.
local el, eb, ew = env.Rect(Bar.emblem)
suite.near("the emblem is at the left end", el, 0)
suite.near("the emblem's cell is square", ew, Z.emblemCell)
local sl, _, sw = env.Rect(Bar.strip)
suite.near("the strip starts after the emblem", sl, Z.emblemCell)
suite.check("the strip stops before the bar's fading end", sl + sw <= right - Z.barFade + 0.01, (sl + sw) .. " vs " .. (right - Z.barFade))

-- Moving the buffs (Edit Mode) moves the bar's end, once per burst.
local reads = 0
local real = TopEdge.Blockers
TopEdge.Blockers = function(...) reads = reads + 1; return real(...) end
game.buffs._rect = { W - 900, H - 90, 380, 88 }
env.Fire("EDIT_MODE_LAYOUTS_UPDATED")
env.Fire("EDIT_MODE_LAYOUTS_UPDATED")
env.Fire("EDIT_MODE_LAYOUTS_UPDATED")
env.RunTimers(1)
suite.check("three events fit once", reads == 1, reads)
left, right = Edges()
suite.near("the bar follows the buffs", right, W - 900 - TopEdge.GAP)

-- A scale change fits it again.
game.buffs._rect = { W - 700, H - 90, 380, 88 }
env.Fire("UI_SCALE_CHANGED")
env.RunTimers(1)
left, right = Edges()
suite.near("a new UI scale fits the bar again", right, W - 700 - TopEdge.GAP)

-- More buffs (the buff frame grows) fit it again.
game.buffs._rect = { W - 800, H - 90, 580, 88 }
env.Fire("UNIT_AURA", "player")
env.RunTimers(1)
left, right = Edges()
suite.near("a growing buff frame fits the bar again", right, W - 800 - TopEdge.GAP)
reads = 0
env.Fire("UNIT_AURA", "target")
env.RunTimers(1)
suite.check("another unit's auras don't fit the bar", reads == 0, reads)
-- The game is not even asked for them: a raid sends hundreds a second.
local all = 0
for frame in pairs(env.EventFrames()) do
    if frame._events.UNIT_AURA == true then all = all + 1 end
end
suite.check("only the player's own are heard", all == 0, all)
TopEdge.Blockers = real

-- With no room at the top, the bar waits out of sight.
game.wide = env.GameFrame("UIWidgetTopCenterContainerFrame", 100, H - 20, W - 200, 20)
env.Fire("EDIT_MODE_LAYOUTS_UPDATED")
env.RunTimers(1)
suite.check("no room: the bar is out of sight", not frame:IsVisible())
game.wide._shown = false
env.Fire("EDIT_MODE_LAYOUTS_UPDATED")
env.RunTimers(1)
suite.check("room again: the bar is back", frame:IsVisible())

-- A widget showing up at the top center (a zone event's bar) fits it again.
game.wide._shown = true
game.wide.numWidgetsShowing = 0
env.Fire("EDIT_MODE_LAYOUTS_UPDATED")
env.RunTimers(1)
suite.check("an empty widget holder leaves the bar shown", frame:IsVisible())
game.wide.numWidgetsShowing = 1
env.Fire("UPDATE_UI_WIDGET", {})
env.RunTimers(1)
suite.check("a widget shown at the top fits the bar again", not frame:IsVisible())
game.wide.numWidgetsShowing = 0
env.Fire("UPDATE_ALL_UI_WIDGETS")
env.RunTimers(1)
suite.check("all widgets gone: the bar is back", frame:IsVisible())
game.wide._shown = false
env.Fire("EDIT_MODE_LAYOUTS_UPDATED")
env.RunTimers(1)

-- The Show the Bar switch.
ns.DB().bar.shown = false
Bar:Apply()
suite.check("switched off: the bar is out of sight", not frame:IsVisible())
env.Fire("EDIT_MODE_LAYOUTS_UPDATED")
env.RunTimers(1)
suite.check("a fit doesn't bring a switched-off bar back", not frame:IsVisible())
ns.DB().bar.shown = true
Bar:Apply()
suite.check("switched on: the bar is back", frame:IsVisible())

-- The bar's look (2026-12-15): smoke glass with a faint grain and a sheen,
-- a dark line under it, the XP line's track below that, a soft end. No
-- gold edge along the bottom.
local Z, C = ns.Theme.sizes, ns.Theme.colors
suite.check("the body is a gradient", Bar.body and Bar.body._gradient ~= nil)
suite.check("no gold edge along the bottom", Bar.edge == nil)
local fade = Bar.fade and Bar.fade[1]
suite.check("the right end fades out on the fading texture", fade and fade._texture and fade._texture:find("fade_right") ~= nil, fade and fade._texture)
suite.check("the fade keeps the glass colors", fade and fade._gradient ~= nil)
local fadeL, _, fadeW = env.Rect(fade)
local bodyL, bodyB, bodyW, bodyH = env.Rect(Bar.body)
local barL, barB, barW, barH = env.Rect(frame)
suite.near("the fade starts where the body ends", fadeL, bodyL + bodyW, 0.01)
suite.near("the fade runs to the bar's end", fadeL + fadeW, barL + barW, 0.01)
suite.near("the fade is as wide as the theme says", fadeW, Z.barFade, 0.01)
suite.near("the glass stops above the dark line and the XP line", bodyH, Z.barBody, 0.01)
local base = Bar.base and Bar.base[1]
local baseL, baseB, baseW, baseH = env.Rect(base)
suite.near("a dark line lies under the glass", baseB + baseH, bodyB, 0.01)
suite.near("the dark line is two pixels at 4K", baseH, ns.Glass.Px(frame, 2), 0.01)
suite.check("the dark line is dark", base._color and base._color[1] == 0 and base._color[4] == C.barBase[4])
suite.check("the dark line fades out too", Bar.base[2]._texture and Bar.base[2]._texture:find("fade_right") ~= nil)
local grain = Bar.grain and Bar.grain[1]
suite.check("a faint grain lies over the glass", grain and grain._texture and grain._texture:find("grain") ~= nil and grain._wrap ~= nil)
local grainL, _, grainW, grainH = env.Rect(grain)
suite.near("the grain covers the glass", grainW, bodyW, 0.01)
suite.near("the grain stops with the glass", grainH, bodyH, 0.01)
local unit = ns.Glass.Pixel(frame) * 128
suite.check("the grain is one texel to a screen pixel", grain._texCoord and math.abs(grain._texCoord[2] - grainW / unit) < 1e-6)
suite.check("the fading grain runs on from the body's", Bar.grain[2]._texCoord and math.abs(Bar.grain[2]._texCoord[1] - grain._texCoord[2]) < 1e-6)
local _, _, _, sheenH = env.Rect(Bar.sheen)
suite.near("the sheen is as tall as the theme says", sheenH, Z.barSheen, 0.01)

-- Nothing here ever touches a game frame.
for key, gameFrame in pairs(game) do
    local touched = #env.Calls(gameFrame, "Hide") + #env.Calls(gameFrame, "Show") + #env.Calls(gameFrame, "SetPoint")
    suite.check(key .. " is never moved, shown or hidden", touched == 0, touched)
end

suite.done()
