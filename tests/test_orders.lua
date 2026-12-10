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

-- Darkmoon Faire turn-ins
local TIERS = { { tickets = 1, level = 1, cutoff = 500 }, { tickets = 4, level = 10, cutoff = 1100 },
	{ tickets = 8, level = 20, cutoff = 1700 }, { tickets = 12, level = 30, cutoff = 2500 },
	{ tickets = 20, level = 40, cutoff = 8999 } }

T.test("darkmoon: a turn-in is open from its level until its reputation cutoff", function()
	T.eq(O.DarkmoonOpen({ t = 2 }, TIERS, 10, 0), true)
	T.eq(O.DarkmoonOpen({ t = 2 }, TIERS, 9, 0), false)
	T.eq(O.DarkmoonOpen({ t = 2 }, TIERS, 60, 1099), true)
	T.eq(O.DarkmoonOpen({ t = 2 }, TIERS, 60, 1100), false)
	T.eq(O.DarkmoonOpen({ t = 5 }, TIERS, 60, 8998), true)
	T.eq(O.DarkmoonOpen({ t = 5 }, TIERS, 60, 8999), false)
	T.eq(O.DarkmoonOpen({ t = 9 }, TIERS, 60, 0), false)
end)

T.test("darkmoon: a row is the item's cheaper cost for one turn-in, per ticket rounded", function()
	local row = O.DarkmoonRow(5134, { n = 5, t = 2, npc = "Y" }, TIERS, deps({ [5134] = 3 }))
	T.eq(row.qty, 5); T.eq(row.tickets, 4); T.eq(row.total, 15); T.eq(row.per, 4)
	T.eq(row.item.via, "ready"); T.eq(row.tier, 2); T.eq(row.npc, "Y"); T.eq(row.kind, "darkmoon")
	row = O.DarkmoonRow(3240, { n = 10, t = 1 }, TIERS, deps({ [3240] = 50 }, { [3240] = "player" }, { [3240] = 20 }))
	T.eq(row.item.via, "mat"); T.eq(row.total, 200); T.eq(row.per, 200)
	T.eq(O.DarkmoonRow(1, { n = 1, t = 1 }, TIERS, deps({})), nil)
end)

T.test("darkmoon: items already owned are handed in first, only the rest is bought or made", function()
	-- 8 per turn-in, 6 owned: 2 to get, made from materials (20 each) or bought (50 each)
	local d = deps({ [15564] = 50 }, { [15564] = "player" }, { [15564] = 20 })
	d.owned = function(id) return id == 15564 and 6 or 0 end
	local c = O.DarkmoonCost(15564, 8, d)
	T.eq(c.total, 40); T.eq(c.via, "mat"); T.eq(c.get, 2)
	c = O.DarkmoonCost(15564, 16, d)
	T.eq(c.total, 200); T.eq(c.get, 10)
	-- owning enough costs nothing, even without any price
	d = deps({})
	d.owned = function() return 9 end
	c = O.DarkmoonCost(1, 8, d)
	T.eq(c.total, 0); T.eq(c.via, "stock"); T.eq(c.get, 0); T.eq(c.craft, false)
	-- without deps.owned nothing is owned
	T.eq(O.DarkmoonCost(15564, 8, deps({ [15564] = 50 })).total, 400)
	T.eq(O.DarkmoonCost(1, 1, deps({})), nil)
end)

T.test("darkmoon: a row counts the items already owned", function()
	local d = deps({ [5134] = 3 })
	d.owned = function() return 4 end
	local row = O.DarkmoonRow(5134, { n = 5, t = 2 }, TIERS, d)
	T.eq(row.total, 3); T.eq(row.qty, 5); T.eq(row.item.via, "ready")
end)

