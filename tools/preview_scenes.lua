-- Scenes for tools/preview.py: each opens one screen in the fake game with
-- made-up numbers, as the mockups show it.
--
--   build(env)   loads the addon and opens the screen
--   mockup       the mockup file it is compared with
--   crop         { x0, y0, x1, y1 } in mockup pixels for the side by side
--   background   a mockup that shows the same world with no glass on it,
--                used as the world behind ours (backgroundTop: rows at the
--                top hidden under the old bar, mirrored from below)
--   clear        when there is no such mockup: boxes of the mockup's own
--                panels, taken out of the background before ours is drawn

local scenes = {}

local function K(env) return env.PHYSICAL_H / env.SCREEN_H end

-- The glass pieces on their own, where mockup 10's drop-down sits.
scenes.kit = {
    mockup = "10-glass-gold-world.png",
    crop = { 0, 0, 900, 1060 },
    background = "01-bar-closed.png",
    backgroundTop = 58,
    build = function(env)
        local ns = env.Load()
        local Glass, Theme = ns.Glass, ns.Theme
        local S = Theme.S
        local panel = Glass.Panel(UIParent, { squareTop = true, radius = S(8) })
        panel:SetPoint("TOPLEFT", UIParent, "TOPLEFT", S(60), -S(56))
        panel:SetSize(S(700), S(960))
        local title = Glass.Text(panel, S(36), "text")
        title:SetPoint("TOPLEFT", panel, "TOPLEFT", S(22), -S(20))
        title:SetText(Glass.Coins(193000) .. " " .. Theme.Paint("muted", "an hour"))
        local y = -S(344)
        local rows = { "This Session", "Bloodfury Windcaller", "Worth per kill", "Rank", "Waiting on", "World drops, level 24" }
        for i, words in ipairs(rows) do
            local row = Glass.Row(panel, i, { height = S(42) })
            row:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, y)
            row:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, y)
            local text = Glass.Text(row, S(21), i == 2 and "accentHi" or "text")
            text:SetPoint("LEFT", row, "LEFT", S(22), 0)
            text:SetText(words)
            if i == 2 then row:SetPicked(true) end
            y = y - S(42)
        end
        local a = Glass.Button(panel, "Zone Board", { height = S(38), size = S(20) })
        a:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -S(300), -S(286))
        local main = Glass.Button(panel, "Buy Now", { main = true })
        main:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", S(22), S(40))
        main:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -S(22), S(40))
        local box = Glass.Input(panel, { icon = "magnifier" })
        box:SetPoint("TOPLEFT", panel, "TOPLEFT", S(22), -S(700))
        box:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -S(22), -S(700))
        box:SetText("copper")
        local close = Glass.Gem(panel, "close")
        close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -S(18), -S(100))
        local fold = Glass.Gem(panel, "fold")
        fold:SetPoint("RIGHT", close, "LEFT", -S(10), 0)
        local emblem = Glass.Emblem(UIParent)
        emblem:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
        box:GetScript("OnEditFocusGained")(box)
    end,
}

return scenes
