local ns = T.ns({ "Core/Stock.lua", "Sources/Sources.lua" })
local S = ns.Stock

T.test("stock: counts bags, bank and mail, split between this character and alts", function()
	local chars = {
		Me = { bags = { [10] = 3 }, bank = { [10] = 2 }, mail = { [10] = 1, [11] = 5 } },
		Alt = { bags = { [10] = 4 }, mail = { [10] = 6 } },
		Other = { bank = { [11] = 9 } },
	}
	local total, player, alts = S.Count(chars, "Me", 10)
	T.eq(total, 16); T.eq(player, 6); T.eq(alts, 10)
	total, player, alts = S.Count(chars, "Me", 11)
	T.eq(total, 14); T.eq(player, 5); T.eq(alts, 9)
end)

T.test("stock: nothing recorded counts as zero", function()
	local total, player, alts = S.Count(nil, "Me", 10)
	T.eq(total, 0); T.eq(player, 0); T.eq(alts, 0)
	total = S.Count({ Me = { bags = "broken" }, Alt = 7 }, "Me", 10)
	T.eq(total, 0)
end)

T.test("stock: tally adds stacks of the same item and skips empty slots", function()
	local t = S.Tally({ { 10, 5 }, { nil, nil }, { 10, 3 }, { 11, 1 }, { 12, 0 } })
	T.eq(t[10], 8); T.eq(t[11], 1); T.eq(t[12], nil)
end)

T.test("auctionator: price through API v1 with the addon name as caller", function()
	local calledWith
	Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(caller, itemID)
		calledWith = caller
		return itemID == 10 and 1234 or nil
	end } } }
	T.load("Sources/Auctionator.lua", ns)
	T.eq(ns.Sources.Get("price").name, "Auctionator")
	T.eq(ns.Sources.UnitPrice(10), 1234)
	T.eq(calledWith, "DontBeFooled")
	T.eq(ns.Sources.UnitPrice(11), nil)
	Auctionator = nil
	T.eq(ns.Sources.Get("price"), nil)
end)
