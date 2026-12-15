-- Work our auction house did that nobody saw (the speed check, 2026-12-15).
--
--   1. While a scan runs, its line stands where the worth goes, so the
--      worth is hidden. Yet each tick of the line (5 a second) worked out
--      Tradeskills' Potential Sale Total, copying up to 2,000 sell lines,
--      and threw it away.
--   2. Each drawer row Tradeskills works out again (one per listing, a
--      burst on every bag change) worked the total out again at once.
--   3. Every search answer walked the game's faded window and the drawer,
--      up to 1,200 frames, as many as one walk a frame in a burst.
--   4. Every item any addon loaded was counted and kept for the session,
--      wanted or not (about 1 MB after a scan). An item loaded three times
--      for others then never redrew a list that drew it without its name.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_idle_work")
local check = suite.check

local totals = 0
local scanner = { isScanning = false }
local status = nil
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    local ts = tsfake.New()
    ts.L.Format = function(key, ...) return string.format(key, ...) end
    ts.Util = { Comma = function(n) return tostring(n) end }
    function scanner:GetScanStatus() return status end
    function scanner:StartFullScan() self.isScanning = true end
    function scanner:CancelScan() self.isScanning = false end
    ts.Scanner = scanner
    ts.UI = { TriggerScan = function()
        if scanner.isScanning then scanner:CancelScan() else scanner:StartFullScan() end
    end }
    -- Tradeskills' Sale Total, counting each time it is worked out.
    ts.SaleTotal = {
        listed = 0, listings = 0,
        IsOn = function() return true end,
        Left = function(lines)
            totals = totals + 1
            local total, count = 0, 0
            for _, line in ipairs(lines) do
                count = count + 1
                total = total + (line.postTotal or 0)
            end
            return total, count
        end,
        Confirming = function() return false end,
    }
    _G.BlackthornesTS = ts
end })
local Window, AH = ns.AuctionWindow, ns.AuctionHouse
local function Text(fs) return env.Plain(fs._text) end
local function Coins(copper) return env.Plain(ns.Glass.Coins(copper)) end

fake.Bag(0, 1, 2840, 20)
local copper = { itemID = 2840, label = "Copper Bar", count = 20, postQuantity = 20, unitPrice = 380, postTotal = 7600 }
tsfake.SetLines({ copper })
fake.Open()
Window:SelectTab("sell")
env.RunTimers(2.5)
local frame = Window.frame
local worth, line = frame.worth, frame.scanLine
check("the worth reads 76s", worth:IsShown() and Text(worth.coins) == Coins(7600), Text(worth.coins))

--------------------------------------------------------------------------------
-- 1. No sale total while a scan's line hides it
--------------------------------------------------------------------------------

local function Tick(seconds)
    local step = 0.05
    local left = seconds
    while left > 0 do
        if line:IsShown() then line:GetScript("OnUpdate")(line, step) end
        left = left - step
    end
end

status = { text = "Scanning page 2", fraction = 0.2 }
frame.scan:GetScript("OnClick")(frame.scan)
check("a scan shows its line", line:IsShown())
check("the worth is out of sight while it runs", not worth:IsShown())
totals = 0
Tick(2)
check("the scan line's ticks never work out the hidden total", totals == 0, totals .. " totals in 2 seconds")

-- The scan ends and its line goes: the worth comes back, worked out now.
copper.postTotal, copper.unitPrice = 8000, 400
status, scanner.isScanning = nil, false
for _, fn in ipairs(tsfake.scanWatchers) do fn({ items = 10, at = 0 }) end
env.RunTimers(0.2)
Tick(6)
env.RunTimers(0.5)
check("the scan line is gone", not line:IsShown())
check("the worth is back with the new total", worth:IsShown() and Text(worth.coins) == Coins(8000), Text(worth.coins))

--------------------------------------------------------------------------------
-- 2. A burst of drawer rows works the total out once
--------------------------------------------------------------------------------

