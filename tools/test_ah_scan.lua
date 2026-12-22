-- Tradeskills at the auction house while ours is open: the window it opens
-- by itself for the auction house is closed again (ours stands in for it),
-- and a running scan shows in our window, as it did in Tradeskills' own.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_scan")

-- A Tradeskills with just what the window and its scan need.
local closedFor, tsWindowShown = {}, false
local scanner = { isScanning = false, scanQueued = false, browseQueued = false }
local status = nil
local watchers = {}
local canScan, cooldown = true, nil
local function TSWords() return setmetatable({}, { __index = function(_, key) return key end }) end

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    local ts = { L = TSWords() }
    ts.L.Format = function(key, ...) return string.format(key, ...) end
    ts.Util = {
        Comma = function(n) return tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") end,
        FormatAge = function(seconds) return seconds .. "s" end,
    }
    function scanner:GetScanStatus() return status end
    function scanner:StartFullScan() self.isScanning = true end
    function scanner:StartBrowseScan() self.isScanning = true end
    function scanner:CancelScan() self.isScanning = false end
    function scanner:CanFullScan() if canScan then return true end return false, "Open the auction house first" end
    function scanner:GetSnapshotCooldown() return cooldown end
    ts.Scanner = scanner
    ts.UI = {
        openedFor = nil,
        TriggerScan = function()
            if scanner.isScanning then scanner:CancelScan() else scanner:StartFullScan() end
        end,
        CloseWithShop = function(self, which)
            closedFor[#closedFor + 1] = which
            if self.openedFor ~= which then return end
            self.openedFor = nil
            tsWindowShown = false
        end,
    }
    ts.Prices = { WatchScans = function(_, fn) watchers[#watchers + 1] = fn return true end }
    _G.BlackthornesTS = ts
end })
local AH, Window = ns.AuctionHouse, ns.AuctionWindow
local L = ns.L
local ts = _G.BlackthornesTS

--------------------------------------------------------------------------------
-- Tradeskills' own window at the auction house
--------------------------------------------------------------------------------

-- Tradeskills opened its window for the auction house (its "At The Auction
-- House:" choice), as it does on the same event.
ts.UI.openedFor, tsWindowShown = "auction", true
fake.Open()
suite.check("ours opens", Window.frame and Window.frame:IsShown())
suite.check("the window Tradeskills opened for the auction house is closed", not tsWindowShown)
suite.check("through its own close for the auction house", closedFor[1] == "auction")
fake.Close()

-- A window the player had open stays.
closedFor = {}
ts.UI.openedFor, tsWindowShown = nil, true
fake.Open()
env.RunTimers(1)
suite.check("a window the player opened stays", tsWindowShown)
fake.Close()

-- Tradeskills opens its window after ours: closed the next moment.
closedFor = {}
ts.UI.openedFor, tsWindowShown = nil, false
_G.AuctionHouseFrame._shown = true
env.Fire("AUCTION_HOUSE_SHOW")
ts.UI.openedFor, tsWindowShown = "auction", true
env.RunTimers(0.1)
suite.check("opened just after ours, it is closed the next moment", not tsWindowShown)
fake.Close()

-- With the game's auction house picked, Tradeskills' window is left alone.
ns.DB().useGameAH = true
ts.UI.openedFor, tsWindowShown = "auction", true
fake.Open()
env.RunTimers(1)
suite.check("with the game's auction house, Tradeskills' window stays", tsWindowShown)
fake.Close()
ns.DB().useGameAH = nil
ts.UI.openedFor, tsWindowShown = nil, false

--------------------------------------------------------------------------------
-- A running scan shows in our window
--------------------------------------------------------------------------------

fake.Open()
local frame = Window.frame
local line = frame.scanLine
local function Tick(seconds)
    local step = 0.25
    local left = seconds
    while left > 0 do
        if line:IsShown() then line:GetScript("OnUpdate")(line, step) end
        left = left - step
    end
end

suite.check("no scan: no scan line", not line:IsShown())
suite.check("no scan: Scan reads Scan", env.Plain(frame.scan.label._text) == L["Scan"])

-- Scan clicked: Tradeskills asks for a quick scan.
status = { text = "Asking for a quick scan" }
frame.scan:GetScript("OnClick")(frame.scan)
suite.check("a scan shows its line", line:IsShown())
suite.check("in Tradeskills' own words", env.Plain(line.text._text) == "Asking for a quick scan", line.text._text)
suite.check("Scan reads Cancel while it runs", env.Plain(frame.scan.label._text) == L["Cancel"])
suite.check("Scan is lit while it runs", frame.scan.style == "picked")
suite.check("the bar runs while there is nothing to measure", line.track:IsShown() and line.glint:IsShown())

-- Pages come in: the bar fills.
status = { text = "Scanning page 4 (3 read)", fraction = 0.42 }
Tick(0.5)
suite.check("the words follow the scan", env.Plain(line.text._text) == "Scanning page 4 (3 read)")
suite.check("the bar fills to the scan's share", math.abs((line.fill:GetWidth() or 0) - line.track:GetWidth() * 0.42) < 0.5,
    tostring(line.fill:GetWidth()) .. " of " .. tostring(line.track:GetWidth()))
suite.check("no glint once there is a share", not line.glint:IsShown())

-- The text and bar never cover the Scan button or the tabs.
env.Layout()
suite.check("the line ends left of Scan", (line:GetRight() or 0) <= (frame.scan:GetLeft() or 0))
local lastTab
for _, def in ipairs(Window.order) do
    local tab = Window.tabButtons[def.key]
    if tab and tab:IsShown() and (not lastTab or (tab:GetRight() or 0) > (lastTab:GetRight() or 0)) then lastTab = tab end
end
suite.check("the line starts right of the tabs", lastTab and (line:GetLeft() or 0) >= (lastTab:GetRight() or 0),
    tostring(line:GetLeft()) .. " vs " .. tostring(lastTab and lastTab:GetRight()))

-- Done: the bar fills, the line says what it found, then goes.
status, scanner.isScanning = nil, false
for _, fn in ipairs(watchers) do fn({ items = 1234, at = 0 }) end
env.RunTimers(0.2)
suite.check("a finished scan says what it found", env.Plain(line.text._text) == "Scan complete: 1,234 prices updated", line.text._text)
suite.check("with a full bar", math.abs((line.fill:GetWidth() or 0) - line.track:GetWidth()) < 0.5)
suite.check("Scan reads Scan again", env.Plain(frame.scan.label._text) == L["Scan"])
Tick(3)
suite.check("the line stays a moment", line:IsShown())
Tick(3)
suite.check("then goes", not line:IsShown())

-- A scan started somewhere else (Tradeskills' own button, or its scan when
-- the auction house opens) shows too.
status = { text = "Waiting to start the scan" }
scanner:StartFullScan()
suite.check("a scan started elsewhere shows", line:IsShown() and env.Plain(line.text._text) == "Waiting to start the scan")
suite.check("and Scan reads Cancel", env.Plain(frame.scan.label._text) == L["Cancel"])

-- Cancel: the line goes once the scan has stopped.
frame.scan:GetScript("OnClick")(frame.scan)
status = nil
Tick(0.5)
suite.check("a cancelled scan's line goes", not line:IsShown())
suite.check("Scan reads Scan after a cancel", env.Plain(frame.scan.label._text) == L["Scan"])

-- Scan keeps one width, so nothing beside it moves when its word changes.
local width = frame.scan:GetWidth()
status = { text = "Asking for a quick scan" }
frame.scan:GetScript("OnClick")(frame.scan)
suite.check("Scan keeps its width as Cancel", math.abs(frame.scan:GetWidth() - width) < 0.01)
frame.scan:GetScript("OnClick")(frame.scan)
status = nil
Tick(0.5)

-- Its hover says what Tradeskills' own Scan button says.
local tip = _G.GameTooltip
local function TipHas(text)
    for _, each in ipairs(tip._lines or {}) do if env.Plain(each) == text then return true end end
    return false
end
frame.scan:GetScript("OnEnter")(frame.scan)
suite.check("the hover says what a click does", TipHas("Scan the whole auction house in one go"))
frame.scan:GetScript("OnLeave")(frame.scan)
cooldown = 90
frame.scan:GetScript("OnEnter")(frame.scan)
suite.check("the hover tells of the wait for a quick scan",
    TipHas("Scans page by page for now. The quick scan is back in 90s."))
frame.scan:GetScript("OnLeave")(frame.scan)
cooldown, canScan = nil, false
frame.scan:GetScript("OnEnter")(frame.scan)
suite.check("the hover gives the reason a scan can't start", TipHas("Open the auction house first"))
frame.scan:GetScript("OnLeave")(frame.scan)
canScan = true

-- Folded, the line is out of sight; open again, it comes back.
status = { text = "Asking for a quick scan" }
scanner:StartFullScan()
Window:SetFolded(true)
suite.check("folded: no scan line", not line:IsShown())
Window:SetFolded(false)
suite.check("open again: the line is back", line:IsShown())

-- "Scan complete" is for the visit it came in. Left within its 5 seconds,
-- it stood over the sale total for the rest of them on the next visit.
status, scanner.isScanning = nil, false
Window:ScanFinished({ items = 1234 })
suite.check("a scan done says so", line:IsShown() and env.Plain(line.text._text) == "Scan complete: 1,234 prices updated",
    env.Plain(line.text._text))
fake.Close()
env.RunTimers(600)
fake.Open()
suite.check("the next visit starts without it", not line:IsShown())

suite.done()
