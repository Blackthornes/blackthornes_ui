--------------------------------------------------------------------------------
-- Logic/AuctionOwn.lua: the player's own auctions and bids, for the
-- Auctions and Bids tabs.
--
-- Both are asked for through the gate when their tab shows, and again
-- (folded into one ask) after a listing, a cancel or a bid. Cancel and bid
-- go straight from the player's second click.
--
--   AuctionOwn:Query(kind)       -- kind "auctions" or "bids"
--   AuctionOwn:Rows(kind)        -- auctions: { auctionID, itemKey, link, name, quality, icon, count, timeLeft, bid, buyout, sold }
--                                -- bids:     { auctionID, itemKey, link, name, quality, icon, count, timeLeft, bid, minBid, buyout, outbid }
--   AuctionOwn:State(kind)       -- nil, "waiting" or "done"
--   AuctionOwn:Answered(kind)    -- done, and the game did send the list
--   AuctionOwn:CancelCost(auctionID)
--   AuctionOwn:Cancel(auctionID) -- first call arms; second (same auction) cancels
--   AuctionOwn:Bid(row, kind, amount)  -- kind "bid" or "buyout"; first call arms
--   AuctionOwn:Disarm()
--   AuctionOwn:Held()            -- Confirm is grey: too soon after a click
--   AuctionOwn.armed             -- nil or { kind, auctionID, amount, at }
--   AuctionOwn.OnChange = function(kind) end   -- "auctions", "bids", "armed"
--------------------------------------------------------------------------------

local _, ns = ...

local Own = ns.NewModule("AuctionOwn")

Own.rows = { auctions = {}, bids = {} }
Own.state = {}
Own.stale = { auctions = true, bids = true }

local function Api() return rawget(_G, "C_AuctionHouse") end

local function Call(name, ...)
    local api = Api()
    local fn = type(api) == "table" and api[name]
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
    return nil
end

local function Tell(what)
    if Own.OnChange then
        local ok, err = pcall(Own.OnChange, what)
        if not ok then ns.Debug("own redraw:", tostring(err)) end
    end
end

local function Priority()
    local gate = ns.Gate()
    local p = type(gate.PRIORITY) == "table" and gate.PRIORITY.urgent
    return p or 10
end

local function Sorts()
    local enum = rawget(_G, "Enum")
    local order = type(enum) == "table" and type(enum.AuctionHouseSortOrder) == "table" and enum.AuctionHouseSortOrder
    return {
        { sortOrder = order and order.TimeRemaining or 5, reverseSort = false },
        { sortOrder = order and order.Name or 1, reverseSort = false },
    }
end

local function After(seconds, fn)
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        pcall(timer.After, seconds, function() ns.Try(fn) end)
    end
end

--- Seconds to wait for an answer before the ask goes out once more.
Own.ANSWER_WAIT = 6
Own.token = { auctions = 0, bids = 0 }
Own.sent = {}
Own.retried = {}
Own.heard = {}

--- Asks for the player's auctions or bids through the gate. With no answer
--- after ANSWER_WAIT, or a request the game dropped, it is asked once more;
--- a second loss shows what the game still holds, so the tab never stays
--- on "Searching".
function Own:Query(kind, again)
    if not again then
        self.token[kind] = (self.token[kind] or 0) + 1
        self.retried[kind] = false
        self.heard[kind] = false
    end
    local token = self.token[kind]
    self.sent[kind] = nil
    self.state[kind] = "waiting"
    self.stale[kind] = false
    Tell(kind)
    ns.Gate():Request({
        name = kind == "bids" and "our bids" or "our auctions",
        key = "bui.own." .. kind,
        priority = Priority(),
        send = function()
            if token ~= Own.token[kind] then return true end
            local api = Api()
            if kind == "bids" then
                api.QueryBids(Sorts(), {})
            else
                api.QueryOwnedAuctions(Sorts())
            end
            Own.sent[kind] = token
            After(Own.ANSWER_WAIT, function()
                if token ~= Own.token[kind] or Own.state[kind] ~= "waiting" then return end
                if not Own:AskAgain(kind) then Own:OnRows(kind) end
            end)
            return true
        end,
        onGiveUp = function()
            if token == Own.token[kind] and Own.state[kind] == "waiting" then
                Own.state[kind] = "done"
                Tell(kind)
            end
        end,
    })
end

--- The ask for `kind` went out and no answer came, or the game dropped a
--- request while it was out: asked once more, never twice.
--- A tab out of sight is asked when it shows again.
function Own:AskAgain(kind)
    if self.state[kind] ~= "waiting" or self.retried[kind] or self.sent[kind] ~= self.token[kind] then
        return false
    end
    if self.IsShowing and not self.IsShowing(kind) then
        self.stale[kind] = true
        return true
    end
    self.retried[kind] = true
    self:Query(kind, true)
    return true
