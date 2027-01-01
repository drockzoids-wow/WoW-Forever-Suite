local _, Suite = ...
local Macros = { statuses = {}, statusErrors = {} }
Suite.Macros = Macros
table.insert(Suite.modules, Macros)
local Items = Suite.MacroItems
local Number, Text = Items.Number, Items.Text

-- DrockMacroManager 0.2.1 friendly spells. Keep auto-rank buttons independent.
local function DirectSpell(class, key, id, title, name, note)
    local cancelForm = class == "DRUID" or key == "priestRenew"
    local help = (cancelForm and "Leave form first. " or "")
        .. "Prefer a living friendly mouseover, then a living friendly target, then yourself."
    return {
        key = key, class = class, spell = id, name = "FS " .. name, cancelForm = cancelForm,
        title = class:sub(1, 1) .. class:sub(2):lower() .. " · " .. title,
        conditions = "[@mouseover,help,nodead][@target,help,nodead][@player]",
        help = note and (help .. " " .. note) or help,
    }
end

Macros.recipes = {
    { key = "food", name = "FS Food", title = "Food / Health", help = "Auto uses XP food first, then mage food while Well Fed. Your selected food takes priority. Optional combat Healthstone and healing potion." },
    { key = "water", name = "FS Drink", title = "Drink / Mana", help = "Drink outside combat: mage water, then event drinks, then regular water. Your selected drink takes priority. Optional combat mana potion." },
    { key = "bandage", name = "FS Bandage", title = "Bandage", help = "Use your strongest carried bandage with normal item targeting. Choose someone to bandage as usual; native targeting and self-cast settings apply." },
    { key = "mainhand", name = "FS Main Hand", title = "Main-hand coating", slot = 16,
        help = "Match an ordinary stone to your weapon, or choose an oil or poison. Apply outside combat." },
    { key = "offhand", name = "FS Off Hand", title = "Off-hand coating", slot = 17,
        help = "Match an ordinary stone to your weapon, or choose an oil or poison. Apply outside combat." },
    { key = "hunterMisdirection", name = "FS Misdirection", title = "Hunter · Misdirection", class = "HUNTER", spell = 34477,
        help = "Cast on a friendly focus, then a friendly target, then your pet. Requires Misdirection to be learned." },
    { key = "hunterPet", name = "FS Pet Care", title = "Hunter · Pet care", class = "HUNTER", foodChoice = true,
        help = "Revive a dead pet; Shift with no pet. Mend in combat; feed outside combat. Choose food your pet can eat." },
    { key = "hunterConcussive", name = "FS Concussive", title = "Hunter · Concussive Shot", class = "HUNTER", spell = 5116,
        conditions = "[@mouseover,harm,nodead][harm,nodead]",
        help = "Slow a living enemy mouseover, otherwise your enemy target, without changing targets." },
    { key = "hunterAutoShot", name = "FS Auto Shot", title = "Hunter · Auto Shot", class = "HUNTER", spell = 75, nonToggle = true,
        conditions = "[harm,nodead]",
        help = "Start Auto Shot on your living enemy target. Repeated presses do not deliberately toggle shooting off; ranged weapon and range rules apply." },
    { key = "hunterMark", name = "FS Mark Pet", title = "Hunter · Hunter's Mark & pet", class = "HUNTER", spell = 1130, petattack = true,
        conditions = "[harm,nodead]",
        help = "Leveling / pull: send your pet at your living enemy target, then attempt Hunter's Mark. The pet attacks even if marking fails; this begins a pull. Requires an active pet for the pet command." },
    { key = "hunterRaptor", name = "FS Raptor Strike", title = "Hunter · Raptor Strike & attack", class = "HUNTER", spell = 2973, startattack = true,
        conditions = "[harm,nodead]",
        help = "Leveling / melee: attempt Raptor Strike and start melee attacks against your living enemy target. Native melee weapon, range and resource rules apply." },
    { key = "hunterWingClip", name = "FS Wing Clip", title = "Hunter · Wing Clip", class = "HUNTER", spell = 2974,
        conditions = "[@mouseover,harm,nodead][harm,nodead]",
        help = "PvP / kiting: slow a living enemy mouseover, otherwise your enemy target. Requires melee range; does not change your selected target." },
    { key = "druidProwl", name = "FS Prowl", title = "Druid · Prowl", class = "DRUID",
        body = "#showtooltip prowl\n/cast [noform:2] !cat form\n/cast [form:2] prowl",
        help = "Enter Cat Form when outside form 2, then attempt Prowl in form 2. Uses English spell names; native form, combat and cooldown rules apply." },
    DirectSpell("DRUID", "druidInnervate", 29166, "Innervate", "Innervate"),
    { key = "druidRebirth", name = "FS Rebirth", title = "Druid · Rebirth", class = "DRUID", spell = 20484,
        conditions = "[@mouseover,help,dead][help,dead]",
        help = "Battle-resurrect a dead friendly mouseover, otherwise your dead friendly target. Reagents and form rules still apply." },
    DirectSpell("DRUID", "druidRejuvenation", 774, "Rejuvenation", "Rejuvenation"),
    { key = "druidRoots", name = "FS Roots", title = "Druid · Entangling Roots", class = "DRUID", spell = 339,
        conditions = "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]",
        help = "Root a living enemy focus, then enemy mouseover, then enemy target. Damage and native creature/location rules can limit the root; no form is cancelled." },
    DirectSpell("DRUID", "druidTouch", 5185, "Healing Touch", "Healing Touch"),
    DirectSpell("DRUID", "druidMark", 1126, "Mark of the Wild", "Mark Wild"),
    DirectSpell("DRUID", "druidThorns", 467, "Thorns", "Thorns"),
    { key = "druidHibernate", name = "FS Hibernate", title = "Druid · Hibernate", class = "DRUID", spell = 2637, stopattack = true,
        conditions = "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]",
        help = "PvP / control: stop auto-attacking and Hibernate a living enemy focus, then enemy mouseover, then enemy target. Requires an eligible Beast or Dragonkin; damage can break it. No form is cancelled." },
    { key = "mageCounterspell", name = "FS Counterspell", title = "Mage · Counterspell", class = "MAGE", spell = 2139, stopcasting = true,
        conditions = "[@mouseover,harm,nodead][harm,nodead]",
        help = "Stop your current cast and interrupt a living enemy mouseover, otherwise your enemy target." },
    { key = "magePolymorph", name = "FS Polymorph", title = "Mage · Polymorph", class = "MAGE", spell = 118,
        conditions = "[@mouseover,harm,nodead][harm,nodead]",
        help = "Polymorph a living enemy mouseover, otherwise your enemy target, without changing your selected target. Creature restrictions apply." },
    { key = "mageBlink", name = "FS Blink", title = "Mage · Blink", class = "MAGE", spell = 1953, stopcasting = true,
        conditions = "[@player]",
        help = "Stop your current cast and attempt Blink immediately. Terrain, cooldown and native movement restrictions still apply." },
    DirectSpell("MAGE", "mageCurse", 475, "Remove Lesser Curse", "Remove Curse"),
    DirectSpell("MAGE", "mageIntellect", 1459, "Arcane Intellect", "Intellect"),
    { key = "mageMissiles", name = "FS Missiles", title = "Mage · Arcane Missiles", class = "MAGE", spell = 5143,
        conditions = "[nochanneling,harm,nodead]",
        help = "Leveling: channel Arcane Missiles at your living enemy target without restarting any channel already in progress. Repeated presses wait until that channel ends." },
    { key = "mageNova", name = "FS Frost Nova", title = "Mage · Frost Nova", class = "MAGE", spell = 122, stopcasting = true,
        conditions = "[@player]",
        help = "PvP / escape: stop your current cast and attempt Frost Nova around yourself, even without an enemy selected. This does not automatically Blink or choose a destination." },
    { key = "paladinJustice", name = "FS Justice", title = "Paladin · Hammer of Justice", class = "PALADIN", spell = 853, stopcasting = true,
        conditions = "[harm,nodead]",
        help = "Stop your current cast and stun your living enemy target immediately. Range and immunity rules still apply." },
    DirectSpell("PALADIN", "paladinFreedom", 1044, "Blessing of Freedom", "Freedom"),
    DirectSpell("PALADIN", "paladinFlash", 19750, "Flash of Light", "Flash Light"),
    DirectSpell("PALADIN", "paladinProtection", 1022, "Blessing of Protection", "Protection", "Can prevent physical attacks and cause Forbearance."),
    DirectSpell("PALADIN", "paladinMight", 19740, "Blessing of Might", "Might"),
    DirectSpell("PALADIN", "paladinSacrifice", 6940, "Blessing of Sacrifice", "Bless Sac", "Requires another eligible ally."),
    DirectSpell("PALADIN", "paladinWisdom", 19742, "Blessing of Wisdom", "Wisdom"),
    DirectSpell("PALADIN", "paladinKings", 20217, "Blessing of Kings", "Kings"),
    DirectSpell("PALADIN", "paladinHolyLight", 635, "Holy Light", "Holy Light"),
    DirectSpell("PALADIN", "paladinHands", 633, "Lay on Hands", "Lay on Hands"),
    { key = "paladinRepentance", name = "FS Repentance", title = "Paladin · Repentance", class = "PALADIN", spell = 20066,
        conditions = "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]",
        help = "PvP / control: Repentance a living enemy focus, then enemy mouseover, then enemy target. Requires the learned talent and an eligible creature type; damage can break it." },
    DirectSpell("PRIEST", "priestShield", 17, "Power Word: Shield", "Shield", "Weakened Soul still applies."),
    DirectSpell("PRIEST", "priestInfusion", 10060, "Power Infusion", "Power Infuse"),
    DirectSpell("PRIEST", "priestLevitate", 1706, "Levitate", "Levitate"),
    DirectSpell("PRIEST", "priestFearWard", 6346, "Fear Ward", "Fear Ward"),
    DirectSpell("PRIEST", "priestFortitude", 1243, "Power Word: Fortitude", "Fortitude"),
    DirectSpell("PRIEST", "priestSpirit", 14752, "Divine Spirit", "Divine Spirit"),
    DirectSpell("PRIEST", "priestShadowProtection", 976, "Shadow Protection", "Shadow Prot"),
    { key = "priestDispel", name = "FS Dispel", title = "Priest · Dispel Magic", class = "PRIEST", spell = 527,
        conditions = "[@mouseover,help,nodead][@mouseover,harm,nodead][help,nodead][harm,nodead][@player]",
        help = "Dispel a living friendly or enemy mouseover, then your living target, otherwise yourself. The spell decides which magic can be removed." },
    { key = "priestFlash", name = "FS Flash Heal", title = "Priest · Flash Heal", class = "PRIEST", spell = 2061,
        conditions = "[@mouseover,help,nodead][help,nodead][@player]",
        help = "Heal a living friendly mouseover, then friendly target, otherwise yourself, while keeping your selected target." },
    { key = "priestShackle", name = "FS Shackle", title = "Priest · Shackle Undead", class = "PRIEST", spell = 9484,
        conditions = "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]",
        help = "Shackle a living enemy focus, then enemy mouseover, then enemy target. Requires an eligible undead enemy; damage can break the effect." },
    DirectSpell("PRIEST", "priestRenew", 139, "Renew", "Renew"),
    DirectSpell("PRIEST", "priestMending", 401859, "Prayer of Mending", "Mending"),
    { key = "priestPain", name = "FS Shadow Pain", title = "Priest · Shadow Word: Pain", class = "PRIEST", spell = 589,
        conditions = "[@mouseover,harm,nodead][harm,nodead]",
        help = "Leveling / multidot: apply Shadow Word: Pain to a living enemy mouseover, otherwise your enemy target. Keep your selected target; each press attempts one cast." },
    { key = "priestScream", name = "FS Scream", title = "Priest · Psychic Scream", class = "PRIEST", spell = 8122, stopcasting = true,
        conditions = "[@player]",
        help = "PvP / escape: stop your current cast and attempt Psychic Scream around yourself, even with no enemy selected. Fleeing enemies can pull additional enemies." },
    { key = "rogueKick", name = "FS Kick", title = "Rogue · Kick", class = "ROGUE", spell = 1766,
        conditions = "[@mouseover,harm,nodead][harm,nodead]",
        help = "Interrupt a living enemy mouseover, otherwise your enemy target. Your selected target stays unchanged; melee range is required." },
    { key = "rogueBlind", name = "FS Blind", title = "Rogue · Blind", class = "ROGUE", spell = 2094,
        conditions = "[@mouseover,harm,nodead][harm,nodead]",
        help = "Blind a living enemy mouseover, otherwise your enemy target, without changing your selected target. Native reagent rules apply." },
    { key = "rogueSap", name = "FS Sap", title = "Rogue · Sap", class = "ROGUE", spell = 677,
        conditions = "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]",
        help = "Sap a living enemy focus, then enemy mouseover, then enemy target. Does not enter Stealth; native stealth, combat and creature restrictions apply." },
    { key = "rogueVanish", name = "FS Vanish", title = "Rogue · Vanish", class = "ROGUE", spell = 1856, stopattack = true,
        conditions = "[@player]",
        help = "Stop auto-attacking before attempting Vanish. Native reagents and cooldowns still apply; incoming damage may reveal you." },
    { key = "rogueSinister", name = "FS Sinister", title = "Rogue · Sinister Strike & attack", class = "ROGUE", spell = 1752, startattack = true, attackConditions = "[nostealth,harm,nodead]",
        conditions = "[nostealth,harm,nodead]",
        help = "Leveling: outside Stealth, attempt Sinister Strike and start melee on your living enemy target. In Stealth neither command runs, preserving your opener." },
    { key = "rogueEviscerate", name = "FS Eviscerate", title = "Rogue · Eviscerate & attack", class = "ROGUE", spell = 2098, startattack = true,
        conditions = "[harm,nodead]",
        help = "Leveling / finisher: attempt Eviscerate and start melee on your living enemy target. You must supply the required combo points and Energy; the macro does not choose a finisher for you." },
    { key = "rogueGouge", name = "FS Gouge", title = "Rogue · Gouge", class = "ROGUE", spell = 1776, stopattack = true,
        conditions = "[@mouseover,harm,nodead][harm,nodead]",
        help = "PvP / control: stop auto-attacking and Gouge a living enemy mouseover, otherwise your enemy target. Native facing and melee-range rules apply; damage can break it." },
    { key = "shamanShock", name = "FS Earth Shock", title = "Shaman · Earth Shock", class = "SHAMAN", spell = 8042, stopcasting = true,
        conditions = "[@mouseover,harm,nodead][harm,nodead]",
        help = "Stop your current cast and Earth Shock a living enemy mouseover, otherwise your enemy target. Uses the highest learned rank." },
    DirectSpell("SHAMAN", "shamanChainHeal", 1064, "Chain Heal", "Chain Heal"),
    DirectSpell("SHAMAN", "shamanWave", 331, "Healing Wave", "Healing Wave"),
    DirectSpell("SHAMAN", "shamanRiptide", 408521, "Riptide", "Riptide"),
    { key = "shamanPurge", name = "FS Purge", title = "Shaman · Purge", class = "SHAMAN", spell = 370,
        conditions = "[@mouseover,harm,nodead][@focus,harm,nodead][harm,nodead]",
        help = "Purge a living enemy mouseover, then enemy focus, then enemy target. Only effects permitted by the native spell can be removed." },
    { key = "shamanBolt", name = "FS Lightning", title = "Shaman · Lightning Bolt", class = "SHAMAN", spell = 403,
        conditions = "[nochanneling,harm,nodead]",
        help = "Leveling: cast Lightning Bolt on your living enemy target while preserving any channel already in progress. Uses your highest learned rank." },
    { key = "shamanShield", name = "FS Lightning Sh", title = "Shaman · Lightning Shield", class = "SHAMAN", spell = 324,
        conditions = "[@player]",
        help = "Leveling: apply Lightning Shield to yourself without changing your target. Repeated presses can refresh it and spend mana; native shield replacement rules apply." },
    { key = "shamanFrostShock", name = "FS Frost Shock", title = "Shaman · Frost Shock", class = "SHAMAN", spell = 8056,
        conditions = "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]",
        help = "PvP / kiting: slow a living enemy focus, then enemy mouseover, then enemy target. Shares native shock cooldown restrictions; this does not interrupt as Earth Shock does." },
    { key = "warlockRecall", name = "FS Pet Recall", title = "Warlock · Pet recall", class = "WARLOCK", body = "/petpassive\n/petfollow",
        help = "Put your pet on Passive and call it back to follow you. It stays Passive afterward; choose its next attack or stance yourself." },
    { key = "warlockDrain", name = "FS Drain Life", title = "Warlock · Drain Life", class = "WARLOCK", spell = 689,
        conditions = "[nochanneling,harm,nodead]",
        help = "Drain Life from your living enemy target without restarting an active channel. This preserves any channel already in progress." },
    { key = "warlockFear", name = "FS Fear", title = "Warlock · Fear", class = "WARLOCK", spell = 5782,
        conditions = "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]",
        help = "Fear a living enemy focus, then enemy mouseover, then enemy target. Feared enemies can run into additional enemies." },
    { key = "warlockBanish", name = "FS Banish", title = "Warlock · Banish", class = "WARLOCK", spell = 710,
        conditions = "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]",
        help = "Banish a living enemy focus, then enemy mouseover, then enemy target. Only native eligible creature types can be banished." },
    { key = "warlockCorruption", name = "FS Corruption", title = "Warlock · Corruption", class = "WARLOCK", spell = 172,
        conditions = "[@mouseover,harm,nodead][harm,nodead]",
        help = "Leveling / multidot: apply Corruption to a living enemy mouseover, otherwise your enemy target. Each press attempts one cast without changing your selected target." },
    { key = "warlockSoul", name = "FS Drain Soul", title = "Warlock · Drain Soul", class = "WARLOCK", spell = 1120,
        conditions = "[nochanneling,harm,nodead]",
        help = "Leveling / shards: channel your highest learned Drain Soul on your living enemy target, preserving any active channel. Native kill, inventory and shard requirements decide the result." },
    { key = "warlockSpellLock", name = "FS Spell Lock", title = "Warlock · Spell Lock", class = "WARLOCK", spell = 19647,
        conditions = "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]",
        help = "PvP / interrupt: have your Felhunter Spell Lock a living enemy focus, then enemy mouseover, then enemy target. Requires the active pet to know the ability; does not summon or switch pets." },
    { key = "warriorCharge", name = "FS Charge", title = "Warrior · Charge / Intercept", class = "WARRIOR",
        body = "#showtooltip\n/cast [stance:1/2,combat]Berserker Stance\n/cast [stance:3,combat]Intercept\n/cast [stance:2/3,nocombat]Battle Stance\n/cast [stance:1,nocombat]Charge",
        help = "Switch to Battle Stance outside combat for Charge, or Berserker Stance in combat for Intercept. Intercept is attempted only in combat. Uses English spell names; stance changes may require another press. Native range, Rage and cooldown rules apply." },
    { key = "warriorInterrupt", name = "FS Interrupt", title = "Warrior · Stance interrupt", class = "WARRIOR",
        body = "#showtooltip [stance:1/3] Pummel;[stance:2]Shield Bash\n/cast [stance:1]Berserker Stance\n/cast [stance:2]Shield Bash\n/cast [stance:3]Pummel",
        help = "From Battle Stance, switch to Berserker Stance for Pummel; in Defensive Stance, use Shield Bash. Uses English spell names; stance changes may require another press. Shield Bash requires a shield. Native Rage, range and cooldown rules apply." },
    { key = "warriorOverpower", name = "FS Overpower", title = "Warrior · Overpower", class = "WARRIOR",
        body = "#showtooltip Overpower\n/cast [stance:2] Battle Stance\n/cast [stance:1] Overpower",
        help = "Switch from Defensive Stance to Battle Stance, then attempt Overpower. Does not switch from Berserker Stance. Uses English spell names; stance changes may require another press. Requires the native Overpower opportunity and enough Rage." },
    { key = "warriorStrike", name = "FS Heroic Strike", title = "Warrior · Heroic Strike & attack", class = "WARRIOR", spell = 78, nonToggle = true, startattack = true,
        conditions = "[harm,nodead]",
        help = "Queue Heroic Strike and start melee attacks against your living enemy target. Repeated presses do not deliberately unqueue it. Costs Rage." },
    { key = "warriorTaunt", name = "FS Taunt", title = "Warrior · Taunt", class = "WARRIOR", spell = 355,
        conditions = "[@mouseover,harm,nodead][harm,nodead]",
        help = "Taunt a living enemy mouseover, otherwise your enemy target. This does not change your stance; native stance requirements apply." },
    { key = "warriorPummel", name = "FS Pummel", title = "Warrior · Pummel", class = "WARRIOR", spell = 6552, stopcasting = true,
        conditions = "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]",
        help = "Stop your current cast and Pummel a living enemy focus, then enemy mouseover, then enemy target. Does not change stance; native stance and melee-range rules apply." },
    { key = "warriorSunder", name = "FS Sunder", title = "Warrior · Sunder Armor & attack", class = "WARRIOR", spell = 7386, startattack = true,
        conditions = "[harm,nodead]",
        help = "Sunder Armor and start melee attacks against your living enemy target. Does not choose a new target or change your stance; native Rage rules apply." },
    { key = "warriorRend", name = "FS Rend", title = "Warrior · Rend & attack", class = "WARRIOR", spell = 772, startattack = true,
        conditions = "[harm,nodead]",
        help = "Leveling: attempt Rend and start melee against your living enemy target. Does not change stance; native stance and Rage requirements apply." },
    { key = "warriorHamstring", name = "FS Hamstring", title = "Warrior · Hamstring & attack", class = "WARRIOR", spell = 1715, startattack = true,
        conditions = "[harm,nodead]",
        help = "Leveling / PvP: attempt Hamstring and start melee against your living enemy target to slow a runner. Does not change stance; native stance and Rage rules apply." },
    { key = "warriorDisarm", name = "FS Disarm", title = "Warrior · Disarm", class = "WARRIOR", spell = 676,
        conditions = "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]",
        help = "PvP / defense: Disarm a living enemy focus, then enemy mouseover, then enemy target. Does not change stance; native stance, Rage, weapon and immunity rules apply." },
}
-- Separate recipes keep existing ordinary /cast macros and action slots intact.
local function RankedBuff(class, id, name, title)
    Macros.recipes[#Macros.recipes+1] = {
        key = "rankBuff" .. id, class = class, spell = id, name = "FS Auto " .. name,
        title = "Auto rank · " .. title, click = "WoWForeverSuiteBuff" .. id,
        help = "Buff a living friendly mouseover, then a friendly target. Outside combat, choose the highest learned rank their level allows. In combat, use the normal highest rank.",
    }
