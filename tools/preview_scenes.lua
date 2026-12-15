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
            row:SetPoint("TOPLEFT", panel, "TOPLEFT", Theme.sizes.popPad, y)
            row:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -Theme.sizes.popPad, y)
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
        fold:SetPoint("RIGHT", close, "LEFT", -S(16), 0)
        local emblem = Glass.Emblem(UIParent)
        emblem:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
        box:GetScript("OnEditFocusGained")(box)
    end,
}

-- Made-up sisters with mockup 10's numbers, and the game's buffs and
-- minimap where that picture has them.
local function Words() return setmetatable({}, { __index = function(_, k) return k end }) end
local function Sisters(env)
    env.class, env.xp, env.xpMax = "WARRIOR", 90, 1000
    _G.GetXPExhaustion = function() return 65 end
    local k = K(env)
    env.GameFrame("BuffFrame", 3050 / k, env.SCREEN_H - 110 / k, 310 / k, 110 / k)
    env.GameFrame("MinimapCluster", 3400 / k, env.SCREEN_H - 480 / k, 440 / k, 480 / k)
    -- The game's empty widget holder at the top center, as in game.
    env.GameFrame("UIWidgetTopCenterContainerFrame", env.SCREEN_W / 2 - 0.5, env.SCREEN_H - 16, 1, 1)
    _G.BlackthornesFarmer = {
        L = Words(), db = {},
        TrackerUI = { PerHour = function() return 193000 end },
        XP = { Summary = function() return { level = 24, cap = 60, toLevel = 3840 } end },
    }
    _G.BlackthornesTS = {
        L = Words(),
        GoldGoal = { Total = function() return 1590000, 3 end, Today = function() return 100000 end },
        Queue = { Count = function() return 4 end },
    }
    _G.BlackthornesEquipment = {
        L = Words(),
        UI = { ReadBags = function() return { [5] = { { link = "chest", where = "bags" } } } end },
    }
    _G.BlackthornesButler = {
        L = Words(),
        Jobs = { Read = function() return { { name = "A" }, { name = "B" } } end, Ignored = function() return false end },
    }
    _G.BlackthornesMinimap = { entries = {
        farmer = { key = "farmer", order = 0, name = "Blackthornes Farmer", icon = "Interface\\Icons\\INV_Misc_Bag_10" },
        tradeskills = { key = "tradeskills", order = 1, name = "Blackthornes Tradeskills", icon = "Interface\\Icons\\INV_Misc_Note_01" },
        equipment = { key = "equipment", order = 2, name = "Blackthornes Equipment", icon = "Interface\\Icons\\INV_Chest_Plate01" },
        pets = { key = "pets", order = 3, name = "Blackthornes Pets", icon = "Interface\\Icons\\Ability_Hunter_BeastCall" },
        butler = { key = "butler", order = 4, name = "Blackthornes Butler", icon = "Interface\\Icons\\INV_Misc_Key_03" },
    } }
end

local function LoadBar(env)
    local ns = env.Load(nil, { before = function() Sisters(env) end })
    ns.Sold:Add(3)
    ns.Readouts:RefreshAll()
    env.RunTimers(1)
    return ns
end

-- The bar along the top, as in mockup 10, with Kills & Loot's readout lit.
scenes.bar = {
    mockup = "10-glass-gold-world.png",
    crop = { 0, 0, 3100, 110 },
    stack = true,
    background = "01-bar-closed.png",
    backgroundTop = 58,
    build = function(env)
        local ns = LoadBar(env)
        ns.Readouts:SetOn("farmer.hour", true)
    end,
}

-- The bar's new look (2026-12-15), with the new mockup's numbers: run with
-- --mockups set to the bui-look-ideas mockups. Its world is that mockup's
-- own with the old bar painted out as the mockup did
-- (Docs/renders/bui-look-build/bar-bg.png in the project files).
scenes.barlook = {
    mockup = "../bui-look-ideas/1-bar.png",
    crop = { 0, 0, 3300, 80 },
    stack = true,
    background = "../../renders/bui-look-build/bar-bg.png",
    build = function(env)
        local ns = env.Load(nil, { before = function()
            Sisters(env)
            -- The mockup's parts sit on its whole 3150 pixel bar; ours on
            -- the bar less its fading end, so they are scaled to land on
            -- the same pixels.
            local scale = 3150 / (3150 - 220)
            env.xp, env.xpMax = math.floor(43 * scale + 0.5), 1000
            _G.GetXPExhaustion = function() return math.floor(441 * scale + 0.5) end
            _G.BlackthornesFarmer.TrackerUI.PerHour = function() return nil end
            _G.BlackthornesFarmer.XP.Summary = function()
                return { level = 51, cap = 60, toLevel = 15 * 3600 + 7 * 60, readyXP = math.floor(69 * scale + 0.5) }
            end
            _G.BlackthornesTS.GoldGoal = { Total = function() return 1880000, 3 end, Today = function() return 250000 end }
            _G.BlackthornesTS.Queue = { Count = function() return 6 end }
            _G.BlackthornesEquipment = nil
        end })
        ns.Sold:Add(17)
        local k = K(env)
        ns.Bar.frame:ClearAllPoints()
        ns.Bar.frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
        ns.Bar.frame:SetWidth(3150 / k)
        -- Kills & Loot's panel is open.
        local panel = CreateFrame("Frame", nil, UIParent)
        panel:Show()
        _G.BlackthornesFarmer.TrackerUI.frame = panel
        ns.XPLine:Update()
        ns.Readouts:RefreshAll()
        env.RunTimers(1)
    end,
}

-- The same bar over a night scene from the game (pass --night PATH), where
-- dark glass on a dark world must still read as glass.
scenes.barnight = {
    night = true,
    crop = { 0, 0, 3100, 110 },
    build = scenes.bar.build,
}

-- The bar unlocked (Unlock Bar on), as in the Unlock Bar mockup's first
-- picture: the gold line round it, the lock gem and the grip.
scenes.barunlocked = {
    mockup = "../bui-unlock-bar/1-settings-and-unlocked-bar.png",
    crop = { 0, 0, 3100, 110 },
    stack = true,
    background = "01-bar-closed.png",
    backgroundTop = 58,
    build = function(env)
        local ns = LoadBar(env)
        ns.Bar:SetUnlocked(true)
    end,
}

-- The emblem menu open, as in mockup 03.
scenes.menu = {
    mockup = "03-menu.png",
    crop = { 0, 0, 1300, 700 },
    background = "01-bar-closed.png",
    backgroundTop = 58,
    build = function(env)
        local ns = LoadBar(env)
        local emblem = ns.Bar.emblem
        emblem:GetScript("OnClick")(emblem, "LeftButton")
        local row = ns.Menu.rows[1]
        if row and row:GetScript("OnEnter") then row:GetScript("OnEnter")(row) end
    end,
}

return scenes
