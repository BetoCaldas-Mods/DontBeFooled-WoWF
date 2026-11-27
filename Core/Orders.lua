local ADDON, ns = ...

-- What Craftsman's Writs and Waylaid Crates cost, which ones show, and how they are grouped. Pure: prices, stock and
-- who knows which recipe come in through deps:
--   ready(itemID, qty) -> copper|nil        bought as is (stock not counted)
--   reagents({{itemID, qty}...}) -> copper|nil   stock counted; nil when one has no price
--   materials(itemID, qty) -> copper|nil    making qty of the item with its cheapest recipe
--   crafter(itemID) -> "player"|"alt"|nil   who knows a recipe for it
local Orders = {}
ns.Orders = Orders

-- The cheaper of buying ready-made and making it; making only counts when someone knows the recipe (crafter).
-- Returns { total, via = "ready"|"mat", craft = bool }, or nil when neither has a price. A tie goes to ready-made.
function Orders.ItemCost(readyTotal, matTotal, crafter)
	if not crafter then matTotal = nil end
	if not readyTotal and not matTotal then return nil end
	if matTotal and (not readyTotal or matTotal < readyTotal) then
		return { total = matTotal, via = "mat", craft = true }
	end
	return { total = readyTotal, via = "ready", craft = false }
end

-- One writ (data = ns.OrderData.writs[writID]); nil when the writ or its item has no cost.
function Orders.WritRow(writID, data, deps)
	local writCost = deps.ready(writID, 1)
	if not writCost then return nil end
	local qty = data.n or 1
	local crafter = deps.crafter(data.i)
	local item = Orders.ItemCost(deps.ready(data.i, qty), crafter and deps.materials(data.i, qty) or nil, crafter)
	if not item then return nil end
	local total = writCost + item.total
	return {
		kind = "writ", id = writID, itemID = data.i, qty = qty, rep = data.r, zone = data.z, npc = data.npc,
		crafter = crafter, writCost = writCost, item = item, total = total, per = math.floor(total / data.r + 0.5),
	}
end

-- One crate (data = ns.OrderData.crates[crateID]) times qty, filled with its cheapest priced option; nil when the
-- crate or every option has no price.
function Orders.CrateRow(crateID, data, qty, deps)
	qty = ns.List.NormalizeQty(tonumber(qty))
	local crateCost = deps.ready(crateID, qty)
	if not crateCost then return nil end
	local best, bestCost
	for _, o in ipairs(data.o or {}) do
		local cost = deps.reagents({ { o[1], o[2] * qty } })
		if cost and (not bestCost or cost < bestCost) then best, bestCost = o, cost end
	end
	if not best then return nil end
	local favor = data.fv * qty
	local total = crateCost + bestCost
	return {
		kind = "crate", id = crateID, tier = data.t, qty = qty, favor = favor, crateCost = crateCost,
		fill = { itemID = best[1], qty = best[2] * qty }, fillCost = bestCost, total = total,
		per = math.floor(total / favor + 0.5),
	}
end

-- Groups rows by keyOf(row): { {key, label = labelOf(key), items} }. Inside a group rows go by `per`, then id.
-- Groups follow `order` (a list of keys) when given, else their cheapest row first; the key false always goes last.
function Orders.Group(rows, keyOf, labelOf, order)
	local groups, byKey = {}, {}
	for _, r in ipairs(rows) do
		local key = keyOf(r)
		local g = byKey[key]
		if not g then
			g = { key = key, label = labelOf(key), items = {} }
			byKey[key] = g
			groups[#groups + 1] = g
		end
		g.items[#g.items + 1] = r
	end
	local function cheaper(a, b)
		if a.per ~= b.per then return a.per < b.per end
		return a.id < b.id
	end
	for _, g in ipairs(groups) do table.sort(g.items, cheaper) end
	local rank = {}
	for i, key in ipairs(order or {}) do rank[key] = i end
	table.sort(groups, function(a, b)
		if (a.key == false) ~= (b.key == false) then return b.key == false end
		if order then return (rank[a.key] or math.huge) < (rank[b.key] or math.huge) end
		if a.items[1].per ~= b.items[1].per then return a.items[1].per < b.items[1].per end
		return tostring(a.label) < tostring(b.label)
	end)
	return groups
end

-- Whether every word of the query appears in one of the names (game language or English).
function Orders.Matches(query, names)
	return ns.Search.Matches(query, table.concat(names, "\n"))
end
