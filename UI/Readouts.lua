--------------------------------------------------------------------------------
-- Readouts: the numbers on the bar, one per Register(def).
--
-- def = { key, group, order, read = fn() -> text|nil, tail|nil,
--         hover = fn() -> text, click = fn(button), events = { "EVENT", ... },
--         big = bool (one size up: gold today leads; its tail, the rest of
--         its words, stays the bar's size; tailRoom = units more before
--         it), window = fn() -> frame|nil (the
--         window its click opens: while shown, a short gold line runs under
--         the readout), calm = bool (its read is heavy: never in a fight,
--         read after), clock = bool (its number moves with the clock:
--         read again when the mouse goes over it) }
--
-- A readout's words are the bar's muted color; its numbers are painted
-- white (Readouts.Format, Readouts.Number). Groups run farmer, tradeskills,
-- equipment, pets, butler, each after the first behind a line cut into the
-- glass; a big readout stands apart, with a line on both sides. A readout whose read gives nil or raises is hidden and the rest
-- close up. When they don't all fit, they drop from the right. Each one is
-- read again on its events, a burst folded into one read, and the strip is
-- laid out again only when a readout's width or shown state moved.
--------------------------------------------------------------------------------

local ADDON, ns = ...

local Readouts = ns.NewModule("Readouts")
local Theme, Glass, L = ns.Theme, ns.Glass, ns.L
local Z = Theme.sizes

--- The translation of `key` with the values put in, as L.Format does, but
--- every value taken as words, so a number can come painted:
--- Readouts.Format("%d to craft", Theme.Paint("text", 6)).
function Readouts.Format(key, ...)
    local text = L[key]:gsub("%%%%", "\001"):gsub("(%%%d*%$?)d", "%1s"):gsub("\001", "%%%%")
    local values = { ... }
    for i = 1, select("#", ...) do values[i] = tostring(values[i]) end
    return L.Format(text, unpack(values, 1, select("#", ...)))
end

--- `text` with its first number painted in `colorKey` (white when nil):
--- "1 job" with the 1 white.
function Readouts.Number(text, colorKey)
    if type(text) ~= "string" then return text end
    return (text:gsub("%d+", function(digits) return Theme.Paint(colorKey or "text", digits) end, 1))
end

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
--- Each group after the first takes `dividerWidth` before its first
--- readout, the first `firstPad` (dividerWidth when not given). Keeps them
--- in order and stops at the first that doesn't fit. Returns the kept keys.
function Readouts.Layout(items, room, dividerWidth, firstPad)
    local kept, used, lastGroup = {}, 0, nil
    for _, item in ipairs(items) do
        local pad = lastGroup == nil and (firstPad or dividerWidth) or dividerWidth
        local need = item.width + ((item.group ~= lastGroup) and pad or 0)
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

-- Has the player switched this readout off in Settings?
local function SwitchedOff(key)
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

