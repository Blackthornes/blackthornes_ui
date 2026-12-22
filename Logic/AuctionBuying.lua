--------------------------------------------------------------------------------
-- Logic/AuctionBuying.lua: the auctions of the one item picked on Buy, and
-- buying or bidding on them. Bids and Auctions show their item's auctions
-- through it too: each tab keeps its own item (Use), and only the tab in
-- view has one asked for.
--
-- The item's search waits behind the gate. Its answer comes as
-- COMMODITY_SEARCH_RESULTS_UPDATED(itemID) or ITEM_SEARCH_RESULTS_UPDATED
-- (itemKey); one for another item is not ours and is left alone.
--
-- Buying is two clicks, both straight from the player:
--   commodities  Buy Now -> StartCommoditiesPurchase; the game answers with
--                COMMODITY_PRICE_UPDATED and the button reads Confirm with
--                that total -> ConfirmCommoditiesPurchase. A price that
--                comes again (before or after the Confirm click) is the new
--                total, and Confirm waits for a click on it. A change of
--                quantity, another item, leaving, an error or a quote that
--                never answers calls CancelCommoditiesPurchase.
--   items        Bid or Buy Now arms Confirm on that button -> PlaceBid with
--                the bid or the buyout.
-- After a buy or bid of ours the auctions are asked again. One made
-- elsewhere (Tradeskills, the game's window) leaves them be, unless it took
-- an auction shown.
--
--   AuctionBuying:Use(tab)            -- "buy", "bids" or "auctions": its item comes back
--   AuctionBuying:Load(row, known)    -- row from AuctionSearch: itemKey, commodity
--                                     -- known: a listing of the item we have
--                                     -- already (a bid), shown at once and
--                                     -- kept when the answer leaves it out
--   AuctionBuying:Rows()              -- commodity: { price, count, mine, auctionID }
--                                     -- item: { auctionID, count, bid, minBid, buyout, timeLeft, mine, mineBid, link }
--   AuctionBuying:SetQuantity(n)      AuctionBuying:Total(n) -> copper, enough
--                                     -- a commodity starts at 1, or at what
--                                     -- Tradeskills' list still needs (TS:BuyAmount),
--                                     -- until the player sets a number
--   AuctionBuying:BuyNow()            -- first click: the quote; second: buy
--   AuctionBuying:Bid(auctionID, amount, kind)  -- kind "bid" or "buyout"; first click arms
--   AuctionBuying:Cancel()            -- drops a quote or an armed Confirm
--   AuctionBuying:Held()              -- Confirm is grey: too soon after a click
--   AuctionBuying.armed               -- nil, "quote", "confirm", "buying", "bid", "buyout"
--   AuctionBuying.OnChange = function(what) end   -- "rows", "armed"
--   AuctionBuying.watch[tab] = function(what) end -- in its place for that tab
--------------------------------------------------------------------------------

local _, ns = ...

local Buying = ns.NewModule("AuctionBuying")

local KEY = "bui.itemSearch"
local MORE_KEY = "bui.itemSearchMore"
-- A quote that has not answered by now is dropped.
local QUOTE_WAIT = 10
-- Seconds to wait for an answer before a request is taken as lost and
-- asked once more (the game says nothing when one is lost), and for the
-- game to answer a Confirm click.
Buying.ANSWER_WAIT = 6
Buying.BUY_WAIT = 10

local function After(seconds, fn)
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        pcall(timer.After, seconds, function() ns.Try(fn) end)
    end
end

Buying.rows = {}
Buying.quantity = 0
Buying.token = 0
-- The tab whose item this is now, and what the others had.
Buying.tab = "buy"
Buying.kept = {}
Buying.watch = {}
-- [auctionID] = { amount }: the player's bids sent this visit.
Buying.sentBids = {}

local function Api() return rawget(_G, "C_AuctionHouse") end
local function TS() return ns.Read and ns.Read.Tradeskills end

local function Now()
    local clock = rawget(_G, "GetTime")
    return type(clock) == "function" and clock() or 0
end

-- Is the tab whose item this is in view in our window?
local function InView()
    local window = ns.AuctionWindow
    return window ~= nil and window:Showing(Buying.tab) == true
end
Buying.InView = InView

local function Call(name, ...)
    local api = Api()
    local fn = type(api) == "table" and api[name]
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
    return nil
end

local function Tell(what)
    local fn = Buying.watch[Buying.tab] or Buying.OnChange
    if fn then
        local ok, err = pcall(fn, what)
        if not ok then ns.Debug("buying redraw:", tostring(err)) end
    end
end

local function Same(a, b)
    if ns.AuctionBuy and ns.AuctionBuy.SameKey then return ns.AuctionBuy.SameKey(a, b) end
    return type(a) == "table" and type(b) == "table" and a.itemID == b.itemID
end

local function Priority(kind)
    local gate = ns.Gate()
    local p = type(gate.PRIORITY) == "table" and gate.PRIORITY[kind]
    return p or ({ urgent = 10, normal = 50 })[kind]
end

local function Sorts()
    local enum = rawget(_G, "Enum")
    local order = type(enum) == "table" and type(enum.AuctionHouseSortOrder) == "table" and enum.AuctionHouseSortOrder
    return { { sortOrder = order and order.Price or 0, reverseSort = false } }
end

--------------------------------------------------------------------------------
-- The item's auctions
--------------------------------------------------------------------------------

-- Sends the search for the item's auctions through the gate. With no
-- answer after ANSWER_WAIT, or a request the game dropped, it is asked once
-- more (AskAgain); a second loss settles on what we have.
local function Ask(token, key)
    Buying.sentToken = nil
    ns.Gate():Request({
        name = "our item's auctions",
        key = KEY,
        priority = Priority("urgent"),
        send = function()
            if token ~= Buying.token then return true end
            local api = Api()
            api.SendSearchQuery(key, Sorts(), true)
            Buying.sentToken = token
            After(Buying.ANSWER_WAIT, function()
                if token ~= Buying.token or Buying.state ~= "waiting" then return end
                if not Buying:AskAgain() then
                    Buying.state = "done"
                    Tell("rows")
                end
            end)
            return true
        end,
        onGiveUp = function()
            if token == Buying.token and Buying.state == "waiting" then
                Buying.state = "done"
                Tell("rows")
            end
        end,
    })
end

-- The listing we had already, where its buyout puts it (one with no buyout
-- last), when the answer left it out: there may be more pages.
local function KeepKnown(rows, known)
    if not known then return end
    local at = #rows + 1
    for i, row in ipairs(rows) do
        if row.auctionID == known.auctionID then return end
        if at > #rows and known.buyout and (not row.buyout or row.buyout > known.buyout) then at = i end
    end
    table.insert(rows, at, known)
end

-- What each tab keeps while another one is in view.
local KEPT = { "item", "rows", "known", "quantity", "typed", "state", "picked", "sentBidAt", "sentBuyAt" }

-- Was a buy or bid sent at `at` a moment ago, so that its answer is ours?
local function JustSent(at)
    return at ~= nil and Now() - at < Buying.BUY_WAIT
end

--- `tab` came into view: its own item comes back as it was left. An answer
--- it was still waiting for is asked again; it went to the other tab.
function Buying:Use(tab)
    if self.tab == tab then return end
    self:Cancel()
    local kept = {}
    for _, key in ipairs(KEPT) do kept[key] = self[key] end
    -- A buy or bid just sent: what is up is not known until it is asked.
    local bought = JustSent(self.sentBuyAt)
    if kept.item and (bought or JustSent(self.sentBidAt)) then kept.state = "waiting" end
    if bought then kept.quantity, kept.typed = 0, false end
    self.kept[self.tab] = kept
    self.token = self.token + 1
    self.askingMore = false
    self:LetGo()
    self.tab = tab
    kept = self.kept[tab] or {}
    self.kept[tab] = nil
    for _, key in ipairs(KEPT) do self[key] = kept[key] end
    self.rows = self.rows or {}
    self.quantity = self.quantity or 0
    if self.item and self.state == "waiting" then self:Reload() end
end

--- The item `tab` has, in view or not.
function Buying:ItemOf(tab)
    if tab == self.tab then return self.item end
    return self.kept[tab] and self.kept[tab].item
end

--- Fresher word on the listing we had (the player's bids came in again).
function Buying:Know(known)
    self.known = known
    local at
    for i, row in ipairs(self.rows) do
        if row.auctionID == known.auctionID then at = i end
    end
    if at then self.rows[at] = known else KeepKnown(self.rows, known) end
    Tell("rows")
end

-- Our requests still behind the gate are not wanted any more.
function Buying:LetGo()
    ns.Try(function() ns.Gate():Cancel(KEY, true) end)
    ns.Try(function() ns.Gate():Cancel(MORE_KEY, true) end)
end

--- Asks for the auctions of the item on `row` (from AuctionSearch).
--- `picked`: the listing that stays picked when the same item is asked again.
function Buying:Load(row, known, picked)
    self:Cancel()
    -- The sale on its way is of the item before: it says nothing of this one.
    if not (row and self.item and Same(row.itemKey, self.item.itemKey)) then self.sentBuyAt = nil end
    self.token = self.token + 1
    local token = self.token
    self.item = row
    self.known = row and known or nil
    self.rows = { self.known }
    self.quantity = 0
    self.typed = false
    self.state = row and "waiting" or nil
    self.picked = self.known and known.auctionID or picked
    self.retried = false
    Tell("rows")
    if not row then return end
    Ask(token, row.itemKey)
end

--- The item's search went out and no answer came, or the game dropped a
--- request while it was out: asked once more, never twice.
function Buying:AskAgain()
    local item = self.item
    if not item or self.state ~= "waiting" or self.retried or self.sentToken ~= self.token then
        return false
    end
    self.retried = true
    Ask(self.token, item.itemKey)
    return true
end

--- Asks again for the item picked (after a buy).
function Buying:Reload()
    local item = self.item
    if not item then return end
    local picked = self.picked
    local quantity, typed = self.quantity, self.typed
    self:Load(item, self.known, picked)
    self.picked = picked
    self.quantity, self.typed = quantity, typed
end

function Buying:IsCommodity()
    return self.item ~= nil and self.item.commodity == true
end

local function ReadCommodities(itemID)
    local rows = {}
    local n = tonumber(Call("GetNumCommoditySearchResults", itemID)) or 0
    for i = 1, n do
        local info = Call("GetCommoditySearchResultInfo", itemID, i)
        if type(info) == "table" then
            local count = tonumber(info.quantity) or 0
            local own = tonumber(info.numOwnerItems)
            if own == nil then own = info.containsOwnerItem == true and count or 0 end
            local mine = math.min(count, own)
            -- A price level can hold some of the player's own and others':
            -- the others' can be bought. Mine only when all of it is.
            rows[#rows + 1] = {
                price = tonumber(info.unitPrice),
                count = count,
                buyable = count - mine,
                mine = count - mine <= 0,
                mineCount = mine,
                auctionID = info.auctionID,
            }
        end
    end
    return rows
end

local function PlayerGUID()
    local guid = ns.CallGlobal("UnitGUID", "player")
    return type(guid) == "string" and guid or nil
end

local function ReadItems(key)
    local rows = {}
    local n = tonumber(Call("GetNumItemSearchResults", key)) or 0
    local me = PlayerGUID()
    for i = 1, n do
        local info = Call("GetItemSearchResultInfo", key, i)
        if type(info) == "table" then
            rows[#rows + 1] = {
                auctionID = info.auctionID,
                count = tonumber(info.quantity) or 1,
                bid = tonumber(info.bidAmount),
                minBid = tonumber(info.minBid),
                -- No buyout may come as 0: then there is none.
                buyout = (tonumber(info.buyoutAmount) or 0) > 0 and tonumber(info.buyoutAmount) or nil,
                timeLeft = info.timeLeft,
                mine = info.containsOwnerItem == true,
                mineBid = me ~= nil and info.bidder == me,
                link = info.itemLink,
            }
        end
    end
    return rows
end

local function Buyable(row) return row.buyable or (row.mine and 0) or row.count or 0 end
Buying.BuyableOf = Buyable

function Buying:OnCommodities(itemID)
    local item = self.item
    if not (item and item.itemID == itemID) then return end
    -- A row picked before the game told us what kind it is: an answer for
    -- its commodity says so.
    if item.commodity == nil then item.commodity = true end
    if not item.commodity then return end
    self.rows = ReadCommodities(itemID)
    self.state = "done"
    if self.quantity == 0 then
        -- Start at 1, as the game's own window does, never at the whole
        -- first row: Buy Now and Confirm without a look buy one. Nothing
        -- to buy leaves the box empty.
        for _, row in ipairs(self.rows) do
            if not row.mine and Buyable(row) > 0 then
                self.quantity = 1
                break
            end
        end
    end
    -- After a search from a Tradeskills list: what the queue still needs,
    -- as Tradeskills fills the game's box. Never over a number typed.
    if not self.typed and not self.armed then
        local ts = TS()
        local want = ts and ts:BuyAmount(itemID)
        if want and want > 0 then self.quantity = want end
    end
    Tell("rows")
end

function Buying:OnItems(key)
    if not (self.item and not self.item.commodity and Same(self.item.itemKey, key)) then return end
    self.rows = ReadItems(self.item.itemKey)
    KeepKnown(self.rows, self.known)
    self.state = "done"
    if self.picked then
        local still = false
        for _, row in ipairs(self.rows) do
            if row.auctionID == self.picked then still = true end
        end
        if not still then self.picked = nil end
    end
    Tell("rows")
end

--- Has the game more of the item's auctions than it sent so far?
function Buying:HasMore()
    local item = self.item
    if not item then return false end
    if item.commodity then return Call("HasFullCommoditySearchResults", item.itemID) == false end
    return Call("HasFullItemSearchResults", item.itemKey) == false
end

--- The rest of the item's auctions, once, while the game says there are more.
function Buying:More()
    local item = self.item
    if not item or self.state ~= "done" or self.askingMore or not self:HasMore() then return false end
    self.askingMore = true
    local token = self.token
    ns.Gate():Request({
        name = "more of our item's auctions",
        key = MORE_KEY,
        priority = Priority("normal"),
        send = function()
            Buying.askingMore = false
            if token ~= Buying.token then return true end
            local api = Api()
            if item.commodity then
                api.RequestMoreCommoditySearchResults(item.itemID)
            else
                api.RequestMoreItemSearchResults(item.itemKey)
            end
            return true
        end,
        onGiveUp = function() Buying.askingMore = false end,
    })
    return true
end

function Buying:Rows() return self.rows end

--------------------------------------------------------------------------------
-- Commodities
--------------------------------------------------------------------------------

--- How many there are to buy (not the player's own).
function Buying:Buyable()
    local total = 0
    for _, row in ipairs(self.rows) do
        if not row.mine then total = total + Buyable(row) end
    end
    return total
end

--- What `quantity` costs, walking the cheapest first; and whether there
--- are that many to buy.
function Buying:Total(quantity)
    quantity = quantity or self.quantity
    local left, total = quantity, 0
    for _, row in ipairs(self.rows) do
        if left <= 0 then break end
        if not row.mine and row.price then
            local take = math.min(left, Buyable(row))
            total = total + take * row.price
            left = left - take
        end
    end
    return total, left <= 0
end

--- The quantity that buys every row up to and including `index`.
function Buying:QuantityTo(index)
    local quantity = 0
    for i = 1, math.min(index, #self.rows) do
        local row = self.rows[i]
        if not row.mine then quantity = quantity + Buyable(row) end
    end
    return quantity
end

--- Max: as many as `money` pays for, cheapest first, up to all there are
--- to buy (never the player's own).
function Buying:MostFor(money)
    local left, quantity = math.max(0, tonumber(money) or 0), 0
    for _, row in ipairs(self.rows) do
        if not row.mine and row.price and row.price > 0 then
            local take = math.min(Buyable(row), math.floor(left / row.price))
            quantity = quantity + take
            left = left - take * row.price
            if take < Buyable(row) then break end
        end
    end
    return quantity
end

--- The player's own number (typed, or a price row clicked).
function Buying:SetQuantity(n)
    n = math.max(0, math.floor(tonumber(n) or 0))
    self.typed = true
    if n == self.quantity then return end
    self.quantity = n
    if self.armed then self:Cancel() end
end

--- Has the player gold for `copper`? Yes when the game won't say how much
--- there is: nothing is blocked on a guess.
function Buying.CanPay(copper)
    if type(copper) ~= "number" then return true end
    local ok, enough = pcall(function() return tonumber(ns.CallGlobal("GetMoney")) >= copper end)
    return not ok or enough
end

--- What a bid or buyout of `amount` on a listing takes from the player's
--- gold: never more than its buyout, and only the rest while the highest bid
--- is theirs (`highest`), as the game holds that one already.
function Buying.Cost(row, amount, highest)
    if type(amount) ~= "number" then return nil end
    if (row.buyout or 0) > 0 then amount = math.min(amount, row.buyout) end
    return math.max(0, amount - (highest and row.bid or 0))
end

local function NoteSend() ns.GateCall("NoteSend") end

--- The click just made starts Confirm's wait (ns.HoldConfirm).
function Buying:Hold()
    self.hold = {}
    ns.HoldConfirm(self.hold, function() if Buying.armed then Tell("armed") end end)
    Tell("armed")
end

--- Too soon after a click for the next one to be a yes. While the game's
--- answer is on its way no click is one.
function Buying:Held()
    if self.armed == nil then return false end
    return self.armed == "quote" or self.armed == "buying" or ns.ConfirmHeld(self.hold)
end

--- First click: asks the game for the price; second, once it answered: buys.
function Buying:BuyNow()
    local item = self.item
    if not (item and item.commodity) then return false end
    if self.armed == "confirm" and self.quote then
        if self:Held() then
            self:Hold()
            return false
        end
        local api = Api()
        api.ConfirmCommoditiesPurchase(item.itemID, self.quote.quantity)
        NoteSend()
        self.armed = "buying"
        self.sentBuyAt = Now()
        -- The game may say nothing (a buy sent while the channel is busy is
        -- dropped): Buy Now comes back, and the prices are asked again.
        self.quoteToken = (self.quoteToken or 0) + 1
        local token = self.quoteToken
        After(self.BUY_WAIT, function()
            if Buying.quoteToken == token and Buying.armed == "buying" then
                Buying.armed, Buying.quote = nil, nil
                Tell("armed")
                Buying:Reload()
            end
        end)
        -- The game may answer with a new price: this click is no yes to it.
        self:Hold()
        return true
    end
    if self.armed then
        -- The game's answer is on its way: a click only starts the wait again.
        self:Hold()
        return false
    end
    if self.quantity <= 0 then return false end
    local api = Api()
    api.StartCommoditiesPurchase(item.itemID, self.quantity)
    NoteSend()
    self.armed = "quote"
    self.quote = { quantity = self.quantity }
    self.quoteToken = (self.quoteToken or 0) + 1
    local token = self.quoteToken
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        timer.After(QUOTE_WAIT, function()
            if Buying.quoteToken == token and Buying.armed == "quote" then Buying:Cancel() end
        end)
    end
    self:Hold()
    return true
end

--- The game's price for the buy under way. It can come again: while the
--- button reads Confirm (cheaper ones sold meanwhile), or as the answer to
--- the Confirm click in place of a sale. Each one is the total to show, and
--- Confirm waits for a click on that total.
function Buying:OnQuote(unit, total)
    local armed = self.armed
    if not self.quote or not (armed == "quote" or armed == "confirm" or armed == "buying") then return end
    local before = self.quote.total or self:Total()
    self.quote.unit = tonumber(unit)
    self.quote.total = tonumber(total)
    self.armed = "confirm"
    -- A new price in place of a sale: nothing was bought.
    self.sentBuyAt = nil
    -- Another total than the one on the screen: a click already on its way
    -- was for that one.
    if before and before ~= self.quote.total then self:Hold() end
    -- The game keeps a quote a short while; it is dropped when it runs out.
    local seconds = tonumber(Call("GetQuoteDurationRemaining")) or 30
    self.quoteToken = (self.quoteToken or 0) + 1
    local token = self.quoteToken
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        timer.After(math.max(1, seconds), function()
            if Buying.quoteToken == token and Buying.armed == "confirm" then Buying:Cancel() end
        end)
    end
    Tell("armed")
end

--------------------------------------------------------------------------------
-- Items
--------------------------------------------------------------------------------

function Buying:Pick(auctionID)
    if self.picked == auctionID then return end
    self.picked = auctionID
    if self.armed then self:Cancel() end
    Tell("rows")
end

function Buying:PickedRow()
    for _, row in ipairs(self.rows) do
        if row.auctionID == self.picked then return row end
    end
    return nil
end

--- First click arms Confirm on that button; the second places the bid.
--- kind is "bid" (amount from the bid boxes) or "buyout".
function Buying:Bid(kind, amount)
    local row = self:PickedRow()
    if not row or row.mine then return false end
    if kind == "buyout" then amount = row.buyout end
    amount = tonumber(amount)
    if not amount or amount <= 0 then return false end
    -- A bid of the buyout or more pays the buyout, from the same button.
    if kind == "bid" and row.buyout and amount >= row.buyout then amount = row.buyout end
    if self.armed == kind and self.armedAmount == amount and self.armedAuction == row.auctionID then
        if self:Held() then
            self:Hold()
            return false
        end
        local api = Api()
        api.PlaceBid(row.auctionID, amount)
        NoteSend()
        self.sentBidAt = Now()
        self.sentBids[row.auctionID] = kind == "bid" and { amount = amount } or nil
        self.armed = nil
        self.armedAmount, self.armedAuction = nil, nil
        Tell("armed")
        return true
    end
    self.armed = kind
    self.armedAmount, self.armedAuction = amount, row.auctionID
    self:Hold()
    return true
end

--------------------------------------------------------------------------------
-- Calling it off
--------------------------------------------------------------------------------

--- Drops a quote or an armed Confirm; nothing is spent.
function Buying:Cancel()
    local was = self.armed
    self.armed = nil
    self.armedAmount, self.armedAuction = nil, nil
    self.quoteToken = (self.quoteToken or 0) + 1
    if was == "quote" or was == "confirm" then
        self.quote = nil
        Call("CancelCommoditiesPurchase")
    end
    if was then Tell("armed") end
end

--- A commodity was bought. Only ours (Confirm clicked on Buy, also when Buy
--- was left since) starts the box over and asks the prices again; a buy made
--- elsewhere (Tradeskills' lists, Snipe, the game's window) leaves Buy as it
--- is.
function Buying:OnPurchased()
    local ours = self.armed == "buying" or JustSent(self.sentBuyAt)
    self.sentBuyAt = nil
    for _, kept in pairs(self.kept) do kept.sentBuyAt = nil end
    if ours then self:OnBought() end
end

--- A bid or buyout went through. The auctions are asked again for one sent
--- from here, or for one on an auction shown; others (Snipe, the game's
--- window) leave them as they are.
function Buying:OnBidDone(auctionID)
    local ours = JustSent(self.sentBidAt)
    self.sentBidAt = nil
    for _, kept in pairs(self.kept) do kept.sentBidAt = nil end
    auctionID = tonumber(auctionID)
    -- What we knew of it is old now, and a buyout took it.
    if self.known and self.known.auctionID == auctionID then self.known = nil end
    if not ours and auctionID and InView() then
        for _, row in ipairs(self.rows) do
            if row.auctionID == auctionID then
                ours = true
                break
            end
        end
    end
    if ours then self:Reload() end
end

function Buying:OnBought()
    self.armed = nil
    self.quote = nil
    self.quantity = 0
    self.typed = false
    Tell("armed")
    self:Reload()
end

function Buying:Reset()
    self:Cancel()
    self.token = self.token + 1
    self.kept = {}
    self.item, self.known = nil, nil
    self.rows = {}
    self.picked = nil
    self.quantity = 0
    self.state = nil
    self.sentBidAt, self.sentBuyAt = nil, nil
    self.sentBids = {}
    self:LetGo()
end

function Buying:OnLoad()
    ns.RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED", function(_, itemID) Buying:OnCommodities(itemID) end)
    ns.RegisterEvent("COMMODITY_SEARCH_RESULTS_ADDED", function(_, itemID) Buying:OnCommodities(itemID) end)
    ns.RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED", function(_, key) Buying:OnItems(key) end)
    ns.RegisterEvent("ITEM_SEARCH_RESULTS_ADDED", function(_, key) Buying:OnItems(key) end)
    ns.RegisterEvent("COMMODITY_PRICE_UPDATED", function(_, unit, total) Buying:OnQuote(unit, total) end)
    ns.RegisterEvent("COMMODITY_PURCHASE_SUCCEEDED", function() Buying:OnPurchased() end)
    ns.RegisterEvent("COMMODITY_PURCHASE_FAILED", function()
        Buying.armed, Buying.quote = nil, nil
        Buying.sentBuyAt = nil
        Tell("armed")
    end)
    -- The game has no price to give (they sold meanwhile).
    ns.RegisterEvent("COMMODITY_PRICE_UNAVAILABLE", function()
        if Buying.quote then Buying:Cancel() end
    end)
    ns.RegisterEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", function(_, auctionID) Buying:OnBidDone(auctionID) end)
    ns.RegisterEvent("BID_ADDED", function(_, auctionID) Buying:OnBidDone(auctionID) end)
    ns.RegisterEvent("AUCTION_HOUSE_SHOW_ERROR", function()
        Buying:Cancel()
        Buying.sentBidAt, Buying.sentBuyAt = nil, nil
    end)
    ns.OnAuctionHouseClosed(function() Buying:Reset() end)
    -- The game let a request go: it may have been ours.
    ns.RegisterEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function() Buying:AskAgain() end)
end
