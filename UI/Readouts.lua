--------------------------------------------------------------------------------
-- Readouts: the numbers on the bar, one per Register(def).
--
-- def = { key, group, order, read = fn() -> text|nil, hover = fn() -> text,
--         click = fn(button), events = { "EVENT", ... }, big = bool,
--         calm = bool (its read is heavy: never in a fight, read after) }
--
-- Groups run farmer, tradeskills, equipment, pets, butler, each after a thin
-- line. A readout whose read gives nil or raises is hidden and the rest
-- close up. When they don't all fit, they drop from the right. Each one is
-- read again on its events, a burst folded into one read, and the strip is
-- laid out again only when a readout's width or shown state moved.
--------------------------------------------------------------------------------

local ADDON, ns = ...

local Readouts = ns.NewModule("Readouts")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes

Readouts.GROUPS = { "farmer", "tradeskills", "equipment", "pets", "butler" }
local GROUP_INDEX = {}
for i, group in ipairs(Readouts.GROUPS) do GROUP_INDEX[group] = i end

Readouts.defs = {}
Readouts.list = {}      -- defs in bar order
Readouts.widgets = {}   -- key -> button
Readouts.dividers = {}  -- thin lines before groups
Readouts.layouts = 0    -- how many times the strip was laid out
local state = {}        -- key -> { text, width, wanted }

local function Sort()
    table.sort(Readouts.list, function(a, b)
        local ga, gb = GROUP_INDEX[a.group] or 99, GROUP_INDEX[b.group] or 99
        if ga ~= gb then return ga < gb end
        if (a.order or 0) ~= (b.order or 0) then return (a.order or 0) < (b.order or 0) end
        return a.key < b.key
    end)
end