end

local function Named(row, info)
    local keyInfo = type(info.itemKey) == "table" and Call("GetItemKeyInfo", info.itemKey)
    if type(keyInfo) == "table" and keyInfo.itemName then
        row.name, row.quality, row.icon = keyInfo.itemName, keyInfo.quality, keyInfo.iconFileID
        row.commodity = keyInfo.isCommodity == true
    end
    if not row.name and info.itemLink then
        local name, _, quality, _, _, _, _, _, _, icon = ns.ItemInfo(info.itemLink)
        row.name = name or (type(info.itemLink) == "string" and info.itemLink:match("%[(.-)%]")) or nil
        row.quality, row.icon = row.quality or quality, row.icon or icon
    end
    if not row.name then
        row.waiting = true
        if type(info.itemKey) == "table" and info.itemKey.itemID then Own.waitingNames = Own.waitingNames or {}; Own.waitingNames[info.itemKey.itemID] = true end
    end
    -- Named from its link before the game loaded the item: the icon and
    -- color fill in once it has.
    local itemID = type(info.itemKey) == "table" and tonumber(info.itemKey.itemID) or nil
    if itemID and not row.icon then row.icon = ns.ItemIcon(itemID) end
    if itemID and row.name and not (row.icon and row.quality) then ns.WaitForItem("auctionOwn", itemID) end
    return row
end

-- The game's band for a time left in seconds: under 30 minutes Short, under
-- 2 hours Medium, under 12 hours Long, else Very Long.
local function Band(info)
    if info.timeLeft ~= nil then return info.timeLeft end
    local seconds = tonumber(info.timeLeftSeconds)
    if not seconds then return nil end
    if seconds < 1800 then return 0 elseif seconds < 7200 then return 1 elseif seconds < 43200 then return 2 end
    return 3
end

-- 0 copper means none.
local function Copper(value)
    value = tonumber(value)
    return value and value > 0 and value or nil
end

local function ReadAuctions()
    local rows = {}
    local sold = 1
    local enum = rawget(_G, "Enum")
    if type(enum) == "table" and type(enum.AuctionStatus) == "table" then sold = enum.AuctionStatus.Sold or 1 end
    for i = 1, tonumber(Call("GetNumOwnedAuctions")) or 0 do
        local info = Call("GetOwnedAuctionInfo", i)
        if type(info) == "table" then
            rows[#rows + 1] = Named({
                auctionID = info.auctionID,
                itemKey = info.itemKey,
                link = info.itemLink,
                count = tonumber(info.quantity) or 1,
                timeLeft = Band(info),
                bid = Copper(info.bidAmount),
                buyout = Copper(info.buyoutAmount),
                sold = info.status == sold,
            }, info)
            -- A commodity's buyout comes as the price of one (it is listed by
            -- unit price): the row's Buyout is the whole stack, as on the
            -- other characters' rows.
            local row = rows[#rows]
            if row.commodity and row.buyout then row.buyout = row.buyout * row.count end
        end
    end
    return rows
end

local function ReadBids()
    local rows = {}
    local me = ns.CallGlobal("UnitGUID", "player")
    for i = 1, tonumber(Call("GetNumBids")) or 0 do
        local info = Call("GetBidInfo", i)
        if type(info) == "table" then
            rows[#rows + 1] = Named({
                auctionID = info.auctionID,
                itemKey = info.itemKey,
                link = info.itemLink,
                count = tonumber(info.quantity) or 1,
                timeLeft = Band(info),
                bid = Copper(info.bidAmount),
                minBid = Copper(info.minBid),
                buyout = Copper(info.buyoutAmount),
                outbid = type(me) == "string" and info.bidder ~= nil and info.bidder ~= me,
            }, info)
        end
    end
    return rows
end

function Own:Rows(kind) return self.rows[kind] or {} end
function Own:State(kind) return self.state[kind] end
--- True once the game sent the list. "done" without it means no answer came,
--- so an empty list says nothing about what the player has.
function Own:Answered(kind) return self.state[kind] == "done" and self.heard[kind] == true end

-- The list an armed Confirm belongs to: a Cancel is on Auctions, a bid
-- or buyout on Bids.
local function ListOf(armed)
    return armed.kind == "cancel" and "auctions" or "bids"
end

function Own:OnRows(kind)
    self.rows[kind] = kind == "bids" and ReadBids() or ReadAuctions()
    self.state[kind] = "done"
    -- An armed Confirm goes only when its own list no longer holds its
    -- auction; the other list coming in leaves it be.
    local armed = self.armed
    if armed and ListOf(armed) == kind then
        local still = false
        for _, row in ipairs(self.rows[kind]) do
            if row.auctionID == armed.auctionID then still = true end
        end
        if not still then
            self.armed = nil
            Tell("armed")
        end
    end
    Tell(kind)
