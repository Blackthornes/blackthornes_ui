-- The addon loads as the TOC lists it, in English and in every language,
-- and its core helpers do what Core/Init.lua says.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("load")

local ns = env.Load()
suite.check("loading hands back the namespace", type(ns) == "table")
suite.check("the namespace is the global", _G.BlackthornesUI == ns)
suite.check("the save is a table", type(ns.DB()) == "table")
suite.check("the save is the global", ns.DB() == _G.BlackthornesUIDB)
suite.check("the bar starts shown", ns.DB().bar.shown == true)
suite.check("our auction house starts on", ns.DB().useGameAH == false)

suite.check("the player key is the GUID", ns.PlayerKey() == "Player-1-0000ABCD")
_G.UnitGUID = function() error("secret") end
suite.check("a GUID that raises gives no key", ns.PlayerKey() == nil)
_G.UnitGUID = function() return nil end
suite.check("no GUID gives no key", ns.PlayerKey() == nil)

-- A burst folds into one run.
local runs = 0
ns.Coalesce("k", 0.1, function() runs = runs + 1 end)
ns.Coalesce("k", 0.1, function() runs = runs + 1 end)
suite.check("nothing runs before the timer", runs == 0)
env.RunTimers(1)
suite.check("two asks run once", runs == 1)
ns.Coalesce("k", 0.1, function() runs = runs + 1 end)
env.RunTimers(1)
suite.check("a later ask runs again", runs == 2)

-- Events the client does not know are refused without an error.
env.unknownEvents = { NOT_AN_EVENT = true }
suite.check("an unknown event is refused", ns.RegisterEvent("NOT_AN_EVENT", function() end) == false)

-- One handler that raises does not stop the next.
local heard = false
ns.RegisterEvent("SOME_EVENT", function() error("boom") end)
ns.RegisterEvent("SOME_EVENT", function() heard = true end)
_G.geterrorhandler = function() return function() end end
env.Fire("SOME_EVENT")
suite.check("a raising handler does not stop the rest", heard)

-- Mute All Sounds comes from the sisters' shared board.
suite.check("not muted with no board", ns.Muted() == false)
_G.BlackthornesSharedChoices = { mute = { on = true, at = 5 }, muteReaders = {} }
suite.check("muted when the board says so", ns.Muted() == true)
_G.BlackthornesSharedChoices.muteReaders.Farmer = function() return false, 9 end
suite.check("the newest save wins", ns.Muted() == false)

-- Every language loads.
for _, locale in ipairs({ "deDE", "frFR", "esES", "ruRU", "zhCN" }) do
    local ok, err = pcall(env.Load, locale)
    suite.check(locale .. " loads", ok, err)
end

suite.done()
