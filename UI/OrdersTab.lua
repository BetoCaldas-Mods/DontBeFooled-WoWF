local ADDON, ns = ...

-- The orders pages: Craftsman's Writs (reputation, grouped by hand-in zone) and Waylaid Crates (Merchant's Favor,
-- grouped by tier), as tables sized by their content. Only what can be bought or made shows (ns.Orders); a writ's
-- item is the cheaper of ready-made and materials, and "Craft" puts it on my list as materials.
-- The Darkmoon Faire page (an event, same machinery): the 5 turn-ins with the lowest cost per prize ticket among
-- those the character can still hand in (level and reputation).
local UI, L = ns.UI, ns.L
local Tab = {}
UI.OrdersTab = Tab

local ICON_SEARCH = "Interface\\Common\\UI-Searchbox-Icon"
local ICON_ADD = "Interface\\PaperDollInfoFrame\\Character-Plus"
local ICON_IN_LIST = "Interface\\RaidFrame\\ReadyCheck-Ready"
-- Marks the column the rows are sorted by (cheapest first); a texture, since the game fonts have no arrow glyph.
local SORTED = "|TInterface\\Buttons\\Arrow-Up-Up:12:12:0:0|t "
local MUTED = { 0.6, 0.6, 0.6 }

local kind = "writs"
local query = ""
local crateQty = {} -- crate quantity typed this session (crate ID -> n)

