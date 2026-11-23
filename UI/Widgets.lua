local ADDON, ns = ...

-- Shared building blocks: a scrolling list made of pooled rows, and the reagent rows both tabs show.
local UI = {}
ns.UI = UI

local L = ns.L
local WIDTH = 380
UI.WIDTH = WIDTH
UI.ROW_W = WIDTH - 44

local GRAY, GREEN, RED, MUTED = "|cff9d9d9d", "|cff40c040", "|cffff5050", "|cff808080"
UI.COLORS = { GRAY = GRAY, GREEN = GREEN, RED = RED, MUTED = MUTED }

-- A scroll area whose rows are rebuilt from a list of descriptors on every Render().
function UI.CreateScrollList(parent)
	local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(UI.ROW_W, 1)
	scroll:SetScrollChild(content)
	local list = { scroll = scroll, content = content, pool = {}, used = 0 }

	local function newRow()
		local row = CreateFrame("Button", nil, content)
		row:SetWidth(UI.ROW_W)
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

	-- d = { indent, height, arrow = "open"|"closed"|nil, left, right, sub, header, onClick, tooltip(row),
	--       buttons = {{icon=, tip=, onClick=}...} (right to left) }
	function list:Render(descriptors)
		local y = 0
		for i, d in ipairs(descriptors) do
			local row = self.pool[i]
			if not row then row = newRow(); self.pool[i] = row end
			local h = d.height or 18
			local x = d.indent or 0
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
			row:SetHeight(h)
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
			row:Show()
			y = y + h
		end
		for i = #descriptors + 1, #self.pool do self.pool[i]:Hide() end
		content:SetHeight(math.max(y, 1))
	end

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
