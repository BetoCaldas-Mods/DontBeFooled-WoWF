local ADDON, ns = ...

-- The vendor check verdict (Core/VendorCheck.lua), where to sell, for the Don't Be Fooled section of item tooltips
-- (UI/Tooltip.lua): bags, bank, links, auction house. A quest item that can be sold (VendorCheck.IsQuestItem) also
-- gets a yellow warning; a price-baited one (VendorCheck.SaleRef) a red one in capitals.
local VendorTooltip = {}
ns.VendorTooltip = VendorTooltip

local BIND_ON_PICKUP, BIND_QUEST = 1, 4
local QUEST_COLOR = { 1, 1, 0 }
local BAIT_COLOR = { 1, 0.15, 0.15 }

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
	local sale = ns.Sources.SaleRef(itemID)
	local verdict, detail = ns.VendorCheck.Message(ns.VendorCheck.Evaluate({
		vendor = vendor, price = sale.price, minProfit = settings.minProfit,
		saleRate = rate, soldPerDay = perDay, time = hour and hour * 60 + (minute or 0),
	}))
	return verdict, detail, ns.VendorCheck.IsQuestItem(classID, bind), sale
end

-- The verdict and its detail, and the yellow quest warning, as { {text, r, g, b} } for the Don't Be Fooled section
-- (UI/Tooltip.lua); nil when they don't apply.
function VendorTooltip.Lines(tooltip)
	local verdict, detail, quest, sale = line(tooltip)
	if not verdict then return nil end
	local out = { { text = verdict }, { text = detail } }
	if quest then out[#out + 1] = { text = ns.L.QUEST_ITEM_MARK, r = QUEST_COLOR[1], g = QUEST_COLOR[2], b = QUEST_COLOR[3] } end
	if sale and sale.baiting then
		local text = string.format(ns.L.BAIT_MARK, ns.Money.Format(sale.lowest),
			math.floor(sale.drop * 100 + 0.5), ns.Money.Format(sale.market))
		out[#out + 1] = { text = text, r = BAIT_COLOR[1], g = BAIT_COLOR[2], b = BAIT_COLOR[3] }
	end
	return out
end
