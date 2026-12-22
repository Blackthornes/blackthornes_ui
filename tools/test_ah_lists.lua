-- The Lists tab: Tradeskills' shopping lists in our auction house. The
-- craft queue's needs, your own lists with their tools, Add Item:, Search on
-- our Buy tab, Search All; no Lists tab without Tradeskills.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_lists")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Lists, Window, Buy = ns.AuctionLists, ns.AuctionWindow, ns.AuctionBuy

local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
-- A click on Confirm, once its half second is over.
local function Confirm(button)
    env.RunTimers(0.6)
    Click(button)
end
local function Text(fs) return env.Plain(fs._text) end

tsfake.unit = { [2840] = 350, [2589] = 120 }
tsfake.have = { [2589] = 4 }
tsfake.queueLines = {
    { itemID = 2840, want = 10, have = 0, need = 10, unit = 350, cost = 3500 },
}
tsfake.lists = {
    { name = "Tailoring", id = 1, items = { { id = 2589, want = 20 }, { id = 2592, want = 5 } } },
}
tsfake.names = { ["Copper Bar"] = 2840 }

fake.Open()
suite.check("a Lists tab when Tradeskills is loaded", Window.tabButtons.lists:IsShown()
    and Text(Window.tabButtons.lists.text) == "Lists")
Window:SelectTab("lists")
local page = Window.pages.lists
suite.check("the queue's list first, then your own", #Lists.picker.data == 2
    and Text(Lists.picker.rows[1].cells.name) == "From your craft queue"
    and Text(Lists.picker.rows[2].cells.name) == "Tailoring")
suite.check("the queue's list is picked first", Text(Lists.title) == "From your craft queue")
suite.check("its row: have, want and cost", Text(Lists.items.rows[1].cells.have) == "0"
    and Text(Lists.items.rows[1].cells.want) == "10" and Text(Lists.items.rows[1].cells.cost) == "35s 0c")
suite.check("the queue offers Save as a list", Lists.tools.save:IsShown() and not Lists.tools.delete:IsShown())
suite.check("no Add Item: on the queue's list", not Lists.addBox:IsShown())
suite.check("Total: and Search All", Lists.total:IsShown() and Text(Lists.total) == "35s 0c" and Lists.searchAll:IsEnabled())

-- Search: our Buy tab, that item exactly; it opens once found.
Click(Lists.items.rows[1].search)
env.RunTimers(2.5)
suite.check("Search goes to our Buy tab", Window.current == "buy")
local call = fake.Called("SearchForItemKeys")
suite.check("for that item exactly", call and #call[1] == 1 and call[1][1].itemID == 2840)
local want = tsfake.Called("Want")
suite.check("Tradeskills hears how many are still needed, for the buy box", want and want[2] == 2840 and want[3] == 10)
fake.browse = { { itemKey = C_AuctionHouse.MakeItemKey(2840), totalQuantity = 300, minPrice = 340 } }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.2)
suite.check("and it opens in the pane", Buy.picked and Buy.picked.itemID == 2840)

-- Your own list: its tools, rows and Add Item:.
Window:SelectTab("lists")
Click(Lists.picker.rows[2])
suite.check("your list shows", Text(Lists.title) == "Tailoring")
suite.check("its tools", Lists.tools.rename:IsShown() and Lists.tools.copy:IsShown()
    and Lists.tools.rules:IsShown() and Lists.tools.delete:IsShown() and not Lists.tools.save:IsShown())
suite.check("Want is a box", Lists.items.rows[1].want:IsShown() and Lists.items.rows[1].want:GetText() == "20")
suite.check("no price yet says so", Text(Lists.items.rows[2].cells.cost) == "no price")
suite.check("an x on each row", Lists.items.rows[1].remove:IsShown())
suite.check("in the close gem's bold X", Lists.items.rows[1].remove.mark
    and Lists.items.rows[1].remove.mark:GetTexture():find("close_x") ~= nil)
suite.check("Add Item: shows", Lists.addBox:IsShown() and env.HasText(page, "Add Item:"))

local want = Lists.items.rows[1].want
want:SetText("30")
want:GetScript("OnEditFocusLost")(want)
call = tsfake.Called("SetWant")
suite.check("a new Want is saved in Tradeskills", call and call[2] == 1 and call[3] == 2589 and call[4] == 30)

