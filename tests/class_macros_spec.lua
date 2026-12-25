local Suite, equal, SetCombat, SetClass, spells, native = ...
local macros, gui = Suite.Macros, Suite.GUI
local saved = { db = Suite.macroDB, ownership = Suite.db.macroOwnership, updates = Suite.db.macroUpdates,
    api = C_Spell, selected = gui.macroSelected, collapsed = gui.macroCollapsed, snapshot = macros.snapshot }
local originalSpells = {};for id, value in pairs(spells) do originalSpells[id] = value end
local counts = { WARRIOR=21, DRUID=26, MAGE=19, PALADIN=27, PRIEST=30, SHAMAN=19 }
local cases = {
    { "DRUID", "rankBuff1126", 1126, "Mark of the Wild", nil, "rank" },
    { "DRUID", "rankBuff467", 467, "Thorns", nil, "rank" },
    { "MAGE", "rankBuff1459", 1459, "Arcane Intellect", nil, "rank" },
    { "PALADIN", "rankBuff19740", 19740, "Blessing of Might", nil, "rank" },
    { "PALADIN", "rankBuff19742", 19742, "Blessing of Wisdom", nil, "rank" },
    { "PALADIN", "rankBuff19977", 19977, "Blessing of Light", nil, "rank" },
    { "PRIEST", "rankBuff1243", 1243, "Power Word: Fortitude", nil, "rank" },
    { "PRIEST", "rankBuff14752", 14752, "Divine Spirit", nil, "rank" },
    { "PRIEST", "rankBuff976", 976, "Shadow Protection", nil, "rank" },
    { "DRUID", "druidTouch", 5185, "Healing Touch", "[@mouseover,help,nodead][@target,help,nodead][@player]", "cancelForm" },
    { "DRUID", "druidMark", 1126, "Mark of the Wild", "[@mouseover,help,nodead][@target,help,nodead][@player]", "cancelForm" },
    { "DRUID", "druidThorns", 467, "Thorns", "[@mouseover,help,nodead][@target,help,nodead][@player]", "cancelForm" },
    { "DRUID", "druidHibernate", 2637, "Hibernate", "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]", "stopattack" },
    { "HUNTER", "hunterMark", 1130, "Hunter's Mark", "[harm,nodead]", "petattack" },
    { "HUNTER", "hunterRaptor", 2973, "Raptor Strike", "[harm,nodead]", "start" },
    { "HUNTER", "hunterWingClip", 2974, "Wing Clip", "[@mouseover,harm,nodead][harm,nodead]" },
    { "MAGE", "mageIntellect", 1459, "Arcane Intellect", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "MAGE", "mageMissiles", 5143, "Arcane Missiles", "[nochanneling,harm,nodead]" },
    { "MAGE", "mageNova", 122, "Frost Nova", "[@player]", "stop" },
    { "PALADIN", "paladinMight", 19740, "Blessing of Might", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PALADIN", "paladinSacrifice", 6940, "Blessing of Sacrifice", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PALADIN", "paladinWisdom", 19742, "Blessing of Wisdom", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PALADIN", "paladinKings", 20217, "Blessing of Kings", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PALADIN", "paladinHolyLight", 635, "Holy Light", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PALADIN", "paladinHands", 633, "Lay on Hands", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PALADIN", "paladinRepentance", 20066, "Repentance", "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]" },
    { "PRIEST", "priestRenew", 139, "Renew", "[@mouseover,help,nodead][@target,help,nodead][@player]", "cancelForm" },
    { "PRIEST", "priestMending", 401859, "Prayer of Mending", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PRIEST", "priestPain", 589, "Shadow Word: Pain", "[@mouseover,harm,nodead][harm,nodead]" },
    { "PRIEST", "priestScream", 8122, "Psychic Scream", "[@player]", "stop" },
    { "ROGUE", "rogueSinister", 1752, "Sinister Strike", "[nostealth,harm,nodead]", "startUnstealthed" },
    { "ROGUE", "rogueEviscerate", 2098, "Eviscerate", "[harm,nodead]", "start" },
    { "ROGUE", "rogueGouge", 1776, "Gouge", "[@mouseover,harm,nodead][harm,nodead]", "stopattack" },
    { "SHAMAN", "shamanBolt", 403, "Lightning Bolt", "[nochanneling,harm,nodead]" },
    { "SHAMAN", "shamanShield", 324, "Lightning Shield", "[@player]" },
    { "SHAMAN", "shamanFrostShock", 8056, "Frost Shock", "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]" },
    { "WARLOCK", "warlockCorruption", 172, "Corruption", "[@mouseover,harm,nodead][harm,nodead]" },
    { "WARLOCK", "warlockSoul", 1120, "Drain Soul", "[nochanneling,harm,nodead]" },
    { "WARLOCK", "warlockSpellLock", 19647, "Spell Lock", "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]" },
    { "WARRIOR", "warriorRend", 772, "Rend", "[harm,nodead]", "start" },
    { "WARRIOR", "warriorHamstring", 1715, "Hamstring", "[harm,nodead]", "start" },
    { "WARRIOR", "warriorDisarm", 676, "Disarm", "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]" },
    { "DRUID", "druidRejuvenation", 774, "Rejuvenation", "[@mouseover,help,nodead][@target,help,nodead][@player]", "cancelForm" },
    { "DRUID", "druidRoots", 339, "Entangling Roots", "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]" },
    { "HUNTER", "hunterConcussive", 5116, "Concussive Shot", "[@mouseover,harm,nodead][harm,nodead]" },
    { "HUNTER", "hunterAutoShot", 75, "Auto Shot", "[harm,nodead]", "toggle" },
    { "MAGE", "mageBlink", 1953, "Blink", "[@player]", "stop" },
    { "MAGE", "mageCurse", 475, "Remove Lesser Curse", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PALADIN", "paladinFlash", 19750, "Flash of Light", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PALADIN", "paladinProtection", 1022, "Blessing of Protection", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PRIEST", "priestFlash", 2061, "Flash Heal", "[@mouseover,help,nodead][help,nodead][@player]" },
    { "PRIEST", "priestShackle", 9484, "Shackle Undead", "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]" },
    { "ROGUE", "rogueSap", 677, "Sap", "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]" },
    { "ROGUE", "rogueVanish", 1856, "Vanish", "[@player]", "stopattack" },
    { "SHAMAN", "shamanWave", 331, "Healing Wave", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "SHAMAN", "shamanRiptide", 408521, "Riptide", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "SHAMAN", "shamanPurge", 370, "Purge", "[@mouseover,harm,nodead][@focus,harm,nodead][harm,nodead]" },
    { "WARLOCK", "warlockFear", 5782, "Fear", "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]" },
    { "WARLOCK", "warlockBanish", 710, "Banish", "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]" },
    { "WARRIOR", "warriorPummel", 6552, "Pummel", "[@focus,harm,nodead][@mouseover,harm,nodead][harm,nodead]", "stop" },
    { "WARRIOR", "warriorSunder", 7386, "Sunder Armor", "[harm,nodead]", "start" },
    { "DRUID", "druidProwl", nil, nil, nil, "prowl" },
    { "DRUID", "druidInnervate", 29166, "Innervate", "[@mouseover,help,nodead][@target,help,nodead][@player]", "cancelForm" },
    { "DRUID", "druidRebirth", 20484, "Rebirth", "[@mouseover,help,dead][help,dead]" },
    { "MAGE", "mageCounterspell", 2139, "Counterspell", "[@mouseover,harm,nodead][harm,nodead]", "stop" },
    { "MAGE", "magePolymorph", 118, "Polymorph", "[@mouseover,harm,nodead][harm,nodead]" },
    { "PALADIN", "paladinJustice", 853, "Hammer of Justice", "[harm,nodead]", "stop" },
    { "PALADIN", "paladinFreedom", 1044, "Blessing of Freedom", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PRIEST", "priestShield", 17, "Power Word: Shield", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PRIEST", "priestInfusion", 10060, "Power Infusion", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PRIEST", "priestLevitate", 1706, "Levitate", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PRIEST", "priestFearWard", 6346, "Fear Ward", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PRIEST", "priestFortitude", 1243, "Power Word: Fortitude", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PRIEST", "priestSpirit", 14752, "Divine Spirit", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PRIEST", "priestShadowProtection", 976, "Shadow Protection", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "PRIEST", "priestDispel", 527, "Dispel Magic", "[@mouseover,help,nodead][@mouseover,harm,nodead][help,nodead][harm,nodead][@player]" },
    { "ROGUE", "rogueKick", 1766, "Kick", "[@mouseover,harm,nodead][harm,nodead]" },
    { "ROGUE", "rogueBlind", 2094, "Blind", "[@mouseover,harm,nodead][harm,nodead]" },
    { "SHAMAN", "shamanShock", 8042, "Earth Shock", "[@mouseover,harm,nodead][harm,nodead]", "stop" },
    { "SHAMAN", "shamanChainHeal", 1064, "Chain Heal", "[@mouseover,help,nodead][@target,help,nodead][@player]" },
    { "WARLOCK", "warlockRecall", nil, nil, nil, "recall" },
    { "WARLOCK", "warlockDrain", 689, "Drain Life", "[nochanneling,harm,nodead]" },
    { "WARRIOR", "warriorCharge", nil, nil, nil, "static", "#showtooltip\n/cast [stance:1/2,combat]Berserker Stance\n/cast [stance:3,combat]Intercept\n/cast [stance:2/3,nocombat]Battle Stance\n/cast [stance:1,nocombat]Charge" },
    { "WARRIOR", "warriorInterrupt", nil, nil, nil, "static", "#showtooltip [stance:1/3] Pummel;[stance:2]Shield Bash\n/cast [stance:1]Berserker Stance\n/cast [stance:2]Shield Bash\n/cast [stance:3]Pummel" },
    { "WARRIOR", "warriorOverpower", nil, nil, nil, "static", "#showtooltip Overpower\n/cast [stance:2] Battle Stance\n/cast [stance:1] Overpower" },
    { "WARRIOR", "warriorStrike", 78, "Heroic Strike", "[harm,nodead]", "attack" },
    { "WARRIOR", "warriorTaunt", 355, "Taunt", "[@mouseover,harm,nodead][harm,nodead]" },
}
for _, entry in ipairs(cases) do if entry[3] then spells[entry[3]] = entry[4] end end
SetCombat(false);Suite.db.macroUpdates = false;gui.macroCollapsed = {}
equal(Suite.SettingsCatalog:Search("counterspell")[1].page, "macros", "class spells are discoverable through settings search")
for _, word in ipairs({ "leveling", "pvp", "hibernate", "repentance", "spell lock", "gouge", "feign death", "vanguard rush" }) do
    local found = false
    for _, result in ipairs(Suite.SettingsCatalog:Search(word)) do
        if result.page == "macros" then found = true end
    end
    equal(found, true, "leveling and PvP utilities are discoverable: " .. word)
end
equal(macros:VisibleCapacity(), 40, "visible row capacity includes twenty-five Priest recipes and ten item choices")
local classes, names = {}, {}
do
    local seen, perClass, friendlyPacks = {}, {}, 0
    for _, recipe in ipairs(macros.recipes) do
        equal(seen[recipe.name], nil, "General macro names are unique across all classes: " .. recipe.name)
        equal(macros.byRecipe[recipe.key], recipe, "each macro key resolves to its own recipe")
        seen[recipe.name] = true
        if recipe.english then
            SetClass(recipe.class)
            perClass[recipe.class] = (perClass[recipe.class] or 0) + 1
            local entry = { recipe=recipe.key, name=recipe.name }
            local body, _, pending, ready = macros:Generate(entry, { incomplete=true })
            equal(#entry.name <= 16 and entry.name:match("^FS %a%a%a+") ~= nil, true, "descriptive name fits the native limit")
            equal(ready and not pending and body == recipe.body and #body <= 255, true, "class combination fits: " .. entry.name)
            if body:find("@mouseover,help,nodead", 1, true) then
                local target = body:find("@target,help,nodead", 1, true) or body:find("[known:Greater Heal,help,nodead]", 1, true)
                equal(target ~= nil and target > body:find("@mouseover,help,nodead", 1, true), true, "friendly mouseover precedes target for " .. entry.name)
                friendlyPacks = friendlyPacks + 1
            end
            equal(body:find("/run",1,true) or body:find("/click",1,true) or body:find("/equip",1,true), nil, "class packs need no scripts, addons or named sets")
        end
    end
    equal(friendlyPacks, 23, "all mouseover-first English combinations are covered")
    for _, class in ipairs({"WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID"}) do
        equal(perClass[class], ({ PALADIN=8, PRIEST=8, DRUID=10 })[class] or 6, "English class pack size for " .. class)
    end
    SetClass("PALADIN")
    equal(macros:Generate({recipe="paladinLightsVigil"}, {}),
        "#showtooltip\n/cast [known:Light's Vigil,@mouseover,help,nodead][known:Light's Vigil,@target,help,nodead][known:Light's Vigil,@player] Light's Vigil",
        "Light's Vigil checks the talent on every mouseover-first branch")
    SetClass("HUNTER")
    for index in pairs(native) do native[index] = nil end
    Suite.db.macroOwnership = {}
    macros:Initialize(nil)
    local feign
    for _, entry in ipairs(macros:Entries()) do if entry.recipe == "hunterFeignDeath" then feign = entry end end
    equal(next(native), nil, "class pack discovery consumes no slots")
    equal(macros:Save(feign), true, "hunter can create a named combination")
    local slot = macros:Find("FS Feign Death")
    equal(native[slot].body, "#showtooltip\n/stopattack\n/stopcasting\n/petpassive\n/petfollow\n/cast Feign Death", "recall precedes Feign Death")
    local locale = GetLocale
    GetLocale = function() return "deDE" end
    equal(macros:Save(feign), false, "English-only recipe cannot overwrite a localized macro")
    GetLocale = locale
    native[slot].body = "/say manual"
    Suite.db.macroUpdates = true
    macros:Refresh(false)
    equal(native[slot].body, "/say manual", "automatic class pack refresh keeps manual edits")
    Suite.db.macroUpdates = false
end
for _, case in ipairs(cases) do
    SetClass(case[1])
    if not classes[case[1]] then
        SetClass(case[1]);Suite.db.macroOwnership = {}
        for index in pairs(native) do native[index] = nil end
        macros:Initialize(nil)
        equal(#macros:Entries(), counts[case[1]] or 18, "each supported class receives its recipes plus five shared recipes")
        equal(next(native), nil, "listing class recipes never creates a game macro")
        macros:EnsureClassRecipes();macros:EnsureClassRecipes()
        equal(#Suite.macroDB.entries, counts[case[1]] or 18, "repeated discovery never duplicates class recipes")
        for _, entry in ipairs(macros:Entries()) do
            local recipe = macros.byRecipe[entry.recipe]
            equal(not recipe.class or recipe.class == case[1], true, "class list excludes foreign recipes")
        end
        classes[case[1]] = true
    end
    local entry
    for _, candidate in ipairs(macros:Entries()) do if candidate.recipe == case[2] then entry = candidate end end
    equal(entry ~= nil, true, "researched recipe is present for its class")
    equal(#entry.name <= 16, true, "class macro name stays within native limit")
    equal(names[entry.name], nil, "class macro names remain unique in account-wide General storage")
    names[entry.name] = true
    local body, note, pending, ready = macros:Generate(entry, { incomplete = true })
    local expected
    if case[6] == "rank" then
        expected = "#showtooltip " .. case[4] .. "\n/click [nocombat] WoWForeverSuiteBuff" .. case[3]
            .. "\n/cast [combat,@mouseover,help,nodead][combat,@target,help,nodead] " .. case[4]
    elseif case[6] == "static" then expected = case[7]
    elseif case[6] == "recall" then expected = "/petpassive\n/petfollow"
    elseif case[6] == "prowl" then expected = "#showtooltip prowl\n/cast [noform:2] !cat form\n/cast [form:2] prowl"
    else
        expected = "#showtooltip " .. case[4]
        if case[6] == "cancelForm" then expected = expected .. "\n/cancelform" end
        if case[6] == "stop" then expected = expected .. "\n/stopcasting" end
        if case[6] == "stopattack" then expected = expected .. "\n/stopattack" end
        if case[6] == "petattack" then expected = expected .. "\n/petattack " .. case[5] end
        expected = expected .. "\n/cast " .. case[5] .. " " .. ((case[6] == "attack" or case[6] == "toggle") and "!" or "") .. case[4]
        if case[6] == "attack" or case[6] == "start" then expected = expected .. "\n/startattack [harm,nodead]" end
        if case[6] == "startUnstealthed" then expected = expected .. "\n/startattack [nostealth,harm,nodead]" end
    end
    equal(body, expected, "generated targeting and command order match reviewed behavior")
    equal(pending, false, "class utility does not depend on loading bags")
    equal(ready, true, "complete class utility can be explicitly created")
    equal(#body <= 255, true, "generated macro stays within native body limit")
    equal(body:find("/run", 1, true), nil, "class recipes contain no Lua execution")
    equal(body:find("/equip", 1, true), nil, "class recipes require no equipment-name edits")
    equal(macros:Save(entry), true, "explicit Create uses existing ownership-safe writer")
    local index = macros:Find(entry.name)
    equal(native[index].body, body, "client substitute confirms the exact written body")
    equal(Suite.db.macroOwnership[entry.name], body, "only confirmed text establishes macro ownership")
    if case[2] == "druidMark" then
        local previous = "#showtooltip Mark of the Wild\n/cast [@mouseover,help,nodead][help,nodead][@player] Mark of the Wild"
        native[index].body, Suite.db.macroOwnership[entry.name] = previous, previous
        macros:Refresh(false)
        equal(native[index].body, previous, "disabled updates retain the previous Mark macro")
        Suite.db.macroUpdates = true
        macros:Refresh(false)
        equal(native[index].body, body, "owned Mark updates in its existing General slot")
        equal(Suite.db.macroOwnership[entry.name], body, "updated Mark retains confirmed ownership")
        Suite.db.macroUpdates = false
    end
    local retained = macros:Initialize(Suite.macroDB)
    equal(#macros:Entries(), counts[case[1]] or 18, "reload exposes current-class recipes while retaining inactive records")
    for _, candidate in ipairs(retained.entries) do if candidate.recipe == case[2] then entry = candidate end end
    gui:Select("macros");gui.macroSelected = entry;gui:RefreshMacros()
    equal(gui.macroChoose:IsShown(), false, "spell/static class recipes hide unrelated item picker")
    equal(gui.macroCombat:IsShown(), false, "class recipes hide supply-in-combat controls")
    equal(gui.macroPreviewBody, body, "real detail pane previews generated class text")
    equal(gui.macroListHeadings[2].label.text, "− " .. case[1]:sub(1,1) .. case[1]:sub(2):lower() .. " Macros", "each class receives its own visible group")
    if case[3] then
        spells[case[3]] = "Localized " .. case[4]
        local localized = macros:Generate(entry, {})
        equal(localized:find("Localized " .. case[4], 1, true) ~= nil, true, "spell text uses client-localized names")
        for _, invalid in ipairs({ { secret = true }, "Invalid;Spell", "Invalid\nSpell", string.rep("X",101) }) do
            spells[case[3]] = invalid
            equal(macros:Save(entry), false, "unusable spell metadata cannot replace an owned macro")
            equal(native[index].body, body, "metadata failure preserves existing native text")
        end
        spells[case[3]] = nil
        equal(macros:Generate(entry, {}), nil, "missing client spell stays unavailable")
        spells[case[3]] = case[4]
    else
        C_Spell = nil
        equal(macros:Generate(entry, { incomplete = true }), body, "static class recipe requires no spell lookup or bag data")
        C_Spell = saved.api
    end
    native[index].body = "/say manually edited"
    equal(macros:Save(entry, true), false, "non-replacing saves retain manual macro edit protection")
    equal(native[index].body, "/say manually edited", "non-replacing saves preserve manual body")
    equal(macros:Save(entry), false, "class recipe needs separate approval to replace edited text")
    local _, _, approval = macros:PreviewStatus(entry, body)
    equal(macros:Save(entry, false, nil, approval), true, "confirmed Update can restore the class recipe preview")
    equal(native[index].body, body, "explicit Update restores the generated class body")
    native[index].body = body
    SetCombat(true)
    equal(macros:Save(entry), false, "class macro writes defer during combat")
    SetCombat(false)
    local class = case[1];SetClass(class == "HUNTER" and "MAGE" or "HUNTER")
    equal(macros:Save(entry), false, "another class cannot rewrite this macro")
    SetClass(class)
end
do
    local oldParse, oldLevel, oldBook, oldBank = SecureCmdOptionParse, UnitLevel, C_SpellBook, Enum.SpellBookSpellBank
    local unit, levels = "mouseover", { mouseover=17, target=18 }
    SecureCmdOptionParse = function(options)
        equal(options, "[@mouseover,help,nodead] mouseover; [@target,help,nodead] target", "living mouseover wins over target")
        return unit
    end
    Enum.SpellBookSpellBank = { Player=0 }
    UnitLevel = function(token) return levels[token] end
    local known = { [1459]=true, [1460]=true, [1461]=true }
    C_SpellBook = { IsSpellKnown=function(id, bank) return bank == 0 and known[id] == true end }
    local button = macros.byRecipe.rankBuff1459.button
    button:PreClick("LeftButton")
    equal(button.attributes.unit, "mouseover", "buff leaves the current target intact")
    equal(button.attributes.spell1, 1460, "level 17 uses rank two")
    equal(button.attributes.type1, "spell", "secure click casts a spell directly")
    button:PostClick()
    equal(button.attributes.type1, nil, "no armed spell between presses")
    unit = "target"
    button:PreClick("LeftButton")
    equal(button.attributes.unit, "target", "friendly target fallback")
    equal(button.attributes.spell1, 1461, "level 18 allows rank three")
    known[1460], levels.target = false, 17
    button:PreClick("LeftButton")
    equal(button.attributes.spell1, 1459, "skip unknown ranks")
    levels.target = {secret=true}
    button:PreClick("LeftButton")
    equal(button.attributes.type1, nil, "secret levels never reuse a previous rank")
    unit = nil
    button:PreClick("LeftButton")
    equal(button.attributes.type1, nil, "no self cast without a recipient")
    unit, levels.target = "target", 18
    SetCombat(true); button:PreClick("LeftButton"); SetCombat(false)
    equal(button.attributes.type1, nil, "lockdown cannot arm the rank button")
    SecureCmdOptionParse, UnitLevel, C_SpellBook, Enum.SpellBookSpellBank = oldParse, oldLevel, oldBook, oldBank
end
SetClass("PRIEST")
spells[527] = string.rep("M", 100)
equal(macros:Generate({ recipe = "priestDispel" }, {}), nil, "valid-sized localized name cannot overflow total macro limit")
SetClass("MAGE")
local getter = C_Spell.GetSpellInfo
C_Spell.GetSpellInfo = function() error("unavailable") end
equal(macros:Generate({ recipe = "mageCounterspell" }, {}), nil, "failed spell API cannot produce partial macro text")
C_Spell.GetSpellInfo = getter
SetClass("HUNTER");macros:Initialize(nil)
equal(#macros:Entries(), 18, "Hunter retains thirteen class recipes")
SetClass({ secret = true })
equal(#macros:Entries(), 5, "restricted class exposes only shared recipes")
SetClass("UNKNOWN")
equal(#macros:Entries(), 5, "unsupported classes receive no invented recipes")
SetClass("PRIEST");macros:Initialize(nil)
local lastItem
for index = 1, 10 do
    lastItem = macros:AddItem()
    equal(lastItem ~= nil, true, "largest class retains every custom-item slot")
end
equal(#macros:Entries(), 40, "largest class plus ten custom items fills the bounded row pool")
gui.macroCollapsed = {};gui:Select("macros");gui.macroSelected = lastItem;gui:RefreshMacros()
equal(gui.macroRows[40].entry, lastItem, "last custom item has a real row in the largest class list")
equal(gui.macroRows[40]:IsShown(), true, "last row remains available in the expanded list")
equal(macros:AddItem(), nil, "larger class library retains the ten-item limit")
for id in pairs(spells) do spells[id] = nil end
for id, value in pairs(originalSpells) do spells[id] = value end
SetClass("HUNTER")
Suite.macroDB, Suite.db.macroOwnership, Suite.db.macroUpdates = saved.db, saved.ownership, saved.updates
gui.macroSelected, gui.macroCollapsed, macros.snapshot = saved.selected, saved.collapsed, saved.snapshot
C_Spell = saved.api
