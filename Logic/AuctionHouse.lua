--------------------------------------------------------------------------------
-- Logic/AuctionHouse.lua: our auction house in place of the game's.
--
-- When the auction house opens, our window opens and the game's window
-- (AuctionHouseFrame) is faded with its mouse off through Veil, never hidden,
-- so the game keeps the auction house open. The Tradeskills drawer is faded
-- the same way while ours is open: the one sister panel we may fade. The
-- window Tradeskills opens by itself for the auction house (its own, or the
-- one window) is closed by Tradeskills' own close for that, as ours stands
-- in for it; one the player opened stays (the owner, 2026-12-10). Its
-- Auction House tab, which holds the drawer, is off its row while ours is
-- open (the owner, 2026-12-10).
-- Closing ours closes the auction house.
--
-- "Use the Game's Auction House:" (db.useGameAH) turns ours off: the game's
-- window and the drawer come back as they were. So does any error inside
-- our window, for the rest of that visit, so the player is never stuck.
-- The two windows swap from inside too (the owner, 2026-12-14): Blizzard AH
-- in ours and Blackthornes UI in the game's set the same key, so the
-- auction house opens the way it was left. After an error in ours, the
-- game's window shows no button until the next visit, so nothing loops.
--------------------------------------------------------------------------------

local _, ns = ...

local AH = ns.NewModule("AuctionHouse")
local Veil = ns.Veil

AH.open = false

local function Window() return ns.AuctionWindow end
local function TS() return ns.Read and ns.Read.Tradeskills end

--- Is ours the one in use (switch off, no error this visit)?
function AH:IsOurs()
    local db = ns.DB()
    return db.useGameAH ~= true and not self.failedThisVisit
end

--- Calls one of the game's auction house functions by name, quietly: its
--- first two values, or nil. Also used by the files that search, buy, sell
--- and list the player's own auctions.
function ns.AHCall(name, ...)
    local api = rawget(_G, "C_AuctionHouse")
    local fn = type(api) == "table" and api[name]
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
    return nil
end

--- What "urgent" or "normal" is on the gate in use.
function ns.AHPriority(kind)
    local gate = ns.Gate()
    local p = type(gate.PRIORITY) == "table" and gate.PRIORITY[kind]
    return p or ({ urgent = 10, normal = 50 })[kind]
end

function AH:GameFrame()
    local frame = rawget(_G, "AuctionHouseFrame")
    if type(frame) == "table" and type(frame.SetAlpha) == "function" then return frame end
    return nil
end

-- Covers the drawer again whenever Tradeskills shows it while ours is open,
-- and keeps it faded while Tradeskills fades it in: right after showing the
-- drawer, its Motion:Open steps the drawer's alpha from 0 up to 1 (at once to
-- 1 with window effects off), which undid our fade and left the drawer
-- showing behind ours.
local hookedDrawers = setmetatable({}, { __mode = "k" })
local function KeepFaded(drawer, alpha)
    if not (AH.covering and Veil:Covers(drawer)) then return end
    if (tonumber(alpha) or 0) <= 0 then return end
    pcall(drawer.SetAlpha, drawer, 0)
end
local function CoverDrawer()
    local ts = TS()
    local drawer = ts and ns.Try(ts.Drawer, ts)
    if not drawer then return end
    if not hookedDrawers[drawer] then
        hookedDrawers[drawer] = true
        if type(drawer.HookScript) == "function" then
            pcall(drawer.HookScript, drawer, "OnShow", function(self)
                if AH.covering then Veil:Cover(self) end
            end)
        end
        local hook = rawget(_G, "hooksecurefunc")
        if type(hook) == "function" and type(drawer.SetAlpha) == "function" then
            pcall(hook, drawer, "SetAlpha", KeepFaded)
        end
    end
    Veil:Cover(drawer)
end

-- Tradeskills' Auction House tab holds the drawer, so it would be empty
-- while ours is open: off its row then, back after (the owner, 2026-12-10).
local function KeepOffTab(on, putBack)
    local ts = TS()
    if ts and ts.KeepOffAuctionTab then ns.Try(ts.KeepOffAuctionTab, ts, on, putBack) end
end

-- The drawer rests drawn in full. We may first have faded it while its
-- fade-in stood at 0, so it comes back at 1, not at what we found.
local function UncoverDrawer()
    local ts = TS()
    local drawer = ts and ns.Try(ts.Drawer, ts)
    if not drawer then return end
    Veil:Uncover(drawer)
    if not Veil:Covers(drawer) and (tonumber(ns.Try(drawer.GetAlpha, drawer)) or 1) < 1 then
        pcall(drawer.SetAlpha, drawer, 1)
    end
end

local function AgainSoon() AH:CoverSoon() end

--- Fades the game's window and the drawer.
function AH:Cover()
    self.covering = true
    self.coveredAt = ns.Now()
    local ts = TS()
    if ts then ns.Try(ts.After, ts, "PostPanel", "Refresh", AgainSoon) end
    local game = self:GameFrame()
    if game then
        if not self.hookedPost and type(game.SetPostItem) == "function" then
            self.hookedPost = true
            -- A bag item the game sends to its own Sell tab comes to ours.
            pcall(hooksecurefunc, game, "SetPostItem", function(_, location)
                if AH.covering and ns.AuctionSell and ns.AuctionSell.PickFromGame then
                    AH:Guard(ns.AuctionSell.PickFromGame, ns.AuctionSell, location)
                end
            end)
        end
        Veil:Cover(game)
    end
    CoverDrawer()
    KeepOffTab(true)
