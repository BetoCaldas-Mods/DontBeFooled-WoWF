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

T.test("bars: right click sells at the vendor, posts at the auction house, only items not ignored", function()
	T.eq(B.ClickAction("vendor", false), "use"); T.eq(B.ClickAction("auction", nil), "post")
	T.eq(B.ClickAction("disenchant", false), nil)
	T.eq(B.ClickAction("vendor", true), nil); T.eq(B.ClickAction("auction", true), nil)
end)

T.test("bars: footer text by bar and view", function()
	T.eq(B.HintKey("vendor", false), "BAR_HINT_SELL"); T.eq(B.HintKey("auction", false), "BAR_HINT_POST")
	T.eq(B.HintKey("disenchant", false), "BAR_HINT_IGNORE")
	T.eq(B.HintKey("vendor", true), "BAR_HINT_UNIGNORE"); T.eq(B.HintKey("disenchant", true), "BAR_HINT_UNIGNORE")
end)

T.test("bars: the sell macro uses the bag slot, never in combat", function()
	T.eq(B.UseMacro(0, 5), "/use [nocombat] 0 5"); T.eq(B.UseMacro(4, 12), "/use [nocombat] 4 12")
end)

T.test("bars: a price-baited item shows in the vendor and auction bars, marked, and never acts", function()
	local e = {
		{ itemID = 7, count = 2, bag = 0, slot = 1, dest = "vendor", value = 536, baiting = true },
		{ itemID = 8, count = 1, bag = 0, slot = 2, dest = "vendor", value = 10 },
	}
	local v = B.Build(e, "vendor", {}, false)
	T.eq(#v, 2); T.eq(v[1].itemID, 7); T.eq(v[1].baiting, true)
	local a = B.Build(e, "auction", {}, false)
	T.eq(#a, 1); T.eq(a[1].itemID, 7); T.eq(a[1].baiting, true)
	T.eq(#B.Build(e, "disenchant", {}, false), 0)
	T.eq(B.ClickAction("vendor", false, true), nil); T.eq(B.ClickAction("auction", false, true), nil)
end)

T.test("bars: with an order kept from before, icons stay put when values change; new ones go after them", function()
	local order = {}
	local list = B.Build(E, "vendor", {}, false, order)
	T.eq(list[1].itemID, 1); T.eq(list[2].itemID, 2); T.eq(list[3].itemID, 4)
	B.Remember(order, list)
	-- item 4 is now worth far more (a live price came in), and item 9 shows up
	local changed = {
		{ itemID = 4, count = 1, bag = 0, slot = 5, dest = "vendor", value = 999 },
		{ itemID = 9, count = 1, bag = 0, slot = 6, dest = "vendor", value = 500 },
		{ itemID = 2, count = 1, bag = 0, slot = 2, dest = "vendor", value = 70 },
		{ itemID = 1, count = 5, bag = 0, slot = 1, dest = "vendor", value = 10 },
	}
	list = B.Build(changed, "vendor", {}, false, order)
	T.eq(list[1].itemID, 1); T.eq(list[2].itemID, 2); T.eq(list[3].itemID, 4); T.eq(list[4].itemID, 9)
	-- without an order, by value as before
	list = B.Build(changed, "vendor", {}, false)
	T.eq(list[1].itemID, 4)
end)
