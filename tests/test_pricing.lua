local ns = T.ns({ "Core/Money.lua", "Core/Cost.lua", "Core/Pricing.lua" })
ns.L.NO_PRICE = "sem preço"

local function deps(t)
	return {
		owned = function(id) return (t.owned or {})[id] or 0, 0, 0 end,
		unitPrice = function(id) return (t.price or {})[id] end,
		search = function(id) return (t.search or {})[id] end,
	}
end

T.test("pricing: searched listings give the breakdown and line total", function()
	local res = ns.Pricing.Reagents({ { itemID = 1, qty = 10 } }, deps({
		search = { [1] = { time = 100, listings = { { price = 50, qty = 5 }, { price = 55, qty = 2 }, { price = 78, qty = 3 } } } },
	}))
	local r = res.rows[1]
	T.eq(r.toBuy, 10)
	T.eq(r.breakdown, "5x 50c | 2x 55c | 3x 78c")
	T.eq(r.total, 594)
	T.eq(r.estimate, false)
	T.eq(res.total, 594)
	T.eq(res.complete, true)
	T.eq(res.searchedAt, 100)
end)

T.test("pricing: owned stock is subtracted", function()
	local res = ns.Pricing.Reagents({ { itemID = 1, qty = 3 } }, deps({ owned = { [1] = 1 }, price = { [1] = 45 } }))
	T.eq(res.rows[1].owned, 1)
	T.eq(res.rows[1].toBuy, 2)
	T.eq(res.rows[1].total, 90)
	T.eq(res.rows[1].estimate, true)
	T.eq(res.rows[1].breakdown, "2x 45c")
end)

T.test("pricing: enough in stock costs nothing", function()
	local res = ns.Pricing.Reagents({ { itemID = 1, qty = 4 } }, deps({ owned = { [1] = 9 } }))
	T.eq(res.rows[1].haveEnough, true)
	T.eq(res.rows[1].total, 0)
	T.eq(res.complete, true)
end)

T.test("pricing: no price makes the total incomplete, never zero", function()
	local res = ns.Pricing.Reagents({ { itemID = 1, qty = 2 }, { itemID = 2, qty = 1 } }, deps({ price = { [2] = 30 } }))
	T.eq(res.rows[1].total, nil)
	T.eq(res.rows[1].breakdown, "sem preço")
	T.eq(res.total, 30)
	T.eq(res.complete, false)
end)

T.test("pricing: auction house running out makes it incomplete", function()
	local res = ns.Pricing.Reagents({ { itemID = 1, qty = 2 } }, deps({
		search = { [1] = { time = 5, listings = { { price = 4810, qty = 1 } } } },
	}))
	T.eq(res.rows[1].breakdown, "1x 48s 10c | faltam 1")
	T.eq(res.complete, false)
end)

T.test("pricing: a search that found nothing shows no price, not 0c", function()
	local res = ns.Pricing.Reagents({ { itemID = 1, qty = 3 } }, deps({ search = { [1] = { time = 5, listings = {} } } }))
	T.eq(res.rows[1].total, nil)
	T.eq(res.rows[1].breakdown, "faltam 3")
	T.eq(res.complete, false)
	T.eq(res.anyPriced, false)
end)

T.test("pricing: a failed search falls back to the estimate", function()
	local res = ns.Pricing.Reagents({ { itemID = 1, qty = 2 } }, deps({
		price = { [1] = 45 }, search = { [1] = { time = 5, listings = {}, failed = true } },
	}))
	T.eq(res.rows[1].estimate, true)
	T.eq(res.rows[1].total, 90)
	T.eq(res.searchedAt, nil)
end)

T.test("pricing: nothing priced is flagged", function()
	local res = ns.Pricing.Reagents({ { itemID = 1, qty = 2 } }, deps({}))
	T.eq(res.anyPriced, false)
	local ok = ns.Pricing.Reagents({ { itemID = 1, qty = 2 } }, deps({ price = { [1] = 1 } }))
	T.eq(ok.anyPriced, true)
	local have = ns.Pricing.Reagents({ { itemID = 1, qty = 2 } }, deps({ owned = { [1] = 5 } }))
	T.eq(have.anyPriced, true)
end)

