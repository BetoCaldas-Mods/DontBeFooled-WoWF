-- The destination bars: one icon per item, highest total first, and the ignore list.
local ns = T.ns({ "Core/Bars.lua" })
local B = ns.Bars

local E = {
	{ itemID = 1, count = 5, bag = 0, slot = 1, dest = "vendor", value = 10 },
	{ itemID = 1, count = 3, bag = 1, slot = 4, dest = "vendor", value = 10 },
	{ itemID = 2, count = 1, bag = 0, slot = 2, dest = "vendor", value = 70 },
	{ itemID = 3, count = 1, bag = 0, slot = 3, dest = "auction", value = 500 },
	{ itemID = 4, count = 1, bag = 0, slot = 5, dest = "vendor", value = 1 },
}

T.test("bars: one icon per item with the counts summed", function()
	local list = B.Build(E, "vendor", {}, false)
	T.eq(#list, 3); T.eq(list[1].itemID, 1); T.eq(list[1].count, 8); T.eq(list[1].total, 80)
	T.eq(list[1].bag, 0); T.eq(list[1].slot, 1)
end)

T.test("bars: highest total first, item ID breaks ties", function()
	local list = B.Build(E, "vendor", {}, false)
	T.eq(list[2].itemID, 2); T.eq(list[3].itemID, 4)
	local tie = B.Build({
		{ itemID = 9, count = 1, bag = 0, slot = 1, dest = "vendor", value = 5 },
		{ itemID = 8, count = 1, bag = 0, slot = 2, dest = "vendor", value = 5 },
	}, "vendor", {}, false)
	T.eq(tie[1].itemID, 8); T.eq(tie[2].itemID, 9)
end)

T.test("bars: only the asked destination", function()
	T.eq(#B.Build(E, "auction", {}, false), 1); T.eq(#B.Build(E, "disenchant", {}, false), 0)
end)

T.test("bars: ignored items are hidden, or shown marked", function()
	T.eq(#B.Build(E, "vendor", { [2] = true }, false), 2)
	local list = B.Build(E, "vendor", { [2] = true }, true)
	T.eq(#list, 3); T.eq(list[2].ignored, true); T.eq(list[1].ignored, nil)
end)

T.test("bars: toggling the ignore list", function()
	local ig = {}
	T.eq(B.ToggleIgnored(ig, 7), true); T.eq(ig[7], true)
	T.eq(B.ToggleIgnored(ig, 7), false); T.eq(ig[7], nil)
end)
