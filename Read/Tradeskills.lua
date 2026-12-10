--------------------------------------------------------------------------------
-- Read/Tradeskills.lua: Tradeskills' numbers on the bar.
--
--   tradeskills.gold   the gold of your characters (GoldGoal:Total()) and
--                      what you made or spent today (GoldGoal:Today()); a
--                      click shows the Goblin Gold card, or the Sales tab
--                      when the Goblin Gold bar isn't up
--   tradeskills.queue  "4 to craft" (Queue:Count()); a click opens the queue
--   tradeskills.sold   "3 sold" since the last look (Logic/Sold.lua); a
--                      click opens the Sales tab and clears the count
--
-- Every call into Tradeskills is here and goes through ns.Read.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local Read, Readouts, Glass, Theme = ns.Read, ns.Readouts, ns.Glass, ns.Theme

local G = "BlackthornesTS"
local TS = {}
Read.Tradeskills = TS

function TS:Present()
    return type(_G[G]) == "table"
end

--- { total = copper|nil, today = copper|nil, queued = n|nil }
function TS:Values()
    if not self:Present() then return nil end
    return {
        total = Read.Number((Read.Call(G, "GoldGoal.Total"))),
        today = Read.Number(Read.Call(G, "GoldGoal.Today")),
        queued = Read.Number(Read.Call(G, "Queue.Count")),
    }
end

local function Words(key) return Read.Words(G, key) end

--- Opens Tradeskills' window on a tab.
function TS:OpenTab(tab)
    if not self:Present() then return end
    Read.Call(G, "UI.Show")
    Read.Call(G, "UI.SelectTab", tab)
end

--- The Goblin Gold card under Tradeskills' gold bar, shown or put away; the
--- Sales tab when that bar isn't up.
function TS:ToggleGoldCard()
    if not self:Present() then return end
    local barUp = Read.Call(G, "GoldGoalUI.frame.IsShown")
    if barUp then
        self.cardShown = not self.cardShown
        Read.Call(G, self.cardShown and "GoldGoalUI.ShowCard" or "GoldGoalUI.HideCard")
    else
        self.cardShown = false
        self:OpenTab("sales")
    end
end

function TS:Windows()
    if not self:Present() then return {} end
    local list = {}
    local function Add(label, open) list[#list + 1] = { label = label, open = open } end
    Add(Words("Crafting"), function() TS:OpenTab("crafting") end)
    Add(Words("Queue"), function() Read.Call(G, "Queue.ShowQueue") end)
    Add(Words("Profit"), function() TS:OpenTab("profit") end)
    Add(Words("Prices"), function() TS:OpenTab("prices") end)
    Add(Words("Sales"), function() TS:OpenTab("sales") end)
    Add(Words("Characters"), function() TS:OpenTab("characters") end)
    return list
end

-- "%s today" with the amount in green (made) or red (spent), the words muted.
local function Today(copper)
    local short = Glass.Short(copper)
    if not short then return nil end
    local amount = copper > 0 and Theme.Paint("good", "+" .. short) or Theme.Paint("bad", "-" .. short)
    local before, after = L["%s today"]:match("^(.-)%%s(.*)$")
    if not before then return amount end
    local function Muted(words) return words ~= "" and Theme.Paint("muted", words) or "" end
    return Muted(before) .. amount .. Muted(after)
end

Readouts.Register({
    key = "tradeskills.gold", group = "tradeskills", order = 1,
    label = L["Goblin Gold:"],
    read = function()
        local v = TS:Values()
        if not (v and v.total) then return nil end
        local gold = Glass.Gold(v.total)
        if not gold then return nil end
        local today = v.today and v.today ~= 0 and math.abs(v.today) >= 1 and Today(v.today)
        return today and (gold .. " " .. today) or gold
    end,
    hover = function() return Words("Goblin Gold") end,
    click = function() TS:ToggleGoldCard() end,
    events = { "PLAYER_MONEY" },
})

Readouts.Register({
    key = "tradeskills.queue", group = "tradeskills", order = 2,
    label = L["Craft Queue:"],
    read = function()
        local v = TS:Values()
        if not (v and v.queued and v.queued > 0) then return nil end
        return L.Format("%d to craft", v.queued)
    end,
    hover = function() return Words("Queue") end,
    click = function() Read.Call(G, "Queue.ShowQueue") end,
    events = { "BAG_UPDATE_DELAYED", "TRADE_SKILL_LIST_UPDATE", "CHAT_MSG_SKILL" },
})

Readouts.Register({
    key = "tradeskills.sold", group = "tradeskills", order = 3,
    label = L["Sales:"],
    read = function()
        if not TS:Present() then return nil end
        local count = ns.Sold and ns.Sold:Count() or 0
        if count <= 0 then return nil end
        return L.Format("%d sold", count)
    end,
    hover = function() return Words("Sales") end,
    click = function()
        TS:OpenTab("sales")
        if ns.Sold then ns.Sold:Clear() end
    end,
})
