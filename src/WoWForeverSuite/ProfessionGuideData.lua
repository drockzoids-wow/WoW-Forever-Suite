local _, Suite = ...
-- Original summaries and factual recipe data from WoW-Professions.
-- Route prose is concise; shopping data below preserves sourced item/count facts.
local root = "https://www.wow-professions.com/forever/"
local guides = {}
Suite.ProfessionGuides = guides
local function Add(name, enum, path, note, sections)
    guides[#guides + 1] = { name = name, enum = enum, url = root .. path,
        reviewed = "December 9, 2026", note = note, sections = sections }
end
-- Sections use half-open skill intervals; the final section also includes 300.
Add("Alchemy", "Alchemy", "alchemy-leveling-guide",
    "Healing potions belong to First Aid. Material quantities are estimates, especially for late recipes.", {
    { 1, 56, "Starting elixirs", "Make Elixir of Minor Force to 11 and Elixir of Minor Defense to 56." },
    { 56, 150, "Early potions and oils", "Make Minor Mana Potion to 70, Minor Fortitude to 90, Wisdom to 120 and Lesser Mana Potion to 130. Keep 32 Fire Oil for the Expert step." },
    { 150, 225, "Expert", "Make Elixir of Fire Power to 166, Mana Potion to 195, then Nature Protection Potion. Buy the protection recipe on the alchemist." },
    { 225, 300, "Artisan", "Continue Nature Protection Potion to 235. Make Greater Intellect elixirs to 240 and Greater Agility elixirs to 250. At 250 make Stonescale Oil, then return to Greater Agility from 260 to 265.",
        "Finish with Elixir of Greater Defense at 265. The vendor recipe is named Recipe: Elixir of Superior Defense.",
        "Artisan requires skill 200 and level 35. For transmuting, also make a Philosopher's Stone from 4 Iron Bars, 1 Black Vitriol, 4 Purple Lotus and 4 Firebloom.", locations = { Alliance = "Artisan: Kylanna Windwhisper in Feathermoon or Shurome in Felwood.", Horde = "Artisan: Rogvar in Stonard or Shurome in Felwood." } },
})
Add("Blacksmithing", "Blacksmithing", "blacksmithing-leveling-guide",
    "Budget separately for Imperial Plate quests.", {
    { 1, 75, "Stonework", "Make sharpening and grinding stones. Save the grinding stones for later recipes." },
    { 75, 126, "Stone and bronze", "Follow the bronze steps and save 30 Heavy Grinding Stones for Golden Scale Bracers." },
    { 126, 140, "Silvered bronze", "Make Boots, then Gauntlets at 136." },
    { 140, 175, "Green Iron Bracers", "Learn Expert Blacksmithing before crafting. The bracers can take you from 140 to 175.", nil, nil, locations = { Alliance = "Green Dye: Bombus Finespindle in Ironforge.", Horde = "Green Dye: Tamar in Orgrimmar." } },
    { 175, 195, "Stone and steel", "Make Solid Grinding Stones, Sharpening Stones at 180 and Golden Scale Bracers at 185." },
    { 195, 225, "Mithril", "Make Mithril Plate Pants to 210, Heavy Mithril Axes to 215, then Mithril Coifs.",
        "Mithril Spurs alternative: make 15 at 210–225 and 28 at 235–245 (172 Mithril Bars and 129 Solid Grinding Stones).",
    },
    { 225, 300, "Artisan", "Make Dense Sharpening Stones to 235, then Heavy Mithril Boots and Imperial Plate. Route offers Thorium Leggings and Radiant gear with the plans.",
        "Budget 140 extra Thorium Bars for all Imperial Plate plans, or 40 for the belt and bracer plans. Blessed Plate plans bind on pickup; see the source for drops.",
        "Brikk Keencraft in Booty Bay trains Artisan at skill 200 and level 35. Imperial Plate quests require level 50." },
})
Add("Enchanting", "Enchanting", "enchanting-leveling-guide",
    "The shopping list follows the essence route through 150. Compare local dust and essence prices before buying.", {
    { 1, 70, "Copper rod and bracers", "Make the copper rod, use Inferior Stamina to 21, then Minor Deflect to 70. Use Chest - Inferior Stamina from 21 if dust is cheaper.", "Buy Copper Rod and Mote of Magic from vendors." },
    { 70, 150, "Essences and wands", "Use Chest - Minor Absorption to 109, make a Runed Silver Rod, then Greater Magic Wands to 125 and 2H Weapon - Lesser Intellect to 150.",
        "If dust is cheaper, follow the source’s dust route through 150." },
    { 150, 225, "Oils and rods", "Make both rods before the relevant oils. Buy the oil formulas on the same trip.", "Minor Mana Oil does not stack. Leave bag space before crafting a batch." },
    { 225, 300, "Annora and Artisan oils", "Visit Annora in Uldaman to learn Artisan at skill 200 and level 35. Use Gloves - Agility to 250, alternate oils and shield enchants, and finish with the Runed Arcanite Rod.",
        "Kania sells both late oil formulas. Greater Strength enchants can replace Lesser Mana Oil. An extra 23 shield enchants can replace Wizard Oil at 275–295 (138 Dream Dust)." },
})
Add("Engineering", "Engineering", "engineering-leveling-guide",
    "Save components and tools for later recipes. Gnomes no longer receive the Classic +15 leveling bonus.", {
    { 1, 75, "Basic components", "Make Rough Blasting Powder through 35, Copper Bolts through 55, and one Arclight Spanner. Save 56 powder and 28 bolts for Rough Copper Bombs through 75." },
    { 75, 150, "Bronze components", "Make Coarse Blasting Powder to 93, Coarse Dynamite to 97, Silver Contacts to 105 and Bronze Tubes to 125. Save the Contacts and make 98 Heavy Blasting Powder for Big Bronze Bombs starting at 145." },
    { 150, 200, "Mechanical parts", "Continue Big Bronze Bombs to 170. Make Gold Power Cores and use them in Gyrochronatoms around 170 and 194. Save Solid Blasting Powder, keep your Gyromatic Micro-Adjustor and finish with Mithril Tubes." },
    { 200, 300, "Artisan", "Make Unstable Triggers to 215 and Mithril Casings to 238. Use them for Hi-Explosive Bombs to 250, then make Dense Blasting Powder and Mithril Gyro-Shot to 260. Make Thorium Widgets to 285.",
        "Select Thorium Shells in Route if you have the world-drop schematic. The vendor Thorium Tube schematic is the fallback.",
        "Artisan: Buzzek Bracketswing in Gadgetzan, skill 200 and level 35." },
})
Add("Leatherworking", "Leatherworking", "leatherworking-leveling-guide",
    "Compare local leather and hide prices before buying.", {
    { 1, 80, "Light leather and hides", "Convert scraps to 30, cure Light Hides to 40, and make Embossed Leather Gloves to 70. Use the hides for Embossed Leather Pants through 80." },
    { 80, 130, "Medium hides and belts", "Use Cured Medium Hides and Fine Leather Belts for Dark Leather Belts. The source also offers a hide-free route." },
    { 130, 185, "Heavy leather", "Save Cured Heavy Hides for Barbaric Shoulders and Guardian Gloves. Finish with Barbaric Harnesses.",
        "Barbaric Leggings and earlier Harnesses can replace the hide-heavy stretch. Thick Armor Kits also work at 175-185." },
    { 185, 235, "Nightscape", "Make Nightscape Headbands and Pants. Train Artisan before passing 225.",
        nil, nil, locations = { Alliance = "Artisan: Drakk Stonehand in The Hinterlands.", Horde = "Artisan: Hahrana Ironhide in Feralas." } },
    { 235, 265, "Rugged leather", "Make Wicked Leather Gauntlets, or choose Blue Suede Shoes in Route if you have the pattern. The shoes use Blue Dye and sell for more." },
    { 265, 300, "Runic leather", "Make Runic Leather Headbands with the vendor pattern from Jase Farlane at Light's Hope Chapel if other patterns are unavailable.",
        "Route offers Chimeric Vest (Tribal), Tooled Leather Bracers and Blue Suede gear. The hat needs a Sewing Machine placed by a Leatherworker with skill 300." },
})
Add("Tailoring", "Tailoring", "tailoring-leveling-guide",
    "Save cloth bolts for later steps.", {
    { 1, 55, "Linen", "Make Linen Bolts to 30, then Linen Belts to 55." },
    { 55, 125, "Wool and silk", "Make Wool Bolts to 80, Woolen Capes to 95 and Double-stitched Woolen Shoulders to 100. Make Silk Bolts to 120 and Azure Silk Hoods to 125." },
    { 125, 185, "Silk clothing", "Make Small Silk Packs to 140, Mageweave Bolts to 150, Crimson Silk Vests to 171 and Crimson Silk Pantaloons to 185.",
        "Choose Azure Silk Cloak in Route if you have the bind-on-pickup pattern from Jun'ha in Hammerfall or Norvin Alderman in Dalaran." },
    { 185, 225, "Mageweave", "Make Black Mageweave Leggings to 200 and Shoulders to 205. Make Runecloth Bolts to 215, then Red Mageweave Bags or Runecloth Belts to 225." },
    { 225, 280, "Runecloth", "Make Belts to 240, Gloves to 250 and Cuffs to 280. Qia sells the glove pattern. Get the cuff pattern from Pexmit in Mount Hyjal or Kal'tinzan's Horde quest.",
        "Without the cuff pattern, use Gloves through 260 and then Runecloth Shoulders. Artisan requires skill 200 and level 35.",
        nil, locations = { Alliance = "Artisan: Timothy Worthington in Theramore.", Horde = "Artisan: Daryl Stack in Tarren Mill." } },
    { 280, 300, "Finishing patterns", "Use Runecloth Shoulders or Wizardweave Turban with the pattern. Cuffs and Runecloth Headbands only take you partway." },
})
Add("Mining", "Mining", "mining-leveling-guide",
    "Carry a Mining Pick and use Find Minerals. Smelting is optional through 175.", {
    { 1, 65, "Copper", "Gather Copper Ore in starting zones or smelt it. Keep at least 70 Copper Bars for bronze." },
    { 65, 120, "Tin, bronze and silver", "Train Journeyman. Smelt 70 Tin Bars, then 70 batches of bronze from the tin and copper. Smelt Silver to 120, or mine in the Wetlands, Silverpine or Hillsbrad." },
    { 120, 125, "Mining break", "Mine tin in the Wetlands, Silverpine or Hillsbrad. Train Expert at 125." },
    { 125, 138, "Smelt iron", "Use about 20 Iron Ore, or mine Iron Deposits in Thousand Needles or the Riverglades." },
    { 138, 155, "Mine iron", "Gather Iron Deposits until 155 to bridge the gap before Gold." },
    { 155, 175, "Gold", "Mine Gold Veins or smelt about 25 Gold Ore. Check the ore and bar prices before buying." },
    { 175, 245, "Mithril and truesilver", "Try The Hinterlands or Tanaris. Mithril needs 175 and Truesilver needs 230. Train Artisan at 200." },
    { 245, 275, "Small Thorium Veins", "Add Small Thorium Veins in Un'Goro Crater, the Blasted Lands or Felwood." },
    { 275, 300, "Rich Thorium Veins", "Add Rich Thorium Veins in Un'Goro, Eastern Plaguelands, Winterspring or Burning Steppes.",
        "Darkwhisper Gorge has elites. Shroud of the Winter Wilds in Everlook rewards three potions that reduce enemy detection range." },
})
Add("Herbalism", "Herbalism", "herbalism-leveling-guide",
    "Use Find Herbs. Junior trainers teach through 75. Visit a full trainer for the higher ranks and check the source maps for gathering loops.", {
    { 1, 70, "Starting herbs", "Gather Peacebloom, Silverleaf and Earthroot in starting zones. Earthroot needs skill 15." },
    { 70, 115, "Briarthorn and kelp", "Train Journeyman at 50. Try Silverpine, Loch Modan or Darkshore. Stranglekelp needs 85." },
    { 115, 170, "Kingsblood and liferoot", "Try Hillsbrad or Stonetalon. Train Expert at 125. Kingsblood needs 125; Liferoot 150." },
    { 170, 205, "Goldthorn", "Stranglethorn Vale or Arathi Highlands. Khadgar's Whisker needs 185." },
    { 205, 230, "Firebloom", "Train Artisan at 200, then try Tanaris or Searing Gorge for Firebloom and Purple Lotus." },
    { 230, 270, "Sungrass", "Try The Hinterlands; Ghost Mushroom needs 245." },
    { 270, 300, "Late herbs", "Felwood offers Gromsblood, Dreamfoil and other higher herbs. Check each herb's requirements.",
        "Optional gathering gear: Grimm's Packing Gloves drop from Ezra Grimm in Stratholme and require level 54." },
})
Add("Skinning", "Skinning", "skinning-leveling-guide",
    "Keep a Skinning Knife in your bags. For creatures level 20+, required skill is five times creature level; lower levels use different thresholds.", {
    { 1, 75, "Starting beasts", "Forever's starting-area beasts can give points to 75.", locations = { Alliance = "Skin wolves in Northshire.", Horde = "Skin boars in the Valley of Trials." } },
    { 75, 150, "Growing beasts", "Train Journeyman at 50 and Expert at 125.", locations = { Alliance = "Loch Modan to 130, then Wetlands raptors.", Horde = "Skin beasts west of Northwatch Hold." } },
    { 150, 225, "Yetis, worgen or wyverns", "Start outside Foothill Caverns in Hillsbrad and move inside at 160. Duskwood's Rotting Orchard and Highperch in Thousand Needles also work." },
    { 225, 250, "Feralas", "Train Artisan at 200. Alternate between Feral Scar Vale's yetis and the hippogryphs south of the cave as your skill allows." },
    { 250, 300, "Un'Goro", "Skin ravasaurs in eastern Un'Goro Crater. At 280, add the dinosaurs to the northwest." },
})
Add("Cooking", "Cooking", "cooking-leveling-guide",
    "The shopping plan uses fish and Goblin Deviled Clams. Compare local prices before buying.", {
    { 1, 50, "Simple meals", "Make Brilliant Smallfish. Slitherskin Mackerel, Charred Wolf Meat or Roasted Boar Meat also work." },
    { 50, 100, "Journeyman meals", "Train Journeyman at 50. Make Longjaw Mud Snapper or Rainbow Fin Albacore." },
    { 100, 175, "Catfish and clams", "Make Bristle Whisker Catfish to 150 and Goblin Deviled Clams to 175. Learn the clam recipe from a Cooking trainer. Expert Cookbook requires skill 125.",
        locations = { Alliance = "Expert Cookbook: Shandrina in Ashenvale.", Horde = "Expert Cookbook: Wulan in Desolace." } },
    { 175, 225, "Larger meals", "Make Mithril Headed Trout or Roast Raptor. Buy the Roast Raptor recipe on the cook because it binds on pickup." },
    { 225, 285, "Artisan", "Complete Clamlette Surprise in Gadgetzan at level 35 and skill 225. Make Spotted Yellowtail or Filet of Redgill to 285.",
        "Bring 12 Giant Eggs, 10 Zesty Clam Meat and 20 Alterac Swiss for the quest." },
    { 285, 300, "Nightfin Soup", "Make Nightfin Soup using Raw Nightfin Snapper and Refreshing Spring Water. Gikkix in Tanaris sells the Nightfin Soup and Spotted Yellowtail recipes." },
})
Add("First Aid", "FirstAid", "first-aid-leveling-guide",
    "Compare cloth prices with the potion and poultice alternatives.", {
    { 1, 80, "Linen", "Make Linen Bandages to 40 and Heavy Linen Bandages to 80. Train Journeyman at skill 50. Minor Healing Potion is an alternative to 75." },
    { 80, 150, "Wool", "Make Wool Bandages to 115 and Heavy Wool Bandages to 150.",
        "Alternative: use Simple Poultice from 90 to 125 (54 each Spider Ichor, Mild Spices and Bottle of Dalaran Noir), then Healing Potion to 150 (31 each Bruiseweed, Hot Spices and Leaded Vial)." },
    { 150, 180, "Silk", "Learn Silk Bandage at your trainer. Expert First Aid - Under Wraps requires skill 125. Buy the Heavy Silk and Mageweave manuals on the same trip.",
        locations = { Alliance = "Expert book: Deneb Walker in Arathi Highlands.", Horde = "Expert book: Balai Lok'Wein in Dustwallow Marsh." } },
    { 180, 225, "Heavy silk and mageweave", "Use the manuals for Heavy Silk Bandages to 210 and Mageweave Bandages to 225." },
    { 225, 300, "Triage and runecloth", "Complete Triage at skill 225 and level 35. Continue Mageweave Bandages to 240, then Heavy Mageweave to 260, Runecloth to 290 and Heavy Runecloth to 300.",
        "Spare Mageweave can carry Heavy Mageweave Bandages to 270. Major Healing Potion works from 275. Check the Auction House or Pexmit in Mount Hyjal for its manual." },
})
Add("Fishing", "Fishing", "fishing-leveling-guide",
    "Equip a Fishing Pole and apply lures. Select Fishing from the profession overview to put the action on your bar.", {
    { 1, 75, "Starting waters", "Fish in starting-zone lakes, ponds or rivers. Use Shiny Baubles. Starting-zone advice excludes capital cities." },
    { 75, 150, "City waters", "Train Journeyman at skill 50 and level 10. Fish in capital cities or nearby zones. Nightcrawlers help when fish escape." },
    { 150, 225, "Expert book", "Old Man Heming in Booty Bay sells Expert Fishing - The Bass and You; requires skill 125 and level 20. Bring Bright Baubles to Dustwallow Marsh." },
    { 225, 300, "Nat Pagle", "At level 35 and skill 225, complete Nat Pagle, Angler Extreme in Dustwallow. Its four fish come from Feralas, Swamp of Sorrows, Desolace and Stranglethorn.", "Afterward fish in Feralas, Tanaris, The Hinterlands, Felwood, Un'Goro or Western Plaguelands with Bright Baubles." },
})
Add("Lockpicking", nil, "lockpicking-leveling-guide",
    "Rogue skill caps at five times character level. Check the source for maps of the practice locks and later footlockers.", {
    { 1, 100, "Practice locks", "Use the practice locks for your faction.", nil, "Avoid The Jewel of the Southsea at low level; opening it summons an enemy.",
        locations = { Alliance = "Practice Lockboxes north of Lake Everstill in Redridge.", Horde = "Buccaneer's Strongboxes aboard the ship near Ratchet." } },
    { 100, 150, "Zoram Strand", "Search the Ashenvale shoreline for Waterlogged Footlockers. The underwater lockers require 110." },
    { 150, 225, "Angor Fortress", "Pick Battered Footlockers upstairs from 150, then Dented Footlockers downstairs from 175. Stay downstairs through 225." },
    { 225, 300, "The Slag Pit or Lost Rigger Cove", "At the Slag Pit in Searing Gorge, the upper Dented Footlockers require 225 and give points through 300. The lower ones require 200. If the cave is crowded, use the Dented Footlockers at Lost Rigger Cove in Tanaris.", nil, "Reaching 300 requires character level 60." },
})
Add("Camping", nil, "camping-guide",
    "Camping items unlock through professions. Anyone at the camp can use a shared crafting station.", {
    { 1, 300, "Prepare a fire", "Cooking teaches Basic Campfire Kit at skill 1. Craft it from one Simple Wood and place it from your bags.",
        "Basic holds 3 items. Journeyman holds 5, uses one Star Wood and needs Cooking 90 to learn and place. Lord Serpentis drops the blueprint in Wailing Caverns.",
        "Expert holds 10. Each kit uses Thick Logs (1). Slavecrusher Grox drops the blueprint at Krol'dok Stronghold. Learn it at Cooking 200 and place it at 220." },
    { 1, 300, "Rest together", "Place a camp item and sit near the fire for a minute. Camp Benefits lasts an hour. Each player's camp items share an hour cooldown." },
    { 1, 300, "Profession items", "Most professions unlock camp items at 20, 140 and 300. Early items come from trainers or Camping 101. You can craft a station, buy it from another player or use one already placed at camp." },
    { 1, 300, "Blueprints: Alchemy and Blacksmithing",
        "Alchemy\n140 Fermenter: Rath'mael, Ruins of Lordaeron.\n300 Alchemy Laboratory: Ras Frostwhisper, Scholomance.\n\nBlacksmithing\n140 Anvil: Gilnid, The Deadmines.\n300 Master Forge: Golem Lord Argelmach, Blackrock Depths." },
    { 1, 300, "Blueprints: Enchanting and Engineering",
        "Enchanting\n140 Arcane Salvager: Shade of the Archmage, City of Dalaran.\n300 Arcane Forge: Nanaya, Shaper's Terrace.\n\nEngineering\n140 Repair Bot: Sneed, The Deadmines.\n300 Anarchist's Workbench: Ezra Grimm, Stratholme." },
    { 1, 300, "Blueprints: Leatherworking and Tailoring",
        "Leatherworking\n125 Tanning Rack: Razorclaw the Butcher, Shadowfang Keep.\n300 Sewing Machine: Vectus, Scholomance.\n\nTailoring\n140 Spinning Wheel: Unstable Sentinel, City of Dalaran.\n300 Loom: Baroness Anastari, Stratholme." },
    { 1, 300, "Blueprints: Herbalism and Mining",
        "Herbalism\n140 Greenhouse: Shadetooth, Excavation Site in Wetlands.\n300 Seed Hybridizer: Tendris Warpwood, Dire Maul.\n\nMining\n140 Rock Garden: Relic Guardian, Excavation Site in Wetlands.\n300 Molten Foundry: Ambassador Flamelash, Blackrock Depths." },
    { 1, 300, "Blueprints: Skinning and Cooking",
        "Skinning\n140 Field Guide: Lady Anacondra, Wailing Caverns.\n300 Trapper's Workbench: The Beast, Upper Blackrock Spire, or Houndmaster Loksey, Scarlet Monastery.\n\nCooking\n140 Cookie's Feast: Cookie, The Deadmines.\n300 Iron Oven: Quartermaster Zigris, Lower Blackrock Spire." },
    { 1, 300, "Blueprints: First Aid and Fishing",
        "First Aid\n140 Toxin Study: Commander Springvale, Shadowfang Keep.\n300 Plague Doctor's Laboratory: Doctor Theolen Krastinov, Scholomance.\n\nFishing\n140 Fishing Rack: Gelihast, Blackfathom Deeps.\n300 Fishing Hut: Jammal'an the Prophet, Sunken Temple." },
})

