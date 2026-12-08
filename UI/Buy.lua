local ADDON, ns = ...

-- Opens reagents in the auction house's own Buy screen with the quantity to buy already filled in.
-- The Buy Now click stays the player's. A bar in the DBF window shows the item and a Next button.
--
-- How (the same calls other Forever addons use, CheapUpgrades and Blackthornes Tradeskills):
-- * open: Buy mode, the item's name in the search bar, without quotes (a quoted search on Forever is not exact
--   and often finds nothing, even for an item on sale); when the results arrive, the row with the item's own ID
--   is selected, as a click on it does, so the other items a plain search finds do no harm.
-- * quantity: when the buy screen is set to that item, the auction house's "quantity changed" message is sent,
--   as typing in the box does; written to the box alone, the listings beside it put it back to 1.
--   Only while the box still shows 1, so a number the player typed is never replaced.
local UI, L = ns.UI, ns.L
local Buy = {}
ns.Buy = Buy

local OPEN_TIMEOUT = 10
local SETTLE = 0.4

local queue    -- ns.BuyQueue
local want     -- { itemID, qty, pos }
local pending  -- { itemID, untilT }: waiting for the browse results
local hooked

local function field(t, key)
	if type(t) ~= "table" then return nil end
	local ok, v = pcall(function() return t[key] end)
	return ok and v or nil
end

local function call(t, method, ...)
	local fn = field(t, method)
	if type(fn) ~= "function" then return false end
	local ok, r = pcall(fn, t, ...)
	return ok, r
end

---------------------------------------------------------------------------
-- quantity box
---------------------------------------------------------------------------

local function display()
	local frame = field(AuctionHouseFrame, "CommoditiesBuyFrame")
	return field(frame, "BuyDisplay") or frame
end

local function shownQuantity()
	local d = display()
	local ok, q = call(d, "GetQuantitySelected")
	if ok and type(q) == "number" then return q end
	ok, q = call(field(d, "QuantityInput"), "GetQuantity")
	if ok and type(q) == "number" then return q end
	return nil
end

local function setQuantity(qty)
	local event = field(field(AuctionHouseFrameMixin, "Event"), "CommoditiesQuantitySelectionChanged")
	if event ~= nil and call(AuctionHouseFrame, "TriggerEvent", event, qty) and shownQuantity() == qty then return true end
	local d = display()
	if call(d, "SetQuantitySelected", qty) then return true end
	return (call(field(d, "QuantityInput"), "SetQuantity", qty))
end

local function fill(itemID)
	if not want or (itemID and itemID ~= want.itemID) then return end
	local shown = shownQuantity()
	if shown and shown > 1 then return end -- the player's own number, or ours already
	if want.qty > 1 then setQuantity(want.qty) end
end

local function fillSoon(itemID)
	fill(itemID)
	C_Timer.After(SETTLE, function() fill(itemID) end)
end

local function hook()
	local frame = field(AuctionHouseFrame, "CommoditiesBuyFrame")
	if hooked or type(frame) ~= "table" or type(field(frame, "SetItemIDAndPrice")) ~= "function" then return end
	hooked = true
	hooksecurefunc(frame, "SetItemIDAndPrice", function(_, itemID)
		if want and itemID == want.itemID then fillSoon(itemID) end
	end)
end

---------------------------------------------------------------------------
-- opening an item
---------------------------------------------------------------------------

local function openPending()
	local p = pending
	if not p then return end
	if not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or GetTime() > p.untilT then
		pending = nil
		return
	end
	local ok, results = pcall(C_AuctionHouse.GetBrowseResults)
	if not ok or type(results) ~= "table" then return end
	for _, r in ipairs(results) do
		if r.itemKey and r.itemKey.itemID == p.itemID then
			pending = nil
			pcall(AuctionHouseFrame.SelectBrowseResult, AuctionHouseFrame, r)
			return
		end
	end
end

local function open(itemID, tries)
	local name = ns.Recipes.ItemName(itemID)
	if not name then
		-- the item's name is still loading: try again shortly
		if (tries or 0) < 5 then C_Timer.After(0.3, function() open(itemID, (tries or 0) + 1) end) end
		return
	end
	hook()
	ns.AuctionSearch.Cancel() -- a price search running now would answer the same events
	pending = { itemID = itemID, untilT = GetTime() + OPEN_TIMEOUT }
	pcall(function()
		if AuctionHouseFrameDisplayMode and AuctionHouseFrameDisplayMode.Buy then
			AuctionHouseFrame:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy)
		end
		local search = AuctionHouseFrame.SearchBar
		search.SearchBox:SetText(name)
		search:StartSearch()
	end)
end

---------------------------------------------------------------------------
-- the bar in the DBF window (UI.SetBuyBar, between the tab buttons and the search field)
---------------------------------------------------------------------------

local function showBar()
	if not want then return UI.SetBuyBar(nil) end
	local name = ns.Recipes.ItemName(want.itemID) or "..."
	UI.SetBuyBar(string.format(L.BUY_STEP, name, want.qty, want.pos, #queue.items),
		want.pos < #queue.items and L.BUY_NEXT or L.BUY_FINISH)
end

---------------------------------------------------------------------------
-- public
---------------------------------------------------------------------------

-- items = {{itemID=, need=, ready=}...} (ready optional): opens the first one still short.
function Buy.Start(items)
	if not ns.AuctionSearch.IsOpen() then return ns.Print(L.OPEN_AH) end
	queue = ns.BuyQueue.New(items, ns.Sources.Owned)
	Buy.Next()
end

function Buy.Next()
	if not queue then return end
	local item, qty, pos = ns.BuyQueue.Next(queue, ns.Sources.Owned)
	if not item then return Buy.Stop() end
	want = { itemID = item.itemID, qty = qty, pos = pos }
	showBar()
	open(item.itemID)
end

function Buy.Stop()
	queue, want, pending = nil, nil, nil
	showBar()
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
	"AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" }) do
	pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, event)
	if event == "AUCTION_HOUSE_SHOW" then
		hook()
		C_Timer.After(0.5, hook) -- the auction UI may still be loading on the first visit
	elseif event == "AUCTION_HOUSE_CLOSED" then
		Buy.Stop()
	elseif pending then
		openPending()
	end
end)
