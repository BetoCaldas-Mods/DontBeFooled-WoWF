local ADDON, ns = ...

-- The reagents to buy, one after another. Pure: no WoW API.
-- items = {{itemID=, need=}...}; need is the total the enchants use, so what to buy is worked out again at each
-- step from what is owned by then (bought in the meantime counts).
local BuyQueue = {}
ns.BuyQueue = BuyQueue

function BuyQueue.New(items)
	return { items = items or {}, pos = 0 }
end

-- Moves to the next item still short; returns item, quantity to buy, position. nil when the list is done.
-- owned(itemID) -> total owned.
function BuyQueue.Next(q, owned)
	while true do
		q.pos = q.pos + 1
		local item = q.items[q.pos]
		if not item then return nil end
		local qty = ns.Cost.ToBuy(item.need, (owned(item.itemID)))
		if qty > 0 then return item, qty, q.pos end
	end
end
