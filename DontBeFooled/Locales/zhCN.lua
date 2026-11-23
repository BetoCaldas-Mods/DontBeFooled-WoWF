local ADDON, ns = ...

-- 简体中文
ns.AddLocale({ "zhCN" }, {
	MISSING = "缺少", ESTIMATE = "估价", INCOMPLETE = "不完整", HAVE_ENOUGH = "已拥有",
	NO_PRICE = "无价格", FORMULA = "配方", TOTAL = "合计", AGO = "%d分钟前", JUST_NOW = "刚刚",
	TAB_ENCHANTS = "附魔", TAB_LIST = "我的列表 (%d)", SEARCH_HINT = "按名称或描述搜索",
	SEARCH_LIST = "搜索列表", CLEAR = "清空", ENCHANTS = "附魔", REAGENTS = "材料",
	OPEN_AH = "请打开拍卖行", SEARCH_THIS = "搜索此附魔", ADD = "加入我的列表",
	IN_LIST = "已在我的列表中（点击移除）", REMOVE = "移除", HAVE = "%d · 拥有 %d",
	OWNED_TIP = "当前角色：%d · 其他角色：%d", FORMULAS_FOOTER = "配方不计入合计 · 购买需 %s",
	REPLACED = "%s 已移出列表（%s）。", EMPTY_LIST = "用 + 按钮添加附魔。", SEARCHING = "搜索中 %d/%d…",
	NO_SOURCE = "没有价格来源：请安装 TradeSkillMaster。",
	PRICE_SHOW = "TSM 价格：%s  （用 /dbf price <表达式> 修改）", PRICE_INVALID = "无效的 TSM 价格：%s",
	SEARCH_ENGLISH_TIP = "同时按英文名称搜索附魔",
	MINIMAP_LEFT = "点击：打开或关闭", MINIMAP_RIGHT = "右键：我的列表", MINIMAP_DRAG = "拖动：移动",
	MINIMAP_HIDDEN = "小地图按钮已隐藏（/dbf minimap 重新显示）。", MINIMAP_SHOWN = "小地图按钮已显示。",
	CAT_INVTYPE_WRIST = "手腕", CAT_INVTYPE_HAND = "手", CAT_INVTYPE_CLOAK = "背部", CAT_INVTYPE_CHEST = "胸部",
	CAT_INVTYPE_FEET = "脚", CAT_INVTYPE_WEAPON = "武器", CAT_INVTYPE_2HWEAPON = "双手武器",
	CAT_INVTYPE_SHIELD = "盾牌", CAT_INVTYPE_HOLDABLE = "副手物品", CAT_INVTYPE_NECK = "颈部",
})
