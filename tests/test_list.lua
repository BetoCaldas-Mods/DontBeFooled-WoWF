local ns = T.ns({})
local fake = {
	[1] = { key = "enchanting", f = false, t = "INVTYPE_WRIST" },
	[2] = { key = "enchanting", f = 100, t = "INVTYPE_WRIST" },
	[3] = { key = "enchanting", f = false, t = "INVTYPE_WEAPON" },
	[4] = { key = "enchanting", f = false, t = "INVTYPE_2HWEAPON" },
	[5] = { key = "enchanting", f = false, t = "INVTYPE_SHIELD" },
	[6] = { key = "enchanting", f = false, t = "INVTYPE_HOLDABLE" },
	[7] = { key = "enchanting", f = false, t = "INVTYPE_CLOAK" },
	[7418] = { key = "enchanting", f = false, t = "INVTYPE_WRIST" },
	[100] = { key = "alchemy", f = false, o = 500, c = 1 },
	[101] = { key = "alchemy", f = false, o = 501, c = 1 },
	[200] = { key = "enchanting", f = false, o = 999, c = 1 }, -- a crafted enchanting item (rod)
}
ns.PROFESSIONS = { { key = "enchanting" }, { key = "alchemy" } }
ns.Recipes = { Entry = function(id)
	local e = fake[id]
	return e, e and e.key
end }
T.load("Core/List.lua", ns)
local List = ns.List

T.test("list: slot groups", function()
	T.eq(List.SlotGroup("INVTYPE_WEAPON"), "MAINHAND")
	T.eq(List.SlotGroup("INVTYPE_2HWEAPON"), "MAINHAND")
	T.eq(List.SlotGroup("INVTYPE_SHIELD"), "OFFHAND")
	T.eq(List.SlotGroup("INVTYPE_HOLDABLE"), "OFFHAND")
	T.eq(List.SlotGroup("INVTYPE_WRIST"), "INVTYPE_WRIST")
end)

T.test("list: one enchant per slot, replacing the old one", function()
	local l = {}
	T.eq(List.Add(l, 1, 1), nil)
	T.eq(List.Add(l, 1, 1), nil)
	T.eq(List.Count(l), 1)
	T.eq(List.Add(l, 2, 1), 1)
	T.eq(List.Has(l, 1), false)
	T.eq(List.Has(l, 2), true)
	List.Add(l, 3, 1)
	T.eq(List.Add(l, 4, 1), 3)
	List.Add(l, 5, 1)
	T.eq(List.Add(l, 6, 1), 5)
	T.eq(List.Add(l, 7, 1), nil)
	T.eq(List.Count(l), 4)
end)

T.test("list: gear enchants are always qty 1 and mat", function()
	local l = {}
	List.Add(l, 1, 5)
	T.eq(l.enchanting.items[1].qty, 1)
	T.eq(l.enchanting.items[1].mode, "mat")
	List.SetMode(l, 1, "ready")
	T.eq(l.enchanting.items[1].mode, "mat")
end)

T.test("list: unknown recipes are not added", function()
	local l = {}
	T.eq(List.Add(l, 999, 1), nil)
	T.eq(List.Count(l), 0)
end)

T.test("list: remove", function()
	local l = {}
	List.Add(l, 1, 1)
	List.Add(l, 7, 1)
	List.Remove(l, 1)
	T.eq(List.Count(l), 1)
	T.eq(List.Has(l, 7), true)
	List.Remove(l, 42)
	T.eq(List.Count(l), 1)
	List.Clear(l)
	T.eq(List.Count(l), 0)
end)

