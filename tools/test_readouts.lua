-- Readouts on the bar: laid out in groups with a thin line before each,
-- dropped from the right when they don't fit, read again on their events.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("readouts")

local ns = env.Load()
local Readouts, Bar, Theme = ns.Readouts, ns.Bar, ns.Theme
local Z = Theme.sizes
suite.check("Readouts loads", type(Readouts) == "table")

-- The pure layout.
local function Keys(list)
    local out = {}
    for _, key in ipairs(list) do out[#out + 1] = key end
    return table.concat(out, ",")
end
local items = {
    { key = "a", group = "farmer", width = 300 },
    { key = "b", group = "farmer", width = 200 },
    { key = "c", group = "farmer", width = 200 },
}
suite.check("room for all keeps all", Keys(Readouts.Layout(items, 760, 6)) == "a,b,c", Keys(Readouts.Layout(items, 760, 6)))
suite.check("less room keeps the first two", Keys(Readouts.Layout(items, 520, 6)) == "a,b", Keys(Readouts.Layout(items, 520, 6)))
suite.check("no room keeps none", Keys(Readouts.Layout(items, 100, 6)) == "", Keys(Readouts.Layout(items, 100, 6)))
local twoGroups = {
    { key = "a", group = "farmer", width = 300 },
    { key = "x", group = "pets", width = 100 },
    { key = "y", group = "pets", width = 100 },
}
suite.check("each group's line takes room", Keys(Readouts.Layout(twoGroups, 506, 6)) == "a,x", Keys(Readouts.Layout(twoGroups, 506, 6)))
suite.check("a small one after a dropped one stays dropped",
    Keys(Readouts.Layout({ { key = "a", group = "g", width = 100 }, { key = "b", group = "g", width = 500 }, { key = "c", group = "g", width = 10 } }, 200, 0)) == "a")

-- Live readouts.
local values = { hour = "19g 30s an hour", level = "Level 25 in 1h 04m", pet = nil, gold = "159g" }
local reads = {}
local function Def(key, group, order, extra)
    local def = {
        key = key, group = group, order = order,
        read = function()
            reads[key] = (reads[key] or 0) + 1
            if values[key] == "raise" then error("boom") end
            return values[key]
        end,
        events = { "TEST_" .. key:upper() },
    }
    for k, v in pairs(extra or {}) do def[k] = v end
    return def
end
local clicked = 0
Readouts.Register(Def("hour", "farmer", 1, { big = true, hover = function() return "Kills & Loot" end }))
Readouts.Register(Def("level", "farmer", 2))
Readouts.Register(Def("gold", "tradeskills", 1, { click = function() clicked = clicked + 1 end }))
Readouts.Register(Def("pet", "pets", 1))
Readouts:RefreshAll()

local function Widget(key) return Readouts.widgets[key] end
local function Shown(key) return Widget(key) and Widget(key):IsVisible() end
local function Left(key) return (env.Rect(Widget(key))) end
local function Right(key) local l, _, w = env.Rect(Widget(key)); return l + w end

suite.check("readouts with words are shown", Shown("hour") and Shown("level") and Shown("gold"))
suite.check("a readout with no words is hidden", not Shown("pet"))
suite.check("readouts run in group order", Left("hour") < Left("level") and Left("level") < Left("gold"))
local sl = env.Rect(Bar.strip)
suite.near("the first group starts after its line", Left("hour") - sl, Z.groupPad, 0.01)
suite.near("the next readout starts where one ends", Left("level"), Right("hour"), 0.01)
suite.near("a new group starts after its line", Left("gold") - Right("level"), Z.groupPad, 0.01)
local function Lines()
    local n = 0
    for _, line in ipairs(Readouts.dividers) do if line:IsVisible() then n = n + 1 end end
    return n
end
suite.check("one line per shown group", Lines() == 2, Lines())

local fs = Widget("hour").text
suite.check("the big readout uses the big size", fs._fontSize == Z.fontBig, fs._fontSize)
suite.check("other readouts use the bar size", Widget("level").text._fontSize == Z.font)
local _, _, hw = env.Rect(Widget("hour"))
suite.near("a readout is its words plus padding", hw, env.TextWidth(values.hour, Z.fontBig) + 2 * Z.readoutPad, ns.Glass.Pixel(UIParent))

-- A readout that raises is hidden and the others close up.
values.level = "raise"
Readouts:Refresh("level")
suite.check("a readout that raises is hidden", not Shown("level"))
suite.near("the next group closes up", Left("gold") - Right("hour"), Z.groupPad, 0.01)
values.level = "Level 25 in 1h 04m"
Readouts:Refresh("level")

-- A group with nothing shown has no line.
values.gold = nil
Readouts:Refresh("gold")
suite.check("an empty group has no line", Lines() == 1, Lines())
values.gold = "159g"
Readouts:Refresh("gold")

-- A burst of events reads once.
reads.hour = 0
env.Fire("TEST_HOUR")
env.Fire("TEST_HOUR")
env.Fire("TEST_HOUR")
env.RunTimers(1)
suite.check("three events read once", reads.hour == 1, reads.hour)

-- Words of the same width don't lay the strip out again.
local before = Readouts.layouts
values.hour = "19g 31s an hour"
Readouts:Refresh("hour")
suite.check("same width: no new layout", Readouts.layouts == before, Readouts.layouts - before)
values.hour = "1,019g 31s an hour"
Readouts:Refresh("hour")
suite.check("a new width lays out again", Readouts.layouts == before + 1, Readouts.layouts - before)

-- Long words (German) push the last readout off instead of overlapping.
local _, _, stripW = env.Rect(Bar.strip)
local _, _, hourW = env.Rect(Widget("hour"))
local fits = stripW - hourW - Z.groupPad - 2 * Z.readoutPad - 2
values.level = string.rep("Stufe", 200):sub(1, math.floor(fits / (Z.font * 0.5)))
Readouts:Refresh("level")
suite.check("long words drop the last readout", not Shown("gold"))
local stripRight = sl + stripW
local last = Shown("level") and Right("level") or Right("hour")
suite.check("nothing runs past the strip", last <= stripRight + 0.01, last .. " vs " .. stripRight)
values.level = "Level 25 in 1h 04m"
Readouts:Refresh("level")
suite.check("short words again: it's back", Shown("gold"))

-- Hidden by its Settings switch.
ns.DB().bar.hidden.gold = true
Readouts:Refresh("gold")
suite.check("switched off: hidden", not Shown("gold"))
ns.DB().bar.hidden.gold = nil
Readouts:Refresh("gold")
suite.check("switched on: shown", Shown("gold"))

-- Click and hover.
local w = Widget("gold")
w:GetScript("OnClick")(w, "LeftButton")
suite.check("a click runs the readout's click", clicked == 1)
Readouts.Register(Def("bad", "butler", 1, { click = function() error("boom") end }))
values.bad = "2 jobs"
Readouts:Refresh("bad")
local ok = pcall(Widget("bad"):GetScript("OnClick"), Widget("bad"), "LeftButton")
suite.check("a click that raises is no error", ok)
local hourW = Widget("hour")
hourW:GetScript("OnEnter")(hourW)
suite.check("hover shows one line", #GameTooltip._lines == 1 and GameTooltip._lines[1] == "Kills & Loot", GameTooltip._lines[1])
hourW:GetScript("OnLeave")(hourW)

-- The picked look, while a readout's drop-down is open.
Readouts:SetOn("hour", true)
suite.check("a picked readout shows its gold line", Widget("hour").onLine and Widget("hour").onLine:IsVisible())
Readouts:SetOn("hour", false)
suite.check("unpicked: the gold line is gone", not Widget("hour").onLine:IsVisible())

-- No words are ever cut short.
for key, widget in pairs(Readouts.widgets) do
    local text = widget.text._text or ""
    suite.check(key .. " has no cut words", not text:find("...", 1, true), text)
end

suite.done()
