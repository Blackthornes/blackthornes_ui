-- Tradeskills' Ready to Sell on our Sell tab: its rows, List with its own
-- words, the x, List Next, Queue All, the switches, Hidden and the waiting
-- strip, all through Tradeskills' own calls; and without Tradeskills, In
-- Your Bags as before.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_ready")

local values = { [2840] = 392, [2852] = 21600, [2770] = 50 }
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
    _G.BlackthornesTS_API = { version = 1, GetPrice = function(id) return values[id] end }
end })
local Sell, Selling, Window, Ready = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow, ns.AuctionReady

local Click, Text, Wait = env.Click, env.Text, env.Wait

fake.Bag(0, 1, 2840, 20)
fake.Bag(0, 2, 2840, 5)
fake.Bag(1, 1, 2852, 1)
fake.Bag(1, 2, 2770, 37)

local lines = {
    { itemID = 2840, label = "Copper Bar", count = 25, maxQuantity = 25, postQuantity = 20, unitPrice = 380, postTotal = 7600 },
    { itemID = 2852, label = "Bronze Tube", count = 1, postQuantity = 1, unitPrice = 21000, postTotal = 21000, atALoss = true },
    { itemID = 2770, label = "Copper Ore", count = 37, postQuantity = 37, unitPrice = 45, postTotal = 1665,
        held = "Keep on Hand: 20", heldShort = "Kept" },
}
tsfake.SetLines(lines)

fake.Open()
Window:SelectTab("sell")
Wait()
local page = Window.pages.sell

suite.check("Ready to Sell stands in for In Your Bags", Ready.shown and not Sell.bags:IsShown()
    and Ready.list:IsShown())
suite.check("the drawer is kept on its Sell view", tsfake.ts.PostPanel.view == "sell")
suite.check("its heading", env.HasText(page, "Ready to Sell"))
suite.check("one row each, in Tradeskills' order", #Ready.list.data == 3
    and Text(Ready.list.rows[1].name) == "Copper Bar")
local first, second, third = Ready.list.rows[1], Ready.list.rows[2], Ready.list.rows[3]
suite.check("the price line: how many at what", Text(first.detail):find("20 of 25 @ 3s 80c", 1, true) ~= nil,
    Text(first.detail))
suite.check("and what it comes to", Text(first.detail):find("=  76s 0c", 1, true) ~= nil)
local red = second.name._textColor
suite.check("a row at a loss is red", red and red[1] > 0.9 and red[2] < 0.5)
suite.check("a held row says why", Text(third.detail) == "Keep on Hand: 20")
suite.check("List reads Tradeskills' word", Text(first.list.label) == "List")

-- The narrow list (the new look): the count at the right, List and the x
-- only under the mouse, in the count's place, and no row grows then.
suite.check("the rail's count of rows", Text(Sell.railCount) == "3")
suite.check("the count shows, List and the x wait for the mouse", first.count:IsShown()
    and Text(first.count) == "25" and not first.list:IsShown() and not first.hide:IsShown())
local tall = first:GetHeight()
first._mouseOver = true
first:GetScript("OnEnter")(first)
suite.check("under the mouse: List and the x in the count's place", first.list:IsShown()
    and first.hide:IsShown() and not first.count:IsShown())
first.list._mouseOver = true
first._mouseOver = true
first:GetScript("OnLeave")(first)
suite.check("the hide button wears the close gem's X", first.hide.cross:GetTexture():find("close_x") ~= nil)
suite.check("onto List itself: they stay", first.list:IsShown() and first.hide:IsShown())
first.list._mouseOver, first._mouseOver = false, false
first.list:GetScript("OnLeave")(first.list)
suite.check("off the row: they go, the count is back", not first.list:IsShown() and first.count:IsShown())
suite.check("no row grows under the mouse", first:GetHeight() == tall)
local nameRight = select(1, env.Rect(first.name)) + select(3, env.Rect(first.name))
suite.check("the name leaves room for List", nameRight <= select(1, env.Rect(first.list)) + 0.01)
GameTooltip:Hide()

