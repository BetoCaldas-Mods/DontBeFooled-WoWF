local ADDON, ns = ...

-- Search by enchant name and description, ignoring case and accents. Pure: no WoW API.
local Search = {}
ns.Search = Search

-- UTF-8 accented letters used by Portuguese (and a few neighbours) -> plain ASCII.
local ACCENTS = {
	["à"] = "a", ["á"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a",
	["À"] = "a", ["Á"] = "a", ["Â"] = "a", ["Ã"] = "a", ["Ä"] = "a",
	["è"] = "e", ["é"] = "e", ["ê"] = "e", ["ë"] = "e",
	["È"] = "e", ["É"] = "e", ["Ê"] = "e", ["Ë"] = "e",
	["ì"] = "i", ["í"] = "i", ["î"] = "i", ["ï"] = "i",
	["Ì"] = "i", ["Í"] = "i", ["Î"] = "i", ["Ï"] = "i",
	["ò"] = "o", ["ó"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o",
	["Ò"] = "o", ["Ó"] = "o", ["Ô"] = "o", ["Õ"] = "o", ["Ö"] = "o",
	["ù"] = "u", ["ú"] = "u", ["û"] = "u", ["ü"] = "u",
	["Ù"] = "u", ["Ú"] = "u", ["Û"] = "u", ["Ü"] = "u",
	["ç"] = "c", ["Ç"] = "c", ["ñ"] = "n", ["Ñ"] = "n",
}

function Search.Normalize(s)
	if not s then return "" end
	-- Every accented letter above is a two-byte UTF-8 sequence starting with \195.
	s = s:gsub("\195[\128-\191]", function(ch) return ACCENTS[ch] end)
	return s:lower()
end

-- True when every word of the query appears in the name, the description or the English name
-- (english: optional, lets a non-English client also be searched in English).
function Search.Matches(query, name, desc, english)
	local haystack = Search.Normalize(name) .. "\n" .. Search.Normalize(desc) .. "\n" .. Search.Normalize(english)
	for word in Search.Normalize(query):gmatch("%S+") do
		if not haystack:find(word, 1, true) then return false end
	end
	return true
end

-- "Encantamento de Vigor - Braçadeiras" -> "Vigor"; "Enchant Bracer - Minor Stamina" -> "Minor Stamina".
-- Names in other languages follow other patterns: they stay whole.
function Search.ShortName(fullName)
	if not fullName then return "" end
	-- non-breaking spaces count as spaces; the separator is a hyphen, an en dash or an em dash between spaces
	local name = fullName:gsub("\194\160", " ")
	local left, right
	for _, dash in ipairs({ "%-", "\226\128\147", "\226\128\148" }) do
		left, right = name:match("^(.-) " .. dash .. " (.+)$")
		if left then break end
	end
	if not left then return fullName end
	if left:find("^Enchant ") then return right end
	if left:find("^Encantamento ") then
		return (left:gsub("^Encantamento de ", ""):gsub("^Encantamento ", ""))
	end
	return fullName
end
