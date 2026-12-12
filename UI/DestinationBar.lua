local ADDON, ns = ...

-- The destination bar: a window beside the vendor, the auction house or the Enchanting window that shows the bag
-- items whose best destination is that window (Core/Destination.lua), one icon per item (Core/Bars.lua). On the vendor
-- and auction bars a right click does what right clicking the bag item does. Vendor: the icons are the game's secure
-- buttons running /use on the bag slot (never in combat). Auction house: the bag's own right click doesn't use the item,
-- it calls AuctionHouseFrame:SetPostItem (Blizzard's ContainerFrame.lua), so the icon calls it too: the Sell tab opens
-- with the item and fills in the lowest price. Shift + right click adds the item to the ignore list or takes it out.
-- The bar closes when combat starts (PLAYER_REGEN_DISABLED comes just before the lockdown, so it still can) and comes
-- back when combat ends if its window is still open. Secure buttons can't change in combat: whatever is asked during
-- it waits for the end. A price-baited item (Core/VendorCheck.lua) gets a red warning triangle over its icon and its
-- right click does nothing, in the vendor and the auction house bars alike.
local DestinationBar = {}
ns.DestinationBar = DestinationBar

local SIZE, GAP, COLUMNS, MAX_ROWS, PAD = 37, 4, 8, 6, 12
local HEADER, FOOTER = 34, 26
local ENCHANTING_LINE = 333
local NAMES = { vendor = "BAR_VENDOR", auction = "BAR_AUCTION", disenchant = "BAR_DISENCHANT" }
local EMPTY = { vendor = "BAR_EMPTY_VENDOR", auction = "BAR_EMPTY_AUCTION", disenchant = "BAR_EMPTY_DISENCHANT" }
local BIND_QUEST = 4
local BAIT_ICON = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew" -- the game's warning triangle, tinted red

local frame, current, showIgnored, pending
-- Changes asked for in combat, applied at PLAYER_REGEN_ENABLED: a bar to show (dest), a hide, or a rebuild.
local afterCombat
local buttons = {}
local order = {}   -- where each item sat when the bar last showed it (Bars.Remember); reset when the bar opens
-- Bag items whose data was not loaded at the last scan: only their GET_ITEM_INFO_RECEIVED triggers a rescan (the event
-- fires for every item the client loads, hundreds a second while the auction house is browsed).
local waiting = {}

-- The window the bar sits beside, whichever this client has.
local function anchorFrame(dest)
	local names = {
		vendor = { "MerchantFrame" },
		auction = { "AuctionHouseFrame", "AuctionFrame" },
		disenchant = { "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" },
	}
	-- The first shown one; else the first that exists (at the SHOW event the window may not be shown yet).
	local existing
	for _, name in ipairs(names[dest] or {}) do
		local f = _G[name]
		if type(f) == "table" and f.IsShown then
			if f:IsShown() then return f end
			existing = existing or f
		end
	end
	return existing
end

-- True when the open profession window is Enchanting (skill line 333, or the same localized name).
local function enchantingOpen()
	local info
	if C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo then
		local ok, result = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
		if ok then info = result end
	end
	if type(info) == "table" and (info.professionID == ENCHANTING_LINE or info.skillLineID == ENCHANTING_LINE) then
		return true
	end
	local name = type(info) == "table" and info.professionName
	if (not name or name == "") and GetTradeSkillLine then
		local ok, result = pcall(GetTradeSkillLine)
		if ok then name = result end
	end
	if not name or name == "" then return false end
	if GetProfessions and GetProfessionInfo then
		local ok, first, second = pcall(GetProfessions)
		if ok then
			for _, index in ipairs({ first or false, second or false }) do
				if index then
					local okInfo, profName, _, _, _, _, _, line = pcall(GetProfessionInfo, index)
					if okInfo and line == ENCHANTING_LINE and profName == name then return true end
				end
			end
		end
	end
	return false
end

-- One entry per bag slot with an item that has a destination; nil-safe when item data is not loaded yet.
local function scan()
	local entries, cache = {}, {}
	wipe(waiting)
	if not C_Container or not C_Container.GetContainerNumSlots then return entries end
	local settings = ns.db.settings
	local hour, minute = GetGameTime()
	local time = hour and hour * 60 + (minute or 0)
	local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
	for bag = 0, lastBag do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			local itemID = info and info.itemID
			if itemID then
				local bound = info.isBound and true or false
				local key = itemID .. (bound and ":b" or ":u")
				local choice = cache[key]
				if choice == nil then
					local _, _, quality, itemLevel, _, _, _, _, _, _, vendor, classID, _, bindType = ns.Compat.GetItemInfo(itemID)
					if itemLevel then
						-- bound to its quest: never sold. Other quest-class items go to their best destination; their
						-- tooltip warns that a quest may still need them (VendorTooltip).
						local quest = bindType == BIND_QUEST
						local disenchant
						if ns.Disenchant.IsDisenchantable(classID, quality) and ns.Known.EnchanterOf(itemLevel, bound) then
							disenchant = ns.Sources.DisenchantValue(itemID)
						end
						local rate, perDay = ns.Sources.Sales(itemID)
						local sale = not bound and ns.Sources.SaleRef(itemID) or nil
						local dest, value = ns.Destination.Choose({
							vendor = vendor, price = sale and sale.price or nil,
							minProfit = settings.minProfit, saleRate = rate, soldPerDay = perDay, time = time,
							bound = bound, quest = quest, disenchant = disenchant,
						})
						choice = dest and { dest = dest, value = value, baiting = sale and sale.baiting or nil } or false
					else
						choice = false -- not loaded yet: its GET_ITEM_INFO_RECEIVED rescans
						waiting[itemID] = true
					end
					cache[key] = choice
				end
				if choice then
					entries[#entries + 1] = { itemID = itemID, count = info.stackCount or 1, bag = bag, slot = slot,
						dest = choice.dest, value = choice.value, baiting = choice.baiting }
				end
			end
		end
	end
	return entries
end

local function onEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetBagItem(self.bag, self.slot)
	GameTooltip:Show()
end

-- Opens the bag slot in the auction house Sell tab, as the bag's own right click does.
local function post(bag, slot)
	local ah = AuctionHouseFrame
	if not (ah and ah:IsShown() and ah.SetPostItem and ItemLocation) then return end
	local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
	if location:IsValid() then ah:SetPostItem(location) end
end

-- After the secure action (if any): Shift + right click toggles the ignore list; on the auction bar a plain right click
-- opens the item in the Sell tab. Clicks register on release only.
local function onClick(self, mouse)
	if mouse ~= "RightButton" or not self.itemID or InCombatLockdown() then return end
	if IsShiftKeyDown() then
		ns.Bars.ToggleIgnored(ns.db.ignored, self.itemID)
		DestinationBar.Refresh()
	elseif self.action == "post" then
		post(self.bag, self.slot)
	end
end

local function button(i)
	local b = buttons[i]
	if b then return b end
	b = CreateFrame("Button", nil, frame.content, "SecureActionButtonTemplate")
	b:SetSize(SIZE, SIZE)
	b:RegisterForClicks("AnyUp")
	b:SetAttribute("useOnKeyDown", false)
	-- An action the template has no handler for: Shift + right click never uses the item, only PostClick ignores it.
	b:SetAttribute("shift-type2", "ignore")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", -2, 2)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	-- price baiting: the icon darkened under a red warning triangle
	b.bait = CreateFrame("Frame", nil, b)
	b.bait:SetAllPoints()
	b.bait:SetFrameLevel(b:GetFrameLevel() + 2)
	local shade = b.bait:CreateTexture(nil, "ARTWORK")
	shade:SetAllPoints()
	shade:SetColorTexture(0.3, 0, 0, 0.55)
	local mark = b.bait:CreateTexture(nil, "OVERLAY")
	mark:SetTexture(BAIT_ICON)
	mark:SetPoint("CENTER")
	mark:SetSize(SIZE - 8, SIZE - 8)
	mark:SetVertexColor(1, 0.25, 0.25)
	b.bait:Hide()
	b:SetScript("OnEnter", onEnter)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:SetScript("PostClick", onClick)
	buttons[i] = b
	return b
end

local function savePosition()
	frame:StopMovingOrSizing()
	local point, _, _, x, y = frame:GetPoint()
	if current and point then ns.db.barPos[current] = { point, x, y } end
end

local function create()
	frame = CreateFrame("Frame", "DontBeFooledDestinationBar", UIParent, "BackdropTemplate")
	frame:SetFrameStrata("HIGH")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", savePosition)
	frame:SetBackdrop({
		bgFile = "Interface/DialogFrame/UI-DialogBox-Background-Dark",
		edgeFile = "Interface/DialogFrame/UI-DialogBox-Border",
		tile = true, tileSize = 32, edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})

	frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	frame.title:SetPoint("TOPLEFT", PAD, -PAD)

	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)
	close:SetScript("OnClick", function() DestinationBar.Hide() end)

	frame.ignored = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.ignored:SetSize(90, 20)
	frame.ignored:SetPoint("TOPRIGHT", -30, -8)
	frame.ignored:SetText(ns.L.BAR_IGNORED)
	frame.ignored:SetScript("OnClick", function()
		showIgnored = not showIgnored
		DestinationBar.Refresh()
	end)

	frame.scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
	frame.scroll:SetPoint("TOPLEFT", PAD, -HEADER)
	frame.content = CreateFrame("Frame", nil, frame.scroll)
	frame.scroll:SetScrollChild(frame.content)
	frame.scroll.scrollBarHideable = true -- the template hides its bar only with this set

	frame.empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	frame.empty:SetPoint("TOPLEFT", PAD, -HEADER - 4)

	frame.hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	frame.hint:SetPoint("BOTTOMLEFT", PAD, 10)
	frame.hint:SetPoint("BOTTOMRIGHT", -PAD, 10)
	frame.hint:SetJustifyH("LEFT")
	frame.hint:SetTextColor(0.7, 0.7, 0.7)
