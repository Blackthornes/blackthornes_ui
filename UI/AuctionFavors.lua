--------------------------------------------------------------------------------
-- UI/AuctionFavors.lua: the Favors tab, Tradeskills' buys toward the favor
-- goal in our auction house (shown only while a favor goal is set).
--
-- One row per listing to buy, a crate then its bundle's material, for every
-- crate the goal needs; the next one has a gold edge and Got It marks those
-- in the bags or bank. At the foot: how much favor so far, the gold to go,
-- what is left, and Buy Next. A stack is bought by Tradeskills' own code
-- from the click (Buy Next, then Pay); something sold one at a time is
-- looked up on our Buy tab.
--------------------------------------------------------------------------------

local _, ns = ...

local Favors = ns.NewModule("AuctionFavors")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S

local function TS() return ns.Read and ns.Read.Tradeskills end
local function Window() return ns.AuctionWindow end

local LEFT = S(14)
local RIGHT = S(2866)
local TOP = S(90)
local BOTTOM = S(1110)
local FOOT = S(96)

local function ItemInfo(itemID)
    local name, _, quality = ns.ItemInfo(itemID)
    if not name then ns.WaitForItem("favors", itemID) end
    local icon = ns.ItemIcon(itemID)
    return name, quality, icon
end

local function QualityColor(quality)
    local colors = rawget(_G, "ITEM_QUALITY_COLORS")
    local color = type(colors) == "table" and quality and colors[quality]
    if type(color) == "table" and color.r then return color.r, color.g, color.b end
    return Theme.Unpack("text")
end

local function TipLeave()
    local tip = rawget(_G, "GameTooltip")
    if type(tip) == "table" then tip:Hide() end
end

local function MakeRow(row)
    local detail = Glass.Text(row, Z.fontSmall, "muted")
    detail:SetPoint("TOPLEFT", row.cells.name, "BOTTOMLEFT", 0, -S(6))
    detail:SetPoint("TOPRIGHT", row.cells.name, "BOTTOMRIGHT", 0, -S(6))
    detail:SetJustifyH("LEFT")
    row.detail = detail
end

local function FillRow(row, step)
    local ts = TS()
    local name, quality, icon = ItemInfo(step.itemID)
    name = name or ts:Words("that item")
    if (step.count or 1) > 1 then name = ts:Format("%d %s", step.count, name) end
    row.icon:SetTexture(icon)
    row.icon:SetAlpha(step.done and 0.45 or 1)
    row.cells.name:SetText(name)
    row.cells.name:SetTextColor(QualityColor(quality))
    row.detail:SetText((step.price or 0) > 0 and ts:Format("About %s", Glass.Coins(step.price) or "")
        or ts:Words("No price yet"))
    row.owner:SetCellY(row, "name", Z.rowTwoLift)
    if step.done then
        row.cells.state:SetText(ts:Words("Got It"))
        row.cells.state:SetTextColor(Theme.Unpack("good"))
    else
        row.cells.state:SetText(step.isNext and ts:Words("Next") or "")
        row.cells.state:SetTextColor(Theme.Unpack("accentHi"))
    end
end

local function RowEnter(row, step)
    local tip = rawget(_G, "GameTooltip")
    if type(tip) ~= "table" then return end
    tip:SetOwner(row, "ANCHOR_RIGHT")
    if type(tip.SetItemByID) == "function" then pcall(tip.SetItemByID, tip, step.itemID) end
    tip:Show()
end

