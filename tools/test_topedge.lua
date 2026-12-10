-- Where the bar may sit: the widest stretch of the screen's top edge that no
-- game frame covers.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("topedge")

local ns = env.Load()
local TopEdge = ns.TopEdge
suite.check("TopEdge loads", type(TopEdge) == "table")

local Free = TopEdge.FreeStretch
local l, r = Free(3840, {}, 8, 200)
suite.check("no blockers: the whole edge", l == 0 and r == 3840, tostring(l) .. " " .. tostring(r))

l, r = Free(3840, { { left = 3500, right = 3840 }, { left = 2600, right = 3400 } }, 8, 200)
suite.check("minimap and buffs: up to the buffs less the gap", l == 0 and r == 2592, tostring(l) .. " " .. tostring(r))

l, r = Free(1000, { { left = 450, right = 550 } }, 0, 100)
suite.check("two equal pieces: the left one", l == 0 and r == 450, tostring(l) .. " " .. tostring(r))

l, r = Free(1000, { { left = 100, right = 900 } }, 0, 200)
suite.check("pieces narrower than the least: none", l == nil, tostring(l))

l, r = Free(1000, { { left = 0, right = 150 }, { left = 300, right = 1000 } }, 0, 100)
suite.check("the widest piece wins over the first", l == 150 and r == 300, tostring(l) .. " " .. tostring(r))

l, r = Free(1000, { { left = 200, right = 400 }, { left = 300, right = 600 } }, 0, 100)
suite.check("blockers that overlap", l == 600 and r == 1000, tostring(l) .. " " .. tostring(r))

l, r = Free(1000, { { left = -50, right = 100 } }, 10, 100)
suite.check("a blocker past the screen's left end", l == 110 and r == 1000, tostring(l) .. " " .. tostring(r))

-- Reading the game's frames.
local W, H = env.SCREEN_W, env.SCREEN_H
local band = 30
env.GameFrame("MinimapCluster", W - 200, H - 220, 200, 220)
env.GameFrame("BuffFrame", W - 600, H - 90, 380, 88)
env.GameFrame("PlayerFrame", 20, H - 400, 230, 90) -- lower than the band
local broken = env.GameFrame("TargetFrame", 300, H - 80, 230, 80)
broken.GetRect = function() error("secret") end
local hidden = env.GameFrame("DebuffFrame", 100, H - 40, 300, 40)
hidden._shown = false

local blockers = TopEdge.Blockers(band)
local names = {}
for _, b in ipairs(blockers) do names[#names + 1] = b.name end
table.sort(names)
suite.check("shown frames at the top block", table.concat(names, ",") == "BuffFrame,MinimapCluster", table.concat(names, ","))
local buff
for _, b in ipairs(blockers) do if b.name == "BuffFrame" then buff = b end end
suite.near("a blocker's left is its left", buff and buff.left, W - 600)
suite.near("a blocker's right is its right", buff and buff.right, W - 220)

-- A frame drawn at another scale is read in the screen's units.
local scaled = env.GameFrame("UIWidgetTopCenterContainerFrame", 300, (H - 20) / 2, 100, 10)
scaled._scale = 2
local found
for _, b in ipairs(TopEdge.Blockers(band)) do
    if b.name == "UIWidgetTopCenterContainerFrame" then found = b end
end
suite.check("a scaled frame is read", found ~= nil)
suite.near("a scaled frame's left in screen units", found and found.left, 600)
suite.near("a scaled frame's right in screen units", found and found.right, 800)

-- The game keeps an empty widget holder at the top center, shown but a
-- unit across. In game it cut the bar off at the screen's middle.
scaled._scale = 1
scaled._rect = { W / 2 - 0.5, H - 16, 1, 1 }
local function Named(name)
    for _, b in ipairs(TopEdge.Blockers(band)) do
        if b.name == name then return b end
    end
end
suite.check("an empty widget holder a unit across doesn't block", Named("UIWidgetTopCenterContainerFrame") == nil)
local l2, r2 = Free(W, TopEdge.Blockers(band), TopEdge.GAP, TopEdge.MIN_WIDTH)
suite.near("with only the empty holder at the middle, the bar runs to the buffs", r2, W - 600 - TopEdge.GAP)

scaled._rect = { W / 2 - 100, H - 30, 200, 30 }
scaled.numWidgetsShowing = 0
suite.check("a widget holder showing no widgets doesn't block", Named("UIWidgetTopCenterContainerFrame") == nil)
scaled.numWidgetsShowing = 1
suite.check("a widget holder showing a widget blocks", Named("UIWidgetTopCenterContainerFrame") ~= nil)
scaled.numWidgetsShowing = nil
suite.check("a widget holder that doesn't say blocks by its size", Named("UIWidgetTopCenterContainerFrame") ~= nil)
scaled._shown = false

-- The buff frame can be wider than the buffs it shows. When it lists its
-- buttons, only the shown ones block.
local buffs = _G.BuffFrame
buffs._rect = { W - 1100, H - 90, 880, 88 }
local function Button(left, shown)
    local b = env.GameFrame("TestAuraButton" .. tostring(left), left, H - 40, 30, 30)
    b._shown = shown
    return b
end
buffs.auraFrames = { Button(W - 330, true), Button(W - 295, true), Button(W - 260, true), Button(W - 700, false) }
local bb = Named("BuffFrame")
suite.near("buffs: the leftmost shown buff is the left end", bb and bb.left, W - 330)
suite.near("buffs: the rightmost shown buff is the right end", bb and bb.right, W - 230)
for _, b in ipairs(buffs.auraFrames) do b._shown = false end
suite.check("no buffs shown: the buff frame doesn't block", Named("BuffFrame") == nil)
buffs.auraFrames = { Button(W - 400, true) }
buffs.auraFrames[1].GetRect = function() error("secret") end
bb = Named("BuffFrame")
suite.near("a buff that can't be read: the buff frame's own size", bb and bb.left, W - 1100)
buffs.auraFrames = nil
buffs._rect = { W - 600, H - 90, 380, 88 }

-- Nothing here ever touches a game frame.
for _, name in ipairs({ "MinimapCluster", "BuffFrame", "PlayerFrame", "TargetFrame", "DebuffFrame", "UIWidgetTopCenterContainerFrame" }) do
    local frame = _G[name]
    local touched = #env.Calls(frame, "Hide") + #env.Calls(frame, "Show") + #env.Calls(frame, "SetPoint")
    suite.check(name .. " is never moved, shown or hidden", touched == 0, touched)
end

suite.done()
