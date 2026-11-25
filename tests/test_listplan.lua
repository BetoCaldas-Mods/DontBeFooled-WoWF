local ns = T.ns({ "Core/Crafts.lua", "Core/ListPlan.lua" })
local P = ns.ListPlan

local yes = function() return true end
local RECIPES = {
	[1] = { spellID = 1, isGear = true, reagents = { { itemID = 100, qty = 2 }, { itemID = 101, qty = 1 } }, formula = 900 },
	[2] = { spellID = 2, output = 200, yield = 1, reagents = { { itemID = 100, qty = 1 }, { itemID = 102, qty = 3 } } },
	[3] = { spellID = 3, output = 300, yield = 2, reagents = { { itemID = 102, qty = 1 } }, formula = 901 },
	[4] = { spellID = 4, output = 400, yield = 1, reagents = { { itemID = 103, qty = 1 } } }, -- bind on pickup
}
local get = function(id) return RECIPES[id] end
local canBuy = function(r) return r.output ~= 400 end

T.test("list plan: materials are summed per item inside a block, scaled by crafts", function()
	local out = P.Build({ { key = "x", items = {
		{ id = 2, qty = 10, mode = "mat" }, { id = 3, qty = 5, mode = "mat" },
	} } }, get, canBuy)
	T.eq(#out, 1); T.eq(out[1].key, "x"); T.eq(out[1].loaded, true)
	T.eq(out[1].reagents[100], 10)
	T.eq(out[1].reagents[102], 30 + 3) -- 5 wanted, yield 2: 3 crafts
	T.eq(#out[1].ready, 0)
end)

T.test("list plan: ready-made recipes give their output and quantity", function()
	local out = P.Build({ { key = "x", items = { { id = 2, qty = 4, mode = "ready" } } } }, get, canBuy)
	T.eq(next(out[1].reagents), nil)
	T.eq(#out[1].ready, 1); T.eq(out[1].ready[1].itemID, 200); T.eq(out[1].ready[1].qty, 4)
end)

T.test("list plan: gear enchants and items that cannot be bought are always materials", function()
	local out = P.Build({ { key = "x", items = {
		{ id = 1, qty = 1, mode = "ready" }, { id = 4, qty = 2, mode = "ready" },
	} } }, get, canBuy)
	T.eq(#out[1].ready, 0)
	T.eq(out[1].reagents[100], 2); T.eq(out[1].reagents[101], 1); T.eq(out[1].reagents[103], 2)
end)

T.test("list plan: a recipe not loaded yet marks its block and is left out", function()
	local out = P.Build({ { key = "a", items = { { id = 99, qty = 1, mode = "mat" }, { id = 2, qty = 1, mode = "mat" } } },
		{ key = "b", items = { { id = 3, qty = 1, mode = "mat" } } } }, get, canBuy)
	T.eq(out[1].loaded, false); T.eq(out[2].loaded, true)
	T.eq(out[1].reagents[100], 1)
	T.eq(out[2].key, "b")
end)

T.test("list plan: blocks keep their order and stay separate", function()
	local out = P.Build({ { key = "a", items = { { id = 2, qty = 1, mode = "mat" } } },
		{ key = "b", items = { { id = 2, qty = 2, mode = "mat" } } } }, get, canBuy)
	T.eq(out[1].key, "a"); T.eq(out[2].key, "b")
	T.eq(out[1].reagents[100], 1); T.eq(out[2].reagents[100], 2)
end)

T.test("list plan: which recipes and blocks show the switch", function()
	T.eq(P.Switchable(RECIPES[1], yes), false)
	T.eq(P.Switchable(RECIPES[2], canBuy), true)
	T.eq(P.Switchable(RECIPES[4], canBuy), false)
	T.eq(P.Switchable(nil, yes), false)
	T.eq(P.ModeOf({ mode = "ready" }, RECIPES[4], canBuy), "mat")
	T.eq(P.ModeOf({ mode = "ready" }, RECIPES[2], canBuy), "ready")
	T.eq(P.ModeOf({ mode = "mat" }, RECIPES[2], canBuy), "mat")
	T.eq(P.AnySwitchable({ { id = 1 }, { id = 4 }, { id = 99 } }, get, canBuy), false)
	T.eq(P.AnySwitchable({ { id = 1 }, { id = 2 } }, get, canBuy), true)
end)

T.test("list plan: recipe items are summed apart from the total", function()
	local prices = { [900] = 50, [901] = 7 }
	local total, any = P.Formulas({ { key = "a", items = { { id = 1 }, { id = 2 } } },
		{ key = "b", items = { { id = 3 }, { id = 99 } } } }, get, function(id) return prices[id] end)
	T.eq(total, 57); T.eq(any, true)
	total, any = P.Formulas({ { key = "a", items = { { id = 2 } } } }, get, function() return nil end)
	T.eq(total, 0); T.eq(any, false)
end)
