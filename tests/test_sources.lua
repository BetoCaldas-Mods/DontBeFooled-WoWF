local ns = T.ns({ "Sources/Sources.lua" })
local S = ns.Sources

T.test("sources: nothing registered", function()
	T.eq(S.Get("price"), nil)
	T.eq(S.UnitPrice(1), nil)
	local total, player, alts = S.Owned(1)
	T.eq(total, 0); T.eq(player, 0); T.eq(alts, 0)
end)

local aAvailable = false
S.Register("price", { name = "A", priority = 10, IsAvailable = function() return aAvailable end, GetUnitPrice = function() return 7 end })
S.Register("price", { name = "B", priority = 5, IsAvailable = function() return true end, GetUnitPrice = function() return 42 end })

T.test("sources: highest priority available source wins", function()
	T.eq(S.Get("price").name, "B")
	T.eq(S.UnitPrice(1), 42)
	aAvailable = true
	T.eq(S.Get("price").name, "A")
	T.eq(S.UnitPrice(1), 7)
end)

T.test("sources: a source that errors is skipped for the next one", function()
	S.Register("inventory", { name = "Broken", priority = 1, IsAvailable = function() return true end, GetOwned = function() error("boom") end })
	S.Register("price", { name = "Broken", priority = 99, IsAvailable = function() return true end, GetUnitPrice = function() error("boom") end })
	local price, _, source = S.UnitPrice(1)
	T.eq(price, 7); T.eq(source.name, "A") -- "Broken" fails, "A" (priority 10) answers
	local total = S.Owned(1)
	T.eq(total, 0)
end)

T.test("sources: inventory totals", function()
	S.Register("inventory", { name = "Inv", priority = 50, IsAvailable = function() return true end, GetOwned = function() return 5, 2, 3 end })
	local total, player, alts = S.Owned(1)
	T.eq(total, 5); T.eq(player, 2); T.eq(alts, 3)
end)

T.test("sources: unknown kind is rejected", function()
	local ok = pcall(S.Register, "nope", { name = "X", priority = 1, IsAvailable = function() return true end })
	T.eq(ok, false)
end)

local tsmKnows, aucKnows = true, true
S.Register("price", { name = "FakeTSM", priority = 100, IsAvailable = function() return true end, GetUnitPrice = function() return tsmKnows and 1000 or nil end })
S.Register("price", { name = "FakeAuc", priority = 50, IsAvailable = function() return true end, GetUnitPrice = function() return aucKnows and 500 or nil end })

T.test("sources: preferred price source is asked first, then the rest by priority", function()
	T.eq(S.UnitPrice(1), 1000)
	S.SetPreferred("price", "FakeAuc")
	local price, _, source = S.UnitPrice(1)
	T.eq(price, 500); T.eq(source.name, "FakeAuc")
	T.eq(S.Get("price").name, "FakeAuc")
	aucKnows = false -- preferred does not know the item: falls back to priority order
	price, _, source = S.UnitPrice(1)
	T.eq(price, 1000); T.eq(source.name, "FakeTSM")
	S.SetPreferred("price", "NoSuchSource") -- unknown name = automatic
	T.eq(S.Get("price").name, "FakeTSM")
	S.SetPreferred("price", nil)
	aucKnows = true
	T.eq(S.UnitPrice(1), 1000)
end)

T.test("sources: counting alts off returns only this character", function()
	S.SetCountAlts(false)
	local total, player, alts = S.Owned(1)
	T.eq(total, 2); T.eq(player, 2); T.eq(alts, 0)
	S.SetCountAlts(true)
	total, player, alts = S.Owned(1)
	T.eq(total, 5); T.eq(player, 2); T.eq(alts, 3)
end)

-- Sale data (sale rate, sold per day) for the vendor check. Fresh namespace: nothing above leaks in.
local sales = T.ns({ "Sources/Sources.lua" }).Sources

T.test("sources: no sales source means no sale data", function()
	T.eq(sales.Sales(1), nil)
end)

T.test("sources: sale data needs both numbers, and an erroring source is skipped", function()
	sales.Register("sales", { name = "Broken", priority = 30, IsAvailable = function() return true end,
		GetSales = function() error("boom") end })
	sales.Register("sales", { name = "Half", priority = 20, IsAvailable = function() return true end,
		GetSales = function() return 0.144, nil end })
	T.eq(sales.Sales(1), nil)
	sales.Register("sales", { name = "Full", priority = 10, IsAvailable = function() return true end,
		GetSales = function() return 0.144, 2.376 end })
	local rate, perDay = sales.Sales(1)
	T.eq(rate, 0.144); T.eq(perDay, 2.376)
end)

-- Disenchant value, for the destination bars. Fresh namespace.
local de = T.ns({ "Sources/Sources.lua" }).Sources

T.test("sources: no disenchant source means no value", function()
	T.eq(de.DisenchantValue(1), nil)
end)

T.test("sources: disenchant value from the highest available source that knows it", function()
	de.Register("disenchant", { name = "Off", priority = 90, IsAvailable = function() return false end,
		GetDisenchantValue = function() return 999 end })
	de.Register("disenchant", { name = "Broken", priority = 80, IsAvailable = function() return true end,
		GetDisenchantValue = function() error("boom") end })
	de.Register("disenchant", { name = "Zero", priority = 70, IsAvailable = function() return true end,
		GetDisenchantValue = function() return 0 end })
	de.Register("disenchant", { name = "Low", priority = 10, IsAvailable = function() return true end,
		GetDisenchantValue = function() return 321 end })
	T.eq(de.DisenchantValue(1), 321)
end)

-- Market data (min buyout, market value) and the sale price built from it. Fresh namespace.
local mk = T.ns({ "Core/VendorCheck.lua", "Sources/Sources.lua" })

T.test("sources: no market source means no market data", function()
	T.eq(mk.Sources.Market(1), nil)
end)

T.test("sources: the sale price uses live listings, then the market source, then the plain price", function()
	local S = mk.Sources
	-- nothing at all
	T.eq(S.SaleRef(1).price, nil)
	-- only a plain price source (Auctionator, say): it stands in for the min buyout
	S.Register("price", { name = "P", priority = 1, IsAvailable = function() return true end,
		GetUnitPrice = function() return 700 end })
	T.eq(S.SaleRef(1).price, 700); T.eq(S.SaleRef(1).baiting, false)
	-- a market source: min buyout capped by the market value
	S.Register("market", { name = "M", priority = 10, IsAvailable = function() return true end,
		GetMarket = function() return 779, 536 end })
	local minBuyout, market = S.Market(1)
	T.eq(minBuyout, 779); T.eq(market, 536)
	T.eq(S.SaleRef(1).price, 536)
	-- live listings from the auction house: the cheapest one far under the wall is the bait
	mk.AuctionSearch = { Live = function(id) if id == 1 then return { lowest = 514, median = 779, cheap = 0.02 } end end }
	local r = S.SaleRef(1)
	T.eq(r.baiting, true); T.eq(r.lowest, 514); T.eq(r.wall, 779); T.eq(r.price, 779)
	mk.AuctionSearch = nil
end)