end
RankedBuff("DRUID", 1126, "Mark", "Mark of the Wild")
RankedBuff("DRUID", 467, "Thorns", "Thorns")
RankedBuff("MAGE", 1459, "Int", "Arcane Intellect")
RankedBuff("PALADIN", 19740, "Might", "Blessing of Might")
RankedBuff("PALADIN", 19742, "Wisdom", "Blessing of Wisdom")
RankedBuff("PALADIN", 19977, "Light", "Blessing of Light")
RankedBuff("PRIEST", 1243, "Fort", "Power Word: Fortitude")
RankedBuff("PRIEST", 14752, "Spirit", "Divine Spirit")
RankedBuff("PRIEST", 976, "Shadow", "Shadow Protection")

Macros.byRecipe = { item = { key = "item", title = "Item macro", help = "Use the item you choose. The item keeps its normal targeting and confirmation prompts." } }
for _, recipe in ipairs(Macros.recipes) do Macros.byRecipe[recipe.key] = recipe end

function Macros:VisibleCapacity()
    local shared, largest, classes = 0, 0, {}
    for _, recipe in ipairs(self.recipes) do
        if recipe.class then classes[recipe.class] = (classes[recipe.class] or 0) + 1
        else shared = shared + 1 end
    end
    for _, count in pairs(classes) do largest = math.max(largest, count) end
    return shared + largest + 10
