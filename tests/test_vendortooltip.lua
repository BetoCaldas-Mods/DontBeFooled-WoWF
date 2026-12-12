-- The vendor check line in item tooltips, against stand-ins for the WoW API it touches.
local ns = {}
T.load("Core/Init.lua", ns) -- the English texts
T.load("Core/Money.lua", ns)
T.load("Core/VendorCheck.lua", ns)

ITEM_SOULBOUND = "Soulbound"
GetGameTime = function() return 12, 0 end -- server time, inside the 2 h window
local items = {
	[10061] = { sell = 7661, bind = 2 }, -- turban, bind on equip
	[20] = { sell = 7661, bind = 1 },    -- bind on pickup
	[30] = { sell = 0, bind = 0 },       -- no vendor price
	[10450] = { sell = 396, bind = 0, class = 12 }, -- quest class, not bound: Undamaged Hippogryph Feather
}
ns.Compat = { GetItemInfo = function(id)
	local it = items[id]
	if not it then return nil end
	return "name", "link", 2, 46, 46, "Armor", "Cloth", 1, "INVTYPE_HEAD", 133134, it.sell, it.class or 4, 1, it.bind
end }
local sale = { price = 9493, baiting = false }
ns.Sources = {
	SaleRef = function() return sale end,
	Sales = function() return 0.144, 2.376 end,
}
ns.db = { settings = { vendorCheck = true, minProfit = 10 } }
T.load("UI/VendorTooltip.lua", ns)
local VT = ns.VendorTooltip

-- A tooltip named "TT" with the given left lines (line 1 is the item name).
local function tooltip(itemID, lines)
	local tt = {}
	lines = lines or { "Turban" }
	for i, text in ipairs(lines) do _G["TTTextLeft" .. i] = { GetText = function() return text end } end
	function tt:GetName() return "TT" end
	function tt:NumLines() return #lines end
	function tt:GetItem() return "Turban", itemID and ("|cff1eff00|Hitem:" .. itemID .. "::::|h[Turban]|h|r") end
	return tt
end

local function count(lines) return lines and #lines or 0 end

T.test("vendortooltip: slow bind-on-equip item gets the verdict and its detail", function()
	local lines = VT.Lines(tooltip(10061))
	T.eq(#lines, 2)
	T.eq(lines[1].text:find("to the vendor", 1, true) ~= nil, true)
	T.eq(lines[1].text:find("Don't Be Fooled", 1, true), nil) -- the section header names the addon
	T.eq(lines[2].text:find("2 h listings sell 14%", 1, true) ~= nil, true)
end)

T.test("vendortooltip: bound items get nothing", function()
	T.eq(count(VT.Lines(tooltip(20))), 0)
	T.eq(count(VT.Lines(tooltip(10061, { "Turban", "Soulbound", "Head" }))), 0)
end)

T.test("vendortooltip: no vendor price, no item or setting off gets nothing", function()
	T.eq(count(VT.Lines(tooltip(30))), 0)
	T.eq(count(VT.Lines(tooltip(nil))), 0)
	ns.db.settings.vendorCheck = false
	T.eq(count(VT.Lines(tooltip(10061))), 0)
	ns.db.settings.vendorCheck = true
end)

T.test("vendortooltip: a quest item that can be sold gets the verdict and a yellow quest warning", function()
	local lines = VT.Lines(tooltip(10450))
	T.eq(#lines, 3)
	T.eq(lines[1].text:find("auction house", 1, true) ~= nil, true) -- the verdict still follows the prices
	T.eq(lines[3].text, ns.L.QUEST_ITEM_MARK)
	T.eq(lines[3].r, 1); T.eq(lines[3].g, 1); T.eq(lines[3].b, 0)
	T.eq(#VT.Lines(tooltip(10061)), 2) -- not a quest item: no warning
end)

T.test("vendortooltip: price baiting adds a red warning in capitals", function()
	sale = { price = 536, baiting = true, lowest = 480, market = 536, drop = 0.104 }
	local lines = VT.Lines(tooltip(10061))
	local last = lines[#lines]
	T.eq(last.text:find("PRICE BAITING", 1, true) ~= nil, true)
	T.eq(last.text:find("10%", 1, true) ~= nil, true)
	T.eq(last.r, 1); T.eq(last.g < 0.3, true); T.eq(last.b < 0.3, true)
	sale = { price = 9493, baiting = false }
	lines = VT.Lines(tooltip(10061))
	T.eq(lines[#lines].text:find("PRICE BAITING", 1, true), nil)
end)
