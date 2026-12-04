-- The vendor check line in item tooltips, against stand-ins for the WoW API it touches.
local ns = T.ns({ "Core/Money.lua", "Core/VendorCheck.lua" })
ns.L.VENDOR_BETTER = "Better to sell to the vendor: %s vs ~%s at the auction house (%d h, sells %d%%)"
ns.L.VENDOR_BETTER_UNKNOWN = "Better to sell to the vendor: %s vs ~%s at the auction house (sale chance unknown)"
ns.L.VENDOR_BETTER_LOSS = "Better to sell to the vendor: %s; the auction house loses money (%d h, sells %d%%)"

ITEM_SOULBOUND = "Soulbound"
local items = {
	[10061] = { sell = 7661, bind = 2 }, -- turban, bind on equip
	[20] = { sell = 7661, bind = 1 },    -- bind on pickup
	[30] = { sell = 0, bind = 0 },       -- no vendor price
}
ns.Compat = { GetItemInfo = function(id)
	local it = items[id]
	if not it then return nil end
	return "name", "link", 2, 46, 46, "Armor", "Cloth", 1, "INVTYPE_HEAD", 133134, it.sell, 4, 1, it.bind
end }
ns.Sources = {
	UnitPrice = function() return 9493 end,
	Sales = function() return 0.144, 2.376 end,
}
ns.db = { settings = { vendorCheck = true, minProfit = 10 } }
T.load("UI/VendorTooltip.lua", ns)
local VT = ns.VendorTooltip

-- A tooltip named "TT" with the given left lines (line 1 is the item name).
local function tooltip(itemID, lines)
	local tt = { added = {} }
	lines = lines or { "Turban" }
	for i, text in ipairs(lines) do _G["TTTextLeft" .. i] = { GetText = function() return text end } end
	function tt:GetName() return "TT" end
	function tt:NumLines() return #lines end
	function tt:GetItem() return "Turban", itemID and ("|cff1eff00|Hitem:" .. itemID .. "::::|h[Turban]|h|r") end
	function tt:AddLine(text) self.added[#self.added + 1] = text end
	return tt
end

T.test("vendortooltip: slow bind-on-equip item gets one warning line", function()
	local tt = tooltip(10061)
	T.eq(VT.OnItem(tt), true)
	T.eq(#tt.added, 1)
	T.eq(tt.added[1]:find("2 h, sells 14%", 1, true) ~= nil, true)
end)

T.test("vendortooltip: bound items get nothing", function()
	local tt = tooltip(20)
	VT.OnItem(tt); T.eq(#tt.added, 0)
	tt = tooltip(10061, { "Turban", "Soulbound", "Head" })
	VT.OnItem(tt); T.eq(#tt.added, 0)
end)

T.test("vendortooltip: no vendor price, no item or setting off gets nothing", function()
	local tt = tooltip(30); VT.OnItem(tt); T.eq(#tt.added, 0)
	tt = tooltip(nil); VT.OnItem(tt); T.eq(#tt.added, 0)
	ns.db.settings.vendorCheck = false
	tt = tooltip(10061); VT.OnItem(tt); T.eq(#tt.added, 0)
	ns.db.settings.vendorCheck = true
end)

T.test("vendortooltip: an error inside never breaks the tooltip", function()
	local saved = ns.Sources.UnitPrice
	ns.Sources.UnitPrice = function() error("boom") end
	local tt = tooltip(10061)
	T.eq(VT.OnItem(tt), false); T.eq(#tt.added, 0)
	ns.Sources.UnitPrice = saved
end)

T.test("vendortooltip: one line per tooltip build, even when the hook fires twice", function()
	local tt = tooltip(10061)
	VT.OnItem(tt); VT.OnItem(tt)
	T.eq(#tt.added, 1)
	VT.Clear(tt) -- the tooltip was cleared for a new build
	VT.OnItem(tt)
	T.eq(#tt.added, 2)
end)
