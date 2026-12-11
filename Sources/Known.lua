local ADDON, ns = ...

-- Records which recipes each character knows (db.known[realm][name] = { faction, spells, seen }), so a writ can
-- offer "Craft" when this character or an alt makes the item. Two ways in, whichever the client supports:
-- at login, IsPlayerSpell for every recipe the addon knows; and whenever a profession window is open, the
-- window's own list (C_TradeSkillUI.GetAllRecipeIDs + GetRecipeInfo(...).learned), which also forgets unlearned ones.
-- A character counts once it has logged in with the addon (and, for the second way, opened its professions).
-- It also records the character's level and the Craftsman's Writs it has fulfilled (one-time quests since the hotfixes
-- of 2026-12-08: char.writsDone = { [questID] = true }), so the Orders page can say which characters can still take
-- a writ (ns.Orders.WritTakers).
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

-- Whether a quest is done for good on this character; false when the game does not say.
local function questDone(questID)
	local fn = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted
	if not fn then return false end
	local ok, done = pcall(fn, questID)
	return ok and done == true
end
ns.Known.QuestDone = questDone

-- The writs' quest IDs: { [questID] = true }.
local writQuests
local function isWritQuest(questID)
	if not writQuests then
		writQuests = {}
		for _, data in pairs(ns.OrderData and ns.OrderData.writs or {}) do
			if data.q then writQuests[data.q] = true end
		end
	end
	return writQuests[questID] == true
end

local function scanWrits(level)
	local char = store()
	if not char then return end
	char.level = level or UnitLevel("player") or char.level
	local done = {}
	for _, data in pairs(ns.OrderData and ns.OrderData.writs or {}) do
		if data.q and questDone(data.q) then done[data.q] = true end
	end
	char.writsDone = done
end

table.insert(ns.onLogin, function()
	if type(ns.db.known) ~= "table" then ns.db.known = {} end
	current, realm = UnitName("player"), GetRealmName()
	scanSpells()
	scanEnchanting()
	scanWrits()
end)

local f = CreateFrame("Frame")
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "LEARNED_SPELL_IN_TAB", "NEW_RECIPE_LEARNED",
	"SKILL_LINES_CHANGED", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP" }) do
	pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, event, arg1)
	if not ns.db or not realm then return end
	if event == "QUEST_TURNED_IN" then
		-- the quest is flagged done only after this event: record the writ from its ID
		if isWritQuest(arg1) then
			local char = store()
			if char then
				char.writsDone = type(char.writsDone) == "table" and char.writsDone or {}
				char.writsDone[arg1] = true
				changed()
			end
		end
	elseif event == "PLAYER_LEVEL_UP" then
		scanWrits(tonumber(arg1))
		changed()
	elseif event == "SKILL_LINES_CHANGED" then
		scanEnchanting()
	elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" then
		scanTradeSkill()
		if event == "TRADE_SKILL_SHOW" then scanEnchanting() end
	else
		scanSpells()
		changed()
	end
end)

-- Who can still take a writ: { me = bool, alts = { names } } (ns.Orders.WritTakers).
function ns.Known.WritTakers(data)
	local chars = ns.db and realm and ns.db.known[realm]
	return ns.Orders.WritTakers(data, chars, current, UnitFactionGroup("player"), questDone, UnitLevel("player") or 0,
		ns.db and ns.db.settings.countAlts ~= false)
end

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
