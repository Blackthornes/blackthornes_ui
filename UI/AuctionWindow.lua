--------------------------------------------------------------------------------
-- UI/AuctionWindow.lua: our auction house window (mockups 11 and 12).
--
-- One big glass panel: its name top left, the tabs as plain words (Buy,
-- Sell, Auctions, Bids), Scan, Tradeskills and the worth (Potential Sale
-- Total) when Tradeskills is loaded, Blizzard AH (the game's window in
-- place of ours), the fold and close gems top right, the player's gold
-- bottom left. The game's window, while in use, gets a "Blackthornes UI"
-- button of ours in its title bar to come back. Each tab is its own file and
-- registers here; a tab's page is built the first time it is picked, and only
-- the tab in view does any work.
--
--   AuctionWindow:RegisterTab(key, { order, label, build(page), show(page), hide(page) })
--   AuctionWindow:On(event, fn)   -- fn(event, ...) while the window shows,
--                                    guarded: an error brings back the game's
--   AuctionWindow:SelectTab(key)
--   AuctionWindow:OnShown(key, fn) -- fn() each time the tab comes into view
--
-- Sizes are the mockups' 4K pixels through Theme.S. Its spot is kept as
-- db.windowSpots.auctionHouse, the size picked in Settings ("Window Size:")
-- as db.auctionHouseSize, in hundredths of the size drawn at 100.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local Window = ns.NewModule("AuctionWindow")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S

local NAME = "BlackthornesUIAuctionHouse"
Window.WIDTH, Window.HEIGHT = S(2880), S(1180)
Window.FOLDED = S(80)
-- The header buttons line up from here, left of the gems.
local HEADER_RIGHT = S(126)

Window.defs = {}
Window.order = {}
Window.pages = {}
Window.tabButtons = {}

local function AH() return ns.AuctionHouse end

-- "Window Size:", in hundredths: 100 is the whole size, never more, so
-- every step fits the screen and changes something.
Window.SIZE_MIN, Window.SIZE_MAX, Window.SIZE_STEP = 50, 100, 10

--- The size the player picked, in hundredths.
function Window:Size()
    local size = tonumber(ns.DB().auctionHouseSize) or self.SIZE_MAX
    return math.max(self.SIZE_MIN, math.min(self.SIZE_MAX, size))
end

-- The same as a share of the whole size.
local function Size() return Window:Size() / 100 end

