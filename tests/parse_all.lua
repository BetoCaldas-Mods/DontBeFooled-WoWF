-- Syntax check of every addon file listed in the .toc (does not run them).
local files = { "Core/Init.lua", "Core/Compat.lua", "Core/Money.lua", "Core/VendorCheck.lua", "Core/Destination.lua", "Core/Bars.lua", "Core/Search.lua", "Core/Catalog.lua", "Core/Cost.lua", "Core/Pricing.lua", "Core/List.lua", "Core/Crafts.lua", "Core/Stock.lua", "Core/BuyQueue.lua", "Core/ListPlan.lua", "Core/Known.lua", "Core/Disenchant.lua", "Core/Orders.lua", "Core/TableLayout.lua", "Sources/Known.lua", "UI/Buy.lua", "Sources/Auctionator.lua", "Sources/Stock.lua", "Sources/History.lua",
	"Data/Recipes/enchanting.lua", "Data/Recipes/alchemy.lua", "Data/Recipes/blacksmithing.lua", "Data/Recipes/leatherworking.lua", "Data/Recipes/tailoring.lua", "Data/Recipes/engineering.lua", "Data/Recipes/cooking.lua", "Data/Recipes/firstaid.lua", "Data/Recipes/poisons.lua", "Data/Recipes/smelting.lua", "Data/Professions.lua", "Sources/Sources.lua", "Sources/TSM.lua", "Core/Recipes.lua", "Core/AuctionSearch.lua",
	"Core/Debug.lua", "UI/Widgets.lua", "UI/Table.lua", "UI/ProfessionTab.lua", "UI/ListTab.lua", "UI/OrdersTab.lua", "Data/Orders.lua", "Data/Darkmoon.lua", "UI/MainWindow.lua", "UI/Settings.lua", "UI/VendorTooltip.lua", "UI/DarkmoonTooltip.lua", "UI/Tooltip.lua", "UI/DestinationBar.lua", "UI/PostGuard.lua",
	"UI/MinimapButton.lua", "Locales/ptBR.lua", "Locales/deDE.lua", "Locales/frFR.lua", "Locales/esES.lua",
	"Locales/itIT.lua", "Locales/ruRU.lua", "Locales/koKR.lua", "Locales/zhCN.lua", "Locales/zhTW.lua" }
local bad = 0
for _, f in ipairs(files) do
	local chunk, err = loadfile(PROJECT_ROOT .. "/" .. f)
	if not chunk then bad = bad + 1; print("SYNTAX  " .. err) end
end
print(#files .. " files, " .. bad .. " with syntax errors")
return bad == 0 and 0 or 1
