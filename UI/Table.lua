local ADDON, ns = ...

-- A table with columns sized by their content (the orders pages): a header line, gold group bands and rows of cells.
-- Natural width = every text whole; with a fixed width the elastic columns shrink and their texts get "…" in the
-- middle (ns.TableLayout). Rows and cells are pooled and reused between renders.
local UI, L = ns.UI, ns.L

local PAD, ROW_H, GROUP_H, HEAD_H = 6, 18, 20, 16
local SCROLLBAR = 24
local CRAFT_W, QTY_W, ICON_W = 46, 34, 18
local DIM = { 0.55, 0.55, 0.55 }

local function tip(owner, text)
	if not text then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(text, 1, 1, 1, 1, true)
	GameTooltip:Show()
end

-- columns = { {key, label, align = "LEFT"|"RIGHT", min, elastic = bool} }
-- rows = { {group = text} | {cells = {[key] = cell}, tooltip = fn(GameTooltip)|nil} }, cell one of:
--   {text, color = {r,g,b}}   {money = copper, craft = onClick|nil, dash = bool}   {qty = n, onChange = fn(n)}
--   {icons = {{icon, tip, onClick, dim}...}}   {craft = onClick|nil, dash = bool} with no money: the Craft button
--   (or "---") alone, for a column of its own
function UI.CreateTable(parent)
	local tbl = { natural = 0 }
	local header = CreateFrame("Frame", nil, parent)
	header:SetHeight(HEAD_H)
	local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
	scroll:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -SCROLLBAR, 0)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(1, 1)
	scroll:SetScrollChild(content)
	tbl.header, tbl.scroll = header, scroll

	local measurer = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	measurer:Hide()
	local function measure(s, font)
		measurer:SetFontObject(font or "GameFontHighlightSmall")
		measurer:SetText(s)
		local w = measurer.GetUnboundedStringWidth and measurer:GetUnboundedStringWidth() or measurer:GetStringWidth()
		return math.ceil(w or 0)
	end

	local function cellWidth(cell)
		if cell.text then return measure(cell.text) end
		if cell.money then return measure(UI.Money(cell.money)) + ((cell.craft or cell.dash) and (CRAFT_W + 6) or 0) end
		if cell.qty then return QTY_W end
		if cell.icons then return #cell.icons * ICON_W end
		if cell.craft or cell.dash then return CRAFT_W end
		return 0
	end

	local heads = {}
	local function headLabel(i)
		heads[i] = heads[i] or header:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		return heads[i]
	end

	-- pooled row frames; each keeps its own cell widgets by column index
	local rows, used = {}, 0
	local function newRow()
		local row = CreateFrame("Button", nil, content)
		row.bg = row:CreateTexture(nil, "BACKGROUND")
		row.bg:SetAllPoints()
		row.bar = row:CreateTexture(nil, "ARTWORK")
		row.bar:SetPoint("TOPLEFT"); row.bar:SetPoint("BOTTOMLEFT"); row.bar:SetWidth(3)
		row.bar:SetColorTexture(0.8, 0.64, 0.15, 1)
		row.group = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		row.group:SetPoint("LEFT", 10, 0)
		row.cells = {}
		row:SetScript("OnLeave", GameTooltip_Hide)
		return row
	end

	local function cellWidgets(row, i)
		local c = row.cells[i]
		if c then return c end
		c = {}
		c.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		c.text:SetWordWrap(false)
		c.craft = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
		c.craft:SetSize(CRAFT_W, 16)
		c.craft:SetText(L.CRAFT)
		c.craft:SetScript("OnEnter", function(self) tip(self, L.CRAFT_TIP) end)
		c.craft:SetScript("OnLeave", GameTooltip_Hide)
		c.dash = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		c.dash:SetWidth(CRAFT_W)
		c.dash:SetText("---")
		c.icons = {}
		row.cells[i] = c
		return c
	end

	local function qtyBox(row, c)
		if c.qty then return c.qty end
		local box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
		box:SetSize(QTY_W - 6, 16)
		box:SetAutoFocus(false)
		box:SetNumeric(true)
		box:SetMaxLetters(4)
		box:SetJustifyH("CENTER")
		box:SetFontObject("GameFontHighlightSmall")
		box:HookScript("OnEditFocusLost", function(self)
			local spec = self.spec
			if not spec then return end
			local v = ns.List.NormalizeQty(tonumber(self:GetText()))
			self:SetText(tostring(v))
			if v ~= spec.qty and spec.onChange then C_Timer.After(0, function() spec.onChange(v) end) end
		end)
		box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
		box:SetScript("OnEscapePressed", function(self)
			self:SetText(tostring(self.spec and self.spec.qty or 1))
			self:ClearFocus()
		end)
		c.qty = box
		return box
	end

	local function icon(row, c, k)
		local b = c.icons[k]
		if b then return b end
		b = CreateFrame("Button", nil, row)
		b:SetSize(16, 16)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetAllPoints()
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		b:SetScript("OnEnter", function(self) tip(self, self.tip) end)
		b:SetScript("OnLeave", GameTooltip_Hide)
		c.icons[k] = b
		return b
	end

	local function hideCell(c)
		c.text:Hide(); c.craft:Hide(); c.dash:Hide()
		if c.qty then
			if c.qty:HasFocus() then c.qty:ClearFocus() end
			c.qty.spec = nil
			c.qty:Hide()
		end
		for _, b in ipairs(c.icons) do b:Hide() end
	end

	local function paintCell(row, c, cell, col, x, w, shrink)
		hideCell(c)
		local right = x + w - PAD
		if cell.text then
			local text = cell.text
			if shrink then text = ns.TableLayout.MiddleEllipsis(text, w - 2 * PAD, measure) end
			c.text:ClearAllPoints()
			c.text:SetPoint("LEFT", row, "LEFT", x + PAD, 0)
			c.text:SetWidth(w - 2 * PAD)
			c.text:SetJustifyH(col.align or "LEFT")
			c.text:SetText(text)
			local color = cell.color or { 1, 1, 1 }
			c.text:SetTextColor(color[1], color[2], color[3])
			c.text:Show()
		elseif cell.money then
			local textRight = right
			if cell.craft then
				c.craft:ClearAllPoints()
				c.craft:SetPoint("RIGHT", row, "LEFT", right, 0)
				c.craft:SetScript("OnClick", cell.craft)
				c.craft:Show()
				textRight = right - CRAFT_W - 6
			elseif cell.dash then
				c.dash:ClearAllPoints()
				c.dash:SetPoint("RIGHT", row, "LEFT", right, 0)
				c.dash:Show()
				textRight = right - CRAFT_W - 6
			end
			c.text:ClearAllPoints()
			c.text:SetPoint("RIGHT", row, "LEFT", textRight, 0)
			c.text:SetWidth(0)
			c.text:SetJustifyH("RIGHT")
			c.text:SetText(UI.Money(cell.money))
			c.text:SetTextColor(1, 1, 1)
			c.text:Show()
		elseif cell.craft then
			c.craft:ClearAllPoints()
			c.craft:SetPoint("RIGHT", row, "LEFT", right, 0)
			c.craft:SetScript("OnClick", cell.craft)
			c.craft:Show()
		elseif cell.dash then
			c.dash:ClearAllPoints()
			c.dash:SetPoint("RIGHT", row, "LEFT", right, 0)
			c.dash:Show()
		elseif cell.qty then
			local box = qtyBox(row, c)
			box.spec = cell
			if not box:HasFocus() then box:SetText(tostring(cell.qty)) end
			box:ClearAllPoints()
			box:SetPoint("RIGHT", row, "LEFT", right, 0)
			box:Show()
		elseif cell.icons then
			local bx = right
			for k = #cell.icons, 1, -1 do
				local spec, b = cell.icons[k], icon(row, c, k)
				b:ClearAllPoints()
				b:SetPoint("RIGHT", row, "LEFT", bx, 0)
				b.icon:SetTexture(spec.icon)
				b.icon:SetDesaturated(spec.dim and true or false)
				b.tip = spec.tip
				b:SetScript("OnClick", spec.onClick)
				b:Show()
				bx = bx - ICON_W
			end
		end
	end

	function tbl:Render(columns, data, fixedWidth)
		local cellWidths, elastic = {}, {}
		for i, col in ipairs(columns) do
			cellWidths[col.key] = { measure(col.label or "", "GameFontDisableSmall") }
			if col.elastic then elastic[#elastic + 1] = i end
		end
		for _, r in ipairs(data) do
			for key, cell in pairs(r.cells or {}) do
				local list = cellWidths[key]
				if list then list[#list + 1] = cellWidth(cell) end
			end
		end
		local widths, total = ns.TableLayout.Natural(columns, cellWidths, PAD)
		self.natural = total + SCROLLBAR
		local shrunk = {}
		if fixedWidth then
			local fitted = ns.TableLayout.Fit(widths, fixedWidth - SCROLLBAR, elastic)
			for i, w in ipairs(fitted) do
				if w < widths[i] then shrunk[i] = true end
			end
			widths = fitted
		end
		local xs, x = {}, 0
		for i, w in ipairs(widths) do xs[i] = x; x = x + w end
		local width = x

		header:ClearAllPoints()
		header:SetPoint("TOPLEFT", self.anchor or header:GetParent(), "TOPLEFT", 0, self.offset or 0)
		header:SetWidth(width)
		for i, col in ipairs(columns) do
			local h = headLabel(i)
			h:ClearAllPoints()
			h:SetPoint("LEFT", header, "LEFT", xs[i] + PAD, 0)
			h:SetWidth(widths[i] - 2 * PAD)
			h:SetJustifyH(col.align or "LEFT")
			h:SetText(col.label or "")
			h:Show()
		end
		for i = #columns + 1, #heads do heads[i]:Hide() end

		content:SetWidth(width)
		local y, alt = 0, false
		used = 0
		for _, r in ipairs(data) do
			used = used + 1
			local row = rows[used] or newRow()
			rows[used] = row
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
			row:SetWidth(width)
			if r.group then
				row:SetHeight(GROUP_H)
				row.bg:SetColorTexture(0.8, 0.64, 0.15, 0.12)
				row.bar:Show()
				row.group:SetText(r.group)
				row.group:Show()
				for _, c in pairs(row.cells) do hideCell(c) end
				row:SetScript("OnEnter", nil)
				y, alt = y + GROUP_H, false
			else
				row:SetHeight(ROW_H)
				row.bg:SetColorTexture(1, 1, 1, alt and 0.04 or 0)
				row.bar:Hide()
				row.group:Hide()
				for i, col in ipairs(columns) do
					local c = cellWidgets(row, i)
					local cell = r.cells[col.key]
					if cell then paintCell(row, c, cell, col, xs[i], widths[i], shrunk[i]) else hideCell(c) end
				end
				-- a row reused from a table with more columns (crates have 9, writs 8) keeps no leftover cells
				for i = #columns + 1, #row.cells do hideCell(row.cells[i]) end
				row:SetScript("OnEnter", r.tooltip and function(self)
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					r.tooltip(GameTooltip)
					GameTooltip:Show()
				end or nil)
				y, alt = y + ROW_H, not alt
			end
			row:Show()
		end
		for i = used + 1, #rows do
			for _, c in pairs(rows[i].cells) do hideCell(c) end
			rows[i]:Hide()
		end
		content:SetHeight(math.max(y, 1))
	end

	-- Width the table needs to show every text whole (columns + scroll bar), from the last Render.
	function tbl:NaturalWidth()
		return self.natural
	end

	-- Where the header line starts (the rows follow below it).
	function tbl:SetTop(anchor, offset)
		self.anchor, self.offset = anchor, offset
	end

	return tbl
end
