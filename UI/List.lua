--------------------------------------------------------------------------------
-- UI/List.lua: Glass.List, a scrolled list of glass rows with column
-- headings that sort, for the auction house.
--
-- Only as many row frames as fit are made, and only as there are rows of
-- data for them; scrolling hands them other data
-- and redraws those rows, never the whole list on a timer. The scroll bar is
-- drawn by hand (the game's Slider runs backward), in a lane of its own at
-- the right while there is something to scroll: the rows stop short of it,
-- the whole lane is a grab, the thumb drags and the track pages. No
-- animation on rows.
--
--   local list = Glass.List(parent, {
--       columns = { { key = "name", label = "Item", sort = true },          -- no width: takes the rest
--                                       (columns before it stand from the left)
--                   { key = "count", label = "Count", width = S(110), align = "RIGHT", sort = true } },
--       icon = true,            -- each row has an item icon at its left
--                                  (iconSize, iconLeft, iconGap: its size, its
--                                  left and the room after it; headingAtName:
--                                  the first heading over the names)
--       rowHeight = Z.row,
--       fill = function(row, data) row.cells.name:SetText(...) end,
--       onClick = function(row, data, mouse) end,
--       onEnter = function(row, data) end, onLeave = function(row, data) end,
--       onScrollEnd = function() end,   -- the last rows came into view
--   })
--   list:SetData(rows)  list:Refresh()  list:SetPicked(fn)  list:SetEmpty(text)
--   list:SetSort(key, reverse)  list.OnSort = function(key, reverse) end
--   list:ShowColumn(key, shown)   -- a hidden column takes no room
--
-- More opts: noHeading, fontSize, rowInset (rows stand in from both sides),
-- rowOpts (handed to Glass.Row: noBand, noLine), make(row, list) (adds parts
-- to each row as it is made). A column's `y` lifts its cell off the middle.
-- heightOf(data, width): each row as tall as it says (rowHeight is then the
-- shortest), for rows whose words wrap. clip: the last row is cut at the
-- list's foot rather than left out, so it shows there is more. thinBar: a
-- narrow scroll bar over the rows' empty right ends, taking no width.
--------------------------------------------------------------------------------

local _, ns = ...
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S

local WHEEL_ROWS = 3

-- Rows of their own heights, or cut at the foot: laid out one by one.
local function Variable(list)
    return list.opts.heightOf ~= nil or list.opts.clip == true
end

local function BodyHeight(list)
    return math.max(0, (list:GetHeight() or 0) - list.headingHeight)
end

-- The width a row has now: the list's, less its insets and the scroll bar.
-- A thin bar (opts.thinBar): drawn over the rows' right ends, as narrow as
-- the mockup's, in a lane still wide enough to grab.
local THIN_WIDTH, THIN_LANE = S(8), S(16)

local function RowWidth(list)
    local inset = list.opts.rowInset or 0
    return math.max(0, (list:GetWidth() or 0) - 2 * inset - (list.barRoom or 0))
end

-- A row's height, asked once for each time the list is drawn: how far it
-- scrolls, where its rows stand and its scroll bar all go by it.
local function HeightOf(list, item)
    local fn = list.opts.heightOf
    if not fn or item == nil then return list.rowHeight end
    local width, kept = RowWidth(list), list.heights
    if kept and kept.width == width and kept[item] then return kept[item] end
    local ok, height = pcall(fn, item, width)
    if not (ok and type(height) == "number" and height > 0) then height = list.rowHeight end
    if kept then
        if kept.width ~= width then
            kept = { width = width }
            list.heights = kept
        end
        kept[item] = height
    end
    return height
end

-- The furthest the list scrolls: from there to the end, every row is
-- whole.
local function MostOffset(list)
    if not Variable(list) then return math.max(0, #list.data - list.visible) end
    local room, used = BodyHeight(list), 0
    for i = #list.data, 1, -1 do
        used = used + HeightOf(list, list.data[i])
        if used > room + 0.001 then return i end
    end
    return 0
end

local function ClampOffset(list, offset)
    local most = MostOffset(list)
    return math.max(0, math.min(most, math.floor(offset + 0.5)))
end

-- Where each column sits: the one with no width takes what is left. The
-- same table is given until the list's width, the scroll bar's lane or the
-- columns shown change, so a row laid out from it need not be laid again.
local function Columns(list)
    local width = list:GetWidth() or 0
    if list.spots and list.spotsWidth == width and list.spotsRoom == list.barRoom then return list.spots end
    local right = width - Z.rowPad - (list.barRoom or 0)
    local spots = {}
    -- The column with no width takes what is left. Fixed columns after it
    -- stand from the right edge, and any before it from the left edge.
    local flex
    for i, col in ipairs(list.columns) do
        if not col.width then flex = i break end
    end
    local left = Z.rowPad
    for i = #list.columns, 1, -1 do
        local col = list.columns[i]
        if col.width and not (flex and i < flex) then
            local width = col.hidden and 0 or col.width
            spots[i] = { left = right - width, right = right }
            right = right - width
        end
    end
    for i, col in ipairs(list.columns) do
        if col.width and flex and i < flex then
            local width = col.hidden and 0 or col.width
            spots[i] = { left = left, right = left + width }
            left = left + width
        end
    end
    for i, col in ipairs(list.columns) do
        if not col.width then
            spots[i] = { left = left, right = right - Z.rowPad }
        end
    end
    list.spots, list.spotsWidth, list.spotsRoom = spots, width, list.barRoom
    return spots
end

-- Where the first column's words start in a row with an icon.
local function NameLeft(list)
    local o = list.opts
    return (o.iconLeft or Z.rowPad) + (o.iconSize or Z.icon) + (o.iconGap or S(14))
end

local function LayoutCells(list, row)
    local spots = Columns(list)
    if row.spots == spots then return end
    row.spots = spots
    for i, col in ipairs(list.columns) do
        local cell = row.cells[col.key]
        local spot = spots[i]
        cell:ClearAllPoints()
        local left = spot.left
        if i == 1 and row.icon then left = NameLeft(list) end
        local y = row.cellY and row.cellY[col.key] or col.y or 0
        cell:SetPoint("LEFT", row, "LEFT", left, y)
        cell:SetPoint("RIGHT", row, "LEFT", spot.right, y)
        cell:SetShown(not col.hidden)
    end
end

-- A row across the body, short of the scroll bar's lane while it shows.
local function AnchorRow(list, row)
    local inset = list.opts.rowInset or 0
    local y, right = -(row.top or (row.slot - 1) * list.rowHeight), -(inset + (list.barRoom or 0))
    if row.anchorY == y and row.anchorRight == right then return end
    row.anchorY, row.anchorRight = y, right
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", list.body, "TOPLEFT", inset, y)
    row:SetPoint("TOPRIGHT", list.body, "TOPRIGHT", right, y)
end

-- What every row hears, shared by all of them (row.owner is its list).
local function RowClick(self, mouse)
    local fn = self.owner.opts.onClick
    if self.data and fn then
        local ok, err = pcall(fn, self, self.data, mouse)
        if not ok then ns.Print(tostring(err)) end
    end
end

local function RowEnter(self)
    local fn = self.owner.opts.onEnter
    if self.data and fn then pcall(fn, self, self.data) end
end

local function RowLeave(self)
    local fn = self.owner.opts.onLeave
    if fn then pcall(fn, self, self.data) end
end

local function RowWheel(self, delta) self.owner:Scroll(-delta * WHEEL_ROWS) end

local function MakeRow(list, index)
    local rowOpts = { height = list.rowHeight }
    for k, v in pairs(list.opts.rowOpts or {}) do rowOpts[k] = v end
    local row = Glass.Row(list.body, index, rowOpts)
    row.slot = index
    AnchorRow(list, row)
    if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp", "RightButtonUp") end

    if list.opts.icon then
        local size = list.opts.iconSize or Z.icon
        local holder = CreateFrame("Frame", nil, row)
        holder:SetSize(size, size)
        holder:SetPoint("LEFT", row, "LEFT", list.opts.iconLeft or Z.rowPad, 0)
        local icon = holder:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", holder, "TOPLEFT", Glass.Pixel(holder), -Glass.Pixel(holder))
        icon:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -Glass.Pixel(holder), Glass.Pixel(holder))
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        -- A faint edge; row.iconEdge:SetQuality(q) colors it for Uncommon and up.
        row.iconEdge = Glass.IconEdges(holder)
        row.icon, row.iconHolder = icon, holder
    end

    row.cells = {}
    for _, col in ipairs(list.columns) do
        local cell = Glass.Text(row, list.opts.fontSize or Z.fontRow, "text")
        cell:SetJustifyH(col.align or "LEFT")
        cell:SetWordWrap(true)
        row.cells[col.key] = cell
    end
    LayoutCells(list, row)
    row.owner = list
    if list.opts.make then list.opts.make(row, list) end

    row:SetScript("OnClick", RowClick)
    row:HookScript("OnEnter", RowEnter)
    row:HookScript("OnLeave", RowLeave)
    row:EnableMouseWheel(not list.passWheel)
    row:SetScript("OnMouseWheel", RowWheel)
    row:Hide()
    return row
end

-- How many rows the list can show. Rows of their own heights: enough of
-- the shortest to fill the list, and one more to be cut at the foot.
local function RowRoom(list)
    local height = BodyHeight(list)
    if Variable(list) then return math.ceil(height / list.rowHeight - 0.001) + 1 end
    return math.max(0, math.floor(height / list.rowHeight + 0.001))
end

-- Rows are made as there is something to show in them: a list with three
-- items has three, however tall it is.
local function Fit(list)
    local room = RowRoom(list)
    if not Variable(list) then list.visible = room end
    for i = #list.rows + 1, math.min(room, #list.data) do
        list.rows[i] = MakeRow(list, i)
    end
    for _, row in ipairs(list.rows) do LayoutCells(list, row) end
end

-- Gives the scroll bar its lane, or the rows the whole width back.
local function SetBarRoom(list, room)
    if list.barRoom == room then return end
    list.barRoom = room
    for _, row in ipairs(list.rows) do
        AnchorRow(list, row)
        LayoutCells(list, row)
    end
end

local function DrawBar(list)
    local bar, thumb = list.bar, list.thumb
    local total = #list.data
    local most = MostOffset(list)
    if most <= 0 or list.visible == 0 then
        bar:Hide()
        SetBarRoom(list, 0)
        return
    end
    bar:Show()
    -- A thin bar sits over the rows' empty right ends; the rows keep their width.
    SetBarRoom(list, list.opts.thinBar and 0 or Z.scrollLane)
    local track = bar:GetHeight() or 0
    local size = math.min(track, math.max(S(60), track * list.visible / total))
    local room = track - size
    thumb:SetHeight(size)
    thumb:ClearAllPoints()
    local y = -(most > 0 and room * list.offset / most or 0)
    thumb:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, y)
    thumb:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, y)
