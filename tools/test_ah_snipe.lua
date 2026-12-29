-- The Snipe tab: Tradeskills' deal hunter in our auction house. Shown only
-- while Tradeskills shows Snipe; its settings are Tradeskills' saved keys;
-- the finds come in Snipe's own order and hold still under the mouse; Buy,
-- the x, Buy It and Start Sniping go to Snipe's own code.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_snipe")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Snipe, Window = ns.AuctionSnipe, ns.AuctionWindow
local ts = _G.BlackthornesTS

local Click, Text = env.Click, env.Text

ts.Snipe.finds = {
    { itemID = 2840, price = 200, worth = 500, qty = 20, kind = "priced" },
    { itemID = 2589, price = 80, worth = 100, qty = 1, left = 3, kind = "priced", fromScan = true },
}

fake.Open()
suite.check("a Snipe tab while Tradeskills shows Snipe", Window.tabButtons.snipe:IsShown()
    and Text(Window.tabButtons.snipe.text) == "Snipe")
Window:SelectTab("snipe")
env.Layout()
suite.check("Snipe readies deals by our list", ts.Snipe.viewShown == true and ts.Snipe.topFn ~= nil
    and ts.Snipe.topFn() == ts.Snipe.finds[1])
env.RunTimers(0.1)
-- On a view with no wheel job (Logic/AuctionWheel.lua), never its Snipe view.
suite.check("the drawer's own view stands down", ts.PostPanel.view == "buy", ts.PostPanel.view)

-- The settings, from Tradeskills' saved keys.
suite.check("Spending Cap: shows its key", Snipe.cap:GetCopper() == 50000)
suite.check("Snipe Below: shows its key", Snipe.pct:GetText() == "60")
suite.check("Watch: picks Priced Items", Snipe.watchButtons[1].style == "chosen" and Snipe.watchButtons[1].wash:IsShown()
    and Snipe.watchButtons[3].style == "plain")
suite.check("List: only on My Lists", not Snipe.picker:IsShown())
suite.check("Snipe Sound: on unless turned off", Snipe.sound:IsOn())

