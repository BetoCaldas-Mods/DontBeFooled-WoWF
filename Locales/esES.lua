local ADDON, ns = ...

-- Español (España y México)
ns.AddLocale({ "esES", "esMX" }, {
	MISSING = "faltan", ESTIMATE = "estimación", INCOMPLETE = "incompleto", HAVE_ENOUGH = "ya tienes",
	NO_PRICE = "sin precio", FORMULA = "Fórmula", TOTAL = "Total", AGO = "hace %d min", JUST_NOW = "ahora",
	TAB_ENCHANTS = "Encantamientos", TAB_LIST = "Mi lista (%d)", SEARCH_HINT = "Buscar por nombre o descripción",
	SEARCH_LIST = "Buscar lista", CLEAR = "Vaciar", ENCHANTS = "Encantamientos", REAGENTS = "Componentes",
	OPEN_AH = "Abre la casa de subastas", SEARCH_THIS = "Buscar este encantamiento", ADD = "Añadir a mi lista",
	IN_LIST = "En mi lista (clic para quitar)", REMOVE = "Quitar", HAVE = "%d · tienes %d",
	OWNED_TIP = "Este personaje: %d · Otros personajes: %d", FORMULAS_FOOTER = "Las fórmulas no entran en el total · %s si las compras",
	REPLACED = "%s salió de tu lista (%s).", EMPTY_LIST = "Añade encantamientos con el botón +.", SEARCHING = "Buscando %d/%d…",
	NO_SOURCE = "Sin TradeSkillMaster ni Auctionator, los precios vienen de tus últimas búsquedas aquí.",
	SEEN_MIN = "visto hace %d min", SEEN_HOURS = "visto hace %d h", SEEN_DAYS = "visto hace %d días",
	BUY_NEXT = "Siguiente", BUY_FINISH = "Terminar", CLICK_TO_BUY = "Clic: abrir en la casa de subastas para comprar",
	STOCK_NOTICE = "Don't Be Fooled descuenta los componentes que tus personajes ya tienen. Para incluir un alter, conéctate con él una vez en este reino y abre su banco y su buzón.",
	PRICE_SHOW = "Precio de TSM: %s  (cámbialo con /dbf price <expresión>)", PRICE_INVALID = "Precio de TSM no válido: %s",
	SEARCH_ENGLISH_TIP = "Buscar también los encantamientos por su nombre en inglés",
	MINIMAP_LEFT = "Clic: abrir o cerrar", MINIMAP_RIGHT = "Clic derecho: mi lista", MINIMAP_DRAG = "Arrastrar: mover",
	MINIMAP_HIDDEN = "Botón del minimapa oculto (/dbf minimap lo vuelve a mostrar).", MINIMAP_SHOWN = "Botón del minimapa visible.",
	CAT_INVTYPE_WRIST = "Muñeca", CAT_INVTYPE_HAND = "Manos", CAT_INVTYPE_CLOAK = "Espalda", CAT_INVTYPE_CHEST = "Pecho",
	CAT_INVTYPE_FEET = "Pies", CAT_INVTYPE_WEAPON = "Arma", CAT_INVTYPE_2HWEAPON = "Arma de dos manos",
	CAT_INVTYPE_SHIELD = "Escudo", CAT_INVTYPE_HOLDABLE = "Sostener con la mano izquierda", CAT_INVTYPE_NECK = "Cuello",
	CAT_CRAFTED = "Objetos fabricados",
	PROF_ENCHANTING = "Encantamiento", PROF_ALCHEMY = "Alquimia", PROF_BLACKSMITHING = "Herrería", PROF_LEATHERWORKING = "Peletería",
	PROF_TAILORING = "Sastrería", PROF_ENGINEERING = "Ingeniería", PROF_COOKING = "Cocina", PROF_FIRSTAID = "Primeros auxilios",
	PROF_POISONS = "Venenos", PROF_SMELTING = "Fundición",
	SETTINGS = "Configuración", COMING_SOON = "Próximamente",
})
