--------------------------------------------------------------------------------
-- Logic/AuctionWheel.lua: Tradeskills' "Mouse Wheel" in our auction house.
--
-- With "Mouse Wheel" on (Tradeskills' Settings, `mouseWheelListing`), the
-- wheel does the job of our tab showing, as it did for the tab showing in
-- Tradeskills' drawer: on Sell a turn lists the next stack, on Auctions a
-- turn cancels the next undercut one, and on Snipe wheel up buys the top
-- find (Snipe's own wheel switch, `snipeWheel`). On every other tab the
-- wheel stays the player's.
--
-- On Sell, with an item picked in our form and Post lit, a turn posts it as
-- Post does, with the form's amount, price and duration (the owner picked
-- it, 2026-12-11: a turn with Red Wolf Meat picked only said nothing was
-- worth listing). With nothing picked a turn lists the next stack. A notch
-- right after our listing, or while it is on its way, does nothing, so a
-- flick posts once and never lists a stack of something else. A price
-- Post asks about is never listed by a turn.
--
-- How: the game takes a real click or key press for each listing, cancel
-- and buy, and a wheel turn bound to a button is one. On Sell, Tradeskills'
-- own wheel does it: its drawer (faded behind ours) stands on its Sell view,
-- and Tradeskills binds the wheel to its own buttons, as it always has; our
-- PostTurn is asked first (TS:WheelFirst) and takes the turn when the form
-- has an item to post. On
-- every other tab the drawer stands on its Buy view, which gives the wheel no
-- job, so Tradeskills lets the wheel go. On Auctions and Snipe our own two
-- buttons (never shown, never take the mouse) get the wheel through override
-- bindings held by our own frame. While the wheel has a job, our lists let
-- every turn through (their bars still drag), and the game's window and the
-- drawer faded under ours take no turn at all (UI/Veil.lua turns their
-- wheel off with their mouse). Bindings can't change in a
-- fight: the change waits for its end. When the auction house closes, the
-- wheel is the player's again and the drawer goes back to the view it had.
--------------------------------------------------------------------------------

local _, ns = ...

local Wheel = ns.NewModule("AuctionWheel")

Wheel.UP = "BlackthornesUIWheelUp"
Wheel.DOWN = "BlackthornesUIWheelDown"
Wheel.ACTIONS = {
    MOUSEWHEELUP = "CLICK " .. Wheel.UP .. ":LeftButton",
    MOUSEWHEELDOWN = "CLICK " .. Wheel.DOWN .. ":LeftButton",
}

-- The jobs our own buttons do; "list" is Tradeskills' own wheel's.
local OURS = { cancel = true, buy = true }

local function TS() return ns.Read and ns.Read.Tradeskills end
local function Window() return ns.AuctionWindow end

local function InFight()
    local fight = rawget(_G, "InCombatLockdown")
    return type(fight) == "function" and fight() == true
end

local function Now()
    local clock = rawget(_G, "GetTime")
    return type(clock) == "function" and clock() or 0
end

--- Is our window up and open (not folded)?
local function WindowOpen()
    local window = Window()
    return window ~= nil and window.frame ~= nil and window.frame:IsShown() and not window.folded
end

--- The job our tab gives the wheel: "list", "cancel", "buy", or nil.
function Wheel:Job()
    if not WindowOpen() then return nil end
    local ts = TS()
    if not (ts and ts:Present()) then return nil end
    local tab = Window().current
    if tab == "sell" then
        return ts:WheelOn() and ts:HasSell() and "list" or nil
    elseif tab == "auctions" then
        return ts:WheelOn() and ts:HasAuctions() and "cancel" or nil
    elseif tab == "snipe" then
        return ts:SnipeWheelOn() and ts:HasSnipe() and "buy" or nil
    end
    return nil
end

local function MakeButton(name, onClick)
    local button = CreateFrame("Button", name, rawget(_G, "UIParent"))
    button:SetSize(1, 1)
    button:SetAlpha(0)
    button:EnableMouse(false)
    if button.RegisterForClicks then button:RegisterForClicks("AnyUp", "AnyDown") end
    -- A binding clicks on the press and the release: act on the press only.
    button:SetScript("OnClick", function(_, _, down)
        if down == false then return end
        local ok, err = pcall(onClick)
        if not ok then ns.Print(tostring(err)) end
    end)
    return button
end

function Wheel:Build()
    if self.owner then return end
    self.owner = CreateFrame("Frame", nil, rawget(_G, "UIParent"))
    self.upButton = MakeButton(self.UP, function() Wheel:Turn(true) end)
    self.downButton = MakeButton(self.DOWN, function() Wheel:Turn(false) end)
end

--- One turn: the tab's job, one action a gap apart (a flick does one).
function Wheel:Turn(up)
    local job = self:Job()
    if not OURS[job] then return false end
    if job == "buy" and not up then return false end
    local ts = TS()
    local now = Now()
    if self.lastAt and now - self.lastAt < ts:WheelGap() then return false end
    self.lastAt = now
    if job == "cancel" then
        ts:CancelNext()
        if ns.AuctionOwnTabs and ns.AuctionOwnTabs.DrawSoon then ns.AuctionOwnTabs:DrawSoon("auctions") end
    else
        ts:SnipeBuyTop()
        if ns.AuctionSnipe and ns.AuctionSnipe.Draw then ns.Try(ns.AuctionSnipe.Draw, ns.AuctionSnipe) end
    end
    return true
end

--- A turn of Tradeskills' own wheel on our Sell tab, asked before its List
--- Next. True when the turn is ours: it posts the item in our form, like
--- Post, or does nothing while our last listing is on its way or the notch
--- is part of the same flick. False leaves the turn to Tradeskills.
function Wheel:PostTurn()
    if self:Job() ~= "list" then return false end
    local selling = ns.AuctionSelling
    if not selling then return false end
    local now = Now()
    if self.postedAt and now - self.postedAt < TS():WheelGap() then return true end
    if selling:Waiting() then return true end
    if not selling:CanPost() then return false end
    -- A price Post asks about (far under its usual price, or under what a
    -- vendor pays) waits for a click on Confirm: the turn lists nothing,
    -- and the form says why.
    if selling.Asks and selling:Asks() then return true end
    self.postedAt = now
    selling:Post()
    return true
end

--- Would the game send both wheel turns to our buttons?
function Wheel:Holds()
    local action = rawget(_G, "GetBindingAction")
    if type(action) ~= "function" then return true end
    for key, mine in pairs(self.ACTIONS) do
        local ok, now = pcall(action, key, true)
        if ok and now ~= mine then return false end
    end
    return true
end

--- Our lists let every turn through while the wheel has a job.
local function PassLists(on)
    local Glass = ns.Glass
    if Glass and Glass.PassWheels then Glass.PassWheels(on) end
end

--- The drawer stands on Sell under our open Sell tab, else on its Buy view,
--- which gives Tradeskills' wheel no job. Folded, ours shows no tab, so the
--- drawer goes to Buy too and a turn of the wheel lists nothing. The view
--- it had is kept for the close.
function Wheel:PlaceDrawer()
    local ts = TS()
    local ah = ns.AuctionHouse
    if not (ts and ts:Present() and ah and ah.covering) then return end
    local want = WindowOpen() and Window().current == "sell" and "sell" or "buy"
    local now = ts:DrawerView()
    if not now or now == want then return end
    if self.viewBefore == nil then self.viewBefore = now end
    ts:SetDrawerView(want)
    -- Letting the wheel go, Tradeskills turns its lists' wheel back on, and
    -- a view shown the first time brings new lists. Faded under ours they
    -- would take the turn: cover them again.
    local drawer = ns.Try(ts.Drawer, ts)
    local Veil = ns.Veil
    if drawer and Veil and Veil:Covers(drawer) then Veil:Cover(drawer) end
end

-- A switch turned in Tradeskills' Settings while ours is open.
local function ConfigChanged()
    if WindowOpen() then Wheel:Soon() end
end

--- Takes the wheel or gives it back, to match our tab and the switches.
local function PostTurn() return Wheel:PostTurn() end

function Wheel:Update()
    local ts = TS()
    if ts and ts.WatchConfig then ns.Try(ts.WatchConfig, ts, ConfigChanged) end
    if ts and ts.WheelFirst then ns.Try(ts.WheelFirst, ts, PostTurn) end
    self:PlaceDrawer()
    local job = self:Job()
    PassLists(job ~= nil)
    local want = OURS[job] == true
    if want == (self.bound == true) and (not want or self:Holds()) then return end
    if InFight() then
        self.waiting = true
        return
    end
    self.waiting = false
    self:Build()
    local clear = rawget(_G, "ClearOverrideBindings")
    if self.bound and type(clear) == "function" then pcall(clear, self.owner) end
    self.bound = false
    if want then
        local bind = rawget(_G, "SetOverrideBindingClick")
        if type(bind) ~= "function" then return end
        pcall(bind, self.owner, true, "MOUSEWHEELUP", self.UP, "LeftButton")
        pcall(bind, self.owner, true, "MOUSEWHEELDOWN", self.DOWN, "LeftButton")
        self.bound = true
    end
end

function Wheel:Soon()
    ns.Coalesce("auctionWheel.update", 0, function() Wheel:Update() end)
end

--- Our auction house is put away: the wheel is the player's again, our lists
--- scroll, and the drawer goes back to the view it had.
function Wheel:Release()
    PassLists(false)
    local ts = TS()
    if self.viewBefore and ts then ns.Try(ts.SetDrawerView, ts, self.viewBefore) end
    self.viewBefore = nil
    if not self.bound then return end
    if InFight() then
        self.waiting = true
        return
    end
    local clear = rawget(_G, "ClearOverrideBindings")
    if type(clear) == "function" then pcall(clear, self.owner) end
    self.bound = false
end

function Wheel:OnLoad()
    ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
        if Wheel.waiting then Wheel:Update() end
    end)
    ns.RegisterEvent("UPDATE_BINDINGS", function()
        if WindowOpen() then Wheel:Soon() end
    end)
    local ts = TS()
    if ts and ts.WatchConfig then ns.Try(ts.WatchConfig, ts, ConfigChanged) end
end
