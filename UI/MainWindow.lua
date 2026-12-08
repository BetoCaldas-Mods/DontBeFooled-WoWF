local ADDON, ns = ...

-- The window: a profession page (chosen from a menu) and "My list", plus the button on the auction house.
local UI, L = ns.UI, ns.L
local frame, tabs, current, menu, profButton
local MIN_W, MIN_H, DEFAULT_H = UI.WIDTH, 300, 500

-- The orders and event pages chosen from the same menu as the professions (ns.UI.OrdersTab).
local ORDER_LABELS = { writs = "ORDERS_WRITS", crates = "ORDERS_CRATES", darkmoon = "EVENT_DARKMOON" }

local function profLabel(key)
	if ORDER_LABELS[key] then return L[ORDER_LABELS[key]] end
	return L["PROF_" .. key:upper()] or key
end

local function isProfession(key)
	for _, p in ipairs(ns.PROFESSIONS or {}) do
		if p.key == key then return true end
	end
	return false
end

-- The page the menu button shows (db.lastProfession: a profession or an orders page; "enchanting" when unknown).
local function currentProfession()
	local key = ns.db and ns.db.lastProfession
	return (isProfession(key) or ORDER_LABELS[key]) and key or "enchanting"
end

-- "orders" for the orders pages, "profession" for the others.
local function menuTab()
	return ORDER_LABELS[currentProfession()] and "orders" or "profession"
end

local function manualWidth()
	return type(ns.db.window) == "table" and ns.db.window.manual == true
end

-- Width the window had on the profession pages (saved), to go back to after an orders page widened it.
local function savedWidth()
	local w = type(ns.db.window) == "table" and tonumber(ns.db.window.w) or UI.WIDTH
	return math.max(w, MIN_W)
end

local function setTab(name)
	local leavingOrders = current == "orders" and name ~= "orders"
	current = name
	for key, t in pairs(tabs) do t.page:SetShown(key == name) end
	tabs.list.button:SetEnabled(name ~= "list")
	if name ~= "list" then profButton:LockHighlight() else profButton:UnlockHighlight() end
	if name == "list" and menu then menu:Hide() end
	if leavingOrders and not manualWidth() then frame:SetWidth(savedWidth()) end
	UI.Refresh()
end

-- The orders pages fit the window to their table (every text whole) until the window is resized by hand.
function UI.FitWidth(natural)
	if not frame or current ~= "orders" or manualWidth() then return end
	local screenW = UIParent:GetWidth() or natural
	local w = math.max(MIN_W, math.min(math.ceil(natural) + 20, screenW))
	if math.abs(frame:GetWidth() - w) >= 1 then frame:SetWidth(w) end
end

-- The buying bar (ns.Buy): between the tab buttons and the pages, shown only while buying.
-- PAGE_BOTTOM leaves room for the resize grip in the bottom-right corner.
local PAGE_TOP, PAGE_BOTTOM, BAR_HEIGHT = -58, 24, 26
local buyBar

local function placePages()
	local top = PAGE_TOP - ((buyBar and buyBar:IsShown()) and BAR_HEIGHT + 2 or 0)
	for _, t in pairs(tabs) do
		t.page:ClearAllPoints()
		t.page:SetPoint("TOPLEFT", 10, top)
		t.page:SetPoint("BOTTOMRIGHT", -10, PAGE_BOTTOM)
	end
end

