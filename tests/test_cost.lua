local ns = T.ns({ "Core/Money.lua", "Core/Cost.lua" })
local C = ns.Cost

T.test("cost: buys cheapest listings first", function()
	local L = { { price = 78, qty = 3 }, { price = 50, qty = 5 }, { price = 90, qty = 10 }, { price = 55, qty = 2 } }
	local p = C.Plan(L, 10)
	T.eq(p.total, 594)
	T.eq(p.missing, 0)
	T.eq(C.Breakdown(p), "5x 50c | 2x 55c | 3x 78c")
	T.eq(C.Plan(L, 6).total, 305)
end)

T.test("cost: merges listings with the same price", function()
	T.eq(C.Breakdown(C.Plan({ { price = 50, qty = 2 }, { price = 50, qty = 3 } }, 4)), "4x 50c")
end)

T.test("cost: reports what is missing", function()
	local short = C.Plan({ { price = 4810, qty = 1 } }, 2)
	T.eq(short.missing, 1)
	T.eq(short.total, 4810)
	T.eq(C.Breakdown(short), "1x 48s 10c | faltam 1")
	T.eq(C.Breakdown(C.Plan({}, 3)), "faltam 3")
end)

T.test("cost: nothing to buy", function()
	local p = C.Plan({}, 0)
	T.eq(p.total, 0)
	T.eq(#p.parts, 0)
	T.eq(p.missing, 0)
	T.eq(C.Breakdown(p), "")
	T.eq(C.Plan(nil, 0).total, 0)
end)

T.test("cost: does not change the listings it was given", function()
	local L = { { price = 78, qty = 3 }, { price = 50, qty = 5 } }
	C.Plan(L, 4)
	T.eq(L[1].price, 78)
	T.eq(L[2].qty, 5)
end)

T.test("cost: to buy never goes below zero", function()
	T.eq(C.ToBuy(3, 1), 2)
	T.eq(C.ToBuy(4, 9), 0)
	T.eq(C.ToBuy(4, nil), 4)
end)

T.test("cost: estimate is incomplete without a price", function()
	T.eq(C.Estimate(nil, 3).complete, false)
	T.eq(C.Estimate(nil, 3).total, nil)
	T.eq(C.Estimate(45, 2).total, 90)
	T.eq(C.Estimate(45, 2).complete, true)
	T.eq(C.Estimate(nil, 0).complete, true)
	T.eq(C.Estimate(nil, 0).total, 0)
end)

T.test("cost: consume takes the used units from the cheapest listings", function()
	local listings = { { price = 60, qty = 5 }, { price = 50, qty = 5 } }
	local left = C.Consume(listings, C.Plan(listings, 7))
	T.eq(#left, 1)
	T.eq(left[1].price, 60)
	T.eq(left[1].qty, 3)
end)
