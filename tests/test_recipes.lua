-- Core/Recipes.lua creates an event frame when loaded; give it a throwaway stub for the load only.
local stubFrame = { RegisterEvent = function() end, SetScript = function() end }
CreateFrame = function() return stubFrame end
local ns = T.ns({ "Core/Known.lua", "Core/Recipes.lua" })
CreateFrame = nil
ns.PROFESSIONS = { { key = "alchemy" }, { key = "engineering" } }
ns.RecipeData = {
	alchemy = { [3171] = { o = 3383 } },
	engineering = { [19799] = { o = 16005 } },
}

T.test("recipes: the profession that makes an item", function()
	T.eq(ns.Recipes.ProfessionOf(16005), "engineering")
	T.eq(ns.Recipes.ProfessionOf(3383), "alchemy")
end)

T.test("recipes: an item no profession makes has none", function()
	T.eq(ns.Recipes.ProfessionOf(99999), nil)
end)