-- A long name wraps and its row grows to hold it; the rest stay as they are.
local long = { itemID = 2852, label = "Abjurer's Boots of the Channeler of the Long Name", count = 1,
    postQuantity = 1, unitPrice = 21000, postTotal = 21000 }
tsfake.SetLines({ lines[1], long, lines[3] })
env.RunTimers(0.2)
suite.check("a long name takes two lines and a taller row", second:GetHeight() > first:GetHeight() + 1,
    second:GetHeight())
suite.check("its note sits under both lines", select(2, env.Rect(second.detail)) < select(2, env.Rect(second.name)))
tsfake.SetLines(lines)
env.RunTimers(0.2)

-- The switches, Waiting:, Sell All Waiting and Hidden in one row.
local y = select(2, env.Rect(Ready.switches[1]))
local oneRow = true
for _, part in ipairs({ Ready.switches[2], Ready.switches[3], Ready.switches[4], Ready.waitCount, Ready.sellWaiting }) do
    local l, b, w, h = env.Rect(part)
    oneRow = oneRow and math.abs((b + h / 2) - (y + select(4, env.Rect(Ready.switches[1])) / 2)) < 0.5
end
suite.check("the switches and the waiting count run in one row", oneRow)
local x = 0
local inOrder = true
for _, part in ipairs({ Ready.switches[1], Ready.switches[2], Ready.switches[3], Ready.switches[4], Ready.waitCount, Ready.sellWaiting }) do
    local l = env.Rect(part)
    inOrder = inOrder and l > x
    x = l
end
suite.check("left to right, in order", inOrder)

-- The top right: what it all brings, held rows left out.
suite.check("the worth beside Scan", Window.frame.worth:IsShown()
    and Text(Window.frame.worth.coins) == "2g 86s" and Text(Window.frame.worth.label) == "Ready to Sell",
    Text(Window.frame.worth.coins))

-- List: Tradeskills lists it; Shift lists it anyway.
Click(first.list)
local call = tsfake.Called("ListRow")
suite.check("List lists the row through Tradeskills", call and call[2] == 2840 and call[3] == false)
tsfake.Clear()
env.shift = true
Click(third.list)
env.shift = false
call = tsfake.Called("ListRow")
suite.check("Shift-click lists it anyway", call and call[2] == 2770 and call[3] == true)

-- List It answers the question on the row; Skip says no.
tsfake.Clear()
tsfake.asking[2840] = { itemID = 2840 }
tsfake.states[2840] = "asking"
tsfake.labels[2840] = "List It"
tsfake.SetLines(lines)
env.RunTimers(0.2)
suite.check("asking: the button reads List It", Text(first.list.label) == "List It")
suite.check("and Skip shows", first.skip:IsShown())
Click(first.list)
suite.check("List It accepts", tsfake.Called("AcceptConfirm") ~= nil and tsfake.Called("ListRow") == nil)
Click(first.skip)
suite.check("Skip skips", tsfake.Called("SkipConfirm") ~= nil)
tsfake.asking[2840], tsfake.states[2840], tsfake.labels[2840] = nil, nil, nil

-- A note that stands in for the price line.
tsfake.notes[2840] = { "Did not go up. Click List to try again.", "warn", true }
tsfake.SetLines(lines)
env.RunTimers(0.2)
suite.check("a missed listing says so", Text(first.detail) == "Did not go up. Click List to try again.")
tsfake.notes[2840] = nil

-- Butler says wait: Sell Anyway tells Butler, then lists.
tsfake.Clear()
local wait = { itemID = 2852, label = "Bronze Tube", count = 1, postQuantity = 1, unitPrice = 21000,
    postTotal = 21000, butlerWait = { short = "An alt needs it", reason = "Your alt needs it for a craft." } }
