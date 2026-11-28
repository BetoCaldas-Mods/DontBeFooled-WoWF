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
		-- the chat icon left of the name (descriptor field link)
		local link = CreateFrame("Button", nil, row)
		link:SetSize(14, 14)
		link.icon = link:CreateTexture(nil, "ARTWORK")
		link.icon:SetAllPoints()
		link.icon:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Up")
		link:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		link:SetScript("OnEnter", function(self)
			if not self.tip then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		link:SetScript("OnLeave", GameTooltip_Hide)
		link:Hide()
		row.link = link
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row:GetHighlightTexture():SetAlpha(0.35)
		row:SetScript("OnLeave", GameTooltip_Hide)
		return row
	end

	-- The quantity field of a row, made the first time a row needs one.
	local function qtyBox(row)
		if row.qty then return row.qty end
		local box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
		box:SetSize(30, 16)
		box:SetAutoFocus(false)
		box:SetNumeric(true)
		box:SetMaxLetters(4)
		box:SetJustifyH("CENTER")
		box:SetFontObject("GameFontHighlightSmall")
		box.label = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		box.label:SetPoint("RIGHT", box, "LEFT", -7, 0) -- the template's border reaches past the left edge
		-- each key typed is handed over at once (onInput), so a button clicked while the field still has focus
		-- uses it; the box text is left as typed (an empty box while typing is not rewritten as 1)
		box:HookScript("OnTextChanged", function(self, userInput)
			local spec = self.spec
			if userInput and spec and spec.onInput then spec.onInput(ns.List.NormalizeQty(tonumber(self:GetText()))) end
		end)
		-- the repaint goes out on the next frame: the list may be repainting (and this row reused) right now.
		-- HookScript keeps the template's own focus-lost handling (clearing the text highlight).
		box:HookScript("OnEditFocusLost", function(self)
			local spec = self.spec
			if not spec then return end
			local v = ns.List.NormalizeQty(tonumber(self:GetText()))
			self:SetText(tostring(v))
			if spec.onInput then spec.onInput(v) end
			if v ~= spec.value and spec.onChange then C_Timer.After(0, function() spec.onChange(v) end) end
		end)
		box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
		box:SetScript("OnEscapePressed", function(self)
			self:SetText(tostring(self.spec and self.spec.value or 1))
			self:ClearFocus()
		end)
		row.qty = box
		return box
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

		if d.link then
			row.link:Show()
			row.link:ClearAllPoints()
			row.link:SetPoint("TOPLEFT", row, "TOPLEFT", x, -(math.min(h, 18) - 14) / 2)
			row.link.tip = d.link.tip
			row.link:SetScript("OnClick", d.link.onClick)
			x = x + 16
		else
			row.link:Hide()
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

		if d.segment then
			row.segment = row.segment or UI.CreateSegment(row)
			row.segment:Set(d.segment)
			row.segment:ClearAllPoints()
			row.segment:SetPoint("TOPRIGHT", row, "TOPRIGHT", -rightEdge - 2, -1)
			row.segment:Show()
			rightEdge = rightEdge + row.segment:GetWidth() + 6
		elseif row.segment then
			row.segment:Hide()
		end

		if d.qty then
			local box = qtyBox(row)
			-- a field still being typed in for another recipe gives its value to that recipe first
			if box:HasFocus() and box.spec and box.spec.key ~= d.qty.key then box:ClearFocus() end
			box.spec = d.qty
			if not box:HasFocus() then box:SetText(tostring(d.qty.value or 1)) end
			box.label:SetText(d.qty.label or L.QTY)
			box:ClearAllPoints()
			box:SetPoint("TOPRIGHT", row, "TOPRIGHT", -rightEdge - 4, -1)
			box:Show()
			rightEdge = rightEdge + 4 + box:GetWidth() + 7 + (box.label:GetStringWidth() or 0) + 4
		elseif row.qty then
			if row.qty:HasFocus() then row.qty:ClearFocus() end
			row.qty.spec = nil
			row.qty:Hide()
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
				if row.qty and row.qty:HasFocus() then row.qty:ClearFocus() end -- keeps what was typed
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
	--       link = { onClick(), tip = text } (a chat icon between the arrow and the name),
	--       buttons = {{icon=, tip=, onClick=}...} (right to left),
	--       segment = { options = {{value=, label=}...}, selected = value, onSelect(value) } (left of the buttons),
	--       qty = { key = (which recipe), value = number, onInput(v) (each key typed, normalized; no repaint),
	--               onChange(newValue) (focus lost / Enter, next frame), label = text|nil } (left of those) }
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

