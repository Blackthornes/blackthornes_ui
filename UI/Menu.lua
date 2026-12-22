--------------------------------------------------------------------------------
-- Menu: the emblem's menu. One row per loaded Blackthornes addon (from the
-- shared minimap list, _G.BlackthornesMinimap.entries, read only), in its
-- order, with its icon and name; Settings last. Hovering a row opens a
-- flyout of that addon's windows (ns.Read.<Name>:Windows()). Clicks do what
-- the minimap menu does: left opens the addon, right its settings, middle
-- its middle-click. Escape or a click elsewhere closes it.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local Menu = ns.NewModule("Menu")
local Theme, Glass, Read = ns.Theme, ns.Glass, ns.Read
local Z = Theme.sizes

-- The read file for each addon's key in the shared list.
local READ_FOR = {
    farmer = "Farmer", tradeskills = "Tradeskills", equipment = "Equipment",
    pets = "Pets", butler = "Butler",
}

Menu.rows = {}
Menu.flyoutRows = {}

local function Entries()
    local list = {}
    local ok = pcall(function()
        local hub = _G.BlackthornesMinimap
        if type(hub) ~= "table" or type(hub.entries) ~= "table" then return end
        for key, entry in pairs(hub.entries) do
            if type(entry) == "table" then list[#list + 1] = { key = key, entry = entry } end
        end
    end)
    if not ok then return {} end
    table.sort(list, function(a, b)
        local oa, ob = tonumber(a.entry.order) or 99, tonumber(b.entry.order) or 99
        if oa ~= ob then return oa < ob end
        return tostring(a.key) < tostring(b.key)
    end)
    return list
end

-- "Blackthornes Farmer" reads as "Farmer" here, under the emblem.
local function ShortName(entry)
    local name = type(entry.name) == "string" and entry.name or ""
    return (name:gsub("^Blackthornes%s+", ""))
end

local function Windows(key)
    local reader = Read[READ_FOR[key] or ""]
    if not reader then return {} end
    local ok, list = pcall(reader.Windows, reader)
    return ok and type(list) == "table" and list or {}
end

local function MakeRow(parent, index, withArrow)
    local row = Glass.Row(parent, index, { height = Z.menuRow })
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(Z.menuIcon, Z.menuIcon)
    icon:SetPoint("LEFT", row, "LEFT", Z.rowPad, 0)
    row.icon = icon
    local text = Glass.Text(row, Z.fontMenu, "text")
    row.text = text
    if withArrow then
        local arrow = row:CreateTexture(nil, "ARTWORK")
        arrow:SetSize(Z.menuArrow, Z.menuArrow)
        arrow:SetPoint("RIGHT", row, "RIGHT", -Z.rowPad, 0)
        Glass.Art(arrow, "arrow_right", "accent")
        row.arrow = arrow
    end
    return row
end

-- Rows keep in from the rim, so a picked row's gold edge never lies on it.
local function Place(rows, parent, count)
    local pad = Z.popPad
    local y = pad
    for i = 1, count do
        local row = rows[i]
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", parent, "TOPLEFT", pad, -y)
        row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -pad, -y)
        row:SetIndex(i)
        row:Show()
        y = y + Z.menuRow + (row.gapAfter or 0)
    end
    for i = count + 1, #rows do rows[i]:Hide() end
    return y + pad
end

function Menu:Build()
    if self.frame then return self.frame end
    local frame = Glass.Panel(rawget(_G, "UIParent"), { squareTop = true, name = "BlackthornesUIMenu", strata = "HIGH" })
    frame:SetWidth(Z.menuWidth + 2 * Z.popPad)
    frame:EnableMouse(true)
    frame:Hide()
    frame:SetScript("OnHide", function() Menu:Closed() end)
    self.frame = frame
    local special = rawget(_G, "UISpecialFrames")
    if type(special) == "table" then table.insert(special, "BlackthornesUIMenu") end

    local flyout = Glass.Panel(frame, { name = "BlackthornesUIMenuFlyout", strata = "HIGH" })
    flyout:SetWidth(Z.flyoutWidth + 2 * Z.popPad)
    flyout:EnableMouse(true)
    flyout:Hide()
    self.flyout = flyout

    -- The separator before Settings: a line cut into the glass.
    self.sep = Glass.Etch(frame)

    self:Place()
    return frame
end

--- Hangs the menu under the bar, or stands it on the bar when the player
--- left the bar in the lower half of the screen.
function Menu:Place()
    local bar, frame = ns.Bar and ns.Bar.frame, self.frame
    if not (bar and frame) then return end
    self.up = ns.Bar.Low and ns.Bar.Low() or false
    frame:ClearAllPoints()
    if self.up then
        frame:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 0)
    else
        frame:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, 0)
    end
end

function Menu:Closed()
    if self.flyout then self.flyout:Hide() end
    for _, row in ipairs(self.rows) do row:SetPicked(false) end
    local emblem = ns.Bar and ns.Bar.emblem
    if emblem and emblem.SetLit then emblem:SetLit(false) end
end

--- Would the flyout run off the screen on the menu's right, and fit on its
--- left? (A short bar the player put by the right edge.)
function Menu:FlyoutLeft(rim)
    local screen = rawget(_G, "UIParent")
    local left, right = self.frame:GetLeft(), self.frame:GetRight()
    local width = (self.flyout:GetWidth() or 0) - rim
    if not (screen and left and right) then return false end
    -- The menu's own units: the screen's width at its scale.
    local wide = (screen:GetWidth() or 0) * (screen:GetEffectiveScale() or 1) / (self.frame:GetEffectiveScale() or 1)
    return right + width > wide and left - width >= 0
