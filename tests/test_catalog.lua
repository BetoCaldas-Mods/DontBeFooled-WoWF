local ns = T.ns({ "Core/Search.lua", "Core/Catalog.lua" })
local C = ns.Catalog

local function r(id, key, label, name, desc)
	return { spellID = id, categoryKey = key, category = label, name = name or ("R" .. id), desc = desc or "" }
end

local function keys(groups)
	local out = {}
	for i, g in ipairs(groups) do out[i] = g.key end
	return table.concat(out, ",")
end

T.test("catalog: groups keep the recipe order inside each group", function()
	local g = C.Group({ r(1, "a", "Alpha"), r(2, "b", "Beta"), r(3, "a", "Alpha") })
	T.eq(keys(g), "a,b")
	T.eq(#g[1].items, 2)
	T.eq(g[1].items[1].spellID, 1); T.eq(g[1].items[2].spellID, 3)
	T.eq(g[1].label, "Alpha")
end)

T.test("catalog: other groups are alphabetical by label, accents and case ignored", function()
	local g = C.Group({ r(1, "x", "poções"), r(2, "y", "Elixires"), r(3, "z", "Óleos"), r(4, "w", "frascos") })
	T.eq(keys(g), "y,w,z,x")
end)

T.test("catalog: first keys in their order, last keys at the end", function()
	local g = C.Group({ r(1, "CRAFTED", "Crafted items"), r(2, "INVTYPE_WRIST", "Bracers"),
		r(3, "INVTYPE_CLOAK", "Cloak"), r(4, "OTHER", "Aaa") },
		{ "INVTYPE_CLOAK", "INVTYPE_CHEST", "INVTYPE_WRIST" }, { "CRAFTED" })
	T.eq(keys(g), "INVTYPE_CLOAK,INVTYPE_WRIST,OTHER,CRAFTED")
end)

T.test("catalog: a recipe without a category goes to the unknown group", function()
	local g = C.Group({ { spellID = 1 } })
	T.eq(g[1].key, "?"); T.eq(g[1].label, "...")
	T.eq(#C.Group({}), 0)
end)

T.test("catalog: filter by name, description and English name", function()
	local list = { r(1, "a", "A", "Poção de Cura", "Restaura vida"), r(2, "a", "A", "Elixir", "Força"),
		r(3, "a", "A", "Óleo", "") }
	local english = function(id) return id == 3 and "Wizard Oil" or nil end
	T.eq(#C.Filter(list, "", english), 3)
	T.eq(#C.Filter(list, "   ", english), 3)
	T.eq(C.Filter(list, "pocao", english)[1].spellID, 1)
	T.eq(C.Filter(list, "forca", english)[1].spellID, 2)
	T.eq(C.Filter(list, "wizard", english)[1].spellID, 3)
	T.eq(#C.Filter(list, "wizard", nil), 0)
	T.eq(#C.Filter(list, "cura vida"), 1)
end)
