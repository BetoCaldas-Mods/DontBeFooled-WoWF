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

local VENDOR_COLOR, AUCTION_COLOR = "|cffff8040", "|cff40ff40"

-- "+71%" / "-12%": expected auction house income over the vendor price.
local function margin(result)
	local m = math.floor((result.expected / result.vendor - 1) * 100 + 0.5)
	return (m > 0 and "+" or "") .. m .. "%"
end

-- The tooltip line: where to sell (vendor in orange, auction house in green), or nil without a result.
function VendorCheck.Message(result)
	if not result then return nil end
	local L, Money = ns.L, ns.Money
	local color = result.warn and VENDOR_COLOR or AUCTION_COLOR
	local vendor = Money.FormatColored(result.vendor) .. color
	local percent = result.hours and math.floor(result.saleRate * 100 + 0.5)
	local text
	if result.loss then
		text = L.VENDOR_BETTER_LOSS:format(vendor, result.hours, percent)
	else
		local ah = Money.FormatColored(result.expected) .. color
		if result.warn and result.hours then
			text = L.VENDOR_BETTER:format(vendor, ah, margin(result), result.hours, percent)
		elseif result.warn then
			text = L.VENDOR_BETTER_UNKNOWN:format(vendor, ah, margin(result))
		elseif result.hours then
			text = L.AUCTION_BETTER:format(ah, vendor, margin(result), result.hours, percent)
		else
			text = L.AUCTION_BETTER_UNKNOWN:format(ah, vendor, margin(result))
		end
	end
	return color .. text .. "|r"
end
