-- The TradeSkillMaster sources, against a stand-in TSM_API that rounds like TSM's custom prices do
-- (it returns whole numbers, so its tooltip asks for "DBRegionSaleRate * 1000" and divides by 1000).
local raw = { DBRegionSaleRate = 0.454, DBRegionSoldPerDay = 13.62, Destroy = 1234 }
TSM_API = {
	GetCustomPriceValue = function(str)
		local source, scale = str:match("^(%w+)%s*%*%s*(%d+)$")
		local v = raw[source or str]
		if not v then return nil end
		v = math.floor(v * (tonumber(scale) or 1) + 0.5)
		return v > 0 and v or nil
	end,
}
local ns = T.ns({ "Sources/Sources.lua", "Sources/TSM.lua" })

T.test("tsm: sale rate and sold per day keep their decimals", function()
	local rate, perDay = ns.Sources.Sales(10061)
	T.eq(rate, 0.454); T.eq(perDay, 13.62)
end)

T.test("tsm: disenchant value from the Destroy source", function()
	T.eq(ns.Sources.DisenchantValue(1), 1234)
end)
