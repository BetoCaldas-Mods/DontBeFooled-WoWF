local ADDON, ns = ...

-- The destination bars' contents: bag slots grouped into one icon per item, and the ignore list. Pure: no WoW API.
local Bars = {}
ns.Bars = Bars

-- entries = { { itemID, count, bag, slot, dest, value }, ... }, one per bag slot, dest and value already chosen.
-- Returns the icons for dest: { itemID, count, bag, slot, value, total, ignored }, one per item (counts summed, the
-- first stack's bag and slot kept for the tooltip), highest total first, then by item ID. Ignored items are left
-- out, or kept with ignored = true when showIgnored.
function Bars.Build(entries, dest, ignored, showIgnored)
	ignored = ignored or {}
	local byItem, list = {}, {}
	for _, e in ipairs(entries or {}) do
		if e.dest == dest and (showIgnored or not ignored[e.itemID]) then
			local icon = byItem[e.itemID]
			if icon then
				icon.count = icon.count + e.count
			else
				icon = { itemID = e.itemID, count = e.count, bag = e.bag, slot = e.slot, value = e.value,
					ignored = ignored[e.itemID] and true or nil }
				byItem[e.itemID] = icon
				list[#list + 1] = icon
			end
		end
	end
	for _, icon in ipairs(list) do icon.total = icon.value * icon.count end
	table.sort(list, function(a, b)
		if a.total ~= b.total then return a.total > b.total end
		return a.itemID < b.itemID
	end)
	return list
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
