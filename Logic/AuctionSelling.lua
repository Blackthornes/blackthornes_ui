--------------------------------------------------------------------------------
-- Logic/AuctionSelling.lua: the Sell tab's item, its listings now, and
-- putting it up.
--
-- Picking an item asks for its listings through the gate. Price Each starts
-- at the lowest listing that is not the player's own, else Tradeskills'
-- value, else blank, and stays as the player typed it once they type.
-- With Tradeskills, its Ready to Sell checks guard the price against bait
-- (the owner picked it, 2026-12-21): a lone listing far under the rest is
-- not the price to beat, and Post asks first (it reads Confirm, and the
-- second click lists) when the price is far under the usual one or under
-- what a vendor pays. A price the player set stands the first of those
-- aside, as one typed in Tradeskills does. The wheel never confirms.
-- Quantity starts at all of a commodity and one of an item. A price level
-- only partly the player's counts as a rival's. A listings search that gets
-- no answer is asked once more. After a listing goes up the form keeps its
-- price and amount (no more than what is left), and it follows the bags.
-- With the Sell tab out of sight nothing is searched; its listings are
-- asked when it shows again.
--
-- Post goes straight from the player's click. PostCommodity and PostItem
-- answer whether the game wants a confirm; when it does, the matching
-- ConfirmPost call with the same values goes in the same click (the player
-- already said yes with it). Their answer is not a success flag: the game's
-- AUCTION_HOUSE_AUCTION_CREATED says it went up. Gear takes copper on
-- Forever and is listed to the copper. A stack the game's own Sell slot
-- holds (a right-click in the bags) is locked there, and lists all the same.
--
--   AuctionSelling:Pick(row)        -- a row from SellBags
--   AuctionSelling:Listings()       -- { price, count, mine }
--   AuctionSelling:SetPrice(copper, byPlayer)   :SetBid(copper)
--   AuctionSelling:SetQuantity(n)   :Max()      :SetDuration(value)
--   AuctionSelling:Durations()      -- { { value, label } } from the game's words
--   AuctionSelling:Deposit()        :Total()    :CanPost()   :Post()
--   AuctionSelling:Guard()          -- kind, value (TS:PostGuard), or nil
--   AuctionSelling:Asks()           :Armed()    -- Post asks first; Confirm is up
--   AuctionSelling:Waiting()        -- a listing sent, not gone up yet
--   AuctionSelling.OnChange = function(what) end   -- "item", "listings", "form", "posted"
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local Selling = ns.NewModule("AuctionSelling")

local KEY = "bui.sellSearch"

-- Forever's auction house, as its own Sell tab offers: 2, 8 and 24 hours.
local HOURS = { 2, 8, 24 }
local WORDS = { "AUCTION_DURATION_ONE", "AUCTION_DURATION_TWO", "AUCTION_DURATION_THREE" }

Selling.listings = {}
Selling.token = 0
-- How long a listing sent counts as on its way, at most, when the game
-- never says it went up.
Selling.WAIT = 3

-- Seconds to wait for the listings before the search is taken as lost
-- and asked once more (the game says nothing when one is lost).
Selling.ANSWER_WAIT = 6

-- How long a listing sent from the form may take to go up and still be
-- counted as ours. One that goes up later is someone else's: the game
-- refused ours, or lost it without a word.
Selling.POSTED_WAIT = 10

local function Api() return rawget(_G, "C_AuctionHouse") end
local Call, Priority, Now = ns.AHCall, ns.AHPriority, ns.Now

local function Tell(what)
    if Selling.OnChange then
        local ok, err = pcall(Selling.OnChange, what)
        if not ok then ns.Debug("selling redraw:", tostring(err)) end
    end
end

local function TS() return ns.Read and ns.Read.Tradeskills end
local function Bags() return ns.SellBags end

-- Is the Sell tab in view in our window?
local function InView()
    local window = ns.AuctionWindow
    return window ~= nil and window:Showing("sell") == true
end

--------------------------------------------------------------------------------
-- Durations
--------------------------------------------------------------------------------

--- The three lengths, named in the game's own words when they name these
--- hours, else by the hour mark.
function Selling:Durations()
    local out = {}
    for i, hours in ipairs(HOURS) do
        local words = rawget(_G, WORDS[i])
        if type(words) ~= "string" or not words:find("%f[%d]" .. hours .. "%f[%D]") then
            words = L.Format("%dh", hours)
        end
        out[i] = { value = i, label = words, hours = hours }
    end
    return out
