-- The addon's own price record and the source fallback chain.
local ns = T.ns({ "Core/Money.lua", "Core/Cost.lua", "Sources/Sources.lua" })

T.test("cost: lowest listing price", function()
	T.eq(ns.Cost.Lowest({ { price = 90, qty = 2 }, { price = 50, qty = 1 }, { price = 70, qty = 5 } }), 50)
	T.eq(ns.Cost.Lowest({ { price = 10, qty = 0 }, { price = 30, qty = 1 } }), 30)
	T.eq(ns.Cost.Lowest({}), nil)
	T.eq(ns.Cost.Lowest(nil), nil)
end)

-- Load Sources/History.lua against small stand-ins for the WoW API it touches.
local now = 1000000
time = function() return now end
GetRealmName = function() return "Realm" end
UnitFactionGroup = function() return "Horde" end
ns.onLogin = {}
ns.AuctionSearch = {}
ns.db = {}
T.load("Sources/History.lua", ns)
for _, fn in ipairs(ns.onLogin) do fn() end

T.test("history: records the cheapest listing of a finished search", function()
	ns.AuctionSearch.OnResult(10, { listings = { { price = 80, qty = 3 }, { price = 60, qty = 1 } }, time = now - 3600 })
	T.eq(ns.db.prices["Realm-Horde"][10].p, 60)
	local price, age, source = ns.Sources.UnitPrice(10)
	T.eq(price, 60); T.eq(age, 3600); T.eq(source.name, "DBF")
end)

T.test("history: failed or empty searches keep the previous price", function()
	ns.AuctionSearch.OnResult(10, { listings = {}, time = now, failed = true })
	ns.AuctionSearch.OnResult(10, { listings = {}, time = now })
	T.eq(ns.db.prices["Realm-Horde"][10].p, 60)
end)

T.test("sources: a higher source without the price falls back to the next one", function()
	ns.Sources.Register("price", { name = "Top", priority = 100, IsAvailable = function() return true end,
		GetUnitPrice = function(itemID) return itemID == 20 and 500 or nil end })
	local price, age, source = ns.Sources.UnitPrice(20)
	T.eq(price, 500); T.eq(age, nil); T.eq(source.name, "Top")
	price, age, source = ns.Sources.UnitPrice(10)
	T.eq(price, 60); T.eq(source.name, "DBF")
	T.eq(ns.Sources.UnitPrice(30), nil)
end)

time, GetRealmName, UnitFactionGroup = nil, nil, nil
