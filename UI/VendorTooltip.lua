local ADDON, ns = ...

-- Adds the vendor check verdict (Core/VendorCheck.lua), where to sell, to item tooltips: bags, bank, links, auction house.
-- A quest item that can be sold (VendorCheck.IsQuestItem) also gets a yellow warning.
local VendorTooltip = {}
ns.VendorTooltip = VendorTooltip

local BIND_ON_PICKUP, BIND_QUEST = 1, 4
local QUEST_COLOR = { 1, 1, 0 }

-- A bind-on-equip item that is already bound says so in a line of its own.
local function bound(tooltip)
	local name = tooltip.GetName and tooltip:GetName()
	if not name then return false end
	local marks = {}
	for _, key in ipairs({ "ITEM_SOULBOUND", "ITEM_ACCOUNTBOUND", "ITEM_BNETACCOUNTBOUND" }) do
		if type(_G[key]) == "string" then marks[_G[key]] = true end
	end
	for i = 2, tooltip:NumLines() do
		local line = _G[name .. "TextLeft" .. i]
		if line and marks[line:GetText() or ""] then return true end
	end
	return false
end

local function line(tooltip)
	local settings = ns.db and ns.db.settings
	if not settings or not settings.vendorCheck then return nil end
	local _, link = tooltip:GetItem()
	local itemID = link and tonumber(link:match("item:(%d+)"))
	if not itemID then return nil end
	local vendor = select(11, ns.Compat.GetItemInfo(itemID))
	local classID = select(12, ns.Compat.GetItemInfo(itemID))
	local bind = select(14, ns.Compat.GetItemInfo(itemID))
	if bind == BIND_ON_PICKUP or bind == BIND_QUEST or bound(tooltip) then return nil end
	local rate, perDay = ns.Sources.Sales(itemID)
	local hour, minute = GetGameTime() -- server time: 2 h listings only in the busy hours
	local verdict, detail = ns.VendorCheck.Message(ns.VendorCheck.Evaluate({
		vendor = vendor, price = ns.Sources.UnitPrice(itemID), minProfit = settings.minProfit,
		saleRate = rate, soldPerDay = perDay, time = hour and hour * 60 + (minute or 0),
	}))
	return verdict, detail, ns.VendorCheck.IsQuestItem(classID, bind)
end

-- Adds the verdict and its detail when they apply. True when lines were added; never raises, so a tooltip cannot
-- break. Some items (recipes) fire the hook twice in one build: the flag keeps it to one verdict until the tooltip clears.
function VendorTooltip.OnItem(tooltip)
	if tooltip.dbfVendorLine then return false end
	local ok, verdict, detail, quest = pcall(line, tooltip)
	if not ok or not verdict then return false end
	tooltip:AddLine(verdict, nil, nil, nil, true)
	tooltip:AddLine(detail, nil, nil, nil, true)
	if quest then tooltip:AddLine(ns.L.QUEST_ITEM_MARK, QUEST_COLOR[1], QUEST_COLOR[2], QUEST_COLOR[3], true) end
	tooltip.dbfVendorLine = true
	return true
end

function VendorTooltip.Clear(tooltip)
	tooltip.dbfVendorLine = nil
end

for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
	if tooltip and tooltip.HookScript then tooltip:HookScript("OnTooltipCleared", VendorTooltip.Clear) end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
		if tooltip == GameTooltip or tooltip == ItemRefTooltip then VendorTooltip.OnItem(tooltip) end
	end)
elseif GameTooltip then
	for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
		tooltip:HookScript("OnTooltipSetItem", function(self)
			if VendorTooltip.OnItem(self) then self:Show() end
		end)
	end
end
