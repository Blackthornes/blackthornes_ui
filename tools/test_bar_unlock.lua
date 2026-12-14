-- Unlock Bar: off to start. On, the bar can be dragged anywhere and made
-- longer or shorter by its right edge; where it was left is kept, and
-- "Bar Location: Set Default" puts it back along the top. The lock gem (or
-- the switch) locks it again. While unlocked the numbers take no clicks.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("bar unlock")

local W, H = env.SCREEN_W, env.SCREEN_H
local game = {}
local function Before()
    -- Only this suite's game frames at the top (suites share one Lua state).
    for _, name in ipairs({ "BuffFrame", "DebuffFrame", "MinimapCluster", "PlayerFrame", "TargetFrame",
        "UIWidgetTopCenterContainerFrame", "UIWidgetPowerBarContainerFrame" }) do
        _G[name] = nil
    end
    _G.BlackthornesFarmer = {
        L = setmetatable({}, { __index = function(_, k) return k end }),
        TrackerUI = { PerHour = function() return 193000 end },
        XP = { Summary = function() return { level = 24, cap = 60, toLevel = 3840 } end },
    }
    game.minimap = env.GameFrame("MinimapCluster", W - 200, H - 220, 200, 220)
    game.buffs = env.GameFrame("BuffFrame", W - 600, H - 90, 380, 88)
end
local ns = env.Load(nil, { before = Before })
local Bar, Menu, Settings, Theme = ns.Bar, ns.Menu, ns.Settings, ns.Theme
local Z = Theme.sizes
local db = ns.DB()
local frame = Bar.frame

local function Edges(f)
    local l, b, w, h = env.Rect(f or frame)
    return l, l + w, b + h, b, w
end

-- Off to start: the bar fits along the top, as before.
suite.check("Unlock Bar starts off", db.bar.unlocked == false and Bar.Unlocked() == false)
suite.check("no spot to start", db.bar.spot == nil and db.bar.width == nil)
suite.check("no unlocked look", not (Bar.mover and Bar.mover:IsVisible()))
suite.check("the bar can't be moved", not frame:IsMovable())
local left, right, top = Edges()
suite.near("it sits at the left end", left, 0)
suite.near("its top is the screen's top", top, H)
Bar:StartDrag()
suite.check("a drag does nothing while locked", not frame._moving and not Bar.dragging)

-- Unlocked: the gold look, the lock gem and the grip, over the whole bar.
Menu:Open()
suite.check("the emblem menu is open", Menu.frame:IsVisible())
Bar:SetUnlocked(true)
local mover = Bar.mover
suite.check("unlocking saves it", db.bar.unlocked == true)
suite.check("the unlocked look shows", mover and mover:IsVisible())
suite.check("the menu closes", not Menu.frame:IsVisible())
suite.check("the bar can be moved", frame:IsMovable())
suite.check("and stays on the screen", frame._clamped == true)
local ml, mr, mt, mb = Edges(mover)
local bl, br, bt, bb = Edges()
suite.check("the look covers the whole bar", math.abs(ml - bl) < 0.01 and math.abs(mr - br) < 0.01
    and math.abs(mt - bt) < 0.01 and math.abs(mb - bb) < 0.01)
suite.check("it sits over the emblem and the numbers",
    mover:GetFrameLevel() > (Bar.emblem:GetFrameLevel() or 0) and mover:GetFrameLevel() > (Bar.strip:GetFrameLevel() or 0))
