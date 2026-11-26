local ADDON, ns = ...

-- Crafting arithmetic: how many crafts a quantity takes, and what they cost in reagents. Pure: no WoW API.
local Crafts = {}
ns.Crafts = Crafts

-- Crafts needed to end up with at least qty items; a recipe yielding nil or <= 0 makes one.
function Crafts.Times(qty, yield)
	if not yield or yield <= 0 then yield = 1 end
	return math.ceil(qty / yield)
end

-- reagents ({{itemID=, qty=}...}) for `times` crafts, as a new list.
function Crafts.Scale(reagents, times)
	local out = {}
	for i, r in ipairs(reagents) do
		out[i] = { itemID = r.itemID, qty = r.qty * times }
	end
	return out
end

-- Whether "buy this ready-made" makes sense: not for gear enchants, not for bind-on-pickup (bindType 1).
-- A nil bindType means the item has not loaded yet; offer it, the answer firms up once it does.
function Crafts.CanBuyReady(isGear, bindType)
	if isGear or bindType == 1 then return false end
	return true
end
