local ns = T.ns({ "Core/Money.lua" })

T.test("money: formats copper, silver and gold, dropping empty units", function()
	T.eq(ns.Money.Format(594), "5s 94c")
	T.eq(ns.Money.Format(50), "50c")
	T.eq(ns.Money.Format(900), "9s")
	T.eq(ns.Money.Format(112400 + 40), "11g 24s 40c")
	T.eq(ns.Money.Format(10000), "1g")
	T.eq(ns.Money.Format(0), "0c")
end)

T.test("money: rounds fractional copper", function()
	T.eq(ns.Money.Format(49.6), "50c")
end)
