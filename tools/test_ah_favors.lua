-- The Favors tab: Tradeskills' buys toward the favor goal in our auction
-- house. Shown only while a goal is set; a row per listing, the next one
-- picked, Got It on those held; Buy Next asks Tradeskills for a stack, pays
-- once priced, and looks up a crate on our Buy tab.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_favors")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Favors, Window, Buy = ns.AuctionFavors, ns.AuctionWindow, ns.AuctionBuy
local ts = _G.BlackthornesTS

local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Text(fs) return env.Plain(fs._text) end

fake.Open()
suite.check("no Favors tab without a goal", not Window.tabButtons.favors:IsShown())
fake.Close()

tsfake.favorPlan = { goal = 40, have = 12, gold = 32000 }
tsfake.favorSteps = {
    { itemID = 2840, count = 1, price = 9000, done = true, crate = true },
    { itemID = 2589, count = 20, price = 400, done = false },
    { itemID = 2840, count = 1, price = 9000, done = false, crate = true },
}
tsfake.favorLeft = 2
tsfake.favorKind = { [2840] = "search" }

fake.Open()
suite.check("a Favors tab while a goal is set", Window.tabButtons.favors:IsShown()
    and Text(Window.tabButtons.favors.text) == "Favors")
suite.check("Favors before Snipe", Window.defs.favors.order < Window.defs.snipe.order)
Window:SelectTab("favors")
env.Layout()
local rows = Favors.list.rows
suite.check("a row per listing", #Favors.list.data == 3)
suite.check("one held says Got It", Text(rows[1].cells.state) == "Got It")
suite.check("the next one says Next and is picked", Text(rows[2].cells.state) == "Next"
    and Favors.list.data[2].isNext == true and Text(rows[3].cells.state) == "")
suite.check("a stack shows how many", Text(rows[2].cells.name):find("^20 ") ~= nil)
suite.check("what it costs, in its own column", env.CoinsText({ coins = rows[2].priceCoins }) == "4s"
    and Text(Favors.list.headings.price.text) == "Price")
suite.check("favor so far and gold to go", Text(Favors.have) == "12 of 40 favor"
    and Text(Favors.togo) == "about 3g 20s to go")
suite.check("what is left", Text(Favors.note) == "2 left for your goal.")
suite.check("Buy Next ready", Text(Favors.buy.label) == "Buy Next" and Favors.buy:IsEnabled())

-- A stack: Tradeskills' own code asks for it from the click.
Click(Favors.buy)
suite.check("Buy Next asks Tradeskills for the stack", tsfake.Called("FavorBuyNext") ~= nil)
ts.FavorsView.pending = { itemID = 2589, count = 20, phase = "quoted", total = 8200 }
ts.PostPanel:Refresh()
env.RunTimers(0.2)
suite.check("once priced it says Pay", Text(Favors.buy.label) == "Pay 82s 0c" and Favors.buy:IsEnabled())
ts.FavorsView.pending = { itemID = 2589, count = 20, phase = "asking" }
ts.PostPanel:Refresh()
env.RunTimers(0.2)
suite.check("while asking it waits", not Favors.buy:IsEnabled())
ts.FavorsView.pending = nil

-- A crate: looked up on our Buy tab.
tsfake.favorSteps[2].done = true
tsfake.favorLeft = 1
ts.PostPanel:Refresh()
env.RunTimers(0.2)
local before = tsfake.Count("FavorBuyNext")
Click(Favors.buy)
env.RunTimers(2.5)
suite.check("a crate is looked up on our Buy tab", Window.current == "buy"
    and tsfake.Count("FavorBuyNext") == before)
local call = fake.Called("SearchForItemKeys")
suite.check("that crate exactly", call and call[1][1].itemID == 2840)

-- All bought, and the goal reached.
Window:SelectTab("favors")
for _, step in ipairs(tsfake.favorSteps) do step.done = true end
tsfake.favorLeft = 0
Favors:Draw()
suite.check("all bought says what to do next",
    Text(Favors.note) == "All bought. Fill the crates and take them to the Supply Officer."
    and not Favors.buy:IsEnabled())
tsfake.favorSteps, tsfake.favorPlan = {}, { goal = 40, have = 40, reached = true }
Favors:Draw()
suite.check("the goal reached", Favors.list.emptyText == "Favor goal reached!")

suite.done()
