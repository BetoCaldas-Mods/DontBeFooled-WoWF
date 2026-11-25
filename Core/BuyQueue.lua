local ADDON, ns = ...

-- The items to buy, one after another. Pure: no WoW API.
-- items = {{itemID=, need=, ready=}...}: need is the reagent total the crafts use (stock covers it), ready is a
-- quantity of the item bought as is (stock does not reduce it). What to buy is worked out again at each step from
-- what is owned by then, so what was bought in the meantime counts.
local BuyQueue = {}
ns.BuyQueue = BuyQueue

-- owned(itemID) -> total owned; read once per item here, as the starting stock.
function BuyQueue.New(items, owned)
	items = items or {}
	local startOwned = {}
	for i, item in ipairs(items) do
		startOwned[i] = owned and (owned(item.itemID)) or 0
	end
	return { items = items, pos = 0, startOwned = startOwned }
end

-- Moves to the next item still short; returns item, quantity to buy, position. nil when the list is done.
-- owned(itemID) -> total owned.
function BuyQueue.Next(q, owned)
	while true do
		q.pos = q.pos + 1
		local item = q.items[q.pos]
		if not item then return nil end
		local start = q.startOwned[q.pos] or 0
		local now = (owned(item.itemID)) or 0
		local qty = (item.ready or 0) + ns.Cost.ToBuy(item.need, start) - (now - start)
		if qty > 0 then return item, qty, q.pos end
	end
end

-- blocks = {{key=, reagents={[itemID]=qty}, ready={{itemID=, qty=}...}}...} (the shape Pricing.Blocks takes).
-- Returns {{itemID=, need=, ready=}...}: one entry per item, summed over the blocks, in order of first appearance
-- (inside a block: reagents by itemID, then the ready rows as given).
function BuyQueue.FromBlocks(blocks)
	local items, byID = {}, {}
	local function entry(id)
		local e = byID[id]
		if not e then
			e = { itemID = id, need = 0, ready = 0 }
			byID[id] = e
			items[#items + 1] = e
		end
		return e
	end
	for _, block in ipairs(blocks or {}) do
		local ids = {}
		for id in pairs(block.reagents or {}) do ids[#ids + 1] = id end
		table.sort(ids)
		for _, id in ipairs(ids) do
			local e = entry(id)
			e.need = e.need + block.reagents[id]
		end
		for _, row in ipairs(block.ready or {}) do
			local e = entry(row.itemID)
			e.ready = e.ready + row.qty
		end
	end
	return items
end