function Window:RegisterTab(key, def)
    def.key = key
    self.defs[key] = def
    self.order[#self.order + 1] = def
    table.sort(self.order, function(a, b) return (a.order or 0) < (b.order or 0) end)
    if self.frame then self:BuildTabs() end
end

--- fn(event, ...) while our window shows; an error brings back the game's.
function Window:On(event, fn)
    return ns.RegisterEvent(event, function(...)
        if not (Window.frame and Window.frame:IsShown()) then return end
        AH():Guard(fn, ...)
    end)
end

--- Is the tab `key` the one in view?
function Window:Showing(key)
    return self.frame ~= nil and self.frame:IsShown() and self.current == key and not self.folded
end

--- fn() each time the tab `key` comes into view: picked, or unfolded on
--- it. For work its tab put off while out of sight.
Window.shownHooks = {}
function Window:OnShown(key, fn)
    local list = self.shownHooks[key] or {}
    list[#list + 1] = fn
    self.shownHooks[key] = list
end

local function TellShown(key)
    for _, fn in ipairs(Window.shownHooks[key] or {}) do ns.Try(fn) end
end

-- A tab (the new look, 2026-12-15): its word, bright gold when picked
-- with a short gold bar under it; no glow.
local function Tab(parent, label)
    local tab = CreateFrame("Button", nil, parent)
    local text = Glass.Text(tab, Z.fontTab, "tab")
    text:SetPoint("TOP", tab, "TOP", 0, -S(6))
    text:SetText(label)
    tab.text = text
    local line = tab:CreateTexture(nil, "ARTWORK")
    Glass.Vertical(line, "tabBarTop", "tabBarBottom")
    line:SetPoint("TOP", tab, "TOP", 0, -(S(6) + Z.fontTab + Z.tabLineGap))
    line:Hide()
    tab.line = line
    local shade = tab:CreateTexture(nil, "ARTWORK")
    Glass.Fill(shade, "tabBarShade")
    shade:SetPoint("TOPLEFT", line, "BOTTOMLEFT")
    shade:SetPoint("TOPRIGHT", line, "BOTTOMRIGHT")
    Glass.Fit(tab, function()
        line:SetHeight(Glass.Whole(tab, Z.tabLine))
        shade:SetHeight(Glass.Px(tab, 2))
    end)
    shade:Hide()
    tab.shade = shade
    function tab:Fit()
        local words = self.text:GetStringWidth() or 0
        self:SetSize(words + 2 * S(22), S(6) + Z.fontTab + Z.tabLineGap + Z.tabLine + S(4))
        self.line:SetWidth(words + 2 * Z.tabLinePad)
    end
    function tab:SetOn(on)
        self.text:SetTextColor(Theme.Unpack(on and "accentHi" or "tab"))
        self.line:SetShown(on)
        self.shade:SetShown(on)
    end
    tab:SetScript("OnEnter", function() if not tab.on then tab.text:SetTextColor(Theme.Unpack("label")) end end)
    tab:SetScript("OnLeave", function() tab:SetOn(tab.on) end)
    tab:Fit()
    return tab
end

--- Is the tab offered now? A tab with `when` shows only while it says so
--- (Tradeskills' Snipe and Favors, as its drawer shows them).
function Window:Offers(def)
    if type(def.when) ~= "function" then return true end
    local ok, on = pcall(def.when)
    return ok and on == true
end

function Window:BuildTabs()
    local x = S(300)
    for _, def in ipairs(self.order) do
        local tab = self.tabButtons[def.key]
        if not tab then
            tab = Tab(self.frame, type(def.label) == "function" and def.label() or def.label)
            tab:SetScript("OnClick", function() AH():Guard(Window.SelectTab, Window, def.key) end)
            self.tabButtons[def.key] = tab
        end
        local offered = self:Offers(def)
        tab:SetShown(offered)
        tab:ClearAllPoints()
        if offered then
            tab:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -S(14))
            x = x + tab:GetWidth() + S(6)
        end
    end
end

function Window:Build()
    if self.frame then return self.frame end
    local UIParent = rawget(_G, "UIParent")
    local frame = Glass.Panel(UIParent, { big = true, name = NAME, strata = "HIGH" })
    frame:SetSize(self.WIDTH, self.HEIGHT)
    frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", S(24), -S(72))
    frame:SetToplevel(true)
    frame:Hide()
    ns.KeepSpot(frame, "auctionHouse", Size)
    local special = rawget(_G, "UISpecialFrames")
    if type(special) == "table" then table.insert(special, NAME) end
    self.frame = frame
    self:FitScreen()

    -- Closing ours (the gem, Escape) closes the auction house.
    frame:SetScript("OnHide", function()
        local def = Window.defs[Window.current]
        if def and def.hide then pcall(def.hide, Window.pages[Window.current]) end
        if Window.quiet then return end
        AH():Close()
    end)

    local title = Glass.Text(frame, Z.fontTitle, "accent")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", S(28), -S(20))
    title:SetText(L["Auction House"])

    local close = Glass.Gem(frame, "close", function() frame:Hide() end)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -S(18), -S(16))
    frame.close = close
    local fold = Glass.Gem(frame, "fold", function() Window:SetFolded(not Window.folded) end)
    fold:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -S(74), -S(16))
    frame.fold = fold

    -- Scan, when Tradeskills' scan can be started from here. It reads Cancel
    -- while a scan runs, at one width so nothing beside it moves.
    local scan = Glass.Button(frame, L["Cancel"], { onClick = function()
        local ts = ns.Read.Tradeskills
        ts:Scan()
        Window:UpdateScan()
    end })
    local cancelWidth = scan:GetWidth()
    scan:SetLabel(L["Scan"])
    scan.fixedWidth = math.max(cancelWidth, scan:GetWidth())
    scan:SetLabel(L["Scan"])
    scan:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -HEADER_RIGHT, -S(12))
    scan:HookScript("OnEnter", function(self)
        local tip = rawget(_G, "GameTooltip")
        local words = ns.Read.Tradeskills and ns.Try(ns.Read.Tradeskills.ScanHover, ns.Read.Tradeskills)
        if not (tip and type(words) == "string") then return end
        tip:SetOwner(self, "ANCHOR_BOTTOM")
        tip:SetText(words, 1, 1, 1, 1, true)
        tip:Show()
    end)
    scan:HookScript("OnLeave", Glass.TipLeave)
    scan:Hide()
    frame.scan = scan
    self:BuildHeaderButtons(frame)
    frame.scanLine = self:BuildScanLine(frame)
    local ts = ns.Read.Tradeskills
    ts:WatchScans(function(info)
        Window:ScanFinished(info)
        ns.Coalesce("auctionWindow.scan", 0.1, function() Window:UpdateScan() end)
    end)
    ts:WatchScanStarts(function() Window:UpdateScan() end)

    local gold = Glass.Text(frame, S(27), "text")
    -- On the middle of the foot, in line with every tab's own bottom row.
    gold:SetPoint("LEFT", frame, "BOTTOMLEFT", S(34), ns.AuctionSell.MIDDLE)
    frame.gold = gold

    -- What Ready to Sell would bring, left of Scan, when Tradeskills is loaded.
    local worth = CreateFrame("Frame", nil, frame)
    worth:SetSize(S(260), S(60))
    -- One line: the label, then the money.
    local worthCoins = Glass.Text(worth, Z.fontRow, "text")
    worthCoins:SetPoint("RIGHT", worth, "RIGHT", 0, 0)
    worthCoins:SetJustifyH("RIGHT")
    local worthLabel = Glass.Text(worth, Z.fontHeading, "label")
    worthLabel:SetPoint("RIGHT", worthCoins, "LEFT", -S(34), 0)
    worthLabel:SetJustifyH("RIGHT")
    worth.label, worth.coins = worthLabel, worthCoins
    worth:EnableMouse(true)
    worth:SetScript("OnEnter", function(self) Window:ShowWorthCard(self) end)
    worth:SetScript("OnLeave", Glass.TipLeave)
    worth:Hide()
    frame.worth = worth

    self:BuildTabs()
    return frame
