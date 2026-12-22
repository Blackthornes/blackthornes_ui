-- Names as you type in the Lists tab's Add Item: box, as Tradeskills' own
-- box suggests them (the owner, 2026-12-10: typing showed nothing). A moment
-- after the last key, the best names from Tradeskills' index show above the
-- box; Up and Down walk them, Tab fills one in, Enter or a click puts it on
-- the list with a count typed beside the name, Escape puts them away.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_lists_suggest")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Lists, Window = ns.AuctionLists, ns.AuctionWindow

local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Text(fs) return env.Plain(fs._text) end

tsfake.queueLines = {}
tsfake.lists = { { name = "Mining", id = 1, items = {} } }
tsfake.names = { ["Copper Bar"] = 2840 }
tsfake.suggestNames = {
    { id = 2770, name = "Copper Ore" }, { id = 2840, name = "Copper Bar" }, { id = 2771, name = "Tin Ore" },
}
local tip = _G.GameTooltip
function tip:SetItemByID(id) self._item = id end

fake.Open()
Window:SelectTab("lists")
env.Layout()
Click(Lists.picker.rows[2])
local box = Lists.addBox
suite.check("your list shows with Add Item:", Text(Lists.title) == "Mining" and box:IsShown())

-- Typing: one key at a time, as the game sends them.
local function Type(text)
    box:SetFocus()
    box:SetText(text)
    box:GetScript("OnTextChanged")(box, true)