local function createBuyBar()
	buyBar = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	buyBar:SetPoint("TOPLEFT", 10, PAGE_TOP + 2)
	buyBar:SetPoint("TOPRIGHT", -10, PAGE_TOP + 2)
	buyBar:SetHeight(BAR_HEIGHT)
	buyBar:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10,
		insets = { left = 2, right = 2, top = 2, bottom = 2 },
	})
	buyBar:SetBackdropColor(0.15, 0.12, 0.02, 0.9)
	buyBar:SetBackdropBorderColor(0.8, 0.65, 0.2)
	local close = CreateFrame("Button", nil, buyBar, "UIPanelCloseButton")
	close:SetSize(22, 22)
	close:SetPoint("RIGHT", 0, 0)
	close:SetScript("OnClick", function() ns.Buy.Stop() end)
	buyBar.next = CreateFrame("Button", nil, buyBar, "UIPanelButtonTemplate")
	buyBar.next:SetSize(84, 20)
	buyBar.next:SetPoint("RIGHT", close, "LEFT", 0, 0)
	buyBar.next:SetScript("OnClick", function() ns.Buy.Next() end)
	buyBar.text = buyBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	buyBar.text:SetPoint("LEFT", 8, 0)
	buyBar.text:SetPoint("RIGHT", buyBar.next, "LEFT", -6, 0)
	buyBar.text:SetJustifyH("LEFT")
	buyBar.text:SetWordWrap(false)
	buyBar:Hide()
end

-- text = nil hides the bar.
function UI.SetBuyBar(text, nextLabel)
	if text then UI.Show() end -- creates the window the first time
	if not buyBar then return end
	if text then
		buyBar.text:SetText(text)
		buyBar.next:SetText(nextLabel)
		buyBar:Show()
	else
		buyBar:Hide()
	end
	placePages()
end

-- Window size and position, kept in db.window = { w, h, point, x, y } (x, y from UIParent's same point).
local function clamp(v, lo, hi)
	if hi and hi < lo then hi = lo end
	v = math.max(v, lo)
	if hi then v = math.min(v, hi) end
	return v
end

local function screenSize()
	local w, h = UIParent:GetWidth(), UIParent:GetHeight()
	if not w or w <= 0 then w = nil end
	if not h or h <= 0 then h = nil end
	return w, h
end

local function saveWindow()
	if not frame or not ns.db then return end
	local left, top, parentTop = frame:GetLeft(), frame:GetTop(), UIParent:GetTop()
	if not left or not top or not parentTop then return end
	local w = type(ns.db.window) == "table" and ns.db.window or {}
	-- an orders page widened the window by itself: that width is not the one to keep
	if current ~= "orders" or w.manual then w.w = math.floor(frame:GetWidth() + 0.5) end
	w.h = math.floor(frame:GetHeight() + 0.5)
	w.point, w.x, w.y = "TOPLEFT", math.floor(left + 0.5), math.floor(top - parentTop + 0.5)
	ns.db.window = w
end

local function restoreWindow()
	local saved = ns.db.window
	local maxW, maxH = screenSize()
	local w, h = UI.WIDTH, DEFAULT_H
	if type(saved) == "table" and tonumber(saved.w) and tonumber(saved.h) then
		w, h = tonumber(saved.w), tonumber(saved.h)
	end
	frame:SetSize(clamp(w, MIN_W, maxW), clamp(h, MIN_H, maxH))
	frame:ClearAllPoints()
	if type(saved) == "table" and type(saved.point) == "string" and tonumber(saved.x) and tonumber(saved.y) then
		local ok = pcall(frame.SetPoint, frame, saved.point, UIParent, saved.point, tonumber(saved.x), tonumber(saved.y))
		if not ok then frame:ClearAllPoints(); frame:SetPoint("CENTER") end
	else
		frame:SetPoint("CENTER")
	end
end

-- Minimum size: SetResizeBounds on newer clients, SetMinResize on older ones.
local function setResizeBounds()
	local maxW, maxH = screenSize()
	if frame.SetResizeBounds then
		if not pcall(frame.SetResizeBounds, frame, MIN_W, MIN_H, maxW, maxH) then
			pcall(frame.SetResizeBounds, frame, MIN_W, MIN_H)
		end
	elseif frame.SetMinResize then
		pcall(frame.SetMinResize, frame, MIN_W, MIN_H)
	end
end

local function stopSizing()
	frame:StopMovingOrSizing()
	-- in case the client ignored the bounds
	local w, h = frame:GetWidth(), frame:GetHeight()
	if w < MIN_W or h < MIN_H then frame:SetSize(math.max(w, MIN_W), math.max(h, MIN_H)) end
	-- resized by hand: from now on the width stays, and the orders tables shorten long texts instead
	if type(ns.db.window) ~= "table" then ns.db.window = {} end
	ns.db.window.manual = true
	saveWindow()
	UI.Refresh()
end

local function createGrip()
	local grip = CreateFrame("Button", nil, frame)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -6, 6)
	grip:SetFrameLevel(frame:GetFrameLevel() + 20)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then
			frame.sizing = true
			frame:StartSizing("BOTTOMRIGHT")
		end
	end)
	grip:SetScript("OnMouseUp", function()
		if not frame.sizing then return end
		frame.sizing = nil
		stopSizing()
	end)