end

function Window:UpdateScan()
    local frame = self.frame
    if not frame then return end
    local ts = ns.Read.Tradeskills
    local can = ts and ts:CanScan()
    frame.scan:SetShown(can and not self.folded)
    if can then
        local running = ts:IsScanning()
        frame.scan:SetPicked(running)
        frame.scan:SetLabel(running and L["Cancel"] or L["Scan"])
    end
    self:LayHeader()
    self:UpdateScanLine()
    self:UpdateWorth()
end

--------------------------------------------------------------------------------
-- Tradeskills' buttons beside Scan, in its words: Tradeskills (its window,
-- here; the drawer's Full Window) and Post Crafted (only while Tradeskills
-- has it on). Then ours, Blizzard AH, always there while the window is open
-- out. From the right: Scan, Tradeskills, Post Crafted, Blizzard AH;
-- the scan line and the worth sit left of the last one shown.
--------------------------------------------------------------------------------

function Window:BuildHeaderButtons(frame)
    local ts = ns.Read.Tradeskills
    local full = Glass.Button(frame, ts:Words("Tradeskills"), { onClick = function()
        ts:OpenFullWindow()
    end })
    full:Hide()
    frame.fullWindow = full

    local post = Glass.Button(frame, ts:Words("Post Crafted"), { onClick = function(_, mouse)
        ts:PostCrafted(mouse)
        Window:UpdatePostCrafted()
    end })
    post:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    post:HookScript("OnEnter", function(self)
        local tip = rawget(_G, "GameTooltip")
        local state = Window:UpdatePostCrafted()
        if not (tip and state and state.hover) then return end
        tip:SetOwner(self, "ANCHOR_BOTTOM")
        tip:SetText(state.hover, 1, 1, 1, 1, true)
        tip:Show()
    end)
    post:HookScript("OnLeave", Glass.TipLeave)
    post:Hide()
    frame.postCrafted = post

    -- The game's window in place of ours, kept as the Settings switch keeps it.
    local blizzard = Glass.Button(frame, L["Blizzard AH"], { onClick = function()
        AH():UseGame(true)
    end })
    blizzard:Hide()
    frame.gameAH = blizzard
