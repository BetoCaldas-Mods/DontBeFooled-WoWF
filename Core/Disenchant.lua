local ADDON, ns = ...

-- Who on the account can disenchant an item. Pure: no WoW API.
-- An item can be disenchanted when it is a weapon or armor of uncommon (green), rare or epic quality and the
-- character has the Enchanting rank its item level asks for. Ranks are recorded per character by Sources/Known.lua
-- (db.known[realm][name].enchanting). The rank table is the Classic rule; confirm it in game.
local Disenchant = {}
ns.Disenchant = Disenchant

Disenchant.MAX_SKILL = 250
local WEAPON, ARMOR = 2, 4
local UNCOMMON, EPIC = 2, 4

-- Enchanting rank needed for an item of this level: 1 up to level 20, then 25 more every 5 levels, at most MAX_SKILL.
function Disenchant.RequiredSkill(itemLevel)
	if itemLevel <= 20 then return 1 end
	return math.min(Disenchant.MAX_SKILL, 25 * math.ceil((itemLevel - 20) / 5))
end

function Disenchant.IsDisenchantable(classID, quality)
	return (classID == WEAPON or classID == ARMOR) and type(quality) == "number" and quality >= UNCOMMON and quality <= EPIC
end

local function able(char, need)
	return type(char) == "table" and type(char.enchanting) == "number" and char.enchanting >= need
end

-- "player" when the current character can disenchant an item of this level, else "alt" when another character of
-- the same faction can and the item can be mailed (not bound) and countAlts is on; nil otherwise. A character
-- recorded without a faction does not count as an alt: mail does not cross factions.
function Disenchant.WhoCan(chars, current, faction, itemLevel, bound, countAlts)
	if type(chars) ~= "table" then return nil end
	local need = Disenchant.RequiredSkill(itemLevel)
	if able(chars[current], need) then return "player" end
	if bound or not countAlts then return nil end
	for name, char in pairs(chars) do
		if name ~= current and char.faction == faction and able(char, need) then return "alt" end
	end
	return nil
end