T.test("list: adding again only changes the quantity", function()
	local l = {}
	List.Add(l, 100, 10)
	List.Add(l, 100, 3)
	T.eq(#l.alchemy.items, 1)
	T.eq(l.alchemy.items[1].qty, 3)
	T.eq(l.alchemy.items[1].mode, "mat")
end)

T.test("list: block mode changes all items and the default", function()
	local l = {}
	List.Add(l, 100, 1)
	List.Add(l, 101, 2)
	List.SetBlockMode(l, "alchemy", "ready")
	T.eq(l.alchemy.items[1].mode, "ready")
	T.eq(l.alchemy.items[2].mode, "ready")
	T.eq(l.alchemy.default, "ready")
	List.Add(l, 200, 1)
	List.Add(l, 100, 1)
	local lists2 = { alchemy = l.alchemy }
	fake[102] = { key = "alchemy", f = false, o = 502, c = 1 }
	List.Add(lists2, 102, 1)
	T.eq(lists2.alchemy.items[3].mode, "ready")
	List.SetMode(lists2, 102, "mat")
	T.eq(lists2.alchemy.items[3].mode, "mat")
	fake[102] = nil
end)

T.test("list: normalize qty", function()
	T.eq(List.NormalizeQty(nil), 1)
	T.eq(List.NormalizeQty("abc"), 1)
	T.eq(List.NormalizeQty(0), 1)
	T.eq(List.NormalizeQty(-3), 1)
	T.eq(List.NormalizeQty(2.7), 2)
	T.eq(List.NormalizeQty(0.5), 1)
	T.eq(List.NormalizeQty(100000), 9999)
	T.eq(List.NormalizeQty(5), 5)
end)

T.test("list: migrate moves the old flat list into enchanting, once", function()
	local db = { list = { 7418, 999999 } }
	List.Migrate(db)
	T.eq(db.list, nil)
	T.eq(#db.lists.enchanting.items, 1)
	local it = db.lists.enchanting.items[1]
	T.eq(it.id, 7418)
	T.eq(it.qty, 1)
	T.eq(it.mode, "mat")
	List.Migrate(db)
	T.eq(#db.lists.enchanting.items, 1)
	T.eq(db.list, nil)
end)

T.test("list: blocks follow the profession order", function()
	local l = {}
	List.Add(l, 100, 1)
	List.Add(l, 1, 1)
	local b = List.Blocks(l)
	T.eq(#b, 2)
	T.eq(b[1].key, "enchanting")
	T.eq(b[2].key, "alchemy")
	T.eq(#b[2].items, 1)
end)

T.test("list: sanitize drops unknown, duplicate, wrong-block and slot-clashing entries", function()
	local clean = List.Sanitize({
		enchanting = { default = "bogus", items = {
			{ id = 2, qty = 4, mode = "ready" }, { id = 999 }, { id = 2 }, "x", { id = 1 }, { id = 7 }, { id = 100 } } },
		alchemy = { default = "ready", items = { { id = 100, qty = 0, mode = "x" } } },
	})
	T.eq(#clean.enchanting.items, 2)
	T.eq(clean.enchanting.default, "mat")
	T.eq(clean.enchanting.items[1].id, 2)
	T.eq(clean.enchanting.items[1].qty, 1)
	T.eq(clean.enchanting.items[1].mode, "mat")
	T.eq(clean.enchanting.items[2].id, 7)
	T.eq(clean.alchemy.items[1].qty, 1)
	T.eq(clean.alchemy.items[1].mode, "ready")
	T.eq(next(List.Sanitize(nil)), nil)
	T.eq(next(List.Sanitize("junk")), nil)
end)

T.test("list: aggregate sums shared reagents scaled by qty", function()
	local agg = List.Aggregate({ { id = 1, qty = 2 }, { id = 3, qty = 1 }, { id = 7, qty = 1 } }, function(id)
		if id == 1 then return { { itemID = 10, qty = 2 }, { itemID = 11, qty = 1 } } end
		if id == 3 then return { { itemID = 10, qty = 3 } } end
		return nil
	end)
	T.eq(agg[10], 7)
	T.eq(agg[11], 2)
end)

T.test("list: SetQty changes an entry and never adds one", function()
	local l = {}
	List.SetQty(l, 100, 5)
	T.eq(List.Has(l, 100), false)
	T.eq(List.Count(l), 0)
	List.Add(l, 100, 2)
	List.SetQty(l, 100, 7)
	T.eq(l.alchemy.items[1].qty, 7)
	List.SetQty(l, 100, 0)
	T.eq(l.alchemy.items[1].qty, 1)
	List.Remove(l, 100)
	List.SetQty(l, 100, 3) -- a qty box losing focus after the x click
	T.eq(List.Has(l, 100), false)
	List.Add(l, 1, 1)
	List.SetQty(l, 1, 4) -- gear enchant stays at 1
	T.eq(l.enchanting.items[1].qty, 1)
	List.Clear(l)
	List.SetQty(l, 1, 2)
	T.eq(List.Count(l), 0)
end)

-- Orders block (writs and crates). Crate 100 shares its number with an alchemy spell ID on purpose.
ns.OrderData = { writs = { [264011] = { i = 3391, n = 1, r = 75 } }, crates = { [248682] = { t = 1, fv = 5, o = { { 2447, 20 } } }, [100] = { t = 1, fv = 5, o = { { 1, 1 } } } } }

T.test("list orders: a crate is added once, its quantity updated", function()
	local l = {}
	List.AddOrder(l, "crate", 248682, 3)
	T.eq(List.HasOrder(l, "crate", 248682), true); T.eq(List.Count(l), 1)
	List.AddOrder(l, "crate", 248682, 5)
	T.eq(#l.orders.items, 1); T.eq(l.orders.items[1].qty, 5); T.eq(l.orders.items[1].mode, "mat")
	List.SetOrderQty(l, "crate", 248682, 0)
	T.eq(l.orders.items[1].qty, 1)
	List.RemoveOrder(l, "crate", 248682)
	T.eq(List.HasOrder(l, "crate", 248682), false); T.eq(l.orders, nil)
end)

T.test("list orders: a writ is always one, with its mode", function()
	local l = {}
	List.AddOrder(l, "writ", 264011, 4, "mat")
	T.eq(l.orders.items[1].qty, 1); T.eq(l.orders.items[1].mode, "mat")
	List.SetOrderMode(l, "writ", 264011, "ready")
	T.eq(l.orders.items[1].mode, "ready")
	List.SetOrderMode(l, "writ", 264011, "x")
	T.eq(l.orders.items[1].mode, "ready")
	List.AddOrder(l, "writ", 264011, 1)
	T.eq(l.orders.items[1].mode, "ready")
end)

T.test("list orders: recipes and orders with the same number never mix", function()
	local l = {}
	List.AddOrder(l, "crate", 100, 1)
	T.eq(List.Has(l, 100), false)
	List.Remove(l, 100)
	T.eq(List.HasOrder(l, "crate", 100), true)
	List.Add(l, 100, 2)
	T.eq(List.Has(l, 100), true); T.eq(List.HasOrder(l, "crate", 100), true); T.eq(List.Count(l), 2)
end)

T.test("list orders: the orders block comes after the professions", function()
	local l = {}
	List.AddOrder(l, "crate", 248682, 1)
	List.Add(l, 7418, 1)
	local blocks = List.Blocks(l)
	T.eq(#blocks, 2); T.eq(blocks[1].key, "enchanting"); T.eq(blocks[2].key, "orders")
end)

T.test("list orders: sanitize keeps only known, distinct orders", function()
	local clean = List.Sanitize({ orders = { items = {
		{ kind = "crate", id = 248682, qty = 2 }, { kind = "crate", id = 1, qty = 1 }, { kind = "x", id = 248682 },
		{ kind = "crate", id = 248682, qty = 9 }, { kind = "writ", id = 264011, qty = 3, mode = "bad" },
	} } })
	T.eq(#clean.orders.items, 2)
	T.eq(clean.orders.items[1].id, 248682); T.eq(clean.orders.items[1].qty, 2); T.eq(clean.orders.items[1].mode, "mat")
	T.eq(clean.orders.items[2].id, 264011); T.eq(clean.orders.items[2].qty, 1); T.eq(clean.orders.items[2].mode, "ready")
	T.eq(List.Sanitize({ orders = { items = {} } }).orders, nil)
end)

ns.DarkmoonData = { turnins = { [5134] = { n = 5, t = 1 } } }

T.test("list orders: a Darkmoon turn-in has a count of turn-ins and a mode", function()
	local l = {}
	List.AddOrder(l, "darkmoon", 5134, 2, "mat")
	T.eq(l.orders.items[1].qty, 2); T.eq(l.orders.items[1].mode, "mat")
	List.SetOrderQty(l, "darkmoon", 5134, 4)
	List.SetOrderMode(l, "darkmoon", 5134, "ready")
	T.eq(l.orders.items[1].qty, 4); T.eq(l.orders.items[1].mode, "ready")
	local clean = List.Sanitize({ orders = { items = { { kind = "darkmoon", id = 5134, qty = 3, mode = "x" },
		{ kind = "darkmoon", id = 1, qty = 1 } } } })
	T.eq(#clean.orders.items, 1); T.eq(clean.orders.items[1].qty, 3); T.eq(clean.orders.items[1].mode, "ready")
end)
