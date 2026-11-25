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
	NO_SOURCE = "TradeSkillMaster나 Auctionator가 없으면 여기서 한 최근 검색의 가격을 사용합니다.",
	SEEN_MIN = "%d분 전 확인", SEEN_HOURS = "%d시간 전 확인", SEEN_DAYS = "%d일 전 확인",
	BUY_NEXT = "다음", BUY_FINISH = "완료", CLICK_TO_BUY = "클릭: 경매장에서 구매 화면 열기",
	STOCK_NOTICE = "Don't Be Fooled는 캐릭터들이 이미 가진 재료를 빼고 계산합니다. 다른 캐릭터를 포함하려면 이 서버에서 그 캐릭터로 한 번 접속해 은행과 우편함을 열어 주세요.",
	PRICE_SHOW = "TSM 가격: %s  (/dbf price <표현식>으로 변경)", PRICE_INVALID = "잘못된 TSM 가격: %s",
	SEARCH_ENGLISH_TIP = "영어 이름으로도 마법부여 검색",
	MINIMAP_LEFT = "클릭: 열기 또는 닫기", MINIMAP_RIGHT = "오른쪽 클릭: 내 목록", MINIMAP_DRAG = "끌기: 이동",
	MINIMAP_HIDDEN = "미니맵 버튼 숨김 (/dbf minimap으로 다시 표시).", MINIMAP_SHOWN = "미니맵 버튼 표시.",
	CAT_INVTYPE_WRIST = "손목", CAT_INVTYPE_HAND = "손", CAT_INVTYPE_CLOAK = "등", CAT_INVTYPE_CHEST = "가슴",
	CAT_INVTYPE_FEET = "발", CAT_INVTYPE_WEAPON = "무기", CAT_INVTYPE_2HWEAPON = "양손 무기",
	CAT_INVTYPE_SHIELD = "방패", CAT_INVTYPE_HOLDABLE = "보조장비", CAT_INVTYPE_NECK = "목",
	CAT_CRAFTED = "제작 아이템",
	PROF_ENCHANTING = "마법부여", PROF_ALCHEMY = "연금술", PROF_BLACKSMITHING = "대장기술", PROF_LEATHERWORKING = "가죽세공",
	PROF_TAILORING = "재봉술", PROF_ENGINEERING = "기계공학", PROF_COOKING = "요리", PROF_FIRSTAID = "응급치료",
	PROF_POISONS = "독", PROF_SMELTING = "제련술",
	SETTINGS = "설정", COMING_SOON = "준비 중",
})
