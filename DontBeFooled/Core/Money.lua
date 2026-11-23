local ADDON, ns = ...

-- Money formatting. Pure: no WoW API.
local Money = {}
ns.Money = Money

local GOLD, SILVER, COPPER = "ffd700", "c7c7cf", "eda55f"

local function split(copper)
	copper = math.floor((copper or 0) + 0.5)
	local g = math.floor(copper / 10000)
	local s = math.floor((copper % 10000) / 100)
	local c = copper % 100
	return g, s, c
end

local function build(copper, wrap)
	local g, s, c = split(copper)
	local parts = {}
	if g > 0 then parts[#parts + 1] = wrap(g, "g", GOLD) end
	if s > 0 then parts[#parts + 1] = wrap(s, "s", SILVER) end
	if c > 0 or #parts == 0 then parts[#parts + 1] = wrap(c, "c", COPPER) end
	return table.concat(parts, " ")
end

-- 594 -> "5s 94c"; empty units are dropped; 0 -> "0c".
function Money.Format(copper)
	return build(copper, function(n, unit) return n .. unit end)
end

-- Same as Format, with the game's coin colors.
function Money.FormatColored(copper)
	return build(copper, function(n, unit, color) return "|cff" .. color .. n .. unit .. "|r" end)
end