tsfake.labels[2852] = "Sell Anyway"
tsfake.SetLines({ lines[1], wait, lines[3] }, { wait })
env.RunTimers(0.2)
suite.check("the wait shows on the row", Text(second.detail):find("Butler Says Wait", 1, true) ~= nil)
Click(second.list)
suite.check("Sell Anyway tells Butler first", tsfake.Called("SellAnyway") and tsfake.Called("SellAnyway")[2] == 2852
    and tsfake.Called("ListRow") ~= nil)
suite.check("the waiting strip shows", Ready.waitCount:IsShown() and Text(Ready.waitCount.text) == "Waiting: 1"
    and Ready.sellWaiting:IsShown() and Ready.showWaiting:IsShown())
Click(Ready.sellWaiting)
suite.check("Sell All Waiting", tsfake.Called("SellAllWaiting") ~= nil)
tsfake.labels[2852] = nil
tsfake.SetLines(lines)
env.RunTimers(0.2)
suite.check("no wait: Waiting: 0, Sell All Waiting can't be pressed", Ready.waitCount:IsShown()
    and Text(Ready.waitCount.text) == "Waiting: 0" and not Ready.sellWaiting:IsEnabled())

-- The x hides the item, as the drawer's does.
tsfake.Clear()
Click(first.hide)
suite.check("x hides it in Tradeskills", tsfake.Called("SetIgnored") and tsfake.Called("SetIgnored")[2] == 2840)
suite.check("and says where it went", tostring(tsfake.printed):find("Copper Bar", 1, true) ~= nil)
-- The fake drawer's Refresh keeps its old rows, as the drawer can when it
-- does not work its list out again: the hidden item must leave ours anyway
-- (2026-12-17), and stay off it when the drawer hands the old rows over.
env.RunTimers(0.2)
local function Shows(id)
    for _, line in ipairs(Ready.list.data or {}) do
        if line.itemID == id then return true end
    end
    return false
