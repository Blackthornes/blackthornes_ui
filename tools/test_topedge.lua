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

-- Nothing here ever touches a game frame.
for _, name in ipairs({ "MinimapCluster", "BuffFrame", "PlayerFrame", "TargetFrame", "DebuffFrame", "UIWidgetTopCenterContainerFrame" }) do
    local frame = _G[name]
    local touched = #env.Calls(frame, "Hide") + #env.Calls(frame, "Show") + #env.Calls(frame, "SetPoint")
    suite.check(name .. " is never moved, shown or hidden", touched == 0, touched)
end

suite.done()
