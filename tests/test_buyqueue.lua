local ns = T.ns({ "Core/Cost.lua", "Core/BuyQueue.lua" })
local Q = ns.BuyQueue

T.test("buy queue: steps through what is still short, skipping what is owned by now", function()
	local owned = { [1] = 0, [2] = 5, [3] = 1 }
	local get = function(id) return owned[id] or 0, 0, 0 end
	local q = Q.New({ { itemID = 1, need = 3 }, { itemID = 2, need = 5 }, { itemID = 3, need = 4 } }, get)
	local item, qty, pos = Q.Next(q, get)
	T.eq(item.itemID, 1); T.eq(qty, 3); T.eq(pos, 1)
	owned[3] = 2 -- bought 1 more meanwhile
	item, qty, pos = Q.Next(q, get) -- item 2 is covered: skipped
	T.eq(item.itemID, 3); T.eq(qty, 2); T.eq(pos, 3)
	T.eq(Q.Next(q, get), nil)
end)

T.test("buy queue: empty list is done at once", function()
	local zero = function() return 0 end
	T.eq(Q.Next(Q.New({}, zero), zero), nil)
	T.eq(Q.Next(Q.New(nil, zero), zero), nil)
end)

T.test("buy queue: ready-made item is bought in full whatever is owned", function()
	local owned = { [7] = 4 }
	local get = function(id) return owned[id] or 0 end
	local q = Q.New({ { itemID = 7, need = 0, ready = 10 } }, get)
	local item, qty = Q.Next(q, get)
	T.eq(item.itemID, 7); T.eq(qty, 10)
end)

T.test("buy queue: ready-made item counts what was bought since the start", function()
	local owned = { [7] = 4 }
	local get = function(id) return owned[id] or 0 end
	local q = Q.New({ { itemID = 7, need = 0, ready = 10 } }, get)
	owned[7] = 10 -- bought 6
	local item, qty = Q.Next(q, get)
	T.eq(item.itemID, 7); T.eq(qty, 4)
end)

T.test("buy queue: ready plus reagent need on the same item", function()
	local get = function() return 1 end
	local q = Q.New({ { itemID = 9, need = 3, ready = 5 } }, get)
	local _, qty = Q.Next(q, get)
	T.eq(qty, 7)
end)

T.test("buy queue: no ready means the old behaviour", function()
	local get = function() return 2 end
	local q = Q.New({ { itemID = 9, need = 3 } }, get)
	local _, qty = Q.Next(q, get)
	T.eq(qty, 1)
end)

T.test("buy queue: FromBlocks merges the same item from two blocks into one step", function()
	local items = Q.FromBlocks({
		{ key = "a", reagents = { [5] = 2, [3] = 1 }, ready = { { itemID = 8, qty = 4 } } },
		{ key = "b", reagents = { [5] = 3 }, ready = { { itemID = 8, qty = 1 }, { itemID = 3, qty = 2 } } },
	})
	T.eq(#items, 3)
	T.eq(items[1].itemID, 3); T.eq(items[1].need, 1); T.eq(items[1].ready, 2)
	T.eq(items[2].itemID, 5); T.eq(items[2].need, 5); T.eq(items[2].ready, 0)
	T.eq(items[3].itemID, 8); T.eq(items[3].need, 0); T.eq(items[3].ready, 5)
end)
