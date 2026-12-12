local ADDON, ns = ...

ns.NAME = "Don't Be Fooled"

-- Interface text in English. Other game languages override it from Locales\*.lua; a text a language
-- lacks stays in English.
local L = {
	MISSING = "short", ESTIMATE = "estimate", INCOMPLETE = "incomplete", HAVE_ENOUGH = "have it",
	NO_PRICE = "no price", FORMULA = "Formula", TOTAL = "Total", AGO = "%d min ago", JUST_NOW = "just now",
	TAB_ENCHANTS = "Enchants", TAB_LIST = "My list (%d)", SEARCH_HINT = "Search name or description",
	CLEAR = "Clear",
	OPEN_AH = "Open the auction house", SEARCH_THIS = "Search this recipe", ADD = "Add to my list",
	IN_LIST = "In my list (click to remove)", REMOVE = "Remove", HAVE = "%d · have %d",
	OWNED_TIP = "This character: %d · Other characters: %d", RECIPES_FOOTER = "Recipes are not in the total · %s if you buy them",
	REPLACED = "%s left your list (%s).", EMPTY_LIST = "Add recipes with the + button.", SEARCHING = "Searching %d/%d…",
	NO_SOURCE = "Without TradeSkillMaster or Auctionator, prices come from your latest searches here.",
	SEEN_MIN = "seen %d min ago", SEEN_HOURS = "seen %d h ago", SEEN_DAYS = "seen %d days ago",
	BUY_STEP = "%s x%d  (%d/%d)", BUY_NEXT = "Next", BUY_FINISH = "Done", CLICK_TO_BUY = "Click: open in the auction house to buy", LINK_CHAT = "Link in chat",
	STOCK_NOTICE = "Don't Be Fooled counts the reagents your characters already own. To include an alt, log in on it once on this realm and open its bank and mailbox.",
	PRICE_SHOW = "TSM price: %s  (change with /dbf price <expression>)", PRICE_INVALID = "Invalid TSM price: %s",
	SEARCH_ENGLISH_TIP = "Also search enchants by their English name",
	MINIMAP_LEFT = "Click: open or close", MINIMAP_RIGHT = "Right click: my list", MINIMAP_DRAG = "Drag: move",
	MINIMAP_HIDDEN = "Minimap button hidden (/dbf minimap shows it again).", MINIMAP_SHOWN = "Minimap button shown.",
	CAT_INVTYPE_WRIST = "Bracers", CAT_INVTYPE_HAND = "Gloves", CAT_INVTYPE_CLOAK = "Cloak", CAT_INVTYPE_CHEST = "Chest",
	CAT_INVTYPE_FEET = "Boots", CAT_INVTYPE_WEAPON = "Weapon", CAT_INVTYPE_2HWEAPON = "Two-hand weapon",
	CAT_INVTYPE_SHIELD = "Shield", CAT_INVTYPE_HOLDABLE = "Off-hand", CAT_INVTYPE_NECK = "Neck",
	CAT_CRAFTED = "Crafted items",
	PROF_ENCHANTING = "Enchanting", PROF_ALCHEMY = "Alchemy", PROF_BLACKSMITHING = "Blacksmithing",
	PROF_LEATHERWORKING = "Leatherworking", PROF_TAILORING = "Tailoring", PROF_ENGINEERING = "Engineering",
	PROF_COOKING = "Cooking", PROF_FIRSTAID = "First Aid", PROF_POISONS = "Poisons", PROF_SMELTING = "Smelting",
	SETTINGS = "Settings",
	SET_SEARCH_ALL = "Search all professions", SET_PRICE_SOURCE = "Price source", SET_SOURCE_AUTO = "Automatic", SET_COUNT_ALTS = "Count other characters' stock", SET_MINIMAP = "Show minimap button", SET_RESET_WINDOW = "Restore window",
	VIEW_MAT = "Materials", VIEW_READY = "Ready-made", VIEW_BOTH = "Both", QTY = "Qty",
	READY_TOTAL = "Ready-made total", MAT_TOTAL = "Materials total", RECIPE = "Recipe",
	SEARCH_ALL = "Search all", SEARCH_BLOCK = "Search this profession's items", GRAND_TOTAL = "Grand total",
	USED_BEFORE = "%d used by a list block above",
	PROF_ORDERS = "Orders", ORDERS_HEADER = "ORDERS", ORDERS_WRITS = "Craftsman's Writs", ORDERS_CRATES = "Waylaid Crates",
	FACTION_ALLIANCE = "Azeroth Commerce Authority", FACTION_HORDE = "Durotar Supply & Logistics",
	ORDERS_SEARCH_HINT = "Search writ, crate or item",
	COL_WRIT = "WRIT ASKS FOR", COL_PROFESSION = "PROFESSION", COL_REP = "REP", COL_WRIT_PRICE = "WRIT", COL_ITEM = "ITEM",
	COL_TOTAL = "TOTAL", COL_PER_REP = "PER REP", COL_CRATE = "CRATE", COL_FAVOR = "FAVOR", COL_VALUE = "PRICE",
	COL_FILL = "FILL WITH (CHEAPEST)", COL_COST = "COST", COL_PER_FAVOR = "PER FAVOR", COL_QTY = "QTY",
	CRAFT = "Craft", CRAFT_TIP = "You or an alt can make it for less: adds the missing materials to my list",
	CRAFT_ADDED = "%s: added to my list as materials.", UNKNOWN_PLACE = "Unknown place",
	TIER_1 = "Apprentice", TIER_2 = "Journeyman", TIER_3 = "Expert", TIER_4 = "Artisan",
	WRITS_SUMMARY = "%d of %d writs on sale · %d hidden: the writ or its item is not at the auction house",
	WRITS_CLOSED = "%d left out: none of your characters can still take them (writs are one-time, and need a level)",
	WRIT_NOT_YOU = "Not for this character: already fulfilled or above its level",
	WRIT_ALTS = "Your characters who can still take it: %s",
	CRATES_SUMMARY = "%d of %d crates on sale", HAND_IN = "Hand in to %s · %s",
	SEARCH_ORDER = "Search at the auction house", CRAFTED_BY_ALT = "An alt knows the recipe",
	MENU_PROFESSIONS = "PROFESSIONS", MENU_EVENTS = "EVENTS", EVENT_DARKMOON = "Darkmoon Faire",
	COL_CRAFT = "MAKE", COL_TICKETS = "TICKETS", COL_PER_TICKET = "PER TICKET", DARKMOON_DROP = "Drop",
	DARKMOON_TIP = "Tier %d · %d tickets · hand in to %s",
	COL_TURNINS = "HAND-INS",
	DARKMOON_PLAN = "%d tickets missing for %d (you have %d), all rows together: %s (gives %d)",
	DARKMOON_PLAN_SHORT = "%d tickets missing for %d (you have %d): only %d with what is on sale, for %s",
	DARKMOON_PLAN_CAPPED = "%d tickets missing for %d (you have %d): this character can only reach %d, for %s",
	DARKMOON_GOAL_DONE = "Goal reached: you have %d of %d tickets",
	DARKMOON_GOAL = "Ticket goal:",
	DARKMOON_PLAN_TO_LIST = "Plan to my list",
	DARKMOON_PLAN_ADDED = "Darkmoon Faire plan added to my list.",
	DARKMOON_TIER = "Tier %d · %d tickets per hand-in · %s",
	DARKMOON_LEFT = "up to %d more hand-ins",
	DARKMOON_MAX_REP = "max reputation %d",
	DARKMOON_MARK_TURNIN = "Darkmoon Faire: tier %d hand-in (%d per hand-in, %d tickets)",
	DARKMOON_MARK_REAGENT = "Darkmoon Faire: material to make %s",
	DARKMOON_NO_LIMIT = "never closes",
	DARKMOON_CLOSED_REP = "closed for good by your reputation",
	DARKMOON_CLOSED_LEVEL = "needs level %d",
	DARKMOON_NONE = "nothing on sale",
	DARKMOON_HELP = "Each hand-in gives 100 Darkmoon Faire reputation (you have %d). Tiers 1 to 4 close for good when your reputation reaches their limit, so each takes only a few more hand-ins, and hand-ins of the tiers below count toward it. Hand in from the lowest tier up, tier 5 last: it never closes. The plan already follows these limits; below it, the 3 cheapest of each tier for one hand-in.",
	AH_NEUTRAL = "THE ADDON DOES NOT WORK AT THE NEUTRAL AUCTION HOUSE",
	AH_VERDICT = "Better to sell at the auction house, %d h listing",
	AH_VERDICT_ANY = "Better to sell at the auction house",
	VENDOR_VERDICT = "Better to sell to the vendor: %s",
	AH_DETAIL = "Expect ~%s, %s than the vendor (%s)",
	VENDOR_DETAIL = "Auction house: ~%s, %s",
	QUEST_ITEM_MARK = "Quest item: make sure no quest of yours still needs it",
	BAIT_MARK = "PRICE BAITING: THE LOWEST LISTING (%s) IS %d%% UNDER WHERE MOST UNITS ARE LISTED (%s). DON'T SELL NOW",
	BAIT_POST_WARN = "PRICE BAITING: %d%% UNDER WHERE MOST UNITS ARE LISTED",
	BAIT_POST_WAIT = "Wait %d…",
	MARGIN_MORE = "%d%% more",
	MARGIN_LESS = "%d%% less",
	BELOW_MIN = "below your %d%% minimum",
	SELLS = "%d h listings sell %d%% of the time",
	CHANCE_UNKNOWN = "sale chance unknown",
	LOSS_DETAIL = "Auction house loses money: %d h listings sell %d%% of the time",
	SET_VENDOR_CHECK = "Show in item tooltips where to sell",
	SET_MIN_PROFIT = "Minimum profit over the vendor",
	BAR_VENDOR = "Sell to the vendor",
	BAR_AUCTION = "Sell at the auction house",
	BAR_DISENCHANT = "Disenchant",
	BAR_TITLE = "%s (%d)",
	BAR_EMPTY_VENDOR = "No items to sell to the vendor",
	BAR_EMPTY_AUCTION = "No items to sell at the auction house",
	BAR_EMPTY_DISENCHANT = "No items to disenchant",
	BAR_IGNORED = "Ignored",
	BAR_HINT_IGNORE = "Shift + right click an item to ignore it",
	BAR_HINT_UNIGNORE = "Shift + right click an item to stop ignoring it",
	BAR_HINT_SELL = "Right click: sell · Shift + right click: ignore",
	BAR_HINT_POST = "Right click: put up for sale · Shift + right click: ignore",
	BAR_BACK = "Back",
	SET_DESTINATION_BARS = "Show what to sell or disenchant at the vendor, auction house and Enchanting",
}
ns.L = L