T.test("pricing: the oldest search time is reported", function()
	local res = ns.Pricing.Reagents({ { itemID = 1, qty = 1 }, { itemID = 2, qty = 1 } }, deps({
		search = { [1] = { time = 200, listings = { { price = 1, qty = 1 } } }, [2] = { time = 150, listings = { { price = 1, qty = 1 } } } },
	}))
	T.eq(res.searchedAt, 150)
end)

T.test("pricing: aggregated map input is sorted by item ID", function()
	local res = ns.Pricing.Reagents({ [30] = 1, [10] = 2 }, deps({}))
	T.eq(res.rows[1].itemID, 10)
	T.eq(res.rows[2].itemID, 30)
	T.eq(res.rows[1].need, 2)
end)

T.test("pricing: ready-made ignores owned stock", function()
	local row = ns.Pricing.Ready(1, 10, deps({ owned = { [1] = 3 }, price = { [1] = 45 } }))
	T.eq(row.toBuy, 10)
	T.eq(row.ready, true)
	T.eq(row.haveEnough, nil)
	T.eq(row.total, 450)
end)

T.test("pricing: ready-made also returns its total, like a reagent set", function()
	local row, priced = ns.Pricing.Ready(1, 10, deps({
		search = { [1] = { time = 9, listings = { { price = 50, qty = 4 } } } } }))
	T.eq(priced.rows[1], row)
	T.eq(priced.total, 200)
	T.eq(priced.complete, false)
	T.eq(priced.searchedAt, 9)
	local _, est = ns.Pricing.Ready(1, 2, deps({ price = { [1] = 45 } }))
	T.eq(est.total, 90); T.eq(est.estimate, true); T.eq(est.complete, true)
end)

T.test("pricing: blocks share stock and listings without double counting", function()
	local d = deps({ owned = { [1] = 3 },
		search = { [1] = { time = 7, listings = { { price = 50, qty = 5 }, { price = 70, qty = 5 } } } } })
	local res = ns.Pricing.Blocks({
		{ key = "A", reagents = { [1] = 5 } },
		{ key = "B", reagents = { [1] = 5 } },
	}, d)
	local a, b = res.blocks[1].priced, res.blocks[2].priced
	T.eq(a.rows[1].toBuy, 2)
	T.eq(a.total, 100)
	T.eq(a.rows[1].usedBefore, 0)
	T.eq(b.rows[1].toBuy, 5)
	T.eq(b.rows[1].breakdown, "3x 50c | 2x 70c")
	T.eq(b.total, 290)
	T.eq(b.rows[1].usedBefore, 3)
	T.eq(res.total, 390)
	T.eq(res.complete, true)
	T.eq(res.searchedAt, 7)
end)

T.test("pricing: blocks run out of listings in order", function()
	local d = deps({ search = { [1] = { time = 1, listings = { { price = 50, qty = 4 } } } } })
	local res = ns.Pricing.Blocks({
		{ key = "A", reagents = { [1] = 3 } },
		{ key = "B", reagents = { [1] = 3 } },
	}, d)
	T.eq(res.blocks[1].priced.total, 150)
	T.eq(res.blocks[1].priced.complete, true)
	T.eq(res.blocks[2].priced.rows[1].breakdown, "1x 50c | faltam 2")
	T.eq(res.blocks[2].priced.complete, false)
	T.eq(res.complete, false)
	T.eq(res.total, 200)
end)

