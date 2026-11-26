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

	local acc = Pricing.NewAcc()
	for _, r in ipairs(list) do
		local owned, player, alts = deps.owned(r.itemID)
		Pricing.PriceRow(acc, deps, deps.search, r.itemID, r.qty, owned, player, alts)
	end
	return Pricing.Finish(acc)
end

function Pricing.NewAcc()
	return { rows = {}, total = 0, complete = true, searchedAt = nil, estimate = false, anyPriced = false }
end

function Pricing.Finish(acc)
	return { rows = acc.rows, total = acc.total, complete = acc.complete, searchedAt = acc.searchedAt,
		estimate = acc.estimate, anyPriced = acc.anyPriced or #acc.rows == 0 }
end

-- Prices one row into acc. getFound(itemID) -> {listings, time, failed?}|nil; onPlan(itemID, plan) is told what a
-- search plan used. Returns the row.
function Pricing.PriceRow(acc, deps, getFound, itemID, need, owned, player, alts, onPlan)
	local row = { itemID = itemID, need = need, owned = owned, player = player, alts = alts,
		toBuy = ns.Cost.ToBuy(need, owned), estimate = false }
	if row.toBuy == 0 then
		row.haveEnough, row.total, row.breakdown = true, 0, ""
	else
		local found = getFound(itemID)
		if found and found.failed then found = nil end -- a search that never answered: keep the estimate
		if found then
			local plan = ns.Cost.Plan(found.listings, row.toBuy)
			row.breakdown = ns.Cost.Breakdown(plan)
			-- nothing covered at all is "no price", never 0c
			if plan.missing < row.toBuy then row.total = plan.total end
			if plan.missing > 0 then acc.complete = false end
			if not acc.searchedAt or found.time < acc.searchedAt then acc.searchedAt = found.time end
			if onPlan then onPlan(itemID, plan) end
		else
			local unit, age = deps.unitPrice(itemID)
			local est = ns.Cost.Estimate(unit, row.toBuy)
			row.estimate, acc.estimate = true, true
			row.priceAge = unit and age or nil -- seconds since the price was seen, when the source knows
			row.total = est.total
			row.breakdown = unit and (row.toBuy .. "x " .. ns.Money.Format(unit)) or ns.L.NO_PRICE
			if not est.complete then acc.complete = false end
		end
	end
	if row.total then acc.anyPriced = true end
	acc.total = acc.total + (row.total or 0)
	acc.rows[#acc.rows + 1] = row
	return row
end

-- A ready-made item: owned stock is ignored, all of qty is bought.
-- Returns the row, and the same shape Pricing.Reagents returns (total, complete, searchedAt...) for it alone.
function Pricing.Ready(itemID, qty, deps)
	local acc = Pricing.NewAcc()
	local row = Pricing.PriceRow(acc, deps, deps.search, itemID, qty, 0)
	row.ready = true
	return row, Pricing.Finish(acc)
end

-- blocks: {{key=, reagents={[itemID]=qty}, ready={{itemID=, qty=}}}...} in order. Stock (reagent rows only) and
-- auction listings (every row) are drawn from one shared pool, so no unit is counted twice across blocks.
function Pricing.Blocks(blocks, deps)
	local stock, initial, listings = {}, {}, {}
	local function getFound(itemID)
		local e = listings[itemID]
		if e == nil then
			local found = deps.search(itemID)
			if found and found.failed then found = nil end
			e = found and { time = found.time, listings = found.listings } or false
			listings[itemID] = e
		end
		return e or nil
	end
	local function onPlan(itemID, plan)
		local e = listings[itemID]
		if e then e.listings = ns.Cost.Consume(e.listings, plan) end
	end

	local out, total, complete, searchedAt, anyEstimate, anyPriced = {}, 0, true, nil, false, #blocks == 0
	for _, block in ipairs(blocks) do
		local acc = Pricing.NewAcc()
		local ids = {}
		for itemID in pairs(block.reagents or {}) do ids[#ids + 1] = itemID end
		table.sort(ids)
		for _, itemID in ipairs(ids) do
			local owned, player, alts = deps.owned(itemID)
			if stock[itemID] == nil then stock[itemID], initial[itemID] = owned or 0, owned or 0 end
			local need, available = block.reagents[itemID], stock[itemID]
			local row = Pricing.PriceRow(acc, deps, getFound, itemID, need, available, player, alts, onPlan)
			row.usedBefore = initial[itemID] - available
			stock[itemID] = available - math.min(need, available)
		end
		for _, r in ipairs(block.ready or {}) do
			local row = Pricing.PriceRow(acc, deps, getFound, r.itemID, r.qty, 0, nil, nil, onPlan)
			row.ready = true
		end
		local priced = Pricing.Finish(acc)
		out[#out + 1] = { key = block.key, priced = priced }
		total = total + priced.total
		if not priced.complete then complete = false end
		if priced.estimate then anyEstimate = true end
		if priced.anyPriced then anyPriced = true end
		if priced.searchedAt and (not searchedAt or priced.searchedAt < searchedAt) then searchedAt = priced.searchedAt end
	end
	return { blocks = out, total = total, complete = complete, searchedAt = searchedAt, estimate = anyEstimate,
		anyPriced = anyPriced }
end

-- The live dependencies.
function Pricing.Live()
	return {
		owned = ns.Sources.Owned,
		unitPrice = ns.Sources.UnitPrice,
		search = ns.AuctionSearch.Get,
	}
end
