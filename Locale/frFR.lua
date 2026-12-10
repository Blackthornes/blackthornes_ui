-- Blackthornes UI -- Locale/frFR.lua
-- Français (French): the words players see, on a frFR client.
--
-- Each line is the English key (exactly as the code writes it) and its
-- translation. A key with no line here shows in English. The French speaks to the player as "tu" where it must, and uses the game's own French words.
-- A line may name its values by place ("%2$s ... %1$s") where its word
-- order needs it; L.Format puts them in order. tools/check_locale.py lists
-- keys with no line here and lines no longer used.

local _, ns = ...
local L = ns.L

local ok, locale = pcall(function() return GetLocale() end)
if not (ok and locale == "frFR") then return end

-- The bar
L["%s an hour"] = "%s par heure"
L["Level %d in %s"] = "Niveau %d dans %s"
L["%dh %02dm"] = "%dh %02dmin"
L["%dm"] = "%dmin"
L["%s today"] = "%s aujourd'hui"
L["%d to craft"] = "%d à fabriquer"
L["%d sold"] = "%d vendus"
L["1 upgrade"] = "1 amélioration"
L["%d upgrades"] = "%d améliorations"
L["Pet: %s"] = "Familier : %s"
L["1 job"] = "1 tâche"
L["%d jobs"] = "%d tâches"

-- The emblem menu
L["Settings"] = "Réglages"

-- Settings
L["Show the Bar:"] = "Afficher la barre :"
L["Kills & Loot:"] = "Victimes et butin :"
L["Rankings:"] = "Classement :"
L["Grind to 60:"] = "Grind jusqu'au 60 :"
L["Goblin Gold:"] = "Or gobelin :"
L["Craft Queue:"] = "File de fabrication :"
L["Sales:"] = "Ventes :"
L["My Gear:"] = "Mon équipement :"
L["Pet:"] = "Familier :"
L["Butler:"] = "Butler :"
L["Use the Game's Auction House:"] = "Utiliser l'hôtel des ventes du jeu :"
