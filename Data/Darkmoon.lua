local ADDON, ns = ...
-- Darkmoon Faire turn-ins that give Darkmoon Prize Tickets (WoW: Forever, patch 1.60.1).
-- Written by hand from Wowhead's "Darkmoon Faire Event Overview Guide" (wowhead.com/forever, updated 2026-12-05).
ns.DarkmoonData = {
	faction = 909, -- Darkmoon Faire
	-- tickets per turn-in, minimum level, and the reputation (total, counted from Neutral 0) at which the quest
	-- goes away for good: 500, 1100, 1700, 2500 Neutral. Tier 5 stops giving reputation at 5999/6000 Friendly but
	-- stays (the "More ..." quests repeat), so it has no cutoff.
	tiers = {
		{ tickets = 1, level = 1, cutoff = 500 },
		{ tickets = 4, level = 10, cutoff = 1100 },
		{ tickets = 8, level = 20, cutoff = 1700 },
		{ tickets = 12, level = 30, cutoff = 2500 },
		{ tickets = 20, level = 40 },
	},
	-- item handed in -> quantity per turn-in (n), tier (t), the NPC who takes it
	turnins = {
		-- Yebb Neblegear: animal parts
		[5134] = { n = 5, t = 1, npc = "Yebb Neblegear" },    -- Small Furry Paw
		[11407] = { n = 5, t = 2, npc = "Yebb Neblegear" },   -- Torn Bear Pelt
		[4582] = { n = 5, t = 3, npc = "Yebb Neblegear" },    -- Soft Bushy Tail
		[5117] = { n = 5, t = 4, npc = "Yebb Neblegear" },    -- Vibrant Plume
		[11404] = { n = 10, t = 5, npc = "Yebb Neblegear" },  -- Evil Bat Eye
		[19933] = { n = 10, t = 5, npc = "Yebb Neblegear" },  -- Glowing Scorpid Blood
		-- Kerri Hicks: blacksmithing
		[3240] = { n = 10, t = 1, npc = "Kerri Hicks" },      -- Coarse Weightstone
		[3486] = { n = 7, t = 2, npc = "Kerri Hicks" },       -- Heavy Grinding Stone
		[3835] = { n = 3, t = 3, npc = "Kerri Hicks" },       -- Green Iron Bracers
		[7945] = { n = 1, t = 4, npc = "Kerri Hicks" },       -- Big Black Mace
		[12644] = { n = 8, t = 5, npc = "Kerri Hicks" },      -- Dense Grinding Stone
		-- Rinling: engineering
		[4363] = { n = 5, t = 1, npc = "Rinling" },           -- Copper Modulator
		[4375] = { n = 7, t = 2, npc = "Rinling" },           -- Whirring Bronze Gizmo
		[9313] = { n = 36, t = 3, npc = "Rinling" },          -- Green Firework
		[11590] = { n = 6, t = 4, npc = "Rinling" },          -- Mechanical Repair Kit
		[15994] = { n = 6, t = 5, npc = "Rinling" },          -- Thorium Widget
		-- Chronos: leatherworking
		[2309] = { n = 3, t = 1, npc = "Chronos" },           -- Embossed Leather Boots
		[2314] = { n = 3, t = 2, npc = "Chronos" },           -- Toughened Leather Armor
		[5739] = { n = 3, t = 3, npc = "Chronos" },           -- Barbaric Harness
		[8185] = { n = 1, t = 4, npc = "Chronos" },           -- Turtle Scale Leggings
		[15564] = { n = 8, t = 5, npc = "Chronos" },          -- Rugged Armor Kit
	},
}