end

function Selling:Duration()
    -- With Tradeskills loaded, its own length, so List, List Next and Post
    -- all list for as long.
    local ts = TS()
    local theirs = ts and ts.Duration and ts:Duration()
    if theirs then return theirs end
    local db = ns.DB()
    local value = tonumber(db.sellDuration) or 2
    if value < 1 or value > 3 then value = 2 end
    return value
end

function Selling:SetDuration(value)
    value = tonumber(value)
    if not value or value < 1 or value > 3 then return end
    ns.DB().sellDuration = value
    local ts = TS()
    if ts and ts.Duration and ts:Duration() then ts:SetDuration(value) end
    Tell("form")
end

--------------------------------------------------------------------------------
-- The item
--------------------------------------------------------------------------------

--- How many of the item can go up now.
function Selling:Available()
    local item = self.item
    if not item then return 0 end
    local loc = Bags():Find(item.key) or item.location
    local n = loc and tonumber(Call("GetAvailablePostCount", loc))
    return n or item.count or 0
end

function Selling:Pick(row)
    self.behind = nil
    self.token = self.token + 1
    self.item = row
    self.listings = {}
    self.state = nil
    self.priceTouched = false
    self.priceOwn = false
    self.armed = nil
    self.bid = nil
    self.price = nil
    if not row then
        Tell("item")
        return
    end
    self.quantity = row.commodity and self:Available() or 1
    local ts = TS()
    self.price = ts and ts:Present() and ts:Price(row.itemID, row.itemKey) or nil
    self.state = "waiting"
    Tell("item")
    self:AskListings()
end

--- Asks for the item's listings through the gate. With no answer after
--- ANSWER_WAIT, or a request the game dropped, it is asked once more; a
--- second loss settles on no listings, so the form is never stuck.
function Selling:AskListings(again)
    local item = self.item
    if not item then return end
    if not again then
        self.token = self.token + 1
        self.retried = false
    end
    local token = self.token
    self.state = "waiting"
    self.sentToken = nil
    local key = item.itemKey
    ns.Gate():Request({
        name = "listings of the item to sell",
        key = KEY,
        priority = Priority("urgent"),
        send = function()
            if token ~= Selling.token then return true end
            local api = Api()
            api.SendSearchQuery(key, ns.AuctionBuying.Sorts(), true)
            Selling.sentToken = token
            ns.After(Selling.ANSWER_WAIT, function()
                if token ~= Selling.token or Selling.state ~= "waiting" then return end
                if not Selling:AskAgain() then
                    Selling.state = "done"
                    Tell("listings")
                end
            end)
            return true
        end,
        onGiveUp = function()
            if token == Selling.token and Selling.state == "waiting" then
                Selling.state = "done"
                Tell("listings")
            end
        end,
    })
end

--- The listings search went out and no answer came, or the game dropped a
--- request while it was out: asked once more, never twice.
--- Out of sight, it is asked when the Sell tab shows again.
function Selling:AskAgain()
    if not self.item or self.state ~= "waiting" or self.retried or self.sentToken ~= self.token then
        return false
    end
    if not InView() then
        self.behind = true
        return true
    end
    self.retried = true
    self:AskListings(true)
    return true
end

local function ReadItems(key)
    local rows = {}
    for i = 1, tonumber(Call("GetNumItemSearchResults", key)) or 0 do
        local info = Call("GetItemSearchResultInfo", key, i)
        if type(info) == "table" then
            local buyout = tonumber(info.buyoutAmount)
            if buyout and buyout <= 0 then buyout = nil end
            rows[#rows + 1] = {
                price = buyout or tonumber(info.bidAmount) or tonumber(info.minBid),
                -- No buyout: its bid shows, but is never the price to post at.
                bidOnly = buyout == nil or nil,
                count = tonumber(info.quantity) or 1,
                mine = info.containsOwnerItem == true,
            }
        end
    end
    return rows
end