Lists.addBox:SetText("Copper Bar")
Lists.addBox:GetScript("OnEnterPressed")(Lists.addBox)
call = tsfake.Called("Add")
suite.check("Add Item: adds it", call and call[3] == 2840 and #Lists.items.data == 3)
suite.check("and clears the box", Lists.addBox:GetText() == "")
Lists.addBox:SetText("Nonsense")
env.chat = {}
Lists.addBox:GetScript("OnEnterPressed")(Lists.addBox)
suite.check("an unknown name says so", env.ChatText():find("No item by that name yet", 1, true) ~= nil)

Click(Lists.items.rows[3].remove)
suite.check("x takes it off", tsfake.Called("Remove") and #Lists.items.data == 2)

Click(Lists.tools.rules)
suite.check("Rules opens Tradeskills' window", tsfake.Called("ToggleRules") and tsfake.Called("ToggleRules")[2] == 1)

-- Rename, Delete twice, New List.
Click(Lists.tools.rename)
suite.check("Rename shows the name row", Lists.nameBox:IsShown() and Lists.nameBox:GetText() == "Tailoring"
    and not Lists.title:IsShown())
Lists.nameBox:SetText("Cloth")
Click(Lists.make)
suite.check("Rename renames", tsfake.Called("Rename") and Text(Lists.title) == "Cloth" and not Lists.nameBox:IsShown())

Click(Lists.tools.delete)
suite.check("Delete asks first", Text(Lists.tools.delete.label) == "Confirm" and not tsfake.Called("Delete"))
Confirm(Lists.tools.delete)
suite.check("then deletes", tsfake.Called("Delete") and #Lists.picker.data == 1)

Click(Lists.newList)
Lists.nameBox:SetText("Herbs")
Click(Lists.make)
suite.check("New List makes it and opens it", tsfake.Called("Make") and Text(Lists.title) == "Herbs")
suite.check("an empty list says how to start", Text(Lists.items.empty) == "Make a list, then add items to it.")

-- Copy shows the line to copy.
Click(Lists.tools.copy)
suite.check("Copy shows the list's line", Lists.nameBox:GetText() == "BTS-LIST:Herbs")
Click(Lists.cancel)

-- Search All.
Click(Lists.picker.rows[1])
local before = fake.Count("SearchForItemKeys")
Click(Lists.searchAll)
env.RunTimers(2.5)
call = fake.Called("SearchForItemKeys")
suite.check("Search All looks up what is still needed", fake.Count("SearchForItemKeys") == before + 1
    and #call[1] == 1 and Window.current == "buy")
local many = tsfake.Called("WantMany")
suite.check("and tells Tradeskills each count", many and many[2][2840] == 10)

-- A click on a heading sorts the list as Tradeskills sorts a group: by it,
-- biggest first (names A to Z), then turned round, then its own order.
tsfake.queueLines = {
    { itemID = 2840, want = 10, have = 0, need = 10, unit = 350, cost = 3500 },
    { itemID = 2589, want = 20, have = 4, need = 16, unit = 120, cost = 1920 },
    { itemID = 2770, want = 5, have = 5, need = 0, unit = 50, cost = 0 },
}
Window:SelectTab("lists")
Click(Lists.picker.rows[1])
local function Order()
    local ids = {}
    for i, line in ipairs(Lists.items.data) do ids[i] = line.itemID end
    return table.concat(ids, " ")
end
suite.check("in the list's own order at first", Order() == "2840 2589 2770", Order())
local headings = Lists.items.headings
Click(headings.name)
suite.check("Item sorts A to Z", Order() == "2840 2770 2589", Order())
suite.check("with its gold line", headings.name.under:IsShown() and not headings.cost.under:IsShown())
Click(headings.name)
suite.check("then Z to A", Order() == "2589 2770 2840", Order())
suite.check("with its arrow turned", headings.name.arrow:IsShown())
Click(headings.name)
suite.check("then back to the list's own order", Order() == "2840 2589 2770" and not headings.name.under:IsShown()
    and not headings.name.arrow:IsShown(), Order())
Click(headings.cost)
suite.check("Cost sorts biggest first", Order() == "2840 2589 2770", Order())
Click(headings.cost)
suite.check("then smallest first", Order() == "2770 2589 2840", Order())
Click(headings.want)
suite.check("Want sorts biggest first", Order() == "2589 2840 2770", Order())
Click(headings.have)
suite.check("Have sorts biggest first", Order() == "2770 2589 2840", Order())
suite.check("the rows show the sorted lines", Text(Lists.items.rows[1].cells.cost) == "Got")
Click(Lists.picker.rows[2])
suite.check("another list keeps its own order", Text(Lists.title) == "Herbs" and not headings.have.arrow:IsShown())
Click(Lists.picker.rows[1])
suite.check("and each list keeps its sort", Order() == "2770 2589 2840" and headings.have.arrow:IsShown(), Order())

-- Buy Sets on your own list: Spend Up To:, then Tradeskills' run.
local ts = _G.BlackthornesTS
tsfake.lists[1].items = { { id = 2589, want = 2 }, { id = 2840, want = 1 } }
Click(Lists.picker.rows[2])
suite.check("your list with wants offers Spend Up To: and Buy Sets", Lists.spendBox:IsShown()
    and Lists.buySets:IsShown() and env.HasText(page, "Spend Up To:") and Text(Lists.buySets.label) == "Buy Sets")
suite.check("the box starts empty", Lists.spendBox.gold:GetText() == "")
suite.check("the items make room for it", Lists.items:GetHeight() < Lists.itemsHeight)
Click(Lists.picker.rows[1])
suite.check("not on the queue's list", not Lists.buySets:IsShown() and Lists.items:GetHeight() == Lists.itemsHeight)
Click(Lists.picker.rows[2])
tsfake.Clear()
Click(Lists.buySets)
suite.check("nothing typed, nothing starts", not tsfake.Called("StartSets"))
env.Type(Lists.spendBox.gold, "5")
Click(Lists.buySets)
call = tsfake.Called("StartSets")
suite.check("Buy Sets starts Tradeskills' run on that list", call and call[2] == 1 and call[3] == 50000)
env.RunTimers(0.2)
suite.check("while it reads, the tools wait", not Lists.tools.rename:IsShown() and not Lists.addBox:IsShown()
    and not Lists.buySets:IsShown())
suite.check("and Search All reads Stop", Text(Lists.searchAll.label) == "Stop" and Lists.searchAll:IsEnabled())

local run = ts.ListSets.run
run.phase, run.sets, run.total = "ready", 2, 1240
run.rows = {
    { itemID = 2589, buy = 4, cost = 480, state = "todo" },
    { itemID = 2840, buy = 2, cost = 760, state = "todo", short = true },
    { itemID = 2592, buy = 0, cost = 0 },
}
ts.ShoppingListsView:Refresh(true)
env.RunTimers(0.2)
local setRows = Lists.sets.rows
suite.check("once read, its rows take the items' place", Lists.sets:IsShown() and not Lists.items:IsShown()
    and #Lists.sets.data == 3)
suite.check("each row: how many and what it costs", Text(setRows[1].cells.name) == "Linen Cloth"
    and Text(setRows[1].cells.buy) == "4" and Text(setRows[1].cells.cost) == "4s 80c")
suite.check("the row to do next has the gold Buy", setRows[1].press:IsShown()
    and Text(setRows[1].press.label) == "Buy" and setRows[1].press.style == "main")
suite.check("a row short of listings says so", not setRows[2].press:IsShown() and setRows[2].tag:IsShown()
    and Text(setRows[2].tag) == "Only 2 Up")
suite.check("a row with nothing to buy shows no button", not setRows[3].press:IsShown() and not setRows[3].tag:IsShown())
suite.check("Sets That Fit: and its total in the foot", Lists.fit:IsShown() and Text(Lists.fit) == "2"
    and env.HasText(page, "Sets That Fit:") and Text(Lists.total) == "12s 40c")
tsfake.Clear()
Click(setRows[1].press)
suite.check("Buy goes to Tradeskills, from the click", tsfake.Called("PressSet") and tsfake.Called("PressSet")[2] == 1)
run.rows[1].state = "asking"
ts.ShoppingListsView:Refresh(true)
env.RunTimers(0.2)
suite.check("waiting on the game, the button is grey", setRows[1].press:IsShown() and setRows[1].press.waiting == true)
run.rows[1].state, run.rows[1].quote = "quoted", 500
ts.ShoppingLists.version = 1
ts.ShoppingListsView:Refresh(true)
env.RunTimers(0.2)
suite.check("with the game's price it reads Confirm", Text(setRows[1].press.label) == "Confirm"
    and setRows[1].press:IsEnabled() and Text(setRows[1].cells.cost) == "5s 0c")
run.rows[1].state = "got"
ts.ShoppingListsView:Refresh(true)
env.RunTimers(0.2)
suite.check("a bought row says Got", Text(setRows[1].tag) == "Got" and not setRows[1].press:IsShown())
suite.check("and the next row gets the gold Buy", setRows[2].press:IsShown() and setRows[2].press.style == "main")
tsfake.Clear()
Click(Lists.searchAll)
suite.check("Stop ends the run", tsfake.Called("StopSets") and not tsfake.Called("SearchForItemKeys")
    and Lists.items:IsShown() and not Lists.sets:IsShown())
suite.check("the tools come back, the amount kept", Lists.tools.rename:IsShown() and Lists.buySets:IsShown()
    and Lists.spendBox:GetCopper() == 50000 and Text(Lists.searchAll.label) == "Search All")
Click(Lists.picker.rows[1])
Click(Lists.picker.rows[2])
suite.check("each list keeps its own amount", Lists.spendBox:GetCopper() == 50000)

-- Forever has no GetItemInfo global, only C_Item's (the fake has none
-- either). An item the game hasn't loaded yet shows its number, the game is
-- asked to load it, and its name takes the number's place once it has.
suite.check("no GetItemInfo global, as on Forever", rawget(_G, "GetItemInfo") == nil)
Click(Lists.picker.rows[1])
local function NameOf(id)
    for _, row in ipairs(Lists.items.rows) do
        if row:IsShown() and row.data and row.data.itemID == id then return Text(row.cells.name) end
    end
    return nil
end
suite.check("a loaded item shows its name", NameOf(2840) == "Copper Bar", NameOf(2840))
fake.unloaded[2840] = true
Lists:Draw()
suite.check("one not loaded yet shows its number", NameOf(2840) == "#2840", NameOf(2840))
suite.check("and the game is asked to load it", (fake.loadAsked[2840] or 0) > 0)
fake.LoadItem(2840)
env.RunTimers(0.2)
suite.check("its name comes in once loaded", NameOf(2840) == "Copper Bar", NameOf(2840))
-- A burst of loads draws the list once; an item that isn't on it, never.
local refreshes = 0
local refresh = Lists.items.Refresh
Lists.items.Refresh = function(self) refreshes = refreshes + 1 return refresh(self) end
fake.unloaded[2840], fake.unloaded[2589] = true, true
Lists:Draw()
refreshes = 0
fake.LoadItem(2840)
fake.LoadItem(2589)
fake.LoadItem(9999)
env.RunTimers(0.2)
suite.check("a burst of loads draws it once", refreshes == 1, refreshes)
fake.LoadItem(2840)
env.RunTimers(0.2)
suite.check("a load it isn't waiting on draws nothing", refreshes == 1, refreshes)
Lists.items.Refresh = nil
-- An item the game can't find doesn't keep the list drawing itself.
fake.unloaded[2840] = true
Lists:Draw()
refreshes = 0
Lists.items.Refresh = function(self) refreshes = refreshes + 1 return refresh(self) end
fake.env.Fire("GET_ITEM_INFO_RECEIVED", 2840, false)
env.RunTimers(0.2)
suite.check("an item the game can't find draws nothing", refreshes == 0, refreshes)
Lists.items.Refresh = nil
fake.unloaded[2840] = nil

-- A modified click on a row links the item.
local linked
_G.IsModifiedClick = function() return true end
_G.HandleModifiedItemClick = function(link) linked = link end
Lists:Draw()
local first = Lists.items.rows[1]
first:GetScript("OnClick")(first, "LeftButton")
suite.check("a modified click links the item", type(linked) == "string" and linked:find("|Hitem:" .. first.data.itemID, 1, true) ~= nil,
    tostring(linked))
_G.IsModifiedClick, _G.HandleModifiedItemClick = nil, nil

-- Without Tradeskills there is no Lists tab.
_G.BlackthornesTS = nil
Window.frame:Hide()
fake.Open()
suite.check("no Lists tab without Tradeskills", not Window.tabButtons.lists:IsShown())

suite.done()
