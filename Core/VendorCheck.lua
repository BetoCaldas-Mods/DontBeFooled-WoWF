local ADDON, ns = ...

-- Auction house or vendor? Expected auction house income per unit against the vendor price. Pure: no WoW API.
--
-- With sale data (TradeSkillMaster): the listing length comes from the region's sales per day, the deposit is a
-- share of the vendor price for that length, and every failed listing loses its deposit. With a sale rate s the
-- average number of failed listings before a sale is (1 - s) / s, so
--   expected = price * (1 - AH_CUT) - deposit * (1 - s) / s
-- Without sale data only the auction house cut counts. Rates follow Classic 1.12; confirm them in game.
local VendorCheck = {}
ns.VendorCheck = VendorCheck

VendorCheck.AH_CUT = 0.05
VendorCheck.MIN_DEPOSIT = 1
VendorCheck.RATE = { [2] = 0.05, [8] = 0.20, [24] = 0.60 }

-- Price baiting: a few units listed under the usual price; other sellers undercut them, and the baiter buys up those
-- victims (cheapest first) and keeps the bait, which ends up above them. So the sign is the whole cheap block sitting
-- far under the wall, where most of the units are listed: a lowest listing more than BAIT_DROP under the quantity
-- median of the live listings. And the block must be small (under BAIT_SHARE of all the units listed): the baiter has
-- to buy every victim. A real fall fills the cheap block, even under a stale wall of old listings nobody buys.
VendorCheck.BAIT_DROP = 0.10
VendorCheck.BAIT_SHARE = 0.15

-- The lowest unit price of a set of listings ({price, qty}), or nil.
function VendorCheck.Lowest(listings)
	local low
	for _, l in ipairs(listings or {}) do
		if (l.qty or 0) > 0 and type(l.price) == "number" and (not low or l.price < low) then low = l.price end
	end
	return low
end

