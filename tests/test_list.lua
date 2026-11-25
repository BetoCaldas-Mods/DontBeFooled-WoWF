local ns = T.ns({})
local fake = {
	[1] = { f = false, t = "INVTYPE_WRIST" },
	[2] = { f = 100, t = "INVTYPE_WRIST" },
	[3] = { f = false, t = "INVTYPE_WEAPON" },
	[4] = { f = false, t = "INVTYPE_2HWEAPON" },
	[5] = { f = false, t = "INVTYPE_SHIELD" },
	[6] = { f = false, t = "INVTYPE_HOLDABLE" },
	[7] = { f = false, t = "INVTYPE_CLOAK" },
	[8] = { f = false, o = 999, c = 1 }, -- a crafted item has no slot: never in the list
}
ns.Recipes = { Entry = function(id) return fake[id], "enchanting" end }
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
	T.eq(List.Add(l, 1), nil)
	T.eq(List.Add(l, 1), nil)
	T.eq(#l, 1)
	T.eq(List.Add(l, 2), 1)
	T.eq(List.Has(l, 1), false)
	T.eq(List.Has(l, 2), true)
	List.Add(l, 3)
	T.eq(List.Add(l, 4), 3)
	List.Add(l, 5)
	T.eq(List.Add(l, 6), 5)
	T.eq(List.Add(l, 7), nil)
	T.eq(#l, 4)
end)

T.test("list: unknown enchants are not added", function()
	local l = {}
	T.eq(List.Add(l, 999), nil)
	T.eq(#l, 0)
end)

T.test("list: remove", function()
	local l = { 1, 7 }
	List.Remove(l, 1)
	T.eq(#l, 1)
	T.eq(l[1], 7)
	List.Remove(l, 42)
	T.eq(#l, 1)
end)

T.test("list: sanitize drops unknown, duplicate and slot-clashing entries", function()
	local clean = List.Sanitize({ 2, 999, 2, "x", 1, 7 })
	T.eq(#clean, 2)
	T.eq(clean[1], 2)
	T.eq(clean[2], 7)
	T.eq(#List.Sanitize(nil), 0)
	T.eq(#List.Sanitize("junk"), 0)
end)

T.test("list: aggregate sums shared reagents", function()
	local agg = List.Aggregate({ 1, 3, 7 }, function(id)
		if id == 1 then return { { itemID = 10, qty = 2 }, { itemID = 11, qty = 1 } } end
		if id == 3 then return { { itemID = 10, qty = 3 } } end
		return nil
	end)
	T.eq(agg[10], 5)
	T.eq(agg[11], 1)
end)
