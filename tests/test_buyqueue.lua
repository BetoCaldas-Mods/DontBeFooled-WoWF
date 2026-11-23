local ns = T.ns({ "Core/Cost.lua", "Core/BuyQueue.lua" })
local Q = ns.BuyQueue

T.test("buy queue: steps through what is still short, skipping what is owned by now", function()
	local owned = { [1] = 0, [2] = 5, [3] = 1 }
	local q = Q.New({ { itemID = 1, need = 3 }, { itemID = 2, need = 5 }, { itemID = 3, need = 4 } })
	local get = function(id) return owned[id] or 0, 0, 0 end
	local item, qty, pos = Q.Next(q, get)
	T.eq(item.itemID, 1); T.eq(qty, 3); T.eq(pos, 1)
	owned[3] = 2 -- bought 1 more meanwhile
	item, qty, pos = Q.Next(q, get) -- item 2 is covered: skipped
	T.eq(item.itemID, 3); T.eq(qty, 2); T.eq(pos, 3)
	T.eq(Q.Next(q, get), nil)
end)

T.test("buy queue: empty list is done at once", function()
	T.eq(Q.Next(Q.New({}), function() return 0 end), nil)
	T.eq(Q.Next(Q.New(nil), function() return 0 end), nil)
end)