end

-- The menu: PROFESSIONS (one button per ns.PROFESSIONS entry, in that order), ORDERS (with the faction's name
-- under it) and EVENTS. Headings never wrap: the menu grows to fit them, so each one keeps its own row.
local MENU_ROW = 18
local HEADING_GAP = 3 -- between a heading and its first entry
local function createMenu()
	menu = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	menu:SetFrameStrata("DIALOG")
	menu:SetPoint("TOPLEFT", profButton, "BOTTOMLEFT", 0, -2)
	menu:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	menu:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
	menu:EnableMouse(true)
	menu.buttons = {}
	local textW, y = 0, -6
	local function entry(key)
		local b = CreateFrame("Button", nil, menu)
		b:SetHeight(MENU_ROW)
		b:SetPoint("TOPLEFT", 6, y)
		b:SetPoint("TOPRIGHT", -6, y)
		b.check = b:CreateTexture(nil, "ARTWORK")
		b.check:SetSize(14, 14)
		b.check:SetPoint("LEFT", 2, 0)
		b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
		b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.text:SetPoint("LEFT", b.check, "RIGHT", 2, 0)
		b.text:SetJustifyH("LEFT")
		b.text:SetText(profLabel(key))
		b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		b.key = key
		b:SetScript("OnClick", function()
			menu:Hide()
			UI.ShowProfession(key)
		end)
		textW = math.max(textW, b.text:GetStringWidth() or 0)
		menu.buttons[#menu.buttons + 1] = b
		y = y - MENU_ROW
	end
	-- a gray line between sections
	local function separator()
		local line = menu:CreateTexture(nil, "ARTWORK")
		line:SetColorTexture(0.5, 0.5, 0.5, 0.6)
		line:SetHeight(1)
		line:SetPoint("TOPLEFT", 12, y - 4)
		line:SetPoint("TOPRIGHT", -12, y - 4)
		y = y - 9
	end
	-- one line of heading text, aligned with the entries' text; last = the heading's last line
	local function heading(text, font, last)
		local fs = menu:CreateFontString(nil, "OVERLAY", font or "GameFontNormalSmall")
		fs:SetPoint("TOPLEFT", 24, y - 2)
		fs:SetJustifyH("LEFT")
		fs:SetWordWrap(false)
		fs:SetText(text)
		textW = math.max(textW, fs:GetStringWidth() or 0)
		y = y - math.ceil(fs:GetStringHeight() or 12) - 2 - (last == false and 0 or HEADING_GAP)
	end

	heading(L.MENU_PROFESSIONS)
	for _, p in ipairs(ns.PROFESSIONS) do entry(p.key) end

	separator()
	local factionID = UnitFactionGroup("player") == "Horde" and 2587 or 2586
	local ok, factionName = pcall(GetFactionInfoByID, factionID)
	if not ok or not factionName then
		factionName = factionID == 2587 and L.FACTION_HORDE or L.FACTION_ALLIANCE
	end
	heading(L.ORDERS_HEADER, nil, false)
	heading(factionName, "GameFontDisableSmall")
	entry("writs")
	entry("crates")

	separator()
	heading(L.MENU_EVENTS)
	entry("darkmoon")
	menu:SetSize(math.max(textW + 40, 130), -y + 6)
	menu:SetScript("OnShow", function(self)
		local key = currentProfession()
		for _, b in ipairs(self.buttons) do b.check:SetShown(b.key == key) end
	end)
	menu:Hide()
end

local function createGear(close)
	local gear = CreateFrame("Button", nil, frame)
	gear:SetSize(18, 18)
	gear:SetPoint("RIGHT", close, "LEFT", -2, 0)
	gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
	gear:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	gear:SetScript("OnClick", function()
		if UI.ToggleSettings then UI.ToggleSettings() end -- defined by the settings panel
	end)
	gear:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L.SETTINGS)
		GameTooltip:Show()
	end)
	gear:SetScript("OnLeave", GameTooltip_Hide)