end

--- Post Crafted's label as Tradeskills works it out; its state, or nil.
function Window:UpdatePostCrafted()
    local post = self.frame and self.frame.postCrafted
    local ts = ns.Read.Tradeskills
    if not (post and post:IsShown() and ts) then return nil end
    local state = ns.Try(ts.PostCraftedState, ts)
    if type(state) == "table" and state.label then post:SetLabel(state.label) end
    return type(state) == "table" and state or nil
end

--- Places Tradeskills, Post Crafted and Blizzard AH left of Scan, and the
--- scan line and the worth left of the last button shown.
function Window:LayHeader()
    local frame = self.frame
    if not frame then return end
    local ts = ns.Read.Tradeskills
    local open = not self.folded
    local last
    local function Place(button, shown)
        button:SetShown(shown)
        if not shown then return end
        button:ClearAllPoints()
        if last then
            button:SetPoint("TOPRIGHT", last, "TOPLEFT", -S(16), 0)
        else
            button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -HEADER_RIGHT, -S(12))
        end
        last = button
    end
    if frame.scan:IsShown() then last = frame.scan end
    Place(frame.fullWindow, open and ts ~= nil and ts:CanOpenFullWindow() == true)
    Place(frame.postCrafted, open and ts ~= nil and ts:PostCraftedOn() == true)
    Place(frame.gameAH, open)
    self:UpdatePostCrafted()
    for _, piece in ipairs({ frame.scanLine, frame.worth }) do
        piece:ClearAllPoints()
        if last then
            piece:SetPoint("TOPRIGHT", last, "TOPLEFT", -S(24), 0)
        else
            piece:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -HEADER_RIGHT, -S(12))
        end
    end
    -- The worth's one line sits level with the buttons' words.
    frame.worth:SetHeight(last and last:GetHeight() or S(60))
end

--------------------------------------------------------------------------------
-- The scan line: what a running scan is doing, left of Scan, as Tradeskills'
-- own bar showed it (the owner, 2026-12-10). Its words are Tradeskills'; a
-- thin gold bar under them fills as the pages come in, and a glint runs
-- along it while there is nothing to measure yet. A finished scan fills the
-- bar and says what it found for a few seconds. It only ticks while shown.
--------------------------------------------------------------------------------

local SCAN_TICK = 0.2       -- how often a running scan is read again
local SCAN_DONE_HOLD = 5    -- seconds a finished scan's line stays (as Tradeskills')
local GLINT_SPEED = S(160)  -- how far the glint runs a second

