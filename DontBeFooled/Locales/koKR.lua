local ADDON, ns = ...

-- 한국어
ns.AddLocale({ "koKR" }, {
	MISSING = "부족", ESTIMATE = "추정", INCOMPLETE = "불완전", HAVE_ENOUGH = "보유",
	NO_PRICE = "가격 없음", FORMULA = "제조법", TOTAL = "합계", AGO = "%d분 전", JUST_NOW = "방금",
	TAB_ENCHANTS = "마법부여", TAB_LIST = "내 목록 (%d)", SEARCH_HINT = "이름 또는 설명으로 검색",
	SEARCH_LIST = "목록 검색", CLEAR = "비우기", ENCHANTS = "마법부여", REAGENTS = "재료",
	OPEN_AH = "경매장을 여세요", SEARCH_THIS = "이 마법부여 검색", ADD = "내 목록에 추가",
	IN_LIST = "내 목록에 있음 (클릭하여 제거)", REMOVE = "제거", HAVE = "%d · 보유 %d",
	OWNED_TIP = "이 캐릭터: %d · 다른 캐릭터: %d", FORMULAS_FOOTER = "제조법은 합계에 포함되지 않음 · 구매 시 %s",
	REPLACED = "%s: 목록에서 제거됨 (%s).", EMPTY_LIST = "+ 버튼으로 마법부여를 추가하세요.", SEARCHING = "검색 중 %d/%d…",
	NO_SOURCE = "가격 정보 없음: TradeSkillMaster를 설치하세요.",
	PRICE_SHOW = "TSM 가격: %s  (/dbf price <표현식>으로 변경)", PRICE_INVALID = "잘못된 TSM 가격: %s",
	SEARCH_ENGLISH_TIP = "영어 이름으로도 마법부여 검색",
	MINIMAP_LEFT = "클릭: 열기 또는 닫기", MINIMAP_RIGHT = "오른쪽 클릭: 내 목록", MINIMAP_DRAG = "끌기: 이동",
	MINIMAP_HIDDEN = "미니맵 버튼 숨김 (/dbf minimap으로 다시 표시).", MINIMAP_SHOWN = "미니맵 버튼 표시.",
	CAT_INVTYPE_WRIST = "손목", CAT_INVTYPE_HAND = "손", CAT_INVTYPE_CLOAK = "등", CAT_INVTYPE_CHEST = "가슴",
	CAT_INVTYPE_FEET = "발", CAT_INVTYPE_WEAPON = "무기", CAT_INVTYPE_2HWEAPON = "양손 무기",
	CAT_INVTYPE_SHIELD = "방패", CAT_INVTYPE_HOLDABLE = "보조장비", CAT_INVTYPE_NECK = "목",
})
