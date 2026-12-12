-- Auction house or vendor: expected auction house income against the vendor price.
local ns = {}
T.load("Core/Init.lua", ns) -- the English texts
T.load("Core/Money.lua", ns)
T.load("Core/VendorCheck.lua", ns)
local VC = ns.VendorCheck

-- Without color codes, so tests can read the text.
local function plain(text) return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local NOON, AFTERNOON = 12 * 60, 14 * 60 -- server time in minutes: inside and outside the 2 h window

T.test("vendorcheck: duration by sold per day", function()
	T.eq(VC.Duration(2.376, NOON), 2); T.eq(VC.Duration(2, NOON), 2); T.eq(VC.Duration(1.99, NOON), 8)
	T.eq(VC.Duration(1, NOON), 8); T.eq(VC.Duration(0.99, NOON), 24); T.eq(VC.Duration(0, NOON), 24)
end)

T.test("vendorcheck: 2 h listings only 11:00-12:59 and 17:00-22:59 server time", function()
	T.eq(VC.Duration(5, 10 * 60 + 59), 8); T.eq(VC.Duration(5, 11 * 60), 2); T.eq(VC.Duration(5, 12 * 60 + 59), 2)
	T.eq(VC.Duration(5, 13 * 60), 8); T.eq(VC.Duration(5, 16 * 60 + 59), 8); T.eq(VC.Duration(5, 17 * 60), 2)
	T.eq(VC.Duration(5, 22 * 60 + 59), 2); T.eq(VC.Duration(5, 23 * 60), 8); T.eq(VC.Duration(5, 0), 8)
	T.eq(VC.Duration(5, nil), 2) -- no clock: the window is not checked
	T.eq(VC.Duration(0.5, AFTERNOON), 24)
end)

T.test("vendorcheck: deposit is a share of the vendor price, never below the minimum", function()
	T.eq(VC.Deposit(7661, 2), 383); T.eq(VC.Deposit(7661, 8), 1532); T.eq(VC.Deposit(7661, 24), 4596)
	T.eq(VC.Deposit(10, 2), 1) -- floor(0.5) = 0 -> MIN_DEPOSIT
end)

T.test("vendorcheck: turban (slow seller) says sell to the vendor", function()
	local r = VC.Evaluate({ vendor = 7661, price = 9493, minProfit = 10, saleRate = 0.144, soldPerDay = 2.376, time = NOON })
	T.eq(r.hours, 2); T.eq(r.warn, true); T.eq(r.loss, false)
	T.eq(math.floor(r.expected), 6741) -- 9018.35 - 383 * 0.856/0.144
	local verdict, detail = VC.Message(r)
	T.eq(plain(verdict), "Better to sell to the vendor: 76s 61c")
	T.eq(plain(detail), "Auction house: ~67s 42c, 12% less; 2 h listings sell 14% of the time") -- 6741.6 / 7661
end)

T.test("vendorcheck: fast seller with a good margin says sell at the auction house", function()
	local r = VC.Evaluate({ vendor = 500, price = 700, minProfit = 10, saleRate = 0.703, soldPerDay = 414, time = NOON })
	T.eq(r.warn, false)
	local verdict, detail = VC.Message(r)
	T.eq(plain(verdict), "Better to sell at the auction house, 2 h listing")
	T.eq(plain(detail), "Expect ~6s 54c, 31% more than the vendor (5s)") -- 654.4 / 500
end)

T.test("vendorcheck: outside the 2 h window a fast seller is listed for 8 h", function()
	local r = VC.Evaluate({ vendor = 500, price = 700, minProfit = 10, saleRate = 0.703, soldPerDay = 414, time = AFTERNOON })
	T.eq(r.hours, 8)
	local verdict, detail = VC.Message(r)
	T.eq(plain(verdict), "Better to sell at the auction house, 8 h listing")
	T.eq(plain(detail), "Expect ~6s 23c, 25% more than the vendor (5s)") -- 665 - 100 * 0.297/0.703
end)

T.test("vendorcheck: no sale data compares the percentage only", function()
	local r = VC.Evaluate({ vendor = 500, price = 700, minProfit = 10 })
	T.eq(r.hours, nil)
	local verdict, detail = VC.Message(r)
	T.eq(plain(verdict), "Better to sell at the auction house")
	T.eq(plain(detail), "Expect ~6s 65c, 33% more than the vendor (5s)")
	r = VC.Evaluate({ vendor = 500, price = 560, minProfit = 10 }) -- 532: more, but under the minimum
	T.eq(r.warn, true)
	verdict, detail = VC.Message(r)
	T.eq(plain(verdict), "Better to sell to the vendor: 5s")
	T.eq(plain(detail), "Auction house: ~5s 32c, 6% more, below your 10% minimum; sale chance unknown")
	r = VC.Evaluate({ vendor = 500, price = 500, minProfit = 10, saleRate = 0.5 }) -- half the data counts as none
	T.eq(r.hours, nil)
end)

