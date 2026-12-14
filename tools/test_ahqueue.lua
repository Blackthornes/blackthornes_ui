-- The shared gate: every search waits its turn, one at a time, spaced out,
-- and Tradeskills' own gate is used instead when Tradeskills is loaded.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("ahqueue")

local ns = env.Load()
local Q = ns.AHQueue
suite.check("the gate is there", type(Q) == "table" and type(Q.Request) == "function")
suite.check("priorities as Tradeskills has them",
    Q.PRIORITY.urgent == 10 and Q.PRIORITY.normal == 50 and Q.PRIORITY.scan == 90)

_G.C_AuctionHouse = { IsThrottledMessageSystemReady = function() return true end }

local sent = {}
Q:Request({ name = "a", send = function() sent[#sent + 1] = "a" end })
suite.check("a request with nothing in the way goes at once", sent[1] == "a" and #sent == 1)
Q:Request({ name = "b", send = function() sent[#sent + 1] = "b" end })
suite.check("the next one waits its turn", #sent == 1)
env.RunTimers(0.5)
suite.check("still waiting half a second on", #sent == 1)
env.RunTimers(1)
suite.check("it goes once the gap has passed", sent[2] == "b")

-- The same key replaces what waits, and the one replaced hears it.
local gaveUp = 0
Q:Request({ name = "c1", key = "search", send = function() sent[#sent + 1] = "c1" end,
    onGiveUp = function() gaveUp = gaveUp + 1 end })
Q:Request({ name = "c2", key = "search", send = function() sent[#sent + 1] = "c2" end })
suite.check("the replaced request gave up", gaveUp == 1)
env.RunTimers(2)
suite.check("only the newer one was sent", sent[3] == "c2" and sent[4] == nil, table.concat(sent, ","))

-- The game busy: nothing goes until it is ready.
local ready = false
_G.C_AuctionHouse.IsThrottledMessageSystemReady = function() return ready end
Q:Request({ name = "d", send = function() sent[#sent + 1] = "d" end })
env.RunTimers(3)
suite.check("nothing goes while the game is busy", sent[4] == nil)
ready = true
env.Fire("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
suite.check("it goes when the game says ready", sent[4] == "d")

-- A dropped message stops everything for a while.
env.Fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
Q:Request({ name = "e", priority = Q.PRIORITY.urgent, send = function() sent[#sent + 1] = "e" end })
env.RunTimers(5)
suite.check("even a click waits after a drop", sent[5] == nil)
env.RunTimers(6)
suite.check("it goes once the back off is over", sent[5] == "e")

-- Closing the auction house drops what waits, quietly.
local flushed = 0
env.RunTimers(2)
Q:Request({ name = "f", send = function() end })
Q:Request({ name = "g", send = function() sent[#sent + 1] = "g" end, onGiveUp = function() flushed = flushed + 1 end })
-- The auction house was open (the window itself is left out here).
ns.AuctionHouse.open = true
env.Fire("AUCTION_HOUSE_CLOSED")
env.RunTimers(3)
suite.check("closing drops what waits", flushed == 1 and sent[6] == nil)

-- A request that raises gives up instead of stopping the gate.
env.RunTimers(2)
local raised = false
Q:Request({ name = "h", send = function() error("boom") end, onGiveUp = function() raised = true end })
suite.check("a send that raises gives up", raised)

-- A click's send outside the gate spaces our own requests after it.
env.RunTimers(2)
Q:NoteSend()
Q:Request({ name = "i", send = function() sent[#sent + 1] = "i" end })
suite.check("a request right after a click waits", sent[6] == nil)
env.RunTimers(1.5)
suite.check("then goes", sent[6] == "i")

-- No ticker anywhere: the fake game raises on one.
suite.check("nothing ran on a ticker", true)

-- Tradeskills loaded: its gate is the one used.
local tsQueue = { Request = function() return true end, NoteSend = function() end }
local ns2 = env.Load(nil, { before = function() _G.BlackthornesTS = { AHQueue = tsQueue } end })
suite.check("Tradeskills' gate is used when it is loaded", ns2.Gate() == tsQueue)
_G.BlackthornesTS = { AHQueue = {} }
suite.check("a gate with no Request is not used", ns2.Gate() == ns2.AHQueue)
_G.BlackthornesTS = nil
suite.check("our own gate without Tradeskills", ns2.Gate() == ns2.AHQueue)

-- GateCall runs a method on whichever gate, quietly.
local listed = 0
_G.BlackthornesTS = { AHQueue = { Request = function() end, NoteSend = function() listed = listed + 1 end } }
ns2.GateCall("NoteListing")
suite.check("a missing NoteListing falls back to NoteSend", listed == 1)
_G.BlackthornesTS = nil

suite.done()
