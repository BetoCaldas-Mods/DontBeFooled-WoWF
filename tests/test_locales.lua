-- Every language file must translate every English text, keep the same %d/%s placeholders in the same
-- order, and add no unknown keys.
local LOCALES = {
	ptBR = "ptBR", deDE = "deDE", frFR = "frFR", esES = "esES", esMX = "esES", itIT = "itIT",
	ruRU = "ruRU", koKR = "koKR", zhCN = "zhCN", zhTW = "zhTW",
}

local function load(locale)
	local saved = GetLocale
	GetLocale = function() return locale end
	local ns = {}
	T.load("Core/Init.lua", ns)
	for _, file in pairs(LOCALES) do T.load("Locales/" .. file .. ".lua", ns) end
	GetLocale = saved
	return ns.L
end

local function placeholders(s)
	return (s:gsub("%%%%", ""):gsub("[^%%]*(%%?%a?)", "%1"))
end

local english = load("enUS")

-- Official names that a language spells like English (the French rogue skill is "Poisons").
-- Column headings and the Craft button (the user asked for "Craft" in Portuguese) can also match.
local SAME_AS_ENGLISH = {
	frFR = { PROF_POISONS = true, COL_TOTAL = true, TIER_3 = true, TIER_4 = true },
	ptBR = { COL_REP = true, COL_TOTAL = true, COL_ITEM = true, COL_FAVOR = true, CRAFT = true },
	esES = { COL_REP = true, COL_TOTAL = true, COL_FAVOR = true },
	itIT = { COL_REP = true, COL_PER_REP = true },
}

for locale in pairs(LOCALES) do
	T.test("locales: " .. locale .. " is complete", function()
		local L = load(locale)
		for key, text in pairs(english) do
			T.eq(type(L[key]), "string", locale .. "." .. key)
			local same = SAME_AS_ENGLISH[LOCALES[locale]]
			if key ~= "TOTAL" and key ~= "FORMULA" and key ~= "BUY_STEP" and key ~= "BAR_TITLE" -- same in every language
				and not (same and same[key]) then
				T.eq(L[key] ~= text, true, locale .. "." .. key .. " still in English")
			end
			T.eq(placeholders(L[key]), placeholders(text), locale .. "." .. key .. " placeholders")
		end
		for key in pairs(L) do T.eq(english[key] ~= nil, true, locale .. " unknown key " .. key) end
	end)
end

T.test("locales: other languages keep English", function()
	T.eq(load("enGB").TOTAL, "Total")
	T.eq(load("enGB").CLEAR, "Clear")
end)
