--------------------------------------------------------------------------------
-- TopEdge: where along the top of the screen the bar may sit.
--
-- The bar fits around the game's frames at the top edge (the buffs, the
-- minimap, a player frame moved up there in Edit Mode). It only reads where
-- they are; it never moves, shows or hides one.
--------------------------------------------------------------------------------

local _, ns = ...

local TopEdge = {}
ns.TopEdge = TopEdge

TopEdge.GAP = 8          -- game units kept clear on each side of a frame
TopEdge.MIN_WIDTH = 200  -- narrower than this, the bar waits out of sight
TopEdge.MIN_SIZE = 4     -- a frame smaller than this across or tall is an empty holder

-- The game's frames that can sit along the top edge.
TopEdge.FRAMES = {
    "BuffFrame",
    "DebuffFrame",
    "MinimapCluster",
    "PlayerFrame",
    "TargetFrame",
    "UIWidgetTopCenterContainerFrame",
    "UIWidgetPowerBarContainerFrame",
}

--- The widest stretch of [0, screenWidth] that no blocker covers, each
--- blocker widened by `gap` on both sides. The leftmost wins a tie. Returns
--- left, right, or nil when the widest is narrower than `minWidth`.
function TopEdge.FreeStretch(screenWidth, blockers, gap, minWidth)
    gap = gap or 0
    local spans = {}
    for _, b in ipairs(blockers or {}) do
        local l, r = tonumber(b.left), tonumber(b.right)
        if l and r and r > l then
            spans[#spans + 1] = { math.max(0, l - gap), math.min(screenWidth, r + gap) }
        end
    end
    table.sort(spans, function(a, b) return a[1] < b[1] end)

    local bestL, bestR
    local cursor = 0
    local function Offer(l, r)
        if r - l > (bestR and bestR - bestL or 0) then bestL, bestR = l, r end
    end
    for _, span in ipairs(spans) do
        if span[1] > cursor then Offer(cursor, span[1]) end
        if span[2] > cursor then cursor = span[2] end
    end
    if screenWidth > cursor then Offer(cursor, screenWidth) end

    if not bestL or bestR - bestL < (minWidth or 0) then return nil end
    return bestL, bestR
end

-- One frame's left and right in UIParent's units, and its top, or nil when
-- it is hidden or smaller than MIN_SIZE (an empty holder).
local function Read(frame, parentScale)
    if not frame.IsVisible(frame) then return nil end
    local left, bottom, width, height = frame:GetRect()
    if not (left and bottom and width and height) then return nil end
    if width < TopEdge.MIN_SIZE or height < TopEdge.MIN_SIZE then return nil end
    local scale = frame:GetEffectiveScale() / parentScale
    return left * scale, (left + width) * scale, (bottom + height) * scale
end

-- The shown buttons of a frame that lists them (the buff frame's
-- auraFrames): true and their left, right and top together, or true alone
-- when none is shown. False when a button can't be read.
local function ReadButtons(list, parentScale)
    local left, right, top
    for _, button in ipairs(list) do
        if type(button) ~= "table" then return false end
        local ok, l, r, t = pcall(Read, button, parentScale)
        if not ok then return false end
        if l then
            left = left and math.min(left, l) or l
            right = right and math.max(right, r) or r
            top = top and math.max(top, t) or t
        end
    end
    return true, left, right, top
end

-- Where one of the game's frames covers the top edge, or nil. A widget
-- holder showing no widgets covers nothing; a buff frame covers only the
-- buffs it shows.
local function Place(frame, parentScale)
    if not frame.IsVisible(frame) then return nil end
    local count = frame.numWidgetsShowing
    if type(count) == "number" and count <= 0 then return nil end
    local list = frame.auraFrames
    if type(list) == "table" then
        local readable, left, right, top = ReadButtons(list, parentScale)
        if readable then return left, right, top end
    end
    return Read(frame, parentScale)
end

--- The game frames shown at the top edge: each one whose top is within
--- `band` of the screen's top, as { name, left, right } in UIParent units.
--- A frame that can't be read is left out.
function TopEdge.Blockers(band)
    local list = {}
    local parent = rawget(_G, "UIParent")
    if not parent then return list end
    local okTop, screenTop = pcall(parent.GetTop, parent)
    local okScale, parentScale = pcall(parent.GetEffectiveScale, parent)
    if not okTop or type(screenTop) ~= "number" then return list end
    if not okScale or type(parentScale) ~= "number" or parentScale <= 0 then parentScale = 1 end
    for _, name in ipairs(TopEdge.FRAMES) do
        local frame = rawget(_G, name)
        if type(frame) == "table" then
            local ok, left, right, top = pcall(Place, frame, parentScale)
            if ok and left and top >= screenTop - band then
                list[#list + 1] = { name = name, left = left, right = right }
            end
        end
    end
    return list
end
