-- Blackthornes UI -- Locale/ruRU.lua
-- Русский (Russian): the words players see, on a ruRU client.
--
-- Each line is the English key (exactly as the code writes it) and its
-- translation. A key with no line here shows in English. The Russian speaks to the player as "ты" where it must, and uses the game's own Russian words.
-- A line may name its values by place ("%2$s ... %1$s") where its word
-- order needs it; L.Format puts them in order. tools/check_locale.py lists
-- keys with no line here and lines no longer used.

local _, ns = ...
local L = ns.L

local ok, locale = pcall(function() return GetLocale() end)
if not (ok and locale == "ruRU") then return end

-- The bar
L["%s an hour"] = "%s в час"
L["Level %d in %s"] = "Уровень %d через %s"
L["%dh %02dm"] = "%dч %02dм"
L["%dm"] = "%dм"
L["%s today"] = "%s сегодня"
L["%d to craft"] = "создать: %d"
L["%d sold"] = "продано: %d"
L["1 upgrade"] = "1 улучшение"
L["%d upgrades"] = "Улучшений: %d"
L["Pet: %s"] = "Питомец: %s"
L["1 job"] = "1 дело"
L["%d jobs"] = "Дел: %d"

-- The emblem menu
L["Settings"] = "Настройки"
