--------------------------------------------------------------------------------
-- Duration: a short time for the bar, "1h 04m", or "12m" under an hour,
-- with the hour and minute marks from the locale.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

--- Seconds as "1h 04m" or "12m" (rounded to the minute, at least one), or
--- nil for no time, no time left, or a value that can't be read.
function ns.Duration(seconds)
    local ok, minutes = pcall(function()
        if type(seconds) ~= "number" or seconds ~= seconds or seconds <= 0 then return nil end
        return math.max(1, math.floor(seconds / 60 + 0.5))
    end)
    if not ok or not minutes then return nil end
    if minutes < 60 then return L.Format("%dm", minutes) end
    return L.Format("%dh %02dm", math.floor(minutes / 60), minutes % 60)
end
