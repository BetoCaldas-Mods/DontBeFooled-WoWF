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
		{ key = "b", items = { { id = 3 }, { id = 99 } } } }, get, function(id) return prices[id] end, canBuy)
	T.eq(total, 57); T.eq(any, true)
	total, any = P.Formulas({ { key = "a", items = { { id = 2 } } } }, get, function() return nil end, canBuy)
	T.eq(total, 0); T.eq(any, false)
end)

T.test("list plan: a recipe bought ready-made needs no recipe item", function()
	local prices = { [900] = 50, [901] = 7 }
	local price = function(id) return prices[id] end
	local total, any = P.Formulas({ { key = "b", items = { { id = 3, mode = "ready" } } } }, get, price, canBuy)
	T.eq(total, 0); T.eq(any, false)
	total = P.Formulas({ { key = "b", items = { { id = 3, mode = "mat" } } } }, get, price, canBuy)
	T.eq(total, 7)
	-- a gear enchant saved as "ready" is still made from materials: its formula counts
	total, any = P.Formulas({ { key = "a", items = { { id = 1, mode = "ready" } } } }, get, price, canBuy)
	T.eq(total, 50); T.eq(any, true)
end)

T.test("list plan: Finish marks unloaded blocks incomplete and never shows 0c for nothing priced", function()
	local function priced(rows) return { rows = rows, total = 0, complete = true, anyPriced = true } end
	local input = { { key = "a", loaded = false }, { key = "b", loaded = true } }
	local result = { blocks = { { key = "a", priced = priced({}) }, { key = "b", priced = priced({ { total = 0 } }) } },
		total = 0, complete = true, anyPriced = true }
	P.Finish(input, result)
	T.eq(result.blocks[1].priced.complete, false); T.eq(result.blocks[1].priced.anyPriced, false)
	T.eq(result.blocks[2].priced.complete, true); T.eq(result.blocks[2].priced.anyPriced, true)
	T.eq(result.complete, false); T.eq(result.anyPriced, true)

	input = { { key = "a", loaded = false } }
	result = { blocks = { { key = "a", priced = priced({ { total = nil } }) } }, total = 0, complete = true, anyPriced = true }
	P.Finish(input, result)
	T.eq(result.blocks[1].priced.anyPriced, false)
	T.eq(result.anyPriced, false)
	T.eq(result.complete, false)
end)

T.test("list plan: the orders block takes its parts from orderParts", function()
	local parts = {
		["writ:1"] = { ready = { { itemID = 1, qty = 1 } }, reagents = { [102] = 3 } },
		["crate:9"] = { ready = { { itemID = 9, qty = 2 } }, reagents = { [102] = 40 } },
	}
	local orderParts = function(it) return parts[it.kind .. ":" .. it.id] end
	local out = P.Build({ { key = "orders", items = { { kind = "writ", id = 1, qty = 1, mode = "mat" },
		{ kind = "crate", id = 9, qty = 2, mode = "mat" } } } }, get, canBuy, orderParts)
	T.eq(out[1].key, "orders"); T.eq(out[1].loaded, true)
	T.eq(#out[1].ready, 2); T.eq(out[1].ready[2].itemID, 9); T.eq(out[1].ready[2].qty, 2)
	T.eq(out[1].reagents[102], 43)
end)

T.test("list plan: an order still loading leaves the block incomplete", function()
	local out = P.Build({ { key = "orders", items = { { kind = "crate", id = 9, qty = 1 } } } }, get, canBuy,
		function() return nil end)
	T.eq(out[1].loaded, false)
end)

T.test("list plan: the orders block has no recipe items, even when a crate shares a spell's number", function()
	local total, any = P.Formulas({ { key = "orders", items = { { kind = "crate", id = 1, qty = 1, mode = "mat" } } } },
		get, function() return 50 end, canBuy)
	T.eq(total, 0); T.eq(any, false)
end)
