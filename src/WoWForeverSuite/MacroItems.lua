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
    pcall(C_Item.RequestLoadItemDataByID, id)
end

local function Tooltip(id, bag, slot)
    local api = C_TooltipInfo or {}
    local data = bag ~= nil and Read(api.GetBagItem, bag, slot) or Read(api.GetItemByID, id)
    if type(data) ~= "table" or not Suite.IsReadable(data.lines) or type(data.lines) ~= "table" then return nil end
    local words = {}
    for _, line in ipairs(data.lines) do
        if not Suite.IsReadable(line) or type(line) ~= "table" then return nil end
        for _, field in ipairs({ "leftText", "rightText" }) do
            local value = line[field]
            if not Suite.IsReadable(value) then return nil end
            if Text(value) then words[#words + 1] = value end
        end
    end
    if #words == 0 then return nil end
    -- Tooltip values can have their own inline colors and wrapped use text.
    -- Match the visible words, not the formatting around restoration amounts.
    return table.concat(words, " "):gsub("|cn[%w_]+:", ""):gsub("|c%x%x%x%x%x%x%x%x", "")
        :gsub("|r", ""):gsub("|n", " "):gsub("%s+", " "):lower()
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

function Items:Read(id, bag, slot, level, english)
    if not Number(id) or id < 1 or id > 10000000 or id % 1 ~= 0 then return nil, true end
    if not C_Item or type(C_Item.GetItemInfo) ~= "function" then return nil, true end
    local ok, name, _, quality, itemLevel, required, _, _, _, _, _, _, class, subclass = pcall(C_Item.GetItemInfo, id)
    if not ok or not Text(name) or not Number(required) or not Number(class) or not Number(subclass) then
        self:Request(id)
        return nil, true, class, subclass
    end
    if not Number(level) then return nil, true, class, subclass end
    if required > level or class == 9 then return nil end
    if type(C_Item.GetItemSpell) ~= "function" then return nil, true, class, subclass end
    local spellOK, spell = pcall(C_Item.GetItemSpell, id)
    if not spellOK or not Suite.IsReadable(spell) then return nil, true, class, subclass end
    if not Text(spell) or spell == "" then return nil end
    local item = { id = id, name = name, class = class, subclass = subclass, quality = Number(quality) and quality or 0,
        level = Number(itemLevel) and itemLevel or required, eventFood = eventFoods[id] == true,
        flags = {}, health = 0, mana = 0 }
    if stones[id] then item.family, item.tier = unpack(stones[id]) end
    if healthstones[id] then item.flags.healthstone = true end
    if class == 0 and subclass == 7 then item.flags.bandage = true end
    local description = Tooltip(id, bag, slot)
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

function Items:Scan(pass)
    if pass and pass.supplies and not InCombatLockdown() then return pass.supplies end
    local reader = pass and pass.read
    local snapshot = { list = {}, byID = {}, best = {}, pending = {}, pendingByID = {}, incomplete = false,
        carried = {}, carriedByID = {}, carriedIncomplete = false }
    if InCombatLockdown() then snapshot.incomplete = true; return snapshot end
    local level = Read(UnitLevel, "player")
    local locale = Read(GetLocale)
    snapshot.english = locale == "enUS" or locale == "enGB"
    local api = C_Container or {}
    local maximum = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS
    if not Number(maximum) then maximum = 4 end
    for bag = 0, math.min(5, maximum) do
        local slots = Read(api.GetContainerNumSlots, bag)
        if not Number(slots) or slots > 200 or slots % 1 ~= 0
            or slots == 0 and not Suite.Inventory:IsEmptyBagSlot(bag) then
            snapshot.incomplete, snapshot.carriedIncomplete = true, true
            return snapshot
        end
        for slot = 1, math.min(200, slots) do
            local ok, info = false, nil
            if type(api.GetContainerItemInfo) == "function" then ok, info = pcall(reader or api.GetContainerItemInfo, bag, slot) end
            if not ok or not Suite.IsReadable(info) then snapshot.incomplete = true
            elseif info == nil then
                local read, id = false, nil
                if type(api.GetContainerItemID) == "function" then read, id = pcall(api.GetContainerItemID, bag, slot) end
                -- Missing item information is not proof that an occupied slot is empty.
                if not read or not Suite.IsReadable(id) or id ~= nil then
                    snapshot.incomplete = true
                    if read and Number(id) and id > 0 then self:Request(id) end
                end
            else
                if type(info) ~= "table" or not Number(info.itemID) or not Number(info.stackCount) then snapshot.incomplete = true
                elseif info.stackCount > 0 then
                    -- Feeding may use ingredients without their own use spell. This explicit
                    -- picker lists carried items; the player chooses food for their pet's diet.
                    local choice = snapshot.carriedByID[info.itemID]
                    if choice then choice.count = choice.count + info.stackCount
                    else
                        local name = C_Item and Read(C_Item.GetItemInfo, info.itemID)
                        if Text(name) and #name > 0 and #name <= 128 and not name:find("[%c|]") then
                            choice = { id = info.itemID, name = name, count = info.stackCount }
                            snapshot.carriedByID[info.itemID] = choice
                            snapshot.carried[#snapshot.carried + 1] = choice
                        else snapshot.carriedIncomplete = true; self:Request(info.itemID) end
                    end
                    local item = snapshot.byID[info.itemID]
                    if item then item.count = item.count + info.stackCount
                    else
                        local pending, class, subclass
                        item, pending, class, subclass = self:Read(info.itemID, bag, slot, level, snapshot.english)
                        if pending then Pending(snapshot, info.itemID, class, subclass) end
                        if item then
                            item.count = info.stackCount
                            snapshot.list[#snapshot.list + 1], snapshot.byID[item.id] = item, item
                            for kind, usable in pairs(item.flags) do
                                if usable and Better(item, snapshot.best[kind], kind) then snapshot.best[kind] = item end
                            end
                        end
                    end
                end
            end
        end
    end
    table.sort(snapshot.list, function(a, b) return a.name:lower() < b.name:lower() end)
    table.sort(snapshot.carried, function(a, b) return a.name:lower() < b.name:lower() end)
    if pass and not snapshot.incomplete and not snapshot.carriedIncomplete and not next(snapshot.pendingByID) then
        pass.supplies = snapshot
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