-- Called by each Locales\<language>.lua: applies its texts when the game runs in one of these locales.
function ns.AddLocale(locales, texts)
	local current = GetLocale and GetLocale()
	for _, locale in ipairs(locales) do
		if locale == current then
			for key, text in pairs(texts) do L[key] = text end
			return
		end
	end
end

-- Category order in the list.
ns.CATEGORY_ORDER = {
	"INVTYPE_CLOAK", "INVTYPE_CHEST", "INVTYPE_WRIST", "INVTYPE_HAND", "INVTYPE_FEET",
	"INVTYPE_WEAPON", "INVTYPE_2HWEAPON", "INVTYPE_SHIELD", "INVTYPE_HOLDABLE", "INVTYPE_NECK",
}

function ns.Print(msg)
	print("|cff66ccffDon't Be Fooled:|r " .. msg)
end

-- Callbacks other modules hang on login (after SavedVariables load).
ns.onLogin = {}

if CreateFrame then
	local f = CreateFrame("Frame")
	f:RegisterEvent("PLAYER_LOGIN")
	f:SetScript("OnEvent", function()
		if type(DontBeFooledDB) ~= "table" then DontBeFooledDB = {} end
		local db = DontBeFooledDB
		if type(db.priceString) ~= "string" or db.priceString == "" then db.priceString = "first(DBMinBuyout, DBMarket)" end
		if type(db.searchEnglish) ~= "boolean" then db.searchEnglish = true end
		if type(db.lastProfession) ~= "string" then db.lastProfession = "enchanting" end
		if db.window ~= nil and type(db.window) ~= "table" then db.window = nil end
		if type(db.settings) ~= "table" then db.settings = {} end
		if type(db.known) ~= "table" then db.known = {} end
		if type(db.settings.searchAll) ~= "boolean" then db.settings.searchAll = false end
		if type(db.settings.priceSource) ~= "string" then db.settings.priceSource = nil end
		if type(db.settings.countAlts) ~= "boolean" then db.settings.countAlts = true end
		if type(db.settings.vendorCheck) ~= "boolean" then db.settings.vendorCheck = true end
		if type(db.settings.minProfit) ~= "number" or db.settings.minProfit < 0 then db.settings.minProfit = 10 end
		if type(db.settings.destinationBars) ~= "boolean" then db.settings.destinationBars = true end
		if type(db.ignored) ~= "table" then db.ignored = {} end
		if type(db.barPos) ~= "table" then db.barPos = {} end
		ns.Sources.SetPreferred("price", db.settings.priceSource)
		ns.Sources.SetCountAlts(db.settings.countAlts)
		ns.List.Migrate(db)
		db.lists = ns.List.Sanitize(db.lists)
		ns.db = db
		for _, fn in ipairs(ns.onLogin) do fn() end
	end)
end
