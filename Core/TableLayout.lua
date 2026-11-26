local ADDON, ns = ...

-- Column widths for the orders tables and text shortened in the middle. Pure: text is measured through a function.
local TableLayout = {}
ns.TableLayout = TableLayout

local MIN_ELASTIC = 40
local ELLIPSIS = "\226\128\166" -- …

-- columns = { {key=, min=} }, cellWidths[key] = { px, ... } (header included). Returns widths, total.
function TableLayout.Natural(columns, cellWidths, pad)
	local widths, total = {}, 0
	for i, col in ipairs(columns) do
		local w = col.min or 0
		for _, cw in ipairs(cellWidths[col.key] or {}) do
			if cw > w then w = cw end
		end
		widths[i] = w + 2 * (pad or 0)
		total = total + widths[i]
	end
	return widths, total
end

-- Shrinks the elastic columns (indexes) to fit `available`, each in proportion to its width, never below 40 px.
function TableLayout.Fit(widths, available, elastic)
	local out, total, elasticTotal = {}, 0, 0
	for i, w in ipairs(widths) do
		out[i] = w
		total = total + w
	end
	for _, i in ipairs(elastic or {}) do elasticTotal = elasticTotal + widths[i] end
	local excess = total - available
	if excess <= 0 or elasticTotal == 0 then return out end
	for _, i in ipairs(elastic) do
		local shrunk = widths[i] - excess * widths[i] / elasticTotal
		out[i] = math.max(MIN_ELASTIC, math.floor(shrunk + 0.5))
	end
	return out
end

-- text as it is when it fits in maxWidth; else its start and end around "…" (the start gets the odd character),
-- cut only between UTF-8 characters; "…" alone when nothing else fits. measure(s) -> px.
function TableLayout.MiddleEllipsis(text, maxWidth, measure)
	if measure(text) <= maxWidth then return text end
	local chars = {}
	for ch in text:gmatch("[^\128-\191][\128-\191]*") do chars[#chars + 1] = ch end
	for keep = #chars - 1, 1, -1 do
		local head = math.ceil(keep / 2)
		local candidate = table.concat(chars, "", 1, head) .. ELLIPSIS .. table.concat(chars, "", #chars - (keep - head) + 1)
		if measure(candidate) <= maxWidth then return candidate end
	end
	return ELLIPSIS
end
