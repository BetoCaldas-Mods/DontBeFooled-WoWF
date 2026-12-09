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

-- The block of writs, crates and Darkmoon turn-ins (lists.orders): items
-- {kind = "writ"|"crate"|"darkmoon", id = itemID, qty, mode}.
local ORDERS = "orders"

-- Which kinds keep a quantity, and which a ready/materials mode.
local HAS_QTY = { crate = true, darkmoon = true }
local HAS_MODE = { writ = true, darkmoon = true }

local function orderItem(kind, id, qty, mode)
	return {
		kind = kind, id = id, qty = HAS_QTY[kind] and List.NormalizeQty(qty) or 1,
		mode = HAS_MODE[kind] and (isMode(mode) and mode or "ready") or "mat",
	}
end

local function orderKnown(kind, id)
	if type(id) ~= "number" then return false end
	if kind == "darkmoon" then
		return ns.DarkmoonData ~= nil and ns.DarkmoonData.turnins[id] ~= nil
	end
	local data = (kind == "writ" or kind == "crate") and ns.OrderData and ns.OrderData[kind .. "s"]
	return data and data[id] ~= nil or false
end

local function find(lists, spellID)
	for key, block in pairs(lists) do
		if key ~= ORDERS then
			for i, it in ipairs(block.items) do
				if it.id == spellID then return block, i, key end
			end
		end
	end
end

local function findOrder(lists, kind, id)
	local block = lists[ORDERS]
	if not block then return nil end
	for i, it in ipairs(block.items) do
		if it.kind == kind and it.id == id then return block, i end
	end
end

function List.HasOrder(lists, kind, id)
	return findOrder(lists, kind, id) ~= nil
end

-- A writ is done once (it was daily before the 2026-12-08 hotfixes): always one, priced ready-made or as materials
-- (mode, "ready" by default).
-- Crates: qty of them, filled with reagents (mode "mat"). Darkmoon turn-ins: qty turn-ins, with a mode.
function List.AddOrder(lists, kind, id, qty, mode)
	local block, i = findOrder(lists, kind, id)
	if block then
		if HAS_QTY[kind] then block.items[i].qty = List.NormalizeQty(qty) end
		return
	end
	block = lists[ORDERS] or { items = {} }
	lists[ORDERS] = block
	block.items[#block.items + 1] = orderItem(kind, id, qty, mode)
end

function List.RemoveOrder(lists, kind, id)
	local block, i = findOrder(lists, kind, id)
	if not block then return end
	table.remove(block.items, i)
	if #block.items == 0 then lists[ORDERS] = nil end
end

function List.SetOrderQty(lists, kind, id, qty)
	local block, i = findOrder(lists, kind, id)
	if block and HAS_QTY[kind] then block.items[i].qty = List.NormalizeQty(qty) end
end

function List.SetOrderMode(lists, kind, id, mode)
	local block, i = findOrder(lists, kind, id)
	if block and HAS_MODE[kind] and isMode(mode) then block.items[i].mode = mode end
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
	local orders = lists[ORDERS]
	if orders and #orders.items > 0 then out[#out + 1] = { key = ORDERS, items = orders.items } end
	return out
end

local function sanitizeOrders(raw)
	if type(raw) ~= "table" or type(raw.items) ~= "table" then return nil end
	local clean, seen = { items = {} }, {}
	for _, it in ipairs(raw.items) do
		local kind, id = type(it) == "table" and it.kind, type(it) == "table" and it.id
		if orderKnown(kind, id) and not seen[kind .. id] then
			seen[kind .. id] = true
			clean.items[#clean.items + 1] = orderItem(kind, id, it.qty, it.mode)
		end
	end
	return #clean.items > 0 and clean or nil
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
	clean[ORDERS] = sanitizeOrders(lists[ORDERS])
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
