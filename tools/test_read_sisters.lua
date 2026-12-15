-- Equipment, Pets and Butler on the bar: upgrades in your bags, how your
-- pet feels, and jobs waiting. Each missing addon hides only its own group.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("read_sisters")

local calls = {}
local function Note(what) calls[#calls + 1] = what end
local function Words(map)
    return setmetatable(map or {}, { __index = function(_, k) return k end })
end
local owned, status, jobs, ignored
local function Fakes()
    owned = { [5] = { { link = "chest", where = "bags" } }, [7] = { { link = "legs", where = "bank" } } }
    status = { class = "HUNTER", exists = true, happiness = 3 }
    jobs = { { name = "Ana Smith" }, { name = "Bo Reed" } }
    ignored = {}
    _G.BlackthornesEquipment = {
        L = Words(),
        UI = { ReadBags = function() return owned end },
        GearWindow = { Open = function(_, key) Note("gear " .. key) end },
    }
    _G.BlackthornesPets = {
        L = Words(),
        PetStatus = {
            Read = function() return status end,
            HAPPINESS = { [1] = { name = "Unhappy" }, [2] = { name = "Content" }, [3] = { name = "Happy" } },
        },
        PetsTabs = {
            Toggle = function() Note("pet tab") end,
            Open = function(_, key) Note("open " .. key) end,
            Tabs = function()
                return { { key = "pet", text = "Pet" }, { key = "compendium", text = "Compendium" }, { key = "settings", text = "Settings" } }
            end,
        },
    }
    _G.BlackthornesButler = {
        L = Words(),
        Jobs = {
            Read = function() return jobs end,
            Ignored = function(_, name) return ignored[name] == true end,
        },
        MinimapButton = { Open = function() Note("butler") end },
        BagWindow = { Toggle = function() Note("bags") end },
    }
end

local ns = env.Load(nil, { before = Fakes })
local Readouts = ns.Readouts
local function Text(key)
    local w = Readouts.widgets[key]
    if not (w and w:IsVisible()) then return nil end
    return env.Plain(w.text._text)
end
local function Refresh() Readouts:RefreshAll() end
local function Click(key)
    calls = {}
    local w = Readouts.widgets[key]
    w:GetScript("OnClick")(w, "LeftButton")
    return table.concat(calls, ", ")
end

-- Equipment.
suite.check("one upgrade in your bags", Text("equipment.upgrades") == "1 upgrade", Text("equipment.upgrades"))
owned[7] = { { link = "legs", where = "bags" } }
Refresh()
suite.check("two upgrades", Text("equipment.upgrades") == "2 upgrades", Text("equipment.upgrades"))
owned = {}
Refresh()
suite.check("no upgrades: hidden", Text("equipment.upgrades") == nil)
owned = { [5] = { { link = "chest", where = "bags" } } }
Refresh()
suite.check("upgrades open My Gear", Click("equipment.upgrades") == "gear gear", table.concat(calls, ", "))

-- Upgrades are judged out of a fight only.
env.inCombat = true
local reads = 0
_G.BlackthornesEquipment.UI.ReadBags = function() reads = reads + 1; return owned end
env.Fire("BAG_UPDATE_DELAYED")
env.RunTimers(1)
suite.check("no judging in a fight", reads == 0, reads)
env.inCombat = false
env.Fire("PLAYER_REGEN_ENABLED")
env.RunTimers(1)
suite.check("judged once the fight ends", reads == 1, reads)

-- Pets.
suite.check("a happy pet", Text("pets.pet") == "Pet: Happy", Text("pets.pet"))
status = { class = "HUNTER", exists = true, happiness = 1 }
Refresh()
suite.check("an unhappy pet", Text("pets.pet") == "Pet: Unhappy", Text("pets.pet"))
local raw = Readouts.widgets["pets.pet"].text._text
suite.check("unhappy is in red", raw:find(ns.Theme.Code("bad"), 1, true) ~= nil)
status = { class = "HUNTER", exists = false }
Refresh()
suite.check("a hunter with no pet shows nothing", Text("pets.pet") == nil)
status = { class = "WARRIOR", exists = false }
Refresh()
suite.check("a warrior shows nothing", Text("pets.pet") == nil)
status = { class = "HUNTER", exists = true, happiness = 3 }
Refresh()
suite.check("the pet opens the Pet tab", Click("pets.pet") == "pet tab", table.concat(calls, ", "))

-- Butler.
suite.check("two jobs", Text("butler.jobs") == "2 jobs", Text("butler.jobs"))
ignored["Bo Reed"] = true
Refresh()
suite.check("a job put away isn't counted", Text("butler.jobs") == "1 job", Text("butler.jobs"))
jobs = {}
Refresh()
suite.check("no jobs: hidden", Text("butler.jobs") == nil)
jobs = { { name = "Ana Smith" } }
Refresh()
suite.check("jobs open the Butler window", Click("butler.jobs") == "butler", table.concat(calls, ", "))

-- Jobs are read out of a fight only: Butler works its jobs out from
-- Tradeskills' on every loot (the speed check, 2026-12-15).
env.inCombat = true
local jobReads = 0
_G.BlackthornesButler.Jobs.Read = function() jobReads = jobReads + 1; return jobs end
env.Fire("BAG_UPDATE_DELAYED")
env.RunTimers(1)
suite.check("no jobs read in a fight", jobReads == 0, jobReads)
env.inCombat = false
env.Fire("PLAYER_REGEN_ENABLED")
env.RunTimers(1)
suite.check("jobs read once the fight ends", jobReads == 1, jobReads)
suite.check("still one job", Text("butler.jobs") == "1 job", Text("butler.jobs"))

-- Windows for the menu.
local function Labels(list)
    local out = {}
    for _, w in ipairs(list) do out[#out + 1] = w.label end
    return table.concat(out, ",")
end
suite.check("Equipment's windows", Labels(ns.Read.Equipment:Windows()) == "My Gear,Find Upgrades,Upgrade Quest,Dungeons,Training", Labels(ns.Read.Equipment:Windows()))
suite.check("Pets' windows, Settings left out", Labels(ns.Read.Pets:Windows()) == "Pet,Compendium", Labels(ns.Read.Pets:Windows()))
suite.check("Butler's windows", Labels(ns.Read.Butler:Windows()) == "Butler,Bags", Labels(ns.Read.Butler:Windows()))

-- A raising call hides only its own readout.
_G.BlackthornesButler.Jobs.Read = function() error("boom") end
Refresh()
suite.check("a raising call hides its readout", Text("butler.jobs") == nil)
suite.check("the others stay", Text("pets.pet") ~= nil and Text("equipment.upgrades") ~= nil)

-- Each missing addon hides only its own group.
_G.BlackthornesPets = nil
Refresh()
suite.check("no Pets: no pet", Text("pets.pet") == nil)
suite.check("no Pets: Equipment stays", Text("equipment.upgrades") ~= nil)
suite.check("no Pets: no windows", #ns.Read.Pets:Windows() == 0)

suite.done()