-- The link of a recipe for the chat: a gear enchant's own link, else the finished item's (the recipe's when the
-- item is not known to the client yet). Goes into the open edit box, or opens the chat with it.
local function recipeLink(spellID)
	if C_TradeSkillUI and C_TradeSkillUI.GetRecipeLink then
		local link = C_TradeSkillUI.GetRecipeLink(spellID)
		if link then return link end
	end
	if C_Spell and C_Spell.GetSpellLink then
		local link = C_Spell.GetSpellLink(spellID)
		if link then return link end
	end
	if GetSpellLink then return GetSpellLink(spellID) end
end

local function sendLink(link)
	if not link then return end
	if not ChatEdit_InsertLink(link) then ChatFrame_OpenChat(link) end
end

function UI.LinkRecipe(recipe)
	if not recipe then return end
	if recipe.isGear or not recipe.output then return sendLink(recipeLink(recipe.spellID)) end
	local itemID = recipe.output
	local _, link = ns.Compat.GetItemInfo(itemID)
	if link then return sendLink(link) end
	if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
	C_Timer.After(0.3, function()
		local _, loaded = ns.Compat.GetItemInfo(itemID)
		sendLink(loaded or recipeLink(recipe.spellID))
	end)
end

-- The descriptor field for a recipe row.
function UI.LinkField(recipe)
	if not recipe then return nil end
	return { tip = L.LINK_CHAT, onClick = function() UI.LinkRecipe(recipe) end }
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

-- One priced item (two lines): a reagent row from ns.Pricing.Reagents, or the row of ns.Pricing.Ready
-- (r.ready: bought as is, what the player owns is not counted).
local function itemDescriptor(r, indent)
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
	local amount = r.ready and tostring(r.need) or string.format(L.HAVE, r.need, r.owned)
	return {
		indent = indent, height = sub and 30 or 18,
		left = name .. " " .. MUTED .. amount .. "|r",
		right = value, sub = sub,
		tooltip = function(tip)
			tip:SetItemByID(r.itemID)
			if not r.ready then
				tip:AddLine(" ")
				tip:AddLine(string.format(L.OWNED_TIP, r.player or 0, r.alts or 0), 0.8, 0.8, 0.8)
				-- in My list: stock an earlier block already counted
				if (r.usedBefore or 0) > 0 then tip:AddLine(string.format(L.USED_BEFORE, r.usedBefore), 0.8, 0.8, 0.8) end
			end
			if not r.haveEnough then tip:AddLine(L.CLICK_TO_BUY, 0.4, 0.8, 1) end
		end,
		-- open this item in the auction house's Buy screen, quantity filled in
		onClick = not r.haveEnough and function()
			if r.ready then
				ns.Buy.Start({ { itemID = r.itemID, need = 0, ready = r.need } })
			else
				-- stock a list block above already counted is not there for this one
				ns.Buy.Start({ { itemID = r.itemID, need = r.need + (r.usedBefore or 0) } })
			end
		end or nil,
	}
end

-- The total line of a priced set, with its label (L.TOTAL by default).
local function totalDescriptor(priced, indent, label)
	local note
	if not priced.complete then
		note = RED .. L.INCOMPLETE .. "|r"
	elseif priced.searchedAt then
		note = MUTED .. UI.Ago(priced.searchedAt) .. "|r"
	elseif priced.estimate then
		note = MUTED .. L.ESTIMATE .. "|r"
	end
	return {
		indent = indent, height = 18,
		left = "|cffffffff" .. (label or L.TOTAL) .. "|r " .. (note or ""),
		right = UI.TotalText(priced),
	}
end

