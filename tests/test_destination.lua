-- Each item's best destination: vendor, auction house or disenchant.
local ns = {}
T.load("Core/Init.lua", ns)
T.load("Core/Money.lua", ns)
T.load("Core/VendorCheck.lua", ns)
T.load("Core/Destination.lua", ns)
local DS = ns.Destination

local function C(o) o.minProfit = o.minProfit or 10; return DS.Choose(o) end

T.test("destination: auction below the minimum profit goes to the vendor", function()
	T.eq(C({ vendor = 100, price = 105 }), "vendor")
end)

T.test("destination: auction wins with no one to disenchant", function()
	local d, v = C({ vendor = 100, price = 200 }); T.eq(d, "auction"); T.eq(v, 190)
end)

T.test("destination: disenchant beats the auction house", function()
	local d, v = C({ vendor = 100, price = 200, disenchant = 300 }); T.eq(d, "disenchant"); T.eq(v, 285)
end)

T.test("destination: disenchant below the minimum profit loses to the vendor", function()
	T.eq(C({ vendor = 100, disenchant = 110 }), "vendor") -- 104.5 < 110
end)

T.test("destination: a tie goes to the auction house", function()
	T.eq(C({ vendor = 10, price = 200, disenchant = 200 }), "auction")
end)

T.test("destination: bound items never go to the auction house", function()
	T.eq(C({ vendor = 100, price = 900, bound = true }), "vendor")
	T.eq(C({ vendor = 100, price = 900, bound = true, disenchant = 300 }), "disenchant")
	T.eq(C({ vendor = 0, price = 900, bound = true }), nil)
end)

T.test("destination: no vendor price still goes to the auction house", function()
	local d, v = C({ vendor = 0, price = 50 }); T.eq(d, "auction"); T.eq(v, 47.5)
end)

T.test("destination: quest items and items with no price stay out", function()
	T.eq(C({ vendor = 100, price = 900, quest = true }), nil)
	T.eq(C({}), nil)
end)

T.test("destination: the auction value counts lost deposits like the tooltip", function()
	local d, v = C({ vendor = 7661, price = 9493, saleRate = 0.144, soldPerDay = 2.376, time = 12 * 60 })
	T.eq(d, "vendor"); T.eq(v, 7661) -- the turban: ~6741 at the auction house
end)
