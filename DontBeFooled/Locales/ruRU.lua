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
	NO_SOURCE = "Нет источника цен: установите TradeSkillMaster.",
	PRICE_SHOW = "Цена TSM: %s  (изменить: /dbf price <выражение>)", PRICE_INVALID = "Неверная цена TSM: %s",
	SEARCH_ENGLISH_TIP = "Искать чары также по английскому названию",
	MINIMAP_LEFT = "Щелчок: открыть или закрыть", MINIMAP_RIGHT = "Правый щелчок: мой список", MINIMAP_DRAG = "Перетаскивание: переместить",
	MINIMAP_HIDDEN = "Кнопка у мини-карты скрыта (/dbf minimap покажет её снова).", MINIMAP_SHOWN = "Кнопка у мини-карты показана.",
	CAT_INVTYPE_WRIST = "Запястья", CAT_INVTYPE_HAND = "Кисти рук", CAT_INVTYPE_CLOAK = "Спина", CAT_INVTYPE_CHEST = "Грудь",
	CAT_INVTYPE_FEET = "Ступни", CAT_INVTYPE_WEAPON = "Оружие", CAT_INVTYPE_2HWEAPON = "Двуручное оружие",
	CAT_INVTYPE_SHIELD = "Щит", CAT_INVTYPE_HOLDABLE = "Левая рука", CAT_INVTYPE_NECK = "Шея",
})
