local ADDON, ns = ...

-- The auction house's Sell tab, when the item in it is price baiting (Core/VendorCheck.lua): a red warning above the
-- Create Auction button, and the button covered for a few seconds by a layer that swallows clicks. The layer sits on
-- top of Blizzard's button; the button and its code are never touched (that could taint posting).
local PostGuard = {}
ns.PostGuard = PostGuard

local FRAMES = { "CommoditiesSellFrame", "ItemSellFrame" }
local RED = { 1, 0.15, 0.15 }
local guards = {}   -- [sell frame] = { cover, warn }
local state = {}

local function build(frame)
	local post = frame.PostButton
	local cover = CreateFrame("Button", nil, frame)
	cover:SetAllPoints(post)
	cover:SetFrameLevel(post:GetFrameLevel() + 5)
	cover:EnableMouse(true)
	cover:RegisterForClicks("AnyUp", "AnyDown")
	cover:SetScript("OnClick", function() end)
	local bg = cover:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.25, 0, 0, 0.92)
	cover.text = cover:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	cover.text:SetPoint("CENTER")
	cover.text:SetTextColor(RED[1], RED[2], RED[3])
	cover:Hide()
	local warn = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	warn:SetPoint("BOTTOM", post, "TOP", 0, 3)
	warn:SetWidth(post:GetWidth() + 120)
	warn:SetTextColor(RED[1], RED[2], RED[3])
	warn:Hide()
	return { cover = cover, warn = warn }
end

local function itemOf(frame)
	local ok, loc = pcall(frame.GetItem, frame)
	if not ok or not (loc and loc.IsValid and loc:IsValid()) then return nil end
	local ok2, id = pcall(C_Item.GetItemID, loc)
	return ok2 and type(id) == "number" and id or nil
end

local function hide(g) g.cover:Hide(); g.warn:Hide() end

local function update()
	if not AuctionHouseFrame then return end
	local shown
	for _, key in ipairs(FRAMES) do
		local frame = AuctionHouseFrame[key]
		if type(frame) == "table" and type(frame.PostButton) == "table" then
			guards[frame] = guards[frame] or build(frame)
			if frame:IsVisible() then shown = frame else hide(guards[frame]) end
		end
	end
	local id = shown and itemOf(shown)
	local sale = id and ns.Sources.SaleRef(id)
	local left = ns.VendorCheck.PostWait(state, id, sale and sale.baiting, GetTime())
	if not shown then return end
	local g = guards[shown]
	if not left then hide(g); return end
	g.warn:SetText(string.format(ns.L.BAIT_POST_WARN, math.floor(sale.drop * 100 + 0.5)))
	g.warn:Show()
	if left > 0 then
		g.cover.text:SetText(string.format(ns.L.BAIT_POST_WAIT, left))
		g.cover:Show()
	else
		g.cover:Hide()
	end
end

local driver = CreateFrame("Frame")
local elapsed = 0
driver:Hide()
driver:SetScript("OnUpdate", function(_, dt)
	elapsed = elapsed + dt
	if elapsed < 0.2 then return end
	elapsed = 0
	if ns.db and ns.db.settings and ns.db.settings.vendorCheck == false then return end
	pcall(update)
end)
driver:RegisterEvent("AUCTION_HOUSE_SHOW")
driver:RegisterEvent("AUCTION_HOUSE_CLOSED")
driver:SetScript("OnEvent", function(self, event)
	if event == "AUCTION_HOUSE_SHOW" then
		self:Show()
	else
		self:Hide()
		state = {}
		for _, g in pairs(guards) do hide(g) end
	end
end)
