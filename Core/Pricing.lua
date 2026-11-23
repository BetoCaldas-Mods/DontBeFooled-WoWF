local ADDON, ns = ...

-- Prices a set of reagents: what you have, what to buy, and what it costs (auction listings when searched,
-- the price source's estimate otherwise). Pure: the WoW-facing parts come in through deps.
local Pricing = {}
ns.Pricing = Pricing

-- reagents: {{itemID=, qty=}...} or an aggregated map { [itemID] = qty } (rows come out sorted by item ID).
-- deps: owned(itemID) -> total, player, alts; unitPrice(itemID) -> copper|nil, ageSeconds|nil;
--       search(itemID) -> {listings, time}|nil
-- Returns { rows = {...}, total = copper, complete = bool, searchedAt = oldest search time|nil, estimate = bool }.
function Pricing.Reagents(reagents, deps)
	local list = {}
	if reagents[1] then
		for _, r in ipairs(reagents) do list[#list + 1] = { itemID = r.itemID, qty = r.qty } end
	else
		for itemID, qty in pairs(reagents) do list[#list + 1] = { itemID = itemID, qty = qty } end
		table.sort(list, function(a, b) return a.itemID < b.itemID end)
	end

	local rows, total, complete, searchedAt, anyEstimate, anyPriced = {}, 0, true, nil, false, false
	for _, r in ipairs(list) do
		local owned, player, alts = deps.owned(r.itemID)
		local row = { itemID = r.itemID, need = r.qty, owned = owned, player = player, alts = alts,
			toBuy = ns.Cost.ToBuy(r.qty, owned), estimate = false }
		if row.toBuy == 0 then
			row.haveEnough, row.total, row.breakdown = true, 0, ""
		else
			local found = deps.search(r.itemID)
			if found and found.failed then found = nil end -- a search that never answered: keep the estimate
			if found then
				local plan = ns.Cost.Plan(found.listings, row.toBuy)
				row.breakdown = ns.Cost.Breakdown(plan)
				-- nothing covered at all is "no price", never 0c
				if plan.missing < row.toBuy then row.total = plan.total end
				if plan.missing > 0 then complete = false end
				if not searchedAt or found.time < searchedAt then searchedAt = found.time end
			else
				local unit, age = deps.unitPrice(r.itemID)
				local est = ns.Cost.Estimate(unit, row.toBuy)
				row.estimate, anyEstimate = true, true
				row.priceAge = unit and age or nil -- seconds since the price was seen, when the source knows
				row.total = est.total
				row.breakdown = unit and (row.toBuy .. "x " .. ns.Money.Format(unit)) or ns.L.NO_PRICE
				if not est.complete then complete = false end
			end
		end
		if row.total then anyPriced = true end
		total = total + (row.total or 0)
		rows[#rows + 1] = row
	end
	return { rows = rows, total = total, complete = complete, searchedAt = searchedAt, estimate = anyEstimate,
		anyPriced = anyPriced or #rows == 0 }
end

-- The live dependencies.
function Pricing.Live()
	return {
		owned = ns.Sources.Owned,
		unitPrice = ns.Sources.UnitPrice,
		search = ns.AuctionSearch.Get,
	}
end
