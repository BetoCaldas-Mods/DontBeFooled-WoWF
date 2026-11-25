local ADDON, ns = ...

-- "My list": the enchants for one character, at most one per gear slot. Pure: no WoW API.
local List = {}
ns.List = List

-- Inventory types that share one slot on a character.
local GROUPS = {
	INVTYPE_WEAPON = "MAINHAND", INVTYPE_2HWEAPON = "MAINHAND",
	INVTYPE_SHIELD = "OFFHAND", INVTYPE_HOLDABLE = "OFFHAND",
}

function List.SlotGroup(invType)
	return GROUPS[invType] or invType
end

local function groupOf(spellID)
	local e = ns.Recipes.Entry(spellID)
	return e and e.t and List.SlotGroup(e.t)
end

function List.Has(list, spellID)
	for _, id in ipairs(list) do
		if id == spellID then return true end
	end
	return false
end

function List.Remove(list, spellID)
	for i = #list, 1, -1 do
		if list[i] == spellID then table.remove(list, i) end
	end
end

-- Adds the enchant. Returns the spell ID it replaced in the same slot, or nil.
function List.Add(list, spellID)
	local group = groupOf(spellID)
	if not group or List.Has(list, spellID) then return nil end
	for i, id in ipairs(list) do
		if groupOf(id) == group then
			list[i] = spellID
			return id
		end
	end
	list[#list + 1] = spellID
	return nil
end

-- Rebuilds a saved list, dropping what no longer fits the rules.
function List.Sanitize(list)
	local clean = {}
	if type(list) ~= "table" then return clean end
	local used = {}
	for _, id in ipairs(list) do
		local group = type(id) == "number" and groupOf(id)
		if group and not used[group] then
			used[group] = true
			clean[#clean + 1] = id
		end
	end
	return clean
end

-- getReagents(spellID) -> {{itemID=, qty=}...} or nil. Returns { [itemID] = total qty }.
function List.Aggregate(list, getReagents)
	local total = {}
	for _, id in ipairs(list) do
		for _, r in ipairs(getReagents(id) or {}) do
			total[r.itemID] = (total[r.itemID] or 0) + r.qty
		end
	end
	return total
end
