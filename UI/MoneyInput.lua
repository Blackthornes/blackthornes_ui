--------------------------------------------------------------------------------
-- UI/MoneyInput.lua: Glass.MoneyInput, three typing boxes for gold, silver
-- and copper, each beside the game's own coin (mockup 12's Price Each:).
--
--   local money = Glass.MoneyInput(parent)
--   money:SetCopper(348)        -- 0 / 3 / 48
--   money:GetCopper()           -- 348
--   money.OnChange = function(copper) end    -- the player typed
--   money.OnEnter = function() end           -- Enter in any box
--------------------------------------------------------------------------------

local _, ns = ...
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S

local PARTS = {
    { key = "gold", width = S(90), letters = 7, scale = 10000 },
    { key = "silver", width = S(76), letters = 2, scale = 100 },
    { key = "copper", width = S(76), letters = 2, scale = 1 },
}

function Glass.MoneyInput(parent)
    local money = CreateFrame("Frame", nil, parent)
    money:SetHeight(Z.input)
    money.boxes = {}

    local x = 0
    for i, part in ipairs(PARTS) do
        local box = Glass.Input(money, { width = part.width, numeric = true })
        box:SetPoint("LEFT", money, "LEFT", x, 0)
        box:SetJustifyH("RIGHT")
        box:SetMaxLetters(part.letters)
        box.part = part
        local coin = money:CreateTexture(nil, "ARTWORK")
        coin:SetSize(S(26), S(26))
        coin:SetTexture(Glass.CoinTexture(part.key))
        coin:SetPoint("LEFT", box, "RIGHT", S(8), 0)
        box.coin = coin
        x = x + part.width + S(8) + S(26) + S(14)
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
    end
    money:SetWidth(x - S(14))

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

    --- Blank boxes (no price known).
    function money:Clear()
        for _, box in ipairs(self.boxes) do box:SetText("") end
    end

    function money:ClearFocus()
        for _, box in ipairs(self.boxes) do box:ClearFocus() end
    end

    return money
end
