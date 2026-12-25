local _, Suite = ...
local macros = Suite.Macros

-- Adapted from the user's DrockMacroManager class packs. Register only recipes.
-- Creation, ownership and updates stay in the Suite's General macro workflow.
local function Add(class, key, name, title, help, body)
    local recipe = {
        key = key, class = class, name = "FS " .. name, english = true,
        title = class:sub(1, 1) .. class:sub(2):lower() .. " · " .. title,
        help = help, body = body,
    }
    macros.recipes[#macros.recipes + 1] = recipe
    macros.byRecipe[key] = recipe
end

Add("WARRIOR", "warriorWeaponStrike", "Weapon Strike", "Weapon & talent strike",
    "Start melee. Prefer Shield Slam with a shield, then Bloodthirst, Mortal Strike or Heroic Strike by learned spell.",
    "#showtooltip\n/startattack [harm,nodead]\n/cast [known:Shield Slam,equipped:Shields] Shield Slam; [known:Bloodthirst] Bloodthirst; [known:Mortal Strike] Mortal Strike; [known:Heroic Strike] Heroic Strike")
Add("WARRIOR", "warriorStanceStrike", "Stance Strike", "Overpower / Revenge / Slam",
    "Start melee. Battle uses Overpower, Defensive attempts Shield Block with a shield and Revenge, Berserker uses Slam.",
    "#showtooltip [stance:1] Overpower; [stance:2] Revenge; [stance:3] Slam\n/startattack [harm,nodead]\n/cast [stance:2,equipped:Shields] Shield Block\n/cast [stance:1] Overpower; [stance:2] Revenge; [stance:3] Slam")
Add("WARRIOR", "warriorClapOrWhirl", "Clap or Whirl", "Thunder Clap / Whirlwind",
    "Start melee. Use Thunder Clap in Battle or Defensive Stance and Whirlwind in Berserker Stance.",
    "#showtooltip\n/startattack [harm,nodead]\n/cast [stance:1/2] Thunder Clap; [stance:3] Whirlwind")
Add("WARRIOR", "warriorBashPummel", "Bash Pummel", "Pummel / Shield Bash",
    "Use Pummel in Berserker Stance or Shield Bash with a shield. Otherwise enter Berserker Stance and press again. Enemy mouseover takes priority.",
    "#showtooltip\n/cast [stance:3,@mouseover,harm,nodead][stance:3] Pummel; [equipped:Shields,@mouseover,harm,nodead][equipped:Shields] Shield Bash; Berserker Stance")
Add("WARRIOR", "warriorVanguardRush", "Vanguard Rush", "Vanguard Charge / Intercept",
    "Dismount and Charge outside combat, keeping Defensive Stance with Vanguard. In combat switch to Berserker for Intercept. Stance changes may need another press.",
    "#showtooltip\n/dismount\n/cast [nocombat,noknown:1310317,nostance:1] Battle Stance; [nocombat,known:1310317,stance:3] Defensive Stance; [nocombat] Charge; [combat,nostance:3] Berserker Stance; [combat] Intercept")
Add("WARRIOR", "warriorHowlOrSnare", "Howl or Snare", "Piercing Howl / Hamstring",
    "Use Piercing Howl if learned. Otherwise Hamstring an enemy mouseover or target.",
    "#showtooltip\n/cast [known:Piercing Howl] Piercing Howl; [@mouseover,harm,nodead][] Hamstring")

Add("PALADIN", "paladinLightsVigil", "Light's Vigil", "Light's Vigil",
    "If learned, cast Light's Vigil on a living friendly mouseover, then a living friendly target, then yourself.",
    "#showtooltip\n/cast [known:Light's Vigil,@mouseover,help,nodead][known:Light's Vigil,@target,help,nodead][known:Light's Vigil,@player] Light's Vigil")
Add("PALADIN", "paladinLightStrike", "Light Strike", "Holy Light / Holy Strike",
    "Heal a friendly mouseover or target. Otherwise use Holy Strike. Start melee without a friendly target if Holy Strike is unknown.",
    "#showtooltip\n/startattack [noknown:Holy Strike,nohelp]\n/cast [@mouseover,help,nodead] Holy Light; [@target,help,nodead] Holy Light; Holy Strike")
Add("PALADIN", "paladinHealOrJudge", "Heal or Judge", "Flash of Light / Judgement",
    "Heal a friendly mouseover or target with Flash of Light or Holy Light. Otherwise use Judgement.",
    "#showtooltip\n/cast [known:Flash of Light,@mouseover,help,nodead][known:Flash of Light,@target,help,nodead] Flash of Light; [@mouseover,help,nodead][@target,help,nodead] Holy Light; Judgement")
Add("PALADIN", "paladinHolyShock", "Holy Shock", "Holy Shock / Exorcism",
    "Use Holy Shock if learned, favoring friendly mouseover or target. Otherwise cast Exorcism.",
    "#showtooltip\n/cast [known:Holy Shock,@mouseover,help,nodead][known:Holy Shock,@target,help,nodead][known:Holy Shock] Holy Shock; Exorcism")
Add("PALADIN", "paladinCombatSeal", "Combat Seal", "Combat seal",
    "Prefer Seal of Fury with a shield, then Command or Righteousness according to learned spells.",
    "#showtooltip\n/cast [equipped:Shields,known:Seal of Fury] Seal of Fury; [known:Seal of Command] Seal of Command; Seal of Righteousness")
Add("PALADIN", "paladinHolyGuard", "Holy Guard", "Holy Shield / Bulwark",
    "Prefer Holy Shield with a shield, then Templar's Bulwark or Divine Protection according to learned spells.",
    "#showtooltip\n/cast [known:Holy Shield,equipped:Shields] Holy Shield; [known:Templar's Bulwark] Templar's Bulwark; Divine Protection")
Add("PALADIN", "paladinCleanse", "Cleanse", "Cleanse / Purify",
    "Cleanse a friendly mouseover, target or yourself. Use Purify until Cleanse is learned.",
    "#showtooltip\n/cast [known:Cleanse,@mouseover,help,nodead][known:Cleanse,@target,help,nodead][known:Cleanse,@player] Cleanse; [@mouseover,help,nodead][@target,help,nodead][@player] Purify")
Add("PALADIN", "paladinRedemption", "Redemption", "Redemption",
    "Resurrect a dead friendly mouseover or target.",
    "#showtooltip\n/cast [@mouseover,help,dead][@target,help,dead] Redemption")

Add("HUNTER", "hunterHawkShot", "Hawk Shot", "Summon Hawk / Arcane Shot",
    "Use Summon Hawk if known, then Arcane Shot or Auto Shot by learned spell. Hold Alt for Auto Shot.",
    "#showtooltip\n/cast [mod:alt] !Auto Shot; [known:Summon Hawk] Summon Hawk; [known:Arcane Shot] Arcane Shot; !Auto Shot")
Add("HUNTER", "hunterFeignDeath", "Feign Death", "Feign Death & pet recall",
    "Stop attacking and casting, set your pet passive, recall it and attempt Feign Death. The pet stays passive even if Feign Death fails.",
    "#showtooltip\n/stopattack\n/stopcasting\n/petpassive\n/petfollow\n/cast Feign Death")
Add("HUNTER", "hunterPetStun", "Pet Stun", "Intimidation / Counterattack",
    "With a pet, use Intimidation if known. Otherwise attempt Counterattack if learned.",
    "#showtooltip\n/cast [pet,known:Intimidation] Intimidation; [known:Counterattack] Counterattack")
Add("HUNTER", "hunterTranqShot", "Tranq Shot", "Tranquilizing Shot",
    "Use Tranquilizing Shot on a living enemy mouseover or target.",
    "#showtooltip\n/cast [@mouseover,harm,nodead][] Tranquilizing Shot")
Add("HUNTER", "hunterPetOrders", "Pet Orders", "Pet attack / follow",
    "Send your pet at a living hostile target. With a dead or non-hostile target, call it back.",
    "#showtooltip\n/petattack [harm,nodead]\n/petfollow [noharm][dead]")
Add("HUNTER", "hunterCallPet", "Call Dismiss", "Call / dismiss pet",
    "Call your pet when absent. Otherwise dismiss it.",
    "#showtooltip\n/cast [nopet] Call Pet; Dismiss Pet")

Add("ROGUE", "rogueAmbushStrike", "Ambush Strike", "Ambush / Mutilate / Hemorrhage",
    "Open with Ambush from Stealth with a dagger. Otherwise prefer Mutilate with a dagger, then Hemorrhage or Sinister Strike. Start melee only outside Stealth.",
    "#showtooltip\n/startattack [nostealth,harm,nodead]\n/cast [stealth,equipped:Daggers] Ambush; [known:Mutilate,equipped:Daggers] Mutilate; [known:Hemorrhage] Hemorrhage; Sinister Strike")
Add("ROGUE", "rogueGarroteStab", "Garrote Stab", "Garrote / Backstab",
    "Garrote from Stealth. Outside Stealth start melee and use Backstab with a dagger or Sinister Strike without one.",
    "#showtooltip\n/startattack [nostealth,harm,nodead]\n/cast [stealth] Garrote; [equipped:Daggers] Backstab; Sinister Strike")
Add("ROGUE", "rogueMarkOrCold", "Mark or Cold", "Death Mark / Cold Blood",
    "Use Death Mark if learned, otherwise Cold Blood if learned.",
    "#showtooltip\n/cast [known:Death Mark] Death Mark; [known:Cold Blood] Cold Blood")
Add("ROGUE", "rogueSapOrGouge", "Sap or Gouge", "Sap / Gouge",
    "Stop attacking. Sap from Stealth or Gouge outside it, preferring an enemy mouseover to your target.",
    "#showtooltip\n/stopattack\n/cast [stealth,@mouseover,harm,nodead][stealth] Sap; [@mouseover,harm,nodead][] Gouge")
Add("ROGUE", "rogueRogueStun", "Rogue Stun", "Cheap Shot / Kidney Shot",
    "Cheap Shot while stealthed, otherwise Kidney Shot. Kidney Shot needs combo points.",
    "#showtooltip\n/cast [stealth] Cheap Shot; Kidney Shot")
Add("ROGUE", "rogueStealth", "Stealth", "Stealth",
    "Enter Stealth without toggling it off on a second press.",
    "#showtooltip\n/cast !Stealth")

Add("PRIEST", "priestPrayerNova", "Prayer Nova", "Prayer of Healing / Holy Nova",
    "Use Prayer of Healing on a friendly mouseover or target. Otherwise use Holy Nova.",
    "#showtooltip\n/cast [@mouseover,help,nodead] Prayer of Healing; [@target,help,nodead] Prayer of Healing; Holy Nova")
Add("PRIEST", "priestQuickHeal", "Quick Heal", "Flash Heal / Lesser Heal",
    "Leave form first. Use Flash Heal if learned, otherwise Lesser Heal. Prefer a friendly mouseover, then target, then yourself.",
    "#showtooltip\n/cancelform\n/cast [known:Flash Heal,@mouseover,help,nodead][known:Flash Heal,@target,help,nodead][known:Flash Heal,@player] Flash Heal; [@mouseover,help,nodead][@target,help,nodead][@player] Lesser Heal")
Add("PRIEST", "priestHealOrFlay", "Heal or Flay", "Fast heal / Mind Flay / Smite",
    "Flash Heal or Lesser Heal a friendly mouseover or target. Otherwise channel Mind Flay or cast Smite until learned. Hold Alt to shoot.",
    "#showtooltip\n/cast [mod:alt] !Shoot; [known:Flash Heal,@mouseover,help,nodead][known:Flash Heal,@target,help,nodead] Flash Heal; [@mouseover,help,nodead][@target,help,nodead] Lesser Heal; [known:Mind Flay,nochanneling] Mind Flay; [noknown:Mind Flay] Smite")
Add("PRIEST", "priestHealOrBlast", "Heal or Blast", "Large heal / Mind Blast",
    "Use Greater Heal, Heal or Lesser Heal on a friendly mouseover or target. Otherwise cast Mind Blast.",
    "#showtooltip\n/cast [known:Greater Heal,@mouseover,help,nodead][known:Greater Heal,help,nodead] Greater Heal; [known:Heal,@mouseover,help,nodead][known:Heal,help,nodead] Heal; [@mouseover,help,nodead][help,nodead] Lesser Heal; Mind Blast")
Add("PRIEST", "priestRenewOrPain", "Renew or Pain", "Renew / Shadow Word: Pain",
    "Renew a friendly mouseover or target first. Otherwise apply Shadow Word: Pain to an enemy mouseover or target.",
    "#showtooltip\n/cast [@mouseover,help,nodead] Renew; [@target,help,nodead] Renew; [@mouseover,harm,nodead][] Shadow Word: Pain")
Add("PRIEST", "priestPenanceFire", "Penance Fire", "Penance / Holy Fire",
    "Use Penance if known, favoring a friendly mouseover or target. Otherwise cast Holy Fire.",
    "#showtooltip\n/cast [known:Penance,@mouseover,help,nodead][known:Penance,@target,help,nodead][known:Penance] Penance; Holy Fire")
Add("PRIEST", "priestDispelCure", "Dispel Cure", "Dispel Magic / Cure Disease",
    "Dispel Magic on a friendly mouseover, target or yourself. Hold Shift for Cure Disease.",
    "#showtooltip\n/cast [mod:shift,@mouseover,help,nodead] Cure Disease; [mod:shift,@target,help,nodead] Cure Disease; [mod:shift,@player] Cure Disease; [@mouseover,help,nodead] Dispel Magic; [@target,help,nodead] Dispel Magic; [@player] Dispel Magic")
Add("PRIEST", "priestResurrection", "Resurrection", "Resurrection",
    "Resurrect a dead friendly mouseover or target.",
    "#showtooltip\n/cast [@mouseover,help,dead][@target,help,dead] Resurrection")

Add("SHAMAN", "shamanWaveOrBolt", "Wave or Bolt", "Healing Wave / Lightning Bolt",
    "Heal a friendly mouseover or target. Otherwise cast Lightning Bolt.",
    "#showtooltip\n/cast [@mouseover,help,nodead] Healing Wave; [@target,help,nodead] Healing Wave; Lightning Bolt")
Add("SHAMAN", "shamanWaveStrike", "Wave Strike", "Fast heal / Stormstrike",
    "Heal a friendly mouseover or target with Lesser Healing Wave or Healing Wave. Otherwise use Stormstrike if learned.",
    "#showtooltip\n/cast [known:Lesser Healing Wave,@mouseover,help,nodead][known:Lesser Healing Wave,@target,help,nodead] Lesser Healing Wave; [@mouseover,help,nodead][@target,help,nodead] Healing Wave; [known:Stormstrike] Stormstrike")
Add("SHAMAN", "shamanTideOrFlame", "Tide or Flame", "Riptide / Flame Shock",
    "Riptide a friendly mouseover or target if learned. Otherwise cast Flame Shock.",
    "#showtooltip\n/cast [known:Riptide,@mouseover,help,nodead][known:Riptide,@target,help,nodead] Riptide; Flame Shock")
Add("SHAMAN", "shamanCureToxins", "Cure Toxins", "Cure Poison / Cure Disease",
    "Cure Poison on a friendly mouseover, target or yourself. Hold Shift for Cure Disease.",
    "#showtooltip\n/cast [mod:shift,@mouseover,help,nodead] Cure Disease; [mod:shift,@target,help,nodead] Cure Disease; [mod:shift,@player] Cure Disease; [@mouseover,help,nodead] Cure Poison; [@target,help,nodead] Cure Poison; [@player] Cure Poison")
Add("SHAMAN", "shamanWaterShield", "Water Shield", "Water / Lightning Shield",
    "Use Water Shield if learned, otherwise Lightning Shield.",
    "#showtooltip\n/cast [known:Water Shield] Water Shield; Lightning Shield")
Add("SHAMAN", "shamanWeaponImbue", "Weapon Imbue", "Weapon imbue",
    "Prefer Windfury Weapon with Stormstrike, then Flametongue Weapon or Rockbiter Weapon by learned spell.",
    "#showtooltip\n/cast [known:Stormstrike,known:Windfury Weapon] Windfury Weapon; [known:Flametongue Weapon] Flametongue Weapon; Rockbiter Weapon")

Add("MAGE", "mageBolt", "Mage Bolt", "Arcane / Fire / Frost bolt",
    "Prefer Arcane Blast with Arcane Power, Fireball with Combustion, then Frostbolt or Fireball. Hold Alt to shoot.",
    "#showtooltip\n/cast [mod:alt] !Shoot; [known:Arcane Power,known:Arcane Blast] Arcane Blast; [known:Combustion] Fireball; [known:Frostbolt] Frostbolt; Fireball")
Add("MAGE", "mageFinisher", "Mage Finisher", "Wrath / Ice Lance / Pyroblast",
    "Prefer Arcane Wrath with Arcane Power or Ice Lance with Ice Barrier, then Pyroblast or Ice Lance according to learned spells.",
    "#showtooltip\n/cast [known:Arcane Power,known:Arcane Wrath] Arcane Wrath; [known:Ice Barrier,known:Ice Lance] Ice Lance; [known:Pyroblast] Pyroblast; [known:Ice Lance] Ice Lance")
Add("MAGE", "mageIceBarrier", "Ice Barrier", "Ice Barrier / Mana Shield",
    "Use Ice Barrier if learned, otherwise Mana Shield.",
    "#showtooltip\n/cast [known:Ice Barrier] Ice Barrier; Mana Shield")
Add("MAGE", "mageIceBlock", "Ice Block", "Ice Block",
    "Stop casting and attempt Ice Block without toggling it off.",
    "#showtooltip\n/stopcasting\n/cast !Ice Block")
Add("MAGE", "mageEvocation", "Evocation", "Evocation",
    "Avoid restarting an active Evocation channel.",
    "#showtooltip\n/cast [nochanneling:Evocation] Evocation")
Add("MAGE", "mageArmor", "Mage Armor", "Mage / Ice / Frost Armor",
    "Use the first learned armor in this order — Mage, Ice, Frost.",
    "#showtooltip\n/cast [known:Mage Armor] Mage Armor; [known:Ice Armor] Ice Armor; Frost Armor")

Add("WARLOCK", "warlockFlameOrBolt", "Flame or Bolt", "Incinerate / Shadow Bolt",
    "Cast Incinerate if learned, otherwise Shadow Bolt. Hold Alt to shoot.",
    "#showtooltip\n/cast [mod:alt] !Shoot; [known:Incinerate] Incinerate; Shadow Bolt")
Add("WARLOCK", "warlockSoulFinisher", "Soul Finisher", "Shadowburn / Soul Fire",
    "Cast Shadowburn if learned, otherwise Soul Fire. Check shard requirements before use.",
    "#showtooltip\n/cast [known:Shadowburn] Shadowburn; Soul Fire")
Add("WARLOCK", "warlockWrackOrPain", "Wrack or Pain", "Wrack / Searing Pain",
    "Use Wrack outside a channel if learned, otherwise Searing Pain.",
    "#showtooltip\n/cast [known:Wrack,nochanneling] Wrack; [noknown:Wrack] Searing Pain")
Add("WARLOCK", "warlockSacrifice", "Sacrifice", "Voidwalker Sacrifice",
    "Attempt Sacrifice only with a Voidwalker. This consumes your pet.",
    "#showtooltip\n/cast [pet:Voidwalker] Sacrifice")
Add("WARLOCK", "warlockDevourMagic", "Devour Magic", "Felhunter Devour Magic",
    "With a Felhunter, use Devour Magic on a friendly mouseover, target or yourself.",
    "#showtooltip\n/cast [pet:Felhunter,@mouseover,help,nodead][pet:Felhunter,@target,help,nodead][pet:Felhunter,@player] Devour Magic")
Add("WARLOCK", "warlockDemonArmor", "Demon Armor", "Demon Armor / Demon Skin",
    "Use Demon Armor if learned, otherwise Demon Skin.",
    "#showtooltip\n/cast [known:Demon Armor] Demon Armor; Demon Skin")

Add("DRUID", "druidSwipeGrowth", "Swipe Growth", "Swipe / Wild Growth / Hurricane",
    "Bear uses Swipe. Unshifted, use Wild Growth if learned on a friendly mouseover or target. Otherwise cast Hurricane unshifted or in Moonkin Form.",
    "#showtooltip\n/cast [form:1] Swipe; [noform,known:Wild Growth,@mouseover,help,nodead][noform,known:Wild Growth,@target,help,nodead] Wild Growth; [noform][form:5] Hurricane")
Add("DRUID", "druidBiteMend", "Bite or Mend", "Ferocious Bite / Swiftmend / Maul",
    "Cat uses Ferocious Bite and Bear uses Maul. Unshifted, use Swiftmend if learned on a friendly mouseover or target.",
    "#showtooltip\n/startattack [form:1/3,nostealth]\n/cast [form:3] Ferocious Bite; [noform,known:Swiftmend,@mouseover,help,nodead][noform,known:Swiftmend,@target,help,nodead] Swiftmend; [form:1] !Maul")
Add("DRUID", "druidFeralStar", "Feral Star", "Ravage / Shred / Regrowth / Starfire",
    "In Cat Form use Ravage from stealth or Shred. Unshifted, use Regrowth on a friendly mouseover or target. Otherwise cast Starfire unshifted or in Moonkin Form.",
    "#showtooltip\n/startattack [form:1/3,nostealth]\n/cast [form:3,stealth] Ravage; [form:3] Shred; [noform,@mouseover,help,nodead][noform,@target,help,nodead] Regrowth; [noform][form:5] Starfire")
Add("DRUID", "druidFeralMoon", "Feral Moon", "Roar / Pounce / Rake / Rejuvenation / Moonfire",
    "Bear uses Demoralizing Roar. Cat uses Pounce from stealth or Rake. Unshifted, use Rejuvenation on a friendly mouseover or target. Otherwise cast Moonfire unshifted or in Moonkin Form.",
    "#showtooltip\n/startattack [form:1/3,nostealth]\n/cast [form:1] Demoralizing Roar; [form:3,stealth] Pounce; [form:3] Rake; [noform,@mouseover,help,nodead][noform,@target,help,nodead] Rejuvenation; [noform][form:5] Moonfire")
Add("DRUID", "druidFeralWrath", "Feral Wrath", "Feral / Healing Touch / Wrath",
    "Bear (1) uses Lacerate or Maul, Cat (3) uses Primal Bite or Claw. Unshifted, heal a friendly mouseover or target. Otherwise cast Wrath unshifted or in Moonkin (5).",
    "#showtooltip\n/startattack [form:1/3,nostealth]\n/cast [form:1,known:Lacerate] Lacerate; [form:1] Maul; [form:3,known:Primal Bite] Primal Bite; [form:3] Claw; [noform,@mouseover,help,nodead][noform,@target,help,nodead] Healing Touch; [noform][form:5] Wrath")
Add("DRUID", "druidBearBash", "Bear Bash", "Bear Form / Bash",
    "Enter Dire Bear or Bear Form (1), then press again to Bash an enemy mouseover or target.",
    "#showtooltip\n/cast [noform:1,known:Dire Bear Form] Dire Bear Form; [noform:1] Bear Form; [@mouseover,harm,nodead][] Bash")
Add("DRUID", "druidPoisonCurse", "Poison Curse", "Cure Poison / Remove Curse",
    "Leave form and Cure Poison on a friendly mouseover, target or yourself. Hold Shift for Remove Curse.",
    "#showtooltip\n/cancelform\n/cast [mod:shift,@mouseover,help,nodead] Remove Curse; [mod:shift,@target,help,nodead] Remove Curse; [mod:shift,@player] Remove Curse; [@mouseover,help,nodead] Cure Poison; [@target,help,nodead] Cure Poison; [@player] Cure Poison")
Add("DRUID", "druidTravelCharge", "Travel Charge", "Feral Charge / travel forms",
    "Charge in combat as Bear (1) if learned. Otherwise prefer Aquatic Form while swimming, Travel Form outdoors outside combat, then Cat Form.",
    "#showtooltip\n/cast [form:1,combat,known:Feral Charge] Feral Charge; [swimming,known:Aquatic Form] !Aquatic Form; [outdoors,nocombat,known:Travel Form] !Travel Form; [known:Cat Form] !Cat Form")
Add("DRUID", "druidGrowlCower", "Growl Cower", "Growl / Cower",
    "Use Growl in Bear Form (1) or Cower in Cat Form (3). Check your form order first.",
    "#showtooltip\n/cast [form:1] Growl; [form:3] Cower")
Add("DRUID", "druidReviveAlly", "Revive Ally", "Rebirth / Revive",
    "Leave form and resurrect a dead friendly mouseover or target. Use Rebirth in combat and Revive outside combat.",
    "#showtooltip\n/cancelform\n/cast [combat,@mouseover,help,dead][combat,@target,help,dead] Rebirth; [nocombat,@mouseover,help,dead][nocombat,@target,help,dead] Revive")
