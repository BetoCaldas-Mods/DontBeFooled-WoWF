local ADDON, ns = ...

-- Recipes as the game describes them: name, description and reagents come from the client at runtime,
-- in the client's language. Only the spell IDs and a few facts per recipe (Data/Recipes/<profession>.lua,
-- read through ns.RecipeData) ship with the addon.
local Recipes = {}
ns.Recipes = Recipes

local cache = {}
local listeners = {}
local pending = false
Recipes.missing = {}

local function notify()
	if pending then return end
	pending = true
	C_Timer.After(0.2, function()
		pending = false
		for _, fn in ipairs(listeners) do fn() end
	end)
end

-- fn() runs (debounced) when names, descriptions or items finish loading.
function Recipes.OnUpdate(fn)
	listeners[#listeners + 1] = fn
end

-- Asks the client to load a spell once; SPELL_DATA_LOAD_RESULT then refreshes the window.
local requested = {}
local function requestSpell(spellID)
	if requested[spellID] then return end
	requested[spellID] = true
	if C_Spell and C_Spell.RequestLoadSpellData then C_Spell.RequestLoadSpellData(spellID) end
end

local function description(spellID)
	local desc = C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(spellID)
	if not desc or desc == "" then requestSpell(spellID) end
	return desc or ""
end

-- spellID -> profession key, built once from ns.RecipeData.
local index
local function buildIndex()
	index = {}
	for _, p in ipairs(ns.PROFESSIONS or {}) do
		for spellID in pairs(ns.RecipeData[p.key] or {}) do index[spellID] = p.key end
	end
end

-- The shipped data row for a spell and the profession it belongs to, or nil.
function Recipes.Entry(spellID)
	if not index then buildIndex() end
	local key = index[spellID]
	if not key then return nil end
	return ns.RecipeData[key][spellID], key
end

local function nonEmpty(v)
	return type(v) == "string" and v ~= ""
end

-- Pure decision behind itemCategory. Arguments are GetItemInfoInstant's values (itemType and itemSubType are
-- already localized) plus up to two optional (classID, subclassID) -> name lookups, tried in order.
-- Never returns an empty label; "..." means nothing usable was found. Returns label, key.
function Recipes.Categorize(itemType, itemSubType, equipLoc, classID, subclassID, lookupA, lookupB)
	if (classID == 2 or classID == 4) and nonEmpty(equipLoc) and nonEmpty(_G[equipLoc]) then
		return _G[equipLoc], equipLoc
	end
	local key = tostring(classID) .. ":" .. tostring(subclassID)
	if nonEmpty(itemSubType) then return itemSubType, key end
	if classID and subclassID then
		for _, lookup in ipairs({ lookupA or false, lookupB or false }) do
			if lookup then
				local ok, name = pcall(lookup, classID, subclassID)
				if ok and nonEmpty(name) then return name, key end
			end
		end
	end
	if nonEmpty(itemType) then return itemType, key end
	return "...", key
end

-- Category of a crafted item: the slot name for gear, else the item's subtype name; "..." if unknown.
-- Returns label, key (key is stable, for grouping and sorting).
local function itemCategory(itemID)
	if not itemID or not GetItemInfoInstant then return "...", "?" end
	local ok, _, itemType, itemSubType, equipLoc, _, classID, subclassID = pcall(GetItemInfoInstant, itemID)
	if not ok or not classID then return "...", "?" end
	return Recipes.Categorize(itemType, itemSubType, equipLoc, classID, subclassID,
		C_Item and C_Item.GetItemSubClassInfo, GetItemSubClassInfo)
end

