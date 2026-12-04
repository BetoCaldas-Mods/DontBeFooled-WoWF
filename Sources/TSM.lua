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

-- Region sale data for the vendor check. TSM's tooltip shows the sale rate as 0.144 and sales per day as 2.376;
-- normalize is where a different API scale would be corrected (checked in game).
local function normalize(v)
	return v
end

ns.Sources.Register("sales", {
	name = "TSM",
	priority = 100,
	IsAvailable = available,
	GetSales = function(itemID)
		local item = "i:" .. itemID
		local rate = TSM_API.GetCustomPriceValue("DBRegionSaleRate", item)
		local perDay = TSM_API.GetCustomPriceValue("DBRegionSoldPerDay", item)
		if type(rate) ~= "number" or type(perDay) ~= "number" then return nil end
		return normalize(rate), normalize(perDay)
	end,
})
