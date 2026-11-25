-- Trimmed sample of ForeverRecipes/Data/Recipes.lua for the generator tests.
local _, ns = ...
ns.Recipes = {
[2149]={165,{1,40,55,70},{2318,2,2320,1},{2302,1.0},false,2560},
[7418]={333,{1,20,22,25},{247786,1},false,false,2496},
[7421]={333,{1,5,7,10},{6217,1,247786,1},{6218,1.0},false,2491},
[13868]={333,{225,245,265,285},{11137,2,8838,1},false,11205,2497},
[13937]={333,{240,260,280,300},{11178,1,11176,1},false,false,2501},
[20034]={333,{300,320,340,360},{14344,4,12811,2},false,16252,2502},
[7420]={333,{15,70,90,110},{10940,1},false,false,2495},
[2329]={171,{1,15,30,45},{2447,1,3371,1},{2454,1.0},false,2450},
[3170]={171,{25,55,75,95},{2449,2,3371,1},{3387,2.0},false,2451},
[3924]={202,{1,20,40,60},{2840,1},{4357,200.0},false,2475},
[9999]={182,{1,2,3,4},{1,1},{2,1.0},false,1},
}
ns.RecipeMeta = {
[2149]={["requirementKnown"]=true,["thresholdsKnown"]=true},
[7418]={["requirementKnown"]=true,["targetInventoryTypes"]={"INVTYPE_WRIST"},["thresholdsKnown"]=true},
[7421]={["requirementKnown"]=true,["thresholdsKnown"]=true},
[13868]={["requirementKnown"]=true,["targetInventoryTypes"]={"INVTYPE_HAND"},["thresholdsKnown"]=true},
[13937]={["requirementKnown"]=true,["targetInventoryTypes"]={"INVTYPE_2HWEAPON"},["thresholdsKnown"]=true},
[20034]={["requirementKnown"]=true,["targetInventoryTypes"]={"INVTYPE_WEAPON","INVTYPE_2HWEAPON"},["thresholdsKnown"]=true},
[7420]={["requirementKnown"]=true,["targetInventoryTypes"]={"INVTYPE_CHEST","INVTYPE_ROBE"},["thresholdsKnown"]=true},
}
ns.FactionRecipeLines = {
}
ns.RecipeNames = {
[2149]="Handstitched Leather Boots",
[7418]="Enchant Bracer - Inferior Stamina",
[13868]="Enchant Gloves - Advanced Herbalism",
[20034]="Enchant Weapon - Crusader",
[7420]="Enchant Chest - Minor Health",
[2329]="Elixir of Lion's Strength",
[3170]="Weak Troll's Blood Potion",
[3924]="Copper Modulator",
[7421]="Runed Copper Rod",
[9999]="Ignored Recipe",
}