T.test("vendorcheck: never sells is a loss, never a negative money string", function()
	local r = VC.Evaluate({ vendor = 7661, price = 9493, minProfit = 10, saleRate = 0, soldPerDay = 0.1 })
	T.eq(r.warn, true); T.eq(r.loss, true); T.eq(r.hours, 24)
	local verdict, detail = VC.Message(r)
	T.eq(plain(verdict), "Better to sell to the vendor: 76s 61c")
	T.eq(plain(detail), "Auction house loses money: 24 h listings sell 0% of the time")
	r = VC.Evaluate({ vendor = 7661, price = 9493, minProfit = 10, saleRate = 0.05, soldPerDay = 0.1 })
	T.eq(r.loss, true); T.eq(select(2, VC.Message(r)):find("-", 1, true), nil)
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

T.test("vendorcheck: minimum profit typed in the settings", function()
	T.eq(VC.ParseMinProfit("30"), 30); T.eq(VC.ParseMinProfit("0"), 0); T.eq(VC.ParseMinProfit(" 15 "), 15)
	T.eq(VC.ParseMinProfit("007"), 7); T.eq(VC.ParseMinProfit("999"), 999)
	T.eq(VC.ParseMinProfit(""), nil); T.eq(VC.ParseMinProfit("abc"), nil); T.eq(VC.ParseMinProfit("-5"), nil)
	T.eq(VC.ParseMinProfit("1000"), nil); T.eq(VC.ParseMinProfit("2.5"), nil); T.eq(VC.ParseMinProfit(nil), nil)
end)

T.test("vendorcheck: a quest-class item that is not bound to a quest can still be sold", function()
	T.eq(VC.IsQuestItem(12, 0), true)   -- quest class, no binding: sold like anything else, marked
	T.eq(VC.IsQuestItem(12, 4), false)  -- bound to the quest: never sold, so never marked
	T.eq(VC.IsQuestItem(7, 0), false)   -- trade goods
	T.eq(VC.IsQuestItem(nil, nil), false)
end)

-- Listings seen at the auction house, from the screenshots: { {price, qty}, ... }.
local function L(rows) local out = {} for i, r in ipairs(rows) do out[i] = { price = r[1], qty = r[2] } end return out end
-- Thick Hide, 2nd screenshot: 4 at 5s 27c were the bait, 64 at 5s 14c its victims, the wall from 7s 60c up
-- (the rest of the 3602 further up the list).
local HIDE = L({ { 514, 64 }, { 527, 4 }, { 760, 19 }, { 779, 399 }, { 780, 9 }, { 785, 11 }, { 786, 17 }, { 790, 1 },
	{ 791, 263 }, { 980, 11 }, { 991, 78 }, { 992, 2 }, { 1045, 47 }, { 1051, 6 }, { 1052, 11 }, { 1055, 7 },
	{ 1073, 2 }, { 1074, 13 }, { 1275, 7 }, { 800, 2600 } })
-- Demonslaying Potion: a real fall, the volume right behind the cheapest listing.
local POTION = L({ { 11298, 1 }, { 11898, 9 }, { 11899, 31 }, { 12000, 41 }, { 12060, 44 }, { 12200, 43 },
	{ 13890, 26 }, { 13920, 11 }, { 13936, 1 }, { 14037, 2 } })

-- Beast Slaying Potion: a real fall under a stale wall; the cheap block holds a third of everything listed.
local BEAST = L({ { 3800, 189 }, { 3900, 47 }, { 3998, 19 }, { 3999, 26 }, { 4200, 5 }, { 4297, 14 }, { 4298, 46 },
	{ 4299, 25 }, { 4300, 32 }, { 4400, 90 }, { 4489, 220 }, { 4500, 25 }, { 4508, 5 }, { 4521, 251 }, { 4590, 129 },
	{ 4599, 38 }, { 4600, 44 }, { 4700, 4 }, { 4769, 52 }, { 4800, 73 }, { 5997, 2390 } })

T.test("vendorcheck: the lowest price and the quantity median of a set of listings", function()
	T.eq(VC.Lowest({ { price = 500, qty = 1 }, { price = 480, qty = 3 }, { price = 470, qty = 0 } }), 480)
	T.eq(VC.Lowest({}), nil); T.eq(VC.Lowest(nil), nil)
	-- the price at which half the units are reached, whatever order the listings come in
	T.eq(VC.Median(L({ { 300, 1 }, { 100, 1 }, { 200, 1 } })), 200)
	T.eq(VC.Median(L({ { 100, 10 }, { 900, 1 } })), 100)
	T.eq(VC.Median(L({ { 100, 1 }, { 900, 10 } })), 900)
	T.eq(VC.Median(POTION), 12060)
	T.eq(VC.Median({}), nil); T.eq(VC.Median(nil), nil)
end)

T.test("vendorcheck: the sale price is the live lowest listing, else the lower of min buyout and market", function()
	local r = VC.SaleRef({ live = 514, wall = 530, minBuyout = 779, market = 536 })
	T.eq(r.price, 514); T.eq(r.baiting, false)
	-- no live listings: TSM's min buyout can be an old spike, the market value caps it; never price baiting
	r = VC.SaleRef({ minBuyout = 779, market = 536 })
	T.eq(r.price, 536); T.eq(r.baiting, false)
	T.eq(VC.SaleRef({ minBuyout = 300, market = 1000 }).baiting, false)
	T.eq(VC.SaleRef({ minBuyout = 500, market = 536 }).price, 500)
	T.eq(VC.SaleRef({ minBuyout = 700 }).price, 700)
	T.eq(VC.SaleRef({ market = 700 }).price, 700)
	T.eq(VC.SaleRef({}).price, nil)
end)

T.test("vendorcheck: the summary of live listings: lowest, wall and the share of units in the cheap block", function()
	local s = VC.Summary(HIDE)
	T.eq(s.lowest, 514); T.eq(s.median >= 779, true); T.eq(s.cheap < 0.02, true)
	s = VC.Summary(BEAST)
	T.eq(s.lowest, 3800); T.eq(s.median, 5997); T.eq(s.cheap > 0.3, true)
	T.eq(VC.Summary({}), nil)
end)

T.test("vendorcheck: price baiting is a small cheap block more than 10% under the wall (the quantity median)", function()
	-- Thick Hide: the cheap block sits far under the wall
	local h = VC.Summary(HIDE)
	local r = VC.SaleRef({ live = h.lowest, wall = h.median, cheap = h.cheap, market = 541 })
	T.eq(r.baiting, true); T.eq(r.lowest, 514); T.eq(r.wall >= 779, true)
	T.eq(r.price, r.wall)                               -- the verdict trusts the wall, not the bait
	T.eq(r.drop > 0.3, true)
	-- Demonslaying Potion: the cheapest listing is about 6% under the median, a real fall, not bait
	local p = VC.Summary(POTION)
	r = VC.SaleRef({ live = p.lowest, wall = p.median, cheap = p.cheap, market = 13951 })
	T.eq(r.baiting, false); T.eq(r.price, 11298)
	-- Beast Slaying Potion: 37% under a stale wall, but a third of the units are down there: a real fall
	local b = VC.Summary(BEAST)
	r = VC.SaleRef({ live = b.lowest, wall = b.median, cheap = b.cheap })
	T.eq(r.baiting, false); T.eq(r.price, 3800)
	-- exactly 10% under is not enough; a cheap block of 15% or more is not bait
	T.eq(VC.SaleRef({ live = 900, wall = 1000, cheap = 0.01 }).baiting, false)
	T.eq(VC.SaleRef({ live = 899, wall = 1000, cheap = 0.01 }).baiting, true)
	T.eq(VC.SaleRef({ live = 899, wall = 1000, cheap = 0.149 }).baiting, true)
	T.eq(VC.SaleRef({ live = 899, wall = 1000, cheap = 0.15 }).baiting, false)
	T.eq(VC.SaleRef({ live = 899, wall = 1000 }).baiting, false)       -- share unknown: no warning
end)

T.test("vendorcheck: a price-baited item in the Sell tab holds the post button for 5 seconds", function()
	local st = {}
	T.eq(VC.PostWait(st, nil, false, 100), nil)              -- nothing in the Sell tab
	T.eq(VC.PostWait(st, 7, false, 100), nil)                -- not baiting
	T.eq(VC.PostWait(st, 7, true, 101), 5)                   -- marked: the countdown starts
	T.eq(VC.PostWait(st, 7, true, 102.2), 4)
	T.eq(VC.PostWait(st, 7, true, 105.9), 1)
	T.eq(VC.PostWait(st, 7, true, 106), 0)                   -- over: the button is free, the warning stays
	T.eq(VC.PostWait(st, 7, true, 200), 0)
	T.eq(VC.PostWait(st, 8, true, 201), 5)                   -- another marked item starts again
	VC.PostWait(st, 9, false, 202)                           -- an unmarked one in between
	T.eq(VC.PostWait(st, 8, true, 203), 5)                   -- back to the marked one: again
end)
