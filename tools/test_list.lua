-- The glass list: pooled rows, the wheel, sorting headings, the end of the
-- list, and the money boxes.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("list")

local ns = env.Load()
local Glass, Theme = ns.Glass, ns.Theme
local S = Theme.S

local clicked, ended, sorted = nil, 0, nil
-- The row height is set here, so the counts below stay the same when the
-- default row size changes.
local list = Glass.List(UIParent, {
    icon = true,
    rowHeight = S(54),
    columns = {
        { key = "name", label = "Item", sort = true },
        { key = "count", label = "Count", width = S(110), align = "RIGHT", sort = true },
    },
    fill = function(row, data)
        row.cells.name:SetText(data.name)
        row.cells.count:SetText(tostring(data.count))
    end,
    onClick = function(_, data, mouse) clicked = { data, mouse } end,
    onScrollEnd = function() ended = ended + 1 end,
})
list.OnSort = function(key, reverse) sorted = { key, reverse } end
list:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
list:SetSize(S(1490), S(950))
env.Layout()

local data = {}
for i = 1, 100 do data[i] = { name = "Item " .. i, count = i } end
list:SetData(data)
suite.check("16 rows fit and only 16 are made", list.visible == 16 and #list.rows == 16, #list.rows)
suite.check("the first row shows the first item", env.Plain(list.rows[1].cells.name._text) == "Item 1")
suite.check("the end was not reached", ended == 0)
suite.check("the scroll bar shows", list.bar:IsShown())

list.body:GetScript("OnMouseWheel")(list.body, -1)
suite.check("the wheel moves three rows", list.offset == 3 and env.Plain(list.rows[1].cells.name._text) == "Item 4")
list.rows[1]:GetScript("OnMouseWheel")(list.rows[1], 1)
suite.check("the wheel on a row moves back", list.offset == 0)
list:ScrollTo(500)
suite.check("scrolling stops at the end", list.offset == 84)
suite.check("reaching the end says so once", ended == 1)
list:Refresh()
suite.check("and only once", ended == 1)
for i = 101, 120 do data[i] = { name = "Item " .. i, count = i } end
list:SetData(data)
suite.check("more rows can be scrolled to", list.offset == 84)
list:ScrollTo(500)
suite.check("the new end says so again", ended == 2)

-- Clicks.
list:ScrollToTop()
list.rows[2]:GetScript("OnClick")(list.rows[2], "RightButton")
suite.check("a click hands back the row's data and button", clicked and clicked[1] == data[2] and clicked[2] == "RightButton")

-- Picked rows.
list:SetPicked(function(d) return d.count == 3 end)
suite.check("the picked row is marked", list.rows[3].isPicked and not list.rows[2].isPicked)

-- Headings sort.
list.headings.count:GetScript("OnClick")(list.headings.count)
suite.check("a heading click sorts by it", sorted and sorted[1] == "count" and sorted[2] == false)
suite.check("it turns gold with a line under it", list.headings.count.under:IsShown() and not list.headings.name.under:IsShown())
suite.check("no arrow while it runs forward", not list.headings.count.arrow:IsShown())
list.headings.count:GetScript("OnClick")(list.headings.count)
suite.check("a second click turns it round", sorted[2] == true)
suite.check("and its arrow shows", list.headings.count.arrow:IsShown())

-- Empty.
list:SetEmpty("Nothing here")
list:SetData({})
suite.check("an empty list shows its words", list.empty:IsShown() and env.Plain(list.empty._text) == "Nothing here")
suite.check("no rows show", not list.rows[1]:IsShown())
suite.check("no scroll bar", not list.bar:IsShown())

-- The columns: the one with no width takes the rest; the icon sits first.
list:SetData(data)
env.Layout()
local nameLeft = list.rows[1].cells.name:GetLeft()
local iconRight = list.rows[1].iconHolder:GetRight()
suite.check("the name starts after the icon", nameLeft and iconRight and nameLeft > iconRight, tostring(nameLeft) .. " " .. tostring(iconRight))
local countRight = list.rows[1].cells.count:GetRight()
suite.check("the count sits at the right", countRight and countRight > S(1300), countRight)

-- The scroll bar: wide enough to grab, in a lane of its own so it never
-- sits over the rows, and its track pages (the owner, 2026-12-10: the thin
-- bar over the rows was hard to hit, and clicks landed on items).
list:SetData(data)
list:ScrollToTop()
env.Layout()
suite.check("the scroll bar is wide enough to grab", list.bar:GetWidth() >= S(36), list.bar:GetWidth())
suite.check("its thumb is as wide as the bar", math.abs(list.thumb:GetWidth() - list.bar:GetWidth()) < 0.01)
local barLeft = list.bar:GetLeft()
suite.check("rows stop before the scroll bar", list.rows[1]:GetRight() <= barLeft + 0.01,
    tostring(list.rows[1]:GetRight()) .. " vs " .. tostring(barLeft))
suite.check("the right column stops before it", list.rows[1].cells.count:GetRight() <= barLeft)
suite.check("so does its heading", list.headings.count:GetRight() <= barLeft)
suite.check("the bar reaches the list's right edge", math.abs(list.bar:GetRight() - list:GetRight()) < 0.01)
local function ClickTrack(y)
    local old = _G.GetCursorPosition
    _G.GetCursorPosition = function() return barLeft + 1, y end
    list.bar:GetScript("OnMouseDown")(list.bar, "LeftButton")
    _G.GetCursorPosition = old
end
ClickTrack(list.bar:GetBottom() + 2)
suite.check("a click below the thumb goes down a page", list.offset == list.visible, list.offset)
env.Layout()
ClickTrack(list.bar:GetTop() - 2)
suite.check("a click above it goes back up a page", list.offset == 0, list.offset)
list.bar:GetScript("OnMouseWheel")(list.bar, -1)
suite.check("the wheel works over the bar", list.offset == 3)
list:ScrollToTop()
env.Layout()
-- Dragging the thumb.
do
    local old = _G.GetCursorPosition
    local top = list.thumb:GetTop()
    _G.GetCursorPosition = function() return barLeft + 1, top - 2 end
    list.thumb:GetScript("OnMouseDown")(list.thumb, "LeftButton")
    local track = list.bar:GetHeight() - list.thumb:GetHeight()
    _G.GetCursorPosition = function() return barLeft + 1, top - 2 - track / 2 end
    list.thumb:GetScript("OnUpdate")(list.thumb, 0.1)
    suite.check("dragging the thumb halfway goes halfway", math.abs(list.offset - 52) <= 1, list.offset)
    list.thumb:GetScript("OnMouseUp")(list.thumb, "LeftButton")
    _G.GetCursorPosition = old
end
list.thumb:GetScript("OnEnter")(list.thumb)
suite.check("the thumb lights under the mouse", list.thumb.lit == true)
list.thumb:GetScript("OnLeave")(list.thumb)
suite.check("and goes back after", list.thumb.lit == false)
-- Nothing to scroll: no bar, and the rows take the whole width again.
list:SetData({ data[1], data[2] })
env.Layout()
suite.check("no bar when everything fits", not list.bar:IsShown())
suite.check("rows reach the right edge again", math.abs(list.rows[1]:GetRight() - list:GetRight()) < 0.01,
    tostring(list.rows[1]:GetRight()) .. " vs " .. tostring(list:GetRight()))

-- Money boxes.
local money = Glass.MoneyInput(UIParent)
local heard
money.OnChange = function(copper) heard = copper end
money:SetCopper(348)
suite.check("348 copper is 0 3 48", money.gold:GetText() == "0" and money.silver:GetText() == "3" and money.copper:GetText() == "48")
suite.check("setting it is not the player typing", heard == nil)
suite.check("it reads back", money:GetCopper() == 348)
env.Type(money.gold, "1")
suite.check("typing a gold tells the form", heard == 10348)
money:SetCopper(10000)
suite.check("one gold", money:GetCopper() == 10000 and money.silver:GetText() == "0")
money:Clear()
suite.check("cleared reads 0", money:GetCopper() == 0)

suite.done()
