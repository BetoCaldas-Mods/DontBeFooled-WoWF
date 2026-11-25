local ADDON, ns = ...

-- The profession page, the same for every profession: a searchable list by category; categories and recipes
-- open with an arrow. A recipe that crafts an item has a quantity and is priced as materials, ready-made or both
-- (the switch beside the search field, db.view[profession]). Gear enchants stay one each, materials only.
local UI, L = ns.UI, ns.L
local Tab = {}
UI.ProfessionTab = Tab

local openCats, openRecipes = {}, {}
-- quantity typed per recipe, for this session only (spellID -> count; 1 when not typed)
local qtyByRecipe = {}
local query = ""
local profession = "enchanting"

local ICON_SEARCH = "Interface\\Common\\UI-Searchbox-Icon"
local ICON_ADD = "Interface\\PaperDollInfoFrame\\Character-Plus"
local ICON_IN_LIST = "Interface\\RaidFrame\\ReadyCheck-Ready"

local VIEW_OPTIONS = { { value = "mat", key = "VIEW_MAT" }, { value = "ready", key = "VIEW_READY" },
	{ value = "both", key = "VIEW_BOTH" } }

-- items = {{itemID=, need=, ready=}...}: need is what crafts use (what is owned covers it), ready is bought as is.
-- Searches the auction house for what is still to buy; when the prices are in, the first item opens in the
-- auction house's Buy screen (ns.Buy) with the quantity filled in, then onDone() (optional) runs.
function UI.SearchItems(items, onDone)
	if not ns.AuctionSearch.IsOpen() then
		ns.Print(L.OPEN_AH)
		return
	end
	local ids, amount, toBuy = {}, {}, {}
	for _, it in ipairs(items) do
		local n = (it.ready or 0) + ns.Cost.ToBuy(it.need or 0, (ns.Sources.Owned(it.itemID)) or 0)
		if n > 0 then
			if not amount[it.itemID] then ids[#ids + 1] = it.itemID end
			amount[it.itemID] = (amount[it.itemID] or 0) + n
			toBuy[#toBuy + 1] = it
		end
	end
	ns.AuctionSearch.Queue(ids, amount, UI.Refresh, function()
		UI.Refresh()
		if #toBuy > 0 then ns.Buy.Start(toBuy) end
		if onDone then onDone() end
	end)
	UI.Refresh()
end

-- reagents: {{itemID=, qty=}...} or { [itemID] = qty }. Never the formula.
function UI.SearchReagents(reagents)
	local items = {}
	if reagents[1] then
		for _, r in ipairs(reagents) do items[#items + 1] = { itemID = r.itemID, need = r.qty } end
	else
		for itemID, qty in pairs(reagents) do items[#items + 1] = { itemID = itemID, need = qty } end
		table.sort(items, function(a, b) return a.itemID < b.itemID end)
	end
	UI.SearchItems(items)
end

function UI.ToggleInList(spellID, qty)
	local list = ns.db.lists
	if ns.List.Has(list, spellID) then
		ns.List.Remove(list, spellID)
	else
		local replaced = ns.List.Add(list, spellID, qty or 1)
		if replaced then
			local old = ns.Recipes.Get(replaced)
			ns.Print(string.format(L.REPLACED, old and old.name or tostring(replaced),
				UI.CategoryLabel(ns.Recipes.Entry(replaced).t)))
		end
	end
	UI.Refresh()
end

local function viewOf(key)
	local v = type(ns.db.view) == "table" and ns.db.view[key]
	if v == "ready" or v == "both" then return v end
	return "mat"
end

local function setView(key, v)
	if type(ns.db.view) ~= "table" then ns.db.view = {} end
	ns.db.view[key] = v
	Tab.Render()
end

local function qtyOf(r)
	if r.isGear then return 1 end
	return qtyByRecipe[r.spellID] or 1
end

-- Which parts a recipe shows in this view: materials, ready-made. Gear enchants and items that cannot be bought
-- (bind on pickup) show materials only.
local function parts(r, view)
	if r.isGear or not r.output or not ns.Recipes.CanBuyReady(r) then return true, false end
	return view ~= "ready", view ~= "mat"
end

local function scaledReagents(r, qty)
	return ns.Crafts.Scale(r.reagents, ns.Crafts.Times(qty, r.yield))
end

-- What the search button of a recipe looks for: exactly what the view shows.
local function searchItems(r, view)
	local qty = qtyOf(r)
	local mat, ready = parts(r, view)
	local items = {}
	if mat then
		for _, x in ipairs(scaledReagents(r, qty)) do items[#items + 1] = { itemID = x.itemID, need = x.qty } end
	end
	if ready then items[#items + 1] = { itemID = r.output, need = 0, ready = qty } end
	return items
end

local function hasOutput(recipes)
	for _, r in ipairs(recipes) do
		if r.output then return true end
	end
	return false
end

function Tab.Create(parent)
	local seg = UI.CreateSegment(parent)
	seg:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, -2)
	seg:Hide()
	Tab.segment = seg

	local box = CreateFrame("EditBox", nil, parent, "SearchBoxTemplate")
	box:SetHeight(20)
	box:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, 0)
	box:SetAutoFocus(false)
	if box.Instructions then box.Instructions:SetText(L.SEARCH_HINT) end
	box:HookScript("OnTextChanged", function(self)
		query = self:GetText() or ""
		Tab.Render()
	end)
	Tab.box = box
	Tab.placeSearch(false)

	Tab.list = UI.CreateScrollList(parent)
	Tab.list.scroll:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -6, -6)
	Tab.list.scroll:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -24, 0)
end

-- The search field takes the whole width, or stops before the view switch.
function Tab.placeSearch(withSwitch)
	if Tab.withSwitch == withSwitch then return end
	Tab.withSwitch = withSwitch
	local box = Tab.box
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", box:GetParent(), "TOPLEFT", 8, 0)
	if withSwitch then
		box:SetPoint("TOPRIGHT", Tab.segment, "TOPLEFT", -8, 2)
	else
		box:SetPoint("TOPRIGHT", box:GetParent(), "TOPRIGHT", -4, 0)
	end
end

-- Shows profession `key` (a key of ns.PROFESSIONS).
function Tab.Show(key)
	profession = key
	Tab.Render()
end

local function groupsOf(key, recipes)
	if key == "enchanting" then return ns.Catalog.Group(recipes, ns.CATEGORY_ORDER, { "CRAFTED" }) end
	return ns.Catalog.Group(recipes)
end

-- The recipe row and, when it is open, its priced parts.
local function addRecipe(rows, r, indent, view, deps)
	local spellID = r.spellID
	local isOpen = openRecipes[spellID]
	local inList = ns.List.Has(ns.db.lists, spellID)
	local ahOpen = ns.AuctionSearch.IsOpen()
	rows[#rows + 1] = {
		indent = indent, height = 18, arrow = isOpen and "open" or "closed",
		left = r.short, right = UI.FormulaText(r),
		onClick = function() openRecipes[spellID] = not openRecipes[spellID]; Tab.Render() end,
		tooltip = function(tip)
			tip:SetText(r.name, 1, 1, 1)
			if r.desc ~= "" then tip:AddLine(r.desc, nil, nil, nil, true) end
		end,
		qty = not r.isGear and {
			key = spellID, value = qtyOf(r),
			-- stored while typing (no repaint), so the search and + buttons use what the box shows
			onInput = function(v) qtyByRecipe[spellID] = v end,
			onChange = function(v) qtyByRecipe[spellID] = v; Tab.Render() end,
		} or nil,
		buttons = {
			{ icon = inList and ICON_IN_LIST or ICON_ADD, tip = inList and L.IN_LIST or L.ADD,
				onClick = function() UI.ToggleInList(spellID, qtyOf(r)) end },
			{ icon = ICON_SEARCH, dim = not ahOpen, tip = ahOpen and L.SEARCH_THIS or L.OPEN_AH,
				onClick = function()
					openRecipes[spellID] = true
					UI.SearchItems(searchItems(r, view))
				end },
		},
	}
	if not isOpen then return end
	local qty = qtyOf(r)
	local mat, ready = parts(r, view)
	local detail = indent + 18
	if mat then
		UI.ReagentDescriptors(ns.Pricing.Reagents(scaledReagents(r, qty), deps), detail, rows,
			{ totalLabel = not r.isGear and L.MAT_TOTAL or nil, noSourceNote = not ready })
	end
	if ready then
		local row, priced = ns.Pricing.Ready(r.output, qty, deps)
		UI.ReadyDescriptors(row, priced, detail, rows)
	end
end

function Tab.Render()
	local key = profession
	local searching = query:find("%S") ~= nil
	local all = searching and ns.db.settings and ns.db.settings.searchAll == true
	local view = viewOf(key)
	local deps = ns.Pricing.Live()
	local english = ns.db.searchEnglish and function(id)
		local entry = ns.Recipes.Entry(id)
		return entry and entry.en
	end or nil

	local keys = { key }
	if all then
		keys = {}
		for _, p in ipairs(ns.PROFESSIONS) do keys[#keys + 1] = p.key end
	end

	local rows, anyOutput = {}, false
	for _, pk in ipairs(keys) do
		local everything = ns.Recipes.ForProfession(pk)
		if pk == key and hasOutput(everything) then anyOutput = true end
		local recipes = ns.Catalog.Filter(everything, query, english)
		if #recipes > 0 then
			local base = 0
			if all then
				rows[#rows + 1] = {
					header = true, height = 20,
					left = (L["PROF_" .. pk:upper()] or pk) .. " " .. UI.COLORS.MUTED .. "(" .. #recipes .. ")|r",
				}
				base = 14
				if hasOutput(recipes) then anyOutput = true end
			end
			for _, g in ipairs(groupsOf(pk, recipes)) do
				local catKey = pk .. "|" .. tostring(g.key)
				local open = searching or openCats[catKey]
				rows[#rows + 1] = {
					header = true, height = 20, indent = base, arrow = open and "open" or "closed",
					left = g.label .. " " .. UI.COLORS.MUTED .. "(" .. #g.items .. ")|r",
					onClick = function() openCats[catKey] = not openCats[catKey]; Tab.Render() end,
				}
				if open then
					for _, r in ipairs(g.items) do addRecipe(rows, r, base + 14, view, deps) end
				end
			end
		end
	end

	-- the Materials | Ready | Both switch, only where some recipe crafts an item
	if anyOutput then
		local options = {}
		for i, o in ipairs(VIEW_OPTIONS) do options[i] = { value = o.value, label = L[o.key] } end
		Tab.segment:Set({ options = options, selected = view, onSelect = function(v) setView(key, v) end })
		Tab.segment:Show()
	else
		Tab.segment:Hide()
	end
	Tab.placeSearch(anyOutput)
	Tab.list:Render(rows)
end
