--------------------------------------------------------------------------------
-- Read/Tradeskills.lua: Tradeskills' numbers on the bar.
--
--   tradeskills.gold   the gold of your characters (GoldGoal:Total()), the
--                      big readout that leads, and what you made or spent
--                      today (GoldGoal:Today()) at the bar's size; a click
--                      shows the Goblin Gold card, or the Sales tab when
--                      the Goblin Gold bar isn't up
--   tradeskills.queue  "4 to craft" (Queue:Count()); a click opens the queue
--   tradeskills.sold   "3 sold" since the last look (Logic/Sold.lua); a
--                      click opens the Sales tab and clears the count
--
-- And what our auction house reads (Plan 2):
--   TS:Gate()          Tradeskills' auction gate (AHQueue), shared with ours;
--                      while ours covers the game's window, its "player is
--                      selling" check skips the game's unseen Sell view
--   TS:Price(itemID)   Tradeskills' value for one, through its public call
--                      (BlackthornesTS_API.GetPrice), or nil
--   TS:Drawer()        its drawer at the auction house, faded while ours is
--                      open (the one sister panel we may touch)
--   TS:CanScan(), TS:Scan(), TS:IsScanning(), TS:WatchScans(fn)
--   TS:ScanStatus(), TS:WatchScanStarts(fn), TS:ScanHover()  the running
--                      scan in our window, in Tradeskills' words
--   TS:CloseItsAuctionWindow()  the window Tradeskills opened by itself for
--                      the auction house, closed by its own close for it
--   TS:KeepOffAuctionTab(on, putBack)  its Auction House tab (the drawer's
--                      home) off its auction house row while ours is open
--   TS:WheelOn(), TS:SnipeWheelOn(), TS:WheelGap(), TS:DrawerView(),
--   TS:SetDrawerView(view), TS:WatchConfig(fn), TS:WheelFirst(fn)  the
--                      mouse wheel (WheelFirst asks ours before a turn of
--                      its own wheel, around AuctionWheel:Turn)
--   TS:WatchSearches(fn), TS:Want(id, n), TS:WantMany(counts),
--   TS:BuyAmount(itemID), TS:StillNeeded(itemID),
--   TS:BuyWarning(itemID, n, copper)  Tradeskills' searches and buy box, in
--                      our Buy tab
--   TS:LineTrend(line), TS:ShowLineCard(owner, line), TS:HoldsBack(line),
--   TS:AnywayQuantity(line), TS:OpenKeepBox(line, anchor),
--   TS:OpenPriceHistory(itemID, link), TS:KeepPrice(...), TS:KeepQuantity(...)
--                      the Sell rows' tools
--   TS:UnitPrice(itemID, buyout, count)  what one costs in a listing
--                      (Util.UnitPriceFromStack)
--   TS:LoneLow(itemID, listings), TS:PostGuard(itemID, price, byHand),
--   TS:GuardWords(kind, value)  Ready to Sell's checks against a bait
--                      price, for our own Sell form
--   TS:HasPriceGraph(), TS:PriceWindow(itemID, seconds, link)  the prices
--                      the Sell tab's graph draws (PriceGraph:Window)
--   TS:SaleTotal(), TS:CanOpenFullWindow(), TS:OpenFullWindow(),
--   TS:PostCraftedOn(), TS:PostCrafted(mouse), TS:PostCraftedState()
--                      the top of the window: Potential Sale Total,
--                      Tradeskills and Post Crafted
--   TS:HasBuySets(), TS:BuySetsRun(index), TS:StartBuySets(index, copper),
--   TS:PressSet(i), TS:StopBuySets(), TS:WatchBuySets(fn)  Buy Sets on the
--                      Lists tab
--   TS:CanSuggest(), TS:BuildNames(done), TS:Suggest(text), TS:SplitCount(text),
--   TS:AddItem(index, text, itemID)  names as you type in Add Item:, as
--                      Tradeskills' own box suggests them
--   TS:PercentOn(), TS:AuctionValue(itemID, link), TS.Percent(price, value)
--                      "Show Percent of Value:" on our price levels and
--                      listings
--   TS:SuffixLink(itemID, suffix)  a link to one random suffix of an item
--                      (Prices.SuffixLink), for Buy's Upgrades Only
--
-- Every call into Tradeskills is here and goes through ns.Read.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local Read, Readouts, Glass, Theme = ns.Read, ns.Readouts, ns.Glass, ns.Theme

local G = "BlackthornesTS"
local TS = {}
Read.Tradeskills = TS

function TS:Present()
    return type(_G[G]) == "table"
end

--- { total = copper|nil, today = copper|nil, queued = n|nil }
function TS:Values()
    if not self:Present() then return nil end
    return {
        total = Read.Number((Read.Call(G, "GoldGoal.Total"))),
        today = Read.Number(Read.Call(G, "GoldGoal.Today")),
        queued = Read.Number(Read.Call(G, "Queue.Count")),
    }
end

local function Words(key) return Read.Words(G, key) end

--- Opens Tradeskills' window on a tab.
function TS:OpenTab(tab)
    if not self:Present() then return end
    Read.Call(G, "UI.Show")
    Read.Call(G, "UI.SelectTab", tab)
end

--- The Goblin Gold card under Tradeskills' gold bar, shown or put away; the
--- Sales tab when that bar isn't up.
function TS:ToggleGoldCard()
    if not self:Present() then return end
    local barUp = Read.Call(G, "GoldGoalUI.frame.IsShown")
    if barUp then
        -- Tradeskills puts the card away by itself (the mouse leaving its
        -- gold bar), so ask the card, never a note of our own.
        local shown = Read.Call(G, "GoldGoalUI.card.IsShown") and true or false
        Read.Call(G, shown and "GoldGoalUI.HideCard" or "GoldGoalUI.ShowCard")
    else
        self:OpenTab("sales")
    end
end

function TS:Windows()
    if not self:Present() then return {} end
    local list = {}
    local function Add(label, open) list[#list + 1] = { label = label, open = open } end
    Add(Words("Queue"), function() Read.Call(G, "Queue.ShowQueue") end)
    Add(Words("Profit"), function() TS:OpenTab("profit") end)
    Add(Words("Prices"), function() TS:OpenTab("prices") end)
    Add(Words("Sales"), function() TS:OpenTab("sales") end)
    Add(Words("Characters"), function() TS:OpenTab("characters") end)
    return list
end

-- "%s today" with the amount in green (made) or red (spent); the words
-- keep the bar's.
local function Today(copper)
    local short = Glass.Short(copper)
    if not short then return nil end
    local amount = copper > 0 and Theme.Paint("good", "+" .. short) or Theme.Paint("bad", "-" .. short)
    return Readouts.Format("%s today", amount)
end

Readouts.Register({
    key = "tradeskills.gold", group = "tradeskills", order = 1, big = true,
    -- The coin sits 2 units off the number (below); what was made today
    -- moves on by as much, so the coin stays with the number.
    tailRoom = 2,
    label = L["Goblin Gold:"],
    read = function()
        local v = TS:Values()
        if not (v and v.total) then return nil end
        -- The coin kept a little off the big number, as the game does.
        local gold = Glass.Gold(v.total, 2)
        if not gold then return nil end
        local today = v.today and v.today ~= 0 and math.abs(v.today) >= 1 and Today(v.today)
        return gold, today or nil
    end,
    window = function() return Read.Field(G, "GoldGoalUI.card") end,
    hover = function() return Words("Goblin Gold") end,
    click = function() TS:ToggleGoldCard() end,
    events = { "PLAYER_MONEY" },
})

Readouts.Register({
    key = "tradeskills.queue", group = "tradeskills", order = 2,
    label = L["Craft Queue:"],
    read = function()
        local v = TS:Values()
        if not (v and v.queued and v.queued > 0) then return nil end
        return Readouts.Format("%d to craft", Theme.Paint("text", v.queued))
    end,
    window = function() return Read.Field(G, "UI.tabs.queue.container") end,
    hover = function() return Words("Queue") end,
    click = function() Read.Call(G, "Queue.ShowQueue") end,
    events = { "BAG_UPDATE_DELAYED", "TRADE_SKILL_LIST_UPDATE", "CHAT_MSG_SKILL" },
})

-- A craft queued or cleared is a click in Tradeskills, with no game event:
-- its Queue:Notify tells us.
local function QueueChanged() Readouts:RefreshSoon("tradeskills.queue") end
local function HearQueue()
    TS:After("Queue", "Notify", QueueChanged)
end
ns.RegisterEvent("PLAYER_LOGIN", HearQueue)
ns.RegisterEvent("ADDON_LOADED", HearQueue)

Readouts.Register({
    key = "tradeskills.sold", group = "tradeskills", order = 3,
    label = L["Sales:"],
    read = function()
        if not TS:Present() then return nil end
        local count = ns.Sold and ns.Sold:Count() or 0
        if count <= 0 then return nil end
        return Readouts.Format("%d sold", Theme.Paint("text", count))
    end,
    window = function() return Read.Field(G, "UI.tabs.sales.container") end,
    -- The Sales tab shown any way (not only by a click here) is a look.
    seen = function()
        if ns.Sold and ns.Sold:Count() > 0 then ns.Sold:Clear() end
    end,
    hover = function() return Words("Sales") end,
    click = function()
        TS:OpenTab("sales")
        if ns.Sold then ns.Sold:Clear() end
    end,
})

--------------------------------------------------------------------------------
-- At the auction house
--------------------------------------------------------------------------------

-- Tradeskills' gate holds every request that isn't urgent while the game's
-- own Sell view shows (AHQueue:PlayerIsSelling). Under ours the game's window
-- is faded and unseen, and a bag item the game hands over leaves it on that
-- view for the rest of the visit. So while ours covers it, the answer is no.
local sellWrapped
local function SellViewUnseen(gate)
    if sellWrapped == gate or type(gate.PlayerIsSelling) ~= "function" then return end
    local own = gate.PlayerIsSelling
    local ok = pcall(function()
        gate.PlayerIsSelling = function(this, ...)
            local ah = ns.AuctionHouse
            if ah and ah.covering then return false end
            return own(this, ...)
        end
    end)
    if ok then sellWrapped = gate end
end

--- Tradeskills' gate for auction house requests, or nil.
function TS:Gate()
    local gate = Read.Field(G, "AHQueue")
    if type(gate) == "table" and type(gate.Request) == "function" then
        SellViewUnseen(gate)
        return gate
    end
    return nil
end

--- Is Tradeskills' "Show Percent of Value:" on?
function TS:PercentOn()
    return self:Present() and Read.Call(G, "Config.Get", "percentOfValue") == true
end

--- The item's Auction Value, the one Tradeskills' tooltip and its percent
--- show (ItemTooltip:AuctionValue), in copper, or nil. Grey items have none.
function TS:AuctionValue(itemID, link)
    if not (self:Present() and type(itemID) == "number") then return nil end
    local quality = select(3, ns.ItemInfo(link or itemID))
    if quality == 0 then return nil end
    local value = Read.Number(Read.Call(G, "ItemTooltip.AuctionValue", itemID, link))
    if not value or value <= 0 then return nil end
    return value
end

--- What one costs in a listing with this buyout and count, as Tradeskills
--- reads it: a count beside gear is no stack, so its buyout is left whole
--- (Util.UnitPriceFromStack, a plain function, not a method).
function TS:UnitPrice(itemID, buyout, count)
    if not self:Present() then return nil end
    local fn = Read.Field(G, "Util.UnitPriceFromStack")
    if type(fn) ~= "function" then return nil end
    local ok, unit = pcall(fn, itemID, buyout, count)
    return ok and Read.Number(unit) or nil
end

--- `price` as a whole percent of `value`, or nil.
function TS.Percent(price, value)
    price, value = Read.Number(price), Read.Number(value)
    if not price or not value or value <= 0 then return nil end
    return math.floor(price * 100 / value + 0.5)
end

--- Tradeskills' value for one of `itemID`, in copper, or nil.
function TS:Price(itemID)
    if type(itemID) ~= "number" then return nil end
    local ok, value = pcall(function()
        local api = rawget(_G, "BlackthornesTS_API")
        return type(api) == "table" and type(api.GetPrice) == "function" and api.GetPrice(itemID) or nil
    end)
    if not ok then return nil end
    value = Read.Number(value)
    if not value or value <= 0 then return nil end
    return value
end

--- A link to one random suffix ("of the Monkey") of an item, from the
--- auction house key's `itemSuffix`, built from what Tradeskills has seen
--- (Prices.SuffixLink, a plain function, not a method). Nil while it
--- hasn't seen that suffix.
function TS:SuffixLink(itemID, suffix)
    if not (self:Present() and type(itemID) == "number" and type(suffix) == "number") then return nil end
    local fn = Read.Field(G, "Prices.SuffixLink")
    if type(fn) ~= "function" then return nil end
    local ok, link = pcall(fn, itemID, suffix)
    if ok and type(link) == "string" and link ~= "" then return link end
    return nil
end

--- Tradeskills' drawer frame at the auction house, or nil.
function TS:Drawer()
    local frame = rawget(_G, "BlackthornesTSPostPanel")
    if type(frame) == "table" and type(frame.SetAlpha) == "function" then return frame end
    return nil
end

--- Can Tradeskills' scan be started from here?
function TS:CanScan()
    return self:Present() and type(Read.Field(G, "UI.TriggerScan")) == "function"
end

--- Starts Tradeskills' scan, or stops the one running (its own button's way).
function TS:Scan()
    if not self:CanScan() then return false end
    Read.Call(G, "UI.TriggerScan")
    return true
