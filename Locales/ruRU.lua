local ADDON, ns = ...

-- Русский
ns.AddLocale({ "ruRU" }, {
	MISSING = "не хватает", ESTIMATE = "оценка", INCOMPLETE = "неполно", HAVE_ENOUGH = "уже есть",
	NO_PRICE = "нет цены", FORMULA = "Формула", TOTAL = "Итого", AGO = "%d мин. назад", JUST_NOW = "только что",
	TAB_ENCHANTS = "Чары", TAB_LIST = "Мой список (%d)", SEARCH_HINT = "Поиск по названию или описанию",
	SEARCH_LIST = "Искать список", CLEAR = "Очистить", ENCHANTS = "Чары", REAGENTS = "Реагенты",
	OPEN_AH = "Откройте аукцион", SEARCH_THIS = "Искать эти чары", ADD = "Добавить в мой список",
	IN_LIST = "В моём списке (щёлкните, чтобы убрать)", REMOVE = "Убрать", HAVE = "%d · есть %d",
	OWNED_TIP = "Этот персонаж: %d · Другие персонажи: %d", FORMULAS_FOOTER = "Формулы не входят в итог · %s, если покупать",
	REPLACED = "%s убраны из списка (%s).", EMPTY_LIST = "Добавляйте чары кнопкой +.", SEARCHING = "Поиск %d/%d…",
	NO_SOURCE = "Без TradeSkillMaster и Auctionator цены берутся из ваших последних поисков здесь.",
	SEEN_MIN = "замечено %d мин. назад", SEEN_HOURS = "замечено %d ч назад", SEEN_DAYS = "замечено %d дн. назад",
	BUY_NEXT = "Далее", BUY_FINISH = "Готово", CLICK_TO_BUY = "Щелчок: открыть на аукционе для покупки",
	STOCK_NOTICE = "Don't Be Fooled учитывает реагенты, которые уже есть у ваших персонажей. Чтобы учесть другого персонажа, зайдите им один раз в этом игровом мире и откройте его банк и почтовый ящик.",
	PRICE_SHOW = "Цена TSM: %s  (изменить: /dbf price <выражение>)", PRICE_INVALID = "Неверная цена TSM: %s",
	SEARCH_ENGLISH_TIP = "Искать чары также по английскому названию",
	MINIMAP_LEFT = "Щелчок: открыть или закрыть", MINIMAP_RIGHT = "Правый щелчок: мой список", MINIMAP_DRAG = "Перетаскивание: переместить",
	MINIMAP_HIDDEN = "Кнопка у мини-карты скрыта (/dbf minimap покажет её снова).", MINIMAP_SHOWN = "Кнопка у мини-карты показана.",
	CAT_INVTYPE_WRIST = "Запястья", CAT_INVTYPE_HAND = "Кисти рук", CAT_INVTYPE_CLOAK = "Спина", CAT_INVTYPE_CHEST = "Грудь",
	CAT_INVTYPE_FEET = "Ступни", CAT_INVTYPE_WEAPON = "Оружие", CAT_INVTYPE_2HWEAPON = "Двуручное оружие",
	CAT_INVTYPE_SHIELD = "Щит", CAT_INVTYPE_HOLDABLE = "Левая рука", CAT_INVTYPE_NECK = "Шея",
	CAT_CRAFTED = "Изготовленные предметы",
	PROF_ENCHANTING = "Наложение чар", PROF_ALCHEMY = "Алхимия", PROF_BLACKSMITHING = "Кузнечное дело", PROF_LEATHERWORKING = "Кожевничество",
	PROF_TAILORING = "Портняжное дело", PROF_ENGINEERING = "Инженерное дело", PROF_COOKING = "Кулинария", PROF_FIRSTAID = "Первая помощь",
	PROF_POISONS = "Яды", PROF_SMELTING = "Выплавка металлов",
	SETTINGS = "Настройки", COMING_SOON = "Скоро",
})
