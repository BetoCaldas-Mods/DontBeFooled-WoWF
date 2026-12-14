local ADDON, ns = ...

-- "My list" tab: one block per profession (in ns.PROFESSIONS order), each with its recipes, its reagents added
-- together and its ready-made items, its own total and search; then the grand total. Stock and auction listings
-- are drawn by the blocks from the top down (ns.Pricing.Blocks), so the blocks add up to the grand total.
local UI, L = ns.UI, ns.L
local Tab = {}
UI.ListTab = Tab

-- blocks closed this session (profession key -> true)
local closed = {}

local ICON_SEARCH = "Interface\\Common\\UI-Searchbox-Icon"
local ICON_REMOVE = "Interface\\Buttons\\UI-StopButton"

local function canBuyReady(r) return ns.Recipes.CanBuyReady(r) end

local function modeOptions()
	return { { value = "mat", label = L.VIEW_MAT }, { value = "ready", label = L.VIEW_READY } }
end

-- The saved list, its pricing input (ns.ListPlan.Build) and the priced result.
local function plan()
	local blocks = ns.List.Blocks(ns.db.lists)
	local deps = UI.OrdersTab.Deps()
	local input = ns.ListPlan.Build(blocks, ns.Recipes.Get, canBuyReady, function(it) return UI.OrderParts(it, deps) end)
	-- a recipe whose data the game has not sent yet leaves its block and the grand total incomplete
	local result = ns.ListPlan.Finish(input, ns.Pricing.Blocks(input, ns.Pricing.Live()))
	return blocks, input, result
end

-- What one block's search looks for: its items, less the stock blocks above it already counted.
local function blockItems(input, priced)
	local usedBefore = {}
	for _, row in ipairs(priced.rows) do
		if not row.ready then usedBefore[row.itemID] = row.usedBefore or 0 end
	end
	local items = ns.BuyQueue.FromBlocks({ input })
	for _, it in ipairs(items) do
		if it.need > 0 then it.need = it.need + (usedBefore[it.itemID] or 0) end
	end
	return items
end

function Tab.Create(parent)
	local search = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	search:SetSize(130, 22)
	search:SetPoint("TOPLEFT", parent, "TOPLEFT", 2, 0)
	search:SetText(L.SEARCH_ALL)
	search:SetScript("OnClick", function()
		local _, input = plan()
		UI.SearchItems(ns.BuyQueue.FromBlocks(input))
	end)
	search:SetScript("OnEnter", function(self)
		if ns.AuctionSearch.IsOpen() then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L.OPEN_AH)
		GameTooltip:Show()
	end)
	search:SetScript("OnLeave", GameTooltip_Hide)
	Tab.searchButton = search

	local clear = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	clear:SetSize(70, 22)
	clear:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -2, 0)
	clear:SetText(L.CLEAR)
	clear:SetScript("OnClick", function()
		ns.List.Clear(ns.db.lists)
		UI.Refresh()
	end)

	Tab.status = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	Tab.status:SetPoint("LEFT", search, "RIGHT", 8, 0)

	Tab.list = UI.CreateScrollList(parent)
	Tab.list.scroll:SetPoint("TOPLEFT", search, "BOTTOMLEFT", -2, -6)
	Tab.list.scroll:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -24, 0)
end

-- One writ, crate or Darkmoon turn-in of the orders block: name, quantity (crates, turn-ins),
-- Materials | Ready (when someone can craft it), remove.
local function orderRow(it, indent)
	local lists = ns.db.lists
	local kind, id = it.kind, it.id
	local label, craftable
	if kind == "writ" then
		local data = ns.OrderData.writs[id]
		label = (data.n > 1 and (data.n .. "x ") or "") .. (ns.Recipes.ItemName(data.i) or "...")
		craftable = ns.Known.CrafterOf(data.i) ~= nil
	elseif kind == "darkmoon" then
		-- the items of all the turn-ins and how many are owned (handed in first); the quantity box counts turn-ins
		local data = ns.DarkmoonData.turnins[id]
		local owned = ns.Sources.Owned(id) or 0
		label = L.EVENT_DARKMOON .. ": " .. (ns.Recipes.ItemName(id) or "...") .. "  " .. UI.COLORS.MUTED
			.. string.format(L.HAVE, data.n * (it.qty or 1), owned) .. "|r"
		craftable = ns.Known.CrafterOf(id) ~= nil
	else
		local data = ns.OrderData.crates[id]
		local name = ns.Recipes.ItemName(id) or data.en
		label = name:match("^[^:]+:%s*(.+)$") or name
	end
	return {
		indent = indent, height = 18, left = label,
		tooltip = function(tip) tip:SetItemByID(id) end,
		qty = (kind == "crate" or kind == "darkmoon") and {
			key = kind .. id, value = it.qty,
			onInput = function(v) ns.List.SetOrderQty(lists, kind, id, v) end,
			onChange = function(v) ns.List.SetOrderQty(lists, kind, id, v); Tab.Render() end,
		} or nil,
		segment = craftable and {
			options = modeOptions(), selected = it.mode,
			onSelect = function(v) ns.List.SetOrderMode(lists, kind, id, v); Tab.Render() end,
		} or nil,
		buttons = { { icon = ICON_REMOVE, tip = L.REMOVE,
			onClick = function() ns.List.RemoveOrder(lists, kind, id); UI.Refresh() end } },
	}
