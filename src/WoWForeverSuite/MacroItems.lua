local _, Suite = ...
local Items = { requested = {} }
Suite.MacroItems = Items

local foodCandidates = {}
for _, id in ipairs(Suite.MacroFoodCandidates) do foodCandidates[id] = true end
-- These tooltips describe recovery, but their use action deploys a feast or
-- activates equipped gear instead of directly consuming carried food/drink.
local recoveryExclusions = { [238641] = true, [238642] = true, [273137] = true }

local function Number(value)
    return Suite.IsReadable(value) and type(value) == "number" and value == value and value >= 0 and value < math.huge
end
local function Text(value)
    return Suite.IsReadable(value) and type(value) == "string"
end
Items.Number, Items.Text = Number, Text

-- Ordinary stone tiers and weapon subclass IDs are game data, not localized names.
local stones = {
    [2862] = { "sharp", 1 }, [2863] = { "sharp", 2 }, [2871] = { "sharp", 3 },
    [7964] = { "sharp", 4 }, [12404] = { "sharp", 5 },
    [3239] = { "blunt", 1 }, [3240] = { "blunt", 2 }, [3241] = { "blunt", 3 },
    [7965] = { "blunt", 4 }, [12643] = { "blunt", 5 },
}
local families = { [0] = "sharp", [1] = "sharp", [6] = "sharp", [7] = "sharp", [8] = "sharp", [15] = "sharp",
    [4] = "blunt", [5] = "blunt", [10] = "blunt", [13] = "blunt" }
local healthstones = { [5512] = true, [5511] = true, [5509] = true, [5510] = true, [9421] = true,
    [19004] = true, [19005] = true, [19006] = true, [19007] = true, [19008] = true, [19009] = true,
    [19010] = true, [19011] = true, [19012] = true, [19013] = true, [22103] = true, [22104] = true,
    [22105] = true, [224464] = true }

-- Seasonal recovery supplies from client item data. Some use subclass 8 instead
-- of Food & Drink (5); still require a readable restorative tooltip.
local eventFoods = {
    [20388] = true, [20389] = true, [20390] = true, -- Hallow's End candy
    [19696] = true, [19994] = true, [19995] = true, [19996] = true, [19997] = true, -- Harvest Festival
    [17344] = true, [17404] = true, [17406] = true, [17407] = true, [17408] = true, -- Winter Veil
    [21215] = true, [21235] = true, [21241] = true,
    [21537] = true, -- Lunar Festival dumplings
}

local function Read(callback, ...)
    if type(callback) ~= "function" then return nil end
    local ok, value = pcall(callback, ...)
    if ok and Suite.IsReadable(value) then return value end
end

function Items:Request(id)
    if self.requested[id] or not C_Item or type(C_Item.RequestLoadItemDataByID) ~= "function" then return end
    self.requested[id] = true
    if not pcall(C_Item.RequestLoadItemDataByID, id) then self.requested[id] = nil end
end

-- Scheduled scans keep only current inventory metadata. Invalidate matching
-- records even during combat. Only consult public load state for duplicate loads.
function Items:Invalidate(event, value, success)
    if event == "ITEM_DATA_LOAD_RESULT" and Suite.CountItemLoad then
        Suite.CountItemLoad("MacroItems", self.descriptions and (not Number(value) or self.descriptions[value]), value)
    end
    if not self.descriptions then return end
    if (event == "ITEM_DATA_LOAD_RESULT" or event == "TOOLTIP_DATA_UPDATE") and Number(value) then
        local id = event == "ITEM_DATA_LOAD_RESULT" and value or self.tokens and self.tokens[value]
        if id and self.descriptions[id] then
            local entry = self.descriptions[id]
            if event == "ITEM_DATA_LOAD_RESULT" and Suite.IsReadable(success) and success == true
                and entry.loaded and Suite.Items:ConfirmLoad(id, self) then
                if Suite.CountActivity then
                    Suite.CountActivity("supplyLoadSkip")
                    if entry.noSpell then Suite.CountActivity("supplyNoSpellSkip") end
                end
                return
            end
            if Suite.CountActivity then
                Suite.CountActivity(entry.noSpell and "supplyNoSpellInvalidation"
                    or entry.loaded and "supplyConfirmedInvalidation" or "supplyUnconfirmedInvalidation")
            end
            if entry.token and self.tokens and self.tokens[entry.token] == id then
                self.tokens[entry.token] = nil
                if Suite.CountWork then Suite.CountWork("supplyTokenPruned") end
            end
            self.descriptions[id] = nil
            if Suite.CountActivity then Suite.CountActivity(event == "ITEM_DATA_LOAD_RESULT" and "supplyItemInvalidation" or "supplyTooltipInvalidation") end
            if Suite.CountWork then Suite.CountWork("supplyInvalidations") end
        end
        return
    end
    self.supplyRows, self.descriptions, self.tokens = nil, nil, nil
    self.freeDescriptions, self.freeFirst, self.freeLinks = nil, nil, nil
    if Suite.CountWork then Suite.CountWork("supplyCacheResets") end
