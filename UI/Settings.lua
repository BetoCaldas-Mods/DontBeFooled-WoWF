local ADDON, ns = ...

-- The settings panel behind the gear button: attached to the right side of the window, every change
-- applies at once and is saved in the database.
local UI, L = ns.UI, ns.L
local panel

local PRICE_CHOICES = {
	{ value = nil, label = function() return L.SET_SOURCE_AUTO end },
	{ value = "TSM", label = function() return "TradeSkillMaster" end },
	{ value = "Auctionator", label = function() return "Auctionator" end },
	{ value = "DBF", label = function() return ns.NAME end },
}

local function choiceIndex()
	local current = ns.db.settings.priceSource
	for i, c in ipairs(PRICE_CHOICES) do
		if c.value == current then return i end
	end
	return 1
end

local function checkbox(y, text, tip)
	local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
	cb:SetSize(24, 24)
	cb:SetPoint("TOPLEFT", 12, y)
	cb.label = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
	cb.label:SetWidth(panel:GetWidth() - 56)
	cb.label:SetJustifyH("LEFT")
	cb.label:SetText(text)
	if tip then
		cb:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(tip)
			GameTooltip:Show()
		end)
		cb:SetScript("OnLeave", GameTooltip_Hide)
	end
	return cb
end

local function sync()
	if not panel or not ns.db then return end
	panel.english:SetChecked(ns.db.searchEnglish)
	panel.all:SetChecked(ns.db.settings.searchAll)
	panel.alts:SetChecked(ns.db.settings.countAlts)
	panel.minimap:SetChecked(not (ns.db.minimap and ns.db.minimap.hide))
	panel.source:SetText(PRICE_CHOICES[choiceIndex()].label())
	panel.vendor:SetChecked(ns.db.settings.vendorCheck)
	panel.bars:SetChecked(ns.db.settings.destinationBars)
	if not panel.minProfit:HasFocus() then panel.minProfit:SetText(tostring(ns.db.settings.minProfit)) end
	local on = ns.db.settings.vendorCheck
	if on then panel.minProfit:Enable() else panel.minProfit:Disable() end
	local shade = on and 1 or 0.5
	panel.minProfit:SetTextColor(shade, shade, shade)
end

local function create()
	panel = CreateFrame("Frame", "DontBeFooledSettings", DontBeFooledFrame, "BackdropTemplate")
	panel:SetSize(250, 366)
	panel:SetPoint("TOPLEFT", DontBeFooledFrame, "TOPRIGHT", -2, 0)
	panel:SetBackdrop({
		bgFile = "Interface/DialogFrame/UI-DialogBox-Background-Dark",
		edgeFile = "Interface/DialogFrame/UI-DialogBox-Border",
		tile = true, tileSize = 32, edgeSize = 24,
		insets = { left = 6, right = 6, top = 6, bottom = 6 },
	})
	panel:EnableMouse(true)

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOPLEFT", 16, -14)
	title:SetText(L.SETTINGS)

	panel.english = checkbox(-36, "Search in English", L.SEARCH_ENGLISH_TIP)
	panel.english:SetScript("OnClick", function(self)
		ns.db.searchEnglish = self:GetChecked() and true or false
		UI.Refresh()
	end)

	panel.all = checkbox(-64, L.SET_SEARCH_ALL)
	panel.all:SetScript("OnClick", function(self)
		ns.db.settings.searchAll = self:GetChecked() and true or false
		UI.Refresh()
	end)

	local sourceLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	sourceLabel:SetPoint("TOPLEFT", 16, -98)
	sourceLabel:SetText(L.SET_PRICE_SOURCE)
	panel.source = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	panel.source:SetSize(200, 22)
	panel.source:SetPoint("TOPLEFT", 16, -114)
	panel.source:SetScript("OnClick", function()
		local nextChoice = PRICE_CHOICES[choiceIndex() % #PRICE_CHOICES + 1]
		ns.db.settings.priceSource = nextChoice.value
		ns.Sources.SetPreferred("price", nextChoice.value)
		sync()
		UI.Refresh()
	end)

	panel.alts = checkbox(-146, L.SET_COUNT_ALTS)
	panel.alts:SetScript("OnClick", function(self)
		ns.db.settings.countAlts = self:GetChecked() and true or false
		ns.Sources.SetCountAlts(ns.db.settings.countAlts)
		UI.Refresh()
	end)

	panel.minimap = checkbox(-174, L.SET_MINIMAP)
	panel.minimap:SetScript("OnClick", function()
		UI.ToggleMinimapButton() -- flips db.minimap.hide
		sync()
	end)

	panel.vendor = checkbox(-202, L.SET_VENDOR_CHECK)
	panel.vendor:SetScript("OnClick", function(self)
		ns.db.settings.vendorCheck = self:GetChecked() and true or false
		sync()
	end)

	local minProfitLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	minProfitLabel:SetPoint("TOPLEFT", 16, -232)
	minProfitLabel:SetText(L.SET_MIN_PROFIT)
	-- Digits only (SetNumeric): saved on Enter or when the field loses focus; anything else puts the old value back.
	panel.minProfit = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
	panel.minProfit:SetSize(48, 22)
	panel.minProfit:SetPoint("TOPLEFT", 22, -248)
	panel.minProfit:SetAutoFocus(false)
	panel.minProfit:SetNumeric(true)
	panel.minProfit:SetMaxLetters(3)
	panel.minProfit:SetJustifyH("RIGHT")
	local function save(self)
		local value = ns.VendorCheck.ParseMinProfit(self:GetText())
		if value then ns.db.settings.minProfit = value end
		self:SetText(tostring(ns.db.settings.minProfit))
	end
	panel.minProfit:SetScript("OnEnterPressed", function(self) save(self); self:ClearFocus() end)
	panel.minProfit:SetScript("OnEscapePressed", function(self)
		self:SetText(tostring(ns.db.settings.minProfit))
		self:ClearFocus()
	end)
	panel.minProfit:SetScript("OnEditFocusLost", save)
	local percent = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	percent:SetPoint("LEFT", panel.minProfit, "RIGHT", 4, 0)
	percent:SetText("%")

	-- The label wraps to two or three lines: the checkbox sits lower and the reset button below its last line.
	panel.bars = checkbox(-288, L.SET_DESTINATION_BARS)
	panel.bars:SetScript("OnClick", function(self)
		ns.db.settings.destinationBars = self:GetChecked() and true or false
		if not ns.db.settings.destinationBars and ns.DestinationBar then ns.DestinationBar.Hide() end
		sync()
	end)

	local reset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	reset:SetSize(200, 22)
	reset:SetPoint("TOPLEFT", 16, -330)
	reset:SetText(L.SET_RESET_WINDOW)
	reset:SetScript("OnClick", function()
		ns.db.window = nil
		DontBeFooledFrame:SetSize(UI.WIDTH, 500)
		DontBeFooledFrame:ClearAllPoints()
		DontBeFooledFrame:SetPoint("CENTER")
		UI.Refresh()
	end)

	panel:SetScript("OnShow", sync)
	panel:Hide()
end

function UI.ToggleSettings()
	if not ns.db then return end
	UI.Show() -- makes sure the window exists
	if not panel then create() end
	panel:SetShown(not panel:IsShown())
end