local function build(spellID)
	local entry, profession = Recipes.Entry(spellID)
	if not entry then return nil end
	local ok, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, spellID, false)
	if not ok or type(schematic) ~= "table" or not schematic.name or schematic.name == "" then
		Recipes.missing[spellID] = true
		requestSpell(spellID) -- retried when the spell's data arrives
		return nil
	end
	Recipes.missing[spellID] = nil
	local reagents = {}
	for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
		local first = slot.reagents and slot.reagents[1]
		if first and first.itemID and (slot.quantityRequired or 0) > 0 then
			reagents[#reagents + 1] = { itemID = first.itemID, qty = slot.quantityRequired }
		end
	end
	local category, categoryKey
	if entry.t then
		category = ns.UI and ns.UI.CategoryLabel and ns.UI.CategoryLabel(entry.t) or ns.L["CAT_" .. entry.t] or entry.t
		categoryKey = entry.t
	elseif profession == "enchanting" then
		category, categoryKey = ns.L.CAT_CRAFTED, "CRAFTED"
	else
		category, categoryKey = itemCategory(entry.o)
	end
	return {
		spellID = spellID,
		profession = profession,
		output = entry.o,
		yield = entry.y,
		category = category,
		categoryKey = categoryKey,
		isGear = entry.o == nil,
		name = schematic.name,
		short = ns.Search.ShortName(schematic.name),
		desc = description(spellID),
		invType = entry.t,
		formula = entry.f or nil,
		reagents = reagents,
	}
end

function Recipes.Get(spellID)
	if type(spellID) ~= "number" then return nil end
	local r = cache[spellID]
	if r == nil then
		r = build(spellID) or false
		cache[spellID] = r
	elseif r then
		if r.desc == "" then r.desc = description(spellID) end
		-- the item's category was not known yet when the recipe was built: ask again
		if r.category == "..." and r.output then r.category, r.categoryKey = itemCategory(r.output) end
	end
	return r or nil
end

local function sortedRecipes(keys)
	local all = {}
	for _, key in ipairs(keys) do
		for spellID in pairs(ns.RecipeData[key] or {}) do
			local r = Recipes.Get(spellID)
			if r then all[#all + 1] = r end
		end
	end
	table.sort(all, function(a, b)
		if a.short ~= b.short then return a.short < b.short end
		return a.spellID < b.spellID
	end)
	return all
end

-- Every recipe of one profession the game knows, sorted by short name.
function Recipes.ForProfession(key)
	return sortedRecipes({ key })
end

-- Every recipe of every profession, sorted by short name.
function Recipes.All()
	local keys = {}
	for _, p in ipairs(ns.PROFESSIONS) do keys[#keys + 1] = p.key end
	return sortedRecipes(keys)
end

-- The spell IDs of the recipes that make itemID (sorted; empty when none).
local outputs
function Recipes.ForOutput(itemID)
	if not outputs then outputs = ns.Known.OutputIndex(ns.RecipeData, ns.PROFESSIONS) end
	return outputs[itemID] or {}
end

-- Key of the profession whose first recipe makes this item ("engineering"...), or nil.
function Recipes.ProfessionOf(itemID)
	local spellID = Recipes.ForOutput(itemID)[1]
	if not spellID then return nil end
	local _, key = Recipes.Entry(spellID)
	return key
end

-- Whether the crafted item can be bought ready-made instead of crafted.
function Recipes.CanBuyReady(recipe)
	if recipe.isGear then return ns.Crafts.CanBuyReady(true, nil) end
	local bindType = select(14, GetItemInfo(recipe.output))
	if bindType == nil then Recipes.ItemName(recipe.output) end -- asks the client to load it
	return ns.Crafts.CanBuyReady(false, bindType)
end

-- Item name, or nil while the client is still loading it (a load is requested and OnUpdate fires later).
-- Names once seen are kept: the client can drop an item from its cache, and the name would turn into "..." again.
local names = {}
function Recipes.ItemName(itemID)
	local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
	if not name then
		name = GetItemInfo(itemID)
		if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
	end
	if name then names[itemID] = name end
	return name or names[itemID]
end

local f = CreateFrame("Frame")
-- pcall: an event this client does not have must not stop the file from loading.
pcall(f.RegisterEvent, f, "GET_ITEM_INFO_RECEIVED")
pcall(f.RegisterEvent, f, "SPELL_DATA_LOAD_RESULT")
f:SetScript("OnEvent", function(_, event, id)
	if event == "SPELL_DATA_LOAD_RESULT" then
		if not requested[id] then return end -- not one of ours
		if cache[id] == false then cache[id] = nil end
	end
	notify()
end)
