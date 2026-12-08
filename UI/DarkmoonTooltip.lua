local ADDON, ns = ...

-- Marks item tooltips (bags, bank, links, auction house) for the Darkmoon Faire: an item handed in for prize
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

-- Adds the marks; true when lines were added. Never raises, so a tooltip cannot break; the flag keeps one mark
-- per item until the tooltip clears (some items fire the hook twice).
function DarkmoonTooltip.OnItem(tooltip)
	if tooltip.dbfDarkmoonLine or not ns.DarkmoonData then return false end
	local ok, out = pcall(lines, tooltip)
	if not ok or not out or #out == 0 then return false end
	for _, text in ipairs(out) do tooltip:AddLine(text, COLOR[1], COLOR[2], COLOR[3], true) end
	tooltip.dbfDarkmoonLine = true
	return true
end

function DarkmoonTooltip.Clear(tooltip)
	tooltip.dbfDarkmoonLine = nil
end

for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
	if tooltip and tooltip.HookScript then tooltip:HookScript("OnTooltipCleared", DarkmoonTooltip.Clear) end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
		if tooltip == GameTooltip or tooltip == ItemRefTooltip then DarkmoonTooltip.OnItem(tooltip) end
	end)
elseif GameTooltip then
	for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
		tooltip:HookScript("OnTooltipSetItem", function(self)
			if DarkmoonTooltip.OnItem(self) then self:Show() end
		end)
	end
end
