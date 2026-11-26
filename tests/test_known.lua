local ns = T.ns({ "Core/Known.lua" })
local K = ns.Known

local CHARS = {
	Me = { faction = "Horde", spells = { [3188] = true } },
	Alt = { faction = "Horde", spells = { [2329] = true } },
	Ally = { faction = "Alliance", spells = { [7777] = true } },
	Old = { spells = { [8888] = true } }, -- recorded before factions were saved
}

T.test("known: the current character knows it", function()
	T.eq(K.Crafter(CHARS, "Me", "Horde", { 3188 }, true), "player")
end)

T.test("known: only an alt of the same faction knows it", function()
	T.eq(K.Crafter(CHARS, "Me", "Horde", { 2329 }, true), "alt")
end)

T.test("known: alts do not count when the setting is off", function()
	T.eq(K.Crafter(CHARS, "Me", "Horde", { 2329 }, false), nil)
end)

T.test("known: an alt of the other faction does not count", function()
	T.eq(K.Crafter(CHARS, "Me", "Horde", { 7777 }, true), nil)
end)

T.test("known: an alt with no faction recorded counts", function()
	T.eq(K.Crafter(CHARS, "Me", "Horde", { 8888 }, true), "alt")
end)

T.test("known: nobody knows it, or there is no recipe", function()
	T.eq(K.Crafter(CHARS, "Me", "Horde", { 1 }, true), nil)
	T.eq(K.Crafter(CHARS, "Me", "Horde", {}, true), nil)
	T.eq(K.Crafter(nil, "Me", "Horde", { 3188 }, true), nil)
end)

T.test("known: the first known recipe of the list is returned with who knows it", function()
	local who, spellID = K.Crafter(CHARS, "Me", "Horde", { 1, 2329, 3188 }, true)
	T.eq(who, "player"); T.eq(spellID, 3188)
end)

T.test("known: recipes by crafted item, sorted", function()
	local index = K.OutputIndex({ alchemy = { [20] = { o = 500 }, [10] = { o = 500 }, [30] = { t = "INVTYPE_WRIST" } },
		smelting = { [40] = { o = 600 } } }, { { key = "alchemy" }, { key = "smelting" } })
	T.eq(#index[500], 2); T.eq(index[500][1], 10); T.eq(index[500][2], 20)
	T.eq(index[600][1], 40)
	T.eq(index[700], nil)
end)
