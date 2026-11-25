local ADDON, ns = ...

-- The professions the addon lists, in display order. skill is the WoW skill line ID.
-- Recipe data per profession lives in Data/Recipes/<key>.lua (ns.RecipeData[key], generated).
ns.PROFESSIONS = {
	{ key = "enchanting", skill = 333 },
	{ key = "alchemy", skill = 171 },
	{ key = "blacksmithing", skill = 164 },
	{ key = "leatherworking", skill = 165 },
	{ key = "tailoring", skill = 197 },
	{ key = "engineering", skill = 202 },
	{ key = "cooking", skill = 185 },
	{ key = "firstaid", skill = 129 },
	{ key = "poisons", skill = 40 },
	{ key = "smelting", skill = 186 },
}

-- Temporary alias until the rest of the addon reads ns.RecipeData: the gear enchants, as before.
ns.Enchants = {}
for id, recipe in pairs(ns.RecipeData.enchanting) do
	if recipe.t then ns.Enchants[id] = recipe end
end
