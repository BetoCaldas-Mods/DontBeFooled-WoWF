local ADDON, ns = ...

-- What a reagent costs, listing by listing. Pure: no WoW API.
local Cost = {}
ns.Cost = Cost

function Cost.ToBuy(need, owned)
	local n = (need or 0) - (owned or 0)
	return n > 0 and n or 0
end

-- listings: {{price=copper per unit, qty=}...} in any order.
-- Returns { parts = {{qty=, price=}...}, total = copper, missing = units the auction house could not cover }.
function Cost.Plan(listings, qty)
	local sorted = {}
	for i, l in ipairs(listings or {}) do sorted[i] = { price = l.price, qty = l.qty } end
	table.sort(sorted, function(a, b) return a.price < b.price end)

	local parts, total, left = {}, 0, qty or 0
	for _, l in ipairs(sorted) do
		if left <= 0 then break end
		local take = math.min(left, l.qty)
		if take > 0 then
			local last = parts[#parts]
			if last and last.price == l.price then
				last.qty = last.qty + take
			else
				parts[#parts + 1] = { qty = take, price = l.price }
			end
			total = total + take * l.price
			left = left - take
		end
	end
	return { parts = parts, total = total, missing = left > 0 and left or 0 }
end

-- What is left of the listings (cheapest first) after a plan took its parts. Pure: returns a new list.
function Cost.Consume(listings, plan)
	local sorted = {}
	for _, l in ipairs(listings or {}) do sorted[#sorted + 1] = { price = l.price, qty = l.qty } end
	table.sort(sorted, function(a, b) return a.price < b.price end)
	local used = 0
	for _, p in ipairs(plan.parts) do used = used + p.qty end
	local out = {}
	for _, l in ipairs(sorted) do
		local take = math.min(used, l.qty)
		used = used - take
		if l.qty - take > 0 then out[#out + 1] = { price = l.price, qty = l.qty - take } end
	end
	return out
end

-- "5x 50c | 2x 55c | 3x 78c", plus "| faltam N" when the auction house runs out.
function Cost.Breakdown(plan)
	local out = {}
	for _, p in ipairs(plan.parts) do out[#out + 1] = p.qty .. "x " .. ns.Money.Format(p.price) end
	if plan.missing > 0 then out[#out + 1] = ns.L.MISSING .. " " .. plan.missing end
	return table.concat(out, " | ")
end

-- Cheapest unit price among the listings, or nil when there are none.
function Cost.Lowest(listings)
	local low
	for _, l in ipairs(listings or {}) do
		if type(l.price) == "number" and l.price > 0 and (l.qty or 0) > 0 and (not low or l.price < low) then
			low = l.price
		end
	end
	return low
end

-- Price from a source with a single unit value (TSM): unit x quantity.
function Cost.Estimate(unitPrice, qty)
	qty = qty or 0
	if qty == 0 then return { total = 0, complete = true } end
	if not unitPrice then return { total = nil, complete = false } end
	return { total = unitPrice * qty, complete = true }
end