end

function TS:IsScanning()
    local scanner = Read.Field(G, "Scanner")
    if type(scanner) ~= "table" then return false end
    return scanner.isScanning == true or scanner.scanQueued == true or scanner.browseQueued == true
end

--- fn() runs each time a Tradeskills scan finishes.
function TS:WatchScans(fn)
    return Read.Call(G, "Prices.WatchScans", fn) == true
end

--------------------------------------------------------------------------------
-- Tradeskills' drawer tools in our auction house (Plan 3)
--------------------------------------------------------------------------------
--
-- Tradeskills' own code does the work and gives the words; our tabs only draw
-- them in glass. Its drawer stays built and faded while ours is open, so its
-- Refresh keeps `PostPanel.shownLines` (what Ready to Sell shows) current.
-- A missing call hides that one tool.

--- Calls a sister function that takes no self, quietly; its values or nil.
local function Plain(path, ...)
    local fn = Read.Field(G, path)
    if type(fn) ~= "function" then return nil end
    local out = { n = 0 }
    local function Keep(ok, ...)
        out.n = select("#", ...)
        for i = 1, out.n do out[i] = (select(i, ...)) end
        return ok
    end
    if not Keep(pcall(fn, ...)) then return nil end
    return unpack(out, 1, out.n)
end
TS.Plain = Plain

--- Tradeskills' words for `key`, or the key itself.
function TS:Words(key) return Words(key) end

--- Tradeskills' words for a format `key`, filled in.
function TS:Format(key, ...)
    -- Tradeskills' own Format puts "%2$s ... %1$s" in order; use it first.
    local own = Read.Field(G, "L.Format")
    if type(own) == "function" then
        local ok, text = pcall(own, key, ...)
        if ok and type(text) == "string" then return text end
    end
    local pattern = Words(key)
    local ok, text = pcall(string.format, pattern, ...)
    if ok then return text end
    local fallback = pcall(string.format, key, ...) and string.format(key, ...)
    return fallback or key
end

local function Config(key)
    return Read.Call(G, "Config.Get", key)
end

local function SetConfig(key, value)
    Read.Call(G, "Config.Set", key, value)
end

local hooked = {}

