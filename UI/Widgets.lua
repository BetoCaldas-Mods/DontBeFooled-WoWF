local ADDON, ns = ...

-- Shared building blocks: a scrolling list made of pooled rows, and the reagent rows both tabs show.
local UI = {}
ns.UI = UI

local L = ns.L
-- Default (and minimum) window width. Rows follow the width of their scroll frame.
UI.WIDTH = 380

local GRAY, GREEN, RED, MUTED = "|cff9d9d9d", "|cff40c040", "|cffff5050", "|cff808080"
UI.COLORS = { GRAY = GRAY, GREEN = GREEN, RED = RED, MUTED = MUTED }

-- Extra height (pixels) laid out above and below the visible area, so a short scroll has rows ready.
local MARGIN = 60
-- Height laid out while the scroll frame has no size yet (before the game's first layout pass).
local FALLBACK_HEIGHT = 600

-- A virtualized scroll area: Render() keeps the whole list of descriptors, but only the rows that
-- intersect the visible area (plus a margin) get a frame, taken from a pool and reused while scrolling.
function UI.CreateScrollList(parent)
	local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(UI.WIDTH - 44, 1)
	scroll:SetScrollChild(content)
	-- shown[i] = the row frame showing descriptor i; free = row frames not in use
	local list = { scroll = scroll, content = content, shown = {}, free = {},
		descriptors = {}, tops = {}, total = 0 }

	local function newRow()
		local row = CreateFrame("Button", nil, content)
		row.bg = row:CreateTexture(nil, "BACKGROUND")
		row.bg:SetAllPoints()
		row.arrow = row:CreateTexture(nil, "ARTWORK")
		row.arrow:SetSize(12, 12)
		row.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
		row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.left:SetJustifyH("LEFT")
		row.left:SetWordWrap(false)
		row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.right:SetJustifyH("RIGHT")
		row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		row.sub:SetJustifyH("LEFT")
		row.sub:SetWordWrap(false)
		row.buttons = {}
		for i = 1, 2 do
			local b = CreateFrame("Button", nil, row)
			b:SetSize(16, 16)
			b.icon = b:CreateTexture(nil, "ARTWORK")
			b.icon:SetAllPoints()
			b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
			b:SetScript("OnEnter", function(self)
				if not self.tip then return end
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
				GameTooltip:Show()
			end)
			b:SetScript("OnLeave", GameTooltip_Hide)
			row.buttons[i] = b
		end
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row:GetHighlightTexture():SetAlpha(0.35)
		row:SetScript("OnLeave", GameTooltip_Hide)
		return row
	end

	-- Fills a row frame from a descriptor (its position and height are set by Layout).
	local function paint(row, d)
		local h = d.height or 18
		local x = d.indent or 0
		row.bg:SetColorTexture(1, 1, 1, d.header and 0.06 or 0)

		if d.arrow then
			row.arrow:Show()
			row.arrow:ClearAllPoints()
			row.arrow:SetPoint("TOPLEFT", row, "TOPLEFT", x, -(math.min(h, 18) - 12) / 2)
			row.arrow:SetRotation(d.arrow == "open" and -math.pi / 2 or 0)
			x = x + 14
		else
			row.arrow:Hide()
		end

		local rightEdge = 0
		for b = 1, 2 do
			local spec = d.buttons and d.buttons[b]
			local btn = row.buttons[b]
			if spec then
				btn:Show()
				btn:ClearAllPoints()
				btn:SetPoint("TOPRIGHT", row, "TOPRIGHT", -rightEdge, -1)
				btn.icon:SetTexture(spec.icon)
				btn.icon:SetDesaturated(spec.dim and true or false)
				btn.tip = spec.tip
				btn:SetScript("OnClick", spec.onClick)
				rightEdge = rightEdge + 18
			else
				btn:Hide()
			end
		end

		row.right:ClearAllPoints()
		row.right:SetPoint("TOPRIGHT", row, "TOPRIGHT", -rightEdge - 2, -3)
		row.right:SetText(d.right or "")
		row.left:ClearAllPoints()
		row.left:SetPoint("TOPLEFT", row, "TOPLEFT", x, -3)
		row.left:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
		row.left:SetWordWrap(d.wrap and true or false) -- d.wrap: long text on up to two lines
		row.left:SetText(d.left or "")
		row.left:SetFontObject(d.header and "GameFontNormalSmall" or "GameFontHighlightSmall")
		if d.sub then
			row.sub:Show()
			row.sub:ClearAllPoints()
			row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", x, -16)
			row.sub:SetPoint("RIGHT", row, "RIGHT", -2, 0)
			row.sub:SetText(d.sub)
		else
			row.sub:Hide()
		end

		row:SetScript("OnClick", d.onClick)
		row:EnableMouse(d.onClick ~= nil or d.tooltip ~= nil)
		if d.onClick then row:GetHighlightTexture():SetAlpha(0.35) else row:GetHighlightTexture():SetAlpha(0) end
		row:SetScript("OnEnter", d.tooltip and function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			d.tooltip(GameTooltip)
			GameTooltip:Show()
		end or nil)
	end

	-- Index of the first descriptor whose bottom edge is below y (binary search over the row tops).
	local function firstBelow(y)
		local tops, ds = list.tops, list.descriptors
		local lo, hi = 1, #ds
		while lo < hi do
			local mid = math.floor((lo + hi) / 2)
			if tops[mid] + (ds[mid].height or 18) <= y then lo = mid + 1 else hi = mid end
		end
		return lo
	end

	-- Shows and positions the rows of the visible window; rows that leave it go back to the pool.
	function list:Layout()
		local ds, tops = self.descriptors, self.tops
		local w = scroll:GetWidth() or 0
		if w > 1 then content:SetWidth(w) end
		local viewH = scroll:GetHeight() or 0
		if viewH <= 1 then viewH = FALLBACK_HEIGHT end
		local top = math.min(scroll:GetVerticalScroll() or 0, math.max(self.total - viewH, 0))
		local from, to = math.max(top - MARGIN, 0), top + viewH + MARGIN

		local first, last = firstBelow(from), 0
		for i = first, #ds do
			if tops[i] > to then break end
			last = i
		end
		for i, row in pairs(self.shown) do
			if i < first or i > last then
				row:Hide()
				row.desc = nil
				self.shown[i] = nil
				self.free[#self.free + 1] = row
			end
		end
		for i = first, last do
			local d = ds[i]
			local row = self.shown[i]
			if not row then
				row = table.remove(self.free) or newRow()
				self.shown[i] = row
			end
			if row.desc ~= d then
				row.desc = d
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -tops[i])
				row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -tops[i])
				row:SetHeight(d.height or 18)
				paint(row, d)
				row:Show()
			end
		end
	end

	-- d = { indent, height, arrow = "open"|"closed"|nil, left, right, sub, header, onClick, tooltip(row),
	--       buttons = {{icon=, tip=, onClick=}...} (right to left) }
	function list:Render(descriptors)
		local tops, y = {}, 0
		for i, d in ipairs(descriptors) do
			tops[i] = y
			y = y + (d.height or 18)
		end
		self.descriptors, self.tops, self.total = descriptors, tops, y
		content:SetHeight(math.max(y, 1))
		for _, row in pairs(self.shown) do row.desc = nil end -- new descriptors: repaint every row
		self:Layout()
	end

	-- the template's own scripts keep running (they move the scrollbar); these only re-layout
	scroll:HookScript("OnVerticalScroll", function() list:Layout() end)
	scroll:HookScript("OnSizeChanged", function() list:Layout() end)
	return list