-- The rows as Tradeskills reads a search: a price level shared with a
-- rival in two parts, the player's and the rival's; bid-only ones left out.
local function AsListings(rows)
    local out = {}
    for _, row in ipairs(rows) do
        if row.price and row.price > 0 and not row.bidOnly then
            local count = row.count or 1
            local own = row.mine and count or math.min(count, row.mineCount or 0)
            if own > 0 and own < count then
                out[#out + 1] = { unitPrice = row.price, quantity = own, isOwn = true }
                out[#out + 1] = { unitPrice = row.price, quantity = count - own, isOwn = false }
            else
                out[#out + 1] = { unitPrice = row.price, quantity = count, isOwn = row.mine == true }
            end
        end
    end
    return out
end

--- The lowest price to buy one at that is not the player's own. With
--- Tradeskills, a lone listing far under the rest is passed over, as its
--- Ready to Sell does (TS:LoneLow). It is always the cheapest, and a
--- rival's.
local function Lowest(rows, itemID)
    local ts = TS()
    local lone = ts and ts.LoneLow and ts:LoneLow(itemID, AsListings(rows)) or nil
    for _, row in ipairs(rows) do
        if not row.mine and not row.bidOnly and row.price and row.price > 0 then
            if row.price == lone then
                lone = nil
            else
                return row.price
            end
        end
    end
    return nil
end

function Selling:OnListings(rows)
    self.listings = rows
    self.state = "done"
    if not self.priceTouched then
        local lowest = Lowest(rows, self.item and self.item.itemID)
        if lowest then self.price = lowest end
    end
    Tell("listings")
end

function Selling:Listings() return self.listings end

--------------------------------------------------------------------------------
-- The form
--------------------------------------------------------------------------------

--- `own` (byPlayer when left out): the price is the player's own, typed
--- in. A listing clicked (taking the cheapest is how a bait works) and
--- Tradeskills' own price for a Ready to Sell row are not.
function Selling:SetPrice(copper, byPlayer, own)
    copper = tonumber(copper)
    if copper and copper <= 0 then copper = nil end
    self.price = copper
    if byPlayer then self.priceTouched = true end
    if own == nil then own = byPlayer end
    self.priceOwn = own == true
    self.armed = nil
    Tell("form")
end

function Selling:SetBid(copper)
    copper = tonumber(copper)
    if copper and copper <= 0 then copper = nil end
    self.bid = copper
    Tell("form")
end

function Selling:SetQuantity(n)
    n = math.max(0, math.floor(tonumber(n) or 0))
    self.quantity = n
    self.armed = nil
    Tell("form")
end

function Selling:Max()
    self:SetQuantity(self:Available())
end

function Selling:Deposit()
    local item = self.item
    if not item or (self.quantity or 0) <= 0 then return nil end
    local duration = self:Duration()
    if item.commodity then
        return tonumber(Call("CalculateCommodityDeposit", item.itemID, duration, self.quantity))
    end
    local loc = Bags():Find(item.key) or item.location
    return loc and tonumber(Call("CalculateItemDeposit", loc, duration, self.quantity)) or nil
end

function Selling:Total()
    if not self.price or (self.quantity or 0) <= 0 then return nil end
    return self.price * self.quantity
end

--- A starting bid is sent only for an item, and only under its price.
function Selling:BidToSend()
    if not self.item or self.item.commodity then return nil end
    if self.bid and self.price and self.bid < self.price then return self.bid end
    return nil
end

function Selling:CanPost()
    local item = self.item
    if not item or not self.price or self.price <= 0 then return false end
    local quantity = self.quantity or 0
    return quantity > 0 and quantity <= self:Available()
end

--- What Tradeskills' Ready to Sell checks say of the form's price, as
--- TS:PostGuard answers: kind and value, or nil. Nothing without it.
function Selling:Guard()
    local item, price = self.item, self.price
    if not (item and price) then return nil end
    local ts = TS()
    if not (ts and ts.PostGuard) then return nil end
    return ts:PostGuard(item.itemID, price, self.priceOwn == true, item.link)
end

--- Does Post ask first: a vendor pays more, or far under its usual price?
function Selling:Asks()
    local kind = self:Guard()
    return kind == "vendor" or kind == "far"
end

--- Did Post ask, for the item, price and amount the form holds now? Then
--- Post reads Confirm, and the next click lists it.
function Selling:Armed()
    local armed, item = self.armed, self.item
    return armed ~= nil and item ~= nil and armed.key == item.key
        and armed.price == self.price and armed.quantity == self.quantity
end

--- Post found nothing it could list: says why in chat. The form keeps its
--- item, price and amount for the next click, unless the bags no longer
--- hold the item. While the auction house is busy the game can say a stack
--- can't be sold, or that there are none, so its word is not enough.
function Selling:SayNoStack(item)
    if Bags():Held(item.key) < 1 then
        self:BagsChanged()
        return
    end
    local _, inUse = Bags():Find(item.key, true)
    if self:Waiting() then
        ns.Print(L["Still listing the last one. Try again in a moment."])
    elseif inUse then
        ns.Print(L.Format("%s is in use right now. Put it back in your bags and try again.", item.link or item.name or "?"))
    else
        ns.Print(L["the auction house is busy, try again in a moment"])
    end
end

--- Keeps a listing sent until it goes up, is refused or is lost. One sent
--- before the last is up waits behind it in `after`.
function Selling:KeepPosted(posted)
    local last = self.posted
    while last and last.after do last = last.after end
    if last then last.after = posted else self.posted = posted end
end

--- An auction went up: the listing of ours it was, or nil. The game does not
--- say which, so it is the first one whose item left the bags, else the first
--- one sent. The others keep waiting.
function Selling:TakePosted()
    local before, found = nil, self.posted
    local last, entry = nil, self.posted
    while entry do
        if Bags():Held(entry.key) < entry.had then
            before, found = last, entry
            break
        end
        last, entry = entry, entry.after
    end
    if not found then return nil end
    if before then before.after = found.after else self.posted = found.after end
    return found
end

--- Says in chat what went up and for how much. Only for our own Post:
--- Tradeskills' List says its own line.
local function SayListed(posted)
    local label, price = posted.label or "?", ns.Glass.CoinWords(posted.price)
    if posted.quantity > 1 then
        ns.Print(L.Format("Listed %dx %s at %s each.", posted.quantity, label, price))
    else
        ns.Print(L.Format("Listed %s for %s.", label, price))
    end
end

--- A listing sent that the game neither put up nor refused by POSTED_WAIT,
--- with the bags as full as before: the player is told.
function Selling:WatchPosted(posted)
    ns.After(self.POSTED_WAIT, function()
        if self.posted ~= posted then return end
        self.posted = posted.after
        if Bags():Held(posted.key) < posted.had then return end
        ns.Print(L["could not tell whether that listing went up. Check your Auctions tab"])
    end)
end

--- Puts the item up. From the player's click only. When Post asks, the
--- first click only arms Confirm; the click on Confirm lists it, unless it
--- comes right after another click (ns.CONFIRM_WAIT). Confirm stays up until
--- the listing is sent.
function Selling:Post()
    if not self:CanPost() then
        -- Post was lit for bags that changed since.
        if self.item and self:Available() < 1 then self:SayNoStack(self.item) else Tell("form") end
        return false
    end
    local item = self.item
    if self:Armed() then
        local armed = self.armed
        if ns.ConfirmHeld(armed) then
            armed.at = Now()
            return false
        end
    elseif self:Asks() then
        self.armed = { key = item.key, price = self.price, quantity = self.quantity, at = Now() }
        Tell("form")
        return false
    end
    -- A stack the game's own Sell slot holds is locked, and still lists (a
    -- right-click in the bags puts it there). Not while a listing of ours
    -- is going up: its stack is locked too.
    local loc = Bags():Find(item.key, not self:Waiting())
    if not loc then
        self:SayNoStack(item)
        return false
    end
    local api, had = Api(), Bags():Held(item.key)
    local duration, quantity, price = self:Duration(), self.quantity, self.price
    local ok, needs
    if item.commodity then
        ok, needs = pcall(api.PostCommodity, loc, duration, quantity, price)
        if ok and needs == true then
            ok, needs = pcall(api.ConfirmPostCommodity, loc, duration, quantity, price)
        end
    else
        local bid = self:BidToSend()
        ok, needs = pcall(api.PostItem, loc, duration, quantity, bid, price)
        if ok and needs == true then
            ok, needs = pcall(api.ConfirmPostItem, loc, duration, quantity, bid, price)
        end
    end
    ns.GateCall("NoteListing")
    if not ok then
        ns.Print(L.Format("the game refused the listing: %s", (tostring(needs):gsub("^.-:%d+: ", ""))))
        return false
    end
    self.armed = nil
    local posted = { key = item.key, itemID = item.itemID, link = item.link, label = item.link or item.name,
        quantity = quantity, price = price, at = Now(), had = had }
    self:KeepPosted(posted)
    self.sentAt = Now()
    self:WatchPosted(posted)
    Tell("posted")
    return true
end

--- Is a listing sent and not gone up yet? The wheel waits for it, so a
--- flick never sends the same stack twice.
function Selling:Waiting()
    if not self.sentAt then return false end
    if Now() - self.sentAt >= self.WAIT then
        self.sentAt = nil
        return false
    end
    return true
end

-- The picked item as the bags hold it now, or nil when none are left.
local function StillInBags(item)
    for _, row in ipairs(Bags():Read()) do
        if row.key == item.key then return row end
    end
    return nil
end

--- The bags changed: the picked item is found again, the amount kept to
--- what is left, and dropped when none are.
function Selling:BagsChanged()
    local item = self.item
    if not item then return end
    local still = StillInBags(item)
    if not still and Bags():Held(item.key) < 1 then
        self:Pick(nil)
        return
    end
    -- Held, but not for sale or none to post: the auction house is busy,
    -- and the form waits for it (see SayNoStack).
    self.item = still or item
    local most = self:Available()
    if most > 0 and (self.quantity or 0) > most then
        self.quantity = most
        Tell("form")
    end
end

--- After a listing went up (ours, or one Tradeskills' List sent): the bags
--- and the listings again. The form keeps the player's amount, price and
--- bid, the amount kept to what is left.
function Selling:OnCreated()
    self.sentAt = nil
    local posted = self:TakePosted()
    -- Ours went up: chat says so, and Tradeskills' Potential Sale Total counts it, as it
    -- counts its own listings. A listing sent too long ago never went up.
    if posted and Now() - (posted.at or 0) < self.POSTED_WAIT then
        SayListed(posted)
        local ts = TS()
        if ts and ts.NoteListed then ts:NoteListed(posted.itemID, posted.quantity, posted.price, posted.link) end
    end
    local item = self.item
    if not item then return end
    local still = StillInBags(item)
    if not still and Bags():Held(item.key) < 1 then
        self:Pick(nil)
        Tell("bags")
        return
    end
    self.item = still or item
    local most = self:Available()
    if most > 0 and (self.quantity or 0) > most then self.quantity = most end
    -- Out of sight (another tab, folded, or the game's window in use),
    -- nothing is searched: the listings are asked when Sell shows again.
    if InView() then self:AskListings() else self.behind = true end
    Tell("form")
    Tell("bags")
end

--- The Sell tab came into view: listings that went stale meanwhile are
--- asked again.
function Selling:CatchUp()
    if not self.behind then return end
    self.behind = nil
    if self.item then self:AskListings() end
end

--- The game refused something: a listing of ours on its way is not
--- counted when the next one goes up. The game does not say which it
--- refused, so all still waiting are let go: no line beats a wrong one. The
--- wheel still waits it out.
function Selling:OnRefused()
    self.posted = nil
end

function Selling:Reset()
    self.sentAt = nil
    self.armed = nil
    self.posted = nil
    self.behind = nil
    self.token = self.token + 1
    self.item = nil
    self.listings = {}
    self.state = nil
    ns.Try(function() ns.Gate():Cancel(KEY, true) end)
end

function Selling:OnLoad()
    ns.RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED", function(_, itemID)
        local item = Selling.item
        if item and item.commodity and item.itemID == itemID then Selling:OnListings(ns.AuctionBuying.ReadCommodities(itemID)) end
    end)
    ns.RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED", function(_, key)
        local item = Selling.item
        if item and not item.commodity and ns.SellBags.Key(key) == item.key then
            Selling:OnListings(ReadItems(item.itemKey))
        end
    end)
    ns.RegisterEvent("AUCTION_HOUSE_AUCTION_CREATED", function() Selling:OnCreated() end)
    ns.RegisterEvent("AUCTION_HOUSE_SHOW_ERROR", function() Selling:OnRefused() end)
    ns.RegisterEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function() Selling:AskAgain() end)
    ns.RegisterEvent("BAG_UPDATE_DELAYED", function()
        if Selling.item then
            ns.Coalesce("auctionSelling.bags", 0.2, function() Selling:BagsChanged() end)
        end
    end)
    ns.OnAuctionHouseClosed(function() Selling:Reset() end)
    if ns.AuctionWindow then ns.AuctionWindow:OnShown("sell", function() Selling:CatchUp() end) end
end
