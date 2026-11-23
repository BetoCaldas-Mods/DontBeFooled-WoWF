local ADDON, ns = ...

-- /dbf             open or close the window
-- /dbf debug ...   checks used while building the addon:
--   count | recipe <spellID> | price <itemID> | owned <itemID> | ah <itemID> [itemID...]
local function debug(cmd, rest)
	local p = ns.Print
	if cmd == "count" then
		local n = #ns.Recipes.All()
		local missing = 0
		for _ in pairs(ns.Recipes.missing) do missing = missing + 1 end
		p(string.format("%d enchants, %d without data", n, missing))
	elseif cmd == "recipe" then
		local r = ns.Recipes.Get(tonumber(rest))
		if not r then return p("no data for " .. tostring(rest)) end
		p(r.name .. "  short=" .. r.short .. "  type=" .. r.invType .. "  formula=" .. tostring(r.formula))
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
	else
		p("debug: count | recipe <spellID> | price <itemID> | owned <itemID> | ah <itemID...>")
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
