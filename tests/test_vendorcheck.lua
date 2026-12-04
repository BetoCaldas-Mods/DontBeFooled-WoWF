-- Auction house or vendor: expected auction house income against the vendor price.
local ns = T.ns({ "Core/Money.lua", "Core/VendorCheck.lua" })
ns.L.VENDOR_BETTER = "Better to sell to the vendor: %s vs ~%s at the auction house (%d h, sells %d%%)"
ns.L.VENDOR_BETTER_UNKNOWN = "Better to sell to the vendor: %s vs ~%s at the auction house (sale chance unknown)"
ns.L.VENDOR_BETTER_LOSS = "Better to sell to the vendor: %s; the auction house loses money (%d h, sells %d%%)"
local VC = ns.VendorCheck

T.test("vendorcheck: duration by sold per day", function()
	T.eq(VC.Duration(2.376), 2); T.eq(VC.Duration(2), 2); T.eq(VC.Duration(1.99), 8)
	T.eq(VC.Duration(1), 8); T.eq(VC.Duration(0.99), 24); T.eq(VC.Duration(0), 24)
end)

T.test("vendorcheck: deposit is a share of the vendor price, never below the minimum", function()
	T.eq(VC.Deposit(7661, 2), 383); T.eq(VC.Deposit(7661, 8), 1532); T.eq(VC.Deposit(7661, 24), 4596)
	T.eq(VC.Deposit(10, 2), 1) -- floor(0.5) = 0 -> MIN_DEPOSIT
end)

T.test("vendorcheck: turban (slow seller) warns", function()
	local r = VC.Evaluate({ vendor = 7661, price = 9493, minProfit = 10, saleRate = 0.144, soldPerDay = 2.376 })
	T.eq(r.hours, 2); T.eq(r.warn, true); T.eq(r.loss, false)
	T.eq(math.floor(r.expected), 6741) -- 9018.35 - 383 * 0.856/0.144
	T.eq(VC.Message(r):find("14%", 1, true) ~= nil, true)
end)

T.test("vendorcheck: fast seller with a good margin does not warn", function()
	local r = VC.Evaluate({ vendor = 500, price = 700, minProfit = 10, saleRate = 0.703, soldPerDay = 414 })
	T.eq(r.warn, false); T.eq(VC.Message(r), nil)
end)

T.test("vendorcheck: no sale data compares the percentage only", function()
	local r = VC.Evaluate({ vendor = 500, price = 500, minProfit = 10 })
	T.eq(r.hours, nil); T.eq(r.expected, 475); T.eq(r.warn, true)
	T.eq(VC.Message(r):find("unknown", 1, true) ~= nil, true)
	r = VC.Evaluate({ vendor = 500, price = 500, minProfit = 10, saleRate = 0.5 }) -- half the data counts as none
	T.eq(r.hours, nil)
end)

T.test("vendorcheck: never sells is a loss, never a negative money string", function()
	local r = VC.Evaluate({ vendor = 7661, price = 9493, minProfit = 10, saleRate = 0, soldPerDay = 0.1 })
	T.eq(r.warn, true); T.eq(r.loss, true); T.eq(r.hours, 24)
	T.eq(VC.Message(r):find("-", 1, true), nil)
	r = VC.Evaluate({ vendor = 7661, price = 9493, minProfit = 10, saleRate = 0.05, soldPerDay = 0.1 })
	T.eq(r.loss, true); T.eq(VC.Message(r):find("-", 1, true), nil)
end)

T.test("vendorcheck: threshold is strict", function()
	local r = VC.Evaluate({ vendor = 95, price = 100, minProfit = 0 }) -- 95 vs 95
	T.eq(r.warn, false)
end)

T.test("vendorcheck: nothing to say without both prices", function()
	T.eq(VC.Evaluate({ vendor = 0, price = 100, minProfit = 10 }), nil)
	T.eq(VC.Evaluate({ vendor = 100, minProfit = 10 }), nil)
end)

T.test("vendorcheck: sale data on the wrong scale counts as none", function()
	local r = VC.Evaluate({ vendor = 7661, price = 9493, minProfit = 10, saleRate = 144, soldPerDay = 2376 })
	T.eq(r.hours, nil)
	r = VC.Evaluate({ vendor = 7661, price = 9493, minProfit = 10, saleRate = 0.144, soldPerDay = -1 })
	T.eq(r.hours, nil)
end)