end

function Items:WatchCache()
    if self.cacheEvents ~= nil then return self.cacheEvents ~= false end
    if not CreateFrame then return false end
    local frame = CreateFrame("Frame")
    frame:SetScript("OnEvent", function(_, event, value, success) self:Invalidate(event, value, success) end)
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "ITEM_DATA_LOAD_RESULT", "TOOLTIP_DATA_UPDATE" }) do
        local ok, accepted = pcall(frame.RegisterEvent, frame, event)
        if not ok or not Suite.IsReadable(accepted) or accepted == false then
            frame:UnregisterAllEvents()
            self.cacheEvents = false
            return false
        end
    end
    self.cacheEvents = frame
    return true
end

local tooltipFields = { "leftText", "rightText" }
local function Tooltip(id, bag, slot)
    local api = C_TooltipInfo or {}
    if Suite.CountWork then Suite.CountWork("supplyTooltipReads") end
    local data = bag ~= nil and Read(api.GetBagItem, bag, slot) or Read(api.GetItemByID, id)
    if type(data) ~= "table" or not Suite.IsReadable(data.lines) or type(data.lines) ~= "table" then return nil end
    local words = {}
    for _, line in ipairs(data.lines) do
        if not Suite.IsReadable(line) or type(line) ~= "table" then return nil end
        for _, field in ipairs(tooltipFields) do
            local value = line[field]
            if not Suite.IsReadable(value) then return nil end
            if Text(value) then words[#words + 1] = value end
        end
    end
    if #words == 0 then return nil end
    local matching = Suite.IsReadable(data.id) and data.id == id
    if Suite.CountActivity then
        if not Number(data.dataInstanceID) then Suite.CountActivity("supplyMissNoToken") end
        if #words < 2 then Suite.CountActivity("supplyMissSparse") end
        if not matching then Suite.CountActivity("supplyMissIdentity") end
    end
    -- Tooltip values can have their own inline colors and wrapped use text.
    -- Match the visible words, not the formatting around restoration amounts.
    return table.concat(words, " "):gsub("|cn[%w_]+:", ""):gsub("|c%x%x%x%x%x%x%x%x", "")
        :gsub("|r", ""):gsub("|n", " "):gsub("%s+", " "):lower(),
        Number(data.dataInstanceID) and data.dataInstanceID or nil, #words >= 2 and matching
end

local function Restoration(description, resource)
    local result = 0
    local function Value(value) return tonumber((value:gsub(",", ""))) or 0 end
    for low, high in description:gmatch("restores?%s+([%d,%.]+)%s+to%s+([%d,%.]+)%s+" .. resource) do
        result = math.max(result, (Value(low) + Value(high)) / 2)
    end
    for amount in description:gmatch("restores?%s+([%d,%.]+)%s+" .. resource) do result = math.max(result, Value(amount)) end
    for amount in description:gmatch("and%s+([%d,%.]+)%s+" .. resource) do result = math.max(result, Value(amount)) end
    -- A shared amount can name this resource second (for example Tessa's
    -- "720 to 880 mana and health"). Do not borrow separately stated amounts.
    local other = resource == "health" and "mana" or "health"
    local shared = other .. "%s+and%s+" .. resource .. "%f[%A]"
    for low, high in description:gmatch("restores?%s+([%d,%.]+)%s+to%s+([%d,%.]+)%s+" .. shared) do
        result = math.max(result, (Value(low) + Value(high)) / 2)
    end
    for amount in description:gmatch("restores?%s+([%d,%.]+)%s+" .. shared) do
        result = math.max(result, Value(amount))
    end
    -- Scorpid Surprise uses "Heals ... damage" rather than "Restores ... health".
    if resource == "health" then
        for amount in description:gmatch("heals?%s+([%d,%.]+)%s+damage") do
            result = math.max(result, Value(amount))
        end
    end
    -- Percentage items are classified, but never converted using restricted player health/power.
    return result
end

local function PercentRestoration(description, resource)
    -- Normalize only public tooltip wording; never read maximum player resources.
    local text = description:gsub("maximum ", ""):gsub("max ", ""):gsub("total ", ""):gsub("of your ", "")
    local other = resource == "health" and "mana" or "health"
    for _, prefix in ipairs({ "restores?%s+", "and%s+" }) do
        for amount, resources in text:gmatch(prefix .. "([%d%.]+)%%%s+([%a%s]+)") do
            if (tonumber(amount) or 0) > 0 and (resources:match("^" .. resource .. "%f[%A]")
                or resources:match("^" .. other .. "%s+and%s+" .. resource .. "%f[%A]")) then return true end
        end
    end
    return false
end

local function CookingReagent(class, subclass)
    return class == 7 and subclass == 8
end

function Items:Read(id, bag, slot, level, english, cache, link)
    if not Number(id) or id < 1 or id > 10000000 or id % 1 ~= 0 then return nil, true end
    if not C_Item or type(C_Item.GetItemInfo) ~= "function" then return nil, true end
    local ok, name, _, quality, itemLevel, required, _, _, _, _, _, _, class, subclass = pcall(C_Item.GetItemInfo, id)
    if not ok or not Text(name) or not Number(required) or not Number(class) or not Number(subclass) then
        self:Request(id)
        return nil, true, class, subclass
    end
    self.requested[id] = nil
    if not Number(level) then return nil, true, class, subclass end
    if required > level or class == 9 then return nil end
    if type(C_Item.GetItemSpell) ~= "function" then return nil, true, class, subclass end
    local spellOK, spell = pcall(C_Item.GetItemSpell, id)
    if not spellOK or not Suite.IsReadable(spell) then return nil, true, class, subclass end
    if not Text(spell) or spell == "" then
        if spell == nil and cache and Text(link) and tonumber(link:match("item:(%d+)")) == id then
            cache[id] = { link = link, noSpell = true, loaded = Read(C_Item.IsItemDataCachedByID, id) == true }
        end
        return nil
    end
    local item = { id = id, name = name, class = class, subclass = subclass, quality = Number(quality) and quality or 0,
        level = Number(itemLevel) and itemLevel or required, eventFood = eventFoods[id] == true,
        flags = {}, health = 0, mana = 0 }
    -- Cache the parsed description only. The stack count and comparison
    -- fields belong to this scan, never to a previous snapshot.
    local previous = cache and self.descriptions and self.descriptions[id]
    if previous and not previous.noSpell and Text(link) and previous.link == link and previous.spell == spell
        and previous.name == name and previous.class == class and previous.subclass == subclass then
        item.health, item.mana = previous.health, previous.mana
        item.conjured, item.experienceBonus = previous.conjured, previous.experienceBonus
        item.family, item.tier = previous.family, previous.tier
        for key, value in pairs(previous.flags) do item.flags[key] = value end
        cache[id] = previous
        return item
    end
    if stones[id] then item.family, item.tier = unpack(stones[id]) end
    if healthstones[id] then item.flags.healthstone = true end
    if class == 0 and subclass == 7 then item.flags.bandage = true end
    if Suite.CountActivity then
        Suite.CountActivity(not cache and "supplyTooltipDirect" or not Text(link) and "supplyTooltipNoLink"
            or previous and "supplyTooltipChanged" or "supplyTooltipUncached")
    end
    local description, token, populated = Tooltip(id, bag, slot)
    if Suite.CountActivity and not description then Suite.CountActivity("supplyTooltipPending") end
    if english and description then
        item.flags.weaponCoating = description:find("weapon", 1, true) ~= nil
            and description:find("permanent", 1, true) == nil
    end
    if english and description then
        local lower = name:lower()
        item.conjured = lower:find("conjured", 1, true) ~= nil
        item.health, item.mana = Restoration(description, "health"), Restoration(description, "mana")
        local restoresHealth = item.health > 0 or PercentRestoration(description, "health")
        local restoresMana = item.mana > 0 or PercentRestoration(description, "mana")
        -- Forever's edible raw fish can be Trade Goods / Cooking, rather than
        -- Consumable / Food & Drink. Require the native eating instruction too.
        local edibleReagent = CookingReagent(class, subclass)
            and description:find("must remain seated while eating", 1, true) ~= nil
        local listedRecovery = foodCandidates[id] and (class == 0 or class == 7 or class == 12)
            and (description:find("must remain seated while eating", 1, true)
            or description:find("must remain seated while drinking", 1, true))
        if not recoveryExclusions[id] and (class == 0 and (subclass == 5 or item.eventFood) or edibleReagent or listedRecovery) then
            item.flags.food = restoresHealth
            -- Read the actual Forever bonus, not the food's name, source, or
            -- generic Well Fed text. This covers newly discovered foods too.
            local bonus = description:match("experience gained from kills is increased by ([%d%.]+)%%")
                or description:match("experience gained from kills increased by ([%d%.]+)%%")
            item.experienceBonus = restoresHealth and tonumber(bonus) or 0
            if not Number(item.experienceBonus) then item.experienceBonus = 0 end
            -- Forever teas/smoothies restore mana and grant Well Fed/XP buffs.
            -- Buff wording must not exclude an otherwise valid drink.
            if not edibleReagent or listedRecovery then item.flags.water = restoresMana end
        elseif class == 0 and subclass == 1 then
            local special = lower:find("sleep", 1, true) or lower:find("wildvine", 1, true)
                or description:find("asleep", 1, true)
            if not special then item.flags.healing, item.flags.mana = restoresHealth, restoresMana end
        end
    elseif english and (class == 0 and (subclass == 5 or subclass == 1 or item.eventFood)
        or CookingReagent(class, subclass) or foodCandidates[id]) then
        return item, true, class, subclass -- Keep actions that depend on this incomplete tooltip.
    end
    local classified = item.flags.food or item.flags.water or item.flags.healing or item.flags.mana
        or item.flags.weaponCoating or item.flags.bandage or item.family
    local loaded = cache and token and Read(C_Item and C_Item.IsItemDataCachedByID, id) == true
    -- Reuse non-recovery uses only with a populated, matching
    -- tooltip and invalidation token. Incomplete recovery items must retry.
    local recovery = class == 0 and (subclass == 1 or subclass == 5)
    -- Negative recovery classifications need positive evidence of another use.
    -- A name, flavor text or a partial restoration line alone is insufficient.
    local potionEffect, confirmedEffect
    if recovery and subclass == 1 and description and english and not classified then
        local stat = description:match("use: increases ([a-z]+) by %d")
        if stat == "armor" or stat == "strength" or stat == "agility" or stat == "stamina"
            or stat == "intellect" or stat == "spirit" or stat == "defense" then
            confirmedEffect = stat == "armor" and "potionArmor" or "potionAttribute"
        elseif description:match("use: increases swim speed by %d+%%")
            or description:match("use: increases swimming speed by %d+%%")
            or description:match("use: increases run speed by %d+%%")
            or description:match("use: increases speed by %d+%%") then confirmedEffect = "potionSpeed"
        elseif description:match("use: allows the imbiber to breathe water for %d")
            or description:match("use: allows you to breathe underwater for %d") then confirmedEffect = "potionBreathing"
        elseif description:match("use: cures up to %d+ poison") then confirmedEffect = "potionCure"
        elseif description:match("use: increases %a+ resistance by %d") then confirmedEffect = "potionResistance"
        elseif description:match("use: increases attack power by %d") then confirmedEffect = "potionAttackPower"
        elseif description:find("use: removes all ", 1, true) and description:find("effects", 1, true) then
            confirmedEffect = "potionDispel"
        end
        if confirmedEffect then potionEffect = confirmedEffect
        elseif description:find("invisib", 1, true) then potionEffect = "potionInvisibility"
        elseif description:find("absorbs ", 1, true) then potionEffect = "potionAbsorb"
        elseif description:find("free action", 1, true) or description:find("immune to", 1, true) then potionEffect = "potionImmunity"
        elseif description:find("rage", 1, true) then potionEffect = "potionRage"
        elseif description:find("reduces ", 1, true) then potionEffect = "potionReduction"
        elseif description:find("increases ", 1, true) then potionEffect = "potionIncrease" end
        if Suite.CountActivity then
            Suite.CountActivity(potionEffect or description:find("restor", 1, true) and "potionRestoration"
                or description:find("use:", 1, true) and "potionOtherUse" or "potionMissingUse")
        end
    end
    local alternative = recovery and loaded and populated and english and description
        and description:find("use:", 1, true) and (confirmedEffect or recoveryExclusions[id]
            or description:find("increases your ", 1, true) or description:find("increases movement speed", 1, true)
            or description:find("grants immunity", 1, true)
            or subclass == 1 and (description:find("use: absorbs ", 1, true)
                or description:find("use: makes you invisible", 1, true)
                or description:find("use: makes you immune to", 1, true)
                or description:find("use: increases rage", 1, true)))
        and not description:find("restor", 1, true) and not description:find("heal", 1, true)
        and not description:find("mana", 1, true) and not description:find("seated", 1, true)
    local other = loaded and populated and (not recovery or alternative) and not CookingReagent(class, subclass)
        and not foodCandidates[id] and not item.eventFood
    if Suite.CountActivity and cache and description and not classified and not other then
        if recovery then
            if subclass == 1 then
                Suite.CountActivity(description:find("mana", 1, true) and "potionMissMana"
                    or description:find("heal", 1, true) and "potionMissHeal"
                    or description:find("restor", 1, true) and "potionMissRestore"
                    or description:find("damage", 1, true) and "potionMissDamage"
                    or description:find("speed", 1, true) and "potionMissSpeed" or "potionMissUnknown")
            end
            Suite.CountActivity(subclass == 5 and "recoveryFoodMiss" or "recoveryPotionMiss")
            Suite.CountActivity(not token and "recoveryNoToken" or not loaded and "recoveryNotLoaded"
                or not populated and "recoveryIncomplete" or not english and "recoveryLocale" or "recoveryUncertainUse")
        end
        Suite.CountActivity(recovery and "supplyMissRecovery" or CookingReagent(class, subclass) and "supplyMissCooking"
            or not loaded and "supplyMissUnconfirmed" or "supplyMissOther")
    end
    if cache and description and Text(link) and #link <= 4096 and tonumber(link:match("item:(%d+)")) == id
        and (classified or other) then
        if Suite.CountActivity and recovery then Suite.CountActivity(classified and "recoveryPositive" or "recoveryAlternate") end
        cache[id] = { loaded = loaded, other = not classified, recovery = recovery,
            token = token, link = link, spell = spell, name = name, class = class, subclass = subclass,
            health = item.health, mana = item.mana, conjured = item.conjured, experienceBonus = item.experienceBonus,
            family = item.family, tier = item.tier, flags = item.flags }
    end
    return item
end

local function Better(candidate, current, kind)
    if not current then return true end
    if kind == "food" then
        local bonus, previous = candidate.experienceBonus or 0, current.experienceBonus or 0
        if bonus ~= previous then return bonus > previous end
    end
    if kind == "food" or kind == "water" then
        if candidate.conjured ~= current.conjured then return candidate.conjured == true end
        if candidate.eventFood ~= current.eventFood then return candidate.eventFood == true end
    end
    local resource = (kind == "water" or kind == "mana") and "mana" or "health"
    if candidate[resource] ~= current[resource] then return candidate[resource] > current[resource] end
    if candidate.level ~= current.level then return candidate.level > current.level end
    if candidate.quality ~= current.quality then return candidate.quality > current.quality end
    return candidate.id > current.id
end

local function Pending(snapshot, id, class, subclass)
    snapshot.pendingByID[id] = true
    if foodCandidates[id] then snapshot.pending.food, snapshot.pending.water = true, true end
    -- A readable ID identifies ordinary stones/Healthstones without guessing from names.
    if stones[id] then snapshot.pending[stones[id][1]] = true end
    if healthstones[id] then snapshot.pending.healthstone = true end
    if not Suite.IsReadable(class) or not Suite.IsReadable(subclass) then
        snapshot.incomplete = true
        return
    end
    if (not Number(class) or not Number(subclass)) and C_Item and type(C_Item.GetItemInfoInstant) == "function" then
        local ok, _, _, _, _, _, instantClass, instantSubclass = pcall(C_Item.GetItemInfoInstant, id)
        if not ok or not Suite.IsReadable(instantClass) or not Suite.IsReadable(instantSubclass) then
            snapshot.incomplete = true
            return
        end
        class, subclass = instantClass, instantSubclass
    end
    -- Missing full metadata for gear/reagents must not freeze unrelated recipes.
    -- Unknown classes still pause recovery choices that could depend on this item.
    if CookingReagent(class, subclass) then snapshot.pending.food = true end
    if not Number(class) or class == 0 then
        if not Number(class) or not Number(subclass) or subclass == 5 or eventFoods[id] then
            snapshot.pending.food, snapshot.pending.water = true, true
        end
        if not Number(class) or not Number(subclass) or subclass == 1 then
            snapshot.pending.healing, snapshot.pending.mana = true, true
        end
        if not Number(class) or not Number(subclass) or subclass == 7 then snapshot.pending.bandage = true end
    end
end

local function ByName(a, b)
    return a.name:lower() < b.name:lower()
end

function Items:Scan(pass)
    if pass and pass.supplies and not InCombatLockdown() then
        if Suite.CountWork then
            Suite.CountWork("supplySharedHits")
            if pass.supplies.incomplete or next(pass.supplies.pendingByID or {}) then Suite.CountWork("supplyPendingSharedHits") end
        end
        return pass.supplies
    end
    local reader = pass and pass.read
    if reader and Suite.CountWork then
        if pass.campScan and not pass.macroScan then Suite.CountWork("campMacroShared") end
        pass.macroScan = true
    end
    local snapshot = { list = {}, byID = {}, best = {}, pending = {}, pendingByID = {}, incomplete = false,
        carried = {}, carriedByID = {}, carriedIncomplete = false }
    if InCombatLockdown() then snapshot.incomplete = true; return snapshot end
    local level = Read(UnitLevel, "player")
    local locale = Read(GetLocale)
    snapshot.english = locale == "enUS" or locale == "enGB"
    local descriptions
    if pass and Number(level) and Text(locale) and self:WatchCache() then
        if self.cacheLevel ~= level or self.cacheLocale ~= locale then
            self:Invalidate("context")
            self.cacheLevel, self.cacheLocale = level, locale
        end
        descriptions, self.freeDescriptions = self.freeDescriptions or {}, nil
    end
    -- Validate occupied slots on every pass. Group duplicate stacks before
    -- updating rows so totals never mutate a snapshot held by another module.
    local previous = descriptions and self.supplyRows
    if pass then self.supplyRows = nil end
    if Suite.CountWork then
        Suite.CountWork("supplySlotScans")
        Suite.CountWork(pass and "supplyScheduledScans" or "supplyDirectScans")
    end
    -- Only these two work arrays are private. The snapshot and slot maps
    -- may still be in use by other consumers after this scan.
    if Suite.CountActivity then
        local now = Read(GetTime)
        if Number(now) then
            if self.lastProfileScan and now >= self.lastProfileScan and now - self.lastProfileScan <= 1 then
                Suite.CountActivity("supplyRepeatScan")
            end
            self.lastProfileScan = now
        end
    end
    local ids, counts = self.scanIDs or {}, self.scanCounts or {}
    self.scanIDs, self.scanCounts = nil, nil
    local first, links = self.freeFirst or {}, self.freeLinks or {}
    self.freeFirst, self.freeLinks = nil, nil
    if Suite.CountWork then Suite.CountWork(previous and "supplyPriorRows" or "supplyColdRows") end
    local api = C_Container or {}
    local maximum = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS
    if not Number(maximum) then maximum = 4 end
    for bag = 0, math.min(5, maximum) do
        local slots = Read(pass and pass.slots or api.GetContainerNumSlots, bag)
        if not Number(slots) or slots > 200 or slots % 1 ~= 0
            or slots == 0 and not Suite.Inventory:IsEmptyBagSlot(bag) then
            snapshot.incomplete, snapshot.carriedIncomplete, snapshot.unknownSlot = true, true, true
            return snapshot
        end
        for slot = 1, math.min(200, slots) do
            if Suite.CountActivity then Suite.CountActivity("supplySlotRead") end
            local ok, info = false, nil
            if type(api.GetContainerItemInfo) == "function" then ok, info = pcall(reader or api.GetContainerItemInfo, bag, slot) end
            if not ok or not Suite.IsReadable(info) then snapshot.incomplete, snapshot.unknownSlot = true, true
            elseif info == nil then
                local read, id = false, nil
                if type(api.GetContainerItemID) == "function" then read, id = pcall(pass and pass.readID or api.GetContainerItemID, bag, slot) end
                -- Missing item information is not proof that an occupied slot is empty.
                if not read or not Suite.IsReadable(id) or id ~= nil then
                    snapshot.incomplete = true
                    if read and Number(id) and id > 0 then
                        snapshot.pendingByID[id] = true
                        self:Request(id)
                    else snapshot.unknownSlot = true end
                end
            else
                if type(info) ~= "table" or not Number(info.itemID) or not Number(info.stackCount) then
                    snapshot.incomplete, snapshot.unknownSlot = true, true
                elseif info.stackCount > 0 then
                    local id = info.itemID
                    if not first[id] then
                        ids[#ids + 1] = id
                        first[id] = bag * 1024 + slot
                        if Text(info.hyperlink) and #info.hyperlink > 0 and #info.hyperlink <= 4096 then
                            links[id] = info.hyperlink
                        end
                    end
                    counts[id] = (counts[id] or 0) + info.stackCount
                end
            end
        end
    end

    local reused = 0
    local same = previous and #ids == #previous.snapshot.carried
    local sameOrder = same
    for _, id in ipairs(ids) do
        local key, link, count = first[id], links[id], counts[id]
        local old = previous and previous.first[id] == key and link and previous.links[id] == link
            and previous.snapshot.carriedByID[id]
        local choice = old and old.count == count and old
        if not choice then
            local name = old and old.name or (C_Item and Read(C_Item.GetItemInfo, id))
            if Text(name) and #name > 0 and #name <= 128 and not name:find("[%c|]") then
                choice = { id = id, name = name, count = count }
            else
                snapshot.carriedIncomplete = true
                snapshot.pendingByID[id] = true
                self:Request(id)
            end
        end
        if choice then snapshot.carriedByID[id] = choice end
        local priorChoice = sameOrder and previous.snapshot.carriedByID[id]
        if not choice or not priorChoice or priorChoice.name ~= choice.name then sameOrder = false end

        -- Only confirmed descriptions are reusable. An absent use spell or
        -- pending tooltip may become available even when the link is unchanged.
        local cached = old and self.descriptions[id]
        local item = cached and old.count == count and previous.snapshot.byID[id] or nil
        local inactive = false
        if cached and cached.noSpell and C_Item and type(C_Item.GetItemSpell) == "function" then
            local ok, spell = pcall(C_Item.GetItemSpell, id)
            inactive = ok and Suite.IsReadable(spell) and spell == nil
            if inactive and old.count ~= count and Suite.CountWork then Suite.CountWork("supplyCountReuse") end
        end
        -- A count change only affects the row. Keep the previous snapshot
        -- immutable and retain the validated description and read-only flags.
        if not item and cached and cached.loaded and not cached.noSpell and previous.snapshot.byID[id]
            and Read(C_Item and C_Item.GetItemSpell, id) == cached.spell then
            item = {}
            for field, value in pairs(previous.snapshot.byID[id]) do item[field] = value end
            item.count = count
            if Suite.CountActivity then Suite.CountActivity("supplyCountCopy") end
        end
        if item or inactive then
            descriptions[id] = cached
            if cached.recovery and Suite.CountActivity then Suite.CountActivity("recoveryReuse") end
            if cached.other and Suite.CountActivity then Suite.CountActivity("supplyOtherReuse") end
            reused = reused + 1
        else
            local pending, class, subclass
            item, pending, class, subclass = self:Read(id, math.floor(key / 1024), key % 1024,
                level, snapshot.english, descriptions, link)
            if pending then Pending(snapshot, id, class, subclass) end
            if item then item.count = count end
        end
        if same and (not old or choice ~= old or item ~= previous.snapshot.byID[id]) then same = false end
        if item then
            snapshot.list[#snapshot.list + 1], snapshot.byID[id] = item, item
            for kind, usable in pairs(item.flags) do
                if usable and Better(item, snapshot.best[kind], kind) then snapshot.best[kind] = item end
                -- The aura can change while this inventory snapshot stays valid.
                if usable and kind == "food" and item.conjured and Better(item, snapshot.mageFood, kind) then
                    snapshot.mageFood = item
                end
            end
        end
    end
    -- Quantities and the best supply can change without changing the
    -- alphabetical order. Only copy current rows into the new snapshot.
    if sameOrder then
        for i, choice in ipairs(previous.snapshot.carried) do
            snapshot.carried[i] = snapshot.carriedByID[choice.id]
        end
        if Suite.CountWork then Suite.CountWork("supplyOrderReuse") end
    else
        for _, id in ipairs(ids) do
            local choice = snapshot.carriedByID[id]
            if choice then snapshot.carried[#snapshot.carried + 1] = choice end
        end
        if Suite.CountWork then Suite.CountWork("supplyOrderBuild") end
    end
    if Suite.CountWork then
        Suite.CountWork(reused > 0 and "supplyIncrementalScans" or "supplyFullScans")
        Suite.CountWork("supplyRowHits", reused)
        Suite.CountWork("supplyRowReads", #ids - reused)
    end
    for index = #ids, 1, -1 do counts[ids[index]], ids[index] = nil, nil end
    self.scanIDs, self.scanCounts = ids, counts
    if descriptions then
        local tokens = self.tokens or {}
        for token in pairs(tokens) do tokens[token] = nil end
        for id, entry in pairs(descriptions) do
            if entry.token then tokens[entry.token] = id end
        end
        -- Only private lookup maps are recycled. The item records and
        -- snapshots handed to consumers must remain immutable.
        if self.descriptions then
            for id in pairs(self.descriptions) do self.descriptions[id] = nil end
            self.freeDescriptions = self.descriptions
            if Suite.CountWork then Suite.CountWork("supplyMapReuse") end
        end
        self.descriptions, self.tokens = descriptions, tokens
    end
    local complete = not snapshot.incomplete and not snapshot.carriedIncomplete and not next(snapshot.pendingByID)
    if same and complete then
        if Suite.CountWork then Suite.CountWork("supplySnapshotHits") end
        snapshot = previous.snapshot
    else
        table.sort(snapshot.list, ByName)
        if not sameOrder then table.sort(snapshot.carried, ByName) end
    end
    if pass then
        -- All consumers in one synchronous batch see the same pending flags.
        -- Only complete results may outlive the batch as cached rows.
        pass.supplies = snapshot
        -- Borrow the current locations only within this synchronous read pass.
        if complete and reader then pass.supplyFirst = first end
        if complete then
            -- Never retire requests on a partial view of the bags.
            for id in pairs(self.requested) do
                if not first[id] then
                    self.requested[id] = nil
                    if Suite.CountWork then Suite.CountWork("supplyRequestPruned") end
                end
            end
        end
        if previous then
            for id in pairs(previous.first) do previous.first[id], previous.links[id] = nil, nil end
            self.freeFirst, self.freeLinks = previous.first, previous.links
        end
        if complete and descriptions then
            self.supplyRows = { first = first, links = links, snapshot = snapshot }
        end
    end
    return snapshot
end

function Items:WeaponStone(snapshot, slot, preferred)
    if type(GetInventoryItemID) ~= "function" or not C_Item or type(C_Item.GetItemInfoInstant) ~= "function" then
        return nil, "Weapon data is unavailable.", true
    end
    local ok, id = pcall(GetInventoryItemID, "player", slot)
    if not ok or not Suite.IsReadable(id) then return nil, "Weapon data is unavailable.", true end
    if id == nil then return nil, "No weapon equipped in this hand." end
    if not Number(id) or id < 1 then return nil, "Weapon data is unavailable.", true end
    local read, _, _, _, _, _, class, subclass = pcall(C_Item.GetItemInfoInstant, id)
    if not read or not Number(class) or not Number(subclass) then
        if snapshot.pendingByID then
            snapshot.pendingByID[id] = true
            self:Request(id)
        end
        return nil, "Weapon data is loading.", true
    end
    local family = class == 2 and families[subclass]
    if not family then return nil, "This hand has no weapon that takes an ordinary stone." end
    if preferred and preferred.family == family then return preferred end
    if snapshot.pending and snapshot.pending[family] then return nil, "Matching stone data is loading. Existing text is kept.", true end
    local chosen
    for _, item in ipairs(snapshot.list) do
        if item.family == family and (not chosen or item.tier > chosen.tier) then chosen = item end
    end
    return chosen, chosen and (chosen.name .. " matches this weapon.")
        or (family == "sharp" and "Carry a sharpening stone, or choose an oil or poison." or "Carry a weightstone, or choose an oil or poison.")
end

function Items:PetCanEat(id)
    if InCombatLockdown() then return nil, "Choose pet food after combat." end
    if not Number(id) or id < 1 or id > 10000000 or id % 1 ~= 0 then return nil, "Food item information is unavailable." end
    local exists = Read(UnitExists, "pet")
    if exists == false then return nil, "Call your pet to choose food it can eat." end
    if exists ~= true then return nil, "Active pet information is unavailable." end
    if not C_PetInfo or type(C_PetInfo.CanPetEatItem) ~= "function" then
        return nil, "Pet food filtering is unavailable in this client."
    end
    local result = Read(C_PetInfo.CanPetEatItem, id)
    if result == true or result == false then return result end
    return nil, "Pet food information is loading or unavailable."
end

function Items:PetFoodChoices(snapshot)
    local choices, note = {}, nil
    if InCombatLockdown() then return choices, "Choose pet food after combat." end
    -- Establish availability even with empty bags, without passing a dummy item
    -- to the native predicate. Neither unknown identity nor missing APIs permits
    -- an unfiltered fallback.
    local exists = Read(UnitExists, "pet")
    if exists == false then return choices, "Call your pet to choose food it can eat." end
    if exists ~= true then return choices, "Active pet information is unavailable." end
    if not C_PetInfo or type(C_PetInfo.CanPetEatItem) ~= "function" then
        return choices, "Pet food filtering is unavailable in this client."
    end
    for _, item in ipairs(snapshot.carried or {}) do
        local accepted, problem = self:PetCanEat(item.id)
        if accepted == true then choices[#choices + 1] = item
        elseif accepted == nil then note = problem end
    end
    if snapshot.incomplete or snapshot.carriedIncomplete then note = "Some carried item data is loading or unavailable." end
    return choices, note or (#choices == 0 and "No carried food matches your active pet." or nil)
end

function Items:IsWeaponCoating(item)
    if not Suite.IsReadable(item) or type(item) ~= "table" then return false end
    if Number(item.id) and stones[item.id] then return true end
    if Text(item.family) and (item.family == "sharp" or item.family == "blunt") then return true end
    if not Number(item.class) or not Number(item.subclass) or item.class ~= 0 or item.subclass ~= 6 or not Text(item.name) then return false end
    local lower = item.name:lower()
    if lower:find("armor kit", 1, true) then return false end
    local flags = item.flags
    return (Suite.IsReadable(flags) and type(flags) == "table" and Suite.IsReadable(flags.weaponCoating) and flags.weaponCoating == true)
        or lower:match("%f[%a]oil$") ~= nil or lower:match("%f[%a]poison%f[%A]") ~= nil
end

function Items:Choices(snapshot, recipe)
    if recipe == "hunterPet" then return self:PetFoodChoices(snapshot) end
    local choices = {}
    for _, item in ipairs(snapshot.list) do
        local recovery = recipe == "food" or recipe == "water"
        local weapon = recipe == "mainhand" or recipe == "offhand"
        if recipe == "item" or recovery and not recoveryExclusions[item.id] and (item.class == 0 and (item.subclass == 5 or item.eventFood)
                or foodCandidates[item.id] and item.flags[recipe]
                or recipe == "food" and CookingReagent(item.class, item.subclass) and item.flags.food)
            or recipe == "bandage" and item.flags.bandage
            or weapon and self:IsWeaponCoating(item) then
            choices[#choices + 1] = item
        end
    end
    return choices
end
