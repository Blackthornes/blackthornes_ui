--------------------------------------------------------------------------------
-- UI/MoneyInput.lua: Glass.MoneyInput, three typing boxes for gold, silver
-- and copper, each beside its coin (our own, as money words draw them).
--
--   local money = Glass.MoneyInput(parent)
--   money:SetCopper(348)        -- 0 / 3 / 48
--   money:GetCopper()           -- 348
--   money.OnChange = function(copper) end    -- the player typed
--   money.OnEnter = function() end           -- Enter in any box
--
-- opts (all optional): box (each box's width), height, coin (the coin's
-- size), coinGap (from a box to its coin), step (from one box to the next),
-- size (the font) and pad (the room inside each end of a box), for the
-- Sell tab's one strip.
--------------------------------------------------------------------------------

local _, ns = ...
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S

-- Room past the numbers for the typing cursor. The game keeps some of a box
-- for it, and cuts the first number off when the numbers fill the rest.
local CURSOR = S(14)
local PAD = S(16)       -- the room inside each end of a box, when not given

local PARTS = {
    { key = "gold", width = S(90), letters = 7, scale = 10000 },
    { key = "silver", width = S(76), letters = 2, scale = 100 },
    { key = "copper", width = S(76), letters = 2, scale = 1 },
}

function Glass.MoneyInput(parent, opts)
    opts = opts or {}
    local money = CreateFrame("Frame", nil, parent)
    money:SetHeight(opts.height or Z.input)
    money.boxes = {}

    local pad = opts.pad or PAD
    local coinSize, coinGap = opts.coin or S(26), opts.coinGap or S(8)
    -- From a coin to the next box.
    local after = opts.step and opts.box and (opts.step - opts.box - coinGap - coinSize) or S(14)
    for i, part in ipairs(PARTS) do
        local width = opts.box or part.width
        local box = Glass.Input(money, { width = width, numeric = true, size = opts.size, height = opts.height,
            pad = pad })
        box:SetJustifyH("RIGHT")
        box:SetMaxLetters(part.letters)
        box.part = part
        local coin = money:CreateTexture(nil, "ARTWORK")
        coin:SetSize(coinSize, coinSize)
        coin:SetTexture(Glass.CoinArt(part.key))
        coin:SetPoint("LEFT", box, "RIGHT", coinGap, 0)
        box.coin = coin
        money.boxes[i] = box
        money[part.key] = box

        box:SetScript("OnTextChanged", function(_, byPlayer)
            if byPlayer and money.OnChange then
                local ok, err = pcall(money.OnChange, money:GetCopper())
                if not ok then ns.Print(tostring(err)) end
            end
        end)
        box:SetScript("OnTabPressed", function(self)
            self:ClearFocus()
            local nextBox = money.boxes[i % #PARTS + 1]
            nextBox:SetFocus()
        end)
        box:SetScript("OnEnterPressed", function(self)
            self:ClearFocus()
            if money.OnEnter then pcall(money.OnEnter) end
        end)
        -- The keyboard in a box picks its numbers, so typing replaces them.
        -- A full box (24 silver) takes no more, and seemed stuck.
        box:HookScript("OnEditFocusGained", function(self) self:HighlightText() end)
        box:HookScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
    end

    -- The widest number in the boxes' font, as this client draws it; never
    -- under the game font's own (0.65 of its size), for a font not in yet.
    local size = opts.size or Z.fontButton
    local measure = Glass.Text(money, size, "text")
    measure:Hide()
    local function NumberWidth()
        local widest = size * 0.65
        for n = 0, 9 do
            measure:SetText(tostring(n))
            widest = math.max(widest, measure:GetStringWidth() or 0)
        end
        return widest
    end

    --- Lays the boxes left to right; `small` narrows the silver and copper
    --- boxes to their two numbers and the cursor when room is short, and
    --- `tight` also halves the room inside each end and between a coin and
    --- the next box. Sets the width.
    function money:Lay(small, tight)
        local x = 0
        local ends, between = tight and pad / 2 or pad, tight and after / 2 or after
        local least = small and 2 * NumberWidth() + 2 * ends + CURSOR
        for _, box in ipairs(self.boxes) do
            local full = (opts.box or box.part.width) - 2 * (pad - ends)
            local width = (small and box.part.letters <= 2) and math.min(full, least) or full
            box:SetTextInsets(ends, ends, 0, 0)
            box:SetWidth(width)
            box:ClearAllPoints()
            box:SetPoint("LEFT", self, "LEFT", x, 0)
            self:SetWidth(x + width + coinGap + coinSize)
            x = x + width + coinGap + coinSize + between
        end
        return self:GetWidth()
    end
    money:Lay()

    function money:SetCopper(copper)
        copper = math.max(0, math.floor(tonumber(copper) or 0))
        local gold = math.floor(copper / 10000)
        local silver = math.floor((copper % 10000) / 100)
        local rest = copper % 100
        self.gold:SetText(tostring(gold))
        self.silver:SetText(tostring(silver))
        self.copper:SetText(tostring(rest))
    end

    function money:GetCopper()
        local total = 0
        for _, box in ipairs(self.boxes) do
            total = total + (tonumber(box:GetText()) or 0) * box.part.scale
        end
        return total
    end

    --- The numbers in red: more than the player has.
    function money:SetBad(bad)
        bad = bad and true or false
        if self.bad == bad then return end
        self.bad = bad
        for _, box in ipairs(self.boxes) do box:SetTextColor(Theme.Unpack(bad and "bad" or "text")) end
    end

    --- Blank boxes (no price known).
    function money:Clear()
        for _, box in ipairs(self.boxes) do box:SetText("") end
    end

    --- Is the keyboard in one of the boxes?
    function money:HasFocus()
        for _, box in ipairs(self.boxes) do
            if box:HasFocus() then return true end
        end
        return false
    end

    function money:ClearFocus()
        for _, box in ipairs(self.boxes) do box:ClearFocus() end
    end

    return money
end
