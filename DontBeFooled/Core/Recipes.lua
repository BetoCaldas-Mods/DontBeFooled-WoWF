local ADDON, ns = ...

-- Enchants as the game describes them: name, description and reagents come from the client at runtime,
-- in the client's language. Only the list of spell IDs (Data/Enchants.lua) ships with the addon.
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

local function build(spellID)
	local entry = ns.Enchants[spellID]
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
	return {
		spellID = spellID,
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
	elseif r and r.desc == "" then
		r.desc = description(spellID)
	end
	return r or nil
end

-- Every enchant the game knows, sorted by short name.
function Recipes.All()
	local all = {}
	for spellID in pairs(ns.Enchants) do
		local r = Recipes.Get(spellID)
		if r then all[#all + 1] = r end
	end
	table.sort(all, function(a, b) return a.short < b.short end)
	return all
end

-- Item name, or nil while the client is still loading it (a load is requested and OnUpdate fires later).
function Recipes.ItemName(itemID)
	local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
	if not name then
		name = GetItemInfo(itemID)
		if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
	end
	return name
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
