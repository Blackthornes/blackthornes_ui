-- A search's answer that lands while the NEXT search still waits its turn
-- in the gate is taken as the next search's answer: AuctionSearch:Ask sets
-- state "waiting" but leaves `ours` true from the search before, so
-- OnResults reads the old answer, marks it "done", and Buy:Redraw spends
-- the list Search's autoPick on the wrong rows.
--
-- Player: types "copper" and presses Enter; a moment later (under the
-- gate's 1.2 s spacing) goes to Lists and clicks Search on Linen Cloth.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("stale_answer_autopick")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Lists, Window, Buy, Search = ns.AuctionLists, ns.AuctionWindow, ns.AuctionBuy, ns.AuctionSearch
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Row(id, n, p) return { itemKey = C_AuctionHouse.MakeItemKey(id), totalQuantity = n, minPrice = p } end

tsfake.unit = { [2589] = 120 }
tsfake.queueLines = { { itemID = 2589, want = 20, have = 0, need = 20, unit = 120, cost = 2400 } }

fake.Open()
env.RunTimers(16)
-- 1. "copper", Enter.
env.Type(Buy.box, "copper")
Buy.box:GetScript("OnEnterPressed")(Buy.box)
env.RunTimers(0.1)
suite.check("copper goes out", fake.Count("SendBrowseQuery") == 1)
-- 2. Half a second later: Lists, Search on Linen Cloth.
env.RunTimers(0.4)
Window:SelectTab("lists")
env.Layout()
Click(Lists.items.rows[1].search)
suite.check("the list's search waits its turn (spacing)", fake.Count("SearchForItemKeys") == 0)
-- 3. copper's answer lands now.
fake.browse = { Row(2840, 300, 340), Row(2770, 100, 50) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.05)
local stateAfterOld = Search:State()
-- 4. The list's search goes out and answers.
env.RunTimers(2)
suite.check("the list's search went out", fake.Count("SearchForItemKeys") == 1)
fake.browse = { Row(2589, 400, 118) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.3)
suite.check("Linen Cloth opens in the pane once found (as a list's Search does)",
    Buy.picked ~= nil and Buy.picked.itemID == 2589,
    "picked " .. tostring(Buy.picked and Buy.picked.itemID) .. "; state right after copper's late answer was '"
    .. tostring(stateAfterOld) .. "' while Linen waited")