local combinedGuide = root .. "fishing-and-cooking-leveling-guide"
for _, guide in ipairs(guides) do
    if guide.name == "Fishing" or guide.name == "Cooking" then
        guide.relatedURL = combinedGuide
    end
end
-- Skill band, estimated crafts, recipe, reagents per craft, and optional output count.
-- Step details and shopping lists share these estimates and the sourced spell IDs.
local estimates = {
    Blacksmithing = {
        {1,25,30,"Rough Sharpening Stone",{{1,"Rough Stone"}},recipeID=2660},
        {25,75,84,"Rough Grinding Stone",{{2,"Rough Stone"}},recipeID=3320},
        {75,84,60,"Coarse Grinding Stone",{{2,"Coarse Stone"}},recipeID=3326},
        {84,95,11,"Rough Bronze Leggings",{{6,"Bronze Bar"}},recipeID=2668},
        {95,100,5,"Patterned Bronze Bracers",{{5,"Bronze Bar"},{2,"Coarse Grinding Stone"}},recipeID=2672},
        {100,115,30,"Heavy Grinding Stone",{{3,"Heavy Stone"}},recipeID=3337},
        {115,126,11,"Patterned Bronze Bracers",{{5,"Bronze Bar"},{2,"Coarse Grinding Stone"}},recipeID=2672},
        {126,136,10,"Silvered Bronze Boots",{{6,"Bronze Bar"},{1,"Silver Bar"},{2,"Coarse Grinding Stone"}},recipeID=3331},
        {136,140,4,"Silvered Bronze Gauntlets",{{8,"Bronze Bar"},{1,"Silver Bar"},{2,"Coarse Grinding Stone"}},recipeID=3333},
        {140,175,40,"Green Iron Bracers",{{6,"Iron Bar"},{1,"Green Dye"}},recipeID=3501},
        {175,180,8,"Solid Grinding Stone",{{4,"Solid Stone"}},recipeID=9920},
        {180,185,28,"Solid Sharpening Stone",{{1,"Solid Stone"}},recipeID=9918},
        {185,195,15,"Golden Scale Bracers",{{5,"Steel Bar"},{2,"Heavy Grinding Stone"}},recipeID=7223},
        {195,210,17,"Mithril Plate Pants",{{12,"Mithril Bar"}},recipeID=9931},
        {210,215,6,"Heavy Mithril Axe",{{12,"Mithril Bar"},{2,"Citrine"},{1,"Solid Grinding Stone"},{4,"Heavy Leather"}},recipeID=9993},
        {215,225,10,"Mithril Coif",{{10,"Mithril Bar"},{6,"Mageweave Cloth"}},recipeID=9961},
        {225,235,16,"Dense Sharpening Stone",{{1,"Dense Stone"}},recipeID=16641},
        {235,240,11,"Heavy Mithril Boots",{{14,"Mithril Bar"},{4,"Thick Leather"}},recipeID=9968},
        {240,245,5,"Imperial Plate Belt",{{22,"Thorium Bar"},{6,"Rugged Leather"},{1,"Aquamarine"}},recipeID=16647},
        {245,270,27,"Imperial Plate Bracers",{{20,"Thorium Bar"},{1,"Star Ruby"}},recipeID=16649},
        {270,290,20,"Imperial Plate Boots",{{34,"Thorium Bar"},{1,"Star Ruby"},{1,"Aquamarine"}},recipeID=16657},
        {290,300,10,"Imperial Plate Leggings",{{44,"Thorium Bar"},{2,"Star Ruby"}},recipeID=16730},
    },
    Alchemy = {
        {1,11,10,"Elixir of Minor Force",{{1,"Silverleaf"},{1,"Empty Vial"}},recipeID=1245250},
        {11,56,45,"Elixir of Minor Defense",{{1,"Silverleaf"},{1,"Peacebloom"},{1,"Empty Vial"}},recipeID=7183},
        {56,70,15,"Minor Mana Potion",{{1,"Mageroyal"},{1,"Peacebloom"},{1,"Empty Vial"}},recipeID=2331},
        {70,90,23,"Elixir of Minor Fortitude",{{2,"Earthroot"},{1,"Peacebloom"},{1,"Empty Vial"}},recipeID=2334},
        {90,120,30,"Elixir of Wisdom",{{1,"Mageroyal"},{2,"Briarthorn"},{1,"Empty Vial"}},recipeID=3171},
        {120,130,10,"Lesser Mana Potion",{{1,"Mageroyal"},{1,"Stranglekelp"},{1,"Empty Vial"}},recipeID=3173},
        {130,150,20,"Fire Oil",{{2,"Firefin Snapper"},{1,"Empty Vial"}},2,recipeID=7837},
        {150,166,16,"Elixir of Fire Power",{{2,"Fire Oil"},{1,"Kingsblood"},{1,"Leaded Vial"}},recipeID=7845},
        {166,195,35,"Mana Potion",{{1,"Stranglekelp"},{1,"Kingsblood"},{1,"Leaded Vial"}},recipeID=3452},
        {195,225,36,"Nature Protection Potion",{{1,"Liferoot"},{1,"Stranglekelp"},{1,"Leaded Vial"}},recipeID=7259},
        {225,235,31,"Nature Protection Potion",{{1,"Liferoot"},{1,"Stranglekelp"},{1,"Leaded Vial"}},recipeID=7259},
        {235,240,5,"Elixir of Greater Intellect",{{1,"Blindweed"},{1,"Khadgar's Whisker"},{1,"Crystal Vial"}},recipeID=11465},
        {240,250,10,"Elixir of Greater Agility",{{1,"Sungrass"},{1,"Goldthorn"},{1,"Crystal Vial"}},recipeID=11467},
        {250,260,47,"Stonescale Oil",{{1,"Stonescale Eel"},{1,"Leaded Vial"}},2,recipeID=17551},
        {260,265,9,"Elixir of Greater Agility",{{1,"Sungrass"},{1,"Goldthorn"},{1,"Crystal Vial"}},recipeID=11467},
        {265,300,44,"Elixir of Greater Defense",{{2,"Stonescale Oil"},{1,"Sungrass"},{1,"Crystal Vial"}},recipeID=17554},
    },
    Engineering = {
        {1,35,56,"Rough Blasting Powder",{{1,"Rough Stone"}},recipeID=3918},
        {35,55,28,"Handful of Copper Bolts",{{1,"Copper Bar"}},recipeID=3922},
        {55,56,1,"Arclight Spanner",{{6,"Copper Bar"}},recipeID=7430},
        {56,75,28,"Rough Copper Bomb",{{1,"Copper Bar"},{1,"Handful of Copper Bolts"},{2,"Rough Blasting Powder"},{1,"Linen Cloth"}},recipeID=3923},
        {75,93,27,"Coarse Blasting Powder",{{1,"Coarse Stone"}},recipeID=3929},
        {93,97,9,"Coarse Dynamite",{{3,"Coarse Blasting Powder"},{1,"Linen Cloth"}},recipeID=3931},
        {97,105,10,"Silver Contact",{{1,"Silver Bar"}},5,recipeID=3973},
        {105,125,27,"Bronze Tube",{{2,"Bronze Bar"},{1,"Weak Flux"}},recipeID=3938},
        {125,145,98,"Heavy Blasting Powder",{{1,"Heavy Stone"}},recipeID=3945},
        {145,150,7,"Big Bronze Bomb",{{2,"Heavy Blasting Powder"},{3,"Bronze Bar"},{1,"Silver Contact"}},recipeID=3950},
        {150,170,42,"Big Bronze Bomb",{{2,"Heavy Blasting Powder"},{3,"Bronze Bar"},{1,"Silver Contact"}},recipeID=3950},
        {170,173,3,"Gold Power Core",{{1,"Gold Bar"}},3,recipeID=12584},
        {173,175,5,"Gyrochronatom",{{1,"Iron Bar"},{1,"Gold Power Core"}},recipeID=3961},
        {175,193,69,"Solid Blasting Powder",{{2,"Solid Stone"}},recipeID=12585},
        {193,194,1,"Gyromatic Micro-Adjustor",{{4,"Steel Bar"}},recipeID=12590},
        {194,195,4,"Gyrochronatom",{{1,"Iron Bar"},{1,"Gold Power Core"}},recipeID=3961},
        {195,200,6,"Mithril Tube",{{3,"Mithril Bar"}},recipeID=12589},
        {200,215,21,"Unstable Trigger",{{1,"Mithril Bar"},{1,"Mageweave Cloth"},{1,"Solid Blasting Powder"}},recipeID=12591},
        {215,238,40,"Mithril Casing",{{3,"Mithril Bar"}},recipeID=12599},
        {238,250,20,"Hi-Explosive Bomb",{{2,"Mithril Casing"},{1,"Unstable Trigger"},{2,"Solid Blasting Powder"}},recipeID=12619},
        {250,260,15,"Dense Blasting Powder",{{2,"Dense Stone"}},recipeID=19788},
        {250,260,4,"Mithril Gyro-Shot",{{2,"Mithril Bar"},{2,"Solid Blasting Powder"}},recipeID=12621},
        {260,280,20,"Thorium Widget",{{3,"Thorium Bar"},{1,"Runecloth"}},recipeID=19791},
        {280,285,7,"Thorium Widget",{{3,"Thorium Bar"},{1,"Runecloth"}},recipeID=19791},
        {285,300,16,"Thorium Tube",{{6,"Thorium Bar"}},recipeID=19795},
    },
    Leatherworking = {
        {1,30,35,"Light Leather",{{3,"Ruined Leather Scraps"}},recipeID=2881},
        {30,40,10,"Cured Light Hide",{{1,"Light Hide"},{1,"Salt"}},recipeID=3816},
        {40,70,30,"Embossed Leather Gloves",{{3,"Light Leather"},{2,"Coarse Thread"}},recipeID=3756},
        {70,80,10,"Embossed Leather Pants",{{1,"Cured Light Hide"},{6,"Light Leather"},{2,"Coarse Thread"}},recipeID=3759},
        {80,95,20,"Cured Medium Hide",{{1,"Medium Hide"},{1,"Salt"}},recipeID=3817},
        {95,105,22,"Fine Leather Belt",{{6,"Light Leather"},{2,"Coarse Thread"}},recipeID=3763},
        {105,125,20,"Dark Leather Belt",{{1,"Fine Leather Belt"},{1,"Cured Medium Hide"},{2,"Fine Thread"},{1,"Gray Dye"}},recipeID=3766},
        {125,130,8,"Heavy Leather",{{5,"Medium Leather"}},recipeID=20649},
        {130,143,25,"Cured Heavy Hide",{{1,"Heavy Hide"},{3,"Salt"}},recipeID=3818},
        {143,150,8,"Hillman's Leather Gloves",{{14,"Medium Leather"},{4,"Fine Thread"}},recipeID=3764},
        {150,165,15,"Barbaric Shoulders",{{8,"Heavy Leather"},{1,"Cured Heavy Hide"},{2,"Fine Thread"}},recipeID=7151},
        {165,175,10,"Guardian Gloves",{{4,"Heavy Leather"},{1,"Cured Heavy Hide"},{1,"Silken Thread"}},recipeID=7156},
        {175,185,10,"Barbaric Harness",{{14,"Heavy Leather"},{2,"Fine Thread"},{1,"Iron Buckle"}},recipeID=6661},
        {185,205,22,"Nightscape Headband",{{5,"Thick Leather"},{2,"Silken Thread"}},recipeID=10507},
        {205,235,36,"Nightscape Pants",{{14,"Thick Leather"},{4,"Silken Thread"}},recipeID=10548},
        {235,265,36,"Wicked Leather Gauntlets",{{8,"Rugged Leather"},{1,"Black Dye"},{1,"Rune Thread"}},recipeID=19049},
        {265,300,49,"Runic Leather Headband",{{14,"Rugged Leather"},{10,"Runecloth"},{1,"Rune Thread"}},recipeID=19082},
    },
    Tailoring = {
        {1,30,30,"Bolt of Linen Cloth",{{2,"Linen Cloth"}},recipeID=2963},
        {30,55,28,"Linen Belt",{{1,"Bolt of Linen Cloth"},{1,"Coarse Thread"}},recipeID=8776},
        {55,80,37,"Bolt of Woolen Cloth",{{3,"Wool Cloth"}},recipeID=2964},
        {80,95,22,"Woolen Cape",{{1,"Bolt of Woolen Cloth"},{1,"Fine Thread"}},recipeID=2402},
        {95,100,5,"Double-stitched Woolen Shoulders",{{3,"Bolt of Woolen Cloth"},{2,"Fine Thread"}},recipeID=3848},
        {100,120,55,"Bolt of Silk Cloth",{{4,"Silk Cloth"}},recipeID=3839},
        {120,125,5,"Azure Silk Hood",{{2,"Bolt of Silk Cloth"},{2,"Blue Dye"},{1,"Fine Thread"}},recipeID=8760},
        {125,140,15,"Small Silk Pack",{{3,"Bolt of Silk Cloth"},{2,"Heavy Leather"},{3,"Fine Thread"}},recipeID=3813},
        {140,150,23,"Bolt of Mageweave",{{5,"Mageweave Cloth"}},recipeID=3865},
        {150,171,21,"Crimson Silk Vest",{{4,"Bolt of Silk Cloth"},{2,"Red Dye"},{2,"Fine Thread"}},recipeID=8791},
        {171,185,16,"Crimson Silk Pantaloons",{{4,"Bolt of Silk Cloth"},{2,"Red Dye"},{2,"Silken Thread"}},recipeID=8799},
        {185,200,22,"Black Mageweave Leggings",{{2,"Bolt of Mageweave"},{3,"Silken Thread"}},recipeID=12049},
        {200,205,5,"Black Mageweave Shoulders",{{3,"Bolt of Mageweave"},{2,"Heavy Silken Thread"}},recipeID=12074},
        {205,215,23,"Bolt of Runecloth",{{5,"Runecloth"}},recipeID=18401},
        {215,225,17,"Red Mageweave Bag",{{5,"Bolt of Mageweave"},{2,"Red Dye"},{2,"Heavy Silken Thread"}},recipeID=12079},
        {225,240,24,"Runecloth Belt",{{3,"Bolt of Runecloth"},{1,"Rune Thread"}},recipeID=18402},
        {240,250,11,"Runecloth Gloves",{{4,"Bolt of Runecloth"},{4,"Rugged Leather"},{1,"Rune Thread"}},recipeID=18417},
        {250,280,39,"Runecloth Cuffs",{{5,"Bolt of Runecloth"},{1,"Ironweb Spider Silk"},{1,"Rune Thread"}},recipeID=1257487},
        {280,300,58,"Runecloth Shoulders",{{7,"Bolt of Runecloth"},{2,"Ironweb Spider Silk"},{4,"Rugged Leather"},{1,"Rune Thread"}},recipeID=18449},
    },
    Enchanting = {
        {1,2,1,"Runed Copper Rod",{{1,"Copper Rod"},{1,"Mote of Magic"}},recipeID=7421},
        {2,21,19,"Enchant Bracer - Inferior Stamina",{{1,"Mote of Magic"}},recipeID=7418},
        {21,70,49,"Enchant Bracer - Minor Deflect",{{1,"Lesser Magic Essence"}},recipeID=7428},
        {70,109,49,"Enchant Chest - Minor Absorption",{{1,"Lesser Magic Essence"}},recipeID=7426},
        {109,110,1,"Runed Silver Rod",{{1,"Silver Rod"},{3,"Strange Dust"},{4,"Lesser Magic Essence"},{1,"Shadowgem"}},recipeID=7795},
        {110,125,23,"Greater Magic Wand",{{1,"Simple Wood"},{2,"Lesser Magic Essence"}},recipeID=14807},
        {125,150,37,"Enchant 2H Weapon - Lesser Intellect",{{4,"Lesser Magic Essence"}},recipeID=7793},
        {150,151,1,"Runed Golden Rod",{{1,"Golden Rod"},{1,"Iridescent Pearl"},{1,"Greater Astral Essence"},{1,"Soul Dust"}},recipeID=13628},
        {151,165,16,"Minor Mana Oil",{{1,"Soul Dust"},{2,"Maple Seed"},{1,"Leaded Vial"}},recipeID=25125},
        {165,200,44,"Enchant Boots - Lesser Agility",{{1,"Soul Dust"}},recipeID=13637},
        {200,201,1,"Runed Truesilver Rod",{{1,"Truesilver Rod"},{1,"Black Pearl"},{1,"Greater Mystic Essence"},{1,"Vision Dust"}},recipeID=13702},
        {201,220,25,"Lesser Wizard Oil",{{1,"Vision Dust"},{2,"Stranglethorn Seed"},{1,"Leaded Vial"}},recipeID=25126},
        {220,225,5,"Enchant Cloak - Greater Defense",{{1,"Vision Dust"}},recipeID=13746},
        {225,250,37,"Enchant Gloves - Agility",{{1,"Vision Dust"}},recipeID=13815},
        {250,270,26,"Lesser Mana Oil",{{1,"Dream Dust"},{1,"Purple Lotus"},{1,"Crystal Vial"}},recipeID=25127},
        {270,275,5,"Enchant Shield - Greater Stamina",{{6,"Dream Dust"}},recipeID=20017},
        {275,295,26,"Wizard Oil",{{3,"Illusion Dust"},{2,"Firebloom"},{1,"Crystal Vial"}},recipeID=25128},
        {295,299,8,"Enchant Shield - Greater Stamina",{{6,"Dream Dust"}},recipeID=20017},
        {299,300,1,"Runed Arcanite Rod",{{1,"Arcanite Rod"},{1,"Golden Pearl"},{10,"Illusion Dust"},{4,"Greater Eternal Essence"},{4,"Small Brilliant Shard"},{2,"Large Brilliant Shard"}},recipeID=20051},
    },
    ["First Aid"] = {
        {1,40,50,"Linen Bandage",{{1,"Linen Cloth"}},recipeID=3275},
        {40,75,49,"Heavy Linen Bandage",{{2,"Linen Cloth"}},recipeID=3276},
        {75,80,16,"Heavy Linen Bandage",{{2,"Linen Cloth"}},recipeID=3276},
        {80,90,12,"Wool Bandage",{{1,"Wool Cloth"}},recipeID=3277},
        {90,115,43,"Wool Bandage",{{1,"Wool Cloth"}},recipeID=3277},
        {115,150,54,"Heavy Wool Bandage",{{2,"Wool Cloth"}},recipeID=3278},
        {150,180,47,"Silk Bandage",{{1,"Silk Cloth"}},recipeID=7928},
        {180,210,47,"Heavy Silk Bandage",{{2,"Silk Cloth"}},recipeID=7929},
        {210,225,19,"Mageweave Bandage",{{1,"Mageweave Cloth"}},recipeID=10840},
        {225,240,29,"Mageweave Bandage",{{1,"Mageweave Cloth"}},recipeID=10840},
        {240,260,30,"Heavy Mageweave Bandage",{{2,"Mageweave Cloth"}},recipeID=10841},
        {260,290,47,"Runecloth Bandage",{{1,"Runecloth"}},recipeID=18629},
        {290,300,12,"Heavy Runecloth Bandage",{{2,"Runecloth"}},recipeID=18630},
    },
    Cooking = {
        {1,50,55,"Brilliant Smallfish",{{1,"Raw Brilliant Smallfish"}},recipeID=7751},
        {50,100,55,"Longjaw Mud Snapper",{{1,"Raw Longjaw Mud Snapper"}},recipeID=7753},
        {100,150,53,"Bristle Whisker Catfish",{{1,"Raw Bristle Whisker Catfish"}},recipeID=7755},
        {150,175,28,"Goblin Deviled Clams",{{1,"Tangy Clam Meat"},{1,"Hot Spices"}},recipeID=6500},
        {175,225,55,"Mithril Headed Trout",{{1,"Raw Mithril Head Trout"}},recipeID=20916},
        {225,285,72,"Spotted Yellowtail",{{1,"Raw Spotted Yellowtail"}},recipeID=18238},
        {285,300,18,"Nightfin Soup",{{1,"Raw Nightfin Snapper"},{1,"Refreshing Spring Water"}},recipeID=18243},
    },
    Mining = {
        {1,65,140,"Copper Bar",{{1,"Copper Ore"}},recipeID=2657},
        {65,75,70,"Tin Bar",{{1,"Tin Ore"}},recipeID=3304},
        {75,105,70,"Bronze Bar",{{1,"Copper Bar"},{1,"Tin Bar"}},2,recipeID=2659},
        {105,120,43,"Silver Bar",{{1,"Silver Ore"}},recipeID=2658},
        {125,138,20,"Iron Bar",{{1,"Iron Ore"}},recipeID=3307},
        {155,175,25,"Gold Bar",{{1,"Gold Ore"}},recipeID=3308},
    },
}