end

function Macros:PlayerClass()
    if type(UnitClass) ~= "function" then return end
    local ok, _, class = pcall(UnitClass, "player")
    if ok and Text(class) and #class <= 32 then return class end
end
function Macros:Applicable(entry)
    local recipe = self.byRecipe[entry.recipe]
    return recipe and (not recipe.class or self:PlayerClass() == recipe.class) or false
end
function Macros:Entries()
    self:EnsureClassRecipes()
    local entries = {}
    for _, entry in ipairs(Suite.macroDB.entries) do
        if self:Applicable(entry) then entries[#entries + 1] = entry end
    end
    return entries
end
function Macros:EnsureClassRecipes()
    if InCombatLockdown() or not Suite.macroDB then return end
    local class, existing = self:PlayerClass(), {}
    for _, entry in ipairs(Suite.macroDB.entries) do existing[entry.recipe] = true end
    for _, recipe in ipairs(self.recipes) do
        if recipe.class and recipe.class == class and not existing[recipe.key] then
            local position = #Suite.macroDB.entries + 1
            for index, entry in ipairs(Suite.macroDB.entries) do
                if entry.recipe == "item" then position = index; break end
            end
            table.insert(Suite.macroDB.entries, position, { recipe = recipe.key, name = recipe.name, created = false, combat = false })
        end
    end
end
local function ItemCount(entries)
    local count = 0
    for _, entry in ipairs(entries) do if entry.recipe == "item" then count = count + 1 end end
    return count
end
local function SpellName(id)
    if not C_Spell or type(C_Spell.GetSpellInfo) ~= "function" then return end
    local ok, info = pcall(C_Spell.GetSpellInfo, id)
    if not ok or not Suite.IsReadable(info) or type(info) ~= "table" then return end
    local name = info.name
    if Text(name) and #name > 0 and #name <= 100 and not name:find("[%c|;]") then return name end
end

local function ReadResult(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and Suite.IsReadable(value) then return value end
end

-- Only recognize the same targeting order as BuffCast. Leave explicit
-- ranks, extra commands and alternative conditions to the native macro.
function Macros:BuffMacro(body, names)
    local cast = body:gsub("\r\n", "\n"):match("^%s*(.-)%s*$")
    cast = cast:gsub("^#showtooltip[^\n]*\n", "")
    local cancel
    cast, cancel = cast:gsub("^/cancelform\n", "")
    local options, name = cast:match("^/cast%s+(%[.-%])%s+([^\n]+)$")
    if not options then return end
    options = options:gsub("%[@target,help,nodead%]", "[help,nodead]")
    local standard = "[@mouseover,help,nodead][help,nodead]"
    if options ~= standard and options ~= standard .. "[@player]" then return end
    return names[name], cancel == 1
end

function Macros:BuffSpellName(id)
    return SpellName(id)
end

function Macros:BuffCast(root)
    if InCombatLockdown() then return end
    local unit = ReadResult(SecureCmdOptionParse, "[@mouseover,help,nodead] mouseover; [@target,help,nodead] target")
    if unit ~= "mouseover" and unit ~= "target" then return end
    local level = ReadResult(UnitLevel, unit)
    if not Number(level) or level < 1 or level % 1 ~= 0 then return end
    return self:HighestBuffRank(root, level + 10), unit
end

function Macros:HighestBuffRank(root, maxLevel)
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    if not Number(bank) or not C_SpellBook then return end
    local ranks, series = Suite.MissingBuffs:RankIndex()
    local base = ranks[root]
    if not base then return end
    local best
    for id in pairs(series[base.series]) do
        local row = ranks[id]
        if row.rank and (not maxLevel or row.level <= maxLevel) and (not best or row.rank > ranks[best].rank)
            and ReadResult(C_SpellBook.IsSpellKnown, id, bank) == true then best = id end
    end
    return best
end

local function PrepareBuff(button, mouseButton)
    if InCombatLockdown() then return end
    button:SetAttribute("type1", nil)
    if mouseButton ~= "LeftButton" then return end
    local best, unit = Macros:BuffCast(button.buffRoot)
    if not best then return end
    button:SetAttribute("unit", unit)
    button:SetAttribute("spell1", best)
    button:SetAttribute("type1", "spell")
end

-- Named secure buttons are the /click endpoints for General macros, including
-- after reload with macro updates disabled. No native action button is changed.
function Macros:PrepareBuffButtons()
    if InCombatLockdown() then return end
    local class = self:PlayerClass()
    for _, recipe in ipairs(self.recipes) do
        if recipe.click and recipe.class == class and not recipe.button then
            local button = CreateFrame("Button", recipe.click, UIParent, "SecureActionButtonTemplate")
            button.buffRoot = recipe.spell
            button:RegisterForClicks("LeftButtonUp")
            button:SetAttribute("useOnKeyDown", false)
            button:SetScript("PreClick", PrepareBuff)
            button:SetScript("PostClick", function(self)
                if not InCombatLockdown() then self:SetAttribute("type1", nil) end
            end)
            button:Hide()
            recipe.button = button
        end
    end
end

local function ValidBody(value) return Text(value) and #value > 0 and #value <= 255 and not value:find("%z") end
local function ValidName(value) return Text(value) and #value > 0 and #value <= 16 and not value:find('[%c|";]') end
local function ItemID(value) return Number(value) and value > 0 and value % 1 == 0 and value <= 10000000 end
local function Serial(value) return Number(value) and value >= 1 and value <= 9999 and value % 1 == 0 end
local function ItemSerial(name)
    if not Text(name) then return nil end
    local serial = tonumber(name:match("^FS Item (%d+)$"))
    return Serial(serial) and name == "FS Item " .. serial and serial or nil
end
local function Lines(value) return (value:gsub("\r\n", "\n"):gsub("\n+$", "")) end
local function SameBody(first, second)
    if not Text(first) or not Text(second) then return false end
    return Lines(first) == Lines(second)
end
local function SharedItem(body)
    if not Text(body) then return nil end
    local tooltip, action = Lines(body):match("^#showtooltip item:(%d+)\n/use item:(%d+)$")
    local id = tonumber(action)
    return tooltip == action and ItemID(id) and id or nil
end

function Macros:Initialize(saved)
    saved = type(saved) == "table" and saved or {}
    local previous = type(saved.entries) == "table" and saved.entries or {}
    local entries, fixed, serials, ignoredItems = {}, {}, {}, {}
    for serial, ignored in pairs(type(saved.ignoredItems) == "table" and saved.ignoredItems or {}) do
        if Serial(serial) and Suite.IsReadable(ignored) and ignored == true then ignoredItems[serial] = true end
    end
    local function Settings(record, recipe, name, serial)
        local id = record.item
        return { recipe = recipe, name = name, serial = serial, created = record.created == true,
            combat = record.combat == true, item = ItemID(id) and id or nil }
    end
    for _, record in ipairs(previous) do
        if type(record) == "table" and self.byRecipe[record.recipe] then
            if record.recipe ~= "item" then fixed[record.recipe] = record
            elseif Serial(record.serial) and not ignoredItems[record.serial] and not serials[record.serial] and #entries < 10 then
                serials[record.serial] = true
                entries[#entries + 1] = Settings(record, "item", "FS Item " .. record.serial, record.serial)
            end
        end
    end
    local custom = entries
    entries = {}
    local class = self:PlayerClass()
    for _, recipe in ipairs(self.recipes) do
        if not recipe.class or recipe.class == class or fixed[recipe.key] then
            entries[#entries + 1] = Settings(fixed[recipe.key] or {}, recipe.key, recipe.name)
        end
    end
    for _, record in ipairs(custom) do entries[#entries + 1] = record end
    local nextSerial = 1
    for serial in pairs(serials) do nextSerial = math.max(nextSerial, serial + 1) end
    for serial in pairs(ignoredItems) do nextSerial = math.max(nextSerial, serial + 1) end
    if Number(saved.nextSerial) and saved.nextSerial % 1 == 0 then nextSerial = math.max(nextSerial, math.min(10000, saved.nextSerial)) end
    Suite.macroDB = { schema = 2, entries = entries, nextSerial = nextSerial, ignoredItems = ignoredItems }
    local ownership = {}
    for name, body in pairs(Suite.db.macroOwnership) do
        if ValidName(name) and ValidBody(body) then
            ownership[name] = body
            local serial = ItemSerial(name)
            if serial then Suite.macroDB.nextSerial = math.max(Suite.macroDB.nextSerial, serial + 1) end
        end
    end
    Suite.db.macroOwnership = ownership
    self:SyncGeneral()
    return Suite.macroDB
end

function Macros:AddItem()
    local db = Suite.macroDB
    if InCombatLockdown() then return nil, "Add item macros after combat." end
    self:SyncGeneral()
    if ItemCount(db.entries) >= 10 or db.nextSerial > 9999 then return nil, "Up to ten item macros can be kept here." end
    local serial = db.nextSerial
    db.nextSerial = serial + 1
    local entry = { recipe = "item", serial = serial, name = "FS Item " .. serial, created = false, combat = false }
    db.entries[#db.entries + 1] = entry
    return entry
end

function Macros:RemoveItem(entry)
    if InCombatLockdown() or entry.recipe ~= "item" then return false end
    for index, record in ipairs(Suite.macroDB.entries) do
        if record == entry then
            table.remove(Suite.macroDB.entries, index)
            Suite.macroDB.ignoredItems[entry.serial] = true
            self.statuses[entry] = nil
            self.statusErrors[entry] = nil
            return true -- Removing a choice never deletes or changes its game macro.
        end
    end
    return false
end

-- Automatic food selection already requires English item descriptions.
-- Read only the public player buff outside combat, never cache it on bag data.
local function WellFed()
    if InCombatLockdown() then return end
    local secret = C_Secrets and C_Secrets.ShouldSpellAuraBeSecret
    if secret and ReadResult(secret, "Well Fed") ~= false then return end
    local lookup = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
    if type(lookup) ~= "function" then return end
    local ok, aura = pcall(lookup, "player", "Well Fed", "HELPFUL")
    if ok and Suite.IsReadable(aura) then return type(aura) == "table" end
end

local function FoodAuraChanged(_, event, unit)
    local entry = Macros.watchedFood
    if not entry or entry.item or InCombatLockdown() then return end
    if event == "UNIT_AURA" and (not Text(unit) or unit ~= "player") then return end
    local fed = WellFed()
    if fed == nil or fed == Macros.wellFed then return end
    Macros.wellFed = fed
    if entry.created and Macros:TrackItemCheck(entry) then
        Macros:QueueUsed(0.15)
    elseif Macros.visible then Macros:Notify() end
end

local function WatchFood(entry)
    if not entry then
        if Macros.watchedFood then Macros.foodEvents:UnregisterAllEvents() end
        Macros.watchedFood, Macros.wellFed = nil, nil
        return
    end
    if not Macros.foodEvents then
        Macros.foodEvents = CreateFrame("Frame")
        Macros.foodEvents:SetScript("OnEvent", FoodAuraChanged)
    end
    if not Macros.watchedFood then
        local events = Macros.foodEvents
        if events.RegisterUnitEvent then events:RegisterUnitEvent("UNIT_AURA", "player")
        else events:RegisterEvent("UNIT_AURA") end
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
    Macros.watchedFood, Macros.wellFed = entry, WellFed()
    return Macros.wellFed
end

function Macros:Generate(entry, snapshot, currentItem)
    if InCombatLockdown() then return nil, "Macro changes wait until combat ends.", true end
    local recipe = self.byRecipe[entry.recipe]
    if not self:Applicable(entry) then return nil, "This recipe is for another class.", true end
    if recipe.body then
        if recipe.english then
            local locale = GetLocale and GetLocale()
            if not Text(locale) or (locale ~= "enUS" and locale ~= "enGB") then
                return nil, "This recipe uses English spell names. Existing text is kept.", true
            end
        end
        if not ValidBody(recipe.body) then return nil, "This recipe exceeds the game's macro text limit.", true end
        return recipe.body, recipe.help, false, true
    end
    if recipe.spell then
        local spell = SpellName(recipe.spell)
        if not spell then return nil, "Spell information is unavailable in this client.", true end
        local conditions = recipe.conditions or "[@focus,help][@target,help][@pet,exists]"
        local body = "#showtooltip " .. spell
        if recipe.click then
            self:PrepareBuffButtons()
            body = body .. "\n/click [nocombat] " .. recipe.click
                .. "\n/cast [combat,@mouseover,help,nodead][combat,@target,help,nodead] " .. spell
            if not ValidBody(body) then return nil, "This spell name exceeds the game's macro text limit.", true end
            return body, recipe.help, false, true
        end
        if recipe.cancelForm then body = body .. "\n/cancelform" end
        if recipe.stopcasting then body = body .. "\n/stopcasting" end
        if recipe.stopattack then body = body .. "\n/stopattack" end
        if recipe.petattack then body = body .. "\n/petattack " .. conditions end
        body = body .. "\n/cast " .. conditions .. " " .. (recipe.nonToggle and "!" or "") .. spell
        if recipe.startattack then body = body .. "\n/startattack " .. (recipe.attackConditions or "[harm,nodead]") end
        if not ValidBody(body) then return nil, "This spell name exceeds the game's macro text limit.", true end
        return body, recipe.conditions and (recipe.help .. " Requires the learned spell; native restrictions still apply.")
            or "Friendly focus → friendly target → pet. Requires the learned spell.", false, true
    end
    if snapshot.incomplete then return nil, "Bag data is loading or unavailable. Existing text is kept.", true end
    if recipe.foodChoice then
        if not ItemID(entry.item) then return nil, "Choose food from your bags that your pet eats.", true end
        if snapshot.carriedIncomplete then return nil, "Carried item names are loading. Existing text is kept.", true end
        local revive, mend, feed = SpellName(982), SpellName(136), SpellName(6991)
        if not revive or not mend or not feed then return nil, "Pet spell information is unavailable in this client.", true end
        local food = snapshot.carriedByID and snapshot.carriedByID[entry.item]
        if not food then
            local choices, problem = Items:PetFoodChoices(snapshot)
            food = choices[1]
            if not food and #(snapshot.carried or {}) > 0 and problem ~= "No carried food matches your active pet." then
                return nil, problem, true
            end
        end
        if not food then
            return "#showtooltip\n/cast [@pet,dead][nopet,mod:shift] " .. revive
                .. "\n/cast [combat,@pet,exists,nodead] " .. mend,
                "Chosen food is not carried. No suitable carried pet food; feeding is paused until restocked.", false, true
        end
        local foodName = food and food.name
        if not Text(foodName) or #foodName == 0 or #foodName > 128 or foodName:find("[%c|;%[%]]") then
            return nil, "Food name is loading or unavailable. Existing text is kept.", true
        end
        local body = "#showtooltip\n/cast [@pet,dead][nopet,mod:shift] " .. revive
            .. "\n/cast [combat,@pet,exists,nodead] " .. mend .. "; [nocombat,@pet,exists,nodead] " .. feed
            .. "\n/stopmacro [combat][nopet][@pet,dead]\n/use " .. foodName
        if not ValidBody(body) then return nil, "These spell names exceed the game's macro text limit.", true end
        local accepted, problem = Items:PetCanEat(food.id)
        if accepted ~= true then
            return body, problem or "Your active pet cannot eat the chosen food. Choose another food; the macro keeps your choice.", false, true, food
        end
        return body, "Food: " .. food.name .. " (" .. food.count .. " carried). Suitable for your active pet.", false, true, food
    end
    local waiting = snapshot.pending or {}
    if entry.combat and (entry.recipe == "food" and (waiting.healthstone or waiting.healing)
        or entry.recipe == "water" and waiting.mana) then
        return nil, "Combat supply data is loading. Existing text is kept.", true
    end
    local item, note, pending
    local preferred = entry.item or not recipe.slot and entry.recipe ~= "bandage" and currentItem
    local recovery = entry.recipe == "food" or entry.recipe == "water"
    if preferred then
        if snapshot.pendingByID and snapshot.pendingByID[preferred] then
            return nil, "Chosen item data is loading. Existing text is kept.", true
        end
        item = snapshot.byID[preferred]
    end
    local mageFood
    if entry.recipe == "food" then
        local xp = snapshot.best.food
        local switchable = not entry.item and snapshot.english and snapshot.mageFood and xp and (xp.experienceBonus or 0) > 0
        if WatchFood(switchable and entry) then mageFood = snapshot.mageFood end
    end
    if recovery and not entry.item and snapshot.english then
        -- Reconsider the previous automatic stack when XP or mage supplies arrive.
        if waiting[entry.recipe] then return nil, "Recovery supply data is loading. Existing text is kept.", true end
        local best = mageFood or snapshot.best[entry.recipe]
        if best and (best.conjured or entry.recipe == "food"
            and (best.experienceBonus or 0) > (item and item.experienceBonus or 0)) then item = best end
    end
    if recipe.slot and (not item or item.family) then item, note, pending = Items:WeaponStone(snapshot, recipe.slot, item)
    elseif not item and entry.recipe == "item" then
        if not entry.item then return nil, "Choose a carried item first.", true end
        note = "Chosen item is not carried. Restock it or choose another item."
    elseif not item and recovery and not snapshot.english then
        return nil, "Choose food or drink for this language.", true
    elseif not item then
        if waiting[entry.recipe] then return nil, "Recovery supply data is loading. Existing text is kept.", true end
        item = snapshot.best[entry.recipe]
    end
    if pending then return nil, note, true end
    local tooltip, commands, details = {}, {}, {}
    local function Use(candidate, condition)
        if not candidate then return end
        local qualifier = condition and "[" .. condition .. "] " or ""
        tooltip[#tooltip + 1] = qualifier .. "item:" .. candidate.id
        -- Supply updates choose the item; the game retains normal unit targeting.
        commands[#commands + 1] = "/use " .. qualifier .. "item:" .. candidate.id
        details[#details + 1] = candidate.name
    end
    if entry.combat and recovery then
        if entry.recipe == "food" then
            -- Both lines are attempted on a press; this is not a cooldown-based fallback.
            Use(snapshot.best.healthstone, "combat")
            Use(snapshot.best.healing, "combat")
            if snapshot.best.healthstone and snapshot.best.healing then table.remove(tooltip, #tooltip) end
        else Use(snapshot.best.mana, "combat") end
    end
    local rest = recovery or recipe.slot ~= nil
    Use(item, rest and "nocombat" or nil)
    if recipe.slot and item then commands[#commands + 1] = "/use [nocombat] " .. recipe.slot end
    if #commands == 0 then return "#showtooltip", note or "Carry suitable supplies, or choose an item.", false, false end
    table.insert(commands, 1, "#showtooltip " .. table.concat(tooltip, "; "))
    return table.concat(commands, "\n"), table.concat(details, ", "), false, true, item
end

local function Limit()
    local constants = Constants and Constants.MacroConsts
    local value = constants and constants.MAX_ACCOUNT_MACROS
    return Number(value) and value > 0 and value % 1 == 0 and value or 120
end
local function ReadMacro(index)
    local ok, name, _, body = pcall(GetMacroInfo, index)
    if not ok or not Suite.IsReadable(name) or not Suite.IsReadable(body) then return nil, nil, false end
    if name ~= nil and (not Text(name) or not Text(body)) then return nil, nil, false end
    return name, body, true
end

-- Resolved tooltip actions can expose a spell ID instead of a macro
-- index. A shared name cannot uniquely identify which body would run.
function Macros:BuffMacroIndices()
    local indices = {}
    local ok, general, character = pcall(GetNumMacros)
    if not ok or not Number(general) or not Number(character) then return indices end
    local limit = Limit()
    for i = 1, general + character do
        local index = i <= general and i or limit + i - general
        local name = ReadMacro(index)
        if not name then return {} end
        if indices[name] == nil then indices[name] = index else indices[name] = false end
    end
    return indices
end

function Macros:SyncGeneral()
    self:EnsureClassRecipes()
    if InCombatLockdown() or not Suite.macroDB or type(GetMacroInfo) ~= "function" then return end
    local general = {}
    for index = 1, Limit() do
        local name, body, readable = ReadMacro(index)
        if not readable then return end -- An incomplete list cannot establish shared ownership.
        if name then
            if general[name] then general[name].duplicate = true
            else general[name] = { body = body } end
        end
    end
    local function Shared(name)
        local macro, owned = general[name], Suite.db.macroOwnership[name]
        return macro and not macro.duplicate and owned and SameBody(macro.body, owned)
    end
    local db, existing, imports, petCare = Suite.macroDB, {}, {}, nil
    for _, entry in ipairs(db.entries) do
        existing[entry.name] = true
        if Shared(entry.name) then
            entry.created = true
            if entry.recipe == "hunterPet" then petCare = entry end
            if entry.recipe == "item" and not entry.item then entry.item = SharedItem(Suite.db.macroOwnership[entry.name]) end
        end
    end
    for name, owned in pairs(Suite.db.macroOwnership) do
        local serial = ItemSerial(name)
        if serial then
            db.nextSerial = math.max(db.nextSerial, serial + 1)
            if not existing[name] and not db.ignoredItems[serial] and Shared(name) then
                -- Chosen-item recipes have one exact generated action. Require confirmed
                -- account ownership as well as this shape; an FS prefix alone is insufficient.
                local id = SharedItem(owned)
                if id then
                    imports[#imports + 1] = { recipe = "item", name = name, serial = serial,
                        item = id, created = true, combat = false }
                end
            end
        end
    end
    table.sort(imports, function(first, second) return first.serial < second.serial end)
    for _, entry in ipairs(imports) do
        if ItemCount(db.entries) >= 10 then break end
        db.entries[#db.entries + 1] = entry
    end
    self:UpdatePetFoodButton(petCare)
end

function Macros:CanSave(entry, body, pending, ready)
    if InCombatLockdown() or pending or not body or not ValidBody(body) or not self:Applicable(entry) then return false end
    local recipe = self.byRecipe[entry.recipe]
    return ready == true or entry.created == true or recipe.slot ~= nil and entry.item == nil
end
function Macros:Find(name)
    if type(GetMacroInfo) ~= "function" then return nil, "Macro information is unavailable." end
    local found, saved
    for index = 1, Limit() do
        local current, body, readable = ReadMacro(index)
        if not readable then return nil, "Macro information is unavailable. Existing macros are kept." end
        if current == name then
            if found then return nil, "Duplicate names in General macros. Rename one in Blizzard's Macros window." end
            found, saved = index, body
        end
    end
    return found, nil, saved
end

local function EditorOpen()
    if MacroFrame and type(MacroFrame.IsShown) == "function" then
        local ok, shown = pcall(MacroFrame.IsShown, MacroFrame)
        return not ok or not Suite.IsReadable(shown) or shown
    end
    return false
end
function Macros:Owned(entry, review, proposed)
    local index, problem, old = self:Find(entry.name)
    if problem then return nil, problem end
    -- Confirmation is valid only for the two texts and General slot just reviewed.
    if review and (review.entry ~= entry or review.name ~= entry.name or review.index ~= index
        or review.saved ~= old or review.proposed ~= proposed) then
        return nil, "The macro changed. Review it again before replacing."
    end
    if index then
        local owned = Suite.db.macroOwnership[entry.name]
        if not owned then return nil, "That General macro name is already in use. Rename it in Blizzard's Macros window." end
        if not SameBody(old, owned) and not review then
            return nil, "Edited outside Suite. Automatic updates paused. Review changes before replacing.",
                nil, {entry = entry, name = entry.name, index = index, saved = old, proposed = proposed}
        end
    end
    return index, nil, old
end
function Macros:PreviewStatus(entry, body, detail, pending)
    if pending then return detail, true end
    local status, failed = self.statuses[entry], self.statusErrors[entry]
    if body then
        if EditorOpen() then return "Close Blizzard's Macros window before updating.", true end
        local index, problem, saved, conflict = self:Owned(entry, nil, body)
        if problem then return problem, true, conflict, not conflict end
        if not index and not entry.created then return status or detail, failed end
        if not index then return "Macro missing. Click Update macro to make it again.", true end
        if not SameBody(saved, body) then
            if failed then return status or detail, true end
            return "Preview differs from the saved General macro."
        end
        if not failed then return status or "Current in General macros.", false end
    end
    return status or detail, failed
end
function Macros:Write(entry, body, explicit, review)
    if InCombatLockdown() then return false, "Create or update after combat." end
    if not self:Applicable(entry) then return false, "This recipe is for another class." end
    if EditorOpen() then return false, "Close Blizzard's Macros window before updating." end
    if not ValidName(entry.name) or not ValidBody(body) then return false, "This macro exceeds the game's name or text limit." end
    if type(CreateMacro) ~= "function" or type(EditMacro) ~= "function" or type(GetNumMacros) ~= "function" then
        return false, "Macro creation is unavailable in this client."
    end
    local index, problem, old = self:Owned(entry, review, body)
    if problem then return false, problem end
    if not index and not explicit then return false, "Macro missing. Click Create to make it again." end
    if index and SameBody(old, body) then
        entry.created = true; self:WatchUses(); return true, "Current in General macros."
    end
    self.writing = true
    local ok, result
    if index then ok, result = pcall(EditMacro, index, nil, nil, body)
    else
        local read, count = pcall(GetNumMacros)
        if not read or not Number(count) or count >= Limit() then self.writing = nil; return false, "General macro slots are full or unavailable." end
        ok, result = pcall(CreateMacro, entry.name, 134400, body, false)
    end
    self.writing = nil
    if not ok or not Number(result) or result < 1 or result % 1 ~= 0 or result > Limit() then
        return false, "The client could not save this General macro."
    end
    local name, saved, readable = ReadMacro(result)
    if not readable or name ~= entry.name or not SameBody(saved, body) then return false, "The client did not confirm the saved macro." end
    Suite.db.macroOwnership[name], entry.created = saved, true
    self:WatchUses()
    if index then return true, "Saved in General macros." end
    return true, "Saved in General macros. Drag it from Blizzard's Macros window to an action bar."
end

function Macros:Notify()
    if self.visible and Suite.GUI.RefreshMacros then Suite.GUI:RefreshMacros() end
end

-- Share the round across both entry points. Recheck eligibility on each press
-- so a newly learned mount can join and unavailable mounts never stall a round.
local mountRound, lastMount = {}, nil
local function PickMount(choices)
    local remaining = {}
    for _, mount in ipairs(choices) do
        if not mountRound[mount.id] then remaining[#remaining + 1] = mount end
    end
    if #remaining > 0 then return remaining[math.random(#remaining)], mountRound end

    for _, mount in ipairs(choices) do
        if #choices == 1 or mount.id ~= lastMount then remaining[#remaining + 1] = mount end
    end
    return remaining[math.random(#remaining)], {}
end

-- The binding runs independently of General macros. Legacy macros retain their
-- ownership/editor safeguards and selected icon; neither path runs in combat.
function Macros:RandomMount(fromBinding)
    if InCombatLockdown() then return end
    -- Retained legacy macros can still use /wfs randommount, but are no longer
    -- builder recipes or automatic-update targets. Never recreate them.
    local entry
    if not fromBinding and Suite.db.macroOwnership["FS Random Mount"] then
        self.legacyMountEntry = self.legacyMountEntry or { name = "FS Random Mount" }
        entry = self.legacyMountEntry
    end
    if not entry and not fromBinding then return end
    local function Status(message, failed)
        if fromBinding then return end
        self.statuses[entry], self.statusErrors[entry] = message, failed
        self:Notify()
    end
    local function Problem(message)
        Status(message, true)
        Suite.Print(message)
    end
    local index, body
    if not fromBinding then
        if EditorOpen() then Problem("Close Blizzard's Macros window before using Random mount."); return end
        local problem
        index, problem, body = self:Owned(entry)
        if problem or not index then Problem(problem or "Create the Random mount macro again."); return end
    end
    if type(IsMounted) ~= "function" then Problem("Mounted status is unavailable in this client."); return end
    local checked, mounted = pcall(IsMounted)
    if not checked or not Suite.IsReadable(mounted) or type(mounted) ~= "boolean" then
        Problem("Mounted status is unavailable. Try again shortly."); return
    end
    if mounted then
        if type(Dismount) ~= "function" or not pcall(Dismount) then
            Problem("The client could not dismount."); return
        end
        Status("Dismount requested.", false)
        return -- Never choose, update the icon or summon again on this press.
    end
    local journal = C_MountJournal
    if not journal or type(journal.GetMountIDs) ~= "function" or type(journal.GetMountInfoByID) ~= "function"
        or type(journal.GetMountUsabilityByID) ~= "function" or type(journal.SummonByID) ~= "function"
        or (not fromBinding and type(EditMacro) ~= "function") then
        Problem("Mount information is unavailable in this client."); return
    end
    local ok, ids = pcall(journal.GetMountIDs)
    if not ok or not Suite.IsReadable(ids) or type(ids) ~= "table" then
        Problem("Mount information is loading or unavailable."); return
    end
    local choices, seen = {}, {}
    for _, id in ipairs(ids) do
        if ItemID(id) and not seen[id] then
            seen[id] = true
            local read, name, _, icon, _, usable, _, _, _, _, hidden, collected = pcall(journal.GetMountInfoByID, id)
            if read and Suite.IsReadable(usable) and Suite.IsReadable(hidden) and Suite.IsReadable(collected)
                and usable == true and collected == true and hidden == false
                and Number(icon) and icon > 0 and icon % 1 == 0 then
                local checked, available = pcall(journal.GetMountUsabilityByID, id, true)
                if checked and Suite.IsReadable(available) and available == true then
                    choices[#choices + 1] = { id = id, icon = icon, name = Text(name) and name or "Mount" }
                end
            end
        end
    end
    if #choices == 0 then Problem("No collected mounts can be used here yet. Check riding requirements and your location."); return end
    local selected, round = PickMount(choices)
    if not fromBinding then
        self.writing = true
        local changed, result = pcall(EditMacro, index, nil, selected.icon, body)
        self.writing = nil
        if not changed or not Number(result) or result ~= index then Problem("The client could not update the mount icon."); return end
        local name, saved, readable = ReadMacro(index)
        if not readable or name ~= entry.name or not SameBody(saved, body) then
            Problem("The client did not confirm the mount macro."); return
        end
    end
    local summoned = pcall(journal.SummonByID, selected.id)
    if not summoned then Problem("The client could not summon the selected mount."); return end
    mountRound, lastMount = round, selected.id
    mountRound[lastMount] = true
    -- Selection is not proof of a successful cast; native riding/location rules apply.
    Status("Selected: " .. selected.name, false)
end
function Macros:Refresh(refreshItems, pass)
    if InCombatLockdown() then self.dirty = true; self:Notify(); return end
    self:SyncGeneral()
    self.refreshes = (self.refreshes or 0) + 1
    local includeItems = refreshItems ~= false or self.visible
    if includeItems then self.snapshot = Items:Scan(pass) end
    if Suite.db.macroUpdates then
        for _, entry in ipairs(Suite.macroDB.entries) do
            if entry.created and self:Applicable(entry) and (refreshItems ~= false or not self:ItemRecipe(entry)) then
                local body, note, pending, ready = self:Generate(entry, self.snapshot)
                self.statusErrors[entry] = pending == true
                if not pending and body then
                    local detail = note
                    local ok, status = self:Write(entry, body, false)
                    self.statusErrors[entry] = not ok
                    note = ok and self.byRecipe[entry.recipe].foodChoice and detail or ok and not ready and self.byRecipe[entry.recipe].slot
                        and "Waiting for a suitable weapon and carried coating." or status
                end
                self.statuses[entry] = note
            end
        end
    end
    self.dirty = false
    self:Notify()
end
function Macros:Status()
    self:SyncGeneral()
    Suite.Print("Class spells update automatically · supplies: bag changes · coatings: weapon swaps"
        .. " · completed refreshes: " .. (self.refreshes or 0) .. " · item checks: " .. (self.useChecks or 0))
    Suite.Print("Last macro event: " .. (self.lastEvent or "none since reload")
        .. ((self.timer or self.useTimer) and " · refresh queued" or " · no refresh queued"))
    local snapshot, count = Items:Scan(), 0
    for _, entry in ipairs(Suite.macroDB.entries) do
        if entry.created and self:Applicable(entry) then
            count = count + 1
            local body, note, pending = self:Generate(entry, snapshot)
            local detail = note
            if not pending and body then
                if EditorOpen() then note = "Close Blizzard's Macros window before updating."
                else
                    local index, problem, old = self:Owned(entry)
                    if problem then note = problem
                    elseif not index then note = "Macro missing. Click Create to make it again."
                    elseif SameBody(old, body) then note = "Current in General macros."
                    elseif entry.recipe == "food" or entry.recipe == "water" or entry.recipe == "bandage"
                        or self.byRecipe[entry.recipe].slot then note = "Preview differs from the saved General macro."
                    elseif self:ItemRecipe(entry) then note = "Item macros are checked after use."
                    elseif not Suite.db.macroUpdates then note = "Class spell updates are Off."
                    else note = "Supplies changed. Last update: " .. (self.statuses[entry] or "awaiting an event.") end
                end
                if self.byRecipe[entry.recipe].foodChoice then note = note .. " " .. detail end
            end
            Suite.Print(entry.name .. ": " .. (note or "Waiting for supplies."))
        end
    end
    if count == 0 then Suite.Print("No created macros are tracked on this character.") end
end
function Macros:Save(entry, existingOnly, quickFood, review)
    if InCombatLockdown() then self.statusErrors[entry] = true; self.statuses[entry] = "Click Create / update after combat."; self:Notify(); return false end
    self.snapshot = Items:Scan()
    if quickFood and not self.snapshot.carriedByID[quickFood] then
        self.statuses[entry] = self.snapshot.carriedIncomplete and "Carried item names are loading. Try again shortly."
            or "That food is no longer in your bags."
        self.statusErrors[entry] = true
        self:Notify()
        return false
    end
    local previousFood = entry.item
    if quickFood then entry.item = quickFood end
    local body, note, pending, ready = self:Generate(entry, self.snapshot)
    local detail = note
    local ok = false
    if self:CanSave(entry, body, pending, ready) then
        ok, note = self:Write(entry, body, existingOnly ~= true, not existingOnly and review or nil)
        if ok and self.byRecipe[entry.recipe].foodChoice then note = note .. " " .. detail end
        if ok and not ready then
            if self.byRecipe[entry.recipe].slot then
                note = "Placeholder saved. Use this macro again after equipping a suitable weapon and carrying its coating."
            else note = "No suitable supplies. The old automatic action was cleared." end
        end
    end
    if quickFood and not ok then entry.item = previousFood end
    self.statuses[entry] = note
    self.statusErrors[entry] = not ok
    if ok and self.byRecipe[entry.recipe].foodChoice then self:UpdatePetFoodButton(entry) end
    self:Notify()
    return ok
end

function Macros:OpenPetFoodPicker(anchor, entry, isCurrent)
    if InCombatLockdown() or not entry or not self:Applicable(entry) then return end
    local quick = not isCurrent
    if quick and not anchor:IsVisible() then return end
    self.snapshot = Items:Scan()
    local choices, note = Items:PetFoodChoices(self.snapshot)
    local function Pick(id)
        if InCombatLockdown() or not self:Applicable(entry) then return end
        if quick then
            if anchor.entry ~= entry or not anchor:IsVisible() then return end
        elseif not isCurrent() then return end
        local accepted, problem = Items:PetCanEat(id)
        if accepted ~= true then
            self.statuses[entry] = problem or "Your active pet cannot eat this item. Choose another food."
            self.statusErrors[entry] = true
            self:Notify()
        elseif quick then
            self:Save(entry, true, id)
        else
            entry.item = id
            if entry.created then self:Save(entry, true)
            else
                self.statuses[entry] = "Food selected. Click Create macro to save it before feeding."
                self.statusErrors[entry] = nil
                self:Queue()
                self:Notify()
            end
        end
        if quick and self.statusErrors[entry] then Suite.Print(self.statuses[entry]) end
    end
    Suite.Menus.CreateContextMenu(anchor, function(_, root)
        if note then root:CreateTitle(note) end
        for _, item in ipairs(choices) do
            local id = item.id
            local label = Suite.Items:IconText(id, item.name .. " (" .. item.count .. " carried)")
            root:CreateRadio(label, function() return entry.item == id end, function() Pick(id) end)
        end
    end)
end

function Macros:UpdatePetFoodButton(petCare)
    if InCombatLockdown() or not PetFrame or self:PlayerClass() ~= "HUNTER" then return end
    -- A saved creation flag can outlive the actual General macro.
    if not petCare then
        if self.petFoodButton then
            self.petFoodButton.entry = nil
            self.petFoodButton:Hide()
        end
        return
    end
    if not self.petFoodButton then
        -- Inherit native pet-frame visibility without changing its scripts or layout.
        local button = Suite.Theme:ActionButton(PetFrame, "", 22, 22, function(control)
            self:OpenPetFoodPicker(control, control.entry)
        end)
        button:SetPoint("LEFT", PetFrameHappiness or PetFrame, "RIGHT", 4, 0)
        local icon = button:CreateTexture(nil, "ARTWORK")
        icon:SetSize(16, 16); icon:SetPoint("CENTER")
        icon:SetTexture("Interface\\Icons\\INV_Misc_Food_15")
        local function HideTooltip(control)
            if GameTooltip and GameTooltip:IsOwned(control) then GameTooltip:Hide() end
        end
        button:SetScript("OnEnter", function(control)
            if not GameTooltip then return end
            GameTooltip:SetOwner(control, "ANCHOR_RIGHT")
            GameTooltip:SetText("Choose pet food")
            GameTooltip:AddLine(InCombatLockdown() and "Choose food after combat." or "Change the food used by FS Pet Care.", 1, 1, 1)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", HideTooltip)
        button:HookScript("OnHide", HideTooltip)
        self.petFoodButton = button
    end
    self.petFoodButton.entry = petCare
    self.petFoodButton:Show()
end

function Macros:Cancel()
    if self.timer then self.timer:Cancel(); self.timer = nil end
end
function Macros:Queue()
    self.dirty = true
    if InCombatLockdown() or self.timer or not (Suite.db.macroUpdates or self.visible) then return end
    if C_Timer and type(C_Timer.NewTimer) == "function" then
        local function Refresh(pass)
            self.timer = nil
            self:Refresh(false, pass)
        end
        if self.visible then self.timer = Suite.Inventory:QueueRead(Refresh)
        else self.timer = C_Timer.NewTimer(0.15, function() Refresh() end) end
    end
end
function Macros:SetVisible(visible)
    self.visible = visible == true
    self:Apply()
end
function Macros:WatchEditor()
    local frame = MacroFrame
    if not frame or frame == self.editor or type(frame.HookScript) ~= "function" then return end
    self.editor = frame
    frame:HookScript("OnHide", function()
        if Suite.db.macroUpdates or self.visible then self:Queue() end
        if self.used then self:QueueUsed(0.15) end
    end)
end

-- Passive native execution post-hooks identify only public macro names/indices.
-- They never change secure buttons, native text, action slots or macro execution.
function Macros:ItemRecipe(entry)
    local recipe = self.byRecipe[entry.recipe]
    return recipe and not recipe.spell and not recipe.body and self:Applicable(entry)
end
function Macros:QueueUsed(delay)
    if self.useTimer then self.useTimer:Cancel(); self.useTimer = nil end
    if self.useExpiry then self.useExpiry:Cancel(); self.useExpiry = nil end
    if not self.used or InCombatLockdown() then return end
    self:WatchEditor()
    if EditorOpen() then return end
    if not C_Timer or type(C_Timer.NewTimer) ~= "function" then return end
    if delay == 0.15 then
        self.useTimer = Suite.Inventory:QueueRead(function(pass) self.useTimer = nil; self:CheckUsed(pass) end)
    else
        self.useTimer = C_Timer.NewTimer(delay, function() self.useTimer = nil; self:CheckUsed() end)
    end
end
function Macros:FinishUsed()
    if self.useTimer then self.useTimer:Cancel(); self.useTimer = nil end
    if self.useExpiry then self.useExpiry:Cancel(); self.useExpiry = nil end
    self.used, self.useWaiting, self.useBagWaiting = nil, nil, nil
    if self.useEvents then self.useEvents:UnregisterAllEvents() end
end
function Macros:CheckUsed(pass)
    if not self.used or InCombatLockdown() then return end
    self:WatchEditor()
    if EditorOpen() then return end
    self.useChecks = (self.useChecks or 0) + 1
    if Suite.CountWork then Suite.CountWork("supplyMacroChecks") end
    local snapshot = Items:Scan(pass)
    if self.visible then self.snapshot = snapshot end
    self.useWaiting = {}
    self.useBagWaiting = snapshot.incomplete == true
    for entry in pairs(self.used) do
        local present = false
        for _, record in ipairs(Suite.macroDB.entries) do if record == entry then present = true; break end end
        if present and entry.created and self:ItemRecipe(entry) then
            local owned = Suite.db.macroOwnership[entry.name]
            local id = Text(owned) and (owned:match("\n/use item:(%d+)") or owned:match("\n/use %[%s*nocombat%s*%] item:(%d+)"))
            local body, note, pending = self:Generate(entry, snapshot, id and tonumber(id))
            if not pending then
                local ok
                if body then ok, note = self:Write(entry, body, false) end
                self.statuses[entry], self.statusErrors[entry] = note, not ok
                self.used[entry] = nil
            else
                self.statuses[entry], self.statusErrors[entry] = note, true
                for id in pairs(snapshot.pendingByID or {}) do self.useWaiting[id] = true end
                -- Await only this scan's requested metadata, with a bounded cleanup
                -- timer that performs no further scan. No bag/event polling.
                if not self.useExpiry then
                    self.useExpiry = C_Timer.NewTimer(2, function() self:FinishUsed() end)
                end
            end
        else self.used[entry] = nil end
    end
    if not next(self.used) then self:FinishUsed() end
    self:Notify()
end
function Macros:TrackItemCheck(entry)
    if not self.useEvents then return false end -- Prepared outside combat by WatchUses.
    if not self.used then
        self.used = {}
        for _, event in ipairs({ "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT",
            "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT" }) do self.useEvents:RegisterEvent(event) end
    end
    self.used[entry] = true
    self.useWaiting, self.useBagWaiting = nil, nil
    return true
end
function Macros:Used(macro)
    if not Suite.IsReadable(macro) then return end
    local name = macro
    if Number(macro) and macro >= 1 and macro % 1 == 0 and macro <= Limit() then
        name = ReadMacro(macro)
    end
    if not ValidName(name) then return end
    for _, entry in ipairs(Suite.macroDB and Suite.macroDB.entries or {}) do
        if entry.name == name and entry.created and self:ItemRecipe(entry) then
            if self:TrackItemCheck(entry) then
                self.lastEvent = "Item macro: " .. name
                self:QueueUsed(1) -- One fallback check if an attempted use produces no bag event.
            end
            return
        end
    end
end
function Macros:CheckSupplies(reason, slot)
    if reason == "PLAYER_EQUIPMENT_CHANGED" and (not Number(slot) or slot ~= 16 and slot ~= 17) then return end
    local queued
    for _, entry in ipairs(Suite.macroDB and Suite.macroDB.entries or {}) do
        if entry.created then
            local hand = self.byRecipe[entry.recipe].slot
            local affected = slot and hand == slot
                or not slot and (hand or entry.recipe == "food" or entry.recipe == "water" or entry.recipe == "bandage")
            if affected and self:TrackItemCheck(entry) then queued = true end
        end
    end
    if queued then
        self.lastEvent = reason
        if Suite.CountWork then Suite.CountWork("supplyTrigger_" .. reason) end
        self:QueueUsed(0.15)
    end
end
function Macros:WatchUses()
    if InCombatLockdown() then Suite.AfterCombat("macroUseWatch", function() self:WatchUses() end); return end
    Suite.pending.macroUseWatch = nil
    if not Suite.macroDB or type(hooksecurefunc) ~= "function" then return end
    local needed = false
    for _, entry in ipairs(Suite.macroDB.entries) do
        if entry.created and self:ItemRecipe(entry) then needed = true; break end
    end
    if not needed then return end
    -- Native combined and individual bag opens both show these frames. BAG_OPEN
    -- alone does not cover the ordinary Lua toggle paths on build 70862.
    self.bagWatch = self.bagWatch or {}
    local function Watch(frame)
        if not frame or self.bagWatch[frame] or type(frame.HookScript) ~= "function" then return end
        self.bagWatch[frame] = true
        frame:HookScript("OnShow", function(owner)
            local id = owner.GetID and owner:GetID()
            if not Number(id) or id < 0 or id > 5 or id % 1 ~= 0 then return end
            self:CheckSupplies("Bags opened")
        end)
    end
    Watch(ContainerFrameCombinedBags)
    local count = Number(NUM_CONTAINER_FRAMES) and math.min(20, NUM_CONTAINER_FRAMES) or 7
    for index = 1, count do Watch(_G["ContainerFrame" .. index]) end
    if not self.useEvents then
        self.useEvents = CreateFrame("Frame")
        self.useEvents:SetScript("OnEvent", function(_, event, id)
            if event == "PLAYER_LOGOUT" then self:FinishUsed(); return end
            if not self.used then return end
            if event == "PLAYER_REGEN_DISABLED" then
                if self.useTimer then self.useTimer:Cancel(); self.useTimer = nil end
                if self.useExpiry then self.useExpiry:Cancel(); self.useExpiry = nil end
            elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
                local needed = ItemID(id) and self.useWaiting and self.useWaiting[id]
                if Suite.CountItemLoad then Suite.CountItemLoad(event == "ITEM_DATA_LOAD_RESULT" and "Macros" or "MacrosInfo", needed) end
                if needed then self:QueueUsed(0.15) end
            elseif not self.useWaiting or self.useBagWaiting or event == "PLAYER_REGEN_ENABLED" then self:QueueUsed(0.15) end
        end)
    end
    -- Keep inventory observation active after the temporary data/use wait ends.
    if not self.supplyEvents then
        self.supplyEvents = CreateFrame("Frame")
        self.supplyEvents:SetScript("OnEvent", function(_, event, slot)
            if event == "BAG_UPDATE" then
                -- A carried or uncertain signal already requires a settled scan.
                if self.supplyCarried then return end
                local signal = Suite.Inventory:BagSignal(slot)
                if signal == "External" then self.supplyExternal = true
                else self.supplyCarried = true end -- Unknown signals require a scan.
                return
            end
            if event == "BAG_UPDATE_DELAYED" then
                local external = self.supplyExternal and not self.supplyCarried
                self.supplyExternal, self.supplyCarried = nil, nil
                if external and not self.used and not self.useWaiting and not self.useBagWaiting then
                    if Suite.CountActivity then Suite.CountActivity("supplyExternalSkip") end
                    return
                end
            end
            if event == "PLAYER_EQUIPMENT_CHANGED" then self:CheckSupplies(event, slot)
            else self:CheckSupplies(event) end
        end)
        self.supplyEvents:RegisterEvent("BAG_UPDATE")
        self.supplyEvents:RegisterEvent("BAG_UPDATE_DELAYED")
        self.supplyEvents:RegisterEvent("PLAYER_LEVEL_UP")
        self.supplyEvents:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    end
    if not self.runHook and type(RunMacro) == "function" then
        hooksecurefunc("RunMacro", function(macro) self:Used(macro) end); self.runHook = true
    end
    if not self.actionHook and type(UseAction) == "function" then
        hooksecurefunc("UseAction", function(action)
            if not Number(action) or action < 1 or action % 1 ~= 0 or not C_ActionBar
                or type(C_ActionBar.GetActionText) ~= "function" then return end
            -- Generated Suite macros all have #showtooltip. Use the native
            -- predicate rather than assuming a resolved legacy action tuple.
            if type(C_ActionBar.IsMacroActionWithShowTooltip) == "function" then
                local read, macro = pcall(C_ActionBar.IsMacroActionWithShowTooltip, action)
                if not read or not Suite.IsReadable(macro) or macro ~= true then return end
            else
                if type(GetActionInfo) ~= "function" then return end
                local read, kind = pcall(GetActionInfo, action)
                if not read or not Text(kind) or kind ~= "macro" then return end
            end
            local ok, name = pcall(C_ActionBar.GetActionText, action)
            if ok and Suite.IsReadable(name) then self:Used(name) end
        end)
        self.actionHook = true
    end
    self:WatchEditor()
end
function Macros:CheckAtLogin()
    if self.loginChecked or not Suite.macroDB then return end
    self.loginChecked = true
    Suite.AfterCombat("macroLogin", function()
        Suite.pending.macroLogin = nil
        self:SyncGeneral(); self:WatchUses()
        for _, entry in ipairs(Suite.macroDB.entries) do
            if entry.created and self:ItemRecipe(entry) then self:Used(entry.name) end
        end
    end)
end
function Macros:Apply()
    Suite.AfterCombat("rankBuffButtons", function() self:PrepareBuffButtons() end)
    -- Named click target for the native mount binding.
    -- Unassigned by default; creating it never selects or summons a mount.
    Suite.AfterCombat("mountBinding", function()
        if self.mountButton then return end
        self.mountButton = CreateFrame("Button", "WoWForeverSuiteMountButton", UIParent)
        self.mountButton:RegisterForClicks("LeftButtonUp")
        self.mountButton:SetScript("OnClick", function() self:RandomMount(true) end)
        self.mountButton:Hide()
    end)
    if not Suite.macroDB then return end
    self:SyncGeneral()
    self:WatchUses()
    local active = Suite.db.macroUpdates or self.visible
    if not active then
        self:Cancel()
        if self.events then self.events:UnregisterAllEvents() end
        return
    end
    if not self.events then
        self.events = CreateFrame("Frame")
        self.events:SetScript("OnEvent", function(_, event, id)
            if event == "UNIT_PET" and (not Text(id) or id ~= "player") then return end
            if event == "UNIT_LEVEL" and (not Text(id) or id ~= "pet") then return end
            if event == "UNIT_PET" or event == "UNIT_LEVEL" then
                for _, entry in ipairs(Suite.macroDB.entries) do
                    if self.byRecipe[entry.recipe].foodChoice then self.statuses[entry] = nil end
                end
            end
            if event == "UPDATE_MACROS" and self.writing then return end
            if event == "PLAYER_REGEN_DISABLED" then self:Cancel(); self.dirty = true; self:Notify(); return end
            if event == "GET_ITEM_INFO_RECEIVED" then
                if not Number(id) or not Items.requested[id] then return end
                if self.snapshot and self.snapshot.pendingByID and not self.snapshot.unknownSlot
                    and not self.snapshot.pendingByID[id] then return end
                -- Keep the request marker even on failure; do not loop on failed data loads.
            end
            if event == "ADDON_LOADED" then
                if not Text(id) or id ~= "Blizzard_MacroUI" then return end
                self:WatchEditor()
            end
            self.lastEvent = event
            self:Queue()
        end)
    end
    self.events:UnregisterAllEvents()
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "SPELLS_CHANGED",
        "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "UPDATE_MACROS", "ADDON_LOADED" }) do self.events:RegisterEvent(event) end
    if self.visible then
        for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "GET_ITEM_INFO_RECEIVED", "UNIT_PET", "UNIT_LEVEL" }) do
            self.events:RegisterEvent(event)
        end
    end
    self:WatchEditor()
    self:Queue()
end
