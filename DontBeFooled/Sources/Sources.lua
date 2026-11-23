local ADDON, ns = ...

-- Pluggable price and inventory sources. Pure: no WoW API.
--
-- To add a source (Auctionator, for example), create Sources/<Name>.lua, list it in the .toc after this
-- file, and call:
--   ns.Sources.Register("price", { name = "Auctionator", priority = 50,
--       IsAvailable = function() return Auctionator ~= nil end,
--       GetUnitPrice = function(itemID) return <copper or nil> end })
--   ns.Sources.Register("inventory", { name = "...", priority = 50, IsAvailable = ...,
--       GetOwned = function(itemID) return total, onThisCharacter, onOtherCharacters end })
-- The available source with the highest priority is used. Nothing else in the addon changes.
local Sources = {}
ns.Sources = Sources

local registry = { price = {}, inventory = {} }

function Sources.Register(kind, source)
	local list = registry[kind]
	assert(list, "unknown source kind: " .. tostring(kind))
	list[#list + 1] = source
	table.sort(list, function(a, b) return a.priority > b.priority end)
end

function Sources.Get(kind)
	for _, s in ipairs(registry[kind] or {}) do
		local ok, available = pcall(s.IsAvailable)
		if ok and available then return s end
	end
	return nil
end

-- Copper per unit, or nil when no source knows the item.
function Sources.UnitPrice(itemID)
	local s = Sources.Get("price")
	if not s then return nil end
	local ok, price = pcall(s.GetUnitPrice, itemID)
	if ok and type(price) == "number" and price > 0 then return price end
	return nil
end

-- total, on this character, on the account's other characters (bags + bank + mail).
function Sources.Owned(itemID)
	local s = Sources.Get("inventory")
	if not s then return 0, 0, 0 end
	local ok, total, player, alts = pcall(s.GetOwned, itemID)
	if not ok or type(total) ~= "number" then return 0, 0, 0 end
	return total, player or 0, alts or 0
end
