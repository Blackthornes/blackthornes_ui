-- See-Through on the bar and our auction house (the owner, 2026-12-10, as
-- the five addons' panels have it): Off, Some, More, Most thin the glass so
-- the world shows through, words get a shadow and an outline, and the glass
-- comes back while the mouse is on the panel. A round gem on each panel
-- flips it off or back to the last level. The fake game ignores SetAlpha on
-- a shaded texture, as the game does, so a thinning that would not show in
-- game fails here.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("seethrough")
local check, near = suite.check, suite.near

local function Farmer()
    _G.BlackthornesFarmer = {
        L = setmetatable({}, { __index = function(_, k) return k end }),
        TrackerUI = { PerHour = function() return 193000 end },
        XP = { Summary = function() return { level = 24, cap = 60, toLevel = 3840 } end },
    }
end

local ns = env.Load(nil, { before = function()
    Farmer()
    fake.Install(env)
end })
local Bar, Glass, Readouts, Menu = ns.Bar, ns.Glass, ns.Readouts, ns.Menu
local db = ns.DB()
Readouts:RefreshAll()

check("Off on a fresh save, for the bar", db.seeThrough.bar == 0)
check("and for our auction house", db.seeThrough.auction == 0)
check("the gems go back to More until a level is picked",
    db.seeThroughLast.bar == 2 and db.seeThroughLast.auction == 2)

--------------------------------------------------------------------------------
-- The bar
--------------------------------------------------------------------------------

local pieces = {}
for _, piece in ipairs(Bar.glassPieces) do pieces[#pieces + 1] = piece[1] end
check("the bar keeps its glass pieces", #pieces >= 7, #pieces)
local base = {}
for i, tex in ipairs(pieces) do base[i] = env.Shows(tex) end
local edgeBase = env.Shows(Bar.edge[1])

-- How far the worst piece is from `want` of its strength.
local function Worst(list, start, want)
    local worst = 0
    for i, tex in ipairs(list) do worst = math.max(worst, math.abs(env.Shows(tex) - start[i] * want)) end
    return worst
end

local widget = Readouts.widgets["farmer.hour"]
check("a readout shows", widget and widget:IsVisible())
local function Outlined(fs)
    local _, _, flags = fs:GetFont()
    return tostring(flags or ""):find("OUTLINE") ~= nil
end

check("Off: the bar's glass is whole", Worst(pieces, base, 1) < 1e-6)
check("Off: the words have no outline", not Outlined(widget.text))

Bar.see:SetLevel(3)
check("Most: every piece of the bar's glass keeps 15%", Worst(pieces, base, 0.15) < 1e-6, Worst(pieces, base, 0.15))
check("the shaded body thins too, not only its edge", env.Shows(Bar.body) < base[1] * 0.2)
near("the gold edge stays", env.Shows(Bar.edge[1]), edgeBase)
check("the words get an outline", Outlined(widget.text))
local shadow = widget.text._shadowColor
check("and a black shadow", shadow and shadow[1] == 0 and shadow[4] == 1)

-- The mouse onto a readout brings the glass back at once.
widget._mouseOver = true
widget:GetScript("OnEnter")(widget)
check("the mouse on a readout brings the glass back", Worst(pieces, base, 1) < 1e-6)
check("and the words' own look", not Outlined(widget.text))

-- Off it, the glass waits a moment, then thins.
widget._mouseOver = false
widget:GetScript("OnLeave")(widget)
check("leaving waits a moment", Worst(pieces, base, 1) < 1e-6)
env.RunTimers(1)
check("then the glass thins again", Worst(pieces, base, 0.15) < 1e-6)

-- Crossing from one readout to the next never thins it.
local other = Readouts.widgets["farmer.level"]
widget._mouseOver = true
widget:GetScript("OnEnter")(widget)
widget._mouseOver = false
widget:GetScript("OnLeave")(widget)
other._mouseOver = true
other:GetScript("OnEnter")(other)
env.RunTimers(1)
check("crossing to the next readout keeps it whole", Worst(pieces, base, 1) < 1e-6)
other._mouseOver = false
other:GetScript("OnLeave")(other)
env.RunTimers(1)
check("and it thins once the mouse is off the bar", Worst(pieces, base, 0.15) < 1e-6)

-- The emblem's menu keeps the bar whole while open.
Menu:Open()
check("the menu open keeps the bar whole", Worst(pieces, base, 1) < 1e-6)
Menu:Close()
env.RunTimers(1)
check("closed, the bar thins again", Worst(pieces, base, 0.15) < 1e-6)

-- Some and More.
Bar.see:SetLevel(1)
check("Some keeps half", Worst(pieces, base, 0.5) < 1e-6)
Bar.see:SetLevel(2)
check("More keeps 30%", Worst(pieces, base, 0.3) < 1e-6)
check("a level it lacks is refused", Bar.see:SetLevel(7) == false and db.seeThrough.bar == 2)

-- The round gem: off, then back to the last level.
local gem = Bar.seeGem
check("the bar has a See-Through gem", gem ~= nil and gem:IsVisible())
check("it sits past the readouts, where the glass fades out", select(1, env.Rect(gem)) >=
    select(1, env.Rect(Bar.strip)) + select(3, env.Rect(Bar.strip)) - 0.01)
check("lit while on", gem.lit == true)
gem:GetScript("OnClick")(gem)
check("a click turns it off", db.seeThrough.bar == 0 and Worst(pieces, base, 1) < 1e-6)
check("and keeps the level it had", db.seeThroughLast.bar == 2)
check("not lit while off", gem.lit == false)
check("the words lose their outline", not Outlined(widget.text))
Bar.see:SetLevel(3)
gem:GetScript("OnClick")(gem)
check("off again remembers Most", db.seeThroughLast.bar == 3)
gem._mouseOver = true
gem:GetScript("OnEnter")(gem)
gem:GetScript("OnClick")(gem)
check("a click brings Most back", db.seeThrough.bar == 3)
check("whole while the mouse is on the gem", Worst(pieces, base, 1) < 1e-6)
check("its hover names the level", GameTooltip._lines[1] == "See-Through: Most", GameTooltip._lines[1])
gem._mouseOver = false
gem:GetScript("OnLeave")(gem)
env.RunTimers(1)
check("off the gem, it thins", Worst(pieces, base, 0.15) < 1e-6)

-- A readout made while thin gets the outline too.
local before = Readouts.widgets["farmer.level"]
check("readouts made before it thinned are outlined", Outlined(before.text))

-- It stays after a reload, thin at once.
local saved = _G.BlackthornesUIDB
local ns2 = env.Load(nil, { before = function() Farmer(); _G.BlackthornesUIDB = saved end })
local pieces2, full2 = {}, {}
for _, piece in ipairs(ns2.Bar.glassPieces) do pieces2[#pieces2 + 1] = piece[1] end
check("Most stays after a reload", ns2.DB().seeThrough.bar == 3)
check("and the bar starts thin", env.Shows(ns2.Bar.body) < env.Shows(Bar.edge[1]))
ns2.Bar.see:SetLevel(0)
for i, tex in ipairs(pieces2) do full2[i] = env.Shows(tex) end
ns2.Bar.see:SetLevel(3)
check("every piece at 15% after a reload too", Worst(pieces2, full2, 0.15) < 1e-6)

--------------------------------------------------------------------------------
-- Our auction house
--------------------------------------------------------------------------------

ns = env.Load(nil, { before = function()
    Farmer()
    fake.Install(env)
end })
db = ns.DB()
local Window = ns.AuctionWindow
fake.Open()
local frame = Window.frame
check("our auction house opens", frame and frame:IsVisible())

local glass = {}
local parts = frame.glass
for _, list in ipairs({ parts.corners, parts.edges, frame.shadow or {} }) do
    for _, tex in ipairs(list) do glass[#glass + 1] = tex end
end
for _, tex in ipairs({ parts.topStrip, parts.bottomStrip, parts.upper, parts.lower, frame.sheen, frame.innerLine }) do
    glass[#glass + 1] = tex
end
local start = {}
for i, tex in ipairs(glass) do start[i] = env.Shows(tex) end

check("Off: whole", Worst(glass, start, 1) < 1e-6)
Window.see:SetLevel(2)
check("More: the window's glass keeps 30%", Worst(glass, start, 0.3) < 1e-6, Worst(glass, start, 0.3))
check("its shaded middle thins too", env.Shows(parts.lower) < start[#glass - 2] * 0.35)
local title = frame.title
check("its words get an outline", Outlined(title))

frame._mouseOver = true
frame:GetScript("OnEnter")(frame)
check("the mouse on the window brings it back", Worst(glass, start, 1) < 1e-6)
check("and the words' own look", not Outlined(title))

-- Moving onto a button inside it keeps it whole; off the window it thins.
local scan = frame.scan
frame:GetScript("OnLeave")(frame)
if scan:GetScript("OnEnter") then scan:GetScript("OnEnter")(scan) end
env.RunTimers(1)
check("onto a button inside, it stays whole", Worst(glass, start, 1) < 1e-6)
frame._mouseOver = false
if scan:GetScript("OnLeave") then scan:GetScript("OnLeave")(scan) end
env.RunTimers(1)
check("leaving from a button inside, it thins", Worst(glass, start, 0.3) < 1e-6)

-- Its gem, left of fold, with room before the header buttons.
local see, fold, close = frame.seeGem, frame.fold, frame.close
check("the window has a See-Through gem", see ~= nil)
local sl, _, sw = env.Rect(see)
local fl = env.Rect(fold)
check("it sits left of fold", sl + sw <= fl + 0.01)
local scanLeft, _, scanWidth = env.Rect(scan)
if scan:IsShown() then
    check("Scan sits left of it", scanLeft + scanWidth <= sl + 0.01)
end
check("lit while on", see.lit == true)
see:GetScript("OnClick")(see)
check("a click turns it off", db.seeThrough.auction == 0 and Worst(glass, start, 1) < 1e-6)
see:GetScript("OnClick")(see)
check("a click brings More back", db.seeThrough.auction == 2)
check("the bar's level is its own", db.seeThrough.bar == 0)
check("the close gem stays where it was", select(1, env.Rect(close)) > fl)

suite.done()