-- The finds.
local rows = Snipe.finds.rows
suite.check("a row per find, in Snipe's order", #Snipe.finds.data == 2 and rows[1].data.itemID == 2840)
suite.check("price, average and how far under", env.CoinsText({ coins = rows[1].priceCoins }) == "2s"
    and env.CoinsText({ coins = rows[1].worthCoins }) == "5s" and Text(rows[1].cells.deal) == "60% under")
suite.check("how many under the name", Text(rows[1].detail) == "x20")
suite.check("a find from the last scan says so", Text(rows[2].detail):find("3 left", 1, true) ~= nil
    and Text(rows[2].detail):find("Last Scan", 1, true) ~= nil)
suite.check("Buy It ready, Start Sniping", Text(Snipe.buyTop.label) == "Buy It" and Snipe.buyTop:IsEnabled()
    and Text(Snipe.go.label) == "Start Sniping")
suite.check("what was spent", Text(Snipe.summary) == "Spent: 0c of 5g")

-- A row's Buy and x go to Snipe's own code.
suite.check("the x is the close gem's bold X", rows[2].ignore.mark
    and rows[2].ignore.mark:GetTexture():find("close_x") ~= nil)
Click(rows[1].buy)
suite.check("Buy goes to Snipe's own row buy", tsfake.Called("RowBuy") and tsfake.Called("RowBuy")[2] == 2840)
Click(rows[2].ignore)
suite.check("the x hides it from Snipe", tsfake.Called("Ignore") and tsfake.Called("Ignore")[2] == 2589)
rows[1]:GetScript("OnClick")(rows[1], "LeftButton")
suite.check("a click on a row asks as the drawer's does", tsfake.Called("ClickRow")
    and tsfake.Called("ClickRow")[2] == 2840 and tsfake.Called("ClickRow")[3] == "LeftButton")

-- A deal Snipe readied by itself: its row is picked and waits for a click.
ts.Snipe.pending = { find = ts.Snipe.finds[1], phase = "quoted", total = 4000, auto = true }
ts.SnipeView:Changed()
env.RunTimers(0.2)
suite.check("the row waiting keeps its price and how far under", Text(rows[1].cells.deal) == "60% under"
    and env.CoinsText({ coins = rows[1].priceCoins }) == "2s" and rows[1].isPicked == true)
suite.check("its button says Buy; the total is on the big button", Text(rows[1].buy.label) == "Buy"
    and rows[1].buy:IsEnabled() and rows[1].buy.style == "plain")
-- Every other state keeps its own words on the row, as Tradeskills says them.
local function RowSays(change)
    for key, value in pairs(change) do ts.Snipe.pending[key] = value end
    ts.SnipeView:Changed()
    env.RunTimers(0.2)
    return Text(rows[1].buy.label)
end
suite.check("after the player's own click it says what the next click costs",
    RowSays({ auto = false }) == "Buy 20 for 1g 20s" and RowSays({ fromClick = true }) == "Pay 1g 20s")
suite.check("a price that ran out says so", RowSays({ phase = "expired" }) == "Check Price Again")
suite.check("while the game is asked it says Checking", RowSays({ phase = "asking" }) == "Checking"
    and not rows[1].buy:IsEnabled())
ts.Snipe.armed = ts.Snipe.pending
suite.check("past Double Check Over it says Confirm", RowSays({ phase = "quoted" }) == "Confirm")
ts.Snipe.armed = nil
RowSays({ fromClick = false, auto = true })
suite.check("other rows wait", not rows[2].buy:IsEnabled())
suite.check("Buy It follows Snipe", Text(Snipe.buyTop.label) == "Asking" and not Snipe.buyTop:IsEnabled())
tsfake.holdShare = 0.5
Snipe:DressHold()
suite.check("a material's price time shows under Buy", rows[1].hold:IsShown() and not rows[2].hold:IsShown())
tsfake.holdShare = nil
Snipe:DressHold()
suite.check("and goes when it runs out", not rows[1].hold:IsShown())
ts.Snipe.pending = nil
ts.SnipeView:Changed()
env.RunTimers(0.2)

-- The list holds still under the mouse; new finds wait and are counted.
rows[1]:GetScript("OnEnter")(rows[1])
suite.check("the mouse on a row holds the list", ts.SnipeView.held ~= nil)
table.insert(ts.Snipe.finds, 1, { itemID = 4306, price = 30, worth = 90, qty = 1, kind = "priced" })
ts.SnipeView:Changed()
env.RunTimers(0.2)
suite.check("a new find waits", #Snipe.finds.data == 2 and rows[1].data.itemID == 2840)
suite.check("and is counted", Snipe.newer:IsShown() and Text(Snipe.newer.label) == "1 new")
rows[1]:GetScript("OnLeave")(rows[1])
env.RunTimers(0.2)
suite.check("leaving lets it go", ts.SnipeView.held == nil and #Snipe.finds.data == 3
    and not Snipe.newer:IsShown())

-- Start Sniping: the cap locks; the pass shows.
tsfake.pass = { 40, 400 }
Click(Snipe.go)
env.RunTimers(0.2)
suite.check("Start Sniping starts Snipe", tsfake.Called("Start") and Text(Snipe.go.label) == "Stop")
suite.check("the cap holds while it runs", Snipe.cap.boxes[1]._alpha == 0.5)
suite.check("how far the pass is", Text(Snipe.pass) == "Checked 40 of 400. A full pass takes about 3m."
    and Snipe.fill:IsShown())
Click(Snipe.go)
env.RunTimers(0.2)
suite.check("Stop stops it", tsfake.Called("Stop") and Text(Snipe.go.label) == "Start Sniping"
    and Snipe.cap.boxes[1]._alpha == 1)

-- Buy It: Snipe's own Buy Top.
Click(Snipe.buyTop)
suite.check("Buy It goes to Snipe", tsfake.Called("BuyNext") ~= nil)

-- Settings write Tradeskills' keys.
env.Type(Snipe.cap.gold, "12")
suite.check("Spending Cap: saves to Tradeskills", tsfake.config.snipeCap == 120000)
Snipe.pct:SetText("99")
Snipe.pct:GetScript("OnEditFocusLost")(Snipe.pct)
suite.check("Snipe Below: stops at 95", tsfake.config.snipePct == 95 and Snipe.pct:GetText() == "95")
ts.Snipe.finds[1].kind = "vendor"
Click(Snipe.watchButtons[3])
suite.check("Below Vendor: the headings change", tsfake.config.snipeWatch == "vendor"
    and Text(Snipe.finds.headings.average.text) == "Vendor" and Text(Snipe.finds.headings.deal.text) == "Profit")
suite.check("and Snipe Below: has no say", Snipe.pct._alpha == 0.5)
local vendorRow = Snipe.finds.rows[1]
suite.check("a vendor find shows its profit", vendorRow.data.kind == "vendor"
    and Text(vendorRow.cells.deal) == "" and env.CoinsText({ coins = vendorRow.dealCoins }) ~= "")
tsfake.lists = { { name = "Tailoring", id = 7, items = {} } }
Click(Snipe.watchButtons[4])
suite.check("My Lists shows List:", Snipe.picker:IsShown() and #Snipe.picker.data == 2
    and Text(Snipe.picker.rows[2].cells.name) == "Tailoring")
Click(Snipe.picker.rows[2])
suite.check("a list picked saves its id", tsfake.config.snipeList == 7)
Click(Snipe.picker.rows[1])
suite.check("All Lists saves none", tsfake.config.snipeList == nil)
Click(Snipe.sound)
suite.check("Snipe Sound: saves to Tradeskills", tsfake.config.snipeSound == false)

-- Sorting is Snipe's own.
Click(Snipe.finds.headings.price)
env.RunTimers(0.2)
suite.check("a heading sorts Snipe's list", ts.SnipeView.sortKey == "price"
    and Snipe.finds.headings.price.arrow:IsShown())

-- A random suffix ("of the Monkey", 2026-12-28): the row says which, and the
-- hover is one auction's own card, its stats in it, from Tradeskills.
local MONKEY = "|cff1eff00|Hitem:2852::::::::18:1485:::1:12721|h[Copper Chain Pants of the Monkey]|h|r"
local tip, drawn = _G.GameTooltip, nil
function tip:SetHyperlink(link, _, _, hideVendor) drawn = { "link", link, hideVendor } end
function tip:SetItemByID(id) drawn = { "id", id } end
local function Hover(find)
    ts.Snipe.finds = { find }
    ts.SnipeView:Hold(false)
    ts.SnipeView:Changed()
    env.RunTimers(0.2)
    drawn = nil
    rows[1]:GetScript("OnEnter")(rows[1])
    return drawn or {}
end
local find = { itemID = 2852, suffix = 14455, price = 9758, worth = 14201, qty = 1, kind = "priced" }
ts.Prices = ts.Prices or {}
ts.Prices.SuffixName = function(id, suffix)
    return id == 2852 and suffix == 14455 and "Copper Chain Pants of the Monkey" or nil
end
ts.Snipe.LinkOf = function(asked) return asked == find and MONKEY or nil end
local got = Hover(find)
suite.check("a suffix's hover is one auction's own card", got[1] == "link" and got[2] == MONKEY, tostring(got[1]))
suite.check("its row says of the Monkey", Text(rows[1].cells.name) == "Copper Chain Pants of the Monkey",
    Text(rows[1].cells.name))
local clicked
_G.IsModifiedClick = function() return true end
_G.HandleModifiedItemClick = function(link) clicked = link end
rows[1]:GetScript("OnClick")(rows[1], "LeftButton")
_G.IsModifiedClick, _G.HandleModifiedItemClick = nil, nil
suite.check("a Shift-click links that copy", clicked == MONKEY, tostring(clicked))
got = Hover({ itemID = 2589, price = 80, worth = 100, qty = 1, kind = "priced" })
suite.check("a plain find's hover is the item's card", got[1] == "id" and got[2] == 2589)
ts.Snipe.LinkOf = nil
suite.check("no auction to show: the item's card", Hover(find)[1] == "id")
ts.SnipeView:Hold(false)

-- Leaving the tab: Snipe no longer readies for our list.
Window:SelectTab("buy")
suite.check("leaving stops readying for our list", ts.Snipe.viewShown == false and ts.Snipe.topFn == nil)

-- Snipe off in Tradeskills: no tab.
tsfake.config.snipeTab = false
Window:BuildTabs()
suite.check("no Snipe tab while Tradeskills hides Snipe", not Window.tabButtons.snipe:IsShown())
tsfake.config.snipeTab = true
ts.Snipe = nil
Window:BuildTabs()
suite.check("no Snipe tab when Snipe isn't there", not Window.tabButtons.snipe:IsShown())

suite.done()
