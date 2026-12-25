-- The auction house and the bar do no more than what shows (the speed work,
-- 2026-12-25).
--
--   1. Buy asked Tradeskills what every row of a search was worth, and the
--      game whether each was a favorite, on every redraw: 1,000 asks each
--      time an item was picked after a long search.
--   2. Every list made all the rows it had room for, items or not: the
--      Bids, Auctions, Lists and Snipe tabs made about 4,000 pictures and
--      words nobody saw.
--   3. Every button, row and list held its own copy of the same functions.
--   4. Ready to Sell measured each row about five times a draw.
--   5. The Craft Queue readout also added up the gold of every character.
--   6. The quest log's talk drew the XP line again with no XP moved.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_light_work")
local check = suite.check

local asks, totals = 0, 0
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    local ts = tsfake.New()
    ts.Queue = { Count = function() return 3 end }
    ts.GoldGoal = {
        Total = function() totals = totals + 1 return 1000000 end,
        Today = function() return 0 end,
    }
    _G.BlackthornesTS = ts
    _G.BlackthornesTS_API = { version = 1, GetPrice = function(id)
        asks = asks + 1
        return 100 + id % 50
    end }
end })
local Buy, Window, Glass = ns.AuctionBuy, ns.AuctionWindow, ns.Glass

-- 1. A long search asks only for the rows in view.
for i = 1, 400 do
    fake.info[10000 + i] = { name = "Thing " .. i, quality = 1 }
    fake.browse[i] = { itemKey = C_AuctionHouse.MakeItemKey(10000 + i), minPrice = 100 + i,
        totalQuantity = 1, containsOwnerItem = false }
end
fake.Open()
env.RunTimers(1)
local list = Buy.results
check("no rows are made for an empty list", #list.rows == 0, #list.rows)
Buy.box:SetText("thing")
Buy:Search()
env.RunTimers(0.5)
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(1)
check("the search came in", #list.data == 400, #list.data)
check("the list has a row for each place", #list.rows == list.visible and list.visible > 5, #list.rows)
asks = 0
Buy:Redraw()
check("a redraw asks for the rows in view", asks > 0 and asks <= list.visible, asks)
asks = 0
Buy:Pick(list.rows[2].data)
check("a pick asks for the item alone", asks <= 3, asks)
local function Percents()
    local out = {}
    for i, row in ipairs(list.rows) do
        out[i] = row.cells.value:GetText()
        local data = row.data
        local want = math.floor(data.price / (100 + data.itemID % 50) * 100 + 0.5) .. "%"
        if out[i] ~= want then return false, i .. " reads " .. tostring(out[i]) .. ", not " .. want end
    end
    return true
end
check("every row in view shows its percent", Percents())
list:Scroll(30)
check("and after a scroll", Percents())
asks = 0
Buy:OnSort("value", true)
check("a sort by value asks for every row", asks == 400, asks)
local last
local ordered = true
for _, data in ipairs(list.data) do
    if last and data.percent > last then ordered = false end
    last = data.percent
end
check("and puts the highest percent first", ordered)
check("a favorite shows its star as before", list.rows[1].star:IsShown() == false)

-- 2. A short list makes as many rows as it has items, and grows.
local short = Glass.List(UIParent, {
    columns = { { key = "name", label = "Item" } },
    fill = function(row, data) row.cells.name:SetText(data) end,
})
short:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
short:SetSize(300, 400)
env.RunTimers(0.1)
short:SetData({ "a", "b" })
check("two items, two rows", #short.rows == 2, #short.rows)
short:SetData({ "a", "b", "c" })
check("a third item, a third row", #short.rows == 3 and short.rows[3]:IsShown()
    and short.rows[3].cells.name:GetText() == "c", #short.rows)
short:SetData({ "a" })
check("rows with no item are out of sight", not short.rows[2]:IsShown() and not short.rows[3]:IsShown())

-- A heading given other words (Snipe's Under Average, then Profit) gets its
-- gold line as long as the new ones.
local head = short.headings.name
short:SetSort("name", false)
local before = head.under:GetWidth()
head.text:SetText("A Much Longer Heading")
short:SetSort("name", false)
check("the line under a heading follows its words", head.under:GetWidth() > before
    and head.under:GetWidth() == head.text:GetStringWidth(), head.under:GetWidth())

-- 3. One set of functions for all of them.
local one, two = Glass.Button(UIParent, "One"), Glass.Button(UIParent, "Two")
check("buttons share their functions", one.SetStyle == two.SetStyle and one.Snap == two.Snap
    and one:GetScript("OnEnter") == two:GetScript("OnEnter"))
check("rows share theirs", short.rows[1].SetHover == short.rows[2].SetHover)
check("lists share theirs", short.Refresh == list.Refresh)
one:GetScript("OnEnter")(one)
check("one button lit leaves the other", one.lit == true and two.lit == false)

-- 4. Rows of their own heights are measured once a draw at each width.
local measured = {}
local tall = Glass.List(UIParent, {
    noHeading = true, clip = true, rowHeight = 20,
    heightOf = function(data) measured[data] = (measured[data] or 0) + 1 return 30 end,
})
tall:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
tall:SetSize(300, 200)
env.RunTimers(0.1)
local many = {}
for i = 1, 40 do many[i] = { i } end
tall:SetData(many)
measured = {}
tall:SetData(many)
local most = 0
for _, n in pairs(measured) do most = math.max(most, n) end
check("each row is measured once", most == 1, most)

-- 5. A readout asks only for what it shows.
totals = 0
ns.Readouts:Refresh("tradeskills.queue")
check("the queue readout leaves the gold alone", totals == 0, totals)
ns.Readouts:Refresh("tradeskills.gold")
check("the gold readout asks for it once", totals == 1, totals)
check("Values still gives all three", ns.Read.Tradeskills:Values().queued == 3
    and ns.Read.Tradeskills:Values().total == 1000000)

-- 6. The quest log with no XP moved draws nothing; XP moved draws.
local draws, own = 0, ns.XPLine.Draw
ns.XPLine.Draw = function(self) draws = draws + 1 return own(self) end
ns.XPLine:Update()
draws = 0
env.Fire("QUEST_LOG_UPDATE")
env.RunTimers(1)
check("quest log talk draws nothing", draws == 0, draws)
local xp = UnitXP
_G.UnitXP = function() return (xp("player") or 0) + 50 end
env.Fire("QUEST_LOG_UPDATE")
env.RunTimers(1)
check("XP moved draws the line", draws == 1, draws)
_G.UnitXP = xp

suite.done()
