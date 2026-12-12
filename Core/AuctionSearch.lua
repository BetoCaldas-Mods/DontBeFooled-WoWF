local ADDON, ns = ...

-- Searches the auction house for a few items, one at a time, and keeps every listing found
-- ({price = copper per unit, qty =}). No full scan: only the items asked for.
local AuctionSearch = {}
ns.AuctionSearch = AuctionSearch

local TIMEOUT = 10
local MAX_PAGES = 5

local results = {}      -- [itemID] = { listings = {...}, time = time(), failed = true|nil }
-- The listings of any item the auction house showed, also on Blizzard's own buy and sell pages (not only this
-- addon's searches), boiled down to { lowest, median (by quantity), time }. For the vendor check and price baiting.
local seen = {}
local queue = nil       -- { ids = {...}, pos = n, need = {[itemID] = qty}, onItem, onDone }
local current = nil     -- { itemID, commodity, seq, pages, rows, waitingPage }
local isOpen = false

function AuctionSearch.IsOpen() return isOpen end
function AuctionSearch.Get(itemID) return results[itemID] end

local function summary(listings)
	local low = ns.VendorCheck.Lowest(listings)
	return low and { lowest = low, median = ns.VendorCheck.Median(listings) } or nil
end

local function note(itemID, listings)
	local s = itemID and summary(listings)
	if s then s.time = time(); seen[itemID] = s end
end

-- The lowest listing and the quantity median of itemID's listings seen in the last maxAge seconds
-- ({ lowest, median }), or nil.
function AuctionSearch.Live(itemID, maxAge)
	maxAge = maxAge or 600
	local s = seen[itemID]
	if s and time() - s.time <= maxAge then return s end
	local r = results[itemID]
	if r and not r.failed and time() - r.time <= maxAge then return summary(r.listings) end
	return nil
end

