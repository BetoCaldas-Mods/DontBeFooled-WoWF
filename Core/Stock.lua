local ADDON, ns = ...

-- What each character of a realm owns, as recorded by Sources/Stock.lua. Pure: no WoW API.
-- chars = { [characterName] = { bags = {[itemID] = n}, bank = {...}, mail = {...}, seen = time } }
local Stock = {}
ns.Stock = Stock

local PLACES = { "bags", "bank", "mail" }

local function onCharacter(char, itemID)
	local n = 0
	for _, place in ipairs(PLACES) do
		local items = char[place]
		if type(items) == "table" and type(items[itemID]) == "number" then n = n + items[itemID] end
	end
	return n
end

-- total, on the current character, on the realm's other characters
function Stock.Count(chars, current, itemID)
	local player, alts = 0, 0
	for name, char in pairs(chars or {}) do
		if type(char) == "table" then
			local n = onCharacter(char, itemID)
			if name == current then player = player + n else alts = alts + n end
		end
	end
	return player + alts, player, alts
end

-- Turns a list of {itemID, count} pairs into {[itemID] = total}.
function Stock.Tally(pairsList)
	local out = {}
	for _, p in ipairs(pairsList) do
		if type(p[1]) == "number" and type(p[2]) == "number" and p[2] > 0 then
			out[p[1]] = (out[p[1]] or 0) + p[2]
		end
	end
	return out
end
