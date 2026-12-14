-- "4 to craft" on the bar reads Tradeskills' Queue:Count(). It is read
-- again only on BAG_UPDATE_DELAYED, TRADE_SKILL_LIST_UPDATE and
-- CHAT_MSG_SKILL. Queueing a craft or clearing the queue in Tradeskills'
-- window is a click: no game event comes, only Tradeskills' own
-- Queue:Notify() (Logic/Queue.lua). The bar keeps the old count.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("queue_readout")

local queue = { 1, 2, 3, 4 }
local function FakeTS()
    local Queue = {}
    function Queue:Count() return #queue end
    function Queue:Notify() self.version = (self.version or 0) + 1 end
    function Queue:Add() queue[#queue + 1] = #queue + 1; self:Notify() end
    function Queue:Clear() queue = {}; self:Notify() end
    function Queue:ShowQueue() end
    return {
        L = setmetatable({}, { __index = function(_, k) return k end }),
        GoldGoal = { Total = function() return 1590000 end, Today = function() return 0 end },
        Queue = Queue,
        UI = { Show = function() end, SelectTab = function() end },
    }
end

local ns = env.Load(nil, { before = function() _G.BlackthornesTS = FakeTS() end })
local Readouts = ns.Readouts
local function Text(key)
    local w = Readouts.widgets[key]
    if not (w and w:IsVisible()) then return nil end
    return env.Plain(w.text._text)
end

suite.check("at login: 4 to craft", Text("tradeskills.queue") == "4 to craft", Text("tradeskills.queue"))

-- The player queues one more craft on Tradeskills' Profit tab.
_G.BlackthornesTS.Queue:Add()
env.RunTimers(5)
suite.check("one more queued: the bar says 5 to craft", Text("tradeskills.queue") == "5 to craft",
    Text("tradeskills.queue"))

-- The player clears the queue.
_G.BlackthornesTS.Queue:Clear()
env.RunTimers(5)
suite.check("queue cleared: the readout goes", Text("tradeskills.queue") == nil, Text("tradeskills.queue"))

suite.done()
