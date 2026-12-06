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

-- What a right click on an icon does: "item" (the same as right clicking the bag item: sell at the vendor, open it in
-- the auction house Sell tab) on the vendor and auction bars; nothing on the disenchant bar or on an ignored item.
local ACTS = { vendor = true, auction = true }
function Bars.ClickAction(dest, ignored)
	if ACTS[dest] and not ignored then return "item" end
	return nil
end

-- The locale key of the footer hint for a bar and view.
local HINTS = { vendor = "BAR_HINT_SELL", auction = "BAR_HINT_POST" }
function Bars.HintKey(dest, showIgnored)
	if showIgnored then return "BAR_HINT_UNIGNORE" end
	return HINTS[dest] or "BAR_HINT_IGNORE"
end
