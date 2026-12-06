-- Who on the account can disenchant an item: item type, quality and the Enchanting rank its level asks for.
local ns = T.ns({ "Core/Disenchant.lua" })
local D = ns.Disenchant

T.test("disenchant: required skill by item level", function()
	local R = D.RequiredSkill
	T.eq(R(5), 1); T.eq(R(20), 1); T.eq(R(21), 25); T.eq(R(25), 25); T.eq(R(26), 50)
	T.eq(R(50), 150); T.eq(R(60), 200); T.eq(R(65), 225); T.eq(R(66), 250); T.eq(R(90), 250)
end)

T.test("disenchant: only green or better weapons and armor", function()
	T.eq(D.IsDisenchantable(2, 2), true); T.eq(D.IsDisenchantable(4, 4), true)
	T.eq(D.IsDisenchantable(4, 1), false); T.eq(D.IsDisenchantable(4, 5), false); T.eq(D.IsDisenchantable(0, 3), false)
end)

local CHARS = {
	Me = { faction = "Horde", enchanting = 100 },
	Alt = { faction = "Horde", enchanting = 300 },
	Ally = { faction = "Alliance", enchanting = 300 },
	Old = { faction = "Horde" }, -- recorded before 1.4.0
}

T.test("disenchant: the current character with enough skill", function()
	T.eq(D.WhoCan(CHARS, "Me", "Horde", 40, true, true), "player") -- 40 needs 100
end)

T.test("disenchant: an unbound item can go to a same-faction alt", function()
	T.eq(D.WhoCan(CHARS, "Me", "Horde", 60, false, true), "alt") -- 60 needs 200
end)

T.test("disenchant: a bound item only counts the current character", function()
	T.eq(D.WhoCan(CHARS, "Me", "Horde", 60, true, true), nil)
end)

T.test("disenchant: alts off, other faction, or no rank recorded", function()
	T.eq(D.WhoCan(CHARS, "Me", "Horde", 60, false, false), nil)
	T.eq(D.WhoCan({ Me = {}, Ally = CHARS.Ally }, "Me", "Horde", 60, false, true), nil)
	T.eq(D.WhoCan({ Me = {}, Old = CHARS.Old }, "Me", "Horde", 5, false, true), nil)
	T.eq(D.WhoCan(nil, "Me", "Horde", 5, false, true), nil)
end)
