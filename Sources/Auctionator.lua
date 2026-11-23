local ADDON, ns = ...

-- Auctionator: the latest price it saw for the item (copper), through its public v1 API.
-- Used when TradeSkillMaster is not installed.
local function api()
	local a = type(Auctionator) == "table" and Auctionator.API and Auctionator.API.v1
	return type(a) == "table" and type(a.GetAuctionPriceByItemID) == "function" and a or nil
end

ns.Sources.Register("price", {
	name = "Auctionator",
	priority = 50,
	IsAvailable = function() return api() ~= nil end,
	GetUnitPrice = function(itemID)
		return api().GetAuctionPriceByItemID(ADDON, itemID)
	end,
})
