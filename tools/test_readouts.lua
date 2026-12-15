-- Readouts on the bar: laid out in groups with a line cut into the glass
-- between them, dropped from the right when they don't fit, read again on
-- their events; gold today leads, and an open window's readout gets a short
-- gold line under its words.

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
suite.check("the first group takes its own lead", Keys(Readouts.Layout(twoGroups, 503, 6, 0)) == "a,x", Keys(Readouts.Layout(twoGroups, 503, 6, 0)))
suite.check("a small one after a dropped one stays dropped",
    Keys(Readouts.Layout({ { key = "a", group = "g", width = 100 }, { key = "b", group = "g", width = 500 }, { key = "c", group = "g", width = 10 } }, 200, 0)) == "a")

-- Words with painted numbers, in any language's word order.
local white = Theme.Code("text")
suite.check("a painted number fits a %d", Readouts.Format("%d to craft", Theme.Paint("text", 6)) == white .. "6|r to craft",
    Readouts.Format("%d to craft", Theme.Paint("text", 6)))
local saved = rawget(ns.L, "Level %d in %s")
ns.L["Level %d in %s"] = "%2$s 后升到 %1$d 级"
suite.check("values named by place keep their place", Readouts.Format("Level %d in %s", 52, "15h") == "15h 后升到 52 级",
    Readouts.Format("Level %d in %s", 52, "15h"))
ns.L["Level %d in %s"] = saved
local savedPct = rawget(ns.L, "%d sold")
ns.L["%d sold"] = "100%% %d"
suite.check("a percent sign stays one", Readouts.Format("%d sold", 3) == "100% 3", Readouts.Format("%d sold", 3))
ns.L["%d sold"] = savedPct
suite.check("the first number is painted", Readouts.Number("1 job") == white .. "1|r job", Readouts.Number("1 job"))
suite.check("words with no number stay as they are", Readouts.Number("Rankings") == "Rankings")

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
suite.near("the first group starts a little in from the emblem, with no line", Left("hour") - sl, Z.stripLead, 0.01)
suite.near("a big readout stands apart: a line after it", Left("level") - Right("hour"), Z.groupPad, 0.01)
suite.near("a new group starts after its line", Left("gold") - Right("level"), Z.groupPad, 0.01)
local function Lines()
    local n = 0
    for _, line in ipairs(Readouts.dividers) do if line:IsVisible() then n = n + 1 end end
    return n
end
suite.check("a line after the big readout, one between groups", Lines() == 2, Lines())
local line = Readouts.dividers[2]
local ll, lb, lw, lh = env.Rect(line)
suite.check("the line is cut into the glass, dark over light", line.dark and line.light and line.dark._color
    and line.dark._color[4] == Theme.colors.etchDark[4])
suite.near("the line sits between the two groups", ll, Right("level") + Z.dividerLead, 0.01)
suite.near("the line is as tall as the theme says", lh, Z.divider, 0.01)
local barL, barB, barW, barH = env.Rect(Bar.frame)
suite.near("the line hangs from near the bar's top", (barB + barH) - (lb + lh), Z.dividerTop, 0.01)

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
suite.check("an empty group takes its line with it", Lines() == 1, Lines())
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
local fits = stripW - hourW - Z.stripLead - Z.groupPad - 2 * Z.readoutPad - 2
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

-- A big readout's tail: the rest of its words at the bar's size, after
-- the big number, inside the readout's width.
values.hour = "159g"
local tail = "+10g today"
Readouts.defs.hour.read = function() return values.hour, tail end
Readouts:Refresh("hour")
local hw2 = select(3, env.Rect(Widget("hour")))
suite.check("the tail is shown", Widget("hour").tail:IsVisible() and Widget("hour").tail._text == tail)
suite.check("the tail is the bar's size", Widget("hour").tail._fontSize == Z.font, Widget("hour").tail._fontSize)
local tailL = env.Rect(Widget("hour").tail)
local textL, _, textW = env.Rect(Widget("hour").text)
suite.near("the tail follows the number", tailL, textL + textW + Z.readoutGap, 0.01)
suite.near("the readout holds both", hw2, env.TextWidth("159g", Z.fontBig) + Z.readoutGap + env.TextWidth(tail, Z.font) + 2 * Z.readoutPad, ns.Glass.Pixel(UIParent))
tail = nil
Readouts:Refresh("hour")
suite.check("no tail: it is gone", not Widget("hour").tail:IsShown())
values.hour = "19g 31s an hour"
Readouts:Refresh("hour")

-- The open look, while the window a readout opens is shown: a short gold
-- line under its words, and it hears that window close by itself.
local window = CreateFrame("Frame", nil, UIParent)
window:Hide()
Readouts.defs.level.window = function() return window end
Readouts:RefreshAll()
local level = Widget("level")
suite.check("window shut: no gold line", not (level.openLine and level.openLine:IsVisible()))
level:GetScript("OnClick")(level, "LeftButton")
window:Show()
env.RunTimers(1)
suite.check("window open: a gold line under the words", level.openLine and level.openLine:IsVisible())
local ol, ob, ow, oh = env.Rect(level.openLine)
local tl = env.Rect(level.text)
suite.near("the line starts where the words do", ol, tl, 0.01)
suite.near("the line is as long as the words", ow, level.text:GetStringWidth(), ns.Glass.Pixel(UIParent))
suite.near("the line sits under the words", (barB + barH) - (ob + oh), Z.openLineTop, 0.01)
suite.check("the line runs light gold to deep gold", level.openLine._gradient ~= nil)
suite.check("the words keep their color", level.text._textColor[1] == Theme.colors.barWords[1])
window:Hide()
env.RunTimers(1)
suite.check("the window closed by itself: the line is gone", not level.openLine:IsVisible())
Readouts.defs.level.window = function() error("boom") end
local okOpen = pcall(function() Readouts:CheckOpen() end)
suite.check("a window that raises is no error, and no line", okOpen and not level.openLine:IsVisible())
Readouts.defs.level.window = nil
Readouts:SetOn("hour", true)
suite.check("SetOn shows the gold line", Widget("hour").openLine and Widget("hour").openLine:IsVisible())
Readouts:SetOn("hour", false)
suite.check("SetOn off: the gold line is gone", not Widget("hour").openLine:IsVisible())

-- No words are ever cut short.
for key, widget in pairs(Readouts.widgets) do
    local text = widget.text._text or ""
    suite.check(key .. " has no cut words", not text:find("...", 1, true), text)
end

suite.done()