-- The live dependencies of ns.Orders: prices (searched listings or the source's estimate), stock, known recipes.
-- Making qty of an item at its cheapest (ns.Orders.CheapestMake): a reagent someone can make (a bar from ore) is made
-- when that is cheaper. Returns the total and what to buy ({itemID, qty}), or nil.
local function cheapestRecipe(itemID, qty, live)
	local made = ns.Orders.CheapestMake(itemID, qty, {
		recipes = function(id)
			local list = {}
			for _, spellID in ipairs(ns.Recipes.ForOutput(id)) do
				local r = ns.Recipes.Get(spellID)
				if r then list[#list + 1] = r end
			end
			return list
		end,
		price = function(list)
			local priced = ns.Pricing.Reagents(list, live)
			return priced.complete and priced.total or nil
		end,
		canMake = function(id) return ns.Known.CrafterOf(id) ~= nil end,
	})
	if not made then return nil end
	return made.total, made.reagents
end

function Tab.Deps()
	local live = ns.Pricing.Live()
	return {
		ready = function(id, qty)
			local row, priced = ns.Pricing.Ready(id, qty, live)
			return priced.complete and row.total or nil
		end,
		reagents = function(list)
			local rs = {}
			for i, r in ipairs(list) do rs[i] = { itemID = r[1], qty = r[2] } end
			local priced = ns.Pricing.Reagents(rs, live)
			return priced.complete and priced.total or nil
		end,
		materials = function(id, qty) return (cheapestRecipe(id, qty, live)) end,
		crafter = function(id) return (ns.Known.CrafterOf(id)) end,
		owned = function(id) return (live.owned(id)) end,
		live = live,
	}
end

local function itemColor(id)
	local quality = select(3, ns.Compat.GetItemInfo(id))
	if not quality then return { 1, 1, 1 } end
	local r, g, b = ns.Compat.GetItemQualityColor(quality) -- not "quality and ...": that keeps only r
	if r and g and b then
		return { r, g, b }
	end
	return { 1, 1, 1 }
end

local function crateName(id, data)
	local name = ns.Recipes.ItemName(id) or data.en
	return name:match("^[^:]+:%s*(.+)$") or name
end

local function zoneName(z)
	if not z then return L.UNKNOWN_PLACE end
	local ok, info = pcall(C_Map.GetMapInfo, z)
	return ok and info and info.name or L.UNKNOWN_PLACE
end

local function professionOf(itemID)
	local key = ns.Recipes.ProfessionOf(itemID)
	return key and (L["PROF_" .. key:upper()] or key) or "—"
end

-- What a list item ("orders" block) asks to buy: { ready = {{itemID, qty}}, reagents = {[itemID] = qty} } | nil.
function UI.OrderParts(it, deps)
	deps = deps or Tab.Deps()
	if it.kind == "writ" then
		local data = ns.OrderData.writs[it.id]
		if not data then return nil end
		local parts = { ready = { { itemID = it.id, qty = 1 } }, reagents = {} }
		local reagents = it.mode == "mat" and select(2, cheapestRecipe(data.i, data.n, deps.live)) or nil
		if reagents then
			for _, r in ipairs(reagents) do parts.reagents[r.itemID] = (parts.reagents[r.itemID] or 0) + r.qty end
		else
			parts.ready[2] = { itemID = data.i, qty = data.n }
		end
		return parts
	end
	if it.kind == "darkmoon" then
		local data = ns.DarkmoonData.turnins[it.id]
		if not data then return nil end
		-- the items already owned are handed in first: only the rest is bought or made
		local n = math.max(0, data.n * (it.qty or 1) - (deps.owned(it.id) or 0))
		if n == 0 then return { ready = {}, reagents = {} } end
		local reagents = it.mode == "mat" and select(2, cheapestRecipe(it.id, n, deps.live)) or nil
		if not reagents then return { ready = { { itemID = it.id, qty = n } }, reagents = {} } end
		local parts = { ready = {}, reagents = {} }
		for _, r in ipairs(reagents) do parts.reagents[r.itemID] = (parts.reagents[r.itemID] or 0) + r.qty end
		return parts
	end
	local data = ns.OrderData.crates[it.id]
	if not data then return nil end
	local row = ns.Orders.CrateRow(it.id, data, it.qty, deps)
	local fill = row and row.fill or { itemID = data.o[1][1], qty = data.o[1][2] * it.qty }
	return { ready = { { itemID = it.id, qty = it.qty } }, reagents = { [fill.itemID] = fill.qty } }
end

local function toggleOrder(k, id, qty, mode)
	local lists = ns.db.lists
	if ns.List.HasOrder(lists, k, id) then
		ns.List.RemoveOrder(lists, k, id)
	else
		ns.List.AddOrder(lists, k, id, qty, mode)
	end
	UI.Refresh()
end

local function icons(k, id, inList, onSearch, onList)
	local ahOpen = ns.AuctionSearch.IsOpen()
	return { icons = {
		{ icon = ICON_SEARCH, dim = not ahOpen, tip = ahOpen and L.SEARCH_ORDER or L.OPEN_AH, onClick = onSearch },
		{ icon = inList and ICON_IN_LIST or ICON_ADD, tip = inList and L.IN_LIST or L.ADD, onClick = onList },
	} }
end

local function writRows(deps, english)
	local rows, shown, total, closed = {}, 0, 0, 0
	local faction = UnitFactionGroup("player")
	for id, data in pairs(ns.OrderData.writs) do
		-- A writ only the other faction gets is left out, and not counted as hidden. One that none of your characters
		-- can still take (fulfilled, one time only, or above their level) is left out and counted apart.
		local ours = not data.f or data.f == faction
		local takers = ours and ns.Known.WritTakers(data)
		if takers and not takers.me and #takers.alts == 0 then
			ours = false
			closed = closed + 1
		end
		if ours then total = total + 1 end
		local writName = ours and (ns.Recipes.ItemName(id) or data.en)
		local itemName = ours and (ns.Recipes.ItemName(data.i) or "...")
		if ours and ns.Orders.Matches(query, { writName, itemName, english and data.en or nil }) then
			local row = ns.Orders.WritRow(id, data, deps)
			if row then
				row.takers = takers
				shown = shown + 1
				row.itemName = (data.n > 1 and (data.n .. "x ") or "") .. itemName
				rows[#rows + 1] = row
			end
		end
	end
	return rows, shown, total, closed
end

local function renderWrits(deps, english)
	local rows, shown, total, closed = writRows(deps, english)
	local lists = ns.db.lists
	local out = {}
	for _, g in ipairs(ns.Orders.Group(rows, function(r) return r.zone end, zoneName)) do
		out[#out + 1] = { group = g.label }
		for _, r in ipairs(g.items) do
			local id, data = r.id, ns.OrderData.writs[r.id]
			local mode = r.item.via
			out[#out + 1] = {
				cells = {
					name = { text = r.itemName, color = r.takers.me and itemColor(r.itemID) or MUTED },
					prof = { text = professionOf(r.itemID), color = MUTED },
					rep = { text = tostring(r.rep) },
					writ = { money = r.writCost },
					item = { money = r.item.total },
					craft = { dash = not r.item.craft, craft = r.item.craft and function()
						if ns.List.HasOrder(lists, "writ", id) then
							ns.List.SetOrderMode(lists, "writ", id, "mat")
						else
							ns.List.AddOrder(lists, "writ", id, 1, "mat")
						end
						ns.Print(string.format(L.CRAFT_ADDED, r.itemName))
						UI.Refresh()
					end or nil },
					total = { money = r.total },
					per = { money = r.per },
					icons = icons("writ", id, ns.List.HasOrder(lists, "writ", id),
						function()
							local parts = UI.OrderParts({ kind = "writ", id = id, qty = 1, mode = mode }, deps)
							UI.SearchItems(ns.BuyQueue.FromBlocks({ parts }))
						end,
						function() toggleOrder("writ", id, 1, mode) end),
				},
				tooltip = function(tip)
					tip:SetText(ns.Recipes.ItemName(id) or data.en, 1, 1, 1)
					tip:AddLine(string.format(L.HAND_IN, data.npc ~= "" and data.npc or "?", zoneName(data.z)), nil, nil, nil, true)
					if r.crafter == "alt" then tip:AddLine(L.CRAFTED_BY_ALT, 0.6, 0.6, 0.6) end
					if not r.takers.me then tip:AddLine(L.WRIT_NOT_YOU, 1, 0.5, 0.25, true) end
					if #r.takers.alts > 0 then
						tip:AddLine(string.format(L.WRIT_ALTS, table.concat(r.takers.alts, ", ")), 0.6, 0.8, 1, true)
					end
				end,
			}
		end
	end
	local columns = {
		{ key = "name", label = L.COL_WRIT, elastic = true, min = 80 },
		{ key = "prof", label = L.COL_PROFESSION },
		{ key = "rep", label = L.COL_REP, align = "RIGHT" },
		{ key = "writ", label = L.COL_WRIT_PRICE, align = "RIGHT" },
		{ key = "item", label = L.COL_ITEM, align = "RIGHT" },
		{ key = "craft", label = L.COL_CRAFT, align = "RIGHT" },
		{ key = "total", label = L.COL_TOTAL, align = "RIGHT" },
		{ key = "per", label = SORTED .. L.COL_PER_REP, align = "RIGHT" },
		{ key = "icons", label = "", min = 36 },
	}
	local hidden = 0
	if query == "" then hidden = total - shown end
	local summary = string.format(L.WRITS_SUMMARY, shown, total, hidden)
	if closed > 0 then summary = summary .. " · " .. string.format(L.WRITS_CLOSED, closed) end
	return columns, out, summary
end

-- Darkmoon Faire: how many turn-ins each tier shows (the cheapest per ticket).
local DARKMOON_PER_TIER = 3

-- The character's Darkmoon Faire reputation, counted from Neutral 0 (0 when the game does not say).
local function darkmoonRep()
	local id = ns.DarkmoonData.faction
	if GetFactionInfoByID then
		local ok, name, _, _, _, _, value = pcall(GetFactionInfoByID, id)
		if ok and name and tonumber(value) then return tonumber(value) end
	end
	if C_Reputation and C_Reputation.GetFactionDataByID then
		local ok, data = pcall(C_Reputation.GetFactionDataByID, id)
		if ok and type(data) == "table" and tonumber(data.currentStanding) then return tonumber(data.currentStanding) end
	end
	return 0
end

-- Darkmoon Prize Tickets the character has (a currency on Forever: 515); 0 when the game does not say.
local TICKET_CURRENCY = 515
local function darkmoonTickets()
	if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
		local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, TICKET_CURRENCY)
		if ok and type(info) == "table" and tonumber(info.quantity) then return tonumber(info.quantity) end
	end
	if GetCurrencyInfo then
		local ok, name, amount = pcall(GetCurrencyInfo, TICKET_CURRENCY)
		if ok and name and tonumber(amount) then return tonumber(amount) end
	end
	return 0
end

local function turninLabel(itemID, data, times)
	local n = data.n * (times or 1)
	return (n > 1 and (n .. "x ") or "") .. (ns.Recipes.ItemName(itemID) or "...")
end
UI.DarkmoonLabel = turninLabel

-- The ticket goal of the plan (db.darkmoonGoal; 1200 buys one of the two big prizes).
local DEFAULT_GOAL, MAX_GOAL = 1200, 99999
local function darkmoonGoal()
	local g = tonumber(ns.db.darkmoonGoal)
	if not g or g < 1 then return DEFAULT_GOAL end
	return math.min(math.floor(g), MAX_GOAL)
end

local lastPlan -- the plan last shown, for the "put the plan on my list" button

-- One table row for `count` turn-ins of an item (count = 1 for the cheapest-per-ticket list).
local function darkmoonRow(deps, id, data, count, tickets, total, via, tier, crafter)
	local lists = ns.db.lists
	local name = turninLabel(id, data, count)
	local craft = via == "mat"
	return {
		cells = {
			name = { text = ns.Recipes.ItemName(id) or "...", color = itemColor(id) },
			prof = { text = ns.Recipes.ProfessionOf(id) and professionOf(id) or L.DARKMOON_DROP, color = MUTED },
			items = { text = tostring(data.n * count) },
			turnins = { text = tostring(count) },
			tickets = { text = tostring(tickets) },
			item = { money = total },
			craft = { dash = not craft, craft = craft and function()
				-- already on the list: it takes this row's number of turn-ins too, so the list matches what is shown
				if ns.List.HasOrder(lists, "darkmoon", id) then
					ns.List.SetOrderQty(lists, "darkmoon", id, count)
					ns.List.SetOrderMode(lists, "darkmoon", id, "mat")
				else
					ns.List.AddOrder(lists, "darkmoon", id, count, "mat")
				end
				ns.Print(string.format(L.CRAFT_ADDED, name))
				UI.Refresh()
			end or nil },
			per = { money = math.floor(total / tickets + 0.5) },
			icons = icons("darkmoon", id, ns.List.HasOrder(lists, "darkmoon", id),
				function()
					local parts = UI.OrderParts({ kind = "darkmoon", id = id, qty = count, mode = via }, deps)
					UI.SearchItems(ns.BuyQueue.FromBlocks({ parts }))
				end,
				function() toggleOrder("darkmoon", id, count, via) end),
		},
		tooltip = function(tip)
			tip:SetItemByID(id)
			tip:AddLine(string.format(L.DARKMOON_TIP, tier, ns.DarkmoonData.tiers[tier].tickets, data.npc), 1, 0.82, 0, true)
			if crafter == "alt" then tip:AddLine(L.CRAFTED_BY_ALT, 0.6, 0.6, 0.6) end
			tip:Show()
		end,
	}
end

local function renderDarkmoon(deps)
	local dmf = ns.DarkmoonData
	local level, rep = UnitLevel("player") or 0, darkmoonRep()
	local rows, candidates = {}, {}
	for id, data in pairs(dmf.turnins) do
		if ns.Orders.DarkmoonOpen(data, dmf.tiers, level, rep) then
			local row = ns.Orders.DarkmoonRow(id, data, dmf.tiers, deps)
			if row then rows[#rows + 1] = row end
			candidates[#candidates + 1] = {
				id = id, tier = data.t, tickets = dmf.tiers[data.t].tickets,
				cost = function(k) return ns.Orders.DarkmoonCost(id, data.n * k, deps) end,
			}
		end
	end
	table.sort(candidates, function(a, b) return a.id < b.id end) -- same plan on every render

	-- first the plan for the tickets still missing (every row of it together), right under the column names;
	-- then each tier
	local out = {}
	local goal, owned = darkmoonGoal(), darkmoonTickets()
	local missing = math.max(0, goal - owned)
	local plan = ns.Orders.DarkmoonPlan(missing, candidates, ns.Orders.DarkmoonCaps(dmf.tiers, rep))
	lastPlan = plan
	if missing == 0 then
		out[#out + 1] = { group = string.format(L.DARKMOON_GOAL_DONE, owned, goal) }
	elseif plan.short then
		-- with no open tier that never closes (tier 5 needs level 40), the limit is the character, not the sale
		local unlimited = false
		for _, tier in ipairs(dmf.tiers) do
			if not tier.cutoff and level >= tier.level then unlimited = true end
		end
		local text = unlimited and L.DARKMOON_PLAN_SHORT or L.DARKMOON_PLAN_CAPPED
		out[#out + 1] = { group = string.format(text, missing, goal, owned, plan.tickets, UI.Money(plan.total)) }
	else
		out[#out + 1] = { group = string.format(L.DARKMOON_PLAN, missing, goal, owned, UI.Money(plan.total),
			plan.tickets) }
	end
	for _, p in ipairs(plan.rows) do
		local data = dmf.turnins[p.id]
		out[#out + 1] = darkmoonRow(deps, p.id, data, p.count, p.tickets, p.total, p.via, p.tier, deps.crafter(p.id))
	end
	if plan.tickets > 0 then
		out[#out + 1] = { cells = {
			name = { text = L.TOTAL, color = { 1, 0.82, 0 } },
			tickets = { text = tostring(plan.tickets), color = { 1, 0.82, 0 } },
			item = { money = plan.total },
			per = { money = math.floor(plan.total / plan.tickets + 0.5) },
		} }
	end

	-- one group per tier: what limits it, and its cheapest turn-ins for one hand-in
	local caps = ns.Orders.DarkmoonCaps(dmf.tiers, rep)
	local byTier = {}
	for _, r in ipairs(rows) do
		byTier[r.tier] = byTier[r.tier] or {}
		table.insert(byTier[r.tier], r)
	end
	for t, tier in ipairs(dmf.tiers) do
		local state, open = nil, false
		if level < tier.level then
			state = string.format(L.DARKMOON_CLOSED_LEVEL, tier.level)
		elseif tier.cutoff and rep >= tier.cutoff then
			state = L.DARKMOON_CLOSED_REP
		else
			open = true
			state = tier.cutoff and string.format(L.DARKMOON_LEFT, caps[t]) or L.DARKMOON_NO_LIMIT
		end
		-- the reputation at which the tier closes, counted like the help text's (from Neutral 0)
		if tier.cutoff then state = string.format(L.DARKMOON_MAX_REP, tier.cutoff) .. " · " .. state end
		out[#out + 1] = { group = string.format(L.DARKMOON_TIER, t, tier.tickets, state) }
		if open then
			local top = ns.Orders.Cheapest(byTier[t] or {}, DARKMOON_PER_TIER)
			for _, r in ipairs(top) do
				out[#out + 1] = darkmoonRow(deps, r.id, dmf.turnins[r.id], 1, r.tickets, r.total, r.item.via, r.tier, r.crafter)
			end
			if #top == 0 then out[#out + 1] = { cells = { name = { text = L.DARKMOON_NONE, color = MUTED } } } end
		end
	end

	local columns = {
		{ key = "name", label = L.COL_ITEM, elastic = true, min = 80 },
		{ key = "prof", label = L.COL_PROFESSION },
		{ key = "items", label = L.COL_QTY, align = "RIGHT" },
		{ key = "turnins", label = L.COL_TURNINS, align = "RIGHT" },
		{ key = "tickets", label = L.COL_TICKETS, align = "RIGHT" },
		{ key = "item", label = L.COL_COST, align = "RIGHT" },
		{ key = "craft", label = L.COL_CRAFT, align = "RIGHT" },
		{ key = "per", label = SORTED .. L.COL_PER_TICKET, align = "RIGHT" },
		{ key = "icons", label = "", min = 36 },
	}
	return columns, out, string.format(L.DARKMOON_HELP, rep)
end

-- Puts every row of the plan on my list with its number of turn-ins and its mode.
local function planToList()
	if not lastPlan then return end
	local lists = ns.db.lists
	for _, p in ipairs(lastPlan.rows) do
		ns.List.AddOrder(lists, "darkmoon", p.id, p.count, p.via)
		ns.List.SetOrderMode(lists, "darkmoon", p.id, p.via)
	end
	ns.Print(L.DARKMOON_PLAN_ADDED)
	UI.Refresh()
end

-- The goal box and the "plan to my list" button, at the top right of the Darkmoon page.
local function createGoal(parent)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetSize(1, 22)
	bar:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, 0)
	local add = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
	add:SetHeight(22)
	add:SetText(L.DARKMOON_PLAN_TO_LIST)
	add:SetWidth(add:GetTextWidth() + 24)
	add:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
	add:SetScript("OnClick", planToList)
	local box = CreateFrame("EditBox", nil, bar, "InputBoxTemplate")
	box:SetSize(52, 20)
	box:SetPoint("RIGHT", add, "LEFT", -10, 0)
	box:SetAutoFocus(false)
	box:SetNumeric(true)
	box:SetMaxLetters(5)
	box:SetJustifyH("RIGHT")
	local function save(self)
		local v = tonumber(self:GetText())
		if v and v >= 1 then ns.db.darkmoonGoal = math.min(math.floor(v), MAX_GOAL) end
		self:SetText(tostring(darkmoonGoal()))
		self:ClearFocus()
		Tab.Render()
	end
	box:SetScript("OnEnterPressed", save)
	box:SetScript("OnEditFocusLost", function(self)
		local v = tonumber(self:GetText())
		if v ~= darkmoonGoal() then save(self) end
	end)
	box:SetScript("OnEscapePressed", function(self)
		self:SetText(tostring(darkmoonGoal()))
		self:ClearFocus()
	end)
	local label = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("RIGHT", box, "LEFT", -8, 0)
	label:SetText(L.DARKMOON_GOAL)
	bar.box = box
	bar:Hide()
	return bar
end

local function renderCrates(deps, english)
	local rows, total = {}, 0
	for id, data in pairs(ns.OrderData.crates) do
		total = total + 1
		local qty = crateQty[id] or 1
		local row = ns.Orders.CrateRow(id, data, qty, deps)
		if row then
			local fillName = ns.Recipes.ItemName(row.fill.itemID) or "..."
			local names = { crateName(id, data), fillName }
			if english then names[3] = data.en end
			if ns.Orders.Matches(query, names) then
				row.name, row.fillName = names[1], fillName
				rows[#rows + 1] = row
			end
		end
	end
	local lists = ns.db.lists
	local out = {}
	local function tierLabel(t) return L["TIER_" .. t] or tostring(t) end
	for _, g in ipairs(ns.Orders.Group(rows, function(r) return r.tier end, tierLabel, { 1, 2, 3, 4 })) do
		out[#out + 1] = { group = g.label }
		for _, r in ipairs(g.items) do
			local id = r.id
			out[#out + 1] = {
				cells = {
					name = { text = r.name, color = itemColor(id) },
					favor = { text = tostring(r.favor) },
					value = { money = r.crateCost },
					fill = { text = r.fill.qty .. " " .. r.fillName },
					cost = { money = r.fillCost },
					total = { money = r.total },
					per = { money = r.per },
					qty = { qty = r.qty, onChange = function(v)
						crateQty[id] = v
						ns.List.SetOrderQty(lists, "crate", id, v)
						UI.Refresh()
					end },
					icons = icons("crate", id, ns.List.HasOrder(lists, "crate", id),
						function()
							local parts = UI.OrderParts({ kind = "crate", id = id, qty = r.qty, mode = "mat" }, deps)
							UI.SearchItems(ns.BuyQueue.FromBlocks({ parts }))
						end,
						function() toggleOrder("crate", id, r.qty) end),
				},
				tooltip = function(tip) tip:SetItemByID(id) end,
			}
		end
	end
	local columns = {
		{ key = "name", label = L.COL_CRATE, elastic = true, min = 80 },
		{ key = "favor", label = L.COL_FAVOR, align = "RIGHT" },
		{ key = "value", label = L.COL_VALUE, align = "RIGHT" },
		{ key = "fill", label = L.COL_FILL, elastic = true, min = 80 },
		{ key = "cost", label = L.COL_COST, align = "RIGHT" },
		{ key = "total", label = L.COL_TOTAL, align = "RIGHT" },
		{ key = "per", label = SORTED .. L.COL_PER_FAVOR, align = "RIGHT" },
		{ key = "qty", label = L.COL_QTY, align = "RIGHT" },
		{ key = "icons", label = "", min = 36 },
	}
	return columns, out, string.format(L.CRATES_SUMMARY, #rows, total)
end

function Tab.Create(parent)
	local box = CreateFrame("EditBox", nil, parent, "SearchBoxTemplate")
	box:SetSize(260, 20)
	box:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, 0)
	box:SetAutoFocus(false)
	if box.Instructions then box.Instructions:SetText(L.ORDERS_SEARCH_HINT) end
	box:HookScript("OnTextChanged", function(self)
		query = self:GetText() or ""
		Tab.Render()
	end)
	Tab.box = box
	Tab.goal = createGoal(parent)
	-- a hand-in changes the tickets and the reputation: redraw the Darkmoon page if it is on screen
	local watch = CreateFrame("Frame", nil, parent)
	for _, event in ipairs({ "CURRENCY_DISPLAY_UPDATE", "UPDATE_FACTION" }) do pcall(watch.RegisterEvent, watch, event) end
	watch:SetScript("OnEvent", function()
		if kind == "darkmoon" and parent:IsVisible() then Tab.Render() end
	end)
	Tab.summary = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	Tab.summary:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, -26)
	Tab.summary:SetJustifyH("LEFT")
	Tab.table = UI.CreateTable(parent)
	Tab.table:SetTop(parent, -42)
	Tab.parent = parent
end

-- kind: "writs" | "crates" | "darkmoon"
function Tab.Show(k)
	kind = (k == "crates" or k == "darkmoon") and k or "writs"
	Tab.Render()
end

function Tab.Render()
	if not ns.OrderData then return end
	local deps = Tab.Deps()
	local english = ns.db.searchEnglish
	local columns, rows, summary
	-- the Darkmoon page shows only its few cheapest turn-ins: nothing to search
	Tab.box:SetShown(kind ~= "darkmoon")
	Tab.goal:SetShown(kind == "darkmoon")
	if kind == "darkmoon" then
		if not Tab.goal.box:HasFocus() then Tab.goal.box:SetText(tostring(darkmoonGoal())) end
		columns, rows, summary = renderDarkmoon(deps)
	elseif kind == "crates" then
		columns, rows, summary = renderCrates(deps, english)
	else
		columns, rows, summary = renderWrits(deps, english)
	end
	-- the Darkmoon page's text explains its limits over a few lines: the table starts below it
	local help = kind == "darkmoon"
	Tab.summary:SetWordWrap(help)
	Tab.summary:SetFontObject(help and "GameFontHighlightSmall" or "GameFontDisableSmall")
	Tab.summary:SetText(summary)
	local function place()
		Tab.summary:SetWidth(math.max(Tab.parent:GetWidth() - 8, 1))
		local top = -42
		if help then top = -26 - math.ceil(Tab.summary:GetStringHeight() or 12) - 6 end
		local moved = Tab.table.offset ~= top
		Tab.table:SetTop(Tab.parent, top)
		return moved
	end
	place()
	local manual = type(ns.db.window) == "table" and ns.db.window.manual
	Tab.table:Render(columns, rows, manual and Tab.parent:GetWidth() or nil)
	if not manual and UI.FitWidth then UI.FitWidth(Tab.table:NaturalWidth()) end
	-- fitting the window can change how many lines the text takes
	if place() then Tab.table:Render(columns, rows, manual and Tab.parent:GetWidth() or nil) end
end
