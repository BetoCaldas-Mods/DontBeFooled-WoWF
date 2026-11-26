local ns = T.ns({ "Core/Search.lua", "Core/List.lua", "Core/Orders.lua" })
local O = ns.Orders

-- prices: [itemID] = copper per unit (nil = no price); ready/reagents/materials multiply by quantity.
local function deps(prices, crafters, materials)
	local function unit(id) return prices[id] end
	return {
		ready = function(id, qty) return unit(id) and unit(id) * qty or nil end,
		reagents = function(list)
			local total = 0
			for _, r in ipairs(list) do
				if not unit(r[1]) then return nil end
				total = total + unit(r[1]) * r[2]
			end
			return total
		end,
		materials = function(id, qty) return materials and materials[id] and materials[id] * qty or nil end,
		crafter = function(id) return crafters and crafters[id] or nil end,
	}
end

T.test("orders: item cost is the cheaper of ready-made and materials", function()
	local c = O.ItemCost(5000, 3000, "alt")
	T.eq(c.total, 3000); T.eq(c.via, "mat"); T.eq(c.craft, true)
	c = O.ItemCost(5000, 3000, nil)
	T.eq(c.total, 5000); T.eq(c.via, "ready"); T.eq(c.craft, false)
	c = O.ItemCost(nil, 3000, "player")
	T.eq(c.via, "mat"); T.eq(c.total, 3000)
	c = O.ItemCost(3000, 3000, "player")
	T.eq(c.via, "ready")
	T.eq(O.ItemCost(nil, nil, "player"), nil)
	T.eq(O.ItemCost(nil, 3000, nil), nil)
end)

T.test("orders: a writ row adds the writ and the item, per rep rounded", function()
	local row = O.WritRow(264011, { i = 3391, n = 1, r = 125, z = 36, npc = "X" }, deps({ [264011] = 7489, [3391] = 2390 }))
	T.eq(row.writCost, 7489); T.eq(row.item.total, 2390); T.eq(row.total, 9879); T.eq(row.per, 79)
	T.eq(row.rep, 125); T.eq(row.zone, 36); T.eq(row.itemID, 3391)
end)

T.test("orders: the item quantity the writ asks for multiplies its price", function()
	local row = O.WritRow(1, { i = 2, n = 5, r = 75, z = false }, deps({ [1] = 100, [2] = 10 }))
	T.eq(row.item.total, 50); T.eq(row.total, 150); T.eq(row.per, 2)
end)

T.test("orders: a writ whose item has no listing and no known recipe is hidden", function()
	T.eq(O.WritRow(1, { i = 2, n = 1, r = 75 }, deps({ [1] = 100 })), nil)
end)

T.test("orders: a writ with no price is hidden", function()
	T.eq(O.WritRow(1, { i = 2, n = 1, r = 75 }, deps({ [2] = 100 })), nil)
end)

T.test("orders: a writ whose item can only be crafted shows, with craft", function()
	local row = O.WritRow(1, { i = 2, n = 1, r = 75 }, deps({ [1] = 100 }, { [2] = "player" }, { [2] = 40 }))
	T.eq(row.item.via, "mat"); T.eq(row.item.craft, true); T.eq(row.total, 140)
end)

local CRATE = { t = 1, fv = 10, o = { { 2447, 20 }, { 765, 20 }, { 2449, 10 } } }
local CRATE_PRICES = { [248682] = 300, [2447] = 10, [2449] = 40 } -- 765 has no price

T.test("orders: a crate takes the cheapest fill option that has a price", function()
	local row = O.CrateRow(248682, CRATE, 1, deps(CRATE_PRICES))
	T.eq(row.fill.itemID, 2447); T.eq(row.fill.qty, 20); T.eq(row.fillCost, 200)
	T.eq(row.crateCost, 300); T.eq(row.total, 500); T.eq(row.favor, 10); T.eq(row.per, 50)
end)

T.test("orders: crate quantity multiplies crate, items, Favor and total, not the price per Favor", function()
	local row = O.CrateRow(248682, CRATE, 2, deps(CRATE_PRICES))
	T.eq(row.fill.qty, 40); T.eq(row.favor, 20); T.eq(row.crateCost, 600); T.eq(row.total, 1000); T.eq(row.per, 50)
	T.eq(row.qty, 2)
end)

T.test("orders: an invalid crate quantity becomes 1", function()
	T.eq(O.CrateRow(248682, CRATE, "abc", deps(CRATE_PRICES)).qty, 1)
	T.eq(O.CrateRow(248682, CRATE, 0, deps(CRATE_PRICES)).qty, 1)
end)

T.test("orders: a crate with no priced option, or no price itself, is hidden", function()
	T.eq(O.CrateRow(248682, CRATE, 1, deps({ [248682] = 300 })), nil)
	T.eq(O.CrateRow(248682, CRATE, 1, deps({ [2447] = 10 })), nil)
end)

T.test("orders: groups by cheapest row, unknown key last, rows by price", function()
	local rows = { { id = 1, zone = "B", per = 120 }, { id = 2, zone = "A", per = 90 }, { id = 3, zone = false, per = 10 },
		{ id = 4, zone = "B", per = 80 } }
	local groups = O.Group(rows, function(r) return r.zone end, function(k) return k or "?" end)
	T.eq(#groups, 3)
	T.eq(groups[1].key, "B"); T.eq(groups[2].key, "A"); T.eq(groups[3].key, false); T.eq(groups[3].label, "?")
	T.eq(groups[1].items[1].id, 4); T.eq(groups[1].items[2].id, 1)
end)

T.test("orders: groups can follow a fixed order", function()
	local rows = { { id = 1, t = 3, per = 1 }, { id = 2, t = 1, per = 99 } }
	local groups = O.Group(rows, function(r) return r.t end, tostring, { 1, 2, 3, 4 })
	T.eq(groups[1].key, 1); T.eq(groups[2].key, 3)
end)

T.test("orders: search matches any of the names, accents ignored", function()
	T.eq(O.Matches("botoes", { "Plantas de Aprendiz", "Botões-da-paz" }), true)
	T.eq(O.Matches("herbs", { "Plantas de Aprendiz", "Waylaid Crate: Apprentice Herbs" }), true)
	T.eq(O.Matches("linho", { "Plantas de Aprendiz" }), false)
	T.eq(O.Matches("", { "x" }), true)
end)
