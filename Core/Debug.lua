local ADDON, ns = ...

-- /dbf             open or close the window
-- /dbf debug ...   checks used while building the addon:
--   count | recipe <spellID> | price <itemID> | owned <itemID> | ah <itemID> [itemID...]
--   probe <spellID> <categoryID> <itemID>
local function debug(cmd, rest)
	local p = ns.Print
	if cmd == "count" then
		local total = 0
		for _, prof in ipairs(ns.PROFESSIONS) do
			local n = #ns.Recipes.ForProfession(prof.key)
			total = total + n
			p(prof.key .. ": " .. n)
		end
		local missing = 0
		for _ in pairs(ns.Recipes.missing) do missing = missing + 1 end
		p(string.format("%d recipes, %d without data", total, missing))
	elseif cmd == "recipe" then
		local r = ns.Recipes.Get(tonumber(rest))
		if not r then return p("no data for " .. tostring(rest)) end
		p(r.name .. "  short=" .. r.short .. "  type=" .. tostring(r.invType) .. "  category=" .. tostring(r.category) .. "  formula=" .. tostring(r.formula))
		for _, g in ipairs(r.reagents) do p("  " .. g.itemID .. " x" .. g.qty .. " " .. (ns.Recipes.ItemName(g.itemID) or "...")) end
		p("  " .. r.desc)
	elseif cmd == "price" then
		local v, age, s = ns.Sources.UnitPrice(tonumber(rest))
		p((s and s.name or "no source") .. ": " .. (v and ns.Money.Format(v) or "nil")
			.. (age and ("  (" .. math.floor(age / 60) .. " min old)") or ""))
	elseif cmd == "owned" then
		p(string.format("total %d  this character %d  others %d", ns.Sources.Owned(tonumber(rest))))
	elseif cmd == "ah" then
		if not ns.AuctionSearch.IsOpen() then return p(ns.L.OPEN_AH) end
		local ids = {}
		for id in rest:gmatch("%d+") do ids[#ids + 1] = tonumber(id) end
		ns.AuctionSearch.Queue(ids, {}, function(itemID)
			local r = ns.AuctionSearch.Get(itemID)
			local out = {}
			for i = 1, math.min(5, #r.listings) do
				out[#out + 1] = r.listings[i].qty .. "x " .. ns.Money.Format(r.listings[i].price)
			end
			p(itemID .. ": " .. (#out > 0 and table.concat(out, " | ") or "no listings"))
		end, function() p("done") end)
	elseif cmd == "probe" then
		-- checks, outside Enchanting, what the client exposes for a recipe, a category and an item
		local spellID, categoryID, itemID = rest:match("^(%d+)%s+(%d+)%s+(%d+)$")
		if not spellID then return p("probe <spellID> <categoryID> <itemID>") end
		spellID, categoryID, itemID = tonumber(spellID), tonumber(categoryID), tonumber(itemID)
		local ok, s = pcall(C_TradeSkillUI.GetRecipeSchematic, spellID, false)
		if not ok then
			p("schematic: error " .. tostring(s))
		elseif not s then
			p("schematic: nil")
		else
			p("schematic: " .. tostring(s.name))
			for _, slot in ipairs(s.reagentSlotSchematics or {}) do
				local r = slot.reagents and slot.reagents[1]
				p("  " .. tostring(r and r.itemID) .. " x" .. tostring(slot.quantityRequired))
			end
		end
		local ok2, c = pcall(C_TradeSkillUI.GetCategoryInfo, categoryID)
		p("category: " .. (not ok2 and ("error " .. tostring(c)) or (c and tostring(c.name) or "nil")))
		local ok3, bind = pcall(function() return (select(14, GetItemInfo(itemID))) end)
		p("bindType: " .. (not ok3 and ("error " .. tostring(bind)) or tostring(bind)))
	else
		p("debug: count | recipe <spellID> | price <itemID> | owned <itemID> | ah <itemID...> | probe <spellID> <categoryID> <itemID>")
	end
end

SLASH_DONTBEFOOLED1 = "/dbf"
SlashCmdList.DONTBEFOOLED = function(msg)
	local word, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	if word == "debug" then
		local cmd, args = rest:match("^(%S*)%s*(.-)$")
		debug(cmd, args)
	elseif word == "minimap" then
		ns.UI.ToggleMinimapButton()
	elseif word == "price" then
		-- /dbf price <TSM price expression>: which TSM value is used (default first(DBMinBuyout, DBMarket))
		if rest == "" then return ns.Print(string.format(ns.L.PRICE_SHOW, ns.db.priceString)) end
		if TSM_API and TSM_API.IsCustomPriceValid then
			local ok, valid, err = pcall(TSM_API.IsCustomPriceValid, rest)
			if not ok or not valid then return ns.Print(string.format(ns.L.PRICE_INVALID, tostring(err or rest))) end
		end
		ns.db.priceString = rest
		ns.Print(string.format(ns.L.PRICE_SHOW, rest))
		ns.UI.Refresh()
	else
		ns.UI.Toggle()
	end
end
