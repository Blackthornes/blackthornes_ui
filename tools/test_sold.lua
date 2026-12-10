-- The sold count: each auction sale counted once, whether the game says so
-- in chat, as an auction house notice, or both.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("sold")

local function Setup()
    _G.ERR_AUCTION_SOLD_S = "A buyer has been found for your auction of %s."
    _G.Enum = _G.Enum or {}
    _G.Enum.AuctionHouseNotification = { AuctionSold = 4, AuctionOutbid = 1 }
end
local ns = env.Load(nil, { before = Setup })
local Sold = ns.Sold
suite.check("Sold loads", type(Sold) == "table")
suite.check("nothing sold at first", Sold:Count() == 0)

local function Chat(item)
    env.Fire("CHAT_MSG_SYSTEM", "A buyer has been found for your auction of " .. item .. ".")
end
local function Notice(item, kind)
    env.Fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", kind or 4, item)
end

Chat("Copper Bar")
suite.check("one chat line counts one", Sold:Count() == 1, Sold:Count())
Notice("Copper Bar")
suite.check("the same sale as a notice too counts once", Sold:Count() == 1, Sold:Count())
env.time = env.time + 10
Chat("Copper Bar")
suite.check("a second sale counts two", Sold:Count() == 2, Sold:Count())
Chat("Copper Bar")
suite.check("two from the same place are two sales", Sold:Count() == 3, Sold:Count())
Notice("Rough Stone", 1)
suite.check("an outbid notice is no sale", Sold:Count() == 3, Sold:Count())
env.Fire("CHAT_MSG_SYSTEM", "You are now away.")
suite.check("other chat lines are no sale", Sold:Count() == 3, Sold:Count())
env.Fire("CHAT_MSG_SYSTEM", setmetatable({}, { __index = function() error("secret") end }))
suite.check("a line that can't be read is no sale", Sold:Count() == 3, Sold:Count())
env.time = env.time + 10
Notice("|cffffffff|Hitem:2840::::::::|h[Copper Bar]|h|r")
suite.check("a notice with a link counts", Sold:Count() == 4, Sold:Count())

local key = ns.PlayerKey()
suite.check("kept per character", ns.DB().soldSeen[key] == 4, ns.DB().soldSeen[key])
Sold:Clear()
suite.check("Clear sets it to nothing", Sold:Count() == 0 and ns.DB().soldSeen[key] == 0)

-- No GUID: nothing is written.
local ns2 = env.Load(nil, { before = Setup })
_G.UnitGUID = function() error("secret") end
env.time = env.time + 10
Chat("Copper Bar")
local written = 0
for _ in pairs(ns2.DB().soldSeen) do written = written + 1 end
suite.check("no GUID writes nothing", written == 0, written)

suite.done()
