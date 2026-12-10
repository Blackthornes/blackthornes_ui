-- Blackthornes UI -- Locale/zhCN.lua
-- 简体中文 (Simplified Chinese): the words players see, on a zhCN client.
--
-- Each line is the English key (exactly as the code writes it) and its
-- translation. A key with no line here shows in English. The Chinese uses the game's own words.
-- A line may name its values by place ("%2$s ... %1$s") where its word
-- order needs it; L.Format puts them in order. tools/check_locale.py lists
-- keys with no line here and lines no longer used.

local _, ns = ...
local L = ns.L

local ok, locale = pcall(function() return GetLocale() end)
if not (ok and locale == "zhCN") then return end

-- The bar
L["%s an hour"] = "每小时 %s"
L["Level %d in %s"] = "%2$s 后升到 %1$d 级"
L["%dh %02dm"] = "%d小时 %02d分"
L["%dm"] = "%d分"
L["%s today"] = "今天 %s"
L["%d to craft"] = "待制作 %d 个"
L["%d sold"] = "卖出 %d 件"
L["1 upgrade"] = "1个升级"
L["%d upgrades"] = "%d个升级"
L["Pet: %s"] = "宠物：%s"
L["1 job"] = "1 项待办"
L["%d jobs"] = "%d 项待办"

-- The emblem menu
L["Settings"] = "设置"
