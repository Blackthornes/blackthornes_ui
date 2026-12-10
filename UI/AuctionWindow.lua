--------------------------------------------------------------------------------
-- UI/AuctionWindow.lua: our auction house window (mockups 11 and 12).
--
-- One big glass panel: its name top left, the tabs as plain words (Buy,
-- Sell, Auctions, Bids), Scan when Tradeskills can scan, the fold and close
-- gems top right, the player's gold bottom left. Each tab is its own file and
-- registers here; a tab's page is built the first time it is picked, and only
-- the tab in view does any work.
--
--   AuctionWindow:RegisterTab(key, { order, label, build(page), show(page), hide(page) })
--   AuctionWindow:On(event, fn)   -- fn(event, ...) while the window shows,
--                                    guarded: an error brings back the game's
--   AuctionWindow:SelectTab(key)
--
-- Sizes are the mockups' 4K pixels through Theme.S. Its spot is kept as
-- db.windowSpots.auctionHouse.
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

Window.defs = {}
Window.order = {}
Window.pages = {}
Window.tabButtons = {}

local function AH() return ns.AuctionHouse end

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

local function Tab(parent, label)
    local tab = CreateFrame("Button", nil, parent)
    local text = Glass.Text(tab, Z.fontTab, "tab")
    text:SetPoint("TOP", tab, "TOP", 0, -S(6))
    text:SetText(label)
    tab.text = text
    local line = tab:CreateTexture(nil, "ARTWORK")
    Glass.Fill(line, "accentHi")
    line:SetHeight(Z.tabLine)
    line:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", S(14), 0)
    line:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -S(14), 0)
    line:Hide()
    tab.line = line
    tab.glow = Glass.LineGlow(tab, line, "accent", S(6), "BORDER", 0, Z.tabLine)
    tab.glow:SetShown(false)
    function tab:Fit()
        local width = (self.text:GetStringWidth() or 0) + 2 * S(22)
        self:SetSize(width, S(6) + Z.fontTab * 1.2 + S(12))
    end
    function tab:SetOn(on)
        self.text:SetTextColor(Theme.Unpack(on and "text" or "tab"))
        self.line:SetShown(on)
        self.glow:SetShown(on)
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
    ns.KeepSpot(frame, "auctionHouse")
    local special = rawget(_G, "UISpecialFrames")
    if type(special) == "table" then table.insert(special, NAME) end
    self.frame = frame

    -- Closing ours (the gem, Escape) closes the auction house.
    frame:SetScript("OnHide", function()
        if Window.current and Window.defs[Window.current] then
            local def = Window.defs[Window.current]
            if def.hide then pcall(def.hide, Window.pages[Window.current]) end
        end
        if Window.quiet then return end
        AH():Close()
    end)

    local title = Glass.Text(frame, Z.fontTitle, "accentHi")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", S(28), -S(20))
    title:SetText(L["Auction House"])
    frame.title = title

    local close = Glass.Gem(frame, "close", function() frame:Hide() end)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -S(18), -S(16))
    frame.close = close
    local fold = Glass.Gem(frame, "fold", function() Window:SetFolded(not Window.folded) end)
    fold:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -S(68), -S(16))
    frame.fold = fold

    -- Scan, when Tradeskills' scan can be started from here.
    local scan = Glass.Button(frame, L["Scan"], { onClick = function()
        local ts = ns.Read.Tradeskills
        ts:Scan()
        Window:UpdateScan()
    end })
    scan:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -S(126), -S(12))
    scan:Hide()
    frame.scan = scan
    local ts = ns.Read.Tradeskills
    if ts and ts.WatchScans then
        ns.Try(ts.WatchScans, ts, function()
            ns.Coalesce("auctionWindow.scan", 0.1, function()
                Window:UpdateScan()
                if Window.OnPrices then Window:OnPrices() end
            end)
        end)
    end

    local gold = Glass.Text(frame, S(27), "text")
    gold:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", S(30), S(20))
    frame.gold = gold

    -- What Ready to Sell would bring, left of Scan, when Tradeskills is loaded.
    local worth = CreateFrame("Frame", nil, frame)
    worth:SetSize(S(260), S(60))
    local worthLabel = Glass.Text(worth, Z.fontSmall, "muted")
    worthLabel:SetPoint("TOPRIGHT", worth, "TOPRIGHT", 0, 0)
    worthLabel:SetJustifyH("RIGHT")
    local worthCoins = Glass.Text(worth, Z.fontRow, "text")
    worthCoins:SetPoint("TOPRIGHT", worthLabel, "BOTTOMRIGHT", 0, -S(4))
    worthCoins:SetJustifyH("RIGHT")
    worth.label, worth.coins = worthLabel, worthCoins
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
    if can then frame.scan:SetPicked(ts:IsScanning()) end
    self:UpdateWorth()
end

--- Ready to Sell's worth at the top right, from Tradeskills' own rows.
function Window:UpdateWorth()
    local frame = self.frame
    if not frame then return end
    local ts = ns.Read.Tradeskills
    local copper = ts and ts:HasSell() and ts:ReadyWorth() or nil
    local shown = copper ~= nil and copper > 0 and not self.folded
    frame.worth:SetShown(shown)
    if not shown then return end
    frame.worth.label:SetText(ts:Words("Ready to Sell"))
    frame.worth.coins:SetText(Glass.Coins(copper) or "")
    frame.worth:ClearAllPoints()
    if frame.scan:IsShown() then
        frame.worth:SetPoint("TOPRIGHT", frame.scan, "TOPLEFT", -S(24), 0)
    else
        frame.worth:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -S(126), -S(12))
    end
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
    for tabKey, tab in pairs(self.tabButtons) do
        tab.on = tabKey == key
        tab:SetOn(tab.on)
    end
    if not self.folded then
        page:Show()
        if def.show then def.show(page) end
    end
end

--- Folds the window to its top strip, or opens it out again.
function Window:SetFolded(folded)
    self.folded = folded and true or false
    local frame = self:Build()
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
        end
    end
    self:UpdateScan()
end

--- Opens ours on Buy, as the game's own window opens.
function Window:Open()
    local frame = self:Build()
    self.folded = false
    frame:SetHeight(self.HEIGHT)
    frame.gold:Show()
    self.quiet = false
    frame:Show()
    self:UpdateGold()
    self:BuildTabs()
    self:UpdateScan()
    local first = self.order[1] and self.order[1].key
    self:SelectTab(first)
end

--- Hides ours without closing the auction house (the switch, a close the
--- game already made, an error).
function Window:HideQuietly()
    if not (self.frame and self.frame:IsShown()) then return end
    self.quiet = true
    self.frame:Hide()
    self.quiet = false
end

function Window:OnLoad()
    self:On("PLAYER_MONEY", function() Window:UpdateGold() end)
end

-- The tab files register after this one; Buy goes first.
