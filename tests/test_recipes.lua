-- Core/Recipes.lua creates an event frame when loaded; give it a throwaway stub for the load only.
local stubFrame = { RegisterEvent = function() end, SetScript = function() end }
CreateFrame = function() return stubFrame end
local ns = T.ns({ "Core/Compat.lua", "Core/Known.lua", "Core/Recipes.lua" })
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

T.test("recipes: an item name once seen survives the client dropping it", function()
	local loaded = { [2589] = "Linen Cloth" }
	local requests = 0
	C_Item = {
		GetItemNameByID = function(id) return loaded[id] end,
		RequestLoadItemDataByID = function() requests = requests + 1 end,
	}
	GetItemInfo = function() return nil end
	T.eq(ns.Recipes.ItemName(2589), "Linen Cloth")
	loaded[2589] = nil -- the client dropped it from its cache
	T.eq(ns.Recipes.ItemName(2589), "Linen Cloth")
	T.eq(ns.Recipes.ItemName(4306), nil) -- never seen: still nil, and a load is asked for
	T.eq(requests >= 1, true)
	C_Item, GetItemInfo = nil, nil
end)

-- WoW Forever 1.60.1 (2026-11-27) dropped the global GetItemInfo / GetItemInfoInstant; only C_Item has them.
T.test("recipes: item names load on a client with only C_Item.GetItemInfo", function()
	local requests = 0
	C_Item = {
		GetItemNameByID = function() return nil end,
		GetItemInfo = function(id) if id == 2447 then return "Peacebloom" end end,
		RequestLoadItemDataByID = function() requests = requests + 1 end,
	}
	GetItemInfo = nil
	T.eq(ns.Recipes.ItemName(2447), "Peacebloom")
	T.eq(ns.Recipes.ItemName(4307), nil) -- unknown: nil, and a load is asked for, no error
	T.eq(requests >= 1, true)
	C_Item = nil
end)

T.test("compat: item functions use C_Item, else the old globals, else return nothing", function()
	C_Item = { GetItemInfoInstant = function(id) return id, "Consumable", "Potion", "", 1, 0, 1 end }
	GetItemInfoInstant = nil
	T.eq(select(3, ns.Compat.GetItemInfoInstant(118)), "Potion")
	C_Item = nil
	GetItemInfoInstant = function() return 118, "Old" end
	T.eq(select(2, ns.Compat.GetItemInfoInstant(118)), "Old")
	GetItemInfoInstant = nil
	T.eq(ns.Compat.GetItemInfoInstant(118), nil)
	T.eq(ns.Compat.GetItemInfo(118), nil)
	T.eq(ns.Compat.GetItemQualityColor(2), nil)
end)