T.test("darkmoon: the cheapest n rows by price per ticket", function()
	local rows = { { id = 1, per = 30 }, { id = 2, per = 10 }, { id = 3, per = 20 }, { id = 4, per = 10 } }
	local top = O.Cheapest(rows, 3)
	T.eq(#top, 3); T.eq(top[1].id, 2); T.eq(top[2].id, 4); T.eq(top[3].id, 3)
	T.eq(#O.Cheapest(rows, 9), 4)
end)

-- tier 5 has no cutoff: its turn-ins stay after Friendly
local TIERS5 = { { tickets = 1, level = 1, cutoff = 500 }, { tickets = 4, level = 10, cutoff = 1100 },
	{ tickets = 8, level = 20, cutoff = 1700 }, { tickets = 12, level = 30, cutoff = 2500 },
	{ tickets = 20, level = 40 } }

T.test("darkmoon: tier 5 never closes; caps count the turn-ins left before each cutoff", function()
	T.eq(O.DarkmoonOpen({ t = 5 }, TIERS5, 60, 20000), true)
	local caps = O.DarkmoonCaps(TIERS5, 0)
	T.eq(caps[1], 5); T.eq(caps[2], 11); T.eq(caps[3], 17); T.eq(caps[4], 25); T.eq(caps[5], nil)
	caps = O.DarkmoonCaps(TIERS5, 450)
	T.eq(caps[1], 1); T.eq(caps[2], 7)
	T.eq(O.DarkmoonCaps(TIERS5, 600)[1], 0)
end)

-- linear cost: unit copper per turn-in
local function cand(id, tier, tickets, unit, via)
	return { id = id, tier = tier, tickets = tickets, cost = function(k) return { total = unit * k, via = via or "ready" } end }
end

T.test("darkmoon plan: fills the goal with the cheapest per ticket", function()
	local plan = O.DarkmoonPlan(100, { cand(1, 5, 20, 200), cand(2, 5, 20, 100) }, {})
	T.eq(plan.tickets, 100); T.eq(plan.total, 500); T.eq(#plan.rows, 1)
	T.eq(plan.rows[1].id, 2); T.eq(plan.rows[1].count, 5); T.eq(plan.rows[1].tickets, 100)
end)

T.test("darkmoon plan: lower tiers stop at their reputation cap, counted together", function()
	-- tier 1 (1 ticket for 1c) and tier 2 (4 tickets for 8c) share a cap of 11 turn-ins; tier 5 is 20 tickets for 1s.
	-- Best: 10 tier-2 turn-ins (40 tickets, 80c) + 3 tier-5 (60 tickets, 300c) = 100 tickets for 380c.
	local plan = O.DarkmoonPlan(100, { cand(1, 1, 1, 1), cand(2, 2, 4, 8), cand(3, 5, 20, 100) },
		O.DarkmoonCaps(TIERS5, 0))
	local by = {}
	for _, r in ipairs(plan.rows) do by[r.id] = r end
	T.eq(by[1], nil); T.eq(by[2].count, 10); T.eq(by[3].count, 3)
	T.eq(plan.tickets, 100); T.eq(plan.total, 380)
end)

T.test("darkmoon plan: a cheap low tier does not take the slots a bigger tier needs", function()
	-- tier 1 is cheaper per ticket than tier 4, but both share 5 slots: 5 tier-4 turn-ins give 60 tickets for 120c,
	-- 5 tier-1 turn-ins would give 5 and leave 55 to tier 5 (305c)
	local plan = O.DarkmoonPlan(60, { cand(1, 1, 1, 1), cand(4, 4, 12, 24), cand(5, 5, 20, 100) }, { [1] = 5, [4] = 5 })
	T.eq(plan.total, 120); T.eq(plan.tickets, 60); T.eq(#plan.rows, 1); T.eq(plan.rows[1].id, 4)
end)

T.test("darkmoon plan: rows come in hand-in order, lowest tier first", function()
	local plan = O.DarkmoonPlan(45, { cand(5, 5, 20, 100), cand(2, 2, 4, 1) }, { [2] = 2 })
	T.eq(plan.rows[1].tier, 2); T.eq(plan.rows[2].tier, 5)
end)

T.test("darkmoon plan: rising prices move to the next item", function()
	local rising = { id = 1, tier = 5, tickets = 20, cost = function(k) return { total = k * k * 100, via = "ready" } end }
	local plan = O.DarkmoonPlan(60, { rising, cand(2, 5, 20, 350) }, {})
	local by = {}
	for _, r in ipairs(plan.rows) do by[r.id] = r end
	T.eq(by[1].count, 2); T.eq(by[2].count, 1); T.eq(plan.total, 750) -- 100 + 300, then 350 beats 500
end)

T.test("darkmoon plan: at the end a small turn-in beats overshooting with a big one", function()
	local plan = O.DarkmoonPlan(21, { cand(1, 5, 20, 100), cand(2, 1, 1, 10) }, { [1] = 5 })
	T.eq(plan.tickets, 21); T.eq(plan.total, 110)
end)

T.test("darkmoon plan: stops short when nothing more has a price", function()
	local nothing = { id = 9, tier = 5, tickets = 20, cost = function(k) return k <= 2 and { total = k, via = "ready" } or nil end }
	local plan = O.DarkmoonPlan(100, { nothing }, {})
	T.eq(plan.tickets, 40); T.eq(plan.short, true)
end)

T.test("darkmoon plan: nothing missing, nothing to buy", function()
	local plan = O.DarkmoonPlan(0, { cand(1, 1, 1, 1), cand(5, 5, 20, 100) }, { [1] = 5 })
	T.eq(#plan.rows, 0); T.eq(plan.total, 0); T.eq(plan.tickets, 0); T.eq(plan.short, false)
end)

T.test("darkmoon uses: hand-in items and the reagents of their recipes", function()
	local turnins = { [15994] = { n = 6, t = 5 }, [5134] = { n = 5, t = 1 } }
	local recipes = { [15994] = { { reagents = { { itemID = 12359, qty = 3 }, { itemID = 14047, qty = 1 } } } } }
	local uses, complete = O.DarkmoonUses(turnins, function(id) return recipes[id] or {} end)
	T.eq(complete, true)
	T.eq(uses[15994].turnin.t, 5); T.eq(uses[5134].turnin.n, 5)
	T.eq(uses[12359].makes[1], 15994); T.eq(uses[14047].makes[1], 15994)
	T.eq(uses[12359].turnin, nil); T.eq(uses[1], nil)
end)

T.test("darkmoon uses: a recipe whose data is missing marks the index incomplete", function()
	local turnins = { [15994] = { n = 6, t = 5 } }
	local _, complete = O.DarkmoonUses(turnins, function() return { false } end)
	T.eq(complete, false)
end)

T.test("darkmoon uses: reagents of reagents count too (ore -> bar -> widget), each naming the hand-in item", function()
	local turnins = { [15994] = { n = 6, t = 5 } }
	local recipes = {
		[15994] = { { reagents = { { itemID = 12359, qty = 3 } } } }, -- widget <- thorium bar
		[12359] = { { reagents = { { itemID = 10620, qty = 1 } } } }, -- bar <- thorium ore
		[10620] = { { reagents = { { itemID = 15994, qty = 1 } } } }, -- a loop never runs forever
	}
	local uses = O.DarkmoonUses(turnins, function(id) return recipes[id] or {} end)
	T.eq(uses[12359].makes[1], 15994); T.eq(uses[10620].makes[1], 15994); T.eq(#uses[10620].makes, 1)
	T.eq(#uses[15994].makes, 0)
end)

T.test("darkmoon uses: stops a few steps down", function()
	local turnins = { [1] = { n = 1, t = 1 } }
	local recipes = { [1] = { { reagents = { { itemID = 2 } } } }, [2] = { { reagents = { { itemID = 3 } } } },
		[3] = { { reagents = { { itemID = 4 } } } }, [4] = { { reagents = { { itemID = 5 } } } } }
	local uses = O.DarkmoonUses(turnins, function(id) return recipes[id] or {} end)
	T.eq(uses[4].makes[1], 1); T.eq(uses[5], nil)
end)

-- CheapestMake: recipes[itemID] = {{reagents = {{itemID, qty}}, yield}}; prices per unit; makers = who can make what
local function makeDeps(recipes, prices, makers)
	return {
		recipes = function(id) return recipes[id] or {} end,
		price = function(list)
			local t = 0
			for _, r in ipairs(list) do
				if not prices[r.itemID] then return nil end
				t = t + prices[r.itemID] * r.qty
			end
			return t
		end,
		canMake = function(id) return makers[id] == true end,
	}
end
local WIDGET_RECIPES = {
	[15994] = { { reagents = { { itemID = 12359, qty = 3 }, { itemID = 14047, qty = 1 } }, yield = 1 } }, -- widget
	[12359] = { { reagents = { { itemID = 10620, qty = 1 } }, yield = 1 } }, -- thorium bar <- ore
}

T.test("cheapest make: a reagent is smelted from ore when that is cheaper and someone can", function()
	local deps = makeDeps(WIDGET_RECIPES, { [12359] = 50, [10620] = 20, [14047] = 10 }, { [12359] = true })
	local m = O.CheapestMake(15994, 2, deps)
	T.eq(m.total, 6 * 20 + 2 * 10)
	local got = {}
	for _, r in ipairs(m.reagents) do got[r.itemID] = r.qty end
	T.eq(got[10620], 6); T.eq(got[14047], 2); T.eq(got[12359], nil)
end)

T.test("cheapest make: bought as is when nobody can make the reagent or buying is cheaper", function()
	local m = O.CheapestMake(15994, 1, makeDeps(WIDGET_RECIPES, { [12359] = 50, [10620] = 20, [14047] = 10 }, {}))
	T.eq(m.total, 160)
	m = O.CheapestMake(15994, 1, makeDeps(WIDGET_RECIPES, { [12359] = 15, [10620] = 20, [14047] = 10 }, { [12359] = true }))
	T.eq(m.total, 55)
end)

T.test("cheapest make: a reagent with no price is made if it can be, else no cost", function()
	local m = O.CheapestMake(15994, 1, makeDeps(WIDGET_RECIPES, { [10620] = 20, [14047] = 10 }, { [12359] = true }))
	T.eq(m.total, 70)
	T.eq(O.CheapestMake(15994, 1, makeDeps(WIDGET_RECIPES, { [10620] = 20, [14047] = 10 }, {})), nil)
end)

T.test("cheapest make: yield and loops", function()
	local recipes = { [1] = { { reagents = { { itemID = 2, qty = 1 } }, yield = 5 } },
		[2] = { { reagents = { { itemID = 1, qty = 1 } }, yield = 1 } } }
	local m = O.CheapestMake(1, 6, makeDeps(recipes, { [2] = 10 }, { [1] = true, [2] = true }))
	T.eq(m.total, 20) -- 6 wanted, 5 per craft: 2 crafts
end)

T.test("orders: a writ is open once, and only from its tier's level (hotfixes of 2026-12-08)", function()
	local none = function() return false end
	T.eq(O.WritOpen({ r = 175, q = 1 }, 1, none), true)       -- Journeyman: any level
	T.eq(O.WritOpen({ r = 225, q = 1 }, 19, none), false)     -- Expert: level 20
	T.eq(O.WritOpen({ r = 225, q = 1 }, 20, none), true)
	T.eq(O.WritOpen({ r = 300, q = 1 }, 34, none), false)     -- Artisan: level 35
	T.eq(O.WritOpen({ r = 300, q = 1 }, 35, none), true)
	local done = function(q) return q == 7 end
	T.eq(O.WritOpen({ r = 175, q = 7 }, 60, done), false)     -- already fulfilled: one time only
	T.eq(O.WritOpen({ r = 175, q = 8 }, 60, done), true)
	T.eq(O.WritOpen({ r = 175 }, 60, done), true)             -- no quest ID: can't tell, stays
end)

T.test("orders: which of your characters can still take a writ", function()
	local none = function() return false end
	local chars = {
		Me = { faction = "Horde", level = 60 },
		Alt = { faction = "Horde", level = 40, writsDone = { [7] = true } },
		Low = { faction = "Horde", level = 15 },
		Old = { faction = "Horde" },                       -- recorded before levels were: level unknown
		Ally = { faction = "Alliance", level = 60 },       -- other faction: can't get it by mail
	}
	-- this character: live answers (isDone, level), not the record
	local w = O.WritTakers({ r = 175, q = 7 }, chars, "Me", "Horde", function(q) return q == 7 end, 60, true)
	T.eq(w.me, false)
	T.eq(table.concat(w.alts, ","), "Low,Old")         -- Alt did it; sorted by name
	w = O.WritTakers({ r = 225, q = 8 }, chars, "Me", "Horde", none, 60, true)
	T.eq(w.me, true)
	T.eq(table.concat(w.alts, ","), "Alt,Old")         -- Low is under 20; Old's level unknown: kept
	-- alts off: only this character
	w = O.WritTakers({ r = 225, q = 8 }, chars, "Me", "Horde", none, 60, false)
	T.eq(w.me, true); T.eq(#w.alts, 0)
	-- no records at all
	w = O.WritTakers({ r = 175, q = 9 }, nil, "Me", "Horde", none, 10, true)
	T.eq(w.me, true); T.eq(#w.alts, 0)
end)
