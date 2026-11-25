local ADDON, ns = ...

-- "My list" tab: the chosen enchants (one per slot) and their reagents added together.
local UI, L = ns.UI, ns.L
local Tab = {}
UI.ListTab = Tab

local closed = {}

local function reagentsOf(spellID)
	local r = ns.Recipes.Get(spellID)
	return r and r.reagents
end

-- The block UI comes later: for now the tab shows only the enchanting block.
local function enchantItems()
	local block = ns.db.lists.enchanting
	return block and block.items or {}
end

function Tab.Create(parent)
	local search = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	search:SetSize(130, 22)
	search:SetPoint("TOPLEFT", parent, "TOPLEFT", 2, 0)
	search:SetText(L.SEARCH_LIST)
	search:SetScript("OnClick", function()
		UI.SearchReagents(ns.List.Aggregate(enchantItems(), reagentsOf))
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

function Tab.Render()
	local list = enchantItems()
	local progress = ns.AuctionSearch.Progress()
	Tab.searchButton:SetEnabled(#list > 0)

	local rows = {}
	if #list == 0 then
		rows[1] = { left = UI.COLORS.MUTED .. L.EMPTY_LIST .. "|r", height = 24 }
		Tab.status:SetText("")
		return Tab.list:Render(rows)
	end

	rows[#rows + 1] = {
		header = true, height = 20, arrow = closed.enchants and "closed" or "open",
		left = L.ENCHANTS .. " " .. UI.COLORS.MUTED .. "(" .. #list .. ")|r",
		onClick = function() closed.enchants = not closed.enchants; Tab.Render() end,
	}
	local formulas, anyFormula = 0, false
	for _, item in ipairs(list) do
		local spellID = item.id
		local r = ns.Recipes.Get(spellID)
		if r and r.formula then
			anyFormula = true
			formulas = formulas + (ns.Sources.UnitPrice(r.formula) or 0)
		end
		if not closed.enchants then
			rows[#rows + 1] = {
				indent = 14, height = 18,
				left = UI.COLORS.MUTED .. UI.CategoryLabel(ns.Recipes.Entry(spellID).t) .. "|r  " .. (r and r.short or "..."),
				right = r and UI.FormulaText(r) or "",
				tooltip = r and function(tip)
					tip:SetText(r.name, 1, 1, 1)
					if r.desc ~= "" then tip:AddLine(r.desc, nil, nil, nil, true) end
				end,
				buttons = { { icon = "Interface\\Buttons\\UI-StopButton", tip = L.REMOVE,
					onClick = function() ns.List.Remove(ns.db.lists, spellID); UI.Refresh() end } },
			}
		end
	end

	local aggregated = ns.List.Aggregate(list, reagentsOf)
	local count = 0
	for _ in pairs(aggregated) do count = count + 1 end
	rows[#rows + 1] = {
		header = true, height = 20, arrow = closed.reagents and "closed" or "open",
		left = L.REAGENTS .. " " .. UI.COLORS.MUTED .. "(" .. count .. ")|r",
		onClick = function() closed.reagents = not closed.reagents; Tab.Render() end,
	}
	local priced = ns.Pricing.Reagents(aggregated, ns.Pricing.Live())
	-- an enchant whose reagents the game has not sent yet leaves the total incomplete
	for _, item in ipairs(list) do
		if not ns.Recipes.Get(item.id) then priced.complete = false end
	end
	local start = #rows
	UI.ReagentDescriptors(priced, 14, rows)
	if closed.reagents then
		-- keep only the Total row
		local total = rows[#rows]
		for i = #rows, start + 1, -1 do rows[i] = nil end
		rows[#rows + 1] = total
	end
	if anyFormula then
		rows[#rows + 1] = { height = 18, left = UI.COLORS.MUTED .. string.format(L.FORMULAS_FOOTER, ns.Money.Format(formulas)) .. "|r" }
	end

	if progress then
		Tab.status:SetText(string.format(L.SEARCHING, progress.done, progress.total))
	else
		Tab.status:SetText(priced.searchedAt and UI.Ago(priced.searchedAt) or "")
	end
	Tab.list:Render(rows)
end
