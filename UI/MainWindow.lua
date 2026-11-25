local ADDON, ns = ...

-- The window (two tabs) and the button on the auction house.
local UI, L = ns.UI, ns.L
local frame, tabs, current

local function setTab(name)
	current = name
	for key, t in pairs(tabs) do
		local on = key == name
		t.page:SetShown(on)
		t.button:SetEnabled(not on)
	end
	UI.Refresh()
end

-- The buying bar (ns.Buy): between the tab buttons and the pages, shown only while buying.
local PAGE_TOP, BAR_HEIGHT = -58, 26
local buyBar

local function placePages()
	local top = PAGE_TOP - ((buyBar and buyBar:IsShown()) and BAR_HEIGHT + 2 or 0)
	for _, t in pairs(tabs) do
		t.page:ClearAllPoints()
		t.page:SetPoint("TOPLEFT", 10, top)
		t.page:SetPoint("BOTTOMRIGHT", -10, 12)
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

local function create()
	frame = CreateFrame("Frame", "DontBeFooledFrame", UIParent, "BackdropTemplate")
	frame:SetSize(UI.WIDTH, 500)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true, tileSize = 32, edgeSize = 24,
		insets = { left = 6, right = 6, top = 6, bottom = 6 },
	})
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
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

	-- Search in English too (only useful on a non-English client).
	if not (GetLocale and GetLocale():find("^en")) then
		local english = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
		english:SetSize(22, 22)
		english:SetPoint("RIGHT", close, "LEFT", -2, 0)
		english:SetChecked(ns.db.searchEnglish)
		local label = english:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		label:SetPoint("RIGHT", english, "LEFT", 0, 1)
		label:SetText("Search in English") -- same text in every language, on purpose
		english:SetHitRectInsets(-label:GetStringWidth() - 4, 0, 0, 0)
		english:SetScript("OnClick", function(self)
			ns.db.searchEnglish = self:GetChecked() and true or false
			UI.Refresh()
		end)
		english:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(L.SEARCH_ENGLISH_TIP, nil, nil, nil, nil, true)
			GameTooltip:Show()
		end)
		english:SetScript("OnLeave", GameTooltip_Hide)
	end

	tabs = {}
	local prev
	for _, key in ipairs({ "enchants", "list" }) do
		local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
		b:SetHeight(20)
		if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 12, -32) end
		b:SetScript("OnClick", function() setTab(key) end)
		local page = CreateFrame("Frame", nil, frame)
		page:SetPoint("TOPLEFT", 10, -58)
		page:SetPoint("BOTTOMRIGHT", -10, 12)
		tabs[key] = { button = b, page = page }
		prev = b
	end
	UI.EnchantsTab.Create(tabs.enchants.page)
	UI.ListTab.Create(tabs.list.page)
	frame:SetScript("OnShow", function() UI.Refresh() end)
	current = "enchants"
	createBuyBar()
end

local function updateTabLabels()
	tabs.enchants.button:SetText(L.TAB_ENCHANTS)
	tabs.list.button:SetText(string.format(L.TAB_LIST, ns.List.Count(ns.db.lists)))
	for _, t in pairs(tabs) do t.button:SetWidth(t.button:GetTextWidth() + 24) end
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
	if not frame then create(); setTab("enchants") end
	frame:SetShown(not frame:IsShown())
	if frame:IsShown() then stockNotice() end
end

function UI.Show()
	if not ns.db then return end
	if not frame then create(); setTab("enchants") end
	frame:Show()
	stockNotice()
end

function UI.ShowTab(name)
	UI.Show()
	setTab(name)
end

function UI.Refresh()
	if not frame or not frame:IsShown() then return end
	updateTabLabels()
	if current == "list" then UI.ListTab.Render() else UI.EnchantsTab.Render() end
end

ns.Recipes.OnUpdate(UI.Refresh)

-- Opening or closing the auction house changes the search buttons.
function UI.OnAuctionEvent(event)
	if event == "AUCTION_HOUSE_SHOW" then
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
		UI.Refresh()
	end
end
