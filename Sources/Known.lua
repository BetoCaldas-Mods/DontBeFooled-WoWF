local ADDON, ns = ...

-- Records which recipes each character knows (db.known[realm][name] = { faction, spells, seen }), so a writ can
-- offer "Craft" when this character or an alt makes the item. Two ways in, whichever the client supports:
-- at login, IsPlayerSpell for every recipe the addon knows; and whenever a profession window is open, the
-- window's own list (C_TradeSkillUI.GetAllRecipeIDs + GetRecipeInfo(...).learned), which also forgets unlearned ones.
-- A character counts once it has logged in with the addon (and, for the second way, opened its professions).
local current, realm

local function store()
	local db = ns.db
	if not db or not realm then return nil end
	db.known[realm] = db.known[realm] or {}
	local chars = db.known[realm]
	local char = chars[current] or {}
	chars[current] = char
	char.spells = type(char.spells) == "table" and char.spells or {}
	char.faction = UnitFactionGroup("player")
	char.seen = time()
	return char
end

local function changed()
	if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end

local function scanSpells()
	local char = store()
	if not char or not IsPlayerSpell then return end
	for _, p in ipairs(ns.PROFESSIONS) do
		for spellID in pairs(ns.RecipeData[p.key] or {}) do
			local ok, known = pcall(IsPlayerSpell, spellID)
			if ok and known then char.spells[spellID] = true end
		end
	end
end

local function scanTradeSkill()
	local char = store()
	if not char or not C_TradeSkillUI or not C_TradeSkillUI.GetAllRecipeIDs then return end
	local ok, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
	if not ok or type(ids) ~= "table" then return end
	local any = false
	for _, id in ipairs(ids) do
		local okInfo, info = pcall(C_TradeSkillUI.GetRecipeInfo, id)
		if okInfo and type(info) == "table" then
			char.spells[id] = info.learned and true or nil
			any = true
		end
	end
	if any then changed() end
end

-- The Enchanting rank (skill line 333), for the disenchant bar: char.enchanting, nil without the profession.
-- The Forever client has GetProfessions/GetProfessionInfo (name, icon, rank, maxRank, ..., skillLine), as
-- Mastercraft and ForeverRecipes use them.
local ENCHANTING_LINE = 333
local function scanEnchanting()
	local char = store()
	if not char or not GetProfessions or not GetProfessionInfo then return end
	local ok, first, second = pcall(GetProfessions)
	if not ok then return end
	local rank
	for _, index in ipairs({ first or false, second or false }) do
		if index then
			local okInfo, _, _, skill, _, _, _, line = pcall(GetProfessionInfo, index)
			if okInfo and line == ENCHANTING_LINE and type(skill) == "number" then rank = skill end
		end
	end
	char.enchanting = rank
end

table.insert(ns.onLogin, function()
	if type(ns.db.known) ~= "table" then ns.db.known = {} end
	current, realm = UnitName("player"), GetRealmName()
	scanSpells()
	scanEnchanting()
end)

local f = CreateFrame("Frame")
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "LEARNED_SPELL_IN_TAB", "NEW_RECIPE_LEARNED",
	"SKILL_LINES_CHANGED" }) do
	pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, event)
	if not ns.db or not realm then return end
	if event == "SKILL_LINES_CHANGED" then
		scanEnchanting()
	elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" then
		scanTradeSkill()
		if event == "TRADE_SKILL_SHOW" then scanEnchanting() end
	else
		scanSpells()
		changed()
	end
end)

-- "player"|"alt"|nil, and the spell ID of the recipe that makes itemID.
function ns.Known.CrafterOf(itemID)
	if not ns.db or not realm then return nil end
	return ns.Known.Crafter(ns.db.known[realm], current, UnitFactionGroup("player"), ns.Recipes.ForOutput(itemID),
		ns.db.settings.countAlts ~= false)
end

-- "player"|"alt"|nil: who on the account can disenchant an item of this level (bound items: this character only).
function ns.Known.EnchanterOf(itemLevel, bound)
	if not ns.db or not realm then return nil end
	return ns.Disenchant.WhoCan(ns.db.known[realm], current, UnitFactionGroup("player"), itemLevel, bound,
		ns.db.settings.countAlts ~= false)
end