function Window:BuildScanLine(frame)
    local line = CreateFrame("Frame", nil, frame)
    line:SetSize(S(760), S(60))
    local text = Glass.Text(line, Z.fontSmall, "text")
    text:SetPoint("TOPLEFT", line, "TOPLEFT", 0, -S(2))
    text:SetPoint("TOPRIGHT", line, "TOPRIGHT", 0, -S(2))
    text:SetJustifyH("RIGHT")
    text:SetWordWrap(true)
    line.text = text

    local track = CreateFrame("Frame", nil, line)
    track:SetSize(S(420), S(6))
    track:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", 0, S(8))
    local back = track:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(track)
    Glass.Fill(back, "xpBack")
    line.track = track
    local fill = track:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 0)
    fill:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 0, 0)
    fill:SetWidth(Glass.Pixel(track))
    Glass.Horizontal(fill, "accent", "accentHi")
    fill:Hide()
    line.fill = fill
    local glint = track:CreateTexture(nil, "OVERLAY")
    glint:SetSize(S(56), S(6))
    Glass.Horizontal(glint, "accent", "accentHi", 0, 1)
    glint:Hide()
    line.glint = glint
    line.glintAt, line.since, line.doneLeft = 0, 0, 0

    line:SetScript("OnUpdate", function(self, elapsed)
        if self.glint:IsShown() then
            local span = math.max(1, (self.track:GetWidth() or 0) - (self.glint:GetWidth() or 0))
            self.glintAt = (self.glintAt + elapsed * GLINT_SPEED) % span
            self.glint:ClearAllPoints()
            self.glint:SetPoint("LEFT", self.track, "LEFT", self.glintAt, 0)
        end
        if self.doneLeft > 0 then
            self.doneLeft = math.max(0, self.doneLeft - elapsed)
            if self.doneLeft == 0 then Window:UpdateScan() end
            return
        end
        self.since = self.since + elapsed
        if self.since >= SCAN_TICK then
            self.since = 0
            Window:UpdateScan()
        end
    end)
    line:Hide()
    return line
end

--- Sets the bar to `fraction` (0 to 1), or a running glint when nil.
local function SetScanBar(line, fraction)
    if fraction then
        local width = (line.track:GetWidth() or 0) * fraction
        line.fill:SetWidth(math.max(Glass.Pixel(line.track), width))
        line.fill:SetShown(fraction > 0)
        line.glint:Hide()
    else
        line.fill:Hide()
        line.glint:Show()
    end
end

--- Draws the scan line from Tradeskills' scanner, or puts it away.
function Window:UpdateScanLine()
    local line = self.frame and self.frame.scanLine
    if not line then return end
    local ts = ns.Read.Tradeskills
    local status = (not self.folded) and ts and ts:CanScan() and ns.Try(ts.ScanStatus, ts) or nil
    if type(status) == "table" then
        line.doneLeft = 0
        line.text:SetText(status.text or "")
        line.text:SetTextColor(Theme.Unpack("text"))
        SetScanBar(line, status.fraction)
        line:Show()
        return
    end
    if line.doneLeft > 0 and not self.folded then
        line:Show()
        return
    end
    line:Hide()
end

--- A scan finished with `info` ({ items }): a full bar and what it found.
function Window:ScanFinished(info)
    local line = self.frame and self.frame.scanLine
    local ts = ns.Read.Tradeskills
    if not (line and ts) then return end
    local items = type(info) == "table" and tonumber(info.items) or nil
    if not items then return end
    line.doneLeft = SCAN_DONE_HOLD
    line.text:SetText(ts:Format("Scan complete: %s prices updated", ts:Comma(items)))
    line.text:SetTextColor(Theme.Unpack("good"))
    SetScanBar(line, 1)
    line:SetShown(not self.folded)
    self:UpdateWorth()
end

