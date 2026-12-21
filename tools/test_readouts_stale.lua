-- Readouts that stayed as they were after the player changed something:
-- a calm readout switched off in a fight, Butler's jobs after a character's
-- jobs were put away, sales after the Sales tab was looked at, and the
-- craft queue's hook taken once however many addons load.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("readouts_stale")

local function Words() return setmetatable({}, { __index = function(_, k) return k end }) end

local away = {}
local jobsRead = 0
local salesTab
local ns = env.Load(nil, { before = function()
    _G.UnitGUID = function(unit) return unit == "player" and "Player-1-0001" or nil end
    _G.BlackthornesEquipment = {
        L = Words(),
        UI = { ReadBags = function() return { [1] = { { where = "bags" } } } end },
    }
    _G.BlackthornesButler = {
        L = Words(),
        Jobs = {
            Read = function()
                jobsRead = jobsRead + 1
                return { { name = "A" }, { name = "B" } }
            end,
            Ignored = function(_, name) return away[name] == true end,
            Changed = function() end,
        },
    }
    salesTab = CreateFrame("Frame", nil, UIParent)
    salesTab:Hide()
    _G.BlackthornesTS = {
        L = Words(),
        Queue = { Count = function() return 2 end, Notify = function() end },
        UI = { tabs = { sales = { container = salesTab } }, Show = function() end, SelectTab = function() end },
    }
end })
local Readouts, Settings = ns.Readouts, ns.Settings
local function Settle() for _ = 1, 4 do env.RunTimers(0.5) end end
local function Shown(key) local w = Readouts.widgets[key]; return w ~= nil and w:IsVisible() end
local function Text(key) local w = Readouts.widgets[key]; return w and env.Plain(w.text._text) or "" end
local function Row(label)
    for _, row in ipairs(Settings.Rows()) do
        if row.label == label then return row end
    end
end
Settle()

-- A calm readout switched off in a fight goes at once. Hiding it reads
-- nothing, so there is nothing to wait for.
suite.check("My Gear shows", Shown("equipment.upgrades"))
suite.check("Butler shows two jobs", Shown("butler.jobs") and Text("butler.jobs") == "2 jobs", Text("butler.jobs"))
env.inCombat = true
env.Fire("PLAYER_REGEN_DISABLED")
Row("My Gear:").set(false)
suite.check("My Gear: off in a fight hides it at once", not Shown("equipment.upgrades"))
-- Switched on in a fight, the costly read still waits for the fight's end.
Row("My Gear:").set(true)
suite.check("My Gear: on in a fight waits", not Shown("equipment.upgrades"))
env.inCombat = false
env.Fire("PLAYER_REGEN_ENABLED")
Settle()
suite.check("and shows after the fight", Shown("equipment.upgrades"))

-- A character's jobs put away in Butler (its Jobs:Changed runs, with no
-- game event): the count follows.
away.A = true
_G.BlackthornesButler.Jobs:Changed()
Settle()
suite.check("jobs put away leave the count", Text("butler.jobs") == "1 job", Text("butler.jobs"))

-- Sales looked at any way (Tradeskills' Sales tab shows) clears the count,
-- as a click on the readout does.
ns.Sold:Add(3)
Settle()
suite.check("3 sold shows", Shown("tradeskills.sold") and Text("tradeskills.sold") == "3 sold", Text("tradeskills.sold"))
salesTab:Show()
Settle()
suite.check("the Sales tab shown clears it", ns.Sold:Count() == 0 and not Shown("tradeskills.sold"),
    ns.Sold:Count())
-- A sale while the Sales tab is still open is counted, and cleared again.
ns.Sold:Add(1)
Settle()
suite.check("a sale with Sales open is seen too", ns.Sold:Count() == 0, ns.Sold:Count())
salesTab:Hide()
Settle()
ns.Sold:Add(2)
Settle()
suite.check("with Sales closed it counts again", Text("tradeskills.sold") == "2 sold", Text("tradeskills.sold"))

-- The craft queue's hook is taken once, however many addons load.
for i = 1, 30 do env.Fire("ADDON_LOADED", "Addon" .. i) end
Settle()
local asks = 0
local RefreshSoon = Readouts.RefreshSoon
Readouts.RefreshSoon = function(self, key)
    if key == "tradeskills.queue" then asks = asks + 1 end
    return RefreshSoon(self, key)
end
_G.BlackthornesTS.Queue:Notify()
Readouts.RefreshSoon = RefreshSoon
suite.check("one queue change asks for one redraw", asks == 1, asks)

suite.done()
