dofile(PROJECT_ROOT .. "/tests/bootstrap.lua")

local suites = { "test_money", "test_search", "test_cost", "test_list", "test_crafts", "test_sources", "test_pricing", "test_locales", "test_stock", "test_history", "test_buyqueue", "test_catalog", "test_listplan", "test_categorize", "test_known", "test_orders", "test_tablelayout", "test_recipes", "test_vendorcheck", "test_vendortooltip", "test_tooltip", "test_tsm", "test_disenchant", "test_destination", "test_bars" }
for _, name in ipairs(suites) do
	local path = PROJECT_ROOT .. "/tests/" .. name .. ".lua"
	local chunk = loadfile(path) -- fengari has no io library; a missing suite just isn't loaded
	if chunk then
		local ok, err = pcall(chunk)
		if not ok then
			T.failed = T.failed + 1
			print("FAIL  " .. name .. " (load)\n      " .. tostring(err))
		end
	end
end

print(string.format("%d passed, %d failed", T.passed, T.failed))
return T.failed == 0 and 0 or 1