end

-- One recipe of a block: name, quantity, Materials | Ready, remove.
local function recipeRow(it, indent)
	local lists = ns.db.lists
	local spellID = it.id
	local r = ns.Recipes.Get(spellID)
	local label = r and r.short or "..."
	if r and r.isGear then
		label = UI.COLORS.MUTED .. UI.CategoryLabel(ns.Recipes.Entry(spellID).t) .. "|r  " .. label
	end
	local switchable = ns.ListPlan.Switchable(r, canBuyReady)
	return {
		indent = indent, height = 18,
		left = label, link = UI.LinkField(r),
		tooltip = r and function(tip)
			tip:SetText(r.name, 1, 1, 1)
			if r.desc ~= "" then tip:AddLine(r.desc, nil, nil, nil, true) end
		end,
		qty = r and not r.isGear and {
			key = spellID, value = it.qty,
			-- saved while typing (no repaint), so a search clicked meanwhile uses what the box shows
			-- SetQty never re-adds: the box can lose focus after its recipe was removed or the list cleared
			onInput = function(v) ns.List.SetQty(lists, spellID, v) end,
			onChange = function(v) ns.List.SetQty(lists, spellID, v); Tab.Render() end,
		} or nil,
		segment = switchable and {
			options = modeOptions(), selected = ns.ListPlan.ModeOf(it, r, canBuyReady),
			onSelect = function(v) ns.List.SetMode(lists, spellID, v); Tab.Render() end,
		} or nil,
		buttons = { { icon = ICON_REMOVE, tip = L.REMOVE,
			onClick = function() ns.List.Remove(lists, spellID); UI.Refresh() end } },
	}
end

function Tab.Render()
	local blocks, input, result = plan()
	local progress = ns.AuctionSearch.Progress()
	local ahOpen = ns.AuctionSearch.IsOpen()
	Tab.searchButton:SetEnabled(#blocks > 0)

	local rows = {}
	if #blocks == 0 then
		rows[1] = { left = UI.COLORS.MUTED .. L.EMPTY_LIST .. "|r", height = 24 }
		Tab.status:SetText("")
		return Tab.list:Render(rows)
	end

	local lists = ns.db.lists
	for i, block in ipairs(blocks) do
		local key = block.key
		local priced = result.blocks[i].priced
		local isClosed = closed[key]
		local blockInput = input[i]
		local switchable = key ~= "orders" and ns.ListPlan.AnySwitchable(block.items, ns.Recipes.Get, canBuyReady)
		rows[#rows + 1] = {
			header = true, height = 20, arrow = isClosed and "closed" or "open",
			left = (L["PROF_" .. key:upper()] or key) .. " " .. UI.COLORS.MUTED .. "(" .. #block.items .. ")|r"
				.. (priced.complete and "" or (" " .. UI.COLORS.RED .. L.INCOMPLETE .. "|r")),
			right = UI.TotalText(priced),
			onClick = function() closed[key] = not closed[key]; Tab.Render() end,
			segment = switchable and {
				options = modeOptions(), selected = lists[key] and lists[key].default or "mat",
				onSelect = function(v) ns.List.SetBlockMode(lists, key, v); Tab.Render() end,
			} or nil,
			buttons = { { icon = ICON_SEARCH, dim = not ahOpen, tip = ahOpen and L.SEARCH_BLOCK or L.OPEN_AH,
				onClick = function()
					closed[key] = nil
					UI.SearchItems(blockItems(blockInput, priced))
				end } },
		}
		if not isClosed then
			for _, it in ipairs(block.items) do
				rows[#rows + 1] = key == "orders" and orderRow(it, 14) or recipeRow(it, 14)
			end
			UI.ItemDescriptors(priced, 28, rows)
		end
	end

	UI.TotalDescriptor(result, 0, rows, L.GRAND_TOTAL)
	local formulas, anyFormula = ns.ListPlan.Formulas(blocks, ns.Recipes.Get, ns.Sources.UnitPrice, canBuyReady)
	if anyFormula then
		rows[#rows + 1] = { height = 18, left = UI.COLORS.MUTED .. string.format(L.RECIPES_FOOTER, ns.Money.Format(formulas)) .. "|r" }
	end

	if progress then
		Tab.status:SetText(string.format(L.SEARCHING, progress.done, progress.total))
	else
		Tab.status:SetText(result.searchedAt and UI.Ago(result.searchedAt) or "")
	end
	Tab.list:Render(rows)
end