env.RunTimers(1)
totals = 0
local panel = _G.BlackthornesTS.PostPanel
for _ = 1, 20 do panel:RedoRow() end
env.RunTimers(0.5)
check("twenty drawer rows work the total out once or twice, not twenty times", totals >= 1 and totals <= 2,
    totals .. " totals")

-- Folded, the worth is out of sight: nothing is worked out for it.
Window:SetFolded(true)
env.RunTimers(0.5)
totals = 0
for _ = 1, 5 do panel:RedoRow() end
env.RunTimers(0.5)
check("folded, drawer rows work out no hidden total", totals == 0, totals .. " totals")
Window:SetFolded(false)
env.RunTimers(0.5)
check("open again, the worth is back", worth:IsShown() and Text(worth.coins) == Coins(8000), Text(worth.coins))

--------------------------------------------------------------------------------
-- 3. A burst of search answers walks the game's window a few times
--------------------------------------------------------------------------------

local game = _G.AuctionHouseFrame
local walks = 0
local cover = ns.Veil.Cover
ns.Veil.Cover = function(self, target, ...)
    if target == game then walks = walks + 1 end
    return cover(self, target, ...)
end
env.RunTimers(1)
walks = 0
for _ = 1, 12 do
    env.Fire("ITEM_SEARCH_RESULTS_UPDATED")   -- a Search All, one answer a frame
    env.RunTimers(0.05)
end
check("twelve answers in 0.6 seconds walk the game's window at most four times", walks >= 1 and walks <= 4,
    walks .. " walks")

-- The last answer of a burst made a row: it is covered all the same.
local row = env.New("Button", game)
row:EnableMouse(true)
env.Fire("ITEM_SEARCH_RESULTS_UPDATED")
env.RunTimers(0.05)
env.Fire("ITEM_SEARCH_RESULTS_UPDATED")
env.RunTimers(0.5)
check("a row made at the end of a burst takes no mouse", not row:IsMouseClickEnabled())

-- One answer after a quiet spell is covered on the next frame, as before.
env.RunTimers(2)
local late = env.New("Button", game)
late:EnableMouse(true)
env.Fire("ITEM_SEARCH_RESULTS_UPDATED")
env.RunTimers(0)
check("an answer after a quiet spell is covered at once", not late:IsMouseClickEnabled())
ns.Veil.Cover = cover

--------------------------------------------------------------------------------
-- 4. Only items a list waits for are counted
--------------------------------------------------------------------------------

-- Other addons load an item three times. Then a list draws it without its
-- name and waits: when it loads, the list is drawn again.
local redraws = 0
ns.OnItemLoaded("idle_work", function() redraws = redraws + 1 end)
for _ = 1, 3 do fake.LoadItem(4306) end
ns.WaitForItem("idle_work", 4306)
fake.LoadItem(4306)
env.RunTimers(0.5)
check("an item others loaded still redraws a list that waits for it", redraws == 1, redraws .. " redraws")

-- Thousands of loads nobody waits for keep nothing.
local function Kept()
    local list = nil
    for i = 1, 60 do
        local name, value = debug.getupvalue(ns.RegisterEvent, i)
        if not name then break end
        if name == "handlers" then list = value["GET_ITEM_INFO_RECEIVED"] end
    end
    for _, fn in ipairs(list or {}) do
        for i = 1, 60 do
            local name, value = debug.getupvalue(fn, i)
            if not name then break end
            if name == "itemLoads" then
                local n = 0
                for _ in pairs(value) do n = n + 1 end
                return n
            end
        end
    end
end
local before = Kept()
check("the item load count can be read", before ~= nil)
for id = 100000, 102999 do fake.LoadItem(id) end
local after = Kept()
check("3,000 loads nobody waits for keep nothing", before and after == before,
    tostring(before) .. " then " .. tostring(after))

-- An item that never gives a name still can't keep a list drawing itself.
redraws = 0
for _ = 1, 5 do
    ns.WaitForItem("idle_work", 4500)
    fake.LoadItem(4500)
    env.RunTimers(0.5)
end
check("a list redraws for one item three times at most", redraws == 3, redraws .. " redraws")

suite.done()
