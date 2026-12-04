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

-- Listing length in hours for an item that sells this many times a day in the region.
function VendorCheck.Duration(soldPerDay)
	if soldPerDay >= 2 then return 2 end
	if soldPerDay >= 1 then return 8 end
	return 24
end

function VendorCheck.Deposit(vendor, hours)
	return math.max(VendorCheck.MIN_DEPOSIT, math.floor(vendor * VendorCheck.RATE[hours]))
end

-- o = { vendor, price, minProfit, saleRate?, soldPerDay? }, copper per unit. Nil when either price is missing.
function VendorCheck.Evaluate(o)
	local vendor, price = o.vendor, o.price
	if type(vendor) ~= "number" or vendor <= 0 or type(price) ~= "number" or price <= 0 then return nil end
	local net = price * (1 - VendorCheck.AH_CUT)
	local result = {}
	local s, perDay = o.saleRate, o.soldPerDay
	-- Data out of range (a rate above 1, negative sales) means a scale mistake: honest "unknown" beats a wrong verdict.
	if type(s) == "number" and s >= 0 and s <= 1 and type(perDay) == "number" and perDay >= 0 then
		result.hours, result.saleRate = VendorCheck.Duration(perDay), s
		if s <= 0 then
			result.expected = -math.huge
		else
			result.expected = net - VendorCheck.Deposit(vendor, result.hours) * (1 - s) / s
		end
	else
		result.expected = net
	end
	result.vendor = vendor
	result.loss = result.expected <= 0
	result.warn = result.expected < vendor * (1 + (o.minProfit or 0) / 100)
	return result
end

local COLOR = "|cffff8040"

-- The tooltip line, or nil when the auction house is worth it.
function VendorCheck.Message(result)
	if not result or not result.warn then return nil end
	local L, Money = ns.L, ns.Money
	local vendor = Money.FormatColored(result.vendor) .. COLOR
	local text
	if not result.hours then
		text = L.VENDOR_BETTER_UNKNOWN:format(vendor, Money.FormatColored(result.expected) .. COLOR)
	else
		local percent = math.floor(result.saleRate * 100 + 0.5)
		if result.loss then
			text = L.VENDOR_BETTER_LOSS:format(vendor, result.hours, percent)
		else
			text = L.VENDOR_BETTER:format(vendor, Money.FormatColored(result.expected) .. COLOR, result.hours, percent)
		end
	end
	return COLOR .. text .. "|r"
end
