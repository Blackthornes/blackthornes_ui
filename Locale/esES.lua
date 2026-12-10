-- Blackthornes UI -- Locale/esES.lua
-- Español (Spanish): the words players see, on a esES client.
--
-- Each line is the English key (exactly as the code writes it) and its
-- translation. A key with no line here shows in English. The Spanish speaks to the player as "tú" where it must, and uses the game's own Spanish words.
-- A line may name its values by place ("%2$s ... %1$s") where its word
-- order needs it; L.Format puts them in order. tools/check_locale.py lists
-- keys with no line here and lines no longer used.

local _, ns = ...
local L = ns.L

local ok, locale = pcall(function() return GetLocale() end)
if not (ok and locale == "esES") then return end

-- The bar
L["%s an hour"] = "%s por hora"
L["Level %d in %s"] = "Nivel %d en %s"
L["%dh %02dm"] = "%dh %02dm"
L["%dm"] = "%dm"
L["%s today"] = "%s hoy"
L["%d to craft"] = "%d por fabricar"
L["%d sold"] = "%d vendidos"
L["1 upgrade"] = "1 mejora"
L["%d upgrades"] = "%d mejoras"
L["Pet: %s"] = "Mascota: %s"
L["1 job"] = "1 tarea"
L["%d jobs"] = "%d tareas"

-- The emblem menu
L["Settings"] = "Ajustes"

-- Settings
L["Show the Bar:"] = "Mostrar la barra:"
L["Kills & Loot:"] = "Muertes y botín:"
L["Rankings:"] = "Clasificación:"
L["Grind to 60:"] = "Grindeo hasta 60:"
L["Goblin Gold:"] = "Oro goblin:"
L["Craft Queue:"] = "Cola de fabricación:"
L["Sales:"] = "Ventas:"
L["My Gear:"] = "Mi equipo:"
L["Pet:"] = "Mascota:"
L["Butler:"] = "Butler:"
L["Use the Game's Auction House:"] = "Usar la casa de subastas del juego:"