function Favors:Build(page)
    self.page = page
    local ts = TS()

    local title = Glass.Text(page, Z.fontItem, "text")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", LEFT + S(18), -(TOP + S(6)))
    title:SetText(ts:Words("Your favor goal"))
    self.title = title
    -- How much favor so far, and the gold to go, beside the title.
    local togo = Glass.Text(page, Z.fontRow, "accentHi")
    togo:SetPoint("TOPRIGHT", page, "TOPLEFT", RIGHT - S(18), -(TOP + S(14)))
    togo:SetJustifyH("RIGHT")
    self.togo = togo
    local have = Glass.Text(page, Z.fontRow, "text")
    have:SetPoint("RIGHT", togo, "LEFT", -S(28), 0)
    have:SetJustifyH("RIGHT")
    self.have = have

    local list = Glass.List(page, {
        icon = true,
        iconSize = Z.iconTwo,
        rowHeight = Z.rowTwo,
        columns = {
            { key = "name", label = ts:Words("Item") },
            { key = "state", label = "", width = S(300), align = "RIGHT" },
        },
        make = MakeRow,
        fill = FillRow,
        onClick = function(_, step)
            if ns.CallGlobal("IsModifiedClick") then
                local _, link = ns.ItemInfo(step.itemID)
                if link then ns.CallGlobal("HandleModifiedItemClick", link) end
            end
        end,
        onEnter = RowEnter,
        onLeave = TipLeave,
    })
    list:SetPoint("TOPLEFT", page, "TOPLEFT", LEFT, -(TOP + S(70)))
    list:SetSize(RIGHT - LEFT, BOTTOM - TOP - S(70) - FOOT)
    list:SetPicked(function(step) return step.isNext == true end)
    self.list = list

    local buy = Glass.Button(page, ts:Words("Buy Next"), { main = true, height = S(60) })
    buy:SetPoint("BOTTOMRIGHT", page, "TOPLEFT", RIGHT, -BOTTOM)
    buy:SetScript("OnClick", function() Favors:BuyNext() end)
    self.buy = buy
    local note = Glass.Text(page, Z.fontRow, "muted")
    note:SetPoint("LEFT", page, "TOPLEFT", LEFT + S(18), -(BOTTOM - S(30)))
    note:SetPoint("RIGHT", buy, "LEFT", -S(28), 0)
    note:SetJustifyH("LEFT")
    note:SetWordWrap(true)
    self.note = note
end

--- Buy Next, straight from the click.
function Favors:BuyNext()
    local how, step = TS():FavorBuyNext(self.nextStep)
    if how == "search" and step then
        TS():Want(step.itemID, step.count)
        ns.AuctionBuy:SearchItems({ step.itemID })
        return
    end
    self:Draw()
end

function Favors:Draw()
    if not self.page or not Window():Showing("favors") then return end
    local ts = TS()
    local steps, left, plan, nextStep = ts:FavorSteps()
    self.nextStep = nextStep
    self.list:SetData(steps)
    self.list:SetEmpty(#steps == 0 and ts:FavorEmpty(plan) or nil)
    local have, togo = ts:FavorSummary(plan)
    self.have:SetText(have)
    self.togo:SetText(togo or "")
    self.note:SetText(ts:FavorNote(steps, left))
    local label, can = ts:FavorButton(nextStep)
    self.buy:SetLabel(label)
    self.buy:SetEnabled(can)
end

function Favors:DrawSoon()
    ns.Coalesce("auctionFavors.draw", 0.1, function() Favors:Draw() end)
end

--- Hooked once (one function, so it is not added twice).
function Favors.Moved()
    if Window():Showing("favors") then Favors:DrawSoon() end
end

function Favors:OnLoad()
    -- A name the game loads late takes the place of "that item".
    ns.OnItemLoaded("favors", function()
        if Favors.list and Window():Showing("favors") then Favors.list:Refresh() end
    end)
    ns.RegisterEvent("BAG_UPDATE_DELAYED", function()
        if Window():Showing("favors") then Favors:DrawSoon() end
    end)
end

Window():RegisterTab("favors", {
    order = 6,
    label = function() return TS():Words("Favors") end,
    when = function() return TS() ~= nil and TS():ShowsFavors() end,
    build = function(page) Favors:Build(page) end,
    show = function()
        -- Tradeskills tells its drawer each time a buy or the bags move.
        TS():WatchSell(Favors.Moved)
        Favors:Draw()
    end,
    hide = function() TipLeave() end,
})