T.test("pricing: a ready item in one block does not use the stock a reagent block needs", function()
	local res = ns.Pricing.Blocks({
		{ key = "A", reagents = {}, ready = { { itemID = 1, qty = 10 } } },
		{ key = "B", reagents = { [1] = 10 } },
	}, deps({ owned = { [1] = 4 }, price = { [1] = 10 } }))
	local ra, rb = res.blocks[1].priced.rows[1], res.blocks[2].priced.rows[1]
	T.eq(ra.toBuy, 10)
	T.eq(ra.ready, true)
	T.eq(rb.toBuy, 6)
	T.eq(rb.usedBefore, 0)
end)

T.test("pricing: blocks expose estimate and anyPriced flags", function()
	local est = ns.Pricing.Blocks({ { key = "A", reagents = { [1] = 2 } } }, deps({ price = { [1] = 10 } }))
	T.eq(est.estimate, true)
	T.eq(est.anyPriced, true)
	local none = ns.Pricing.Blocks({ { key = "A", reagents = { [1] = 2 } } }, deps({}))
	T.eq(none.anyPriced, false)
	T.eq(none.total, 0)
	T.eq(none.complete, false)
	T.eq(ns.Pricing.Blocks({}, deps({})).anyPriced, true)
	local srch = ns.Pricing.Blocks({ { key = "A", reagents = { [1] = 2 } } },
		deps({ search = { [1] = { time = 1, listings = { { price = 5, qty = 9 } } } } }))
	T.eq(srch.estimate, false)
end)

T.test("pricing: ready rows consume pooled listings", function()
	local res = ns.Pricing.Blocks({
		{ key = "A", reagents = {}, ready = { { itemID = 1, qty = 3 } } },
		{ key = "B", reagents = { [1] = 3 } },
	}, deps({ search = { [1] = { time = 1, listings = { { price = 50, qty = 4 } } } } }))
	T.eq(res.blocks[1].priced.total, 150)
	local b = res.blocks[2].priced
	T.eq(b.rows[1].breakdown, "1x 50c | faltam 2")
	T.eq(b.complete, false)
	T.eq(res.complete, false)
end)

T.test("pricing: same item as reagent and ready in one block is not merged", function()
	local res = ns.Pricing.Blocks({
		{ key = "A", reagents = { [1] = 2 }, ready = { { itemID = 1, qty = 3 } } },
	}, deps({ owned = { [1] = 1 }, search = { [1] = { time = 1, listings = { { price = 50, qty = 5 } } } } }))
	local rows = res.blocks[1].priced.rows
	T.eq(#rows, 2)
	T.eq(rows[1].toBuy, 1)
	T.eq(rows[1].total, 50)
	T.eq(rows[2].ready, true)
	T.eq(rows[2].toBuy, 3)
	T.eq(rows[2].breakdown, "3x 50c")
	T.eq(res.total, 200)
end)

T.test("pricing: estimates and failed searches do not consume listings", function()
	local res = ns.Pricing.Blocks({
		{ key = "A", reagents = { [1] = 2 } },
		{ key = "B", reagents = { [1] = 3 } },
	}, deps({ price = { [1] = 10 } }))
	T.eq(res.blocks[1].priced.total, 20)
	T.eq(res.blocks[2].priced.total, 30)
	local failed = ns.Pricing.Blocks({ { key = "A", reagents = { [1] = 2 } } },
		deps({ price = { [1] = 10 }, search = { [1] = { failed = true } } }))
	T.eq(failed.blocks[1].priced.rows[1].estimate, true)
	T.eq(failed.total, 20)
end)

T.test("pricing: listings used up by an earlier block give no price, not 0c", function()
	local res = ns.Pricing.Blocks({
		{ key = "A", reagents = { [1] = 3 } },
		{ key = "B", reagents = { [1] = 2 } },
	}, deps({ search = { [1] = { time = 1, listings = { { price = 50, qty = 3 } } } } }))
	local b = res.blocks[2].priced
	T.eq(b.rows[1].total, nil)
	T.eq(b.rows[1].breakdown, "faltam 2")
	T.eq(b.complete, false)
	T.eq(b.anyPriced, false)
end)
