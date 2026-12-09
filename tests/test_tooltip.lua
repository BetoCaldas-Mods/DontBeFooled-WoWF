-- The Don't Be Fooled section of item tooltips: one header, then every line the addon has for the item.
local ns = {}
T.load("Core/Init.lua", ns)
local vendor, darkmoon = {}, {}
ns.VendorTooltip = { Lines = function() return vendor end }
ns.DarkmoonTooltip = { Lines = function() return darkmoon end }
T.load("UI/Tooltip.lua", ns)
local TT = ns.Tooltip

local function tooltip()
	local tt = { added = {} }
	function tt:AddLine(text, r, g, b) self.added[#self.added + 1] = { text = text, r = r, g = g, b = b } end
	return tt
end

T.test("tooltip: one header, then the vendor lines and the Darkmoon lines, indented", function()
	vendor = { { text = "Better to sell to the vendor" }, { text = "detail" } }
	darkmoon = { { text = "Darkmoon Faire: tier 1", r = 0.8, g = 0.55, b = 1 } }
	local tt = tooltip()
	T.eq(TT.OnItem(tt), true)
	T.eq(#tt.added, 4)
	T.eq(tt.added[1].text:find(ns.NAME, 1, true) ~= nil, true)
	T.eq(tt.added[2].text, "  Better to sell to the vendor")
	T.eq(tt.added[4].text, "  Darkmoon Faire: tier 1"); T.eq(tt.added[4].r, 0.8)
end)

T.test("tooltip: nothing to say, no header", function()
	vendor, darkmoon = nil, {}
	local tt = tooltip()
	T.eq(TT.OnItem(tt), false); T.eq(#tt.added, 0)
end)

T.test("tooltip: one section per tooltip build, even when the hook fires twice", function()
	vendor, darkmoon = { { text = "v" } }, nil
	local tt = tooltip()
	TT.OnItem(tt); TT.OnItem(tt)
	T.eq(#tt.added, 2)
	TT.Clear(tt)
	TT.OnItem(tt)
	T.eq(#tt.added, 4)
end)

T.test("tooltip: an error in one part keeps the others and never breaks the tooltip", function()
	ns.VendorTooltip.Lines = function() error("boom") end
	darkmoon = { { text = "d" } }
	local tt = tooltip()
	T.eq(TT.OnItem(tt), true)
	T.eq(#tt.added, 2); T.eq(tt.added[2].text, "  d")
end)
