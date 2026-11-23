local ADDON, ns = ...

-- Don't Be Fooled's own price record: the cheapest listing found by each of its auction house searches,
-- kept per realm and faction (each has its own auction house). Not a scan: only items the player searched.
-- Last resort after TradeSkillMaster and Auctionator, so players without either still get estimates.
local key

local function book()
	if not ns.db or not key then return nil end
	ns.db.prices[key] = ns.db.prices[key] or {}
	return ns.db.prices[key]
end

table.insert(ns.onLogin, function()
	if type(ns.db.prices) ~= "table" then ns.db.prices = {} end
	key = GetRealmName() .. "-" .. (UnitFactionGroup("player") or "")
end)

-- Every finished search updates the record; a failed or empty one keeps the previous price.
ns.AuctionSearch.OnResult = function(itemID, result)
	local b = book()
	if not b or result.failed then return end
	local low = ns.Cost.Lowest(result.listings)
	if low then b[itemID] = { p = low, t = result.time } end
end

local function entry(itemID)
	local b = book()
	local e = b and b[itemID]
	return type(e) == "table" and type(e.p) == "number" and e or nil
end

ns.Sources.Register("price", {
	name = "DBF",
	priority = 10,
	IsAvailable = function() return book() ~= nil end,
	GetUnitPrice = function(itemID)
		local e = entry(itemID)
		return e and e.p
	end,
	GetAge = function(itemID)
		local e = entry(itemID)
		return e and type(e.t) == "number" and (time() - e.t) or nil
	end,
})