end

--- Asks again soon, once, if the tab shows; else when it next shows.
function Own:Stale(kind)
    self.stale[kind] = true
    ns.Coalesce("auctionOwn." .. kind, 0.5, function()
        if Own.stale[kind] and Own.IsShowing and Own.IsShowing(kind) then Own:Query(kind) end
    end)
end

--------------------------------------------------------------------------------
-- Cancel and bid
--------------------------------------------------------------------------------

function Own:CancelCost(auctionID)
    return tonumber(Call("GetCancelCost", auctionID))
end

--- The click just made starts Confirm's wait (ns.HoldConfirm).
function Own:Hold()
    ns.HoldConfirm(self.armed, function() if Own.armed then Tell("armed") end end)
    Tell("armed")
end

--- Confirm came up too soon after a click for this one to be a yes.
function Own:Held() return ns.ConfirmHeld(self.armed) end

--- First call arms Confirm; a second for the same auction cancels it.
function Own:Cancel(auctionID)
    if not auctionID then return false end
    local armed = self.armed
    if armed and armed.kind == "cancel" and armed.auctionID == auctionID then
        if self:Held() then
            self:Hold()
            return false
        end
        local api = Api()
        api.CancelAuction(auctionID)
        ns.GateCall("NoteSend")
        self.armed = nil
        Tell("armed")
        return true
    end
    self.armed = { kind = "cancel", auctionID = auctionID }
    self:Hold()
    return true
end

--- kind "bid" (with amount) or "buyout". First call arms; the second places it.
function Own:Bid(row, kind, amount)
    if type(row) ~= "table" or not row.auctionID then return false end
    if kind == "buyout" then amount = row.buyout end
    amount = tonumber(amount)
    if not amount or amount <= 0 then return false end
    -- A bid of the buyout or more pays the buyout, from the same button.
    if kind == "bid" and row.buyout and amount >= row.buyout then amount = row.buyout end
    local armed = self.armed
    if armed and armed.kind == kind and armed.auctionID == row.auctionID and armed.amount == amount then
        if self:Held() then
            self:Hold()
            return false
        end
        local api = Api()
        api.PlaceBid(row.auctionID, amount)
        ns.GateCall("NoteSend")
        self.armed = nil
        Tell("armed")
        return true
    end
    self.armed = { kind = kind, auctionID = row.auctionID, amount = amount }
    self:Hold()
    return true
end

function Own:Disarm()
    if not self.armed then return end
    self.armed = nil
    Tell("armed")
end

function Own:OnNames(itemID)
    if not (itemID and self.waitingNames and self.waitingNames[itemID]) then return end
    self.waitingNames[itemID] = nil
    ns.Coalesce("auctionOwn.names", 0.05, function()
        for _, kind in ipairs({ "auctions", "bids" }) do
            if Own.state[kind] == "done" then Own:OnRows(kind) end
        end
    end)
end

function Own:Reset()
    self.rows = { auctions = {}, bids = {} }
    self.state = {}
    self.stale = { auctions = true, bids = true }
    self.armed = nil
    self.waitingNames = nil
    for kind in pairs(self.token) do self.token[kind] = self.token[kind] + 1 end
    self.sent = {}
    self.retried = {}
    self.heard = {}
    ns.Try(function() ns.Gate():Cancel("bui.own.auctions", true) end)
    ns.Try(function() ns.Gate():Cancel("bui.own.bids", true) end)
end

function Own:OnLoad()
    local function Answer(kind)
        Own.heard[kind] = true
        Own:OnRows(kind)
    end
    ns.RegisterEvent("OWNED_AUCTIONS_UPDATED", function() Answer("auctions") end)
    ns.RegisterEvent("BIDS_UPDATED", function() Answer("bids") end)
    ns.RegisterEvent("AUCTION_CANCELED", function() Own:Stale("auctions") end)
    ns.RegisterEvent("AUCTION_HOUSE_AUCTION_CREATED", function() Own:Stale("auctions") end)
    ns.RegisterEvent("BID_ADDED", function() Own:Stale("bids") end)
    ns.RegisterEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", function() Own:Stale("bids") end)
    ns.RegisterEvent("AUCTION_HOUSE_SHOW_ERROR", function() Own:Disarm() end)
    ns.RegisterEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function()
        Own:AskAgain("auctions")
        Own:AskAgain("bids")
    end)
    ns.RegisterEvent("ITEM_KEY_ITEM_INFO_RECEIVED", function(_, itemID) Own:OnNames(itemID) end)
    ns.OnAuctionHouseClosed(function() Own:Reset() end)
    ns.OnItemLoaded("auctionOwn", function()
        for _, kind in ipairs({ "auctions", "bids" }) do
            if Own.state[kind] == "done" then Own:OnRows(kind) end
        end
    end)
end