local itemIDs, itemVendors = {}, {}
for _, item in ipairs({
    {"Aquamarine", 7909},
    {"Arcanite Rod", 16206},
    {"Black Dye", 2325, true},
    {"Black Pearl", 7971},
    {"Blindweed", 8839},
    {"Blue Dye", 6260, true},
    {"Bolt of Linen Cloth", 2996},
    {"Bolt of Mageweave", 4339},
    {"Bolt of Runecloth", 14048},
    {"Bolt of Silk Cloth", 4305},
    {"Bolt of Woolen Cloth", 2997},
    {"Briarthorn", 2450},
    {"Bronze Bar", 2841},
    {"Bronze Framework", 4382},
    {"Bronze Tube", 4371},
    {"Citrine", 3864},
    {"Coarse Blasting Powder", 4364},
    {"Coarse Grinding Stone", 3478},
    {"Coarse Stone", 2836},
    {"Coarse Thread", 2320, true},
    {"Copper Bar", 2840},
    {"Copper Ore", 2770},
    {"Copper Rod", 6217, true},
    {"Crystal Vial", 8925, true},
    {"Cured Heavy Hide", 4236},
    {"Cured Light Hide", 4231},
    {"Cured Medium Hide", 4233},
    {"Dense Stone", 12365},
    {"Dense Blasting Powder", 15992},
    {"Dream Dust", 11176},
    {"Earthroot", 2449},
    {"Elixir of Wisdom", 3383},
    {"Empty Vial", 3371, true},
    {"Fine Leather Belt", 4246},
    {"Fine Thread", 2321, true},
    {"Fire Oil", 6371},
    {"Firebloom", 4625},
    {"Firefin Snapper", 6359},
    {"Golden Pearl", 13926},
    {"Golden Rod", 11128},
    {"Gold Bar", 3577},
    {"Gold Ore", 2776},
    {"Gold Power Core", 10558},
    {"Goldthorn", 3821},
    {"Gray Dye", 4340, true},
    {"Greater Astral Essence", 11082},
    {"Greater Eternal Essence", 16203},
    {"Greater Mystic Essence", 11135},
    {"Green Dye", 2605, true},
    {"Handful of Copper Bolts", 4359},
    {"Heavy Blasting Powder", 4377},
    {"Heavy Grinding Stone", 3486},
    {"Heavy Hide", 4235},
    {"Heavy Leather", 4234},
    {"Heavy Silken Thread", 8343, true},
    {"Heavy Stone", 2838},
    {"Heart of Fire", 7077},
    {"Hot Spices", 2692, true},
    {"Illusion Dust", 16204},
    {"Iridescent Pearl", 5500},
    {"Iron Bar", 3575},
    {"Iron Buckle", 7071},
    {"Iron Ore", 2772},
    {"Ironweb Spider Silk", 14227},
    {"Khadgar's Whisker", 3358},
    {"Kingsblood", 3356},
    {"Large Brilliant Shard", 14344},
    {"Leaded Vial", 3372, true},
    {"Lesser Magic Essence", 10938},
    {"Liferoot", 3357},
    {"Light Hide", 783},
    {"Light Leather", 2318},
    {"Linen Cloth", 2589},
    {"Mageroyal", 785},
    {"Mageweave Cloth", 4338},
    {"Maple Seed", 17034, true},
    {"Medium Hide", 4232},
    {"Medium Leather", 2319},
    {"Mithril Bar", 3860},
    {"Mithril Casing", 10561},
    {"Mithril Coif", 7931},
    {"Moss Agate", 1206},
    {"Mote of Magic", 247786, true},
    {"Orange Dye", 6261, true},
    {"Peacebloom", 2447},
    {"Purple Lotus", 8831},
    {"Raptor Egg", 3685},
    {"Raw Brilliant Smallfish", 6291},
    {"Raw Bristle Whisker Catfish", 6308},
    {"Raw Longjaw Mud Snapper", 6289},
    {"Raw Mithril Head Trout", 8365},
    {"Raw Nightfin Snapper", 13759},
    {"Raw Spotted Yellowtail", 4603},
    {"Red Dye", 2604, true},
    {"Red Power Crystal", 11186},
    {"Refreshing Spring Water", 159, true},
    {"Rough Blasting Powder", 4357},
    {"Rough Grinding Stone", 3470},
    {"Rough Stone", 2835},
    {"Rugged Leather", 8170},
    {"Ruined Leather Scraps", 2934},
    {"Rune Thread", 14341, true},
    {"Runecloth", 14047},
    {"Salt", 4289, true},
    {"Shadowgem", 1210},
    {"Silk Cloth", 4306},
    {"Silken Thread", 4291, true},
    {"Silver Bar", 2842},
    {"Silver Contact", 4404},
    {"Silver Ore", 2775},
    {"Silver Rod", 6338},
    {"Silverleaf", 765},
    {"Simple Wood", 4470, true},
    {"Small Brilliant Shard", 14343},
    {"Solid Blasting Powder", 10505},
    {"Solid Grinding Stone", 7966},
    {"Solid Stone", 7912},
    {"Soul Dust", 11083},
    {"Star Ruby", 7910},
    {"Steel Bar", 3859},
    {"Stonescale Eel", 13422},
    {"Stonescale Oil", 13423},
    {"Strange Dust", 10940},
    {"Stranglekelp", 3820},
    {"Stranglethorn Seed", 17035, true},
    {"Sungrass", 8838},
    {"Tangy Clam Meat", 5504},
    {"Thick Leather", 4304},
    {"Thorium Bar", 12359},
    {"Tin Bar", 3576},
    {"Tin Ore", 2771},
    {"Truesilver Rod", 11144},
    {"Unstable Trigger", 10560},
    {"Vision Dust", 11137},
    {"Weak Flux", 2880, true},
    {"Whirring Bronze Gizmo", 4375},
    {"Wool Cloth", 2592},
    {"Chimera Leather", 15423},
}) do
    itemIDs[item[1]], itemVendors[item[1]] = item[2], item[3]
