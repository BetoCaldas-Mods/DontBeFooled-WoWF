local ADDON, ns = ...

-- Each item's best destination for the destination bars: sell to the vendor, sell at the auction house, or
-- disenchant. Pure: no WoW API.
--
-- The auction house value is the vendor check's expected income (cut, deposit, lost deposits). The disenchant value is
-- the materials' value minus the auction house cut (they still have to be sold). Either one only beats the vendor
-- when it gives at least the minimum profit over the vendor price; between them the higher wins, the auction house
-- on a tie (one step less).
local Destination = {}
ns.Destination = Destination

-- o = { vendor, price, minProfit, saleRate?, soldPerDay?, time?, bound?, quest?, disenchant? }, copper per unit.
-- disenchant is the raw materials' value, given only when someone on the account can disenchant the item.
-- Returns "vendor"|"auction"|"disenchant" and the value per unit, or nil when the item has no destination.
function Destination.Choose(o)
	if o.quest then return nil end
	local vendor = type(o.vendor) == "number" and o.vendor > 0 and o.vendor or 0
	local threshold = vendor * (1 + (o.minProfit or 0) / 100)
	local best, value
	if not o.bound then
		local expected = ns.VendorCheck.Expected(o)
		if expected and expected > 0 and expected >= threshold then best, value = "auction", expected end
	end
	if type(o.disenchant) == "number" and o.disenchant > 0 then
		local net = o.disenchant * (1 - ns.VendorCheck.AH_CUT)
		if net >= threshold and (not value or net > value) then best, value = "disenchant", net end
	end
	if best then return best, value end
	if vendor > 0 then return "vendor", vendor end
	return nil
end
