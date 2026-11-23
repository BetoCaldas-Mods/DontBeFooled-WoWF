local ADDON, ns = ...

-- Don't Be Fooled's own record of what every character of the realm owns, for players without
-- TradeSkillMaster. Bags are read whenever they change; the bank only while it is open; the mailbox only
-- while it is open. A character counts once it has logged in (and opened bank and mailbox) with the addon.
local current, realm
local bankOpen = false

local function store()
	local db = ns.db
	if not db or not realm then return nil end
	db.stock[realm] = db.stock[realm] or {}
	local chars = db.stock[realm]
	chars[current] = chars[current] or {}
	chars[current].seen = time()
	chars[current].faction = UnitFactionGroup("player")
	return chars[current]
end

-- itemID, count in a bag slot (modern C_Container, or the older global).
local function slot(bag, i)
	if C_Container and C_Container.GetContainerItemInfo then
		local info = C_Container.GetContainerItemInfo(bag, i)
		if info then return info.itemID, info.stackCount end
		return nil
	end
	local _, count, _, _, _, _, _, _, _, itemID = GetContainerItemInfo(bag, i)
	return itemID, count
end

local function numSlots(bag)
	if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
	return GetContainerNumSlots(bag) or 0
end

local function readBags(bags)
	local list = {}
	for _, bag in ipairs(bags) do
		for i = 1, numSlots(bag) do
			local itemID, count = slot(bag, i)
			list[#list + 1] = { itemID, count }
		end
	end
	return ns.Stock.Tally(list)
end

local function scanBags()
	local char = store()
	if not char then return end
	local bags = {}
	for bag = 0, NUM_BAG_SLOTS or 4 do bags[#bags + 1] = bag end
	char.bags = readBags(bags)
end

local function scanBank()
	local char = store()
	if not char or not bankOpen then return end
	local first = (NUM_BAG_SLOTS or 4) + 1
	local bags = { BANK_CONTAINER or -1 }
	for bag = first, first + (NUM_BANKBAGSLOTS or 6) - 1 do bags[#bags + 1] = bag end
	char.bank = readBags(bags)
end

local function scanMail()
	local char = store()
	if not char or not GetInboxNumItems then return end
	local list = {}
	for m = 1, GetInboxNumItems() or 0 do
		for a = 1, ATTACHMENTS_MAX_RECEIVE or 16 do
			local _, itemID, _, count = GetInboxItem(m, a)
			list[#list + 1] = { itemID, count }
		end
	end
	char.mail = ns.Stock.Tally(list)
end

local function changed()
	if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end

table.insert(ns.onLogin, function()
	if type(ns.db.stock) ~= "table" then ns.db.stock = {} end
	current, realm = UnitName("player"), GetRealmName()
	scanBags()
end)

local f = CreateFrame("Frame")
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED",
	"MAIL_INBOX_UPDATE" }) do
	pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, event)
	if not ns.db then return end
	if event == "BANKFRAME_OPENED" then
		bankOpen = true
		scanBank()
	elseif event == "BANKFRAME_CLOSED" then
		bankOpen = false
	elseif event == "PLAYERBANKSLOTS_CHANGED" then
		scanBank()
	elseif event == "BAG_UPDATE_DELAYED" then
		scanBags()
		scanBank()
	elseif event == "MAIL_INBOX_UPDATE" then
		scanMail()
	end
	changed()
end)

ns.Sources.Register("inventory", {
	name = "DBF",
	priority = 50,
	IsAvailable = function() return ns.db ~= nil and realm ~= nil end,
	GetOwned = function(itemID)
		-- only characters of this faction: the other faction cannot mail reagents over
		local faction, same = UnitFactionGroup("player"), {}
		for name, char in pairs(ns.db.stock[realm] or {}) do
			if type(char) == "table" and (char.faction == nil or char.faction == faction) then same[name] = char end
		end
		return ns.Stock.Count(same, current, itemID)
	end,
})
