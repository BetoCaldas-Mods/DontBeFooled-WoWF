local ADDON, ns = ...

-- Round button on the minimap edge. Left click opens/closes the window, right click opens "My list",
-- drag moves it around the minimap. /dbf minimap hides or shows it.
local UI, L = ns.UI, ns.L
local button

local function settings()
	return ns.db.minimap
end

local function place()
	local angle = math.rad(settings().angle)
	local r = Minimap:GetWidth() / 2 + 5
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function onDrag()
	local mx, my = Minimap:GetCenter()
	local px, py = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	settings().angle = math.deg(math.atan2(py / scale - my, px / scale - mx)) % 360
	place()
end

local function create()
	button = CreateFrame("Button", "DontBeFooledMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local background = button:CreateTexture(nil, "BACKGROUND")
	background:SetSize(20, 20)
	background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	background:SetPoint("TOPLEFT", 7, -5)

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(17, 17)
	UI.SetLogo(icon)
	icon:SetPoint("TOPLEFT", 7, -6)

	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetPoint("TOPLEFT")

	button:SetScript("OnClick", function(_, mouse)
		if mouse == "RightButton" then UI.ShowTab("list") else UI.Toggle() end
	end)
	button:SetScript("OnDragStart", function(self)
		self:LockHighlight()
		self:SetScript("OnUpdate", onDrag)
		GameTooltip:Hide()
	end)
	button:SetScript("OnDragStop", function(self)
		self:UnlockHighlight()
		self:SetScript("OnUpdate", nil)
	end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(ns.NAME, 1, 1, 1)
		GameTooltip:AddLine(L.MINIMAP_LEFT)
		GameTooltip:AddLine(L.MINIMAP_RIGHT)
		GameTooltip:AddLine(L.MINIMAP_DRAG)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	place()
end

local function update()
	if settings().hide then
		if button then button:Hide() end
	else
		if not button then create() end
		button:Show()
	end
end

function UI.ToggleMinimapButton()
	if not ns.db then return end
	settings().hide = not settings().hide
	update()
	ns.Print(settings().hide and L.MINIMAP_HIDDEN or L.MINIMAP_SHOWN)
end

table.insert(ns.onLogin, function()
	local db = ns.db
	if type(db.minimap) ~= "table" then db.minimap = {} end
	if type(db.minimap.angle) ~= "number" then db.minimap.angle = 225 end
	if Minimap then update() end
end)