--- Which readouts fit: `items` in bar order, each { key, group, width }.
--- Each group takes `dividerWidth` before its first readout. Keeps them in
--- order and stops at the first that doesn't fit. Returns the kept keys.
function Readouts.Layout(items, room, dividerWidth)
    local kept, used, lastGroup = {}, 0, nil
    for _, item in ipairs(items) do
        local need = item.width + ((item.group ~= lastGroup) and dividerWidth or 0)
        if used + need > room then break end
        used = used + need
        lastGroup = item.group
        kept[#kept + 1] = item.key
    end
    return kept
end

--- How wide the strip is: the bar less the emblem and the fading end.
local function Room()
    local bar = ns.Bar and ns.Bar.frame
    if not bar then return 0 end
    return math.max(0, (bar:GetWidth() or 0) - Z.emblemCell - Z.barFade)
end

local function Hidden(key)
    local db = ns.DB()
    return db and db.bar and db.bar.hidden and db.bar.hidden[key] and true or false
end

local function ShowTip(widget)
    local def = Readouts.defs[widget.key]
    if not (def and def.hover) then return end
    local ok, text = pcall(def.hover)
    if not ok or type(text) ~= "string" or text == "" then return end
    local tip = rawget(_G, "GameTooltip")
    if not tip then return end
    -- Under the bar, or over it when the player left it low on the screen.
    tip:SetOwner(widget, ns.Bar and ns.Bar.TipAnchor and ns.Bar.TipAnchor() or "ANCHOR_BOTTOM")
    tip:SetText(text)
    tip:Show()
end

local function HideTip(widget)
    local tip = rawget(_G, "GameTooltip")
    if tip and tip:IsOwned(widget) then tip:Hide() end
end

local function Widget(key)
    local widget = Readouts.widgets[key]
    if widget then return widget end
    local strip = ns.Bar and ns.Bar.strip
    local def = Readouts.defs[key]
    if not strip or not def then return nil end
    widget = CreateFrame("Button", nil, strip)
    widget.key = key
    widget:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local hover = widget:CreateTexture(nil, "BACKGROUND")
    hover:SetAllPoints(widget)
    Glass.Fill(hover, "rowHover")
    hover:Hide()
    widget.hover = hover
    local text = Glass.Text(widget, def.big and Z.fontBig or Z.font, "text")
    text:SetPoint("LEFT", widget, "LEFT", Z.readoutPad, 0)
    widget.text = text
    widget:SetScript("OnEnter", function(self)
        self.hover:Show()
        ShowTip(self)
    end)
    widget:SetScript("OnLeave", function(self)
        self.hover:Hide()
        HideTip(self)
    end)
    widget:SetScript("OnClick", function(self, button)
        local d = Readouts.defs[self.key]
        if d and d.click then pcall(d.click, button) end
    end)
    widget:Hide()
    Readouts.widgets[key] = widget
    return widget
end

local function Divider(i)
    local line = Readouts.dividers[i]
    if line then return line end
    local strip = ns.Bar.strip
    line = strip:CreateTexture(nil, "ARTWORK")
    Glass.Fill(line, "barDivider")
    line:SetWidth(Glass.Pixel(strip))
    Readouts.dividers[i] = line
    return line
end

--- Places the shown readouts and the lines before their groups.
function Readouts:Relayout()
    local strip = ns.Bar and ns.Bar.strip
    if not strip then return end
    self.layouts = self.layouts + 1
    local items = {}
    for _, def in ipairs(self.list) do
        local s = state[def.key]
        if s and s.wanted then
            items[#items + 1] = { key = def.key, group = def.group, width = s.width }
        end
    end
    local kept = Readouts.Layout(items, Room(), Z.groupPad)
    local keep = {}
    for _, key in ipairs(kept) do keep[key] = true end

    local x, lastGroup, lines = 0, nil, 0
    for _, item in ipairs(items) do
        if keep[item.key] then
            if item.group ~= lastGroup then
                lines = lines + 1
                local line = Divider(lines)
                line:ClearAllPoints()
                line:SetPoint("TOPLEFT", strip, "TOPLEFT", x, -Z.dividerInset)
                line:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", x, Z.dividerInset)
                line:Show()
                x = x + Z.groupPad
                lastGroup = item.group
            end
            local widget = Widget(item.key)
            widget:ClearAllPoints()
            widget:SetPoint("TOPLEFT", strip, "TOPLEFT", x, 0)
            widget:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", x, 0)
            widget:SetWidth(item.width)
            widget:Show()
            x = x + item.width
        end
    end
    for key, widget in pairs(self.widgets) do
        if not keep[key] then widget:Hide() end
    end
    for i = lines + 1, #self.dividers do self.dividers[i]:Hide() end
end

-- Reads one readout. Returns true when its width or shown state moved.
local function Read(def)
    local s = state[def.key] or {}
    state[def.key] = s
    local text
    if not Hidden(def.key) then
        local ok, value = pcall(def.read)
        if ok and type(value) == "string" and value ~= "" then text = value end
    end
    local widget = text and Widget(def.key)
    local width = 0
    if text and widget then
        widget.text:SetText(text)
        -- Rounded up to whole screen pixels, so edges stay sharp.
        local px = Glass.Pixel(widget)
        width = math.ceil(((widget.text:GetStringWidth() or 0) + 2 * Z.readoutPad) / px) * px
    end
    local wanted = text ~= nil and widget ~= nil
    local moved = wanted ~= s.wanted or (wanted and width ~= s.width)
    s.text, s.width, s.wanted = text, width, wanted
    return moved
end

-- A calm readout (a heavy read: Equipment judges gear, Butler works out
-- jobs) waits out a fight.
local waiting = {}
local function InFight()
    local ok, fighting = pcall(InCombatLockdown)
    return ok and fighting and true or false
end
local function Wait(def)
    if def.calm and InFight() then
        waiting[def.key] = true
        return true
    end
    return false
end

-- With the bar out of sight (switched off, or no room) nothing is read: a
-- read can be costly (Equipment judges every bag item). Each readout is
-- read again when the bar shows.
local behind = false
local function Hidden()
    local frame = ns.Bar and ns.Bar.frame
    if frame and not frame:IsShown() then
        behind = true
        return true
    end
    return false
end

--- Reads one readout again; lays the strip out only when it has to.
function Readouts:Refresh(key)
    local def = self.defs[key]
    if not def or Hidden() or Wait(def) then return end
    if Read(def) then self:Relayout() end
end

--- Reads every readout again, then lays the strip out once.
function Readouts:RefreshAll()
    if Hidden() then return end
    behind = false
    for _, def in ipairs(self.list) do
        if not Wait(def) then Read(def) end
    end
    self:Relayout()
end

--- After a fight, the calm readouts that waited. With the bar out of
--- sight they wait on: the bar reads every readout again when it shows.
function Readouts:AfterFight()
    if Hidden() then return end
    local moved = false
    for key in pairs(waiting) do
        waiting[key] = nil
        local def = self.defs[key]
        if def and Read(def) then moved = true end
    end
    if moved then self:Relayout() end
end

function Readouts:RefreshSoon(key)
    ns.Coalesce("readout:" .. key, 0.25, function() Readouts:Refresh(key) end)
end

function Readouts:RefreshAllSoon()
    ns.Coalesce("readouts", 0.25, function() Readouts:RefreshAll() end)
end

--- Adds a readout. Read files call this as they load.
function Readouts.Register(def)
    assert(type(def) == "table" and type(def.key) == "string", "a readout needs a key")
    assert(type(def.read) == "function", "a readout needs a read")
    if not Readouts.defs[def.key] then
        Readouts.list[#Readouts.list + 1] = def
    else
        for i, old in ipairs(Readouts.list) do
            if old.key == def.key then Readouts.list[i] = def end
        end
    end
    Readouts.defs[def.key] = def
    Sort()
    for _, event in ipairs(def.events or {}) do
        ns.RegisterEvent(event, function() Readouts:RefreshSoon(def.key) end)
    end
    if ns.LoggedIn() then Readouts:RefreshSoon(def.key) end
end

--- The picked look while a readout's drop-down is open: a gold wash rising
--- from the bottom and a bright gold line along it.
function Readouts:SetOn(key, on)
    local widget = Widget(key)
    if not widget then return end
    if on and not widget.onLine then
        local fill = widget:CreateTexture(nil, "BACKGROUND", nil, 1)
        fill:SetAllPoints(widget)
        Glass.Vertical(fill, "accent", "accent", 0, 0.24)
        local line = widget:CreateTexture(nil, "ARTWORK", nil, 1)
        line:SetPoint("BOTTOMLEFT", widget, "BOTTOMLEFT", Z.pickedInset, 0)
        line:SetPoint("BOTTOMRIGHT", widget, "BOTTOMRIGHT", -Z.pickedInset, 0)
        local thick = math.max(Glass.Pixel(widget), Z.pickedLine)
        line:SetHeight(thick)
        Glass.Fill(line, "accentHi")
        widget.onFill, widget.onLine = fill, line
        widget.onGlow = Glass.LineGlow(widget, line, "accent", Theme.S(5), "ARTWORK", 0, thick)
    end
    if widget.onLine then
        widget.onFill:SetShown(on and true or false)
        widget.onLine:SetShown(on and true or false)
        widget.onGlow:SetShown(on and true or false)
    end
end

function Readouts:OnLogin()
    local bar = ns.Bar and ns.Bar.frame
    if bar then
        bar:HookScript("OnSizeChanged", function() Readouts:Relayout() end)
        bar:HookScript("OnShow", function()
            if behind then Readouts:RefreshAllSoon() end
        end)
    end
    self:RefreshAll()
    ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
        ns.Coalesce("readouts:fight", 0.5, function() Readouts:AfterFight() end)
    end)
    -- A sister loaded late (or on demand) shows its readouts.
    ns.RegisterEvent("ADDON_LOADED", function(_, name)
        if name ~= ADDON then Readouts:RefreshAllSoon() end
    end)
end