-- { done = n, total = n } while searching, or nil.
function AuctionSearch.Progress()
	if not queue then return nil end
	return { done = queue.pos - 1, total = #queue.ids }
end

function AuctionSearch.Cancel()
	queue, current = nil, nil
end

local function isCommodity(itemID)
	if C_AuctionHouse.GetItemKeyInfo then
		local ok, info = pcall(C_AuctionHouse.GetItemKeyInfo, C_AuctionHouse.MakeItemKey(itemID))
		if ok and type(info) == "table" and info.isCommodity ~= nil then return info.isCommodity end
	end
	-- Not loaded yet: stackable trade goods (every reagent) are commodities.
	local maxStack = select(8, ns.Compat.GetItemInfo(itemID))
	return maxStack == nil or maxStack > 1
end

local function readCommodity(itemID)
	local listings, qty = {}, 0
	local n = C_AuctionHouse.GetNumCommoditySearchResults(itemID) or 0
	for i = 1, n do
		local r = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i)
		if r and r.unitPrice and r.quantity then
			listings[#listings + 1] = { price = r.unitPrice, qty = r.quantity }
			qty = qty + r.quantity
		end
	end
	return listings, qty, n
end

local function readItems(itemKey)
	local listings = {}
	local n = C_AuctionHouse.GetNumItemSearchResults(itemKey) or 0
	for i = 1, n do
		local r = C_AuctionHouse.GetItemSearchResultInfo(itemKey, i)
		if r and r.buyoutAmount and r.buyoutAmount > 0 then
			listings[#listings + 1] = { price = r.buyoutAmount, qty = r.quantity or 1 }
		end
	end
	return listings
end

local next -- forward declaration

-- failed = the search never answered: the row keeps the price source's estimate.
local function finish(itemID, listings, failed)
	if not current or current.itemID ~= itemID then return end
	results[itemID] = { listings = listings or {}, time = time(), failed = failed or nil }
	current = nil
	if AuctionSearch.OnResult then
		local ok, err = pcall(AuctionSearch.OnResult, itemID, results[itemID])
		if not ok then geterrorhandler()(err) end
	end
	local q = queue
	if q and q.onItem then
		local ok, err = pcall(q.onItem, itemID)
		if not ok then geterrorhandler()(err) end
	end
	next()
end

local function armTimeout()
	local cur = current
	cur.seq = (cur.seq or 0) + 1
	local seq = cur.seq
	C_Timer.After(TIMEOUT, function()
		if current ~= cur or cur.seq ~= seq then return end
		-- keep the commodity pages already received; nothing received counts as a failed search
		local listings = cur.commodity and readCommodity(cur.itemID) or {}
		finish(cur.itemID, listings, #listings == 0)
	end)
end

local function requestPage()
	local cur = current
	if not C_AuctionHouse.IsThrottledMessageSystemReady() then
		cur.waitingPage = true -- AUCTION_HOUSE_THROTTLED_SYSTEM_READY asks for it
		return true
	end
	cur.waitingPage = false
	cur.pages = cur.pages + 1
	if pcall(C_AuctionHouse.RequestMoreCommoditySearchResults, cur.itemID) then
		armTimeout()
		return true
	end
	return false
end

next = function()
	local q = queue
	if not q or current then return end
	if not isOpen then queue = nil return end
	local itemID = q.ids[q.pos]
	if not itemID then
		queue = nil
		if q.onDone then pcall(q.onDone) end
		return
	end
	if not C_AuctionHouse.IsThrottledMessageSystemReady() then return end -- the READY event calls next() again
	q.pos = q.pos + 1
	local commodity = isCommodity(itemID)
	-- On Forever, commodity searches with a sort are never answered: plain key, no sorts (as Blizzard's buy page).
	local sorts = commodity and {} or { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }
	current = { itemID = itemID, commodity = commodity, pages = 0, rows = 0 }
	local ok = pcall(C_AuctionHouse.SendSearchQuery, C_AuctionHouse.MakeItemKey(itemID), sorts, false)
	if not ok then
		finish(itemID, {}, true)
		return
	end
	armTimeout()
end

-- Searches these items (no repeats); need[itemID] is how many to look for, so a commodity loads more pages
-- only when needed. Replaces any search in progress.
function AuctionSearch.Queue(itemIDs, need, onItem, onDone)
	local ids, seen = {}, {}
	for _, id in ipairs(itemIDs) do
		if not seen[id] then seen[id] = true; ids[#ids + 1] = id end
	end
	current = nil
	queue = { ids = ids, pos = 1, need = need or {}, onItem = onItem, onDone = onDone }
	next()
end

local function onCommodity(itemID)
	if not itemID and current and current.commodity then itemID = current.itemID end
	local cur = current
	if not cur or cur.itemID ~= itemID then return end
	local listings, qty, n = readCommodity(itemID)
	-- while a page is outstanding, only new rows count as its answer
	if cur.pages > 0 and n <= cur.rows then return end
	cur.rows = n
	local want = queue and queue.need[itemID] or 0
	if n > 0 and qty < want and cur.pages < MAX_PAGES
		and not C_AuctionHouse.HasFullCommoditySearchResults(itemID) and requestPage() then
		return
	end
	finish(itemID, listings)
end

local function onItems(itemKey)
	local itemID = type(itemKey) == "table" and itemKey.itemID
	if not current or current.itemID ~= itemID then return end
	finish(itemID, readItems(itemKey))
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
	"COMMODITY_SEARCH_RESULTS_UPDATED", "COMMODITY_SEARCH_RESULTS_ADDED", "COMMODITY_SEARCH_RESULTS_RECEIVED",
	"ITEM_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_ADDED" }) do
	pcall(f.RegisterEvent, f, e) -- an event this client lacks must not stop the file from loading
end
f:SetScript("OnEvent", function(_, event, arg)
	if event == "AUCTION_HOUSE_SHOW" then
		isOpen = true
	elseif event == "AUCTION_HOUSE_CLOSED" then
		isOpen = false
		AuctionSearch.Cancel()
	elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
		if current and current.waitingPage then
			if not requestPage() then finish(current.itemID, (readCommodity(current.itemID))) end
		else
			next()
		end
	elseif event == "COMMODITY_SEARCH_RESULTS_RECEIVED" then
		local id = arg or (current and current.commodity and current.itemID)
		if id and (C_AuctionHouse.GetNumCommoditySearchResults(id) or 0) > 0 then onCommodity(id) end
	elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" or event == "COMMODITY_SEARCH_RESULTS_ADDED" then
		onCommodity(arg)
	elseif event == "ITEM_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_ADDED" then
		onItems(arg)
	end
	-- whoever asked (this addon or Blizzard's pages), remember the lowest listing shown
	if event == "COMMODITY_SEARCH_RESULTS_UPDATED" or event == "COMMODITY_SEARCH_RESULTS_RECEIVED"
		or event == "COMMODITY_SEARCH_RESULTS_ADDED" then
		local id = arg or (current and current.commodity and current.itemID)
		if type(id) == "number" then pcall(function() note(id, (readCommodity(id))) end) end
	elseif event == "ITEM_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_ADDED" then
		if type(arg) == "table" and arg.itemID then pcall(function() note(arg.itemID, readItems(arg)) end) end
	end
	if ns.UI and ns.UI.OnAuctionEvent then ns.UI.OnAuctionEvent(event) end
end)