end
suite.check("the hidden item leaves our list at once", not Shows(2840) and #Ready.list.data == 2)
tsfake.SetLines(lines)
env.RunTimers(0.2)
suite.check("and stays off it", not Shows(2840) and #Ready.list.data == 2)
suite.check("Hidden (1) shows", Ready.hidden:IsShown() and Text(Ready.hidden.label) == "Hidden (1)")
Click(Ready.hidden)
suite.check("Hidden opens Tradeskills' list", tsfake.Called("ToggleHidden") ~= nil)
-- Restored in Tradeskills' list, it comes back.
for i = #tsfake.ignored, 1, -1 do tsfake.ignored[i] = nil end
tsfake.SetLines(lines)
env.RunTimers(0.2)
suite.check("a restored item comes back", Shows(2840) and #Ready.list.data == 3
    and Ready.list.rows[1].data.itemID == 2840)

-- The switches keep Tradeskills' own keys.
local losses = Ready.switches[1]
suite.check("Hide Losses reads Tradeskills' word", Text(losses.label) == "Hide Losses:")
Click(losses)
suite.check("Hide Losses saves postHideLosses", tsfake.config.postHideLosses == true)
Click(Ready.switches[3])
suite.check("Crafted Only saves postCraftedOnly", tsfake.config.postCraftedOnly == true)
tsfake.config.listAt = "average"
tsfake.SetLines(lines)
env.RunTimers(0.2)
suite.check("Overcutting can't be used with Average Price", Ready.switches[2]:GetAlpha() < 1)
tsfake.config.listAt = nil

-- List Next and Queue All.
tsfake.Clear()
suite.check("List Next reads Tradeskills' label", Text(Ready.listNext.label) == "List Next (2 left)")
Click(Ready.listNext)
suite.check("List Next lists through Tradeskills", tsfake.Called("ListNext") ~= nil)
suite.check("no Queue All without crafts to queue", not Ready.queueAll:IsShown())
tsfake.queueable = { {}, {} }
tsfake.SetLines(lines)
env.RunTimers(0.2)
suite.check("Queue All (2)", Ready.queueAll:IsShown() and Text(Ready.queueAll.label) == "Queue All (2)")
Click(Ready.queueAll)
suite.check("Queue All queues through Tradeskills", tsfake.Called("QueueAll") ~= nil)
tsfake.ts.PostPanel.listAllCount = 0
tsfake.ts.PostPanel.listAllLabel = "List Next"
tsfake.SetLines(lines)
env.RunTimers(0.2)
suite.check("nothing to list: List Next waits", not Ready.listNext:IsEnabled())

-- A click on a row puts it in our form at Tradeskills' price and amount.
Click(first)
Wait()
suite.check("the row fills the form", Selling.item and Selling.item.itemID == 2840)
suite.check("at Tradeskills' price", Sell.price:GetCopper() == 380, Sell.price:GetCopper())
suite.check("and amount", Sell.quantityBox:GetText() == "20")
suite.check("the picked row is marked", first.isPicked)

-- A price or count typed in our form is kept as Tradeskills' own for the
-- item, so its List and List Next use it.
tsfake.Clear()
env.Type(Sell.price.boxes[2], "50")
suite.check("not told on every key", tsfake.Called("SetChosenPrice") == nil)
env.RunTimers(0.5)
local chosen = tsfake.Called("SetChosenPrice")
suite.check("a typed price is kept as Tradeskills' own", chosen and chosen[2] == 2840 and chosen[3] == 5080,
    chosen and chosen[3])
suite.check("and its drawer works its rows out again", tsfake.ts.PostPanel.refreshes > 0)
tsfake.Clear()
env.Type(Sell.quantityBox, "7")
env.RunTimers(0.5)
local count = tsfake.Called("SetChosenQuantity")
suite.check("a typed count is kept too", count and count[2] == 2840 and count[3] == 7)
tsfake.Clear()
env.Type(Sell.quantityBox, "25")
env.RunTimers(0.5)
suite.check("all of them is not kept", tsfake.Called("ClearChosenQuantity") ~= nil and tsfake.Called("SetChosenQuantity") == nil)
tsfake.Clear()
Sell.price:Clear()
env.Type(Sell.price.boxes[1], "")
env.RunTimers(0.5)
chosen = tsfake.Called("SetChosenPrice")
suite.check("a price cleared goes back to Tradeskills'", chosen and chosen[2] == 2840 and chosen[3] == nil)

-- No Price History button: the small price line stands by the name.
suite.check("no Price History button", Sell.historyButton == nil and not env.HasText(page, "Price History"))

-- The hover: Tradeskills' own card.
tsfake.Clear()
first:GetScript("OnEnter")(first)
suite.check("the hover is Tradeskills' own card", tsfake.Called("ShowRowTooltip") ~= nil
    and tsfake.Called("ShowRowTooltip")[3] == first)
local tipText = env.TipText()
suite.check("with its lines", tipText:find("In bags", 1, true) ~= nil, tipText)
first:GetScript("OnLeave")(first)
tsfake.ts.PostPanel._ShowRowTooltip = function() error("renamed inside") end
first:GetScript("OnEnter")(first)
suite.check("a card that fails falls back to ours", GameTooltip:IsShown())
first:GetScript("OnLeave")(first)
tsfake.ts.PostPanel._ShowRowTooltip = nil

-- The price trend ends the price line.
tsfake.trends = { [2840] = "|cff4fd18b+12%|r" }
tsfake.SetLines(lines)
env.RunTimers(0.2)
suite.check("the trend ends the price line", Text(first.detail):find("+12%", 1, true) ~= nil, Text(first.detail))
tsfake.trends = nil

-- The Shift look: Shift held over List on a row Tradeskills holds back.
first.list:GetScript("OnEnter")(first.list)
env.shift = true
env.Fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
suite.check("not held back: List stays List", Text(first.list.label) == "List")
env.shift = false
first.list:GetScript("OnLeave")(first.list)
third.list:GetScript("OnEnter")(third.list)
env.shift = true
env.Fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
suite.check("held back, Shift held: List Anyway", Text(third.list.label) == "List Anyway")
tipText = env.TipText()
suite.check("its hover says what a click does", tipText:find("List Anyway", 1, true)
    and tipText:find("List 37 of 37 at 45c each.", 1, true)
    and tipText:find("Lists it even though Tradeskills would hold it back. Only this one.", 1, true), tipText)
env.shift = false
env.Fire("MODIFIER_STATE_CHANGED", "LSHIFT", 0)
suite.check("Shift let go: back to its word", Text(third.list.label) == "List" and not GameTooltip:IsShown())
env.shift = true
third.list:GetScript("OnLeave")(third.list)
suite.check("mouse off: back to its word", Text(third.list.label) == "List")
env.shift = false

-- Right-click: Tradeskills' Keep on This Character box, beside the row.
tsfake.Clear()
Click(first, "RightButton")
local keep = tsfake.Called("KeepBox")
suite.check("right-click opens Tradeskills' keep box", keep and keep[2] == 2840 and keep[3] == first)
suite.check("and does not pick the row", Selling.item and Selling.item.itemID == 2840)

-- An item dropped on the tab, or handed over by the game's own window: the
-- rail still shows Ready to Sell, so its heading and count stay.
local head, count = Text(Sell.railTitle), Text(Sell.railCount)
Sell:PickFromGame(ItemLocation:CreateFromBagAndSlot(1, 2))
suite.check("the dropped item is picked", Selling.item and Selling.item.itemID == 2770)
suite.check("Ready to Sell keeps its heading after a drop", head == "Ready to Sell"
    and Text(Sell.railTitle) == head, Text(Sell.railTitle))
suite.check("and its count", Text(Sell.railCount) == count and count == tostring(#Ready.list.data),
    Text(Sell.railCount))
Sell:PickFromGame(ItemLocation:CreateFromBagAndSlot(0, 1))

-- One length for List, List Next and Post.
local durations = Sell.durationButtons
Click(durations[3])
suite.check("Duration sets Tradeskills' postDuration", tsfake.config.postDuration == 3)
tsfake.config.postDuration = 1
suite.check("and reads it", Selling:Duration() == 1)

-- Empty: Tradeskills' own words.
tsfake.emptyText = "Nothing in your bags with a known price."
tsfake.SetLines({})
env.RunTimers(0.2)
suite.check("empty says Tradeskills' words, in the middle of the rail",
    Text(Sell.railEmpty) == "Nothing in your bags with a known price." and Sell.railEmpty:IsShown())
suite.check("and no count", Text(Sell.railCount) == "")
suite.check("no List Next under an empty list", not Ready.listNext:IsShown())
tsfake.emptyText = nil
tsfake.SetLines({})
env.RunTimers(0.2)
suite.check("no words from Tradeskills: ours", Text(Sell.railEmpty) == "Nothing in your bags worth listing right now.")
suite.check("Sell All Waiting can't be pressed", not Ready.sellWaiting:IsEnabled())

-- A Tradeskills without these calls: In Your Bags, as before.
Window.frame:Hide()
tsfake.ts.PostPanel.ListNext = nil
fake.Open()
Window:SelectTab("sell")
Wait()
suite.check("no Ready to Sell without its calls", not Ready.shown and Sell.bags:IsShown())
suite.check("In Your Bags heads the rail", Text(Sell.railTitle) == "In Your Bags")
suite.check("no row of switches: the rest moves up", not Sell.top:IsShown()
    and math.abs(select(2, env.Rect(Sell.rail)) + select(4, env.Rect(Sell.rail))
        - (select(2, env.Rect(Window.frame)) + select(4, env.Rect(Window.frame)) - Sell.BODY_TOP_PLAIN)) < 0.01)
suite.check("no worth either", not Window.frame.worth:IsShown())

suite.done()
