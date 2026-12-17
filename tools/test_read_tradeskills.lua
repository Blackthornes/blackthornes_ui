-- Tradeskills' readouts: the gold you have and made today, crafts queued,
-- and auctions sold since the last look.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("read_tradeskills")

local calls = {}
local function Note(what) calls[#calls + 1] = what end
local total, today, queued = 1590000, 100000, 4
local function FakeTS()
    return {
        L = setmetatable({}, { __index = function(_, k) return k end }),
        GoldGoal = {
            Total = function() return total, 3 end,
            Today = function() return today end,
        },
        Queue = {
            Count = function() return queued end,
            ShowQueue = function() Note("queue") end,
        },
        GoldGoalUI = {
            frame = { IsShown = function() return true end },
            -- As Tradeskills: the card is made on its first show.
            ShowCard = function(self)
                Note("card")
                self.card = self.card or { shown = false, IsShown = function(c) return c.shown end }
                self.card.shown = true
            end,
            HideCard = function(self)
                Note("hide card")
                if self.card then self.card.shown = false end
            end,
        },
        UI = {
            Show = function() Note("show") end,
            SelectTab = function(_, key) Note("tab " .. key) end,
        },
    }
end

local ns = env.Load(nil, { before = function() _G.BlackthornesTS = FakeTS() end })
local Readouts, TS = ns.Readouts, ns.Read.Tradeskills
suite.check("Tradeskills' read file loads", type(TS) == "table")

local function Text(key)
    local w = Readouts.widgets[key]
    if not (w and w:IsVisible()) then return nil end
    local text = env.Plain(w.text._text)
    if w.tail and w.tail:IsShown() then text = text .. " " .. env.Plain(w.tail._text) end
    return text
end
local function Refresh()
    Readouts:RefreshAll()
end

suite.check("gold and today", Text("tradeskills.gold") == "159g +10g today", Text("tradeskills.gold"))
today = 0
Refresh()
suite.check("nothing made today: gold alone", Text("tradeskills.gold") == "159g", Text("tradeskills.gold"))
today = -52000
Refresh()
suite.check("gold spent today", Text("tradeskills.gold") == "159g -5g today", Text("tradeskills.gold"))
local raw = Readouts.widgets["tradeskills.gold"].tail._text
suite.check("spent is in red", raw:find(ns.Theme.Code("bad"), 1, true) ~= nil)
local goldW = Readouts.widgets["tradeskills.gold"]
suite.check("gold today leads, one size up", Readouts.defs["tradeskills.gold"].big == true
    and goldW.text._fontSize == ns.Theme.sizes.fontBig, goldW.text._fontSize)
suite.check("what you made today stays the bar's size", goldW.tail._fontSize == ns.Theme.sizes.font, goldW.tail._fontSize)
local _, textB, _, textH = env.Rect(goldW.text)
local _, tailB, _, tailH = env.Rect(goldW.tail)
suite.near("the big number is lifted onto the rest's line", (textB + textH / 2) - (tailB + tailH / 2), ns.Readouts.Lift(), 0.01)
suite.check("the coin sits a little off the big number", goldW.text._text:find(":0:0:2:0|t", 1, true) ~= nil, goldW.text._text)
local textL, _, textW = env.Rect(goldW.text)
local tailL = env.Rect(goldW.tail)
suite.near("what was made today moves on by as much", tailL - (textL + textW), ns.Theme.sizes.readoutGap + 2, 0.01)
suite.check("the words have a soft shadow", goldW.text._shadow and goldW.text._shadow[2] < 0 and goldW.tail._shadow ~= nil)
today = 4500
Refresh()
suite.check("under a gold today shows silver", Text("tradeskills.gold") == "159g +45s today", Text("tradeskills.gold"))
total = 4250
today = nil
Refresh()
suite.check("under a gold in all shows silver and copper", Text("tradeskills.gold") == "42s 50c", Text("tradeskills.gold"))
total, today = 1590000, 100000
Refresh()

suite.check("crafts queued", Text("tradeskills.queue") == "4 to craft", Text("tradeskills.queue"))
queued = 0
Refresh()
suite.check("nothing queued: hidden", Text("tradeskills.queue") == nil)
queued = 4
Refresh()

suite.check("nothing sold: hidden", Text("tradeskills.sold") == nil)
ns.Sold:Add(3)
Refresh()
suite.check("sold since the last look", Text("tradeskills.sold") == "3 sold", Text("tradeskills.sold"))

-- Clicks.
local function Click(key)
    calls = {}
    local w = Readouts.widgets[key]
    w:GetScript("OnClick")(w, "LeftButton")
    return table.concat(calls, ", ")
end
suite.check("gold opens the Goblin Gold card", Click("tradeskills.gold") == "card", table.concat(calls, ", "))
suite.check("a second click puts it away", Click("tradeskills.gold") == "hide card", table.concat(calls, ", "))
_G.BlackthornesTS.GoldGoalUI.frame = nil
suite.check("with no Goblin Gold bar, gold opens the Sales tab", Click("tradeskills.gold") == "show, tab sales", table.concat(calls, ", "))
suite.check("crafts open the queue", Click("tradeskills.queue") == "queue", table.concat(calls, ", "))
suite.check("sold opens the Sales tab", Click("tradeskills.sold") == "show, tab sales", table.concat(calls, ", "))
env.RunTimers(1)
suite.check("opening the sales clears the count", ns.Sold:Count() == 0 and Text("tradeskills.sold") == nil)

-- A raising call hides only its own readout.
_G.BlackthornesTS.Queue.Count = function() error("boom") end
Refresh()
suite.check("a raising queue hides the queue", Text("tradeskills.queue") == nil)
suite.check("gold stays", Text("tradeskills.gold") ~= nil)

-- No Tradeskills: no group.
local ns2 = env.Load()
ns2.Sold:Add(2)
ns2.Readouts:RefreshAll()
local any = false
for key, w in pairs(ns2.Readouts.widgets) do
    if key:find("^tradeskills") and w:IsVisible() then any = true end
end
suite.check("no Tradeskills: no readouts", not any)
suite.check("no Tradeskills: not there", not ns2.Read.Tradeskills:Present())

-- At the auction house: the price call, the gate, the drawer and the scan.
local TS2 = ns2.Read.Tradeskills
suite.check("no Tradeskills: no price", TS2:Price(2840) == nil)
suite.check("no Tradeskills: no gate", TS2:Gate() == nil)
suite.check("no Tradeskills: no scan", not TS2:CanScan())
suite.check("no Tradeskills: no scan line", TS2:ScanStatus() == nil)
suite.check("no Tradeskills: no window to close", TS2:CloseItsAuctionWindow() == false)
suite.check("no Tradeskills: no scan watch", not TS2:WatchScanStarts(function() end))
suite.check("no Tradeskills: no wheel", not TS2:WheelOn() and not TS2:SnipeWheelOn())
suite.check("no Tradeskills: no drawer to move", TS2:SetDrawerView("buy") == false and TS2:DrawerView() == nil)
suite.check("no Tradeskills: the wheel gap still has a value", TS2:WheelGap() == 0.35)
suite.check("no Tradeskills: nothing to ask before its wheel", TS2:WheelFirst(function() return true end) == false)
suite.check("no Tradeskills: no searches to watch", not TS2:WatchSearches(function() end))
suite.check("no Tradeskills: nothing for the buy box", TS2:BuyAmount(2840) == nil and TS2:BuyWarning(2840, 5, 500) == nil)
suite.check("no Tradeskills: nothing still needed", TS2:StillNeeded(2840) == nil)
TS2:Want(2840, 5)
TS2:WantMany({ [2840] = 5 })
suite.check("no Tradeskills: telling it a count does nothing", true)
suite.check("no Tradeskills: no card, trend or keep box", not TS2:ShowLineCard(nil, { itemID = 1 })
    and TS2:LineTrend({ itemID = 1 }) == nil and not TS2:OpenKeepBox({ itemID = 1 }) and not TS2:HoldsBack({ itemID = 1 }))
suite.check("no Tradeskills: no Price History", not TS2:HasPriceHistory() and not TS2:OpenPriceHistory(1))
suite.check("no Tradeskills: nothing kept", not TS2:KeepPrice(1, 500) and not TS2:KeepQuantity(1, 5, 10))
suite.check("no Tradeskills: a Shift-click lists the row's own amount", TS2:AnywayQuantity({ postQuantity = 4 }) == 4)
TS2:OpenFullWindow()
TS2:PostCrafted("LeftButton")
suite.check("no Tradeskills: no percent of value", not TS2:PercentOn() and TS2:AuctionValue(2840) == nil
    and TS2.Percent(100, nil) == nil and TS2.Percent(100, 0) == nil and TS2.Percent(349, 400) == 87)
TS2:StartBuySets(1, 500)
TS2:PressSet(1)
TS2:StopBuySets()
suite.check("no Tradeskills: no Buy Sets", not TS2:HasBuySets() and TS2:BuySetsRun(1) == nil
    and not TS2:WatchBuySets(function() end))
suite.check("no Tradeskills: no Sale Total, Full Window or Post Crafted", TS2:SaleTotal() == nil
    and not TS2:CanOpenFullWindow() and not TS2:PostCraftedOn() and TS2:PostCraftedState() == nil)
local scanned = 0
local watcher
_G.BlackthornesTS = {
    AHQueue = { Request = function() end },
    UI = { TriggerScan = function() scanned = scanned + 1 end },
    Scanner = { isScanning = false },
    Prices = { WatchScans = function(_, fn) watcher = fn; return true end },
}
_G.BlackthornesTS_API = { GetPrice = function(id) if id == 2840 then return 392 end if id == 1 then error("boom") end end }
suite.check("Tradeskills' value through its public call", TS2:Price(2840) == 392)
suite.check("a call that raises is nil", TS2:Price(1) == nil)
suite.check("an unknown item is nil", TS2:Price(3) == nil)
suite.check("its gate", TS2:Gate() == _G.BlackthornesTS.AHQueue)
suite.check("its scan can be started", TS2:CanScan() and TS2:Scan() and scanned == 1)
suite.check("not scanning", not TS2:IsScanning())
_G.BlackthornesTS.Scanner.isScanning = true
suite.check("scanning", TS2:IsScanning())
suite.check("scans can be watched", TS2:WatchScans(function() end) and type(watcher) == "function")
suite.check("a scan with no status call still shows as scanning", TS2:ScanStatus() and TS2:ScanStatus().text == "Scanning")
_G.BlackthornesTS.Scanner.GetScanStatus = function() error("renamed inside") end
suite.check("a status call that raises still shows as scanning", TS2:ScanStatus() and TS2:ScanStatus().text == "Scanning")
_G.BlackthornesTS.Scanner.GetScanStatus = function() return { text = "Scanning page 2 (1 read)", fraction = 7 } end
suite.check("a share past the end is kept to a full bar", TS2:ScanStatus().fraction == 1)
_G.BlackthornesTS.Scanner.GetScanStatus = nil
suite.check("a missing hover call gives words, not an error", type(TS2:ScanHover()) == "string")
suite.check("no window opened for the auction house: nothing closed", TS2:CloseItsAuctionWindow() == false)
suite.check("no drawer yet", TS2:Drawer() == nil)
_G.BlackthornesTSPostPanel = env.New("Frame", UIParent, "BlackthornesTSPostPanel")
suite.check("the drawer", TS2:Drawer() == _G.BlackthornesTSPostPanel)
_G.BlackthornesTSPostPanel = nil

-- The buy box: a call that raises or is missing fills nothing.
_G.BlackthornesTS.BuyQuantity = { WantFor = function() error("renamed inside") end }
suite.check("a buy box call that raises fills nothing", TS2:BuyAmount(2840) == nil)
suite.check("and says nothing still needed", TS2:StillNeeded(2840) == nil)
_G.BlackthornesTS.BuyQuantity = {
    WantFor = function(_, id) return { itemID = id, quantity = 7 } end,
    StillNeeded = function(_, id, fallback) return fallback end,
}
suite.check("what the list still needs", TS2:BuyAmount(2840) == 7)
suite.check("still needed, for our Buy list", TS2:StillNeeded(2840) == 7 and TS2:StillNeeded("2840") == nil)
suite.check("only for the item it searched for", TS2:BuyAmount("2840") == nil)
_G.BlackthornesTS.ShoppingLists = { MaxPayFor = function() return 100 end }
suite.check("a Most I'll Pay with no listings to count fills nothing", TS2:BuyAmount(2840) == nil)
_G.BlackthornesTS.BuyQuantity.OnShoppingList = function() return true end
suite.check("a missing Judge gives no warning", TS2:BuyWarning(2840, 5, 500) == nil)
_G.BlackthornesTS.BuyQuantity.Judge = function() return { live = 500, estimate = 100 } end
suite.check("a warning missing its numbers is left out", TS2:BuyWarning(2840, 5, 500) == nil)

-- The top of the window: a Sale Total that raises or is missing gives none.
_G.BlackthornesTS.PostPanel = { ListNext = function() end, ListRow = function() end,
    shownLines = { { itemID = 2840, postTotal = 500 } } }
_G.BlackthornesTS.Posting = { Request = function() end }
suite.check("no Sale Total module: none", TS2:SaleTotal() == nil)
_G.BlackthornesTS.SaleTotal = { Left = function() error("renamed inside") end }
suite.check("a Sale Total that raises: none", TS2:SaleTotal() == nil)
_G.BlackthornesTS.SaleTotal = { Left = function() return 500, 1 end, IsOn = function() return false end }
suite.check("its switch off: none", TS2:SaleTotal() == nil)
_G.BlackthornesTS.SaleTotal = { Left = function() return 500, 1 end, listed = "x" }
local sale = TS2:SaleTotal()
suite.check("a bad listed count reads as nothing listed", sale and sale.total == 500 and sale.listed == 0
    and sale.confirming == false)
_G.BlackthornesTS.UI.POST_CRAFTED_BUTTON = true
suite.check("Post Crafted on with no Posting call: off", not TS2:PostCraftedOn())
_G.BlackthornesTS.Posting.GetNextPostable = function() error("renamed inside") end
_G.BlackthornesTS.Posting.CanPost = function() error("renamed inside") end
_G.BlackthornesTS.Print = function() end
TS2:PostCrafted("LeftButton")
local state = TS2:PostCraftedState()
suite.check("Post Crafted calls that raise: its name and a hover, no error", state and state.label == "Post Crafted")

-- The Auction Value: one that raises or reads oddly gives none.
_G.BlackthornesTS.ItemTooltip = { AuctionValue = function() error("renamed inside") end }
suite.check("an Auction Value that raises: none", TS2:AuctionValue(2840) == nil)
_G.BlackthornesTS.ItemTooltip.AuctionValue = function() return -5 end
suite.check("a value under 1: none", TS2:AuctionValue(2840) == nil)
_G.BlackthornesTS.ItemTooltip.AuctionValue = function() return 400 end
suite.check("a good value is read", TS2:AuctionValue(2840) == 400)

-- Buy Sets: a run that raises or reads oddly gives nothing odd back.
_G.BlackthornesTS.ListSets = { Start = function() end, RunFor = function() error("renamed inside") end }
suite.check("a Buy Sets run that raises: none", TS2:BuySetsRun(1) == nil)
_G.BlackthornesTS.ListSets.RunFor = function() return { phase = "ready", sets = "x", rows = { "bad", { itemID = 5, buy = 2 } } } end
_G.BlackthornesTS.ListSets.Active = function() error("renamed inside") end
local run = TS2:BuySetsRun(1)
suite.check("odd rows are left out and bad numbers read as none", run and run.sets == 0 and #run.rows == 1
    and run.rows[1].cost == 0 and run.active == nil)
-- Its wheel: ours is asked before each turn; Tradeskills' own job runs
-- when ours says no, or raises.
local lists = 0
_G.BlackthornesTS.AuctionWheel = {
    Turn = function(self, up) lists = lists + 1 return up end,
}
local wheel = _G.BlackthornesTS.AuctionWheel
local mine = false
suite.check("ours goes in before its wheel", TS:WheelFirst(function() return mine end) == true)
suite.check("ours says no: its own turn runs", wheel:Turn(true) == true and lists == 1)
mine = true
suite.check("ours takes the turn: its own is skipped", wheel:Turn(false) == true and lists == 1)
TS:WheelFirst(function() error("renamed inside") end)
suite.check("ours raises: its own turn runs", wheel:Turn(true) == true and lists == 2)
local asked = 0
TS:WheelFirst(function() asked = asked + 1 return false end)
wheel:Turn(true)
suite.check("asked again it is put in once, not twice", asked == 1 and lists == 3)

-- Ready to Sell leaves out an item hidden with its x, even while the
-- drawer's last rows still hold it. A hidden check renamed or raising
-- leaves the rows as they are.
local function Ids(rows)
    local ids = {}
    for _, row in ipairs(rows or {}) do ids[#ids + 1] = row.itemID end
    return table.concat(ids, ",")
end
_G.BlackthornesTS.PostPanel = {
    ListNext = function() end, ListRow = function() end,
    shownLines = { { itemID = 4419 }, { itemID = 6533 }, "bad", { itemID = 2840 } },
}
_G.BlackthornesTS.Posting = { Request = function() end }
suite.check("no hidden check: every row", Ids(TS2:SellLines()) == "4419,6533,2840")
_G.BlackthornesTS.Posting.IsIgnored = function(_, id) return id == 4419 or id == 6533 end
suite.check("hidden items are left out", Ids(TS2:SellLines()) == "2840")
_G.BlackthornesTS.Posting.IsIgnored = function() error("renamed inside") end
suite.check("a hidden check that raises: every row", Ids(TS2:SellLines()) == "4419,6533,2840")
_G.BlackthornesTS, _G.BlackthornesTS_API = nil, nil

suite.done()
