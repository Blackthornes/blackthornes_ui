--------------------------------------------------------------------------------
-- Read/Butler.lua: Butler's jobs on the bar.
--
--   butler.jobs  "2 jobs": characters with work waiting (Jobs:Read()),
--                leaving out the ones put away until next login; a click
--                opens the Butler window or closes it
--
-- Every call into Butler is here and goes through ns.Read.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local Read, Readouts, Theme = ns.Read, ns.Readouts, ns.Theme

local G = "BlackthornesButler"
local Butler = {}
Read.Butler = Butler

function Butler:Present()
    return type(_G[G]) == "table"
end

--- { jobs = n|nil }
function Butler:Values()
    if not self:Present() then return nil end
    local list = Read.Call(G, "Jobs.Read")
    local ok, count = pcall(function()
        if type(list) ~= "table" then return nil end
        local n = 0
        for _, job in ipairs(list) do
            if not (type(job) == "table" and Read.Call(G, "Jobs.Ignored", job.name)) then n = n + 1 end
        end
        return n
    end)
    return { jobs = ok and count or nil }
end

local function Words(key) return Read.Words(G, key) end

function Butler:Windows()
    if not self:Present() then return {} end
    return {
        { label = Words("Butler"), open = function() Read.Call(G, "MinimapButton.Open") end },
        { label = Words("Bags"), open = function() Read.Call(G, "BagWindow.Toggle") end },
    }
end

Readouts.Register({
    -- Calm: Butler works its jobs out from Tradeskills' on every loot.
    key = "butler.jobs", group = "butler", order = 1, calm = true,
    label = L["Butler:"],
    read = function()
        local v = Butler:Values()
        local n = v and v.jobs
        if not n or n <= 0 then return nil end
        if n == 1 then return Readouts.Number(L["1 job"]) end
        return Readouts.Format("%d jobs", Theme.Paint("text", n))
    end,
    window = function() return Read.Field(G, "UI.frame") end,
    hover = function() return Words("Jobs") end,
    click = function() Read.Call(G, "MinimapButton.Open") end,
    events = { "BAG_UPDATE_DELAYED", "MAIL_CLOSED", "BANKFRAME_CLOSED", "TRADE_SKILL_LIST_UPDATE" },
})

-- Jobs put away or brought back are a click in Butler, with no game event:
-- its Jobs:Changed tells us. Hooked once, when Butler is there.
local heard = false
local function HearJobs()
    if heard then return end
    local jobs = Read.Field(G, "Jobs")
    local hook = rawget(_G, "hooksecurefunc")
    if type(jobs) ~= "table" or type(jobs.Changed) ~= "function" or type(hook) ~= "function" then return end
    heard = pcall(hook, jobs, "Changed", function() Readouts:RefreshSoon("butler.jobs") end)
end
ns.RegisterEvent("PLAYER_LOGIN", HearJobs)
ns.RegisterEvent("ADDON_LOADED", HearJobs)
