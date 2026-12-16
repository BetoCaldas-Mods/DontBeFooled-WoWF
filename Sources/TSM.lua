local ADDON, ns = ...

-- TradeSkillMaster: unit price from a custom price string, and the account's stock (bags + bank + mail of
-- this character and its alts; items posted on the auction house do not count).
local function available()
	return type(TSM_API) == "table" and TSM_API.GetCustomPriceValue ~= nil
end

ns.Sources.Register("price", {
	name = "TSM",
	priority = 100,
	IsAvailable = available,
	GetUnitPrice = function(itemID)
		local priceString = (ns.db and ns.db.priceString) or "first(DBMinBuyout, DBMarket)"
		return TSM_API.GetCustomPriceValue(priceString, "i:" .. itemID)
	end,
})

ns.Sources.Register("inventory", {
	name = "TSM",
	priority = 100,
	IsAvailable = function() return available() and TSM_API.GetPlayerTotals ~= nil end,
	GetOwned = function(itemID)
		local player, alts = TSM_API.GetPlayerTotals("i:" .. itemID)
		player, alts = player or 0, alts or 0
		return player + alts, player, alts
	end,
})

-- Region sale data for the vendor check. TSM returns custom price values rounded to whole numbers, so a sale rate of
-- 0.454 would come back as 0 (or nil). Its own tooltip asks for the value times 1000 and divides; so does this.
local function decimal(source, item)
	local v = TSM_API.GetCustomPriceValue(source .. " * 1000", item)
	return type(v) == "number" and v / 1000 or nil
end

ns.Sources.Register("sales", {
	name = "TSM",
	priority = 100,
	IsAvailable = available,
	GetSales = function(itemID)
		local item = "i:" .. itemID
		return decimal("DBRegionSaleRate", item), decimal("DBRegionSoldPerDay", item)
	end,
})

-- Min buyout and market value for the vendor check when no live listings were seen (Core/VendorCheck.lua). The market value is the
-- region's average (DBRegionMarketAvg), steadier than one realm's; the realm's DBMarket only when the region has none.
ns.Sources.Register("market", {
	name = "TSM",
	priority = 100,
	IsAvailable = available,
	GetMarket = function(itemID)
		local item = "i:" .. itemID
		return TSM_API.GetCustomPriceValue("DBMinBuyout", item),
			TSM_API.GetCustomPriceValue("first(DBRegionMarketAvg, DBMarket)", item)
	end,
})

-- Disenchant value for the destination bars: TSM's "Destroy" source (the expected materials times their price).
ns.Sources.Register("disenchant", {
	name = "TSM",
	priority = 100,
	IsAvailable = available,
	GetDisenchantValue = function(itemID)
		return TSM_API.GetCustomPriceValue("Destroy", "i:" .. itemID)
	end,
})
