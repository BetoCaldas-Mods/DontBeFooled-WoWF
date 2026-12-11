local ADDON, ns = ...

-- The Don't Be Fooled section of item tooltips (bags, bank, links, auction house): one header naming the addon, then
-- the lines its parts have for the item, indented: where to sell and the quest warning (UI/VendorTooltip.lua), the
-- Darkmoon Faire marks (UI/DarkmoonTooltip.lua). No lines, no header.
local Tooltip = {}
ns.Tooltip = Tooltip

local HEADER_COLOR = { 0.4, 0.8, 1 } -- the same blue as the addon name in chat messages
local INDENT = "  "

local function parts()
	return { ns.VendorTooltip, ns.DarkmoonTooltip }
end

-- Adds the section; true when it was added. Never raises, so a tooltip cannot break: a part that fails is left out.
-- The flag keeps one section per tooltip build (some items fire the hook twice) until the tooltip clears.
function Tooltip.OnItem(tooltip)
	if tooltip.dbfSection then return false end
	local all = {}
	for _, part in ipairs(parts()) do
		local ok, lines = pcall(part.Lines, tooltip)
		if ok and type(lines) == "table" then
			for _, l in ipairs(lines) do all[#all + 1] = l end
		end
	end
	if #all == 0 then return false end
	tooltip:AddLine(ns.NAME, HEADER_COLOR[1], HEADER_COLOR[2], HEADER_COLOR[3])
	for _, l in ipairs(all) do tooltip:AddLine(INDENT .. l.text, l.r, l.g, l.b, true) end
	tooltip.dbfSection = true
	return true
end

function Tooltip.Clear(tooltip)
	tooltip.dbfSection = nil
end

for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
	if tooltip and tooltip.HookScript then tooltip:HookScript("OnTooltipCleared", Tooltip.Clear) end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
		if tooltip == GameTooltip or tooltip == ItemRefTooltip then Tooltip.OnItem(tooltip) end
	end)
elseif GameTooltip then
	for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
		tooltip:HookScript("OnTooltipSetItem", function(self)
			if Tooltip.OnItem(self) then self:Show() end
		end)
	end
end
