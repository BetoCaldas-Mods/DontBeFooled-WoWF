local ADDON, ns = ...

-- How a profession page lists its recipes: which ones match the search, and in which category groups.
-- Pure: no WoW API (ns.Search does the text matching).
local Catalog = {}
ns.Catalog = Catalog

-- The recipes ({spellID=, name=, desc=}...) matching the query, in the same order.
-- english(spellID) -> English name or nil (optional): a non-English client can also be searched in English.
function Catalog.Filter(recipes, query, english)
	if not (query or ""):find("%S") then return recipes end
	local out = {}
	for _, r in ipairs(recipes) do
		if ns.Search.Matches(query, r.name, r.desc, english and english(r.spellID) or nil) then out[#out + 1] = r end
	end
	return out
end

-- Groups recipes by categoryKey: { {key=, label=, items={...}} }, items keep their order.
-- Keys in `first` come first in that order, keys in `last` come last in that order; every other group sits
-- between them, alphabetical by label (accents and case ignored), then by key.
function Catalog.Group(recipes, first, last)
	local rank = {}
	for i, key in ipairs(first or {}) do rank[key] = i - 100000 end
	for i, key in ipairs(last or {}) do rank[key] = 100000 + i end

	local groups, byKey = {}, {}
	for _, r in ipairs(recipes) do
		local key = r.categoryKey or "?"
		local g = byKey[key]
		if not g then
			g = { key = key, label = r.category or "...", items = {} }
			byKey[key] = g
			groups[#groups + 1] = g
		end
		g.items[#g.items + 1] = r
	end

	table.sort(groups, function(a, b)
		local ra, rb = rank[a.key] or 0, rank[b.key] or 0
		if ra ~= rb then return ra < rb end
		local la, lb = ns.Search.Normalize(a.label), ns.Search.Normalize(b.label)
		if la ~= lb then return la < lb end
		return tostring(a.key) < tostring(b.key)
	end)
	return groups
end
