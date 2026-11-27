local ns = T.ns({ "Core/TableLayout.lua" })
local L = ns.TableLayout

-- 1 px per UTF-8 character ("…" is one character too).
local function measure(s)
	local n = 0
	for _ in s:gmatch("[^\128-\191][\128-\191]*") do n = n + 1 end
	return n
end

T.test("table layout: natural widths take the widest cell or the minimum, plus padding", function()
	local widths, total = L.Natural({ { key = "a", min = 10 }, { key = "b", min = 10 } }, { a = { 30, 5 }, b = { 4 } }, 4)
	T.eq(widths[1], 38); T.eq(widths[2], 18); T.eq(total, 56)
end)

T.test("table layout: fitting takes the excess from the elastic columns only", function()
	local w = L.Fit({ 100, 50, 50 }, 160, { 1 })
	T.eq(w[1], 60); T.eq(w[2], 50); T.eq(w[3], 50)
end)

T.test("table layout: the excess is shared in proportion", function()
	local w = L.Fit({ 100, 100 }, 120, { 1, 2 })
	T.eq(w[1], 60); T.eq(w[2], 60)
end)

T.test("table layout: an elastic column never goes below 40", function()
	local w = L.Fit({ 100, 50 }, 60, { 1 })
	T.eq(w[1], 40); T.eq(w[2], 50)
end)

T.test("table layout: widths that fit stay as they are", function()
	local w = L.Fit({ 30, 20 }, 100, { 1 })
	T.eq(w[1], 30); T.eq(w[2], 20)
end)

T.test("table layout: middle ellipsis keeps the start and the end", function()
	T.eq(L.MiddleEllipsis("Badulaques de Aprendiz", 11, measure), "Badul…endiz")
end)

T.test("table layout: middle ellipsis never cuts an accented letter", function()
	T.eq(L.MiddleEllipsis("Poção de Proteção", 9, measure), "Poçã…eção")
end)

T.test("table layout: text that fits stays whole; no room at all gives only the ellipsis", function()
	T.eq(L.MiddleEllipsis("abc", 3, measure), "abc")
	T.eq(L.MiddleEllipsis("abc", 0, measure), "…")
	T.eq(L.MiddleEllipsis("abcdef", 1, measure), "…")
end)