-- The quantity median of a set of listings: the unit price at which half of all the units listed are reached,
-- cheapest first. Nil without listings.
function VendorCheck.Median(listings)
	local rows, total = {}, 0
	for _, l in ipairs(listings or {}) do
		if (l.qty or 0) > 0 and type(l.price) == "number" then
			rows[#rows + 1] = l
			total = total + l.qty
		end
	end
	if total == 0 then return nil end
	table.sort(rows, function(x, y) return x.price < y.price end)
	local count = 0
	for _, l in ipairs(rows) do
		count = count + l.qty
		if count * 2 >= total then return l.price end
	end
end

-- Live listings boiled down: { lowest, median (the wall), cheap = share of the units listed more than BAIT_DROP under
-- the median }, or nil without listings.
function VendorCheck.Summary(listings)
	local lowest, median = VendorCheck.Lowest(listings), VendorCheck.Median(listings)
	if not lowest then return nil end
	local below, total = 0, 0
	for _, l in ipairs(listings) do
		if (l.qty or 0) > 0 and type(l.price) == "number" then
			total = total + l.qty
			if l.price < median * (1 - VendorCheck.BAIT_DROP) then below = below + l.qty end
		end
	end
	return { lowest = lowest, median = median, cheap = below / total }
end

-- The auction house price a sale is judged on. o = { live = lowest listing and wall = quantity median of the listings
-- seen in the last minutes, cheap = share of the units in the cheap block, minBuyout = TSM's DBMinBuyout, market = TSM's region market average } (copper, each may
-- be nil). The live lowest listing wins; without one, the lower of min buyout and market (an old min buyout spike
-- must not say "auction house"). Price baiting needs live listings: a lowest listing more than BAIT_DROP under the
-- wall, with under BAIT_SHARE of the units below that line; then the verdict trusts the wall. Returns { price, baiting, drop (0..1, when baiting), lowest, wall }.
function VendorCheck.SaleRef(o)
	local out = { lowest = o.live, wall = o.wall, baiting = false }
	if o.live and o.wall and o.wall > 0 and o.live < o.wall * (1 - VendorCheck.BAIT_DROP)
		and o.cheap and o.cheap < VendorCheck.BAIT_SHARE then
		out.baiting, out.drop, out.price = true, 1 - o.live / o.wall, o.wall
	elseif o.live then
		out.price = o.live
	elseif o.minBuyout and o.market then
		out.price = math.min(o.minBuyout, o.market)
	else
		out.price = o.minBuyout or o.market
	end
	return out
end

-- How long the auction house's post button stays covered when a price-baited item is put in the Sell tab.
VendorCheck.POST_WAIT = 5

-- The seconds left (rounded up) before a price-baited item may be posted, 0 once over, or nil when there is nothing
-- to warn about. st keeps the item and when its countdown began; a new marked item, or one put back after an unmarked
-- one, starts again.
function VendorCheck.PostWait(st, itemID, baiting, now)
	if not itemID or not baiting then st.item, st.start = nil, nil; return nil end
	if st.item ~= itemID then st.item, st.start = itemID, now end
	return math.max(0, math.ceil(VendorCheck.POST_WAIT - (now - st.start) - 1e-9))
end

-- An item of the Quest class (12) that is not bound to its quest (bind type 4) sells like any other item, but some
-- quest may still need it: the bars show it at its best destination and the tooltip warns.
local QUEST_CLASS, BIND_QUEST = 12, 4
function VendorCheck.IsQuestItem(classID, bindType)
	return classID == QUEST_CLASS and bindType ~= BIND_QUEST
end

-- Server times (minutes since midnight, end excluded) when 2 h listings sell well enough; outside them sales are slow.
VendorCheck.SHORT_WINDOWS = { { 11 * 60, 13 * 60 }, { 17 * 60, 23 * 60 } }

local function shortWindow(time)
	if not time then return true end
	for _, w in ipairs(VendorCheck.SHORT_WINDOWS) do
		if time >= w[1] and time < w[2] then return true end
	end
	return false
end

-- Listing length in hours for an item that sells this many times a day in the region, at this server time
-- (minutes since midnight; nil skips the time check).
function VendorCheck.Duration(soldPerDay, time)
	if soldPerDay >= 2 and shortWindow(time) then return 2 end
	if soldPerDay >= 1 then return 8 end
	return 24
end

function VendorCheck.Deposit(vendor, hours)
	return math.max(VendorCheck.MIN_DEPOSIT, math.floor(vendor * VendorCheck.RATE[hours]))
end

-- Expected auction house income per unit, and the listing length in hours (nil without sale data).
-- o as in Evaluate, but vendor may be 0 or nil (the deposit is then the minimum). Nil when the price is missing.
function VendorCheck.Expected(o)
	local price = o.price
	if type(price) ~= "number" or price <= 0 then return nil end
	local vendor = type(o.vendor) == "number" and o.vendor > 0 and o.vendor or 0
	local net = price * (1 - VendorCheck.AH_CUT)
	local s, perDay = o.saleRate, o.soldPerDay
	-- Data out of range (a rate above 1, negative sales) means a scale mistake: honest "unknown" beats a wrong verdict.
	if type(s) == "number" and s >= 0 and s <= 1 and type(perDay) == "number" and perDay >= 0 then
		local hours = VendorCheck.Duration(perDay, o.time)
		if s <= 0 then return -math.huge, hours end
		return net - VendorCheck.Deposit(vendor, hours) * (1 - s) / s, hours
	end
	return net, nil
end

-- o = { vendor, price, minProfit, saleRate?, soldPerDay?, time? }, copper per unit. Nil when either price is missing.
function VendorCheck.Evaluate(o)
	local vendor, price = o.vendor, o.price
	if type(vendor) ~= "number" or vendor <= 0 or type(price) ~= "number" or price <= 0 then return nil end
	local result = {}
	result.expected, result.hours = VendorCheck.Expected(o)
	if result.hours then result.saleRate = o.saleRate end
	result.vendor, result.minProfit = vendor, o.minProfit or 0
	result.loss = result.expected <= 0
	result.warn = result.expected < vendor * (1 + result.minProfit / 100)
	return result
end

local VENDOR_COLOR, AUCTION_COLOR, DETAIL_COLOR = "|cffff8040", "|cff40ff40", "|cffd0d0d0"

-- "71% more" / "12% less": expected auction house income against the vendor price.
local function margin(result)
	local m = math.floor((result.expected / result.vendor - 1) * 100 + 0.5)
	if m < 0 then return ns.L.MARGIN_LESS:format(-m), m end
	return ns.L.MARGIN_MORE:format(m), m
end

-- Two tooltip lines: the verdict (vendor in orange, auction house in green) and its detail; nil without a result. The
-- tooltip section's header (UI/Tooltip.lua) names the addon.
function VendorCheck.Message(result)
	if not result then return nil end
	local L, Money = ns.L, ns.Money
	local function money(copper, color) return Money.FormatColored(copper) .. color end
	local verdict, detail
	if not result.warn then
		verdict = result.hours and L.AH_VERDICT:format(result.hours) or L.AH_VERDICT_ANY
		verdict = AUCTION_COLOR .. verdict .. "|r"
		detail = L.AH_DETAIL:format(money(result.expected, DETAIL_COLOR), (margin(result)), money(result.vendor, DETAIL_COLOR))
	else
		verdict = VENDOR_COLOR .. L.VENDOR_VERDICT:format(money(result.vendor, VENDOR_COLOR)) .. "|r"
		local percent = result.hours and math.floor(result.saleRate * 100 + 0.5)
		if result.loss then
			detail = L.LOSS_DETAIL:format(result.hours, percent)
		else
			local text, m = margin(result)
			detail = L.VENDOR_DETAIL:format(money(result.expected, DETAIL_COLOR), text)
			if m >= 0 then detail = detail .. ", " .. L.BELOW_MIN:format(result.minProfit) end
			detail = detail .. "; " .. (result.hours and L.SELLS:format(result.hours, percent) or L.CHANCE_UNKNOWN)
		end
	end
	return verdict, DETAIL_COLOR .. detail .. "|r"
end

-- The minimum profit typed in the settings: whole numbers 0 to 999, else nil (the field keeps its old value).
function VendorCheck.ParseMinProfit(text)
	local digits = type(text) == "string" and text:match("^%s*(%d+)%s*$")
	local n = digits and tonumber(digits)
	if n and n <= 999 then return n end
	return nil
end
