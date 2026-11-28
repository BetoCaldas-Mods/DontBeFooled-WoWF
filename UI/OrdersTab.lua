local ADDON, ns = ...

-- The orders pages: Craftsman's Writs (reputation, grouped by hand-in zone) and Waylaid Crates (Merchant's Favor,
-- grouped by tier), as tables sized by their content. Only what can be bought or made shows (ns.Orders); a writ's
-- item is the cheaper of ready-made and materials, and "Craft" puts it on my list as materials.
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
local function cheapestRecipe(itemID, qty, live)
	local best, bestTotal
	for _, spellID in ipairs(ns.Recipes.ForOutput(itemID)) do
		local r = ns.Recipes.Get(spellID)
		if r then
			local reagents = ns.Crafts.Scale(r.reagents, ns.Crafts.Times(qty, r.yield))
			local priced = ns.Pricing.Reagents(reagents, live)
			if priced.complete and (not bestTotal or priced.total < bestTotal) then best, bestTotal = reagents, priced.total end
		end
	end
	return bestTotal, best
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
	local rows, shown, total = {}, 0, 0
	local faction = UnitFactionGroup("player")
	for id, data in pairs(ns.OrderData.writs) do
		-- A writ only the other faction gets is left out, and not counted as hidden.
		local ours = not data.f or data.f == faction
		if ours then total = total + 1 end
		local writName = ours and (ns.Recipes.ItemName(id) or data.en)
		local itemName = ours and (ns.Recipes.ItemName(data.i) or "...")
		if ours and ns.Orders.Matches(query, { writName, itemName, english and data.en or nil }) then
			local row = ns.Orders.WritRow(id, data, deps)
			if row then
				shown = shown + 1
				row.itemName = (data.n > 1 and (data.n .. "x ") or "") .. itemName
				rows[#rows + 1] = row
			end
		end
	end
	return rows, shown, total
end

local function renderWrits(deps, english)
	local rows, shown, total = writRows(deps, english)
	local lists = ns.db.lists
	local out = {}
	for _, g in ipairs(ns.Orders.Group(rows, function(r) return r.zone end, zoneName)) do
		out[#out + 1] = { group = g.label }
		for _, r in ipairs(g.items) do
			local id, data = r.id, ns.OrderData.writs[r.id]
			local mode = r.item.via
			out[#out + 1] = {
				cells = {
					name = { text = r.itemName, color = itemColor(r.itemID) },
					prof = { text = professionOf(r.itemID), color = MUTED },
					rep = { text = tostring(r.rep) },
					writ = { money = r.writCost },
					item = { money = r.item.total, dash = not r.item.craft, craft = r.item.craft and function()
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
		{ key = "total", label = L.COL_TOTAL, align = "RIGHT" },
		{ key = "per", label = SORTED .. L.COL_PER_REP, align = "RIGHT" },
		{ key = "icons", label = "", min = 36 },
	}
	local hidden = 0
	if query == "" then hidden = total - shown end
	return columns, out, string.format(L.WRITS_SUMMARY, shown, total, hidden)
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
	Tab.summary = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	Tab.summary:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, -26)
	Tab.summary:SetJustifyH("LEFT")
	Tab.table = UI.CreateTable(parent)
	Tab.table:SetTop(parent, -42)
	Tab.parent = parent
end

-- kind: "writs" | "crates"
function Tab.Show(k)
	kind = k == "crates" and "crates" or "writs"
	Tab.Render()
end

function Tab.Render()
	if not ns.OrderData then return end
	local deps = Tab.Deps()
	local english = ns.db.searchEnglish
	local columns, rows, summary
	if kind == "crates" then
		columns, rows, summary = renderCrates(deps, english)
	else
		columns, rows, summary = renderWrits(deps, english)
	end
	Tab.summary:SetText(summary)
	local manual = type(ns.db.window) == "table" and ns.db.window.manual
	Tab.table:Render(columns, rows, manual and Tab.parent:GetWidth() or nil)
	Tab.summary:SetWidth(math.max(Tab.parent:GetWidth() - 8, 1))
	if not manual and UI.FitWidth then UI.FitWidth(Tab.table:NaturalWidth()) end
end
