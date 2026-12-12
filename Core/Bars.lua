local ADDON, ns = ...

-- The destination bars' contents: bag slots grouped into one icon per item, and the ignore list. Pure: no WoW API.
local Bars = {}
ns.Bars = Bars

-- entries = { { itemID, count, bag, slot, dest, value }, ... }, one per bag slot, dest and value already chosen.
-- Returns the icons for dest: { itemID, count, bag, slot, value, total, ignored }, one per item (counts summed, the
-- first stack's bag and slot kept for the tooltip), highest total first, then by item ID. Ignored items are left
-- out, or kept with ignored = true when showIgnored. A price-baited entry (baiting = true) shows in the vendor and the
-- auction house bars alike, marked, whatever its destination.
-- order (optional, kept with Bars.Remember) holds the places icons had when last shown: they keep them, so icons
-- don't jump around while the window is open and prices come in; new ones go after them, highest total first.
function Bars.Build(entries, dest, ignored, showIgnored, order)
	ignored = ignored or {}
	local byItem, list = {}, {}
	for _, e in ipairs(entries or {}) do
		local here = e.dest == dest or (e.baiting and (dest == "vendor" or dest == "auction"))
		if here and (showIgnored or not ignored[e.itemID]) then
			local icon = byItem[e.itemID]
			if icon then
				icon.count = icon.count + e.count
			else
				icon = { itemID = e.itemID, count = e.count, bag = e.bag, slot = e.slot, value = e.value,
					ignored = ignored[e.itemID] and true or nil, baiting = e.baiting or nil }
				byItem[e.itemID] = icon
				list[#list + 1] = icon
			end
		end
	end
	for _, icon in ipairs(list) do icon.total = icon.value * icon.count end
	order = order or {}
	table.sort(list, function(a, b)
		local ra, rb = order[a.itemID], order[b.itemID]
		if ra and rb then return ra < rb end
		if ra or rb then return ra ~= nil end
		if a.total ~= b.total then return a.total > b.total end
		return a.itemID < b.itemID
	end)
	return list
end

-- Keeps the places of the icons just shown, for the next Bars.Build; items already placed keep theirs.
function Bars.Remember(order, list)
	local n = 0
	for _, r in pairs(order) do if r > n then n = r end end
	for _, icon in ipairs(list) do
		if not order[icon.itemID] then n = n + 1; order[icon.itemID] = n end
	end
end

-- Adds the item to the ignore list or takes it out; returns true when it is now ignored.
function Bars.ToggleIgnored(ignored, itemID)
	if ignored[itemID] then
		ignored[itemID] = nil
		return false
	end
	ignored[itemID] = true
	return true
end

-- What a right click on an icon does, the same as right clicking the bag item: "use" on the vendor bar (sells it),
-- "post" on the auction bar (opens it in the Sell tab); nothing on the disenchant bar, on an ignored item, or on a
-- price-baited one (selling now would hand the baiter a bargain).
local ACTS = { vendor = "use", auction = "post" }
function Bars.ClickAction(dest, ignored, baiting)
	if ignored or baiting then return nil end
	return ACTS[dest]
end

-- The secure macro behind a vendor icon. [nocombat]: the bar can't be updated or hidden in combat, so its icons may
-- point at a closed vendor or a slot that changed; in combat they use nothing.
function Bars.UseMacro(bag, slot)
	return ("/use [nocombat] %d %d"):format(bag, slot)
end

-- The locale key of the footer hint for a bar and view.
local HINTS = { vendor = "BAR_HINT_SELL", auction = "BAR_HINT_POST" }
function Bars.HintKey(dest, showIgnored)
	if showIgnored then return "BAR_HINT_UNIGNORE" end
	return HINTS[dest] or "BAR_HINT_IGNORE"
end
