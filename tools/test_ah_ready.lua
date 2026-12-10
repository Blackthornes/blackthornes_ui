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

local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Wait() env.RunTimers(2.5) end
local function Text(fs) return env.Plain(fs._text) end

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
    and Text(Ready.list.rows[1].cells.name) == "Copper Bar")
local first, second, third = Ready.list.rows[1], Ready.list.rows[2], Ready.list.rows[3]
suite.check("the price line: how many at what", Text(first.detail):find("20 of 25 @ 3s 80c", 1, true) ~= nil,
    Text(first.detail))
suite.check("and what it comes to", Text(first.detail):find("=  76s 0c", 1, true) ~= nil)
local red = second.cells.name._textColor
suite.check("a row at a loss is red", red and red[1] > 0.9 and red[2] < 0.5)
suite.check("a held row says why", Text(third.detail) == "Keep on Hand: 20")
suite.check("List reads Tradeskills' word", Text(first.list.label) == "List")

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
suite.check("no wait, no strip", not Ready.waitCount:IsShown() and not Ready.sellWaiting:IsShown())

-- The x hides the item, as the drawer's does.
tsfake.Clear()
Click(first.hide)
suite.check("x hides it in Tradeskills", tsfake.Called("SetIgnored") and tsfake.Called("SetIgnored")[2] == 2840)
suite.check("and says where it went", tostring(tsfake.printed):find("Copper Bar", 1, true) ~= nil)
tsfake.SetLines(lines)
env.RunTimers(0.2)
suite.check("Hidden (1) shows", Ready.hidden:IsShown() and Text(Ready.hidden.label) == "Hidden (1)")
Click(Ready.hidden)
suite.check("Hidden opens Tradeskills' list", tsfake.Called("ToggleHidden") ~= nil)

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
suite.check("empty says Tradeskills' words", Text(Ready.list.empty) == "Nothing in your bags with a known price.")

-- A Tradeskills without these calls: In Your Bags, as before.
Window.frame:Hide()
tsfake.ts.PostPanel.ListNext = nil
fake.Open()
Window:SelectTab("sell")
Wait()
suite.check("no Ready to Sell without its calls", not Ready.shown and Sell.bags:IsShown())
suite.check("no worth either", not Window.frame.worth:IsShown())

suite.done()
