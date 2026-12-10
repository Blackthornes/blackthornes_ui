-- Reading a sister addon: every call through Read.Call, inside a pcall, so
-- a missing addon, a missing part or a raising call gives nil and nothing
-- else. And the short time words for the bar.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("read")

local ns = env.Load()
local Read = ns.Read
suite.check("Read loads", type(Read) == "table")

suite.check("no global gives nil", Read.Call("BlackthornesNothing", "Thing.Get") == nil)
_G.BlackthornesTestSister = {}
suite.check("no module gives nil", Read.Call("BlackthornesTestSister", "Thing.Get") == nil)
_G.BlackthornesTestSister.Thing = { Get = 5 }
suite.check("a part that isn't a function gives nil", Read.Call("BlackthornesTestSister", "Thing.Get") == nil)
local printed = 0
local realPrint = print
print = function() printed = printed + 1 end
_G.BlackthornesTestSister.Thing = { Get = function() error("boom") end }
suite.check("a call that raises gives nil", Read.Call("BlackthornesTestSister", "Thing.Get") == nil)
print = realPrint
suite.check("a call that raises prints nothing", printed == 0)
_G.BlackthornesTestSister.Thing = { n = 7, Get = function(self, add) return self.n + add, "two" end }
local a, b = Read.Call("BlackthornesTestSister", "Thing.Get", 3)
suite.check("a good call gives its values, called on its table", a == 10 and b == "two", tostring(a) .. " " .. tostring(b))
_G.BlackthornesTestSister.Top = function(self) return self == _G.BlackthornesTestSister end
suite.check("a call on the global itself", Read.Call("BlackthornesTestSister", "Top") == true)
_G.BlackthornesTestSister = setmetatable({}, { __index = function() error("locked") end })
suite.check("a table that raises when read gives nil", Read.Call("BlackthornesTestSister", "Thing.Get") == nil)
_G.BlackthornesTestSister = nil

suite.check("a number is a number", Read.Number(5) == 5)
suite.check("a string is no number", Read.Number("5") == nil)
local secret = setmetatable({}, { __add = function() error("secret") end })
suite.check("a secret is no number", Read.Number(secret) == nil)
suite.check("nil is no number", Read.Number(nil) == nil)
suite.check("not-a-number is no number", Read.Number(0 / 0) == nil)

-- Time words.
suite.check("an hour and four minutes", ns.Duration(3840) == "1h 04m", ns.Duration(3840))
suite.check("twelve minutes", ns.Duration(720) == "12m", ns.Duration(720))
suite.check("under a minute is one minute", ns.Duration(20) == "1m", ns.Duration(20))
suite.check("just under an hour rounds up to the hour", ns.Duration(3590) == "1h 00m", ns.Duration(3590))
suite.check("ten hours", ns.Duration(36000) == "10h 00m", ns.Duration(36000))
suite.check("no time gives nil", ns.Duration(nil) == nil)
suite.check("a secret time gives nil", ns.Duration(secret) == nil)
suite.check("no time left gives nil", ns.Duration(0) == nil)

-- In German, with the marks from the locale.
local de = env.Load("deDE")
suite.check("German marks", de.Duration(3840) == "1Std 04Min", de.Duration(3840))
suite.check("German minutes", de.Duration(720) == "12Min", de.Duration(720))

suite.done()