end

local function create()
	frame = CreateFrame("Frame", "DontBeFooledFrame", UIParent, "BackdropTemplate")
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true, tileSize = 32, edgeSize = 24,
		insets = { left = 6, right = 6, top = 6, bottom = 6 },
	})
	frame:SetMovable(true)
	frame:SetResizable(true)
	if frame.SetDontSavePosition then pcall(frame.SetDontSavePosition, frame, true) end -- db.window does it
	setResizeBounds()
	restoreWindow()
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		saveWindow()
	end)
	frame:SetClampedToScreen(true)
	frame:Hide()
	tinsert(UISpecialFrames, "DontBeFooledFrame")

	local logo = frame:CreateTexture(nil, "ARTWORK")
	logo:SetSize(18, 18)
	logo:SetPoint("TOPLEFT", 12, -9)
	UI.SetLogo(logo)
	local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("LEFT", logo, "RIGHT", 5, 0)
	title:SetText(ns.NAME)
	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)
	createGear(close)
	-- Shown while the neutral (goblin) auction house is open: price sources hold the faction house's data.
	local neutral = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	neutral:SetPoint("LEFT", title, "RIGHT", 12, 0)
	neutral:SetPoint("RIGHT", close, "LEFT", -26, 0) -- clear of the gear button
	neutral:SetTextColor(1, 0.13, 0.13)
	neutral:SetWordWrap(false)
	neutral:SetText(L.AH_NEUTRAL)
	neutral:SetShown(UI.atNeutralAH == true)
	UI.neutralWarning = neutral

	-- [<Profession> v] opens the profession menu; "My list (N)" sits beside it.
	profButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	profButton:SetHeight(20)
	profButton:SetPoint("TOPLEFT", 12, -32)
	profButton.arrow = profButton:CreateTexture(nil, "OVERLAY")
	profButton.arrow:SetSize(12, 12)
	profButton.arrow:SetPoint("RIGHT", -6, 0)
	profButton.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
	profButton.arrow:SetRotation(-math.pi / 2) -- points down
	profButton:SetScript("OnClick", function()
		if current == "list" then setTab(menuTab()) end
		menu:SetShown(not menu:IsShown())
	end)

	local listButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	listButton:SetHeight(20)
	listButton:SetPoint("LEFT", profButton, "RIGHT", 4, 0)
	listButton:SetScript("OnClick", function() setTab("list") end)

	tabs = {}
	for key, button in pairs({ profession = profButton, orders = profButton, list = listButton }) do
		tabs[key] = { button = button, page = CreateFrame("Frame", nil, frame) }
	end
	placePages()

	-- The profession page: one page for every profession (UI.ProfessionTab).
	UI.ProfessionTab.Create(tabs.profession.page)

	-- The orders pages (Craftsman's Writs, Waylaid Crates): UI.OrdersTab.
	UI.OrdersTab.Create(tabs.orders.page)

	UI.ListTab.Create(tabs.list.page)
	createMenu()
	createGrip()
	frame:SetScript("OnShow", function() UI.Refresh() end)
	frame:SetScript("OnHide", function(self)
		menu:Hide()
		if self.sizing then self.sizing = nil; stopSizing() end
	end)
	current = "profession"
	createBuyBar()
end

local function updateTabLabels()
	profButton:SetText(profLabel(currentProfession()))
	local fs = profButton:GetFontString()
	if fs then
		fs:ClearAllPoints()
		fs:SetPoint("CENTER", -7, 0) -- leave room for the arrow
	end
	profButton:SetWidth(profButton:GetTextWidth() + 38)
	local listButton = tabs.list.button
	listButton:SetText(string.format(L.TAB_LIST, ns.List.Count(ns.db.lists)))
	listButton:SetWidth(listButton:GetTextWidth() + 24)
end

-- Once, when the addon counts stock itself (no TradeSkillMaster): explain that alts must be visited.
local function stockNotice()
	local s = ns.Sources.Get("inventory")
	if ns.db.stockNoticeShown or not s or s.name ~= "DBF" or not StaticPopup_Show then return end
	ns.db.stockNoticeShown = true
	StaticPopupDialogs.DONTBEFOOLED_STOCK = {
		text = ns.NAME .. "\n\n" .. L.STOCK_NOTICE, button1 = OKAY,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
	StaticPopup_Show("DONTBEFOOLED_STOCK")
end

function UI.Toggle()
	if not ns.db then return end
	if not frame then create(); setTab(menuTab()) end
	frame:SetShown(not frame:IsShown())
	if frame:IsShown() then stockNotice() end
end

function UI.Show()
	if not ns.db then return end
	if not frame then create(); setTab(menuTab()) end
	frame:Show()
	stockNotice()
end

-- name: "list" or "profession" (the page of the last chosen profession).
function UI.ShowTab(name)
	if not ns.db then return end
	UI.Show()
	setTab(name == "list" and "list" or menuTab())
end

-- Shows a profession's page and remembers the choice (db.lastProfession).
function UI.ShowProfession(key)
	if not ns.db or not (isProfession(key) or ORDER_LABELS[key]) then return end
	ns.db.lastProfession = key
	UI.Show()
	setTab(menuTab())
end

function UI.Refresh()
	if not frame or not frame:IsShown() then return end
	updateTabLabels()
	if current == "list" then
		UI.ListTab.Render()
	elseif current == "orders" then
		UI.OrdersTab.Show(currentProfession())
	else
		UI.ProfessionTab.Show(currentProfession())
	end
end

ns.Recipes.OnUpdate(UI.Refresh)

-- Opening or closing the auction house changes the search buttons.
-- The auctioneer of a faction's house is that faction's; the goblin (neutral) house's is neither.
local function setNeutralAH(on)
	UI.atNeutralAH = on
	if UI.neutralWarning then UI.neutralWarning:SetShown(on) end
end

function UI.OnAuctionEvent(event)
	if event == "AUCTION_HOUSE_SHOW" then
		local npcFaction = UnitExists("npc") and UnitFactionGroup("npc")
		setNeutralAH(UnitExists("npc") and npcFaction ~= "Alliance" and npcFaction ~= "Horde" or false)
		if not UI.ahButton and AuctionHouseFrame then
			local b = CreateFrame("Button", nil, AuctionHouseFrame, "UIPanelButtonTemplate")
			b:SetSize(120, 22)
			b:SetPoint("TOPRIGHT", AuctionHouseFrame, "TOPRIGHT", -30, -1)
			b:SetText(ns.NAME)
			b:SetScript("OnClick", UI.Toggle)
			UI.ahButton = b
		end
		UI.Refresh()
	elseif event == "AUCTION_HOUSE_CLOSED" then
		setNeutralAH(false)
		UI.Refresh()
	end
end