end

-- The game's window makes new rows as answers come, and Tradeskills'
-- drawer makes new rows (and turns its boxes' mouse on again) as it is
-- drawn. Each would take clicks unseen under ours, so both are faded again
-- after each.
local AGAIN_EVENTS = {
    "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
    "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
    "COMMODITY_SEARCH_RESULTS_UPDATED",
    "ITEM_SEARCH_RESULTS_UPDATED",
    "OWNED_AUCTIONS_UPDATED",
    "BIDS_UPDATED",
    "BAG_UPDATE_DELAYED",
}

-- Each cover walks the game's window and the drawer, up to 1,200 frames. A
-- Search All brings an answer a frame or so, so in a burst they are walked
-- at most this often (seconds). One answer after a quiet spell is covered
-- on the next frame, as before.
local COVER_GAP = 0.25

--- Fades again soon what came since: new pieces take no mouse.
function AH:CoverSoon()
    if not self.covering then return end
    local wait = 0
    if self.coveredAt then wait = math.max(0, self.coveredAt + COVER_GAP - ns.Now()) end
    ns.Coalesce("auctionHouse.coverAgain", wait, function()
        if AH.open and AH.covering then AH:Guard(AH.Cover, AH) end
    end)
end

--- Puts the game's window and the drawer back as they were.
function AH:Uncover()
    self.covering = false
    if ns.AuctionWheel then ns.Try(ns.AuctionWheel.Release, ns.AuctionWheel) end
    local game = self:GameFrame()
    if game then Veil:Uncover(game) end
    UncoverDrawer()
    -- Still at the auction house (the switch, an error): the drawer shows
    -- in Tradeskills' Auction House tab again, so it opens again.
    KeepOffTab(false, self.open)
end

--- Shows ours or the game's, as the switch and this visit say.
function AH:Apply()
    if not self.open then
        self:Uncover()
        self:UpdateGameButton()
        return
    end
    if self:IsOurs() then
        self:Guard(function()
            AH:Cover()
            Window():Open()
        end)
        -- Not when ours just failed: the player still needs Tradeskills' window.
        if self:IsOurs() then TS():CloseItsAuctionWindow() end
    else
        if Window() then Window():HideQuietly() end
        self:Uncover()
    end
    self:UpdateGameButton()
end

--- The game's window (on) or ours, kept in db.useGameAH as the Settings
--- switch keeps it. `fromSwitch` when the switch made the change; from a
--- button, the switch is told.
function AH:UseGame(on, fromSwitch)
    ns.DB().useGameAH = on and true or false
    self:Apply()
    if not fromSwitch and ns.Settings and ns.Settings.Refresh then pcall(ns.Settings.Refresh, ns.Settings) end
end

--- Our Blackthornes UI button on the game's window: there while the game's
--- window is in use by choice, never after an error in ours this visit.
function AH:UpdateGameButton()
    local window = Window()
    local wanted = self.open and ns.DB().useGameAH == true and not self.failedThisVisit
    ns.Try(window.ShowGameButton, window, wanted and self:GameFrame() or nil)
end

--- Runs fn(...) and falls back to the game's window if it raises.
function AH:Guard(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then self:Fallback(err) end
    return ok
end

--- Something in ours went wrong: the game's window comes back at once and
--- stays for the rest of this visit. The error still reaches the game's
--- error handler.
function AH:Fallback(err)
    self.failedThisVisit = true
    -- "Open on the Last Tab:" must not open on the same error next time.
    ns.DB().lastTab = nil
    pcall(function() if Window() then Window():HideQuietly() end end)
    self:Uncover()
    self:UpdateGameButton()
    local handler = ns.CallGlobal("geterrorhandler")
    if type(handler) == "function" then pcall(handler, err) end
end

--- Our window was closed by the player: close the auction house.
function AH:Close()
    if not self.open then return end
    local api = rawget(_G, "C_AuctionHouse")
    if type(api) == "table" and type(api.CloseAuctionHouse) == "function" then
        pcall(api.CloseAuctionHouse)
    end
end

function AH:OnOpened()
    self.open = true
    self.failedThisVisit = false
    self:Apply()
    -- The game builds its window on the same event; look again once it has.
    -- Tradeskills may open its window on the same event, after ours.
    ns.Coalesce("auctionHouse.open", 0, function()
        if not AH.open then return end
        if AH:IsOurs() then
            AH:Guard(AH.Cover, AH)
            TS():CloseItsAuctionWindow()
        end
        AH:UpdateGameButton()
    end)
end

function AH:OnClosed()
    if not self.open then return end
    self.open = false
    if Window() then pcall(Window().HideQuietly, Window()) end
    self:Uncover()
    self.failedThisVisit = false
    self:UpdateGameButton()
    ns.AuctionHouseClosed()
end

function AH:OnLoad()
    ns.RegisterEvent("AUCTION_HOUSE_SHOW", function() AH:OnOpened() end)
    ns.RegisterEvent("AUCTION_HOUSE_CLOSED", function() AH:OnClosed() end)
    ns.RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, kind)
        local types = rawget(_G, "Enum") and Enum.PlayerInteractionType
        local auctioneer = type(types) == "table" and types.Auctioneer or 21
        if kind == auctioneer then AH:OnClosed() end
    end)
    for _, event in ipairs(AGAIN_EVENTS) do
        ns.RegisterEvent(event, function() AH:CoverSoon() end)
    end
end
