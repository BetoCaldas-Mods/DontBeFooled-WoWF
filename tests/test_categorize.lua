-- Core/Recipes.lua creates an event frame when loaded; give it a throwaway stub for the load only.
local stubFrame = { RegisterEvent = function() end, SetScript = function() end }
CreateFrame = function() return stubFrame end
local ns = T.ns({ "Core/Recipes.lua" })
CreateFrame = nil
local cat = ns.Recipes.Categorize

T.test("categorize: gear with a valid slot name uses it", function()
	_G.INVTYPE_TESTSLOT = "Peitoral"
	local label, key = cat("Armadura", "Tecido", "INVTYPE_TESTSLOT", 4, 1)
	_G.INVTYPE_TESTSLOT = nil
	T.eq(label, "Peitoral"); T.eq(key, "INVTYPE_TESTSLOT")
end)

T.test("categorize: gear whose slot name is empty falls back to the subtype", function()
	_G.INVTYPE_TESTEMPTY = ""
	local label, key = cat("Armadura", "Diversos", "INVTYPE_TESTEMPTY", 4, 0)
	_G.INVTYPE_TESTEMPTY = nil
	T.eq(label, "Diversos"); T.eq(key, "4:0")
end)

T.test("categorize: consumable uses the instant subtype", function()
	local label, key = cat("Consumível", "Poção", "", 0, 1)
	T.eq(label, "Poção"); T.eq(key, "0:1")
end)

T.test("categorize: empty subtype uses the lookup functions in order", function()
	local label, key = cat("Consumível", "", "", 0, 1, function() return "" end, function(c, s) return "L" .. c .. s end)
	T.eq(label, "L01"); T.eq(key, "0:1")
	label = cat("Consumível", nil, "", 0, 1, nil, nil)
	T.eq(label, "Consumível")
end)

T.test("categorize: nothing at all gives '...'", function()
	local label = cat("", "", "", 0, 1, function() return nil end)
	T.eq(label, "...")
	label = cat(nil, nil, nil, 0, 1)
	T.eq(label, "...")
end)