--- fn() runs after Tradeskills' module `module` runs its `method` (a plain
--- after-hook; Tradeskills works the same). Hooked once per pair.
function TS:After(module, method, fn)
    local key = module .. ":" .. method
    hooked[key] = hooked[key] or {}
    local list = hooked[key]
    local known = false
    for _, each in ipairs(list) do if each == fn then known = true end end
    if not known then list[#list + 1] = fn end
    if list.on then return true end
    local owner = Read.Field(G, module)
    local hook = rawget(_G, "hooksecurefunc")
    if type(owner) ~= "table" or type(owner[method]) ~= "function" or type(hook) ~= "function" then
        return false
    end
    local ok = pcall(hook, owner, method, function()
        for _, each in ipairs(list) do ns.Try(each) end
    end)
    list.on = ok or nil
    return ok
end

--------------------------------------------------------------------------------
-- Tradeskills' own window and its scan, while ours is open
--------------------------------------------------------------------------------

--- Closes the window Tradeskills opened by itself for the auction house
--- (its own window, or the one window), the way it closes it when the
--- auction house shuts (UI:CloseWithShop): ours stands in for it. A window
--- the player opened stays. True when one was closed.
function TS:CloseItsAuctionWindow()
    if not self:Present() then return false end
    if Read.Field(G, "UI.openedFor") ~= "auction" then return false end
    Read.Call(G, "UI.CloseWithShop", "auction")
    return Read.Field(G, "UI.openedFor") ~= "auction"
end

--------------------------------------------------------------------------------
-- Tradeskills' Auction House tab. At the auction house its window wears a
-- row of tabs (UI.ahTabStrip) that starts with Auction House, which holds
-- the drawer. Ours stands in for the drawer, so while ours is open that tab
-- would be empty: it comes off the row, the tabs after it close up, and a
-- pick of it (Tradeskills docking there) opens another tab (the owner,
-- 2026-12-10). Once ours steps aside, the row is as it was. Only the row's
-- own fields are touched (each tab's `left`, the spot strip:Select hangs it
-- from), so Tradeskills lays it out again itself.
--------------------------------------------------------------------------------

local AUCTION_TAB = "auctionhouse"
local keepOff = false
local taken      -- { strip, button, moved = { { button, from, to } } }
local movedAway  -- this visit opened another tab in place of Auction House
local hookedUI = setmetatable({}, { __mode = "k" })

local function AuctionRow()
    local strip = Read.Field(G, "UI.ahTabStrip")
    if type(strip) ~= "table" or type(strip.tabs) ~= "table" then return nil end
    return strip
end

-- Hangs the row's tabs again from their spots, through its own Select.
local function HangAgain(strip)
    local picked = strip.selected
    if type(picked) == "string" and picked ~= AUCTION_TAB and type(strip.Select) == "function" then
        pcall(strip.Select, strip, picked)
    end
end

-- The tabs marked right sit at the row's right end while it has room; then
-- they stay put as the others close up.
local function FlushRight(strip, tabs)
    local last = tabs[#tabs]
    if not (type(last) == "table" and last.right) then return false end
    local ok, width = pcall(strip.GetWidth, strip)
    local left, span = tonumber(last.left), tonumber(last.span)
    return ok and type(width) == "number" and left and span and math.abs(left + span - width) < 1.5 or false
end

local function TakeTab()
    local strip = AuctionRow()
    if not strip or (taken and taken.strip == strip) then return end
    pcall(function()
        local tabs, at = strip.tabs, nil
        for index, button in ipairs(tabs) do
            if type(button) == "table" and button.key == AUCTION_TAB then at = index break end
        end
        if not at then return end
        local button, after = tabs[at], tabs[at + 1]
        local step = after and tonumber(after.left) and tonumber(button.left) and after.left - button.left or 0
        local rightStays = FlushRight(strip, tabs)
        local moved = {}
        for index = at + 1, #tabs do
            local other = tabs[index]
            if step ~= 0 and tonumber(other.left) and not (other.right and rightStays) then
                moved[#moved + 1] = { button = other, from = other.left, to = other.left - step }
                other.left = other.left - step
            end
        end
        button:Hide()
        taken = { strip = strip, button = button, moved = moved }
        HangAgain(strip)
    end)
end

-- The tab to open in place of Auction House: the one up before the window
-- docked, else Tradeskills' last tab, else Profit (its own fallback). Never
-- one that opens a window, or another docked tab.
local function OtherTab()
    local tabs = Read.Field(G, "UI.tabs")
    local moved = Read.Field(G, "UI.MOVED_TABS")
    local function Usable(key)
        if type(key) ~= "string" then return nil end
        if type(moved) == "table" and type(moved[key]) == "string" then key = moved[key] end
        local tab = type(tabs) == "table" and tabs[key]
        if type(tab) ~= "table" or tab.opensWindow or key == AUCTION_TAB then return nil end
        if Plain("TSTabs.DockTab", key) == true then return nil end
        return key
    end
    return Usable(Read.Field(G, "TSTabs.beforeAH")) or Usable(Read.Field(G, "db.lastTab")) or Usable("profit")
end

local function MoveOff()
    local key = OtherTab()
    if not key then return end
    movedAway = true
    Read.Call(G, "UI.SelectTab", key)
end

-- After each pick of a tab in Tradeskills' window (a hook, run once per
-- window module).
local function AfterPick(_, key)
    if not keepOff then return end
    TakeTab()
    local moved = Read.Field(G, "UI.MOVED_TABS")
    if type(moved) == "table" and type(key) == "string" and type(moved[key]) == "string" then key = moved[key] end
    if key == AUCTION_TAB then MoveOff() end
end

local function WatchPicks()
    local ui = Read.Field(G, "UI")
    local hook = rawget(_G, "hooksecurefunc")
    if type(ui) ~= "table" or hookedUI[ui] or type(hook) ~= "function" then return end
    if type(ui.SelectTab) ~= "function" then return end
    if pcall(hook, ui, "SelectTab", function(...) pcall(AfterPick, ...) end) then hookedUI[ui] = true end
end

--- Keeps Tradeskills' Auction House tab off its auction house row while
--- `on`. Turned off with `putBack`, a window still docked there opens that
--- tab again if this visit moved it off (ours stepped aside, so the drawer
--- shows there again).
function TS:KeepOffAuctionTab(on, putBack)
    if not self:Present() then return end
    if on then
        keepOff = true
        WatchPicks()
        TakeTab()
        if Read.Field(G, "UI.activeTab") == AUCTION_TAB and Read.Field(G, "TSTabs.atAuction") == true then
            MoveOff()
        end
        return
    end
    keepOff = false
    local was, reopen = taken, movedAway
    taken, movedAway = nil, nil
    if was then
        pcall(function()
            for _, move in ipairs(was.moved) do
                -- A tab Tradeskills placed again meanwhile (a right one, as
                -- the window grew) stays where it put it.
                if move.button.left == move.to then move.button.left = move.from end
            end
            was.button:Show()
            HangAgain(was.strip)
        end)
    end
    if putBack and reopen and Read.Field(G, "TSTabs.atAuction") == true
        and Read.Field(G, "UI.activeTab") ~= AUCTION_TAB then
        Read.Call(G, "UI.SelectTab", AUCTION_TAB)
    end
end

--- The running scan, as Tradeskills' own bar shows it: { text, fraction }
--- (fraction 0 to 1, or nil while there is nothing to measure yet), or nil
--- when no scan runs or waits.
function TS:ScanStatus()
    local status = Read.Call(G, "Scanner.GetScanStatus")
    if type(status) ~= "table" then
        if not self:IsScanning() then return nil end
        return { text = Words("Scanning") }
    end
    local fraction = Read.Number(status.fraction)
    if fraction then fraction = math.max(0, math.min(1, fraction)) end
    local text = type(status.text) == "string" and status.text ~= "" and status.text
        or Words(fraction and "Scanning" or "Waiting to scan")
    return { text = text, fraction = fraction }
end

--- fn() runs each time a Tradeskills scan starts, from any button.
function TS:WatchScanStarts(fn)
    local full = self:After("Scanner", "StartFullScan", fn)
    local pages = self:After("Scanner", "StartBrowseScan", fn)
    return full or pages
end

--- "1,234", as Tradeskills writes a count.
function TS:Comma(n)
    local text = Plain("Util.Comma", n)
    return type(text) == "string" and text or tostring(n)
end

--- What Tradeskills' own Scan button says on hover.
function TS:ScanHover()
    if self:IsScanning() then return Words("Stop the running scan") end
    local allowed, reason = Read.Call(G, "Scanner.CanFullScan")
    if not allowed then
        return type(reason) == "string" and reason or Words("cannot scan right now")
    end
    local cooldown = Read.Number(Read.Call(G, "Scanner.GetSnapshotCooldown"))
    if cooldown and cooldown > 0 then
        local age = Plain("Util.FormatAge", cooldown)
        return self:Format("Scans page by page for now. The quick scan is back in %s.",
            type(age) == "string" and age or tostring(cooldown))
    end
    return Words("Scan the whole auction house in one go")
end

--------------------------------------------------------------------------------
-- The mouse wheel ("Mouse Wheel" on Tradeskills' Settings)
--------------------------------------------------------------------------------

local function Setting(key) return Read.Call(G, "Config.Get", key) end

--- Is "Mouse Wheel" on?
function TS:WheelOn()
    return self:Present() and Setting("mouseWheelListing") == true
end

--- Does wheel up buy on Snipe (Snipe's own wheel switch, with its tab on)?
function TS:SnipeWheelOn()
    return self:Present() and Setting("snipeWheel") == true and Setting("snipeTab") == true
end

--- How far apart two wheel actions are, so a flick does one.
function TS:WheelGap()
    local gap = Read.Number(Read.Field(G, "AuctionWheel.GAP"))
    return gap and gap > 0 and gap or 0.35
end

-- Asked before each turn of Tradeskills' own wheel (TS:WheelFirst).
local wheelFirst

--- fn(up) is asked before each turn of Tradeskills' own wheel does its job.
--- When fn answers true the turn is ours and Tradeskills' job is skipped;
--- false, or an error in fn, leaves the turn to Tradeskills as always. Put
--- in once, around its AuctionWheel:Turn(up), which both its wheel buttons
--- call. True when it is in.
function TS:WheelFirst(fn)
    wheelFirst = fn
    if self.wheelWrapped then return true end
    if not self:Present() then return false end
    local wheel = Read.Field(G, "AuctionWheel")
    if type(wheel) ~= "table" or type(wheel.Turn) ~= "function" then return false end
    local own = wheel.Turn
    local ok = pcall(function()
        wheel.Turn = function(this, up, ...)
            local ask = wheelFirst
            if type(ask) == "function" then
                local fine, mine = pcall(ask, up)
                if fine and mine == true then return true end
            end
            return own(this, up, ...)
        end
    end)
    self.wheelWrapped = ok or nil
    return ok
end

--- The view the drawer stands on ("sell", "buy", ...), or nil.
function TS:DrawerView()
    local view = Read.Field(G, "PostPanel.view")
    return type(view) == "string" and view or nil
end

--- Puts the drawer on `view`, through its own SetView. True when it can.
function TS:SetDrawerView(view)
    if type(Read.Field(G, "PostPanel.SetView")) ~= "function" then return false end
    if self:DrawerView() ~= view then Read.Call(G, "PostPanel.SetView", view) end
    return true
end

--- fn() runs each time a Tradeskills setting is changed.
function TS:WatchConfig(fn)
    return self:After("Config", "Set", fn)
end

--------------------------------------------------------------------------------
-- Tradeskills' searches and its buy box, in our Buy tab
--------------------------------------------------------------------------------
--
-- Tradeskills' search buttons (Alt-click, the Queue, Gather, Level Up, Deals
-- and Writs tabs, a list's Search) send their own search. While ours covers
-- the game's window, that answer belongs in our Buy tab: Logic/AuctionSearch
-- takes it as ours when it goes out. Tradeskills says which search is the
-- player's just before sending it, so nothing else is taken.

local argHooks = {}

--- fn(...) runs after Tradeskills' module `module` runs its `method`, with
--- the call's values (self left out). Hooked once per pair.
function TS:AfterArgs(module, method, fn)
    local key = module .. ":" .. method
    argHooks[key] = argHooks[key] or {}
    local list = argHooks[key]
    local known = false
    for _, each in ipairs(list) do if each == fn then known = true end end
    if not known then list[#list + 1] = fn end
    if list.on then return true end
    local owner = Read.Field(G, module)
    local hook = rawget(_G, "hooksecurefunc")
    if type(owner) ~= "table" or type(owner[method]) ~= "function" or type(hook) ~= "function" then
        return false
    end
    local ok = pcall(hook, owner, method, function(_, ...)
        for _, each in ipairs(list) do ns.Try(each, ...) end
    end)
    list.on = ok or nil
    return ok
end

local function SearchedOne(itemID, name)
    if TS.onSearch and type(itemID) == "number" and type(name) == "string" and name ~= "" then
        TS.onSearch({ itemID = itemID, name = name })
    end
end

local function SearchedMany(itemIDs)
    if not TS.onSearch or type(itemIDs) ~= "table" then return end
    local ids = {}
    for _, id in ipairs(itemIDs) do
        if type(id) == "number" then ids[#ids + 1] = id end
    end
    if #ids > 0 then TS.onSearch({ items = ids }) end
end

--- fn(search) as Tradeskills searches for the player: { itemID, name } just
--- before it sends a search for one item by name (Scanner:ExpectSearch,
--- which its UI:SearchAuctionHouse calls), or { items = { itemID, ... } }
--- when a list's Search queues a search for several (ShoppingLists:SearchMany).
function TS:WatchSearches(fn)
    self.onSearch = fn
    if not self:Present() then return false end
    local one = self:AfterArgs("Scanner", "ExpectSearch", SearchedOne)
    local many = self:AfterArgs("ShoppingLists", "SearchMany", SearchedMany)
    return one or many
end

--- Tells Tradeskills what a search from our own list is for, so the buy box
--- fills as it would for its own: how many of one item, or [itemID] = count.
function TS:Want(itemID, quantity) Read.Call(G, "BuyQuantity.Want", itemID, quantity) end
function TS:WantMany(counts) Read.Call(G, "BuyQuantity.WantMany", counts) end

--- How many of the item a Tradeskills list's search is still short of right
--- now, as Tradeskills works it out for its buy box (BuyQuantity:StillNeeded):
--- after bags, bank and what was just bought on the auction house. nil when
--- the last list search wasn't for this item or it can't be read.
function TS:StillNeeded(itemID)
    if not self:Present() or type(itemID) ~= "number" then return nil end
    local want = Read.Call(G, "BuyQuantity.WantFor", itemID)
    if type(want) ~= "table" or want.itemID ~= itemID then return nil end
    return Read.Number(Read.Call(G, "BuyQuantity.StillNeeded", itemID, want.quantity))
end

--- How many Tradeskills puts in the buy box for this item, as its
--- BuyQuantity:Fill works it out: after a search from one of its lists,
--- what the queue is still short of, no more than are listed at the list's
--- Most I'll Pay. nil when it fills nothing.
function TS:BuyAmount(itemID)
    if not self:Present() or type(itemID) ~= "number" then return nil end
    if Setting("fillBuyQuantity") == false then return nil end
    local needed = self:StillNeeded(itemID)
    if not needed or needed < 1 then return nil end
    local most = Read.Number(Read.Call(G, "ShoppingLists.MaxPayFor", itemID))
        or Read.Number(Read.Call(G, "ListRules.Rule", itemID, "maxPay"))
    if most then
        local listings = Read.Call(G, "BuyQuantity.LiveListings", itemID)
        local cheap = Read.Number(Plain("BuyQuantity.UnitsUpTo", listings, most))
        if not cheap or cheap < 1 then return nil end
        needed = math.min(needed, cheap)
    end
    return math.floor(needed)
end

--- Tradeskills' warning for buying `quantity` of a shopping list item for
--- `live` copper, in its words, or nil when it costs about what the list said.
function TS:BuyWarning(itemID, quantity, live)
    if not self:Present() or not live or live <= 0 or not quantity or quantity < 1 then return nil end
    if Read.Call(G, "BuyQuantity.OnShoppingList", itemID) ~= true then return nil end
    local warning = Read.Call(G, "BuyQuantity.Judge", itemID, quantity, live)
    if type(warning) ~= "table" or not (warning.estimate and warning.more and warning.percent) then return nil end
    return warning
end

--------------------------------------------------------------------------------
-- Sell: Ready to Sell
--------------------------------------------------------------------------------

--- Can Ready to Sell be drawn and listed from here?
function TS:HasSell()
    return self:Present()
        and type(Read.Field(G, "PostPanel.ListNext")) == "function"
        and type(Read.Field(G, "PostPanel.ListRow")) == "function"
        and type(Read.Field(G, "Posting.Request")) == "function"
end

--- Keeps the drawer's own view on Sell, so it works out Ready to Sell (it
--- works out only the view it shows). Our window covers it either way.
function TS:KeepSellView()
    if not self:HasSell() then return end
    if Read.Field(G, "PostPanel.view") ~= "sell" then Read.Call(G, "PostPanel.SetView", "sell") end
end

--- The rows Ready to Sell shows now, top first, or nil.
--- An item hidden with its x (Posting:IsIgnored) is left out here too: the
--- drawer drops it only when it works its rows out again, and until then its
--- last rows still hold it.
function TS:SellLines()
    if not self:HasSell() then return nil end
    local lines = Read.Field(G, "PostPanel.shownLines")
    if type(lines) ~= "table" then return nil end
    local posting = Read.Field(G, "Posting")
    local ignored = Read.Field(G, "Posting.IsIgnored")
    if type(ignored) ~= "function" then ignored = nil end
    local copy = {}
    for i, line in ipairs(lines) do
        if type(line) == "table" and type(line.itemID) == "number" then
            local ok, hidden = false, false
            if ignored then ok, hidden = pcall(ignored, posting, line.itemID) end
            if not (ok and hidden) then copy[#copy + 1] = line end
        end
        if i > 2000 then break end
    end
    return copy
end

--- fn() runs each time the drawer works its lists out again.
function TS:WatchSell(fn)
    return self:After("PostPanel", "Refresh", fn)
end

--- What the row's listing is doing (checking, asking, listing, listed,
--- checked, missed) or nil.
function TS:LineState(line)
    if type(line) ~= "table" then return nil end
    return Read.Call(G, "Posting.RowState", line.itemID)
end

--- The row's button words, as the drawer's List button reads.
function TS:LineButton(line)
    return Plain("PostPanel._PostLabel", line) or Words("List")
end

--- The row's note: text, color key, and whether it stands in place of the
--- price line.
function TS:LineNote(line)
    return Plain("PostPanel._RowNote", line, self:LineState(line))
end

local function Money(copper)
    return Glass.Coins(Read.Number(copper)) or ""
end

--- The row's price line and its color key: what is held back, Butler's wait,
--- "Far under its usual price", or "5 of 20 @ 3s" with what it comes to.
function TS:LineDetail(line)
    if type(line) ~= "table" then return "", "muted" end
    if line.held then return tostring(line.held), "accent", line.heldShort and tostring(line.heldShort) or nil end
    local wait = line.butlerWait
    if type(wait) == "table" or wait == true then
        local tag = Words("Butler Says Wait")
        local short = type(wait) == "table" and wait.short or nil
        return short and (tag .. "   " .. tostring(short)) or tag, "warn", tag
    end
    local count = Read.Number(line.postQuantity) or 1
    local most = Read.Number(line.maxQuantity) or Read.Number(line.count) or count
    local each = Money(line.unitPrice)
    local text = count < most and self:Format("%d of %d @ %s", count, most, each)
        or self:Format("%d @ %s", count, each)
    if line.priceBasis == "highest" then text = self:Format("%s (the most you set)", text) end
    local short = text
    local far = Read.Call(G, "Posting.FarUnderUsual", line.itemID, line.unitPrice, line.priceBasis == "chosen")
    if far then
        return text .. "   " .. Theme.Paint("warn", Words("Far under its usual price")), "muted", short
    end
    local total = Read.Number(line.postTotal)
    if total and count > 1 then text = text .. "  =  " .. Money(total) end
    -- The price trend ends the price line, as on the drawer ("▲ 12%").
    local trend = self:LineTrend(line)
    if trend then text = text .. "   " .. trend end
    if line.atALoss then return text, "bad", short end
    return text, line.priceBasis == "chosen" and "accent" or "muted", short
end

-- Our own Sell form gets Ready to Sell's checks against a bait price (the
-- owner picked it, 2026-12-21): a lone listing far under the rest is not the
-- price to beat, and Post asks first when the price is far under the usual
-- one or under what a vendor pays.

--- The price of a lone listing far under the rest, which Ready to Sell
--- leaves out of the price to beat (Prices:Summarise, its sixth value), or
--- nil. `listings` as Tradeskills reads a search: { unitPrice, quantity,
--- isOwn }, a price level shared with a rival in two. It is sorted in place.
function TS:LoneLow(itemID, listings)
    if not (self:Present() and type(itemID) == "number" and type(listings) == "table") then return nil end
    if #listings < 2 then return nil end
    local reference = Read.Number(Read.Call(G, "Prices.GetScanValue", itemID, "market"))
    local _, _, _, _, _, lone = Read.Call(G, "Prices.Summarise", listings, reference)
    lone = Read.Number(lone)
    if not lone or lone <= 0 then return nil end
    return lone
end

--- What Ready to Sell's checks say of listing one of `itemID` at `price`:
---   "vendor", copper  a vendor pays more, this much (Posting:GetPriceFloor)
---   "far"             far under its usual price (Posting:FarUnderUsual)
---   "own", percent    a price the player set, far under: how far under
---                     market value, in whole percent, or nil
--- or nil. "vendor" and "far" ask before Post lists; "own" only says so, as
--- a price typed in Tradeskills stands its market guard aside (the vendor
--- one still holds). With its Bypass Disallowed Postings on, nothing.
function TS:PostGuard(itemID, price, byHand)
    price = Read.Number(price)
    if not (self:Present() and type(itemID) == "number" and price and price > 0) then return nil end
    if Read.Call(G, "Posting.PostsAnyway") == true then return nil end
    local vendor, _, kind = Read.Call(G, "Posting.GetPriceFloor", itemID, true)
    vendor = Read.Number(vendor)
    if kind == "vendor" and vendor and price < vendor then return "vendor", vendor end
    if Read.Call(G, "Posting.FarUnderUsual", itemID, price, false) ~= true then return nil end
    if not byHand then return "far" end
    local _, _, market = Read.Call(G, "Posting.MarketAndLowest", itemID)
    market = Read.Number(market)
    local under = market and market > price and math.floor((market - price) / market * 100 + 0.5) or nil
    return "own", (under and under >= 1) and under or nil
end

-- Money inside a line of words: only the coins it has ("8s", not "8s 0c").
local function MoneyWords(copper)
    local gold, silver, rest = Glass.CoinColumns(Read.Number(copper))
    local parts = {}
    for _, part in ipairs({ gold or false, silver or false, rest or false }) do
        if part then parts[#parts + 1] = part end
    end
    return table.concat(parts, " ")
end

--- PostGuard's answer in Tradeskills' own words, or nil.
function TS:GuardWords(kind, value)
    if kind == "vendor" then return self:Format("A vendor pays more: %s each.", MoneyWords(value)) end
    if kind == "far" then return Words("Far under its usual price") end
    if kind == "own" and value then return self:Format("Your own price, %d%% under market value.", value) end
    return nil
end

--- The row's hover: Tradeskills' own List button words for it.
function TS:LineHover(line)
    if type(line) ~= "table" then return nil end
    if line.held then return self:Format("%s. A click still lists it.", tostring(line.held)) end
    local wait = line.butlerWait
    if type(wait) == "table" then
        return tostring(wait.reason or wait.short or Words("Butler Says Wait")) .. "\n" .. Words("Sell Anyway lists it at your price.")
    end
    if not Read.Number(line.unitPrice) then return nil end
    local most = Read.Number(line.maxQuantity) or Read.Number(line.count) or 1
    local text = self:Format("List %d of %d at %s each.", Read.Number(line.postQuantity) or 1, most, Money(line.unitPrice))
    if Plain("PostPanel.HoldsBack", line) then text = text .. "\n" .. Words("Shift-click to list it anyway.") end
    return text
end

--- The trend for the end of the price line, an arrow and its percent, in
--- Tradeskills' colors; nil when steady or not known.
function TS:LineTrend(line)
    if type(line) ~= "table" then return nil end
    local trend = Plain("PostPanel.TrendShort", line.itemID)
    return type(trend) == "string" and trend ~= "" and trend or nil
end

--- Draws Tradeskills' own hover for a Ready to Sell row (the drawer's: In
--- bags, Listing, Cost each, Vendor pays, Deposit, Disenchant value,
--- Overcutting, why it's held, Butler's numbers, the trend) on `owner`.
--- False when it can't.
function TS:ShowLineCard(owner, line)
    if type(line) ~= "table" then return false end
    local fn = Read.Field(G, "PostPanel._ShowRowTooltip")
    if type(fn) ~= "function" then return false end
    return (pcall(fn, owner, line))
end

--- Does Tradeskills hold this row back, so a Shift-click lists it anyway?
function TS:HoldsBack(line)
    return type(line) == "table" and Plain("PostPanel.HoldsBack", line) == true
end

--- How many a Shift-click lists: the whole stack when something is held back.
function TS:AnywayQuantity(line)
    if type(line) ~= "table" then return 1 end
    return Read.Number(Plain("PostPanel.AnywayQuantity", line)) or Read.Number(line.postQuantity) or 1
end

--- Tradeskills' Keep on This Character box for a row, beside `anchor`.
function TS:HasKeepBox()
    return self:Present() and type(Read.Field(G, "KeepBox.Open")) == "function"
end

function TS:OpenKeepBox(line, anchor)
    if type(line) ~= "table" or not line.itemID or not self:HasKeepBox() then return false end
    Read.Call(G, "KeepBox.Open", line, anchor)
    return true
end

--- Price History: Tradeskills' Prices tab on an item (`link` keeps a random
--- suffix as itself).
function TS:HasPriceHistory()
    return self:Present() and type(Read.Field(G, "PricesUI.ShowItem")) == "function"
end

function TS:OpenPriceHistory(itemID, link)
    if type(itemID) ~= "number" or not self:HasPriceHistory() then return false end
    Read.Call(G, "PricesUI.ShowItem", itemID, link)
    return true
end

--- Whether Tradeskills can give the Sell tab's price graph (its
--- PriceGraph:Window, since 2026-12-10).
function TS:HasPriceGraph()
    return self:Present() and type(Read.Field(G, "PriceGraph.Window")) == "function"
end

--- The item's prices over the last `seconds`, checked, oldest first:
--- { kind = "hourly", "market" or nil (nothing to draw), points = { { t, p,
--- market }, ... }, listed = { { t, q }, ... } (how many were up, hourly
--- only), prices (how many the span holds), seconds, now }. nil when
--- Tradeskills can't say.
function TS:PriceWindow(itemID, seconds, link)
    if type(itemID) ~= "number" or not self:HasPriceGraph() then return nil end
    local window = Read.Call(G, "PriceGraph.Window", itemID, seconds, nil, link)
    if type(window) ~= "table" then return nil end
    local out = { points = {}, listed = {} }
    local ok = pcall(function()
        local points = type(window.points) == "table" and window.points or {}
        for _, point in ipairs(points) do
            local t, p = Read.Number(point.t), Read.Number(point.p)
            if t and p and p > 0 then
                out.points[#out.points + 1] = { t = t, p = p, market = point.market == true or nil }
            end
        end
        local listed = type(window.listed) == "table" and window.listed or {}
        for _, entry in ipairs(listed) do
            local t, q = Read.Number(entry.t), Read.Number(entry.q)
            if t and q and q >= 0 then out.listed[#out.listed + 1] = { t = t, q = q } end
        end
        out.seconds = Read.Number(window.seconds) or Read.Number(seconds)
        out.now = Read.Number(window.now)
        out.prices = Read.Number(window.prices) or #out.points
        if window.kind == "hourly" or window.kind == "market" then out.kind = window.kind end
    end)
    if not ok or not out.seconds or not out.now then return nil end
    table.sort(out.points, function(a, b) return a.t < b.t end)
    table.sort(out.listed, function(a, b) return a.t < b.t end)
    if #out.points < 2 then out.kind = nil end
    return out
end

--- A price the player typed in our form, kept as Tradeskills' own price for
--- the item this visit (as its price box keeps one), so its List and List
--- Next use it. nil goes back to Tradeskills' price.
function TS:KeepPrice(itemID, copper, commodity)
    if type(itemID) ~= "number" or not self:HasSell() then return false end
    local price = Read.Number(copper)
    if price and price >= 1 then
        price = Read.Number(Read.Call(G, "Posting.NormalisePrice", price, commodity)) or math.floor(price)
    else
        price = nil
    end
    Read.Call(G, "Posting.SetChosenPrice", itemID, price)
    Read.Call(G, "PostPanel.Refresh")
    return true
end

--- How many the player typed in our form, kept the same way. All of them
--- (`most` or more) is not kept, as Tradeskills does not keep it.
function TS:KeepQuantity(itemID, quantity, most)
    if type(itemID) ~= "number" or not self:HasSell() then return false end
    quantity = Read.Number(quantity)
    if not quantity or quantity < 1 then return false end
    if Read.Number(most) and quantity >= most then
        Read.Call(G, "Posting.ClearChosenQuantity", itemID)
    else
        Read.Call(G, "Posting.SetChosenQuantity", itemID, math.floor(quantity))
    end
    Read.Call(G, "PostPanel.Refresh")
    return true
end

--- Lists one row, as the drawer's List button does: List It answers its
--- question, Sell Anyway tells Butler first, Shift lists it anyway.
function TS:ListLine(line, shift)
    if type(line) ~= "table" or not self:HasSell() then return false end
    local asking = Read.Call(G, "Posting.AskingFor", line.itemID)
    if asking then
        Read.Call(G, "Posting.AcceptConfirm", asking)
        return true
    end
    if line.butlerWait then Read.Call(G, "SisterKeeps.SellAnyway", line.itemID) end
    Read.Call(G, "PostPanel.ListRow", line, shift and true or false)
    return true
end

--- Skip, beside List It while "Ask Before Listing" asks on the row.
function TS:SkipLine(line)
    local asking = type(line) == "table" and Read.Call(G, "Posting.AskingFor", line.itemID)
    if asking then Read.Call(G, "Posting.SkipConfirm", asking) end
end

--- The row's x: hides the item from Ready to Sell, as the drawer's does.
function TS:HideLine(line)
    if type(line) ~= "table" then return end
    Read.Call(G, "Posting.SetIgnored", line.itemID, true)
    -- The drawer works out Ready to Sell only on its Sell view.
    self:KeepSellView()
    local print = Read.Field(G, "Print")
    if type(print) == "function" then
        pcall(print, self:Format("ignored %s: it no longer shows on Ready to sell. Restore it under Ignored items in Settings.",
            tostring(line.label or Words("that item"))))
    end
    Read.Call(G, "PostPanel.Refresh")
end

--- List Next: its words now, and whether it has anything to list.
function TS:ListNextButton()
    local label = Read.Field(G, "PostPanel.listAllLabel")
    local count = Read.Number(Read.Field(G, "PostPanel.listAllCount")) or 0
    if type(label) ~= "string" or label == "" then label = Words("List Next") end
    return label, count > 0
end

function TS:ListNext()
    if not self:HasSell() then return end
    Read.Call(G, "PostPanel.ListNext")
end

--- Queue All (n), when Queue From Sell List has crafts to queue: n or 0.
function TS:QueueAllCount()
    local lines = Read.Field(G, "PostPanel.shownLines")
    local rows = type(lines) == "table" and Read.Call(G, "PostPanel.QueueableRows", lines)
    return type(rows) == "table" and #rows or 0
end

function TS:QueueAll() Read.Call(G, "PostPanel.QueueAll") end

--- The switches on Sell: Tradeskills' saved keys, kept as they are there.
local SWITCHES = {
    losses = { key = "postHideLosses", label = "Hide Losses:",
        hover = "Hides items that would sell for less than they cost, or less than a vendor pays." },
    overcut = { key = "overcutting", label = "Overcutting:" },
    crafted = { key = "postCraftedOnly", label = "Crafted Only:",
        hover = "Shows only things your characters can make. List Next lists only these too." },
    waiting = { key = "postShowWaiting", label = "Show Waiting:", onUnlessOff = true,
        hover = "Sell Anyway lists it at your price." },
}
TS.SWITCHES = SWITCHES

function TS:SwitchOn(which)
    local switch = SWITCHES[which]
    if not switch then return false end
    local value = Config(switch.key)
    if switch.onUnlessOff then return value ~= false end
    return value == true
end

--- Can the switch be used now? Overcutting can't while List At is Average.
function TS:SwitchUsable(which)
    if which == "overcut" then return Config("listAt") ~= "average" end
    return true
end

function TS:SwitchWords(which)
    local switch = SWITCHES[which]
    if not switch then return "", nil end
    local hover = switch.hover and Words(switch.hover) or nil
    if which == "overcut" then
        local help = Read.Field(G, "Profit.OVERCUT_HELP")
        hover = type(help) == "string" and help or nil
    end
    return Words(switch.label), hover
end

function TS:SetSwitch(which, on)
    local switch = SWITCHES[which]
    if not switch then return end
    SetConfig(switch.key, on and true or false)
    Read.Call(G, "PostPanel.Refresh")
end

--- How many items the player hid from Ready to Sell.
function TS:HiddenCount()
    local hidden = Read.Call(G, "Posting.GetIgnored")
    return type(hidden) == "table" and #hidden or 0
end

--- Opens Tradeskills' Hidden list beside `anchor`.
function TS:ToggleHidden(anchor)
    Read.Call(G, "HiddenItemsWindow.Toggle", anchor)
end

--- How many rows Butler (or Tradeskills) asks to wait on.
function TS:WaitingCount()
    local lines = Read.Field(G, "PostPanel.waitingLines")
    return type(lines) == "table" and #lines or 0
end

function TS:SellAllWaiting() Read.Call(G, "PostPanel.SellAllWaiting") end

--- What everything on Ready to Sell would bring, held and noted rows left
--- out, as the drawer adds it up.
function TS:ReadyWorth(lines)
    lines = lines or self:SellLines()
    if not lines then return nil end
    local total = 0
    for _, line in ipairs(lines) do
        if not line.noted and not line.held then total = total + (Read.Number(line.postTotal) or 0) end
    end
    return total
end

--- A listing of ours went up: Tradeskills' Potential Sale Total counts it,
--- as it counts its own (SaleTotal:NoteListed).
function TS:NoteListed(itemID, quantity, unitPrice)
    if not self:Present() then return end
    Read.Call(G, "SaleTotal.NoteListed", itemID, quantity, unitPrice)
end

--- Tradeskills' Potential Sale Total, worked out as its counter does
--- (SaleTotal.Left on Ready to Sell, plus what went up this visit, which its
--- Posting counts whether its counter is drawn or not): { total, listed,
--- listings, left, count, heldBack, confirming }. Nil when its switch is
--- off or it can't be read.
function TS:SaleTotal(lines)
    if not self:HasSell() then return nil end
    if type(Read.Field(G, "SaleTotal.Left")) ~= "function" then return nil end
    if Read.Call(G, "SaleTotal.IsOn") == false then return nil end
    lines = lines or self:SellLines()
    if not lines then return nil end
    local left, count = Plain("SaleTotal.Left", lines)
    left, count = Read.Number(left), Read.Number(count)
    if not left then return nil end
    local held = 0
    for _, line in ipairs(lines) do
        if line.held and not line.noted then held = held + 1 end
    end
    local listed = Read.Number(Read.Field(G, "SaleTotal.listed")) or 0
    return {
        total = listed + left,
        listed = listed,
        listings = Read.Number(Read.Field(G, "SaleTotal.listings")) or 0,
        left = left,
        count = count or 0,
        heldBack = held,
        confirming = Plain("SaleTotal.Confirming") == true,
    }
end

--- Can Tradeskills' full window be opened from here?
function TS:CanOpenFullWindow()
    return self:Present() and type(Read.Field(G, "UI.OpenFullHere")) == "function"
end

--- Tradeskills' window, here at the auction house (the drawer's Full
--- Window button; our Tradeskills button).
function TS:OpenFullWindow() Read.Call(G, "UI.OpenFullHere") end

--- Is Tradeskills' Post Crafted button on? (Off in Tradeskills today.)
function TS:PostCraftedOn()
    return self:Present() and Read.Field(G, "UI.POST_CRAFTED_BUTTON") == true
        and type(Read.Field(G, "Posting.GetNextPostable")) == "function"
end

--- Post Crafted's click, as Tradeskills' button does it: lists the best
--- stack one of your recipes makes; a right-click opens Tradeskills.
function TS:PostCrafted(mouse)
    if not self:PostCraftedOn() then return end
    if mouse == "RightButton" or Read.Call(G, "Posting.IsBlocked") == true then
        Read.Call(G, "UI.Show")
        return
    end
    local line = Read.Call(G, "Posting.GetNextPostable")
    local allowed, reason = Read.Call(G, "Posting.CanPost", type(line) == "table" and line.itemID or nil)
    if not allowed then
        Plain("Print", type(reason) == "string" and reason or Words("cannot post right now"))
        return
    end
    if type(line) == "table" then
        Read.Call(G, "Posting.Request", line.itemID, line.postQuantity, line.unitPrice)
    else
        Plain("Print", Words("nothing in your bags worth listing right now"))
    end
end

--- Post Crafted's label and hover, as Tradeskills' button shows them: its
--- name, a wait ("12s", "wait") while it can't list yet, and what a click
--- lists. Reads the bags, so only while the button is on.
function TS:PostCraftedState()
    if not self:PostCraftedOn() then return nil end
    local lines = Read.Call(G, "Posting.GetPostable")
    local line = Read.Call(G, "Posting.GetNextPostable", nil, lines)
    local name = Words("Post Crafted")
    if type(line) ~= "table" then
        return { label = name,
            hover = Words("Nothing in your bags that one of your recipes makes, at a price worth listing.") }
    end
    local count, total = Read.Call(G, "Posting.GetSummary", nil, lines)
    local allowed, reason = Read.Call(G, "Posting.CanPost", line.itemID)
    local seconds, waitReason = Read.Call(G, "Posting.SecondsUntilPostable", line.itemID)
    seconds = Read.Number(seconds)
    local label = name
    if seconds and seconds > 0.05 then
        label = ("%ds"):format(math.max(1, math.ceil(seconds)))
    elseif waitReason then
        label = Words("wait")
    end
    local hover
    if allowed then
        hover = self:Format("Lists %d x %s at %s each.\n%d stack(s) to sell, worth about %s.\n\nRight-click for the full list.",
            Read.Number(line.postQuantity) or 0, tostring(line.label or ""),
            Glass.Coins(Read.Number(line.unitPrice) or 0) or "",
            Read.Number(count) or 0, Glass.Coins(Read.Number(total) or 0) or "")
    else
        hover = (type(reason) == "string" and reason or Words("cannot post right now"))
            .. "\n\n" .. Words("Right-click for the full list and prices.")
    end
    return { label = label, hover = hover }
end

--- Ready to Sell's words when it is empty.
function TS:SellEmptyText()
    local text = Read.Call(G, "PostPanel.empty.GetText")
    return type(text) == "string" and text ~= "" and text or nil
end

--- The listing length Tradeskills lists at (1, 2 or 3), or nil.
function TS:Duration()
    if not self:Present() then return nil end
    local value = Read.Number(Config("postDuration"))
    if value == 1 or value == 2 or value == 3 then return value end
    return nil
end

function TS:SetDuration(value)
    if not self:Present() then return end
    SetConfig("postDuration", value)
    Read.Call(G, "PostPanel.Refresh")
end

--------------------------------------------------------------------------------
-- Auctions: Tradeskills' view of your auctions
--------------------------------------------------------------------------------

function TS:HasAuctions()
    return self:Present()
        and type(Read.Field(G, "MyAuctions.Rows")) == "function"
        and type(Read.Field(G, "AuctionsView.BadgeText")) == "function"
end

--- Tradeskills' rows for your auctions (undercut first, then the cheapest,
--- then those no scan can judge, then your other characters'), or nil.
function TS:AuctionRows()
    if not self:HasAuctions() then return nil end
    local rows, summary = Read.Call(G, "MyAuctions.Rows")
    if type(rows) ~= "table" then return nil end
    return rows, type(summary) == "table" and summary or nil
end

--- Where a cheapest auction stands in line ("First in line", "2 ahead of
--- you", "40 more at your price"), or nil when no search has said.
function TS:AuctionPlace(row)
    if row.state ~= "cheapest" then return nil end
    local text = Plain("AuctionsView.PlaceText", row)
    return type(text) == "string" and text or nil
end

--- For an undercut auction: "10c under". Nil for any other.
function TS:AuctionUnder(row)
    if row.state ~= "undercut" or not row.gap then return nil end
    return self:Format("%s under", Glass.Coins(row.gap) or "")
end

--- `n` units of others at your price ("60 more at your price").
function TS:AtYourPrice(n) return self:Format("%d more at your price", n) end

--- For an auction no scan can judge: how old the item's last one is.
function TS:AuctionScanned(row)
    if row.state ~= "unknown" then return nil end
    local age = Read.Number(Read.Call(G, "Prices.GetAge", row.itemID))
    local ago = age and Plain("Util.FormatAgeAgo", age)
    if type(ago) == "string" then return self:Format("Scanned %s", ago) end
    return Words("Never scanned")
end

--- The whole name of the character an auction is on.
function TS:AuctionWho(row)
    local name = Read.Call(G, "Recipes.GetCharacterName", row.who)
    return type(name) == "string" and name or tostring(row.who or "")
end

--- How long an auction has left, in Tradeskills' short words ("7h").
function TS:AuctionLeft(row)
    local left = Read.Number(row.left)
    -- Under a minute FormatAge says "just now", which is for the past.
    local text = left and Plain("Util.FormatAge", math.max(60, left))
    return type(text) == "string" and text or nil
end

--- The auction undercut the most, the one Cancel Next takes; or nil.
function TS:NextUndercut(rows)
    local row = Read.Call(G, "MyAuctions.NextUndercut", rows)
    return type(row) == "table" and row or nil
end

--- The row's state at its right end ("Cheapest", "Overcut", "Cancelling",
--- "Log in to cancel"), and its color key.
function TS:AuctionBadge(row)
    local text, color = Plain("AuctionsView.BadgeText", row)
    if type(text) ~= "string" then return nil end
    return text, color
end

--- How many of yours someone sells under now.
function TS:UndercutCount(rows)
    local n = 0
    for _, row in ipairs(rows or {}) do
        if row.mine and row.state == "undercut" and not row.cancelling then n = n + 1 end
    end
    return n
end

--- Cancels the auction undercut the most, from the click (Tradeskills'
--- Cancel Next: one auction a click, as the game asks).
function TS:CancelNext()
    return Read.Call(G, "MyAuctions.CancelNext") == true
end

function TS:CanCheckPlaces()
    return Read.Call(G, "MyAuctions.CanCheckPlaces") and true or false
end

--- Looks up each of your auctions to see how many sell before yours.
function TS:CheckPlaces()
    Read.Call(G, "MyAuctions.CheckPlaces")
end

--- fn() runs when Tradeskills reads your auctions again, cancels one or
--- learns where one stands.
function TS:WatchAuctions(fn)
    local any = false
    for _, method in ipairs({ "OnRead", "Cancel", "NotePlaces", "NoteMore" }) do
        any = self:After("MyAuctions", method, fn) or any
    end
    return any
end

--------------------------------------------------------------------------------
-- Lists: what the craft queue needs, the crates and your own shopping lists
--------------------------------------------------------------------------------

function TS:HasLists()
    return self:Present()
        and type(Read.Field(G, "ShoppingLists.Lines")) == "function"
        and type(Read.Field(G, "ShoppingLists.QueueLines")) == "function"
end

-- A crate's line in a shopping list's shape.
local function CrateLine(line)
    return { itemID = line.itemID, want = line.needed or 0, have = line.have or 0,
        need = line.shortfall or 0, unit = line.unitCost, cost = line.estimatedCost,
        fromVendor = line.fromVendor, vendorLimited = line.vendorLimited }
end

local function Lines(value)
    local out = {}
    if type(value) ~= "table" then return out end
    for _, line in ipairs(value) do
        if type(line) == "table" and type(line.itemID) == "number" then out[#out + 1] = line end
    end
    return out
end

--- Every list, in Tradeskills' order: what the craft queue needs, the crates
--- in your bags (when Tradeskills shows them), your own lists, and lists
--- from your other account. Each: key, name, lines, and queue, crates, own
--- (with its index) or linked.
function TS:ListGroups()
    if not self:HasLists() then return {} end
    local out = {}
    out[#out + 1] = { key = "queue", name = Words("From your craft queue"), queue = true,
        lines = Lines(Read.Call(G, "ShoppingLists.QueueLines")) }
    if Plain("PostPanel.ShowsCrates") then
        local shopping = Read.Call(G, "PostPanel.ShoppingLines")
        local crates, count = Read.Call(G, "PostPanel.CrateLines", shopping)
        count = Read.Number(count) or 0
        if count > 0 and type(crates) == "table" then
            local lines = {}
            for _, line in ipairs(Lines(crates)) do lines[#lines + 1] = CrateLine(line) end
            out[#out + 1] = { key = "crates", name = self:Format("Waylaid Crates: %d", count), crates = true, lines = lines }
        end
    end
    local readable = Read.Call(G, "ShoppingLists.Readable")
    for _, held in ipairs(type(readable) == "table" and readable or {}) do
        local list = held.list
        if type(list) == "table" and type(list.name) == "string" then
            out[#out + 1] = { key = "list:" .. tostring(list.id or held.index), index = held.index,
                name = list.name, own = true, lines = Lines(Read.Call(G, "ShoppingLists.Lines", held.index)) }
        end
    end
    local linked = Read.Call(G, "ShoppingLists.Linked")
    for _, list in ipairs(type(linked) == "table" and linked or {}) do
        if type(list.key) == "string" then
            out[#out + 1] = { key = list.key, name = tostring(list.name or ""), linked = true,
                lines = Lines(Read.Call(G, "ShoppingLists.LinkedLines", list.key)) }
        end
    end
    return out
end

--- What is still to buy adds up to, and how many have no price yet.
function TS:ListTotal(lines)
    local total, unpriced = Plain("ShoppingLists.Total", lines or {})
    return Read.Number(total) or 0, Read.Number(unpriced) or 0
end

--- Is the line worth looking for at the auction house?
function TS:CanSearchLine(line)
    return Plain("ShoppingLists.CanSearch", line) == true
end

--- The items on `lines` worth looking for.
function TS:SearchableIDs(lines)
    local ids = Plain("ShoppingLists.Searchable", lines or {})
    return type(ids) == "table" and ids or {}
end

--- A version that moves whenever a list changes.
function TS:ListsVersion()
    return Read.Number(Read.Field(G, "ShoppingLists.version")) or 0
end

--- Makes a list: its index, or nil and why.
function TS:MakeList(name) return Read.Call(G, "ShoppingLists.Make", name) end
function TS:RenameList(index, name) return Read.Call(G, "ShoppingLists.Rename", index, name) end
function TS:DeleteList(index) return Read.Call(G, "ShoppingLists.Delete", index) end
--- Saves what the queue needs now as a list of its own.
function TS:SaveQueue(name) return Read.Call(G, "ShoppingLists.SaveQueue", name) end

--- The name and how many of what was typed in Add Item:, as Tradeskills'
--- box reads it ("Peacebloom 40" and "40 Peacebloom" give "Peacebloom",
--- 40); else all of it is the name, and one.
function TS:SplitCount(text)
    local name, count = Plain("ShoppingListsView.SplitCount", text)
    if type(name) ~= "string" then return type(text) == "string" and text or "", 1 end
    count = Read.Number(count)
    return name, count and count >= 1 and math.floor(count) or 1
end

--- Can Add Item: suggest names as the player types, as Tradeskills' does?
function TS:CanSuggest()
    return self:Present() and type(Read.Field(G, "ShoppingLists.Suggest")) == "function"
end

--- Starts Tradeskills' index of names for the suggestions, unless a fresh
--- one is kept; done() runs once a new one is in.
function TS:BuildNames(done)
    Read.Call(G, "ShoppingLists.BuildNames", done)
end

--- The items whose name holds `text`, best first, as Tradeskills' Add Item:
--- box suggests them: { { id, name } }, at most its own six.
function TS:Suggest(text)
    local found = Read.Call(G, "ShoppingLists.Suggest", text)
    local out = {}
    if type(found) ~= "table" then return out end
    for _, entry in ipairs(found) do
        if type(entry) == "table" and type(entry.id) == "number" and type(entry.name) == "string" then
            out[#out + 1] = { id = entry.id, name = entry.name }
        end
    end
    return out
end

--- Adds an item to an own list: `itemID` when a suggestion was picked,
--- else the item `text` names (a name, part of one, a link or an item
--- number), as Tradeskills' box reads it, with a count typed beside the
--- name. True, or nil and why.
function TS:AddItem(index, text, itemID)
    local id, count
    if type(itemID) == "number" then
        id = itemID
        count = select(2, self:SplitCount(text))
    else
        id, count = Plain("ShoppingListsView.ParseAdd", text)
        if type(id) ~= "number" then id, count = Plain("ShoppingLists.ResolveItem", text), 1 end
    end
    if type(id) ~= "number" then
        return nil, Words("No item by that name yet. Shift-click it, or hover over it once and try again.")
    end
    count = Read.Number(count)
    return Read.Call(G, "ShoppingLists.Add", index, id, count and count >= 1 and math.floor(count) or 1)
end

function TS:RemoveItem(index, itemID) return Read.Call(G, "ShoppingLists.Remove", index, itemID) end
function TS:SetWant(index, itemID, want) return Read.Call(G, "ShoppingLists.SetWant", index, itemID, want) end

--- Opens Tradeskills' Rules window for an own list, beside `anchor`.
function TS:ToggleRules(index, anchor) Read.Call(G, "ListRulesUI.Toggle", index, anchor) end

--- The line of text Copy gives for an own list, and the list a pasted line
--- makes (its index, or nil and why).
function TS:ExportList(index) return Read.Call(G, "ShoppingLists.Export", index) end
function TS:ImportList(text) return Read.Call(G, "ShoppingLists.Import", text) end

--------------------------------------------------------------------------------
-- Buy Sets: Tradeskills' own run (Logic/ListSets.lua) on one of your lists.
-- It reads each item's listings through its gate, works out how many whole
-- sets fit under Spend Up To:, and each row is bought with two clicks (Buy,
-- then Confirm), straight from the click.
--------------------------------------------------------------------------------

--- Can Buy Sets run from here?
function TS:HasBuySets()
    return self:Present() and type(Read.Field(G, "ListSets.Start")) == "function"
        and type(Read.Field(G, "ListSets.RunFor")) == "function"
end

--- Buy Sets under way on own list `index`: { phase ("reading" or "ready"),
--- sets, total, active, rows = { { itemID, buy, cost, state, short } } },
--- or nil. A row's state is "todo", "asking", "quoted", "buying", "got" or
--- nil (nothing of it to buy); its cost is the game's price once it gave one.
function TS:BuySetsRun(index)
    if not self:HasBuySets() then return nil end
    local run = Read.Call(G, "ListSets.RunFor", index)
    if type(run) ~= "table" then return nil end
    local out = { phase = run.phase == "ready" and "ready" or "reading",
        sets = Read.Number(run.sets) or 0, total = Read.Number(run.total) or 0, rows = {} }
    if out.phase == "ready" then
        for _, row in ipairs(type(run.rows) == "table" and run.rows or {}) do
            if type(row) == "table" and type(row.itemID) == "number" then
                out.rows[#out.rows + 1] = { itemID = row.itemID, buy = Read.Number(row.buy) or 0,
                    cost = Read.Number(row.quote) or Read.Number(row.cost) or 0,
                    state = type(row.state) == "string" and row.state or nil, short = row.short == true }
            end
        end
        out.active = Read.Number(Read.Call(G, "ListSets.Active"))
    end
    return out
end

--- Starts Buy Sets on own list `index`, spending up to `copper`.
function TS:StartBuySets(index, copper) Read.Call(G, "ListSets.Start", index, copper) end

--- Buy Sets row `i`'s button: Buy asks the game's price, Confirm pays it.
function TS:PressSet(i) Read.Call(G, "ListSets.Press", i) end

--- Stops Buy Sets; anything bought stays bought.
function TS:StopBuySets() Read.Call(G, "ListSets.Stop") end

--- fn() runs each time Buy Sets moves (it redraws Tradeskills' lists then).
function TS:WatchBuySets(fn)
    if not self:HasBuySets() then return false end
    return self:After("ShoppingListsView", "Refresh", fn)
end

--------------------------------------------------------------------------------
-- Snipe: Tradeskills' deal hunter
--------------------------------------------------------------------------------
--
-- Snipe (Tradeskills' Logic/Snipe.lua) searches and buys; its view
-- (UI/SnipeView.lua) sorts the finds and says what each Buy button does. A
-- buy goes from the player's click on our button straight into Snipe's
-- own Pay, the same as the drawer's.

--- Can Snipe be drawn and run from here?
function TS:HasSnipe()
    return self:Present()
        and type(Read.Field(G, "Snipe.Start")) == "function"
        and type(Read.Field(G, "SnipeView.SortedFinds")) == "function"
        and type(Read.Field(G, "SnipeView.RowBuyState")) == "function"
end

--- Snipe shows only while Tradeskills shows it (its Snipe tab setting).
function TS:ShowsSnipe()
    return self:HasSnipe() and Plain("PostPanel.ShowsSnipe") == true
end

--- The finds, in the order Snipe's own list shows them (it holds still
--- while the mouse is on our list), or {}.
function TS:SnipeFinds()
    local rows = self:HasSnipe() and Read.Call(G, "SnipeView.SortedFinds")
    local out = {}
    if type(rows) ~= "table" then return out end
    for _, find in ipairs(rows) do
        if type(find) == "table" and type(find.itemID) == "number" then out[#out + 1] = find end
    end
    return out
end

--- How many finds came in while the list held still.
function TS:SnipeNewCount()
    return Read.Number(Read.Field(G, "SnipeView.newCount")) or 0
end

--- Holds the list still (the mouse is on it) or lets it go.
function TS:SnipeHold(on)
    Read.Call(G, "SnipeView.Hold", on and true or false)
end

--- Is the list holding still?
function TS:SnipeHeld()
    return Read.Field(G, "SnipeView.held") ~= nil
end

--- A click on a row, as the drawer's: asks for its price, or pays for it
--- once known (never a right click).
function TS:SnipeClickRow(find, mouse)
    if type(find) ~= "table" then return end
    Plain("SnipeView.ClickRow", find, nil, mouse or "LeftButton")
end

--- How much of a material's price time is left (0 to 1) and its find, or nil.
function TS:SnipeHoldShare()
    local share = Read.Number(Plain("SnipeView.HoldShare"))
    if not share then return nil end
    local pending = Read.Field(G, "Snipe.pending")
    return share, type(pending) == "table" and pending.find or nil
end

function TS:SnipeRunning()
    return Read.Call(G, "Snipe.IsRunning") == true
end

--- Our list shows, or stops showing: Snipe readies the top deal by our
--- list's order, as it does for the drawer's.
function TS:SnipeSeen(on)
    local snipe = Read.Field(G, "Snipe")
    if type(snipe) ~= "table" then return end
    if not on then self:SnipeHold(false) end
    pcall(function()
        snipe.viewShown = on and true or false
        snipe.topFn = on and function() return TS:SnipeFinds()[1] end or nil
    end)
    if on then Read.Call(G, "Snipe.ReadySoon") end
end

--- fn() runs each time Snipe's finds, buy or settings move.
function TS:WatchSnipe(fn)
    return self:After("SnipeView", "Changed", fn)
end

--- fn() runs each time a search answers (the pass moved on).
function TS:WatchSnipePass(fn)
    return self:After("Snipe", "OnBrowseResults", fn)
end

--- Start Sniping or Stop.
function TS:SnipeToggle() Read.Call(G, "SnipeView.Toggle") end

--- Buy It: what it says and whether it can be clicked; and the click.
function TS:SnipeTop()
    local text, can = Read.Call(G, "SnipeView.BuyState")
    return text or Words("Buy It"), can == true
end

function TS:SnipeBuyTop() Read.Call(G, "SnipeView.BuyTop") end

local function Pending(find)
    local snipe = Read.Field(G, "Snipe")
    local pending = type(snipe) == "table" and snipe.pending or nil
    if type(pending) ~= "table" or pending.find ~= find then return nil, snipe end
    return pending, snipe
end

--- What a row's own Buy button says, and whether it can be clicked. A deal
--- Snipe readied by itself says Buy, not "Buy 20 for 42s": what it comes to
--- is on the big button at the foot. After the player's own click the button
--- keeps the total, as the next click pays it.
function TS:SnipeRowState(find)
    local text, can = Plain("SnipeView.RowBuyState", find)
    local pending, snipe = Pending(find)
    if pending and pending.auto and can == true and snipe.armed ~= pending
        and (pending.phase == "quoted" or pending.phase == "planned") then text = nil end
    return text or Words("Buy"), can == true
end

function TS:SnipeRowBuy(find) Read.Call(G, "SnipeView.RowBuy", find) end

--- The row's x: Snipe stops showing that item (never on My Lists).
function TS:SnipeIgnore(find)
    if type(find) == "table" and find.kind ~= "lists" then Read.Call(G, "Snipe.Ignore", find) end
end

--- Is Snipe asking about or paying for this find now?
function TS:SnipeBusy(find)
    return type(find) == "table" and Pending(find) ~= nil
end

--- The row's last cell: how far under average, or on Below Vendor the
--- profit in copper (the second value).
function TS:SnipeDeal(find)
    if type(find) ~= "table" then return "" end
    if find.kind == "vendor" then return "", Read.Number(Plain("Snipe.Profit", find)) end
    local deal = Read.Number(Plain("Snipe.Deal", find.price, find.worth)) or 0
    return self:Format("%d%% under", deal)
end

--- "x20" or "3 left" under the item's name, or "".
function TS:SnipeQuantity(find)
    if type(find) ~= "table" then return "" end
    local left = Read.Number(find.left)
    if left and left > 0 then return self:Format("%d left", left) end
    local qty = Read.Number(find.qty) or 1
    return qty > 1 and ("x" .. qty) or ""
end

--- The find's hover line for Below Vendor and My Lists, or nil.
function TS:SnipeHover(find)
    if type(find) ~= "table" then return nil end
    if find.kind == "vendor" then
        return self:Format("%1$s each, a vendor pays %2$s", Money(find.price), Money(find.worth))
    elseif find.kind == "lists" then
        return self:Format("%1$s each, you'll pay up to %2$s", Money(find.price), Money(find.worth))
    end
end

--- What an empty list says.
function TS:SnipeEmpty()
    if self:SnipeRunning() then return Words("Looking for deals") end
    return Read.Call(G, "SnipeView.EmptyText") or ""
end

--- "Spent: 1g of 5g" with our coins (or what to set first), and the pass
--- line under it while it runs.
function TS:SnipeSummary()
    local text = Read.Call(G, "SnipeView.Summary") or ""
    local spent, cap = Read.Number(Read.Call(G, "Snipe.Spent")), self:SnipeCap()
    if spent and (cap > 0 or self:SnipeRunning()) then
        text = self:Format("Spent: %1$s of %2$s", MoneyWords(spent), MoneyWords(cap))
    end
    local line = Plain("SnipeView.ProgressText")
    return text, line
end

--- Items checked this pass and how many it holds, or nil.
function TS:SnipeProgress()
    local checked, total = Read.Call(G, "Snipe.Progress")
    checked, total = Read.Number(checked), Read.Number(total)
    if checked and total and total > 0 then return checked, total end
end

--- How Snipe's list is sorted: key (name, average, price, deal) and whether
--- biggest comes first; and a click on a heading.
function TS:SnipeSort()
    return Read.Field(G, "SnipeView.sortKey") or "deal", Read.Field(G, "SnipeView.sortDown") == true
end

function TS:SnipeSortBy(key) Read.Call(G, "SnipeView.SortBy", key) end

--- Snipe's settings, Tradeskills' own saved keys.
function TS:SnipeCap() return Read.Number(Read.Call(G, "Snipe.Cap")) or 0 end
function TS:SnipeConfirmOver() return Read.Number(Read.Call(G, "Snipe.ConfirmOver")) or 0 end
function TS:SnipePercent() return Read.Number(Read.Call(G, "Snipe.Percent")) or 50 end
function TS:SnipeWatch() return Read.Call(G, "Snipe.Watch") or "priced" end
function TS:SnipeList() return Read.Number(Read.Call(G, "Snipe.ListChoice")) end
function TS:SnipeSound() return Config("snipeSound") ~= false end

local function Changed() Read.Call(G, "SnipeView.Changed") end

function TS:SetSnipeCap(copper)
    SetConfig("snipeCap", math.max(0, math.floor(Read.Number(copper) or 0)))
    Changed()
end

function TS:SetSnipeConfirmOver(copper)
    SetConfig("snipeConfirmOver", math.max(0, math.floor(Read.Number(copper) or 0)))
    Changed()
end

--- Snipe Below: 10 to 95.
function TS:SetSnipePercent(value)
    value = Read.Number(value)
    if not value then return end
    SetConfig("snipePct", math.max(10, math.min(95, math.floor(value))))
    Changed()
end

--- The Watch: choices, in Tradeskills' words.
function TS:SnipeWatchOptions()
    return {
        { value = "priced", text = Words("Priced Items") },
        { value = "disenchant", text = Words("To Disenchant") },
        { value = "vendor", text = Words("Below Vendor") },
        { value = "lists", text = Words("My Lists") },
    }
end

--- A new Watch: works its items out again (or starts over while running).
function TS:SetSnipeWatch(value)
    SetConfig("snipeWatch", value)
    local snipe = Read.Field(G, "Snipe")
    if type(snipe) == "table" then
        if not self:SnipeRunning() then pcall(function() snipe.pool = nil end) end
        if self:SnipeRunning() then Read.Call(G, "Snipe.Restart") end
    end
    Changed()
end

--- The List: choices (All Lists, then each list) and a pick (0 = all).
function TS:SnipeListOptions()
    local options = Read.Call(G, "SnipeView.ListOptions")
    if type(options) ~= "table" then return { { value = 0, text = Words("All Lists") } } end
    return options
end

function TS:SetSnipeList(value)
    value = Read.Number(value) or 0
    SetConfig("snipeList", value > 0 and value or nil)
    if self:SnipeRunning() and self:SnipeWatch() == "lists" then Read.Call(G, "Snipe.Restart") end
    Changed()
end

function TS:SetSnipeSound(on) SetConfig("snipeSound", on and true or false) end

--------------------------------------------------------------------------------
-- Favors: buying toward the favor goal, a listing at a time
--------------------------------------------------------------------------------

--- Can the favor goal's buys be drawn and made from here?
function TS:HasFavors()
    return self:Present()
        and type(Read.Field(G, "FavorsView.Steps")) == "function"
        and type(Read.Field(G, "FavorsView.BuyNext")) == "function"
end

--- Favors shows only while Tradeskills shows it (a favor goal is set).
function TS:ShowsFavors()
    return self:HasFavors() and Plain("PostPanel.ShowsFavors") == true
end

--- The steps toward the goal (each: itemID, count, price, done, crate,
--- isNext), how many are left to buy, and the plan (goal, have, gold,
--- reached), as Tradeskills works them out.
function TS:FavorSteps()
    local steps, left, plan = Read.Call(G, "FavorsView.Steps")
    local out = {}
    if type(steps) == "table" then
        for _, step in ipairs(steps) do
            if type(step) == "table" and type(step.itemID) == "number" then out[#out + 1] = step end
        end
    end
    local nextStep = Plain("FavorsView.NextStep", out)
    for _, step in ipairs(out) do step.isNext = step == nextStep end
    return out, Read.Number(left) or 0, type(plan) == "table" and plan or nil, nextStep
end

--- "search" for something sold one at a time (it is looked up on our Buy
--- tab), "buy" for a stack Tradeskills buys itself.
function TS:FavorKind(step)
    return Plain("FavorsView.Kind", step) or "search"
end

--- Buy Next: its words and whether it can be clicked.
function TS:FavorButton(nextStep)
    local pending = Read.Field(G, "FavorsView.pending")
    if type(pending) == "table" then
        if pending.phase == "quoted" and Read.Number(pending.total) then
            return self:Format("Pay %s", Money(pending.total)), true
        end
        return Words("Buy Next"), false
    end
    return Words("Buy Next"), nextStep ~= nil
end

--- Buy Next, from the click: pays for the stack asked about, asks for the
--- next stack, or answers "search" with the step to look up on our Buy tab.
function TS:FavorBuyNext(nextStep)
    local pending = Read.Field(G, "FavorsView.pending")
    if type(pending) ~= "table" and nextStep and self:FavorKind(nextStep) == "search" then
        return "search", nextStep
    end
    Read.Call(G, "FavorsView.BuyNext")
    return "buy"
end

--- The line under the list: what is left to buy, or what to do next.
function TS:FavorNote(steps, left)
    if #steps > 0 and left == 0 then return Words("All bought. Fill the crates and take them to the Supply Officer.") end
    if left > 0 then return L["%d left for your goal."]:format(left) end
    return ""
end

function TS:FavorEmpty(plan)
    if plan and plan.reached then return Words("Favor goal reached!") end
    return Words("No crate has a price yet. Scan the auction house first.")
end

--- "12 of 40 favor" and "about 3g to go" (or nil).
function TS:FavorSummary(plan)
    if not plan or not Read.Number(plan.goal) then return "", nil end
    local have = math.min(Read.Number(plan.have) or 0, plan.goal)
    local gold = Read.Number(plan.gold)
    return self:Format("%d of %d favor", have, plan.goal),
        gold and gold > 0 and self:Format("about %s to go", Money(gold)) or nil
end
