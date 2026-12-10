--------------------------------------------------------------------------------
-- Core/AHQueue.lua: one gate for every auction house request.
--
-- The auction house's throttled channel is shared by every addon and by the
-- game's own window. Going over it fails the player's own clicks ("You're
-- doing that too fast"), and browse and search results are one slot of
-- client state that whoever asked last owns. So every search, browse,
-- favorites search and owned auctions or bids query waits here, one at a
-- time, spaced apart, under a budget that leaves room for the player.
--
-- When Tradeskills is loaded its own gate (its Core/AHQueue.lua) is used
-- instead, so the two addons never send at once: ns.Gate() picks. This file
-- is a trimmed copy of that one, with the same Request call and priorities.
--
-- A buy, bid, post or cancel never waits here: it goes straight from the
-- player's click (the game wants the click for those), and the gate is told
-- with NoteSend or NoteListing so its own requests space out after it.
--
-- Nothing runs on a ticker: while something waits, one short timer at a
-- time looks again.
--------------------------------------------------------------------------------

local _, ns = ...

local AHQueue = ns.NewModule("AHQueue")

-- Seconds between two of our sends: headroom for the player.
local MIN_SPACING = 1.2
-- How soon the queue is looked at again while something waits.
local DRAIN_INTERVAL = 0.25
-- Our sends over a rolling window, so a long run cannot spend it all.
local BUDGET_WINDOW = 15
local BUDGET_MAX = 8
-- Background work stands down after the player lists or cancels.
local PLAYER_QUIET = 6
-- Nothing at all goes for this long after the game drops a message.
local DROPPED_BACKOFF = 10
-- A request nobody could send by now is stale.
local DEFAULT_EXPIRY = 20

AHQueue.MIN_SPACING = MIN_SPACING
AHQueue.PRIORITY = { urgent = 10, normal = 50, scan = 90 }
local URGENT_LIMIT = AHQueue.PRIORITY.urgent

AHQueue.queue = {}
AHQueue.sendTimes = {}
AHQueue.lastSend = -math.huge
AHQueue.lastListing = -math.huge
AHQueue.standDownUntil = 0
AHQueue.backoffUntil = 0
AHQueue.sent = 0
AHQueue.dropped = 0

local function Now() return ns.Now() end

--- Does the game say it is ready for another throttled message?
function AHQueue:ClientReady()
    local AH = rawget(_G, "C_AuctionHouse")
    local fn = type(AH) == "table" and AH.IsThrottledMessageSystemReady
    if type(fn) ~= "function" then return true end
    local ok, ready = pcall(fn)
    return (not ok) or ready == true
end

function AHQueue:RecentSendCount()
    local cutoff = Now() - BUDGET_WINDOW
    for i = #self.sendTimes, 1, -1 do
        if self.sendTimes[i] < cutoff then table.remove(self.sendTimes, i) end
    end
    return #self.sendTimes
end

--- Why a request of this priority can't go now, or nil when it can.
function AHQueue:WhyNotReady(priority)
    priority = priority or self.PRIORITY.normal
    local now = Now()
    if now < self.backoffUntil then return "the game dropped a request" end
    if priority > URGENT_LIMIT and now < self.standDownUntil then return "standing down for the player" end
    if now - self.lastSend < MIN_SPACING then return "spacing" end
    if priority > URGENT_LIMIT and now - self.lastListing < MIN_SPACING then return "spacing after a listing" end
    if not self:ClientReady() then return "the game is busy" end
    if self:RecentSendCount() >= BUDGET_MAX then return "leaving room for the player" end
    return nil
end

--- A click sent something outside the gate: space our own after it.
function AHQueue:NoteSend()
    self.lastSend = Now()
end

--- The player listed an auction from a click.
function AHQueue:NoteListing()
    self.lastListing = Now()
end

--- Background work waits a while; clicks still go.
function AHQueue:Yield(seconds)
    local untilAt = Now() + (seconds or PLAYER_QUIET)
    if untilAt > self.standDownUntil then self.standDownUntil = untilAt end
end

--- Nothing goes for a while: we are over the allowance.
function AHQueue:BackOff(seconds)
    local untilAt = Now() + (seconds or DROPPED_BACKOFF)
    if untilAt > self.backoffUntil then self.backoffUntil = untilAt end
end

local function Compare(a, b)
    if a.priority ~= b.priority then return a.priority < b.priority end
    return a.queuedAt < b.queuedAt
end

--- Queue one request. opts: send (returns false when the game refused it),
--- name, key (a second request with the same key replaces the first), priority,
--- expires (seconds), onGiveUp (runs when it is never sent).
function AHQueue:Request(opts)
    if type(opts) ~= "table" or type(opts.send) ~= "function" then return false end
    local now = Now()
    local request = {
        send = opts.send,
        name = opts.name or "auction request",
        key = opts.key,
        priority = opts.priority or self.PRIORITY.normal,
        onGiveUp = opts.onGiveUp,
        queuedAt = now,
        expiresAt = now + (opts.expires or DEFAULT_EXPIRY),
    }
    if request.key then
        for i = 1, #self.queue do
            local old = self.queue[i]
            if old.key == request.key then
                self.queue[i] = request
                request.priority = math.min(request.priority, old.priority or request.priority)
                table.sort(self.queue, Compare)
                if old.onGiveUp then pcall(old.onGiveUp) end
                self:StartDraining()
                return true
            end
        end
    end
    self.queue[#self.queue + 1] = request
    table.sort(self.queue, Compare)
    self:StartDraining()
    return true
end

--- Drops a queued request unsent. Its onGiveUp runs unless `silent`.
function AHQueue:Cancel(key, silent)
    if not key then return false end
    for i = #self.queue, 1, -1 do
        local request = self.queue[i]
        if request.key == key then
            table.remove(self.queue, i)
            if not silent and request.onGiveUp then pcall(request.onGiveUp) end
            return true
        end
    end
    return false
end

--- Drops everything queued, telling each waiter.
function AHQueue:Flush()
    local queued = self.queue
    self.queue = {}
    for i = 1, #queued do
        if queued[i].onGiveUp then pcall(queued[i].onGiveUp) end
    end
end

function AHQueue:GetPendingCount()
    return #self.queue
end

--- Looks at the queue now, and again shortly while anything waits.
function AHQueue:StartDraining()
    self:Drain()
    if #self.queue == 0 or self.waiting then return end
    local timer = rawget(_G, "C_Timer")
    if type(timer) ~= "table" or type(timer.After) ~= "function" then return end
    self.waiting = true
    timer.After(DRAIN_INTERVAL, function()
        AHQueue.waiting = false
        AHQueue:StartDraining()
    end)
end

--- Sends at most one request, if anything may go now.
function AHQueue:Drain()
    local now = Now()
    for i = #self.queue, 1, -1 do
        local request = self.queue[i]
        if now >= request.expiresAt then
            table.remove(self.queue, i)
            if request.onGiveUp then pcall(request.onGiveUp) end
        end
    end
    for i = 1, #self.queue do
        local request = self.queue[i]
        if not self:WhyNotReady(request.priority) then
            table.remove(self.queue, i)
            self:Dispatch(request)
            return
        end
    end
end

function AHQueue:Dispatch(request)
    local now = Now()
    self.lastSend = now
    self.sendTimes[#self.sendTimes + 1] = now
    self.sent = self.sent + 1
    local ok, result = pcall(request.send)
    if not ok then
        ns.Debug("auction request failed:", request.name, tostring(result))
        if request.onGiveUp then pcall(request.onGiveUp) end
    elseif result == false then
        if request.onGiveUp then pcall(request.onGiveUp) end
    end
end

function AHQueue:OnLoad()
    ns.RegisterEvent("AUCTION_HOUSE_AUCTION_CREATED", function() AHQueue:Yield(PLAYER_QUIET) end)
    ns.RegisterEvent("AUCTION_CANCELED", function() AHQueue:Yield(PLAYER_QUIET) end)
    ns.RegisterEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function()
        AHQueue.dropped = AHQueue.dropped + 1
        AHQueue:BackOff(DROPPED_BACKOFF)
    end)
    ns.RegisterEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function()
        if #AHQueue.queue > 0 then AHQueue:Drain() end
    end)
    ns.RegisterEvent("AUCTION_HOUSE_CLOSED", function() AHQueue:Flush() end)
end

--------------------------------------------------------------------------------
-- Which gate
--------------------------------------------------------------------------------

--- Tradeskills' gate when Tradeskills is loaded, else ours.
function ns.Gate()
    local ts = ns.Read and ns.Read.Tradeskills
    local theirs = ts and ts.Gate and ns.Try(ts.Gate, ts)
    if type(theirs) == "table" and type(theirs.Request) == "function" then return theirs end
    return AHQueue
end

--- Calls a method on the gate in use, quietly. NoteListing falls back to
--- NoteSend on a gate without it.
function ns.GateCall(method, ...)
    local gate = ns.Gate()
    local fn = gate[method]
    if type(fn) ~= "function" and method == "NoteListing" then fn = gate.NoteSend end
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, gate, ...)
    if ok then return value end
    return nil
end