end

function UI.Money(copper)
	return ns.Money.FormatColored(copper)
end

function UI.Ago(t)
	if not t then return "" end
	local mins = math.floor((time() - t) / 60)
	if mins < 1 then return L.JUST_NOW end
	return string.format(L.AGO, mins)
end

-- "seen 3 days ago" for a price that is this many seconds old.
function UI.Seen(seconds)
	local mins = math.floor(seconds / 60)
	if mins < 60 then return string.format(L.SEEN_MIN, mins) end
	local hours = math.floor(mins / 60)
	if hours < 48 then return string.format(L.SEEN_HOURS, hours) end
	return string.format(L.SEEN_DAYS, math.floor(hours / 24))
end

-- Reagent rows (two lines each) plus the Total row, for a priced result from ns.Pricing.Reagents.
function UI.ReagentDescriptors(priced, indent, out)
	for _, r in ipairs(priced.rows) do
		local name = ns.Recipes.ItemName(r.itemID) or "..."
		local value, sub
		if r.haveEnough then
			value = GREEN .. L.HAVE_ENOUGH .. "|r"
		elseif r.total then
			value = UI.Money(r.total)
		else
			value = MUTED .. "—|r"
		end
		if r.estimate and r.total then value = GRAY .. ns.Money.Format(r.total) .. "|r" end
		if r.haveEnough then
			sub = nil
		elseif r.breakdown:find(L.MISSING, 1, true) or r.breakdown == L.NO_PRICE then
			sub = RED .. r.breakdown .. "|r"
		else
			sub = r.breakdown .. (r.estimate and (" · " .. L.ESTIMATE) or "")
				.. (r.priceAge and (" · " .. UI.Seen(r.priceAge)) or "")
		end
		out[#out + 1] = {
			indent = indent, height = sub and 30 or 18,
			left = name .. " " .. MUTED .. string.format(L.HAVE, r.need, r.owned) .. "|r",
			right = value, sub = sub,
			tooltip = function(tip)
				tip:SetItemByID(r.itemID)
				tip:AddLine(" ")
				tip:AddLine(string.format(L.OWNED_TIP, r.player or 0, r.alts or 0), 0.8, 0.8, 0.8)
				if not r.haveEnough then tip:AddLine(L.CLICK_TO_BUY, 0.4, 0.8, 1) end
			end,
			-- open this reagent in the auction house's Buy screen, quantity filled in
			onClick = not r.haveEnough and function() ns.Buy.Start({ { itemID = r.itemID, need = r.need } }) end or nil,
		}
	end
	local note
	if not priced.complete then
		note = RED .. L.INCOMPLETE .. "|r"
	elseif priced.searchedAt then
		note = MUTED .. UI.Ago(priced.searchedAt) .. "|r"
	elseif priced.estimate then
		note = MUTED .. L.ESTIMATE .. "|r"
	end
	out[#out + 1] = {
		indent = indent, height = 18,
		left = "|cffffffff" .. L.TOTAL .. "|r " .. (note or ""),
		right = priced.anyPriced and UI.Money(priced.total) or (MUTED .. "—|r"),
	}
	-- without TSM or Auctionator, estimates only come from the player's own past searches
	local source = ns.Sources.Get("price")
	if not source or source.name == "DBF" then
		out[#out + 1] = { indent = indent, height = 30, wrap = true, left = MUTED .. L.NO_SOURCE .. "|r" }
	end
	return out
end

-- Formula price text for an enchant row ("" when the enchant is taught by a trainer).
function UI.FormulaText(recipe)
	if not recipe.formula then return "" end
	local price = ns.Sources.UnitPrice(recipe.formula)
	return MUTED .. L.FORMULA .. "|r " .. (price and UI.Money(price) or (MUTED .. "—|r"))
end

function UI.CategoryLabel(invType)
	return L["CAT_" .. invType] or invType
end

-- The addon's logo: a goblin in front of a gold coin (Media\Logo.tga, made by tools/export-art.js).
UI.LOGO = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Logo"
function UI.SetLogo(texture)
	texture:SetTexture(UI.LOGO)
end