end

local function place()
	frame:ClearAllPoints()
	local saved = ns.db.barPos[current]
	if type(saved) == "table" and saved[1] then
		frame:SetPoint(saved[1], UIParent, saved[1], saved[2] or 0, saved[3] or 0)
		return
	end
	local anchor = anchorFrame(current)
	if anchor then
		frame:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 4, 0)
	else
		frame:SetPoint("CENTER")
	end
end

function DestinationBar.Refresh()
	if not frame or not frame:IsShown() or not current then return end
	if InCombatLockdown() then
		afterCombat = afterCombat or "refresh"
		return
	end
	local L = ns.L
	local list = ns.Bars.Build(scan(), current, ns.db.ignored, showIgnored, order)
	ns.Bars.Remember(order, list)
	frame.title:SetText(L.BAR_TITLE:format(L[NAMES[current]], #list))
	frame.ignored:SetText(showIgnored and L.BAR_BACK or L.BAR_IGNORED)
	frame.hint:SetText(L[ns.Bars.HintKey(current, showIgnored)])
	frame.empty:SetText(#list == 0 and L[EMPTY[current]] or "")

	for i, icon in ipairs(list) do
		local b = button(i)
		local row, col = math.floor((i - 1) / COLUMNS), (i - 1) % COLUMNS
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", col * (SIZE + GAP), -row * (SIZE + GAP))
		local _, _, _, _, _, _, _, _, _, texture = ns.Compat.GetItemInfo(icon.itemID)
		b.icon:SetTexture(texture or "Interface\\Icons\\INV_Misc_QuestionMark")
		b.icon:SetDesaturated(icon.ignored and true or false)
		b:SetAlpha(icon.ignored and 0.5 or 1)
		b.count:SetText(icon.count > 1 and icon.count or "")
		b.itemID, b.bag, b.slot = icon.itemID, icon.bag, icon.slot
		b.bait:SetShown(icon.baiting and true or false)
		local action = ns.Bars.ClickAction(current, icon.ignored, icon.baiting)
		b.action = action
		local use = action == "use"
		b:SetAttribute("type2", use and "macro" or nil)
		b:SetAttribute("macrotext", use and ns.Bars.UseMacro(icon.bag, icon.slot) or nil)
		b:Show()
	end
	for i = #list + 1, #buttons do
		buttons[i].bait:Hide()
		buttons[i].action = nil
		buttons[i]:SetAttribute("type2", nil)
		buttons[i]:SetAttribute("macrotext", nil)
		buttons[i]:Hide()
	end

	local rows = math.max(1, math.ceil(#list / COLUMNS))
	local gridW = COLUMNS * (SIZE + GAP) - GAP
	local visible = math.min(rows, MAX_ROWS) * (SIZE + GAP) - GAP
	frame.content:SetSize(gridW, rows * (SIZE + GAP) - GAP)
	frame.scroll:SetSize(gridW, visible)
	if frame.scroll.ScrollBar then frame.scroll.ScrollBar:SetShown(rows > MAX_ROWS) end
	-- Room on the right for the scroll bar only when it is needed.
	frame:SetSize(gridW + PAD * 2 + (rows > MAX_ROWS and 24 or 0), HEADER + visible + FOOTER + 8)
end

function DestinationBar.Show(dest)
	if not ns.db or not ns.db.settings.destinationBars then return end
	if InCombatLockdown() then
		afterCombat = dest
		return
	end
	if not frame then create() end
	current, showIgnored = dest, false
	order = {}
	place()
	frame:Show()
	DestinationBar.Refresh()
end

function DestinationBar.Hide()
	if InCombatLockdown() then
		afterCombat = "hide" -- wins over a pending show or rebuild
		return
	end
	if frame then frame:Hide() end
	current = nil
end

local function hideIf(dest)
	if current == dest then DestinationBar.Hide() end
	if afterCombat == dest then afterCombat = nil end -- its window closed before combat ended
end

-- Bag changes and item data arriving come in bursts: one rebuild after they settle.
local function later()
	if pending or not frame or not frame:IsShown() then return end
	pending = true
	C_Timer.After(0.2, function()
		pending = false
		DestinationBar.Refresh()
	end)
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
	"TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_LIST_UPDATE", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED",
	"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
	-- listings shown at the auction house (any page) can change a verdict or reveal price baiting
	"COMMODITY_SEARCH_RESULTS_UPDATED", "COMMODITY_SEARCH_RESULTS_RECEIVED", "ITEM_SEARCH_RESULTS_UPDATED" }) do
	pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, arg1)
	if not ns.db then return end
	if event == "MERCHANT_SHOW" then
		DestinationBar.Show("vendor")
	elseif event == "MERCHANT_CLOSED" then
		hideIf("vendor")
	elseif event == "AUCTION_HOUSE_SHOW" then
		DestinationBar.Show("auction")
	elseif event == "AUCTION_HOUSE_CLOSED" then
		hideIf("auction")
	elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" then
		-- The profession window can switch professions while open: follow it.
		if enchantingOpen() then
			if current ~= "disenchant" then DestinationBar.Show("disenchant") end
		else
			hideIf("disenchant")
		end
	elseif event == "TRADE_SKILL_CLOSE" then
		hideIf("disenchant")
	elseif event == "PLAYER_REGEN_DISABLED" then
		if frame and frame:IsShown() and current then
			local dest = current
			DestinationBar.Hide()
			afterCombat = dest -- back after combat if its window is still open
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		local todo = afterCombat
		afterCombat = nil
		if todo == "hide" then
			DestinationBar.Hide()
		elseif todo == "refresh" then
			DestinationBar.Refresh()
		elseif todo then
			local anchor = anchorFrame(todo)
			local open = anchor and anchor:IsShown()
			if todo == "disenchant" then open = open and enchantingOpen() end
			if open then DestinationBar.Show(todo) end
		end
	elseif event == "GET_ITEM_INFO_RECEIVED" then
		if arg1 and waiting[arg1] then later() end
	else
		later()
	end
end)
