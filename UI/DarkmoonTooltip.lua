local ADDON, ns = ...

-- Marks for the Darkmoon Faire in the Don't Be Fooled section of item tooltips (UI/Tooltip.lua): an item handed in for prize
-- tickets, or a reagent of one that is crafted (ns.Orders.DarkmoonUses).
local DarkmoonTooltip = {}
ns.DarkmoonTooltip = DarkmoonTooltip

local COLOR = { 0.8, 0.55, 1 }

-- Built on the first tooltip; again while some recipe's data was still missing, or when recipes change.
local index
local function uses()
	if not index then
		local built, complete = ns.Orders.DarkmoonUses(ns.DarkmoonData.turnins, function(itemID)
			local list = {}
			for _, spellID in ipairs(ns.Recipes.ForOutput(itemID)) do list[#list + 1] = ns.Recipes.Get(spellID) or false end
			return list
		end)
		if not complete then return built end
		index = built
	end
	return index
end
ns.Recipes.OnUpdate(function() index = nil end)

local function lines(tooltip)
	local _, link = tooltip:GetItem()
	local itemID = link and tonumber(link:match("item:(%d+)"))
	local use = itemID and uses()[itemID]
	if not use then return nil end
	local out = {}
	if use.turnin then
		local tier = ns.DarkmoonData.tiers[use.turnin.t]
		out[#out + 1] = string.format(ns.L.DARKMOON_MARK_TURNIN, use.turnin.t, use.turnin.n, tier.tickets)
	end
	if #use.makes > 0 then
		local names = {}
		for i, id in ipairs(use.makes) do names[i] = ns.Recipes.ItemName(id) or "..." end
		out[#out + 1] = string.format(ns.L.DARKMOON_MARK_REAGENT, table.concat(names, ", "))
	end
	return out
end

-- The marks as { {text, r, g, b} } for the Don't Be Fooled section (UI/Tooltip.lua); nil when there are none.
function DarkmoonTooltip.Lines(tooltip)
	if not ns.DarkmoonData then return nil end
	local out = lines(tooltip)
	if not out then return nil end
	for i, text in ipairs(out) do out[i] = { text = text, r = COLOR[1], g = COLOR[2], b = COLOR[3] } end
	return out
end
