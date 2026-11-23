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
