local _, ns = ...

-- Item API calls that work whichever way the client offers them. WoW Forever 1.60.1 (2026-11-27) removed the
-- global GetItemInfo and GetItemInfoInstant, so the C_Item version comes first and the old global is the fallback.
-- The function is looked up on every call (not at load time), and a client with neither returns nothing.
local Compat = {}
ns.Compat = Compat

local function pick(name)
	return function(...)
		local fn = (C_Item and C_Item[name]) or _G[name]
		if fn then return fn(...) end
	end
end

Compat.GetItemInfo = pick("GetItemInfo")
Compat.GetItemInfoInstant = pick("GetItemInfoInstant")
Compat.GetItemQualityColor = pick("GetItemQualityColor")
Compat.GetItemSubClassInfo = pick("GetItemSubClassInfo")