end

function Menu:ShowFlyout(row)
    for _, other in ipairs(self.rows) do other:SetPicked(other == row and row.windows ~= nil) end
    local list = row.windows
    if not list or #list == 0 then
        self.flyout:Hide()
        return
    end
    for i, window in ipairs(list) do
        local fr = self.flyoutRows[i] or MakeRow(self.flyout, i)
        self.flyoutRows[i] = fr
        fr.text:ClearAllPoints()
        fr.text:SetPoint("LEFT", fr, "LEFT", Z.rowPad, 0)
        fr.text:SetText(window.label)
        fr.icon:Hide()
        fr.open = window.open
        fr:SetScript("OnClick", function(self)
            Menu:Close()
            Read.Run(self.open)
        end)
    end
    local height = Place(self.flyoutRows, self.flyout, #list)
    self.flyout:SetHeight(height)
    self.flyout:ClearAllPoints()
    -- Beside the menu, its first row level with the row it opened from.
    -- Over a low bar it grows upward from the row. Level with the bar, its
    -- top corners are square, as the menu's are. Its left rim lies on the
    -- menu's right one, so the two share one gold line with no gap.
    -- With no room for it on the right, it opens on the menu's left.
    local pad, rim = Z.popPad, Glass.Px(self.frame, 2)
    local edge, y = self.up and "BOTTOM" or "TOP", self.up and -pad or pad
    if self:FlyoutLeft(rim) then
        self.flyout:SetPoint(edge .. "RIGHT", row, edge .. "LEFT", rim - pad, y)
    else
        self.flyout:SetPoint(edge .. "LEFT", row, edge .. "RIGHT", pad - rim, y)
    end
    self.flyout:SetSquareTop(not self.up and row == self.rows[1])
    self.flyout:Show()
end

function Menu:Fill()
    local entries = Entries()
    local count = 0
    local function Row(withArrow)
        count = count + 1
        local row = self.rows[count]
        if not row then
            row = MakeRow(self.frame, count, true)
            self.rows[count] = row
        end
        row.gapAfter = nil
        if row.arrow then row.arrow:SetShown(withArrow and true or false) end
        return row
    end
    for _, item in ipairs(entries) do
        local entry = item.entry
        local row = Row(true)
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", row.icon, "RIGHT", Z.rowPad / 2, 0)
        row.text:SetText(ShortName(entry))
        row.icon:SetTexture(entry.icon)
        row.icon:Show()
        local windows = Windows(item.key)
        row.windows = #windows > 0 and windows or nil
        if row.arrow then row.arrow:SetShown(row.windows ~= nil) end
        row:SetScript("OnClick", function(_, button)
            Menu:Close()
            if button == "RightButton" then
                Read.Run(entry.settings)
            elseif button == "MiddleButton" then
                Read.Run(entry.middle or entry.open)
            else
                Read.Run(entry.open)
            end
        end)
        row:SetScript("OnEnter", function(self)
            self:SetHover(true)
            Menu:ShowFlyout(self)
        end)
    end
    if count > 0 then self.rows[count].gapAfter = Z.menuGap end

    local settings = Row(false)
    settings.text:ClearAllPoints()
    settings.text:SetPoint("LEFT", settings, "LEFT", Z.rowPad, 0)
    settings.text:SetText(L["Settings"])
    settings.icon:Hide()
    settings.windows = nil
    settings:SetScript("OnClick", function()
        Menu:Close()
        if ns.Settings and ns.Settings.Open then pcall(ns.Settings.Open, ns.Settings) end
    end)
    settings:SetScript("OnEnter", function(self)
        self:SetHover(true)
        Menu:ShowFlyout(self)
    end)

    local height = Place(self.rows, self.frame, count)
    self.frame:SetHeight(height)
    self.sep:ClearAllPoints()
    if count > 1 then
        local y = height - Z.popPad - Z.menuRow - Z.menuGap / 2 - self.sep:GetHeight() / 2
        self.sep:SetPoint("TOPLEFT", self.frame, "TOPLEFT", Z.popPad, -y)
        self.sep:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -Z.popPad, -y)
        self.sep:Show()
    else
        self.sep:Hide()
    end
end

function Menu:Open()
    self:Build()
    self:Fill()
    self:Place()
    self.frame:Show()
    local emblem = ns.Bar and ns.Bar.emblem
    if emblem and emblem.SetLit then emblem:SetLit(true) end
end

function Menu:Close()
    if self.frame then self.frame:Hide() end
end

function Menu:Toggle()
    if self.frame and self.frame:IsShown() then self:Close() else self:Open() end
end

function Menu:OnLogin()
    local emblem = ns.Bar and ns.Bar.emblem
    if emblem then
        emblem:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        emblem:SetScript("OnClick", function() Menu:Toggle() end)
    end
    -- A click anywhere else closes it.
    ns.RegisterEvent("GLOBAL_MOUSE_DOWN", function()
        local frame = Menu.frame
        if not (frame and frame:IsShown()) then return end
        local over = frame:IsMouseOver() or (Menu.flyout and Menu.flyout:IsMouseOver())
            or (emblem and emblem:IsMouseOver())
        if not over then Menu:Close() end
    end)
end
