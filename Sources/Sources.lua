local ADDON, ns = ...

-- Pluggable price and inventory sources. Pure: no WoW API.
--
-- Today: prices from TSM (priority 100) or Auctionator (50); stock from TSM (100) or the addon's own record
-- (Stock.lua, 50). To add a source, create Sources/<Name>.lua, list it in the .toc after this file, and call:
--   ns.Sources.Register("price", { name = "...", priority = 50,
--       IsAvailable = function() return <addon loaded> end,
--       GetUnitPrice = function(itemID) return <copper or nil> end })
--   ns.Sources.Register("inventory", { name = "...", priority = 50, IsAvailable = ...,
--       GetOwned = function(itemID) return total, onThisCharacter, onOtherCharacters end })
--   ns.Sources.Register("sales", { name = "...", priority = 50, IsAvailable = ...,
--       GetSales = function(itemID) return saleRate, soldPerDay end })  -- region data, for the vendor check
--   ns.Sources.Register("disenchant", { name = "...", priority = 50, IsAvailable = ...,
--       GetDisenchantValue = function(itemID) return <copper or nil> end })  -- materials' value, for the bars
--   ns.Sources.Register("market", { name = "...", priority = 50, IsAvailable = ...,
--       GetMarket = function(itemID) return minBuyout, marketValue end })  -- for the vendor check
-- The available source with the highest priority is used. Nothing else in the addon changes.
local Sources = {}
ns.Sources = Sources

local registry = { price = {}, inventory = {}, sales = {}, disenchant = {}, market = {} }
local preferred = {}
local countAlts = true

-- name = nil restores plain priority order; an unknown name behaves the same way.
function Sources.SetPreferred(kind, name)
	preferred[kind] = name
end

function Sources.SetCountAlts(value)
	countAlts = value ~= false
end

-- The registered sources in the order they are asked: the preferred one first, the rest by priority.
local function ordered(kind)
	local list = registry[kind] or {}
	local name = preferred[kind]
	if not name then return list end
	local first
	for _, s in ipairs(list) do
		if s.name == name then first = s; break end
	end
	if not first then return list end
	local result = { first }
	for _, s in ipairs(list) do
		if s ~= first then result[#result + 1] = s end
	end
	return result
end

function Sources.Register(kind, source)
	local list = registry[kind]
	assert(list, "unknown source kind: " .. tostring(kind))
	list[#list + 1] = source
	table.sort(list, function(a, b) return a.priority > b.priority end)
end

function Sources.Get(kind)
	for _, s in ipairs(ordered(kind)) do
		local ok, available = pcall(s.IsAvailable)
		if ok and available then return s end
	end
	return nil
end

-- Copper per unit, or nil when no source knows the item. Sources are asked in priority order until one knows
-- the price. Also returns how old that price is in seconds (sources that know it define GetAge) and the source.
function Sources.UnitPrice(itemID)
	for _, s in ipairs(ordered("price")) do
		local ok, available = pcall(s.IsAvailable)
		if ok and available then
			local ok2, price = pcall(s.GetUnitPrice, itemID)
			if ok2 and type(price) == "number" and price > 0 then
				local age
				if s.GetAge then
					local ok3, a = pcall(s.GetAge, itemID)
					if ok3 and type(a) == "number" then age = a end
				end
				return price, age, s
			end
		end
	end
	return nil
end

-- total, on this character, on the account's other characters (bags + bank + mail).
function Sources.Owned(itemID)
	local s = Sources.Get("inventory")
	if not s then return 0, 0, 0 end
	local ok, total, player, alts = pcall(s.GetOwned, itemID)
	if not ok or type(total) ~= "number" then return 0, 0, 0 end
	if not countAlts then return player or 0, player or 0, 0 end
	return total, player or 0, alts or 0
end

-- Region sale rate (0 to 1) and sales per day, or nil when no available source knows both.
function Sources.Sales(itemID)
	for _, s in ipairs(ordered("sales")) do
		local ok, available = pcall(s.IsAvailable)
		if ok and available then
			local ok2, rate, perDay = pcall(s.GetSales, itemID)
			if ok2 and type(rate) == "number" and type(perDay) == "number" then return rate, perDay end
		end
	end
	return nil
end

-- The auction house min buyout and market value (copper; either may be nil), or nil when no available source knows
-- either.
function Sources.Market(itemID)
	for _, s in ipairs(ordered("market")) do
		local ok, available = pcall(s.IsAvailable)
		if ok and available then
			local ok2, minBuyout, market = pcall(s.GetMarket, itemID)
			local function num(v) return type(v) == "number" and v > 0 and v or nil end
			if ok2 and (num(minBuyout) or num(market)) then return num(minBuyout), num(market) end
		end
	end
	return nil
end

-- How long live listings seen at the auction house stay the sale price.
local LIVE_MAX_AGE = 600

-- The price a sale is judged on, and whether it is price baiting (ns.VendorCheck.SaleRef): the lowest listing and
-- the quantity median of the listings seen at the auction house in the last minutes (ns.AuctionSearch.Live), the
-- market source's min buyout and market value, or else the plain price source standing in for the min buyout.
function Sources.SaleRef(itemID)
	local live = ns.AuctionSearch and ns.AuctionSearch.Live and ns.AuctionSearch.Live(itemID, LIVE_MAX_AGE) or nil
	local minBuyout, market = Sources.Market(itemID)
	if not minBuyout and not market then minBuyout = Sources.UnitPrice(itemID) end
	return ns.VendorCheck.SaleRef({ live = live and live.lowest, wall = live and live.median, cheap = live and live.cheap,
		minBuyout = minBuyout, market = market })
end

-- Expected value of the materials from disenchanting one item (copper, before the auction house cut), or nil when
-- no available source knows it. Sources are asked in priority order until one gives a value above 0.
function Sources.DisenchantValue(itemID)
	for _, s in ipairs(ordered("disenchant")) do
		local ok, available = pcall(s.IsAvailable)
		if ok and available then
			local ok2, value = pcall(s.GetDisenchantValue, itemID)
			if ok2 and type(value) == "number" and value > 0 then return value end
		end
	end
	return nil
end