--- How far a big readout's words are lifted: the difference in where the
--- two sizes' letters sit when each is centered (the line the letters
--- stand on lies about 0.29 of a size below the middle).
function Readouts.Lift()
    return (Z.fontBig - Z.font) * 0.29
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
    -- Under the mouse the glass lightens, down to the dark line; the XP
    -- line below stays as it is.
    local hover = widget:CreateTexture(nil, "BACKGROUND")
    hover:SetPoint("TOPLEFT", widget, "TOPLEFT", 0, 0)
    hover:SetPoint("BOTTOMRIGHT", widget, "BOTTOMRIGHT", 0, Z.bar - Z.barBody)
    Glass.Fill(hover, "barHover")
    hover:Hide()
    widget.hover = hover
    -- A big readout's words are lifted to sit on the same line as the
    -- rest: centered alone, the bigger letters would sit lower.
    local text = Glass.Text(widget, def.big and Z.fontBig or Z.font, "barWords")
    text:SetPoint("LEFT", widget, "LEFT", Z.readoutPad, def.big and Readouts.Lift() or 0)
    widget.text = text
    -- The rest of a big readout's words, at the bar's size (placed in Read,
    -- after the big words' width is known).
    local tail = Glass.Text(widget, Z.font, "barWords")
    tail:Hide()
    widget.tail = tail
    -- A soft dark shadow under the words, as the mockups draw them.
    for _, fs in ipairs({ text, tail }) do
        fs:SetShadowColor(Glass.Color("textShadow"))
        fs:SetShadowOffset(0, -Glass.Px(widget, 2))
    end
    widget:SetScript("OnEnter", function(self)
        self.hover:Show()
        -- A number that moves with the clock is read afresh.
        local d = Readouts.defs[self.key]
        if d and d.clock then Readouts:Refresh(self.key) end
        ShowTip(self)
    end)
    widget:SetScript("OnLeave", function(self)
        self.hover:Hide()
        HideTip(self)
    end)
    widget:SetScript("OnClick", function(self, button)
        local d = Readouts.defs[self.key]
        if d and d.click then pcall(d.click, button) end
        -- The click may have opened or closed its window.
        Readouts:CheckOpenSoon()
    end)
    widget:Hide()
    Readouts.widgets[key] = widget
    return widget
end

-- The line between two groups: cut into the glass, dark over light.
local function Divider(i)
    local line = Readouts.dividers[i]
    if line then return line end
    line = Glass.Etch(ns.Bar.strip, true)
    line:SetHeight(Z.divider)
    Readouts.dividers[i] = line
    return line
end

--- Places the shown readouts and the lines before their groups.
function Readouts:Relayout()
    local strip = ns.Bar and ns.Bar.strip
    if not strip then return end
    self.layouts = self.layouts + 1
    -- A big readout (gold today) stands apart: a line on both sides.
    local items = {}
    for _, def in ipairs(self.list) do
        local s = state[def.key]
        if s and s.wanted then
            local group = def.big and (def.group .. ":" .. def.key) or def.group
            items[#items + 1] = { key = def.key, group = group, width = s.width }
        end
    end
    local kept = Readouts.Layout(items, Room(), Z.groupPad, Z.stripLead)
    local keep = {}
    for _, key in ipairs(kept) do keep[key] = true end

    local x, lastGroup, lines = 0, nil, 0
    for _, item in ipairs(items) do
        if keep[item.key] then
            if lastGroup == nil then
                x = x + Z.stripLead
                lastGroup = item.group
            elseif item.group ~= lastGroup then
                lines = lines + 1
                local line = Divider(lines)
                line:ClearAllPoints()
                line:SetPoint("TOPLEFT", strip, "TOPLEFT", x + Z.dividerLead, -Z.dividerTop)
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
    local text, tail
    if not SwitchedOff(def.key) then
        local ok, value, rest = pcall(def.read)
        if ok and type(value) == "string" and value ~= "" then
            text = value
            if type(rest) == "string" and rest ~= "" then tail = rest end
        end
    end
    local widget = text and Widget(def.key)
    local width = 0
    if text and widget then
        widget.text:SetText(text)
        local words = widget.text:GetStringWidth() or 0
        widget.tail:SetText(tail or "")
        widget.tail:SetShown(tail ~= nil)
        if tail then
            widget.tail:ClearAllPoints()
            local gap = Z.readoutGap + (tonumber(def.tailRoom) or 0)
            widget.tail:SetPoint("LEFT", widget, "LEFT", Z.readoutPad + words + gap, 0)
            words = words + gap + (widget.tail:GetStringWidth() or 0)
        end
        widget.words = words
        -- Rounded up to whole screen pixels, so edges stay sharp.
        local px = Glass.Pixel(widget)
        width = math.ceil((words + 2 * Z.readoutPad) / px) * px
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
    -- One switched off is only put away, which reads nothing: no wait.
    if def.calm and InFight() and not SwitchedOff(def.key) then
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
    self:CheckOpen(key)
end

--- Reads every readout again, then lays the strip out once.
function Readouts:RefreshAll()
    if Hidden() then return end
    behind = false
    for _, def in ipairs(self.list) do
        if not Wait(def) then Read(def) end
    end
    self:Relayout()
    self:CheckOpen()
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
    -- One that shows for the first time may have its window open.
    self:CheckOpen()
end

-- One waiting name and one function a readout, kept: bag, loot and money
-- events ask many times over.
local soon = {}
function Readouts:RefreshSoon(key)
    local job = soon[key]
    if not job then
        job = { name = "readout:" .. key, run = function() Readouts:Refresh(key) end }
        soon[key] = job
    end
    ns.Coalesce(job.name, 0.25, job.run)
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

--- The open look, while the window a readout opens is shown: its words
--- stay as they are, with a short gold line under them.
function Readouts:SetOn(key, on)
    local widget = Widget(key)
    if not widget then return end
    on = on and true or false
    if on and not widget.openLine then
        local line = widget:CreateTexture(nil, "ARTWORK", nil, 1)
        Glass.Horizontal(line, "goldLight", "goldDeep")
        line:SetPoint("TOPLEFT", widget, "TOPLEFT", Z.readoutPad, -Z.openLineTop)
        line:SetHeight(Glass.Px(widget, 2))
        widget.openLine = line
    end
    if widget.openLine then
        local px = Glass.Pixel(widget)
        widget.openLine:SetWidth(math.max(px, math.floor((widget.words or 0) / px + 0.5) * px))
        widget.openLine:SetShown(on)
    end
    widget.open = on
end

-- The frames whose showing and hiding we hear, once each.
local heard = setmetatable({}, { __mode = "k" })

-- The windows a readout opens: a frame, a list of frames, or nil.
local function Windows(def)
    if type(def.window) ~= "function" then return nil end
    local ok, value = pcall(def.window)
    if not ok or type(value) ~= "table" then return nil end
    if type(value.IsVisible) == "function" then return { value } end
    return value
end

local function Shown(frame)
    local ok, shown = pcall(frame.IsVisible, frame)
    return ok and shown == true
end

--- Is a readout's window shown? Hears that window from now on, so its
--- closing by its own close takes the line away too.
local function IsOpen(def)
    local frames = Windows(def)
    if not frames then return false end
    local open = false
    for _, frame in ipairs(frames) do
        if type(frame) == "table" and type(frame.IsVisible) == "function" then
            if not heard[frame] and type(frame.HookScript) == "function" then
                heard[frame] = true
                pcall(frame.HookScript, frame, "OnShow", function() Readouts:CheckOpenSoon() end)
                pcall(frame.HookScript, frame, "OnHide", function() Readouts:CheckOpenSoon() end)
            end
            if Shown(frame) then open = true end
        end
    end
    return open
end

--- Puts the gold line under each shown readout whose window is open (one
--- readout's, or all of them).
function Readouts:CheckOpen(key)
    for _, def in ipairs(self.list) do
        if def.window and (key == nil or def.key == key) then
            local s = state[def.key]
            local widget = self.widgets[def.key]
            if s and s.wanted and widget then
                local open = IsOpen(def)
                if open ~= (widget.open or false) or (open and widget.openLine and widget.openWords ~= widget.words) then
                    self:SetOn(def.key, open)
                    widget.openWords = widget.words
                end
                -- Its window shows: what it counts has been looked at.
                if open and def.seen then pcall(def.seen) end
            end
        end
    end
end

function Readouts:CheckOpenSoon()
    ns.Coalesce("readouts:open", 0.05, function() Readouts:CheckOpen() end)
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
