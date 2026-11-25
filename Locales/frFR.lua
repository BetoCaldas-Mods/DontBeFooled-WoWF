local ADDON, ns = ...

-- Français
ns.AddLocale({ "frFR" }, {
	MISSING = "manque", ESTIMATE = "estimation", INCOMPLETE = "incomplet", HAVE_ENOUGH = "déjà en stock",
	NO_PRICE = "sans prix", FORMULA = "Formule", TOTAL = "Total", AGO = "il y a %d min", JUST_NOW = "à l'instant",
	TAB_ENCHANTS = "Enchantements", TAB_LIST = "Ma liste (%d)", SEARCH_HINT = "Chercher par nom ou description",
	SEARCH_LIST = "Chercher la liste", CLEAR = "Vider", ENCHANTS = "Enchantements", REAGENTS = "Composants",
	OPEN_AH = "Ouvrez l'hôtel des ventes", SEARCH_THIS = "Chercher cet enchantement", ADD = "Ajouter à ma liste",
	IN_LIST = "Dans ma liste (cliquer pour retirer)", REMOVE = "Retirer", HAVE = "%d · en stock %d",
	OWNED_TIP = "Ce personnage : %d · Autres personnages : %d", FORMULAS_FOOTER = "Formules hors total · %s si vous les achetez",
	REPLACED = "%s a quitté votre liste (%s).", EMPTY_LIST = "Ajoutez des enchantements avec le bouton +.", SEARCHING = "Recherche %d/%d…",
	NO_SOURCE = "Sans TradeSkillMaster ni Auctionator, les prix viennent de vos dernières recherches ici.",
	SEEN_MIN = "vu il y a %d min", SEEN_HOURS = "vu il y a %d h", SEEN_DAYS = "vu il y a %d jours",
	BUY_NEXT = "Suivant", BUY_FINISH = "Terminer", CLICK_TO_BUY = "Clic : ouvrir à l'hôtel des ventes pour acheter",
	STOCK_NOTICE = "Don't Be Fooled déduit les composants que vos personnages possèdent déjà. Pour inclure un reroll, connectez-vous une fois avec lui sur ce royaume et ouvrez sa banque et sa boîte aux lettres.",
	PRICE_SHOW = "Prix TSM : %s  (modifier avec /dbf price <expression>)", PRICE_INVALID = "Prix TSM invalide : %s",
	SEARCH_ENGLISH_TIP = "Chercher aussi les enchantements par leur nom anglais",
	MINIMAP_LEFT = "Clic : ouvrir ou fermer", MINIMAP_RIGHT = "Clic droit : ma liste", MINIMAP_DRAG = "Glisser : déplacer",
	MINIMAP_HIDDEN = "Bouton de la minicarte masqué (/dbf minimap le réaffiche).", MINIMAP_SHOWN = "Bouton de la minicarte affiché.",
	CAT_INVTYPE_WRIST = "Poignets", CAT_INVTYPE_HAND = "Mains", CAT_INVTYPE_CLOAK = "Dos", CAT_INVTYPE_CHEST = "Torse",
	CAT_INVTYPE_FEET = "Pieds", CAT_INVTYPE_WEAPON = "Arme", CAT_INVTYPE_2HWEAPON = "Arme à deux mains",
	CAT_INVTYPE_SHIELD = "Bouclier", CAT_INVTYPE_HOLDABLE = "Tenu en main gauche", CAT_INVTYPE_NECK = "Cou",
	CAT_CRAFTED = "Objets fabriqués",
	PROF_ENCHANTING = "Enchantement", PROF_ALCHEMY = "Alchimie", PROF_BLACKSMITHING = "Forge", PROF_LEATHERWORKING = "Travail du cuir",
	PROF_TAILORING = "Couture", PROF_ENGINEERING = "Ingénierie", PROF_COOKING = "Cuisine", PROF_FIRSTAID = "Secourisme",
	PROF_POISONS = "Poisons", PROF_SMELTING = "Fondre",
	SETTINGS = "Paramètres", COMING_SOON = "Bientôt disponible",
})