--- The worth at the top right. With Tradeskills' Potential Sale Total on
--- (its own switch), what everything ready to sell should bring this visit,
--- holding still as things are listed and waiting while a listing is still
--- being confirmed, as its counter does. Otherwise Ready to Sell's worth.
function Window:UpdateWorth()
    local frame = self.frame
    if not frame then return end
    -- Out of sight (folded, closed, or a scan's line in its place): nothing
    -- is worked out. Tradeskills' total copies every sell line, and the scan
    -- line asks 5 times a second. A total held for a listing being confirmed
    -- is let go, so the worth comes back with what is true then.
    if self.folded or not frame:IsShown() or frame.scanLine:IsShown() then
        frame.worth:Hide()
        self.saleShown = nil
        return
    end
    local ts = ns.Read.Tradeskills
    local sale = ts and ns.Try(ts.SaleTotal, ts) or nil
    if type(sale) ~= "table" then sale = nil end
    self.sale = sale
    local copper, label
    if sale then
        if sale.confirming and self.saleShown then
            copper = self.saleShown
        else
            copper = sale.total
            self.saleShown = copper
        end
        label = ts:Words("Potential Sale Total:")
    else
        copper = ts and ts:HasSell() and ts:ReadyWorth() or nil
        label = ts and ts:Words("Ready to Sell")
    end
    local shown = copper ~= nil and copper > 0
    frame.worth:SetShown(shown)
    if not shown then return end
    frame.worth.label:SetText(label)
    frame.worth.coins:SetText(Glass.Coins(copper) or "")
    -- Wide enough that its card shows over the label too.
    frame.worth:SetWidth(math.ceil((frame.worth.label:GetStringWidth() or 0) + S(34)
        + (frame.worth.coins:GetStringWidth() or 0)))
end

--- The worth again a moment from now: a burst of drawer rows (one per
--- listing, many on a bag change) works the total out once.
function Window:UpdateWorthSoon()
    ns.Coalesce("auctionWindow.worth", 0.05, function() Window:UpdateWorth() end)
end

--- The Potential Sale Total's card, in Tradeskills' words: what it is, how
--- many went up, what is still to list and how many were held back.
function Window:ShowWorthCard(owner)
    local tip = rawget(_G, "GameTooltip")
    local ts = ns.Read.Tradeskills
    local sale = self.sale
    if not (tip and ts and sale) then return end
    tip:SetOwner(owner, "ANCHOR_BOTTOM")
    tip:SetText(ts:Words("Potential Sale Total"), Theme.Unpack("accentHi"))
    tip:AddLine(ts:Words("What everything ready to sell should bring in, at the prices on the list. It stays the same as you list things, and follows the prices as a scan runs."),
        1, 1, 1, true)
    tip:AddLine(" ")
    local r, g, b = Theme.Unpack("muted")
    local function Pair(left, right)
        tip:AddDoubleLine(left, right, r, g, b, 1, 1, 1)
    end
    Pair(ts:Words("Listed:"), ts:Format("%d of %d", sale.listings, sale.listings + sale.count))
    Pair(ts:Words("Still to List:"), Glass.Coins(sale.left) or "")
    if sale.heldBack > 0 then
        Pair(ts:Words("Held Back:"), ts:Format("%d (not counted)", sale.heldBack))
    end
    tip:Show()
end

function Window:UpdateGold()
    if not self.frame then return end
    self.frame.gold:SetText(Glass.Coins(tonumber(ns.CallGlobal("GetMoney")) or 0) or "")
end

function Window:SelectTab(key)
    local def = self.defs[key]
    if not def then return end
    self:Build()
    local old = self.current
    if old and old ~= key and self.pages[old] then
        local oldDef = self.defs[old]
        if oldDef.hide then oldDef.hide(self.pages[old]) end
        self.pages[old]:Hide()
    end
    local page = self.pages[key]
    if not page then
        page = CreateFrame("Frame", nil, self.frame)
        page:SetAllPoints(self.frame)
        page:Hide()
        self.pages[key] = page
        if def.build then def.build(page) end
    end
    self.current = key
    ns.DB().lastTab = key
    for tabKey, tab in pairs(self.tabButtons) do
        tab.on = tabKey == key
        tab:SetOn(tab.on)
    end
    if not self.folded then
        page:Show()
        if def.show then def.show(page) end
        TellShown(key)
    end
    self:WheelSoon()
end

--- The mouse wheel follows the tab showing (Logic/AuctionWheel.lua).
function Window:WheelSoon()
    if ns.AuctionWheel then ns.AuctionWheel:Soon() end
end

-- Room kept between the window and the screen's edges when it is made
-- smaller to fit.
local FIT_MARGIN = S(48)

--- Makes the window smaller when the screen is too small for it (a large
--- UI scale): its sizes are the mockups', which fit only small UI scales.
--- Then to the size picked in Settings, a share of that.
function Window:FitScreen()
    local frame = self.frame
    local parent = rawget(_G, "UIParent")
    if not (frame and parent) then return end
    local width = tonumber(ns.Try(parent.GetWidth, parent))
    local height = tonumber(ns.Try(parent.GetHeight, parent))
    local scale = 1
    if width and width > 0 then scale = math.min(scale, (width - FIT_MARGIN) / self.WIDTH) end
    if height and height > 0 then scale = math.min(scale, (height - FIT_MARGIN) / self.HEIGHT) end
    scale = math.max(0.4, scale) * Size()
    if math.abs((tonumber(ns.Try(frame.GetScale, frame)) or 1) - scale) > 0.001 then
        frame:SetScale(scale)
    end
    Glass.Refit(frame)
end

-- When the height changes, the top left corner stays where it is. The game
-- keeps a dragged window by the point nearest its middle, so a fold would
-- otherwise shrink it toward its middle and move the strip away.
local function PinTop(frame)
    local parent = rawget(_G, "UIParent")
    local left = tonumber(ns.Try(frame.GetLeft, frame))
    local top = tonumber(ns.Try(frame.GetTop, frame))
    if not (parent and left and top) then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", left, top)
end

--- "Window Size:": the size picked, kept and shown at once. The window's
--- top left corner stays where it is on the screen.
function Window:SetSize(size)
    local old = Size()
    ns.DB().auctionHouseSize = tonumber(size)
    local by = old / Size()
    if by == 1 then return end
    -- A spot is in the window's own units, so its numbers change with them.
    local spot = ns.DB().windowSpots.auctionHouse
    local frame = self.frame
    if frame then
        PinTop(frame)
        local point, parent, relativePoint, x, y = frame:GetPoint(1)
        x, y = (x or 0) * by, (y or 0) * by
        self:FitScreen()
        frame:ClearAllPoints()
        frame:SetPoint(point, parent, relativePoint, x, y)
        if spot then ns.DB().windowSpots.auctionHouse = { point, relativePoint, x, y } end
    elseif spot then
        spot[3], spot[4] = (tonumber(spot[3]) or 0) * by, (tonumber(spot[4]) or 0) * by
    end
end

--- Folds the window to its top strip, or opens it out again.
function Window:SetFolded(folded)
    self.folded = folded and true or false
    local frame = self:Build()
    PinTop(frame)
    frame:SetHeight(self.folded and self.FOLDED or self.HEIGHT)
    frame.gold:SetShown(not self.folded)
    local page = self.current and self.pages[self.current]
    if page then
        local def = self.defs[self.current]
        if self.folded then
            if def.hide then def.hide(page) end
            page:Hide()
        else
            page:Show()
            if def.show then def.show(page) end
            TellShown(self.current)
        end
    end
    self:UpdateScan()
    self:WheelSoon()
end

--- The tab to open on: Buy, as the game's own window does, or the one used
--- last with "Open on the Last Tab:" on (Buy when it isn't there now).
function Window:FirstTab()
    local db = ns.DB()
    local last = db.openLastTab == true and self.defs[db.lastTab or ""] or nil
    if last and self:Offers(last) then return db.lastTab end
    return self.order[1] and self.order[1].key
end

function Window:Open()
    local frame = self:Build()
    self.folded = false
    self:FitScreen()
    PinTop(frame)
    frame:SetHeight(self.HEIGHT)
    frame.gold:Show()
    self.quiet = false
    self.saleShown = nil
    -- A scan that finished right before the last visit ended is old news.
    frame.scanLine.doneLeft = 0
    frame:Show()
    self:UpdateGold()
    self:BuildTabs()
    self:UpdateScan()
    self:SelectTab(self:FirstTab())
end

--- Hides ours without closing the auction house (the switch, a close the
--- game already made, an error).
function Window:HideQuietly()
    if not (self.frame and self.frame:IsShown()) then return end
    self.quiet = true
    self.frame:Hide()
    self.quiet = false
end

--------------------------------------------------------------------------------
-- The way back: while the game's window is in use, a "Blackthornes UI"
-- button of ours sits in its title bar, left of its close button (the owner,
-- 2026-12-14). It is our own button, made a child of the game's window so it
-- goes where the window goes and draws over its title bar. Only our button
-- is shown, hidden or placed; nothing is called on the game's window.
-- Logic/AuctionHouse.lua says when it shows.
--------------------------------------------------------------------------------

local GAME_BUTTON_HEIGHT = S(36)
local GAME_BUTTON_FONT = S(21)
local GAME_BUTTON_PAD = S(22)
local GAME_BUTTON_GAP = S(14)   -- between it and the close button

-- The game's close button: its key, else its name. Nil when neither is there.
local function GameClose(game)
    local close = ns.Try(function() return game.CloseButton end)
    if type(close) ~= "table" then close = rawget(_G, "AuctionHouseFrameCloseButton") end
    if type(close) == "table" and type(close.GetFrameLevel) == "function" then return close end
    return nil
end

-- Its frame level: over the title bar, its words and the close button.
local function OverTitleBar(game, close)
    local level = tonumber(ns.Try(game.GetFrameLevel, game)) or 0
    local title = ns.Try(function() return game.TitleContainer end)
    for _, piece in ipairs({ close, title }) do
        if type(piece) == "table" and type(piece.GetFrameLevel) == "function" then
            level = math.max(level, tonumber(ns.Try(piece.GetFrameLevel, piece)) or 0)
        end
    end
    return level + 2
end

-- Its edge and width, from the scale the game's window has now. Another
-- addon can shrink that window to a dot and grow it back while our button
-- is on it (see SHRUNK in UI/Glass.lua), so this is asked at every show.
local function FitGameButton(button)
    button:Snap()
    button.fixedWidth = math.max(GAME_BUTTON_HEIGHT, Glass.TextWidth(button.label) + 2 * GAME_BUTTON_PAD)
    button:SetLabel("Blackthornes UI")
end

function Window:BuildGameButton(game)
    local button = Glass.Button(game, "Blackthornes UI", {
        height = GAME_BUTTON_HEIGHT,
        size = GAME_BUTTON_FONT,
        onClick = function()
            local house = AH()
            if house.failedThisVisit then return end
            house:UseGame(false)
        end,
    })
    button:Hide()
    button.house = game
    self.gameButton = button
    return button
end

--- Shows our button on the game's window `game`, or hides it (nil).
function Window:ShowGameButton(game)
    local button = self.gameButton
    if not game then
        if button then button:Hide() end
        return
    end
    if not (button and button.house == game) then
        if button then button:Hide() end
        button = self:BuildGameButton(game)
    end
    local close = GameClose(game)
    button:ClearAllPoints()
    if close then
        button:SetPoint("RIGHT", close, "LEFT", -GAME_BUTTON_GAP, 0)
    else
        button:SetPoint("TOPRIGHT", game, "TOPRIGHT", -S(68), -S(8))
    end
    button:SetFrameLevel(OverTitleBar(game, close))
    FitGameButton(button)
    button:Show()
end

function Window:OnLoad()
    self:On("PLAYER_MONEY", function() Window:UpdateGold() end)
    for _, event in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
        self:On(event, function() Window:FitScreen() end)
    end
end
