local ADDON, ns = ...

-- 繁體中文
ns.AddLocale({ "zhTW" }, {
	MISSING = "缺少", ESTIMATE = "估價", INCOMPLETE = "不完整", HAVE_ENOUGH = "已擁有",
	NO_PRICE = "無價格", FORMULA = "配方", TOTAL = "總計", AGO = "%d分鐘前", JUST_NOW = "剛剛",
	TAB_ENCHANTS = "附魔", TAB_LIST = "我的清單 (%d)", SEARCH_HINT = "依名稱或描述搜尋",
	SEARCH_LIST = "搜尋清單", CLEAR = "清空", ENCHANTS = "附魔", REAGENTS = "材料",
	OPEN_AH = "請打開拍賣場", SEARCH_THIS = "搜尋此附魔", ADD = "加入我的清單",
	IN_LIST = "已在我的清單中（點擊移除）", REMOVE = "移除", HAVE = "%d · 擁有 %d",
	OWNED_TIP = "目前角色：%d · 其他角色：%d", FORMULAS_FOOTER = "配方不計入總計 · 購買需 %s",
	REPLACED = "%s 已移出清單（%s）。", EMPTY_LIST = "用 + 按鈕加入附魔。", SEARCHING = "搜尋中 %d/%d…",
	NO_SOURCE = "沒有價格來源：請安裝 TradeSkillMaster。",
	PRICE_SHOW = "TSM 價格：%s  （用 /dbf price <運算式> 修改）", PRICE_INVALID = "無效的 TSM 價格：%s",
	SEARCH_ENGLISH_TIP = "同時依英文名稱搜尋附魔",
	MINIMAP_LEFT = "點擊：開啟或關閉", MINIMAP_RIGHT = "右鍵：我的清單", MINIMAP_DRAG = "拖曳：移動",
	MINIMAP_HIDDEN = "小地圖按鈕已隱藏（/dbf minimap 重新顯示）。", MINIMAP_SHOWN = "小地圖按鈕已顯示。",
	CAT_INVTYPE_WRIST = "手腕", CAT_INVTYPE_HAND = "手", CAT_INVTYPE_CLOAK = "背部", CAT_INVTYPE_CHEST = "胸部",
	CAT_INVTYPE_FEET = "腳", CAT_INVTYPE_WEAPON = "武器", CAT_INVTYPE_2HWEAPON = "雙手武器",
	CAT_INVTYPE_SHIELD = "盾牌", CAT_INVTYPE_HOLDABLE = "副手物品", CAT_INVTYPE_NECK = "頸部",
})