end
local function Suggested()
    local names = {}
    local pop = Lists.suggest
    if not (pop and pop:IsShown()) then return names end
    for _, row in ipairs(pop.list.rows) do
        if row:IsShown() then names[#names + 1] = Text(row.cells.name) end
    end
    return names
end
local function Asked(name)
    local n = 0
    for _, call in ipairs(tsfake.calls) do if call[1] == name then n = n + 1 end end
    return n
end
local function Arrow(key) box:GetScript("OnArrowPressed")(box, key) end
local function Picked()
    for i, row in ipairs(Lists.suggest.list.rows) do if row:IsShown() and row.isPicked then return i end end
end

tsfake.Clear()
box:GetScript("OnEditFocusGained")(box)
suite.check("the box getting the keyboard starts the name index", Asked("BuildNames") == 1)
Type("c") Type("co") Type("cop") Type("copper")
suite.check("nothing shows mid-word", #Suggested() == 0)
env.RunTimers(0.2)
local names = Suggested()
suite.check("a moment after the last key, the names show", #names == 2 and names[1] == "Copper Ore"
    and names[2] == "Copper Bar", table.concat(names, ", "))
suite.check("looked up once for the burst of keys", Asked("Suggest") == 1, Asked("Suggest"))
local row = Lists.suggest.list.rows[1]
suite.check("each with its icon", row.icon:GetTexture() == 134566, tostring(row.icon:GetTexture()))
suite.check("its name in its quality's color", select(1, row.cells.name:GetTextColor()) == 1)

-- Above the box, over the rows, at least as wide as the box.
env.Layout()
local pop = Lists.suggest
suite.check("it opens above the box", pop:GetBottom() >= box:GetTop(), pop:GetBottom() .. " " .. box:GetTop())
suite.check("as wide as the box and Add", pop:GetLeft() == box:GetLeft() and pop:GetRight() == Lists.add:GetRight())
suite.check("over the list's rows", pop:GetFrameLevel() > Lists.items:GetFrameLevel())

-- A count typed with the name is left out of the look-up.
tsfake.Clear()
Type("copper 20")
env.RunTimers(0.2)
local call = tsfake.Called("Suggest")
suite.check("a count typed is left out of the look-up", call and call[2] == "copper", call and call[2])

-- Up and Down walk them, round the ends.
Arrow("DOWN")
suite.check("Down picks the first", Picked() == 1, tostring(Picked()))
Arrow("DOWN")
suite.check("Down again the next", Picked() == 2, tostring(Picked()))
Arrow("DOWN")
suite.check("past the last, back to the first", Picked() == 1, tostring(Picked()))
Arrow("UP")
suite.check("Up from the first, the last", Picked() == 2, tostring(Picked()))

-- Tab fills the picked name in, keeping the count.
box:GetScript("OnTabPressed")(box)
suite.check("Tab fills in the name and keeps the count", box:GetText() == "Copper Bar 20", box:GetText())

-- Enter with one picked puts that one on the list, with the count.
Type("copper 20")
env.RunTimers(0.2)
Arrow("DOWN") Arrow("DOWN")
tsfake.Clear()
box:GetScript("OnEnterPressed")(box)
call = tsfake.Called("Add")
suite.check("Enter adds the picked name with its count", call and call[2] == 1 and call[3] == 2840 and call[4] == 20,
    call and table.concat({ tostring(call[3]), tostring(call[4]) }, " "))
suite.check("the box clears", box:GetText() == "")
suite.check("the names go away", not pop:IsShown())
suite.check("the keyboard stays in the box", box:HasFocus())
env.RunTimers(0.2)
suite.check("and they stay away", not pop:IsShown())

-- Enter with none picked takes the best name, as Tradeskills' box does.
Type("copper ore 5")
tsfake.Clear()
box:GetScript("OnEnterPressed")(box)
call = tsfake.Called("Add")
suite.check("Enter takes the best name for the words typed", call and call[3] == 2770 and call[4] == 5,
    call and table.concat({ tostring(call[3]), tostring(call[4]) }, " "))

-- A click on a name puts it on the list.
Type("tin")
env.RunTimers(0.2)
row = pop.list.rows[1]
row:GetScript("OnEnter")(row)
suite.check("hovering a name shows the item", tip._item == 2771, tostring(tip._item))
tsfake.Clear()
Click(row)
call = tsfake.Called("Add")
suite.check("a click puts it on the list", call and call[3] == 2771 and call[4] == 1)
suite.check("the box clears after the click", box:GetText() == "" and not pop:IsShown())

-- Escape puts the names away first, then the words.
Type("copper")
env.RunTimers(0.2)
box:GetScript("OnEscapePressed")(box)
suite.check("Escape puts the names away", not pop:IsShown() and box:GetText() == "copper")
box:GetScript("OnEscapePressed")(box)
suite.check("again clears the box and lets go", box:GetText() == "" and not box:HasFocus())

-- Leaving the box puts them away a moment later, unless it gets the
-- keyboard back (a click on a name lands after the box lets go).
Type("copper")
env.RunTimers(0.2)
box:ClearFocus()
box:GetScript("OnEditFocusLost")(box)
box:SetFocus()
env.RunTimers(0.3)
suite.check("back in the box at once, they stay", pop:IsShown())
box:ClearFocus()
box:GetScript("OnEditFocusLost")(box)
env.RunTimers(0.3)
suite.check("out of the box, they go", not pop:IsShown())

-- The index still on its way: they show once it is in.
tsfake.namesBuilt = false
Type("copper")
env.RunTimers(0.2)
suite.check("no names while the index builds", not pop:IsShown())
tsfake.namesBuilt = true
suite.check("Tradeskills was handed a look-again", type(tsfake.namesDone) == "function")
tsfake.namesDone()
suite.check("once it is in, they show", #Suggested() == 2, #Suggested())

-- Nothing to look up: a link, a number, nothing.
for _, typed in ipairs({ "|cffffffff|Hitem:2770|h[Copper Ore]|h|r", "2770", "", "  " }) do
    tsfake.Clear()
    Type(typed)
    env.RunTimers(0.2)
    suite.check("no look-up for " .. (typed:find("|H", 1, true) and "a link" or ("'" .. typed .. "'")),
        not pop:IsShown() and Asked("Suggest") == 0)
end

-- Nothing found: nothing shows.
Type("zzz")
env.RunTimers(0.2)
suite.check("nothing found, nothing shows", not pop:IsShown())

-- Another list without Add Item: the names go with the box.
Type("copper")
env.RunTimers(0.2)
Click(Lists.picker.rows[1])
suite.check("on the queue's list, no box and no names", not box:IsVisible() and not pop:IsShown())
Click(Lists.picker.rows[2])
Type("copper")
env.RunTimers(0.2)
Window:SelectTab("buy")
suite.check("another tab puts them away", not pop:IsShown())
Window:SelectTab("lists")

-- An item the game loads late takes its quality's color once it is in.
tsfake.suggestNames[#tsfake.suggestNames + 1] = { id = 2852, name = "Copper Chain Pants" }
fake.unloaded[2852] = true
Type("chain")
env.RunTimers(0.2)
local r = pop.list.rows[1].cells.name:GetTextColor()
suite.check("before it loads, plain", Text(pop.list.rows[1].cells.name) == "Copper Chain Pants" and r ~= 0.12)
fake.LoadItem(2852)
env.RunTimers(0.2)
r = pop.list.rows[1].cells.name:GetTextColor()
suite.check("once loaded, its quality's color", r == 0.12, tostring(r))

-- A Tradeskills without suggestions: nothing shows, and Add Item: works.
_G.BlackthornesTS.ShoppingLists.Suggest = nil
Type("copper")
env.RunTimers(0.2)
suite.check("without Tradeskills' names, nothing shows", not pop:IsShown())
_G.BlackthornesTS.ShoppingListsView.ParseAdd = nil
Type("Copper Bar")
tsfake.Clear()
box:GetScript("OnEnterPressed")(box)
call = tsfake.Called("Add")
suite.check("and Add Item: still adds a whole name", call and call[3] == 2840 and call[4] == 1)

suite.done()
