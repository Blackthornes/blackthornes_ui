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
--   AuctionOwn:CancelCost(auctionID)
--   AuctionOwn:Cancel(auctionID) -- first call arms; second (same auction) cancels
--   AuctionOwn:Bid(row, kind, amount)  -- kind "bid" or "buyout"; first call arms
--   AuctionOwn:Disarm()
--   AuctionOwn.armed             -- nil or { kind, auctionID, amount }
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

--- Asks for the player's auctions or bids through the gate.
function Own:Query(kind)
    self.state[kind] = "waiting"
    self.stale[kind] = false
    Tell(kind)
    ns.Gate():Request({
        name = kind == "bids" and "our bids" or "our auctions",
        key = "bui.own." .. kind,
        priority = Priority(),
        send = function()
            local api = Api()
            if kind == "bids" then
                api.QueryBids(Sorts(), {})
            else
                api.QueryOwnedAuctions(Sorts())
            end
            return true
        end,
        onGiveUp = function()
            if Own.state[kind] == "waiting" then
                Own.state[kind] = "done"
                Tell(kind)
            end
        end,
    })
end

local function Named(row, info)
    local keyInfo = type(info.itemKey) == "table" and Call("GetItemKeyInfo", info.itemKey)
    if type(keyInfo) == "table" and keyInfo.itemName then
        row.name, row.quality, row.icon = keyInfo.itemName, keyInfo.quality, keyInfo.iconFileID
    end
    if not row.name and info.itemLink then
        local name, _, quality, _, _, _, _, _, _, icon = ns.CallGlobal("GetItemInfo", info.itemLink)
        row.name = name or (type(info.itemLink) == "string" and info.itemLink:match("%[(.-)%]")) or nil
        row.quality, row.icon = row.quality or quality, row.icon or icon
    end
    if not row.name then
        row.waiting = true
        if type(info.itemKey) == "table" and info.itemKey.itemID then Own.waitingNames = Own.waitingNames or {}; Own.waitingNames[info.itemKey.itemID] = true end
    end
    return row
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
                timeLeft = info.timeLeft,
                bid = tonumber(info.bidAmount),
                buyout = tonumber(info.buyoutAmount),
                sold = info.status == sold,
            }, info)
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
                timeLeft = info.timeLeft,
                bid = tonumber(info.bidAmount),
                minBid = tonumber(info.minBid),
                buyout = tonumber(info.buyoutAmount),
                outbid = type(me) == "string" and info.bidder ~= nil and info.bidder ~= me,
            }, info)
        end
    end
    return rows
end

function Own:Rows(kind) return self.rows[kind] or {} end
function Own:State(kind) return self.state[kind] end

function Own:OnRows(kind)
    self.rows[kind] = kind == "bids" and ReadBids() or ReadAuctions()
    self.state[kind] = "done"
    if self.armed then
        local still = false
        for _, row in ipairs(self.rows[kind]) do
            if row.auctionID == self.armed.auctionID then still = true end
        end
        if not still then self.armed = nil end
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

--- First call arms Confirm; a second for the same auction cancels it.
function Own:Cancel(auctionID)
    if not auctionID then return false end
    local armed = self.armed
    if armed and armed.kind == "cancel" and armed.auctionID == auctionID then
        local api = Api()
        api.CancelAuction(auctionID)
        ns.GateCall("NoteSend")
        self.armed = nil
        Tell("armed")
        return true
    end
    self.armed = { kind = "cancel", auctionID = auctionID }
    Tell("armed")
    return true
end

--- kind "bid" (with amount) or "buyout". First call arms; the second places it.
function Own:Bid(row, kind, amount)
    if type(row) ~= "table" or not row.auctionID then return false end
    if kind == "buyout" then amount = row.buyout end
    amount = tonumber(amount)
    if not amount or amount <= 0 then return false end
    if kind == "bid" and row.buyout and amount >= row.buyout then kind, amount = "buyout", row.buyout end
    local armed = self.armed
    if armed and armed.kind == kind and armed.auctionID == row.auctionID and armed.amount == amount then
        local api = Api()
        api.PlaceBid(row.auctionID, amount)
        ns.GateCall("NoteSend")
        self.armed = nil
        Tell("armed")
        return true
    end
    self.armed = { kind = kind, auctionID = row.auctionID, amount = amount }
    Tell("armed")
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
    ns.Try(function() ns.Gate():Cancel("bui.own.auctions", true) end)
    ns.Try(function() ns.Gate():Cancel("bui.own.bids", true) end)
end

function Own:OnLoad()
    ns.RegisterEvent("OWNED_AUCTIONS_UPDATED", function() Own:OnRows("auctions") end)
    ns.RegisterEvent("BIDS_UPDATED", function() Own:OnRows("bids") end)
    ns.RegisterEvent("AUCTION_CANCELED", function() Own:Stale("auctions") end)
    ns.RegisterEvent("AUCTION_HOUSE_AUCTION_CREATED", function() Own:Stale("auctions") end)
    ns.RegisterEvent("BID_ADDED", function() Own:Stale("bids") end)
    ns.RegisterEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", function() Own:Stale("bids") end)
    ns.RegisterEvent("AUCTION_HOUSE_SHOW_ERROR", function() Own:Disarm() end)
    ns.RegisterEvent("ITEM_KEY_ITEM_INFO_RECEIVED", function(_, itemID) Own:OnNames(itemID) end)
    ns.RegisterEvent("AUCTION_HOUSE_CLOSED", function() Own:Reset() end)
end