end
Suite.ProfessionMaterialIDs = itemIDs
Suite.ProfessionMaterialVendors = itemVendors

-- A choice replaces only its own skill range. The base recipes are the fallback
-- for characters without the pattern and for shopping plans saved before choices existed.
local routes = {
    Engineering = {
        { key = "finish", first = 285, last = 300, fallback = "Thorium Tubes", options = {
            { key = "shells", label = "Thorium Shells", recipes = {
                {285,300,15,"Thorium Shells",{{2,"Thorium Bar"},{1,"Dense Blasting Powder"}},recipeID=19800},
            } },
        } },
    },
    Blacksmithing = {
        { key = "finish", first = 270, last = 300, fallback = "Imperial Plate", options = {
            { key = "thorium", label = "Thorium Leggings", recipes = {
                {270,275,8,"Imperial Plate Bracers",{{20,"Thorium Bar"},{1,"Star Ruby"}},recipeID=16649},
                {275,300,27,"Thorium Leggings",{{26,"Thorium Bar"},{4,"Red Power Crystal"}},recipeID=16662},
            } },
            { key = "radiant", label = "Radiant Boots and Leggings", recipes = {
                {270,290,22,"Radiant Boots",{{14,"Thorium Bar"},{4,"Heart of Fire"}},recipeID=16656},
                {290,300,10,"Radiant Leggings",{{20,"Thorium Bar"},{4,"Heart of Fire"}},recipeID=16725},
            } },
        } },
    },
    Leatherworking = {
        { key = "rugged", first = 235, last = 265, fallback = "Wicked Leather Gauntlets", options = {
            { key = "shoes", label = "Blue Suede Shoes", recipes = {
                {235,265,36,"Blue Suede Shoes",{{8,"Rugged Leather"},{1,"Blue Dye"},{1,"Rune Thread"}},recipeID=1255048},
            } },
        } },
        { key = "finish", first = 265, last = 300, fallback = "Runic Leather Headbands", options = {
            { key = "chimeric", label = "Chimeric Vest (Tribal)", recipes = {
                {265,300,49,"Chimeric Vest",{{10,"Rugged Leather"},{10,"Chimera Leather"},{1,"Rune Thread"}},recipeID=19081},
            } },
            { key = "tooled", label = "Tooled Leather Bracers", recipes = {
                {265,270,5,"Runic Leather Headband",{{14,"Rugged Leather"},{10,"Runecloth"},{1,"Rune Thread"}},recipeID=19082},
                {270,300,36,"Tooled Leather Bracers",{{10,"Rugged Leather"},{1,"Orange Dye"},{1,"Rune Thread"}},recipeID=1255022},
            } },
            { key = "bracers", label = "Blue Suede Bracers", recipes = {
                {265,275,10,"Runic Leather Headband",{{14,"Rugged Leather"},{10,"Runecloth"},{1,"Rune Thread"}},recipeID=19082},
                {275,300,27,"Blue Suede Bracers",{{10,"Rugged Leather"},{1,"Blue Dye"},{1,"Rune Thread"}},recipeID=1255019},
            } },
            { key = "shoulders", label = "Blue Suede Shoulders", recipes = {
                {265,290,31,"Blue Suede Shoulders",{{10,"Rugged Leather"},{2,"Blue Dye"},{1,"Rune Thread"}},recipeID=1255026},
                {290,300,27,"Runic Leather Headband",{{14,"Rugged Leather"},{10,"Runecloth"},{1,"Rune Thread"}},recipeID=19082},
            } },
            { key = "hat", label = "Blue Suede Hat (Sewing Machine)", recipes = {
                {265,280,15,"Runic Leather Headband",{{14,"Rugged Leather"},{10,"Runecloth"},{1,"Rune Thread"}},recipeID=19082},
                {280,300,20,"Blue Suede Hat",{{16,"Rugged Leather"},{4,"Blue Dye"},{1,"Rune Thread"}},recipeID=1255017},
            } },
        } },
    },
    Tailoring = {
        { key = "silk", first = 150, last = 171, fallback = "Crimson Silk Vests", options = {
            { key = "cloak", label = "Azure Silk Cloak", recipes = {
                {150,171,26,"Azure Silk Cloak",{{3,"Bolt of Silk Cloth"},{2,"Blue Dye"},{2,"Fine Thread"}},recipeID=8786},
            } },
        } },
    },
}
for _, guide in ipairs(guides) do
    guide.estimates, guide.routes = estimates[guide.name], routes[guide.name]
