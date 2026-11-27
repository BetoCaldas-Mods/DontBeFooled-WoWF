local ADDON, ns = ...

-- Who can craft what: the recipes each character of a realm knows, as recorded by Sources/Known.lua.
-- chars = { [characterName] = { faction = "Alliance"|"Horde"|nil, spells = { [spellID] = true } } }. Pure: no WoW API.
local Known = {}
ns.Known = Known

local function knows(char, spellID)
	return type(char) == "table" and type(char.spells) == "table" and char.spells[spellID] == true
end

-- "player" when the current character knows one of spellIDs, else "alt" when another character of the same faction
-- (or one recorded without a faction) does and countAlts is on; nil otherwise. Also returns the spell ID found.
function Known.Crafter(chars, current, faction, spellIDs, countAlts)
	if type(chars) ~= "table" then return nil end
	for _, id in ipairs(spellIDs or {}) do
		if knows(chars[current], id) then return "player", id end
	end
	if not countAlts then return nil end
	for _, id in ipairs(spellIDs or {}) do
		for name, char in pairs(chars) do
			if name ~= current and knows(char, id) and (char.faction == nil or char.faction == faction) then
				return "alt", id
			end
		end
	end
	return nil
end

-- { [craftedItemID] = { spellID, ... } } (spell IDs sorted) from the recipe data of the given professions.
function Known.OutputIndex(recipeData, professions)
	local index = {}
	for _, p in ipairs(professions or {}) do
		for spellID, entry in pairs(recipeData[p.key] or {}) do
			if entry.o then
				index[entry.o] = index[entry.o] or {}
				table.insert(index[entry.o], spellID)
			end
		end
	end
	for _, list in pairs(index) do table.sort(list) end
	return index
end
