--------------------------------------------------------------------------------
-- Sold: how many of your auctions sold since you last looked.
--
-- The game tells a seller about a sale at once, in one of two ways (as
-- Tradeskills' Logic/SaleAlarm.lua found): a system chat line built from
-- ERR_AUCTION_SOLD_S, or an auction house notice carrying
-- Enum.AuctionHouseNotification.AuctionSold. A sale can come both ways a
-- moment apart; the same item from the other way within a few seconds is
-- that same sale, and from the same way is another sale.
--
-- Kept per character in db.soldSeen[GUID]. With no GUID nothing is written.
--------------------------------------------------------------------------------

local _, ns = ...

local Sold = ns.NewModule("Sold")

local PAIR_SECONDS = 3

local pattern -- the game's sold line as a Lua pattern; false when it has none
local unpaired = {}

local function Pattern()
    if pattern ~= nil then return pattern or nil end
    local format = rawget(_G, "ERR_AUCTION_SOLD_S")
    if type(format) ~= "string" or format == "" then
        pattern = false
        return nil
    end
    local escaped = format:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
    pattern = "^" .. escaped:gsub("%%%%s", "(.+)") .. "$"
    return pattern
end

-- A plain copy of the text: no colors, and each link as its bare name.
-- nil when the text can't be read (a secret line in a dungeon).
local function Plain(text)
    local ok, plain = pcall(function()
        local t = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        t = t:gsub("|H.-|h%[(.-)%]|h", "%1")
        return t .. ""
    end)
    if ok and type(plain) == "string" and plain ~= "" then return plain end
    return nil
end

--- The item named, when this chat line is the game saying one sold.
function Sold.MatchLine(text)
    local p = Pattern()
    if not p or type(text) ~= "string" then return nil end
    local plain = Plain(text)
    if not plain then return nil end
    local ok, item = pcall(string.match, plain, p)
    if ok and type(item) == "string" then return item end
    return nil
end

local function Now()
    local ok, now = pcall(GetTime)
    if ok and type(now) == "number" then return now end
    return 0
end

local memory = 0 -- the count when the GUID can't be read

function Sold:Count()
    local key = ns.PlayerKey()
    local db = ns.DB()
    if key and db and type(db.soldSeen) == "table" then
        return tonumber(db.soldSeen[key]) or 0
    end
    return memory
end

local function Set(count)
    local key = ns.PlayerKey()
    local db = ns.DB()
    if key and db then
        if type(db.soldSeen) ~= "table" then db.soldSeen = {} end
        db.soldSeen[key] = count
    else
        memory = count
    end
    if ns.Readouts then ns.Readouts:RefreshSoon("tradeskills.sold") end
end

--- Counts `n` more sales (one when left out).
function Sold:Add(n)
    Set(self:Count() + (n or 1))
end

--- Back to none: the player has looked.
function Sold:Clear()
    Set(0)
end

--- One report of a sale from `via` ("chat" or "notice"). A report of the
--- same item from the other way a moment later is the same sale.
function Sold:Heard(item, via)
    local now = Now()
    for i = #unpaired, 1, -1 do
        local earlier = unpaired[i]
        if now - earlier.at > PAIR_SECONDS then
            table.remove(unpaired, i)
        elseif item and earlier.item == item and earlier.via ~= via then
            table.remove(unpaired, i)
            return false
        end
    end
    unpaired[#unpaired + 1] = { item = item, via = via, at = now }
    self:Add(1)
    return true
end

local function IsSoldNotice(notification)
    local enum = rawget(_G, "Enum")
    local names = type(enum) == "table" and enum.AuctionHouseNotification
    local sold = type(names) == "table" and names.AuctionSold
    return sold ~= nil and notification == sold
end

function Sold:OnLogin()
    if Pattern() then
        ns.RegisterEvent("CHAT_MSG_SYSTEM", function(_, text)
            local item = Sold.MatchLine(text)
            if item then Sold:Heard(item, "chat") end
        end)
    end
    ns.RegisterEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", function(_, notification, text)
        local ok, sold = pcall(IsSoldNotice, notification)
        if not (ok and sold) then return end
        local item = type(text) == "string" and (Sold.MatchLine(text) or Plain(text)) or nil
        Sold:Heard(item, "notice")
    end)
end