end

local function SelectedOption(branch, choices)
    if not Suite.IsReadable(choices) or type(choices) ~= "table" then return end
    local key = choices[branch.key]
    if not Suite.IsReadable(key) or type(key) ~= "string" then return end
    for _, option in ipairs(branch.options) do if option.key == key then return option end end
end

function Suite.NormalizeProfessionRoute(guide, choices)
    local result
    for _, branch in ipairs(guide.routes or {}) do
        local option = SelectedOption(branch, choices)
        if option then result = result or {}; result[branch.key] = option.key end
    end
    return result
end

function Suite.ProfessionRouteGuide(guide, choices)
    if not guide or not Suite.IsReadable(choices) or type(choices) ~= "table" then return guide end
    local recipes, labels = guide.estimates, {}
    for _, branch in ipairs(guide.routes or {}) do
        local option = SelectedOption(branch, choices)
        if option then
            local revised = {}
            for _, recipe in ipairs(recipes) do if recipe[1] < branch.first then revised[#revised + 1] = recipe end end
            for _, recipe in ipairs(option.recipes) do revised[#revised + 1] = recipe end
            for _, recipe in ipairs(recipes) do if recipe[1] >= branch.last then revised[#revised + 1] = recipe end end
            recipes = revised
            labels[#labels + 1] = option.label
        end
    end
    if #labels == 0 then return guide end
    return setmetatable({ estimates = recipes, routeLabel = table.concat(labels, " + ") }, { __index = guide })
end
