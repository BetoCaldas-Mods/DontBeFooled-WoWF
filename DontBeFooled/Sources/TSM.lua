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