suite.check("and takes their clicks", mover:IsMouseEnabled())
suite.check("a gold line runs round it", #mover.edges == 4)
suite.check("the lock gem shows", Bar.lock:IsVisible())
local lockL, lockR = Edges(Bar.lock)
suite.near("the lock sits where the mockup puts it", (lockL + lockR) / 2, br - Z.lockGemRight - Z.gem / 2)
local gl, gr = Edges(Bar.grip)
suite.near("the grip is on the right edge", gr, br)
suite.near("as wide as the theme says", gr - gl, Z.gripWidth)
suite.check("with three ribs", #Bar.grip.ribs == 3)

-- Hovers, in the approved words, open under a bar at the top.
local anchors = {}
local tip = _G.GameTooltip
local realOwner = tip.SetOwner
tip.SetOwner = function(self, owner, anchor) anchors[#anchors + 1] = anchor; return realOwner(self, owner, anchor) end
Bar.lock:GetScript("OnEnter")(Bar.lock)
suite.check("the lock's hover", tip._lines[1] == "Click to lock it in place.", tip._lines[1])
suite.check("opens under the bar", anchors[#anchors] == "ANCHOR_BOTTOM", anchors[#anchors])
Bar.lock:GetScript("OnLeave")(Bar.lock)
Bar.grip:GetScript("OnEnter")(Bar.grip)
suite.check("the grip's hover", tip._lines[1] == "Drag to make it longer or shorter.", tip._lines[1])
Bar.grip:GetScript("OnLeave")(Bar.grip)

-- A drag: the game moves the bar while the mouse is held; where it was let
-- go is kept.
mover:GetScript("OnDragStart")(mover)
suite.check("a drag moves the bar", frame._moving == true)
frame:ClearAllPoints()
frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -400)
-- Nothing places it mid-drag, even when the game's frames move.
game.buffs._rect = { W - 900, H - 90, 380, 88 }
env.Fire("EDIT_MODE_LAYOUTS_UPDATED")
env.RunTimers(1)
left, right, top = Edges()
suite.near("nothing places it mid-drag", left, 300)
suite.near("nor lifts it", top, H - 400)
suite.check("and nothing is kept before the drop", db.bar.spot == nil)
game.buffs._rect = { W - 600, H - 90, 380, 88 }
mover:GetScript("OnDragStop")(mover)
suite.check("let go, it stops", not frame._moving and not Bar.dragging)
local spot = db.bar.spot
suite.check("where it was left is kept", spot and spot[1] == "TOPLEFT" and spot[2] == "TOPLEFT"
    and spot[3] == 300 and spot[4] == -400,
    spot and table.concat({ tostring(spot[1]), tostring(spot[2]), tostring(spot[3]), tostring(spot[4]) }, " "))
local width = db.bar.width
suite.check("with its length", type(width) == "number" and width > 0)
left, right, top = Edges()
suite.near("the bar is there", left, 300)
suite.near("at that height", top, H - 400)

-- The game's frames at the top no longer move it.
game.buffs._rect = { W - 1200, H - 90, 380, 88 }
env.Fire("EDIT_MODE_LAYOUTS_UPDATED")
env.Fire("PLAYER_TARGET_CHANGED")
env.RunTimers(1)
left, right, top = Edges()
suite.near("Edit Mode leaves it where it was", left, 300)
suite.near("at its length", right - left, width)
suite.near("and height", top, H - 400)
-- A top edge with no room doesn't hide a bar left elsewhere.
game.buffs._rect = { 0, H - 90, W, 88 }
env.Fire("UNIT_AURA", "player")
env.RunTimers(1)
suite.check("a full top edge doesn't hide it", frame:IsVisible())
game.buffs._rect = { W - 600, H - 90, 380, 88 }
-- Show the Bar still hides it.
db.bar.shown = false
Bar:Apply()
suite.check("Show the Bar off still hides it", not frame:IsVisible())
db.bar.shown = true
Bar:Apply()

-- The grip: held, the bar's length follows the mouse; let go, it is kept.
env.cursorX = 1000
Bar.grip:GetScript("OnMouseDown")(Bar.grip, "LeftButton")
suite.check("held, the grip sizes the bar", Bar.sizing ~= nil and Bar.grip:GetScript("OnUpdate") ~= nil)
env.cursorX = 800
Bar.grip:GetScript("OnUpdate")(Bar.grip, 0.02)
left, right = Edges()
suite.near("the bar is 200 shorter", right - left, width - 200)
suite.near("its left end stays put", left, 300)
env.cursorX = 900
Bar.grip:GetScript("OnMouseUp")(Bar.grip, "LeftButton")
suite.check("let go, it stops", Bar.sizing == nil and Bar.grip:GetScript("OnUpdate") == nil)
suite.near("the new length is kept", db.bar.width, width - 100)
suite.check("and the spot", db.bar.spot[3] == 300 and db.bar.spot[4] == -400)
-- Never shorter than the bar can be, nor longer than the screen.
env.cursorX = 1000
Bar.grip:GetScript("OnMouseDown")(Bar.grip, "LeftButton")
env.cursorX = -5000
Bar.grip:GetScript("OnMouseUp")(Bar.grip, "LeftButton")
suite.near("no shorter than the narrowest bar", db.bar.width, Bar.MIN_WIDTH)
env.cursorX = 0
Bar.grip:GetScript("OnMouseDown")(Bar.grip, "LeftButton")
env.cursorX = 99999
Bar.grip:GetScript("OnMouseUp")(Bar.grip, "LeftButton")
suite.check("no longer than the screen from its left end", math.abs(db.bar.width - (W - 300)) < 0.01,
    db.bar.width)
-- A drag and the grip never run at once.
Bar.grip:GetScript("OnMouseDown")(Bar.grip, "LeftButton")
mover:GetScript("OnDragStart")(mover)
suite.check("no drag while the grip is held", not Bar.dragging)
Bar.grip:GetScript("OnMouseUp")(Bar.grip, "LeftButton")
db.bar.width = 900
Bar.atSpot = false
Bar:Fit()

-- Let go close to the top, it lines up with the top.
mover:GetScript("OnDragStart")(mover)
frame:ClearAllPoints()
frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 500, -(Z.barSnap - 1))
mover:GetScript("OnDragStop")(mover)
suite.check("near the top, it snaps to the top", db.bar.spot[4] == 0 and db.bar.spot[2] == "TOPLEFT")
left, right, top = Edges()
suite.near("its top is the screen's top", top, H)
suite.near("where it was let go", left, 500)

-- In the lower half it is kept from the screen's bottom; its menu and
-- hovers open upward.
mover:GetScript("OnDragStart")(mover)
frame:ClearAllPoints()
frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 100, 250)
mover:GetScript("OnDragStop")(mover)
spot = db.bar.spot
suite.check("low, it is kept from the bottom", spot[1] == "TOPLEFT" and spot[2] == "BOTTOMLEFT"
    and spot[3] == 100 and spot[4] == 250)
suite.check("it knows it is low", Bar.Low() == true)
Bar.lock:GetScript("OnEnter")(Bar.lock)
suite.check("hovers open over a low bar", anchors[#anchors] == "ANCHOR_TOP", anchors[#anchors])
Bar.lock:GetScript("OnLeave")(Bar.lock)

-- The lock gem locks it, and Settings shows that.
Settings:Show()
local unlockSwitch
for _, s in ipairs(Settings.switches) do
    if env.Plain(s.label._text) == "Unlock Bar:" then unlockSwitch = s end
end
suite.check("the switch shows it unlocked", unlockSwitch:IsOn())
Bar.lock:GetScript("OnClick")(Bar.lock)
suite.check("the lock gem locks it", db.bar.unlocked == false and not mover:IsVisible())
suite.check("the bar can't be moved now", not frame:IsMovable())
suite.check("the switch follows", not unlockSwitch:IsOn())
left, right, top = Edges()
suite.near("locked, it stays where it was", left, 100)
Settings.frame:Hide()

-- A readout's hover opens over a low bar too.
ns.Readouts:RefreshAll()
local readout = ns.Readouts.widgets["farmer.hour"]
suite.check("a Farmer readout shows", readout and readout:IsVisible())
local before = #anchors
readout:GetScript("OnEnter")(readout)
suite.check("a readout's hover opens over a low bar", #anchors > before and anchors[#anchors] == "ANCHOR_TOP",
    anchors[#anchors])
readout:GetScript("OnLeave")(readout)

-- The menu stands on a low bar, and its flyout grows upward.
Menu:Open()
local nl, nr, nt, nb = Edges(Menu.frame)
left, right, top = Edges()
suite.check("the menu opens upward", Menu.up == true)
suite.near("its bottom sits on the bar's top", nb, top)
suite.near("from the bar's left end", nl, left)
Menu:Close()

-- After a reload it is where it was left.
local saved = _G.BlackthornesUIDB
local ns2 = env.Load(nil, { before = function() Before(); _G.BlackthornesUIDB = saved end })
local frame2 = ns2.Bar.frame
local l2, r2, t2 = Edges(frame2)
suite.near("after a reload it is where it was left", l2, 100)
suite.near("at its length", r2 - l2, 900)
suite.near("at its height", t2, 250)
suite.check("still locked", not (ns2.Bar.mover and ns2.Bar.mover:IsVisible()) and not frame2:IsMovable())

-- A smaller screen puts it back in reach.
ns2.Bar:SetUnlocked(true)
local mover2 = ns2.Bar.mover
mover2:GetScript("OnDragStart")(mover2)
frame2:ClearAllPoints()
frame2:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 1100, -300)
mover2:GetScript("OnDragStop")(mover2)
local oldW = env.SCREEN_W
env.SCREEN_W = 1600
env.Fire("UI_SCALE_CHANGED")
env.RunTimers(1)
l2, r2 = Edges(frame2)
suite.check("a smaller screen makes it fit", r2 <= 1600 + 0.01, r2)
suite.check("the length kept for a bigger screen is not lost", ns2.DB().bar.width == 900)
env.SCREEN_W = oldW
env.Fire("UI_SCALE_CHANGED")
env.RunTimers(1)
l2, r2 = Edges(frame2)
suite.near("back on the bigger screen, its length again", r2 - l2, 900)

-- Bar Location: Set Default puts it back along the top, fitted.
ns2.Bar:SetDefault()
local d = ns2.DB()
suite.check("Set Default forgets the spot and length", d.bar.spot == nil and d.bar.width == nil)
l2, r2, t2 = Edges(frame2)
suite.near("back at the left end", l2, 0)
suite.near("back at the top", t2, H)
suite.near("fitted up to the buffs", r2, W - 600 - ns2.TopEdge.GAP)
suite.check("Set Default leaves Unlock Bar as it was", d.bar.unlocked == true)
ns2.Bar:SetUnlocked(false)

-- German words.
local de = env.Load("deDE", { before = Before })
de.Settings:Show()
local found = {}
for _, s in ipairs(de.Settings.switches) do found[env.Plain(s.label._text)] = true end
suite.check("German: Unlock Bar", found["Leiste entsperren:"])
local deRow
for _, child in ipairs({ de.Settings.frame:GetChildren() }) do
    if child.button and child.label then deRow = child end
end
suite.check("German: Bar Location", deRow and env.Plain(deRow.label._text) == "Position der Leiste:"
    and env.Plain(deRow.button.label._text) == "Standard")
de.Bar:SetUnlocked(true)
de.Bar.lock:GetScript("OnEnter")(de.Bar.lock)
suite.check("German: the lock's hover", _G.GameTooltip._lines[1] == "Klicke, um sie festzusetzen.")
de.Bar.grip:GetScript("OnEnter")(de.Bar.grip)
suite.check("German: the grip's hover", _G.GameTooltip._lines[1] == "Zieh, um sie länger oder kürzer zu machen.")

tip.SetOwner = realOwner
suite.done()
