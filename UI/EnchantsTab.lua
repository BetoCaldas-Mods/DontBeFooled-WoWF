local ADDON, ns = ...

-- "Enchants" tab: searchable list by category; categories and enchants open with an arrow.
local UI, L = ns.UI, ns.L
local Tab = {}
UI.EnchantsTab = Tab

local openCats, openEnchants = {}, {}
local query = ""

local ICON_SEARCH = "Interface\\Common\\UI-Searchbox-Icon"
local ICON_ADD = "Interface\\PaperDollInfoFrame\\Character-Plus"
local ICON_IN_LIST = "Interface\\RaidFrame\\ReadyCheck-Ready"

-- Searches the auction house for what this enchant (or the list) still needs, never the formula. When the
-- prices are in, the first reagent to buy opens in the auction house's Buy screen (ns.Buy), quantity filled.
function UI.SearchReagents(reagents)
	if not ns.AuctionSearch.IsOpen() then
		ns.Print(L.OPEN_AH)
		return
	end
	local priced = ns.Pricing.Reagents(reagents, ns.Pricing.Live())
	local ids, need, toBuy = {}, {}, {}
	for _, r in ipairs(priced.rows) do
		if r.toBuy > 0 then
			ids[#ids + 1] = r.itemID
			need[r.itemID] = r.toBuy
			toBuy[#toBuy + 1] = { itemID = r.itemID, need = r.need }
		end
	end
	ns.AuctionSearch.Queue(ids, need, UI.Refresh, function()
		UI.Refresh()
		if #toBuy > 0 then ns.Buy.Start(toBuy) end
	end)
	UI.Refresh()
end

function UI.ToggleInList(spellID)
	local list = ns.db.lists
	if ns.List.Has(list, spellID) then
		ns.List.Remove(list, spellID)
	else
		local replaced = ns.List.Add(list, spellID, 1)
		if replaced then
			local old = ns.Recipes.Get(replaced)
			ns.Print(string.format(L.REPLACED, old and old.name or tostring(replaced),
				UI.CategoryLabel(ns.Recipes.Entry(replaced).t)))
		end
	end
	UI.Refresh()
end

function Tab.Create(parent)
	local box = CreateFrame("EditBox", nil, parent, "SearchBoxTemplate")
	box:SetHeight(20)
	box:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, 0)
	box:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, 0)
	box:SetAutoFocus(false)
	if box.Instructions then box.Instructions:SetText(L.SEARCH_HINT) end
	box:HookScript("OnTextChanged", function(self)
		query = self:GetText() or ""
		Tab.Render()
	end)
	Tab.box = box

	Tab.list = UI.CreateScrollList(parent)
	Tab.list.scroll:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -6, -6)
	Tab.list.scroll:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -24, 0)
end

function Tab.Render()
	local searching = query:find("%S") ~= nil
	local byCat = {}
	for _, r in ipairs(ns.Recipes.ForProfession("enchanting")) do
		-- gear enchants only (they have an inventory type); other recipes come in later tabs
		if r.invType and ns.Search.Matches(query, r.name, r.desc, ns.db.searchEnglish and ns.Recipes.Entry(r.spellID).en or nil) then
			byCat[r.invType] = byCat[r.invType] or {}
			table.insert(byCat[r.invType], r)
		end
	end

	local rows = {}
	for _, cat in ipairs(ns.CATEGORY_ORDER) do
		local items = byCat[cat]
		if items then
			local open = searching or openCats[cat]
			rows[#rows + 1] = {
				header = true, height = 20, arrow = open and "open" or "closed",
				left = UI.CategoryLabel(cat) .. " " .. UI.COLORS.MUTED .. "(" .. #items .. ")|r",
				onClick = function() openCats[cat] = not openCats[cat]; Tab.Render() end,
			}
			if open then
				for _, r in ipairs(items) do
					local spellID = r.spellID
					local isOpen = openEnchants[spellID]
					local inList = ns.List.Has(ns.db.lists, spellID)
					rows[#rows + 1] = {
						indent = 14, height = 18, arrow = isOpen and "open" or "closed",
						left = r.short, right = UI.FormulaText(r),
						onClick = function() openEnchants[spellID] = not openEnchants[spellID]; Tab.Render() end,
						tooltip = function(tip)
							tip:SetText(r.name, 1, 1, 1)
							if r.desc ~= "" then tip:AddLine(r.desc, nil, nil, nil, true) end
						end,
						buttons = {
							{ icon = inList and ICON_IN_LIST or ICON_ADD, tip = inList and L.IN_LIST or L.ADD,
								onClick = function() UI.ToggleInList(spellID) end },
							{ icon = ICON_SEARCH, dim = not ns.AuctionSearch.IsOpen(),
								tip = ns.AuctionSearch.IsOpen() and L.SEARCH_THIS or L.OPEN_AH,
								onClick = function()
									openEnchants[spellID] = true
									UI.SearchReagents(r.reagents)
								end },
						},
					}
					if isOpen then
						UI.ReagentDescriptors(ns.Pricing.Reagents(r.reagents, ns.Pricing.Live()), 32, rows)
					end
				end
			end
		end
	end
	Tab.list:Render(rows)
end
