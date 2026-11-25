local ADDON, ns = ...

-- "My list": per profession, what one character wants to make (gear enchants: at most one per slot).
-- lists = { [key] = { default = "mat"|"ready", items = { {id=, qty=, mode=} } } }. Pure: no WoW API.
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

local function isMode(m) return m == "mat" or m == "ready" end

function List.NormalizeQty(v)
	if type(v) ~= "number" or v ~= v or v < 1 then return 1 end
	if v > 9999 then return 9999 end
	return math.floor(v)
end

-- Gear enchants (a slot, no crafted item) are one per slot, qty 1, always bought as materials.
local function gearGroup(entry)
	return entry and entry.t and not entry.o and List.SlotGroup(entry.t) or nil
end

local function find(lists, spellID)
	for key, block in pairs(lists) do
		for i, it in ipairs(block.items) do
			if it.id == spellID then return block, i, key end
		end
	end
end

function List.Has(lists, spellID)
	return find(lists, spellID) ~= nil
end

function List.Remove(lists, spellID)
	local block, i, key = find(lists, spellID)
	if not block then return end
	table.remove(block.items, i)
	if #block.items == 0 and block.default == "mat" then lists[key] = nil end
end

function List.Count(lists)
	local n = 0
	for _, block in pairs(lists) do n = n + #block.items end
	return n
end

function List.Clear(lists)
	for key in pairs(lists) do lists[key] = nil end
end

-- Adds the recipe with qty. Returns the spell ID it replaced in the same gear slot, or nil.
function List.Add(lists, spellID, qty)
	local entry, key = ns.Recipes.Entry(spellID)
	if not entry or not key then return nil end
	local group = gearGroup(entry)
	local block, i = find(lists, spellID)
	if block then
		if not group then block.items[i].qty = List.NormalizeQty(qty) end
		return nil
	end
	block = lists[key]
	if not block then
		block = { default = "mat", items = {} }
		lists[key] = block
	end
	if group then
		for j, it in ipairs(block.items) do
			if gearGroup(ns.Recipes.Entry(it.id)) == group then
				block.items[j] = { id = spellID, qty = 1, mode = "mat" }
				return it.id
			end
		end
		block.items[#block.items + 1] = { id = spellID, qty = 1, mode = "mat" }
	else
		block.items[#block.items + 1] = { id = spellID, qty = List.NormalizeQty(qty), mode = block.default }
	end
	return nil
end

-- Changes the quantity of a recipe already in the list; does nothing when it is not there (never adds).
-- Gear enchants stay at 1.
function List.SetQty(lists, spellID, qty)
	local block, i = find(lists, spellID)
	if not block or gearGroup(ns.Recipes.Entry(spellID)) then return end
	block.items[i].qty = List.NormalizeQty(qty)
end

function List.SetMode(lists, spellID, mode)
	if not isMode(mode) then return end
	local block, i = find(lists, spellID)
	if not block or gearGroup(ns.Recipes.Entry(spellID)) then return end
	block.items[i].mode = mode
end

function List.SetBlockMode(lists, key, mode)
	local block = lists[key]
	if not block or not isMode(mode) then return end
	block.default = mode
	for _, it in ipairs(block.items) do
		if not gearGroup(ns.Recipes.Entry(it.id)) then it.mode = mode end
	end
end

-- Blocks that have items, in ns.PROFESSIONS order: { {key=, items=} }.
function List.Blocks(lists)
	local out = {}
	for _, p in ipairs(ns.PROFESSIONS) do
		local block = lists[p.key]
		if block and #block.items > 0 then out[#out + 1] = { key = p.key, items = block.items } end
	end
	return out
end

-- Rebuilds saved lists, dropping what no longer fits the rules.
function List.Sanitize(lists)
	local clean = {}
	if type(lists) ~= "table" then return clean end
	local seen = {}
	for _, p in ipairs(ns.PROFESSIONS) do
		local raw = lists[p.key]
		if type(raw) == "table" then
			local block = { default = isMode(raw.default) and raw.default or "mat", items = {} }
			local used = {}
			for _, it in ipairs(type(raw.items) == "table" and raw.items or {}) do
				local id = type(it) == "table" and it.id
				local entry, key = nil, nil
				if type(id) == "number" then entry, key = ns.Recipes.Entry(id) end
				if entry and key == p.key and not seen[id] then
					local group = gearGroup(entry)
					if not (group and used[group]) then
						seen[id] = true
						if group then used[group] = true end
						local mode = block.default
						if group then mode = "mat" elseif isMode(it.mode) then mode = it.mode end
						block.items[#block.items + 1] = {
							id = id, qty = group and 1 or List.NormalizeQty(it.qty), mode = mode,
						}
					end
				end
			end
			if #block.items > 0 or block.default ~= "mat" then clean[p.key] = block end
		end
	end
	return clean
end

-- Moves the old flat db.list (enchant spell IDs) into db.lists.enchanting. Runs once.
function List.Migrate(db)
	if type(db.list) == "table" and db.lists == nil then
		local items = {}
		for _, id in ipairs(db.list) do
			items[#items + 1] = { id = id, qty = 1, mode = "mat" }
		end
		db.lists = List.Sanitize({ enchanting = { default = "mat", items = items } })
	end
	db.list = nil
end

-- items = { {id=, qty=} }; getReagents(spellID) -> {{itemID=, qty=}...} or nil.
-- Returns { [itemID] = total qty }, scaled by each item's qty.
function List.Aggregate(items, getReagents)
	local total = {}
	for _, it in ipairs(items) do
		for _, r in ipairs(getReagents(it.id) or {}) do
			total[r.itemID] = (total[r.itemID] or 0) + r.qty * it.qty
		end
	end
	return total
end