-- without TSM or Auctionator, estimates only come from the player's own past searches
local function noSourceNote(indent, out)
	local source = ns.Sources.Get("price")
	if not source or source.name == "DBF" then
		out[#out + 1] = { indent = indent, height = 30, wrap = true, left = MUTED .. L.NO_SOURCE .. "|r" }
	end
end

-- The ready-made part of a recipe: the item's row and its total line (from ns.Pricing.Ready's two results).
function UI.ReadyDescriptors(row, priced, indent, out)
	out[#out + 1] = itemDescriptor(row, indent)
	out[#out + 1] = totalDescriptor(priced, indent, L.READY_TOTAL)
	noSourceNote(indent, out)
	return out
end

-- Reagent rows (two lines each) plus the Total row, for a priced result from ns.Pricing.Reagents.
-- opts (optional): totalLabel (default L.TOTAL); noSourceNote = false leaves out the note on price sources.
function UI.ReagentDescriptors(priced, indent, out, opts)
	opts = opts or {}
	for _, r in ipairs(priced.rows) do
		out[#out + 1] = itemDescriptor(r, indent)
	end
	out[#out + 1] = totalDescriptor(priced, indent, opts.totalLabel)
	if opts.noSourceNote ~= false then noSourceNote(indent, out) end
	return out
end

-- A block of My list (one priced set from ns.Pricing.Blocks): its rows in order (reagents, then ready-made items),
-- without a total line (the block header carries it).
function UI.ItemDescriptors(priced, indent, out)
	for _, r in ipairs(priced.rows) do
		out[#out + 1] = itemDescriptor(r, indent)
	end
	return out
end

-- A total line on its own (label defaults to L.TOTAL), and the note on price sources.
function UI.TotalDescriptor(priced, indent, out, label)
	out[#out + 1] = totalDescriptor(priced, indent, label)
	noSourceNote(indent, out)
	return out
end

-- The money text of a priced set: "—" while nothing in it has a price.
function UI.TotalText(priced)
	return priced.anyPriced and UI.Money(priced.total) or (MUTED .. "—|r")
end

-- A small switch of a few choices, for list rows and page headers. seg:Set{ options = {{value=, label=}...},
-- selected = value, onSelect(value) } fills it and sets its width.
function UI.CreateSegment(parent)
	local seg = CreateFrame("Frame", nil, parent)
	seg:SetHeight(16)
	seg.buttons = {}
	function seg:Set(spec)
		local x = 0
		for i, opt in ipairs(spec.options) do
			local b = self.buttons[i]
			if not b then
				b = CreateFrame("Button", nil, self)
				b:SetHeight(16)
				b.bg = b:CreateTexture(nil, "BACKGROUND")
				b.bg:SetAllPoints()
				b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				b.text:SetPoint("CENTER")
				b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
				self.buttons[i] = b
			end
			local on = opt.value == spec.selected
			b.text:SetText((on and "|cffffffff" or MUTED) .. opt.label .. "|r")
			b.bg:SetColorTexture(1, 0.82, 0, on and 0.3 or 0.08)
			local w = math.ceil((b.text:GetStringWidth() or 0) + 10)
			b:SetWidth(w)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", self, "TOPLEFT", x, 0)
			local value = opt.value
			b:SetScript("OnClick", function()
				if value ~= spec.selected and spec.onSelect then spec.onSelect(value) end
			end)
			b:Show()
			x = x + w + 1
		end
		for i = #spec.options + 1, #self.buttons do self.buttons[i]:Hide() end
		self:SetWidth(math.max(x - 1, 1))
	end
	return seg
end

-- The first line of an expanded recipe: its formula (Enchanting) or recipe item, with its price. Display only, never
-- part of the reagents or any total. Nothing is added for a recipe a trainer teaches (no formula item).
function UI.FormulaDescriptor(recipe, indent, out)
	if not recipe.formula then return out end
	local price = ns.Sources.UnitPrice(recipe.formula)
	local label = recipe.profession == "enchanting" and L.FORMULA or L.RECIPE
	out[#out + 1] = {
		indent = indent, height = 18,
		left = MUTED .. label .. "|r " .. (ns.Recipes.ItemName(recipe.formula) or "..."),
		right = price and UI.Money(price) or (MUTED .. "—|r"),
		tooltip = function(tip) tip:SetItemByID(recipe.formula) end,
	}
	return out
end

function UI.CategoryLabel(invType)
	return L["CAT_" .. invType] or invType
end

-- The addon's logo: a goblin in front of a gold coin (Media\Logo.tga, made by tools/export-art.js).
UI.LOGO = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Logo"
function UI.SetLogo(texture)
	texture:SetTexture(UI.LOGO)
end