end

-- Every list made, so the wheel can be let through them all at once.
local lists = setmetatable({}, { __mode = "k" })

--- While the mouse wheel has a job (Tradeskills' "Mouse Wheel"), every list
--- lets the turn through to it; their bars still drag.
function Glass.PassWheels(on)
    for list in pairs(lists) do list:PassWheel(on) end
end

-- The functions every list has, shared by all of them.
local Methods = {}

--- Lets every wheel turn through (on) or scrolls with it again.
function Methods:PassWheel(on)
    on = on and true or false
    if (self.passWheel or false) == on then return end
    self.passWheel = on
    self.body:EnableMouseWheel(not on)
    self.bar:EnableMouseWheel(not on)
    self.thumb:EnableMouseWheel(not on)
    for _, row in ipairs(self.rows) do row:EnableMouseWheel(not on) end
end
function Methods:SetData(data)
    self.data = type(data) == "table" and data or {}
    -- (Rows of their own heights are measured once, in Refresh.)
    if not Variable(self) then self.offset = ClampOffset(self, self.offset) end
    self.endAskedAt = nil
    self:Refresh()
end

--- Back to the top (a new search).
function Methods:ScrollToTop()
    self.offset = 0
    self:Refresh()
end

function Methods:ScrollTo(offset)
    local clamped = ClampOffset(self, offset)
    if clamped == self.offset then return end
    self.offset = clamped
    self:Refresh()
end

function Methods:Scroll(rows)
    self:ScrollTo(self.offset + rows)
end

--- Lifts one row's cell off the middle (or back with y 0), for a row
--- whose second line is empty.
function Methods:SetCellY(row, key, y)
    row.cellY = row.cellY or {}
    if row.cellY[key] == y then return end
    row.cellY[key] = y
    row.spots = nil
    LayoutCells(self, row)
end

function Methods:SetPicked(fn)
    self.pickedFn = fn
    self:Refresh()
end

function Methods:SetEmpty(text)
    self.emptyText = text
    self:Refresh()
end

function Methods:SetSort(key, reverse)
    self.sortKey, self.sortReverse = key, reverse and true or false
    if not self.headings then return end
    for colKey, button in pairs(self.headings) do
        local on = colKey == key
        button.arrow:SetShown(on and self.sortReverse)
        button.arrow:SetTexCoord(0, 1, 1, 0)
        button.under:SetShown(on)
        button.text:SetTextColor(Theme.Unpack(on and "accentHi" or "label"))
    end
    self:LayoutHeadings()
end

--- Shows or hides one column; a hidden one takes no room.
function Methods:ShowColumn(key, shown)
    local changed = false
    for _, col in ipairs(self.columns) do
        if col.key == key and (not col.hidden) ~= (shown and true or false) then
            col.hidden = not shown
            changed = true
        end
    end
    if not changed then return end
    self.spots = nil
    for _, row in ipairs(self.rows) do LayoutCells(self, row) end
    self:Refresh()
end

local function LayoutHeading(list, col, button, spot)
    button:ClearAllPoints()
    button:SetPoint("LEFT", list.heading, "LEFT", spot.left, 0)
    button:SetWidth(math.max(1, spot.right - spot.left))
    button.arrow:ClearAllPoints()
    button.text:ClearAllPoints()
    button.text:SetPoint("LEFT", button, "LEFT", 0, 0)
    local textWidth = button.text:GetStringWidth() or 0
    button.textWidth = textWidth
    local under = button.under
    under:ClearAllPoints()
    under:SetWidth(math.max(1, math.min(textWidth, spot.right - spot.left)))
    local foot = -(Z.fontHeading / 2 + S(6))
    if (col.align or "LEFT") == "RIGHT" then
        -- The arrow follows the word: the word stands in for it.
        local room = button.arrow:IsShown() and (S(16) + S(8)) or 0
        button.text:SetPoint("RIGHT", button, "RIGHT", -room, 0)
        button.arrow:SetPoint("RIGHT", button, "RIGHT", 0, 0)
        under:SetPoint("TOPRIGHT", button, "RIGHT", -room, foot)
    else
        button.text:SetPoint("RIGHT", button, "RIGHT", 0, 0)
        button.arrow:SetPoint("LEFT", button, "LEFT", textWidth + S(8), 0)
        under:SetPoint("TOPLEFT", button, "LEFT", 0, foot)
    end
end

function Methods:LayoutHeadings()
    if not self.headings then return end
    local spots = Columns(self)
    for i, col in ipairs(self.columns) do
        local button = self.headings[col.key]
        local spot = spots[i]
        -- headingAtName: the first heading stands over the names, past
        -- the icons.
        if i == 1 and self.opts.icon and self.opts.headingAtName then
            spot = { left = NameLeft(self), right = spot.right }
        end
        button:SetShown(not col.hidden)
        -- Laid again only when its spot, its words, its arrow or the scale
        -- changed, or when its words had no width yet.
        local arrowUp, scale, words = button.arrow:IsShown(), button:GetEffectiveScale(), button.text:GetText()
        if button.left ~= spot.left or button.right ~= spot.right or button.arrowUp ~= arrowUp
            or button.scale ~= scale or button.words ~= words or button.textWidth == 0 then
            button.left, button.right, button.arrowUp, button.scale = spot.left, spot.right, arrowUp, scale
            button.words = words
            LayoutHeading(self, col, button, spot)
        end
    end
end

-- One row: its data, how it reads, and shown.
local function Draw(self, row, item, index)
    row.data = item
    row:SetIndex(index)
    row:SetPicked(self.pickedFn and self.pickedFn(item) or false)
    if self.opts.fill then
        local ok, err = pcall(self.opts.fill, row, item)
        if not ok then ns.Debug(tostring(err)) end
    end
    row:Show()
end

-- Rows of their own heights, top down; the last one cut at the foot
-- when the list clips. Counts the rows shown whole.
local function Stack(self)
    local data, room = self.data, BodyHeight(self)
    local y, whole, stop = 0, 0, false
    for i, row in ipairs(self.rows) do
        local item = not stop and data[self.offset + i] or nil
        local height = item ~= nil and HeightOf(self, item) or 0
        local fits = item ~= nil and (self.opts.clip and y < room - 0.001 or y + height <= room + 0.001)
        if fits then
            row:SetHeight(height)
            row.top = y
            AnchorRow(self, row)
            Draw(self, row, item, self.offset + i)
            if y + height <= room + 0.001 then whole = whole + 1 end
            y = y + height
        else
            stop = true
            row.data = nil
            row:Hide()
        end
    end
    self.visible = whole
end

--- The width a row has now, the one heightOf is asked with.
function Methods:RowWidth() return RowWidth(self) end

--- Redraws the rows in view, from the data.
function Methods:Refresh()
    local data = self.data
    if Variable(self) then
        self.heights = {}
        -- The list may have grown since its rows were made.
        if #self.rows < math.min(RowRoom(self), #data) then Fit(self) end
        self.offset = ClampOffset(self, self.offset)
        Stack(self)
        local room = self.barRoom
        DrawBar(self)
        -- The scroll bar came or went: the rows' widths, so their
        -- heights, changed.
        if self.barRoom ~= room then
            self.offset = ClampOffset(self, self.offset)
            Stack(self)
            DrawBar(self)
        end
        self.heights = nil
    else
        if #self.rows < math.min(self.visible, #data) then Fit(self) end
        for i, row in ipairs(self.rows) do
            local item = (i <= self.visible) and data[self.offset + i] or nil
            if item then
                Draw(self, row, item, self.offset + i)
            else
                row.data = nil
                row:Hide()
            end
        end
        DrawBar(self)
    end
    self.empty:SetText(self.emptyText or "")
    self.empty:SetShown(#data == 0 and (self.emptyText or "") ~= "")
    self:LayoutHeadings()
    if #data > 0 and self.offset + self.visible >= #data and self.endAskedAt ~= #data then
        self.endAskedAt = #data
        if self.opts.onScrollEnd then pcall(self.opts.onScrollEnd) end
    end
end

--- Builds a list on `parent`; anchor and size it like any frame.
function Glass.List(parent, opts)
    opts = opts or {}
    local list = CreateFrame("Frame", nil, parent)
    list.opts = opts
    list.columns = opts.columns or {}
    list.rowHeight = opts.rowHeight or Z.row
    list.data = {}
    list.rows = {}
    list.offset = 0
    list.visible = 0
    -- The scroll bar's lane, while it shows (SetBarRoom).
    list.barRoom = 0

    -- Headings.
    list.headingHeight = opts.noHeading and 0 or Z.heading
    if not opts.noHeading then
        local heading = Glass.Heading(list)
        heading:SetPoint("TOPLEFT", list, "TOPLEFT", 0, 0)
        heading:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, 0)
        list.heading = heading
        list.headings = {}
        for _, col in ipairs(list.columns) do
            local button = CreateFrame("Button", nil, heading)
            button:SetHeight(Z.heading)
            local text = Glass.Text(button, Z.fontHeading, "label")
            text:SetJustifyH(col.align or "LEFT")
            text:SetText(col.label or "")
            text:SetPoint("LEFT", button, "LEFT", 0, 0)
            text:SetPoint("RIGHT", button, "RIGHT", 0, 0)
            button.text = text
            -- The heading the list is sorted by is gold with a short gold
            -- line under its word; the arrow shows only when it runs
            -- backward.
            local under = button:CreateTexture(nil, "ARTWORK")
            Glass.Fill(under, "accent")
            under:SetHeight(Glass.Px(button, 2))
            under:Hide()
            button.under = under
            local arrow = button:CreateTexture(nil, "ARTWORK")
            arrow:SetSize(S(16), S(16))
            Glass.Art(arrow, "arrow_up", "accentHi")
            arrow:Hide()
            button.arrow = arrow
            button.col = col
            if col.sort then
                button:SetScript("OnClick", function()
                    local reverse = false
                    if list.sortKey == col.key then reverse = not list.sortReverse end
                    list:SetSort(col.key, reverse)
                    if list.OnSort then
                        local ok, err = pcall(list.OnSort, col.key, reverse)
                        if not ok then ns.Print(tostring(err)) end
                    end
                end)
            end
            list.headings[col.key] = button
        end
    end

    local body = CreateFrame("Frame", nil, list)
    body:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -list.headingHeight)
    body:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", 0, 0)
    if opts.clip and type(body.SetClipsChildren) == "function" then
        pcall(body.SetClipsChildren, body, true)
    end
    body:EnableMouseWheel(true)
    body:SetScript("OnMouseWheel", function(_, delta) list:Scroll(-delta * WHEEL_ROWS) end)
    list.body = body

    local empty = Glass.Text(body, Z.fontRow, "muted")
    empty:SetPoint("TOPLEFT", body, "TOPLEFT", Z.rowPad, -S(24))
    empty:SetPoint("TOPRIGHT", body, "TOPRIGHT", -Z.rowPad, -S(24))
    empty:SetWordWrap(true)
    empty:Hide()
    list.empty = empty

    -- The hand-drawn scroll bar, in its own lane at the right.
    local thin = opts.thinBar == true
    local barWidth = thin and THIN_WIDTH or Z.scrollWidth
    local bar = CreateFrame("Frame", nil, list)
    bar:SetWidth(thin and THIN_LANE or Z.scrollLane)
    bar:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, -(list.headingHeight + S(6)))
    bar:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", 0, S(6))
    bar:EnableMouse(true)
    bar:EnableMouseWheel(true)
    bar:SetScript("OnMouseWheel", function(_, delta) list:Scroll(-delta * WHEEL_ROWS) end)
    local groove = CreateFrame("Frame", nil, bar)
    groove:SetWidth(barWidth)
    groove:SetPoint("TOP", bar, "TOP", 0, 0)
    groove:SetPoint("BOTTOM", bar, "BOTTOM", 0, 0)
    groove.glass = Glass.RoundRect(groove, { radius = barWidth / 2, top = "scrollTrack", bottom = "scrollTrack", edge = false })
    bar.groove = groove

    -- The thumb is the lane's whole width to grab; the part you see is the
    -- groove's width, lit under the mouse and while dragged.
    local thumb = CreateFrame("Button", nil, bar)
    thumb:SetFrameLevel((bar:GetFrameLevel() or 0) + 2)
    local face = CreateFrame("Frame", nil, thumb)
    face:SetWidth(barWidth)
    face:SetPoint("TOP", thumb, "TOP", 0, 0)
    face:SetPoint("BOTTOM", thumb, "BOTTOM", 0, 0)
    face.glass = Glass.RoundRect(face, { radius = barWidth / 2, top = "scrollThumb", bottom = "scrollThumb", edge = false })
    thumb.face = face
    thumb.lit = false
    local function Light(on)
        thumb.lit = on and true or false
        local key = on and "scrollThumbHover" or "scrollThumb"
        face.glass:SetBody(key, key)
    end
    thumb:SetScript("OnEnter", function() Light(true) end)
    thumb:SetScript("OnLeave", function(self) if not self.dragFrom then Light(false) end end)
    thumb:SetScript("OnMouseDown", function(self)
        local _, y = GetCursorPosition()
        self.dragFrom, self.dragOffset = y / (self:GetEffectiveScale() or 1), list.offset
        Light(true)
        self:SetScript("OnUpdate", function(me)
            local _, now = GetCursorPosition()
            now = now / (me:GetEffectiveScale() or 1)
            local track = (bar:GetHeight() or 1) - (me:GetHeight() or 0)
            local most = MostOffset(list)
            if track <= 0 or most <= 0 then return end
            local offset = me.dragOffset + (me.dragFrom - now) / track * most
            list:ScrollTo(offset)
        end)
    end)
    thumb:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil)
        self.dragFrom = nil
        Light(self:IsMouseOver())
    end)
    thumb:EnableMouseWheel(true)
    thumb:SetScript("OnMouseWheel", function(_, delta) list:Scroll(-delta * WHEEL_ROWS) end)

    -- A click on the track above or below the thumb goes a page that way.
    bar:SetScript("OnMouseDown", function(self)
        local _, y = GetCursorPosition()
        y = y / (self:GetEffectiveScale() or 1)
        local top, bottom = thumb:GetTop(), thumb:GetBottom()
        if not (top and bottom) then return end
        local page = math.max(1, list.visible)
        if y > top then
            list:Scroll(-page)
        elseif y < bottom then
            list:Scroll(page)
        end
    end)
    bar:Hide()
    list.bar, list.thumb = bar, thumb

    list:SetScript("OnSizeChanged", function(self)
        Fit(self)
        self:Refresh()
    end)

    lists[list] = true
    for name, fn in pairs(Methods) do list[name] = fn end
    return list
end
