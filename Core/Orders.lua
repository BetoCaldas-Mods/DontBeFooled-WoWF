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

-- Since the hotfixes of 2026-12-08 a writ is a one-time quest, and Expert and Artisan writs need a level. The tier
-- is known by its reputation (175 Journeyman, 225 Expert, 300 Artisan).
local WRIT_LEVEL = { [225] = 20, [300] = 35 }

-- Whether this character can still take the writ: its level is high enough and the writ's quest (data.q) is not
-- done yet. isDone(questID) -> bool. A writ without a quest ID stays.
function Orders.WritOpen(data, level, isDone)
	if (level or 0) < (WRIT_LEVEL[data.r] or 0) then return false end
	if data.q and isDone(data.q) then return false end
	return true
end

-- Who can still take a writ: this character (live: isDone(questID), level) and, when countAlts, the other characters
-- of the same faction (or recorded without one) as Sources/Known.lua recorded them: chars = { [name] = { faction,
-- level, writsDone = { [questID] = true } } }. A character whose level was never recorded counts as high enough.
-- Returns { me = bool, alts = { names, sorted } }.
function Orders.WritTakers(data, chars, current, faction, isDone, level, countAlts)
	local out = { me = Orders.WritOpen(data, level, isDone), alts = {} }
	if not countAlts or type(chars) ~= "table" then return out end
	for name, char in pairs(chars) do
		if name ~= current and type(char) == "table" and (char.faction == nil or char.faction == faction) then
			local done = type(char.writsDone) == "table" and char.writsDone
			local open = Orders.WritOpen(data, char.level or math.huge, function(q) return done and done[q] == true end)
			if open then out.alts[#out.alts + 1] = name end
		end
	end
	table.sort(out.alts)
	return out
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

-- Darkmoon Faire turn-ins (data = ns.DarkmoonData.turnins[itemID], tiers = ns.DarkmoonData.tiers).
-- Open when the character has the tier's level and its reputation (total from Neutral 0) is under the cutoff:
-- past it the quest is gone for good.
-- A tier with no cutoff never closes.
function Orders.DarkmoonOpen(data, tiers, level, rep)
	local tier = tiers[data.t]
	if not tier then return false end
	return (level or 0) >= tier.level and (not tier.cutoff or (rep or 0) < tier.cutoff)
end

-- Every turn-in gives REP_PER_TURNIN reputation, so a tier with a cutoff allows only so many more turn-ins:
-- { [tier] = turn-ins left } (no entry = no limit). The cap counts the turn-ins of that tier and every lower one
-- together (done lowest tier first, each raises the reputation the next one is checked against).
local REP_PER_TURNIN = 100
function Orders.DarkmoonCaps(tiers, rep)
	local caps = {}
	for t, tier in ipairs(tiers) do
		if tier.cutoff then caps[t] = math.max(0, math.ceil((tier.cutoff - (rep or 0)) / REP_PER_TURNIN)) end
	end
	return caps
end

-- The cheapest k turn-ins of a set of candidates, for k = 0, 1, ... up to maxK (or until nothing has a price):
-- steps[k] = { total, tickets, counts = {[i] = n}, costs = {[i] = {total, via}} }. One turn-in at a time, the next
-- being the one whose extra cost per ticket is lowest; prices only rise with the quantity, so for candidates that
-- give the same tickets (one tier) this is the cheapest way to make k turn-ins.
local function ladder(cands, maxK)
	local count, cur, nextc = {}, {}, {}
	local function refresh(i)
		local c = cands[i]
		local nc = c.cost((count[i] or 0) + 1)
		nextc[i] = nc and { cost = nc, add = nc.total - (cur[i] and cur[i].total or 0) } or false
	end
	for i in ipairs(cands) do refresh(i) end
	local steps = { [0] = { total = 0, tickets = 0, counts = {}, costs = {} } }
	local total, tickets = 0, 0
	for k = 1, maxK do
		local best, bestScore
		for i, c in ipairs(cands) do
			if nextc[i] then
				local score = nextc[i].add / c.tickets
				if not bestScore or score < bestScore or (score == bestScore and c.id < cands[best].id) then
					best, bestScore = i, score
				end
			end
		end
		if not best then break end
		count[best] = (count[best] or 0) + 1
		cur[best] = nextc[best].cost
		total = total + nextc[best].add
		tickets = tickets + cands[best].tickets
		refresh(best)
		local counts, costs = {}, {}
		for i, n in pairs(count) do counts[i], costs[i] = n, cur[i] end
		steps[k] = { total = total, tickets = tickets, counts = counts, costs = costs }
	end
	return steps
end

-- The cheapest way to earn `goal` tickets. candidates: { {id, tier, tickets, cost = fn(k) -> {total, via}|nil} },
-- cost(k) being k turn-ins together (prices can rise with the quantity). caps from DarkmoonCaps.
-- Every turn-in uses one of the few turn-ins the capped tiers still allow (each gives the same reputation, whatever
-- its tier), so a cheap low tier can cost more than it saves: every split of those turn-ins between the capped
-- tiers is tried (lowest tier handed in first), and the tiers without a cap make up the rest.
-- Returns { rows = {{id, tier, count, tickets, total, via}} (in hand-in order: lowest tier first), tickets, total,
-- short } (short: the goal cannot be reached with what has a price; then the most tickets it can reach).
function Orders.DarkmoonPlan(goal, candidates, caps)
	local capped, byTier, free = {}, {}, {}
	for t in pairs(caps) do capped[#capped + 1] = t end
	table.sort(capped)
	for _, c in ipairs(candidates) do
		if caps[c.tier] then
			byTier[c.tier] = byTier[c.tier] or {}
			table.insert(byTier[c.tier], c)
		else
			free[#free + 1] = c
		end
	end
	local ladders = {}
	for _, t in ipairs(capped) do ladders[t] = ladder(byTier[t] or {}, caps[t]) end
	-- the uncapped tiers: enough turn-ins for the whole goal, and for each number of tickets still missing, the
	-- first step that reaches it
	local minTickets = math.huge
	for _, c in ipairs(free) do minTickets = math.min(minTickets, c.tickets) end
	local freeSteps = ladder(free, #free > 0 and math.ceil(goal / minTickets) or 0)
	local reach, k = {}, 0
	for missing = 1, goal do
		while freeSteps[k] and freeSteps[k].tickets < missing do k = k + 1 end
		reach[missing] = freeSteps[k] and k or nil
	end
	local lastFree = #freeSteps

	local best -- { total, tickets, ks = {[tier] = k}, free = step index }
	local ks = {}
	local function consider(total, tickets)
		local missing = goal - tickets
		local f = missing <= 0 and 0 or reach[missing] or lastFree
		local t, c = tickets + freeSteps[f].tickets, total + freeSteps[f].total
		local better
		if not best then
			better = true
		elseif (t >= goal) ~= (best.tickets >= goal) then
			better = t >= goal
		elseif t >= goal then
			better = c < best.total
		else
			better = t > best.tickets or (t == best.tickets and c < best.total)
		end
		if better then
			local copy = {}
			for tier, n in pairs(ks) do copy[tier] = n end
			best = { total = c, tickets = t, ks = copy, free = f }
		end
	end
	local function walk(idx, used, total, tickets)
		if idx > #capped then return consider(total, tickets) end
		local t = capped[idx]
		local steps = ladders[t]
		for n = 0, #steps do
			if used + n > caps[t] then break end
			ks[t] = n
			walk(idx + 1, used + n, total + steps[n].total, tickets + steps[n].tickets)
		end
		ks[t] = nil
	end
	walk(1, 0, 0, 0)

	local rows = {}
	local function addRows(cands, step)
		for i, n in pairs(step.counts) do
			local c = cands[i]
			rows[#rows + 1] = { id = c.id, tier = c.tier, count = n, tickets = n * c.tickets,
				total = step.costs[i].total, via = step.costs[i].via }
		end
	end
	for _, t in ipairs(capped) do addRows(byTier[t] or {}, ladders[t][best.ks[t] or 0]) end
	addRows(free, freeSteps[best.free])
	table.sort(rows, function(a, b)
		if a.tier ~= b.tier then return a.tier < b.tier end
		local pa, pb = a.total / a.tickets, b.total / b.tickets
		if pa ~= pb then return pa < pb end
		return a.id < b.id
	end)
	return { rows = rows, tickets = best.tickets, total = best.total, short = best.tickets < goal }
end

-- n items to hand in: the ones already owned (deps.owned, optional) go first, the rest (get) at the cheaper of
-- ready-made and materials. { total, via ("ready" | "mat" | "stock" when nothing is missing), craft, get }, or nil
-- when what is missing has no cost.
function Orders.DarkmoonCost(itemID, n, deps)
	local owned = deps.owned and tonumber((deps.owned(itemID))) or 0
	local get = math.max(0, n - owned)
	if get == 0 then return { total = 0, via = "stock", craft = false, get = 0 } end
	local crafter = deps.crafter(itemID)
	local c = Orders.ItemCost(deps.ready(itemID, get), crafter and deps.materials(itemID, get) or nil, crafter)
	if c then c.get = get end
	return c
end

-- One turn-in: its items (minus the ones owned) at the cheaper of ready-made and materials; nil when they have no
-- cost.
function Orders.DarkmoonRow(itemID, data, tiers, deps)
	local tier = tiers[data.t]
	if not tier then return nil end
	local qty = data.n or 1
	local crafter = deps.crafter(itemID)
	local item = Orders.DarkmoonCost(itemID, qty, deps)
	if not item then return nil end
	return {
		kind = "darkmoon", id = itemID, itemID = itemID, qty = qty, tier = data.t, tickets = tier.tickets,
		npc = data.npc, crafter = crafter, item = item, total = item.total,
		per = math.floor(item.total / tier.tickets + 0.5),
	}
end

-- The n rows with the lowest `per` (then id), cheapest first.
function Orders.Cheapest(rows, n)
	local sorted = {}
	for i, r in ipairs(rows) do sorted[i] = r end
	table.sort(sorted, function(a, b)
		if a.per ~= b.per then return a.per < b.per end
		return a.id < b.id
	end)
	local top = {}
	for i = 1, math.min(n, #sorted) do top[i] = sorted[i] end
	return top
end

-- How many recipe steps down a reagent still counts (widget <- bar <- ore is 2).
local USES_DEPTH = 3

-- What each item is good for at the Darkmoon Faire: { [itemID] = { turnin = data|nil, makes = {turn-in itemIDs} } }.
-- makes names the item handed in, also for a reagent of a reagent (ore -> bar -> widget), up to USES_DEPTH steps.
-- turnins = ns.DarkmoonData.turnins; recipesFor(itemID) -> the recipes that make it ({reagents = {{itemID, qty}}}),
-- false for one whose data the game has not sent yet: then `complete` is false and the index should be built again.
function Orders.DarkmoonUses(turnins, recipesFor)
	local uses, complete = {}, true
	local function entry(id)
		uses[id] = uses[id] or { makes = {} }
		return uses[id]
	end
	local ids = {}
	for id in pairs(turnins) do ids[#ids + 1] = id end
	table.sort(ids)
	for _, id in ipairs(ids) do
		entry(id).turnin = turnins[id]
		local visited = { [id] = true }
		local function walk(itemID, depth)
			for _, r in ipairs(recipesFor(itemID)) do
				if not r then
					complete = false
				else
					for _, x in ipairs(r.reagents or {}) do
						if not visited[x.itemID] then
							visited[x.itemID] = true
							local e = entry(x.itemID)
							e.makes[#e.makes + 1] = id
							if depth < USES_DEPTH then walk(x.itemID, depth + 1) end
						end
					end
				end
			end
		end
		walk(id, 1)
	end
	return uses, complete
end

-- How many recipe steps down making a reagent is still tried (widget <- bar <- ore is 2).
local MAKE_DEPTH = 3

-- The cheapest way to make qty of an item from its recipes: each reagent is bought as is, or made from its own
-- reagents when someone can make it (canMake) and that is cheaper or it has no price, down to MAKE_DEPTH steps.
-- deps: recipes(itemID) -> {{reagents = {{itemID, qty}}, yield}}, price({{itemID, qty}}) -> copper|nil (the whole
-- list together), canMake(itemID) -> bool (only asked for reagents: the item itself is the caller's choice).
-- Returns { total, reagents = {{itemID, qty}} (what to buy, merged, by itemID) }, or nil when nothing has a cost.
function Orders.CheapestMake(itemID, qty, deps)
	local visiting = {}
	local function make(id, n, depth)
		if depth > MAKE_DEPTH or visiting[id] then return nil end
		visiting[id] = true
		local best
		for _, r in ipairs(deps.recipes(id)) do
			local times = math.ceil(n / ((r.yield and r.yield > 0) and r.yield or 1))
			local leaves, ok = {}, true
			for _, x in ipairs(r.reagents or {}) do
				local need = x.qty * times
				local buy = deps.price({ { itemID = x.itemID, qty = need } })
				local sub = deps.canMake(x.itemID) and make(x.itemID, need, depth + 1) or nil
				if sub and (not buy or sub.total < buy) then
					for _, l in ipairs(sub.reagents) do leaves[l.itemID] = (leaves[l.itemID] or 0) + l.qty end
				elseif buy then
					leaves[x.itemID] = (leaves[x.itemID] or 0) + need
				else
					ok = false
					break
				end
			end
			if ok then
				local list = {}
				for lid, q in pairs(leaves) do list[#list + 1] = { itemID = lid, qty = q } end
				table.sort(list, function(a, b) return a.itemID < b.itemID end)
				local total = #list > 0 and deps.price(list) or nil
				if total and (not best or total < best.total) then best = { total = total, reagents = list } end
			end
		end
		visiting[id] = nil
		return best
	end
	return make(itemID, qty, 1)
end
