local _, Suite = ...
local Timers = Suite.ReminderTimers
local Buffs = { buttons = {}, requested = {}, notices = {}, noticeTimes = {}, bookDirty = true, itemsDirty = true }
local IMBUE_KEY = "SHAMAN:imbue"
Suite.MissingBuffs = Buffs
table.insert(Suite.modules, Buffs)
local function Read(value, kind) return Suite.IsReadable(value) and type(value) == kind end
local function Number(value) return Read(value, "number") and value == value and math.abs(value) < math.huge end
local function ID(value) return Number(value) and value > 0 and value % 1 == 0 end
local function Text(value) return Read(value, "string") and #value > 0 and not value:find("[%c|]") end
local function Call(callback, ...)
    if type(callback) ~= "function" then return end
    local ok, value = pcall(callback, ...)
    if ok and Suite.IsReadable(value) then return value end
end
local function Enabled() return Suite.db and Read(Suite.db.missingBuffs, "boolean") and Suite.db.missingBuffs end
local groupTooltipRows = { { "missing", "Missing: " }, { "expiring", "Expiring: " }, { "upgrade", "Higher rank available: " } }
local function Surface(frame)
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    frame:SetBackdropColor(0.035, 0.05, 0.065, 0.94)
    Suite.Theme:BuffIconBorder(frame, 0.65)
end
local function Label(parent, size)
    local label = parent:CreateFontString(nil, "OVERLAY")
    Suite.Theme:HUDText(label, size)
    label:SetTextColor(0.88, 0.91, 0.93)
    return label
end
local function HideTooltip(owner)
    if GameTooltip and type(GameTooltip.IsOwned) == "function" and GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end
local function Class(unit)
    if type(UnitClass) ~= "function" then return end
    local ok, _, class = pcall(UnitClass, unit)
    if ok and Text(class) then return class end
end

function Buffs:InitializeChoices(value, custom)
    local result = {}
    if not Read(value, "table") then return result end
    for _, family in ipairs(Suite.BuffCatalog) do
        local key = family.class .. ":" .. family.key
        local chosen = value[key]
        if Number(chosen) and chosen == 0 then result[key] = 0
        elseif ID(chosen) then result[key] = chosen end
    end
    -- Keep individual tracking opt-outs even before the native list has loaded.
    for key, chosen in pairs(value) do
        if Text(key) and key:match("^TRACKING:%d+$") and Number(chosen) and chosen == 0 then result[key] = 0 end
    end
    for _, record in ipairs(Suite.BuffReminders:Custom(custom)) do
        local key = "CUSTOM:" .. record.id
        if Number(value[key]) and value[key] == 0 then result[key] = 0 end
    end
    for _, hand in ipairs({ "main", "off" }) do
        local key = "ROGUE:poison:" .. hand
        if ID(value[key]) then result[key] = value[key] end
    end
    return result
end

function Buffs:Context(context, trigger)
    if InCombatLockdown() then return false end
    local resting = Call(IsResting)
    return (resting == false or resting == true and Suite.db.missingBuffRested == true)
        and Call(UnitIsDeadOrGhost, "player") == false
        and not (Suite.db.missingBuffCampfire == true and self:CampfireNearby(context, trigger))
end

function Buffs:CampfireNearby(context, trigger)
    -- This preference belongs only to the clickable, out-of-combat bar.
    if InCombatLockdown() or not C_UnitAuras or type(C_UnitAuras.GetAuraDataByIndex) ~= "function" then return false end
    local localized = C_Spell and Call(C_Spell.GetSpellName, 1283391)
    if context then
        local data = self:Auras("player", trigger)
        context.playerAuras = data
        if data then
            return data.ids[1283391] ~= nil or data.names["Campfire Nearby"] or Text(localized) and data.names[localized]
        end
        -- Preserve the original partial campfire check when a full scan failed.
        if Suite.CountActivity then Suite.CountActivity("buffPartialCampfire") end
    end
    for index = 1, 255 do
        if C_Secrets and type(C_Secrets.ShouldUnitAuraIndexBeSecret) == "function"
            and Call(C_Secrets.ShouldUnitAuraIndexBeSecret, "player", index, "HELPFUL") ~= false then return false end
        local aura = Call(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
        if not Read(aura, "table") then return false end
        if ID(aura.spellId) and aura.spellId == 1283391 then return true end
        if Text(aura.name) and (aura.name == "Campfire Nearby" or Text(localized) and aura.name == localized) then return true end
    end
    return false
end

function Buffs:Unit(unit, includeHidden)
    local visible = Call(UnitIsVisible, unit)
    if Call(UnitExists, unit) ~= true or Call(UnitIsConnected, unit) ~= true
        or not (visible == true or includeHidden and visible == false) or Call(UnitIsDeadOrGhost, unit) ~= false then return end
    if unit ~= "player" and Call(UnitCanAssist, "player", unit) ~= true then return end
    if C_Secrets and type(C_Secrets.ShouldUnitIdentityBeSecret) == "function"
        and Call(C_Secrets.ShouldUnitIdentityBeSecret, unit) ~= false then return end
    local guid, name, class, level = Call(UnitGUID, unit), Call(UnitName, unit), Class(unit), Call(UnitLevel, unit)
    if not Text(guid) or not Text(name) or not class or not ID(level) then return end
    return { unit = unit, guid = guid, name = name, class = class, level = level,
        party = unit == "player" or Call(UnitInParty, unit) == true, visible = visible }
end

-- Only share within one synchronous refresh. Keep hidden providers separate
-- from the visible recipients used to choose clickable actions.
function Buffs:Roster(includeHidden, context)
    if context then
        if not context.all then context.all = self:Roster(true)
        elseif Suite.CountActivity then Suite.CountActivity("buffRosterReuse") end
        if includeHidden then return context.all end
        local visible = context.all
        for index, member in ipairs(context.all) do
            if member.visible == false then
                if visible == context.all then
                    visible = {}
                    for i = 1, index - 1 do visible[i] = context.all[i] end
                end
            elseif visible ~= context.all then visible[#visible + 1] = member end
        end
        return visible, visible ~= context.all
    end
    if Suite.CountActivity then Suite.CountActivity("buffRosterBuild") end
    local list, seen, hidden = {}, {}, false
    local player = self:Unit("player")
    if not player then return list end
    list[1], seen[player.guid] = player, true
    local raid = Call(IsInRaid)
    if not Read(raid, "boolean") then return list end
    local count = raid and Call(GetNumGroupMembers) or Call(GetNumSubgroupMembers)
    if not Number(count) or count < 0 or count % 1 ~= 0 or count > (raid and 40 or 4) then return list end
    for index = 1, count do
        local member = self:Unit((raid and "raid" or "party") .. index, true)
        if member and not seen[member.guid] then
            if member.visible or includeHidden then list[#list + 1], seen[member.guid] = member, true
            else hidden = true end
        end
    end
    return list, hidden
end

function Buffs:ProviderInRange(unit)
    -- A teammate's spell need not be learned by this character. Use the
    -- native group proximity check, including its validity result, instead.
    if type(UnitInRange) ~= "function" then return false end
    local ok, inRange, checked = pcall(UnitInRange, unit)
    return ok and Read(inRange, "boolean") and Read(checked, "boolean") and checked and inRange
end

function Buffs:Auras(unit, trigger)
    if InCombatLockdown() or not C_UnitAuras or type(C_UnitAuras.GetAuraDataByIndex) ~= "function" then return end
    if Suite.CountActivity then
        Suite.CountActivity("buffAuraScan")
        Suite.CountActivity("aura_" .. (trigger or "direct"))
    end
    local expiry = Suite.db.missingBuffExpiry
    local previous = unit == "player" and self.playerRecords
    local present = { names = {}, ids = {}, records = expiry and {} or nil }
    for index = 1, 255 do
        if C_Secrets and type(C_Secrets.ShouldUnitAuraIndexBeSecret) == "function"
            and Call(C_Secrets.ShouldUnitAuraIndexBeSecret, unit, index, "HELPFUL") ~= false then return end
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, index, "HELPFUL")
        if not ok or not Suite.IsReadable(aura) then return end
        if aura == nil then
            if unit == "player" then self.playerRecords = present.records end
            return present
        end
        if not Read(aura, "table") or not Text(aura.name) or not ID(aura.spellId) then return end
        if Suite.CountActivity then Suite.CountActivity("buffAuraInspected") end
        present.names[aura.name], present.ids[aura.spellId] = true, aura.name
        if Suite.CombatBuffs then Suite.CombatBuffs:Observe(unit, aura) end
        if expiry then present.records[index] = Suite.BuffReminders:AuraRecord(aura, previous and previous[index]) end
    end
    -- A truncated scan cannot establish that a buff is absent.
end

function Buffs:Spell(id)
    if not ID(id) or not C_Spell then return end
    local info = Call(C_Spell.GetSpellInfo, id)
    if not Read(info, "table") or not Text(info.name) or not ID(info.iconID) then
        self.pendingSpells = self.pendingSpells or {}
        self.pendingSpells[id] = true
        if not self.requested[id] and type(C_Spell.RequestLoadSpellData) == "function" then
            self.requested[id] = true; pcall(C_Spell.RequestLoadSpellData, id)
        end
        return
    end
    return { id = id, name = info.name, icon = info.iconID }
end

function Buffs:Learned()
    if Suite.CountActivity then Suite.CountActivity("spellBookScan") end
    local book, byName = C_SpellBook, {}
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    local spellType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
    if not book or not Number(bank) or not Number(spellType) then return byName, false end
    local count = Call(book.GetNumSpellBookSkillLines)
    if not Number(count) or count < 0 or count > 32 or count % 1 ~= 0 then return byName, false end
    local complete, visited = true, {}
    local function ScanRange(offset, size)
        if not Number(offset) or not Number(size) or offset < 0 or offset % 1 ~= 0
            or size < 0 or size > 512 or size % 1 ~= 0 or offset > 4096 then complete = false; return end
        for slot = offset + 1, offset + size do
            if not visited[slot] then
                visited[slot] = true
                local entry = Call(book.GetSpellBookItemInfo, slot, bank)
                if not Read(entry, "table") or not Number(entry.itemType) then complete = false
                elseif entry.itemType == spellType then
                    if not Read(entry.isPassive, "boolean") or not Read(entry.isOffSpec, "boolean") or not ID(entry.spellID) then complete = false
                    elseif not entry.isPassive and not entry.isOffSpec then
                        local known = Call(book.IsSpellKnown, entry.spellID, bank)
                        if known == true then
                            local spell = self:Spell(entry.spellID)
                            if spell then
                                local level = Call(book.GetSpellBookItemLevelLearned, slot, bank)
                                spell.level = Number(level) and level >= 0 and level or 0
                                local previous = byName[spell.name]
                                if not previous or spell.level >= previous.level then byName[spell.name] = spell end
                            else complete = false end
                        elseif known ~= false then complete = false end
                    end
                end
            end
        end
    end
    for line = 1, count do
        local info = Call(book.GetSpellBookSkillLineInfo, line)
        if Read(info, "table") then ScanRange(info.itemIndexOffset, info.numSpellBookItems)
        else complete = false end
    end
    -- Profession abilities have separate ranges outside the general tabs.
    -- Match Blizzard_ProfessionsBook/Camelot; the five roster slots may be nil.
    if type(GetProfessions) == "function" and type(GetProfessionInfo) == "function" then
        local roster = { pcall(GetProfessions) }
        if roster[1] then
            for index = 2, 6 do
                local profession = roster[index]
                if ID(profession) then
                    local ok, _, _, _, _, size, offset = pcall(GetProfessionInfo, profession)
                    if ok then ScanRange(offset, size) else complete = false end
                elseif not Suite.IsReadable(profession) or profession ~= nil then complete = false end
            end
        else complete = false end
    end
    return byName, complete
end

function Buffs:TrackingFamilies(learned)
    local families = {}
    if InCombatLockdown() or not C_Minimap then return families end
    local count = Call(C_Minimap.GetNumTrackingTypes)
    if not Number(count) or count < 0 or count > 256 or count % 1 ~= 0 then return families end
    local seen = {}
    for index = 1, count do
        local info = Call(C_Minimap.GetTrackingInfo, index)
        if Read(info, "table") and ID(info.spellID) and Text(info.name) and Read(info.active, "boolean") then
            local spell = learned[info.name]
            -- Exclude service filters, unlearned spells and passive abilities.
            if spell and spell.id == info.spellID and not seen[spell.id] then
                seen[spell.id] = true
                local key = "TRACKING:" .. spell.id
                families[#families + 1] = { key = key,
                    catalog = { key = key, roots = { spell.id }, tracking = true, outOfCombatOnly = true, active = info.active },
                    names = { [spell.name] = true }, ids = { [spell.id] = true }, choices = { spell },
                    spell = Suite.db.missingBuffChoices[key] ~= 0 and spell or nil }
            end
        end
    end
    return families
end

function Buffs:RankIndex()
    if not self.ranks then
        self.ranks, self.rankIDs = {}, {}
        for class, rows in pairs(Suite.TrainingCatalogData) do
            for _, row in ipairs(rows) do
                local series = class .. ":" .. row.name
                local ids = self.rankIDs[series] or {}
                self.rankIDs[series], ids[row.id] = ids, true
                self.ranks[row.id] = { series = series, rank = tonumber((row.rank or ""):match("^Rank (%d+)$")), level = row.level }
            end
        end
    end
    return self.ranks, self.rankIDs
end

function Buffs:AddRankIDs(ids, id)
    local ranks, seriesIDs = self:RankIndex()
    ids[id] = true
    local spell = ranks[id]
    if spell then
        for rankID in pairs(seriesIDs[spell.series]) do ids[rankID] = true end
    end
end

function Buffs:AddRootAuras(family, root, index)
    self:AddRankIDs(family.ids, root)
    local catalog = family.catalog
    for _, id in ipairs(catalog.auraRanks and catalog.auraRanks[root] or {}) do family.ids[id] = true end
    local auraID = catalog.auras and catalog.auras[index]
    if auraID then
        self:AddRankIDs(family.ids, auraID)
        local aura = self:Spell(auraID)
        if aura then family.names[aura.name] = true end
    end
end

function Buffs:Families(class, learned, context)
    if context and context.class == class and context.learned == learned then
        if Suite.CountActivity then Suite.CountActivity("buffFamiliesReuse") end
        return context.families
    end
    local cache = context and context.familyCache
    if cache and cache.learned == learned and cache.class == class then
        if Suite.CountActivity then Suite.CountActivity("buffFamilyCacheHit") end
        context.class, context.learned, context.families = class, learned, cache.families
        return cache.families
    end
    if Suite.CountActivity then Suite.CountActivity("buffFamiliesBuild") end
    local families = {}
    for _, catalog in ipairs(Suite.BuffCatalog) do
        if catalog.class == class and (not catalog.extra or Suite.db.missingBuffCombat) then
            local family = { key = class .. ":" .. catalog.key, catalog = catalog, names = {}, ids = {}, choices = {} }
            local seen = {}
            for index, root in ipairs(catalog.roots) do
                local spell = self:Spell(root)
                self:AddRootAuras(family, root, index)
                if spell then
                    family.names[spell.name] = true
                    local known = learned[spell.name]
                    if known and not seen[known.id] then
                        known.root = root
                        family.choices[#family.choices + 1], seen[known.id] = known, true
                    end
                end
            end
            local chosen = Suite.db.missingBuffChoices[family.key]
            if chosen ~= 0 then
                family.spell = family.choices[1]
                for _, spell in ipairs(family.choices) do
                    if chosen == spell.id or chosen == spell.root then family.spell = spell; break end
                end
            end
            families[#families + 1] = family
        end
    end
    if class == Class("player") then
        for _, family in ipairs(self:TrackingFamilies(learned)) do families[#families + 1] = family end
    end
    Suite.BuffReminders:AppendCustom(families, learned)
    if context then context.class, context.learned, context.families = class, learned, families end
    if cache then cache.class, cache.learned, cache.families = class, learned, families end
    return families
end

-- Class capabilities stay stable while a Druid changes form. Forever Hunters use Mana.
local manaClasses = {MAGE=true,PRIEST=true,WARLOCK=true,HUNTER=true,PALADIN=true,SHAMAN=true,DRUID=true}
local physicalClasses = {WARRIOR=true,ROGUE=true,HUNTER=true,PALADIN=true,SHAMAN=true,DRUID=true}
function Buffs:Relevant(catalog, class, root)
    if not Text(class) or not Read(catalog,"table") then return false end
    if Suite.db.missingBuffSmart == false then return true end
    if catalog.mana or catalog.manaRoots and catalog.manaRoots[root] then return manaClasses[class] == true end
    if catalog.physical or catalog.physicalRoots and catalog.physicalRoots[root] then return physicalClasses[class] == true end
    return true
end
function Buffs:PartyOnly(catalog,root)
    if catalog.partyRoots then return catalog.partyRoots[root] == true end
    return catalog.party == true
end
function Buffs:Recipient(family,class)
    if family.catalog.custom or family.catalog.tracking then return family end
    family.recipients = family.recipients or {}
    if family.recipients[class] then
        if Suite.CountActivity then Suite.CountActivity("buffRecipientReuse") end
        return family.recipients[class]
    end
    if Suite.CountActivity then Suite.CountActivity("buffRecipientBuild") end
    local result={key=family.key,catalog=family.catalog,names={},ids={},choices={}}
    for index,root in ipairs(family.catalog.roots) do
        if self:Relevant(family.catalog,class,root) then
            self:AddRootAuras(result, root, index)
            local spell=self:Spell(root)
            if spell then result.names[spell.name]=true end
        end
    end
    local chosen=Suite.db.missingBuffChoices[family.key]
    for _,spell in ipairs(family.choices) do
        if self:Relevant(family.catalog,class,spell.root or spell.id) then
            result.choices[#result.choices+1]=spell
            self:AddRankIDs(result.ids, spell.id)
            result.names[spell.name] = true
            if chosen == nil and not result.spell or chosen == spell.id or chosen == spell.root then result.spell=spell end
        end
    end
    family.recipients[class]=result
    return result
end
function Buffs:DisplayOptions(db)
    db=db or Suite.db or {}
    local scale,size=db.missingBuffScale,db.missingBuffIconSize
    if not Number(scale) or scale < 0.7 or scale > 1.5 then scale=1 end
    if not Number(size) or size < 24 or size > 64 then size=34 end
    return scale,math.floor(size)
end

function Buffs:Present(family, auras, expiry)
    if family.catalog.tracking then return family.catalog.active end
    if not auras then return nil end
    if expiry and Suite.db.missingBuffExpiry and auras.records then return Suite.BuffReminders:Presence(family, auras) end
    for name in pairs(family.names) do if auras.names[name] then return true end end
    for id in pairs(family.ids) do if auras.ids[id] then return true end end
    return false
end

function Buffs:GroupNeed(family, auras, member)
    local present, remaining = self:Present(family, auras, true)
    if present == false then return remaining and "expiring" or "missing", remaining end
    if not present or family.catalog.toggle then return end
    local ranks = self:RankIndex()
    local action = ranks[family.spell.id]
    if not action or not action.rank or member.level < action.level then return end
    -- Any equivalent, equal-or-higher, or unknown matching aura supplies coverage.
    local lowerRank
    for id, name in pairs(auras.ids) do
        if family.ids[id] or family.names[name] then
            local active = ranks[id]
            if not active or active.series ~= action.series or not active.rank or active.rank >= action.rank then return end
            lowerRank = true
        end
    end
    if lowerRank then return "upgrade" end
end

function Buffs:FishingPoleEquipped()
    local id=Call(GetInventoryItemID,"player",16)
    local getter=C_Item and C_Item.GetItemInfoInstant
    if not ID(id) or type(getter) ~= "function" then return false end
    local ok, _, _, _, _, _, class, subclass=pcall(getter,id)
    -- ItemWeaponSubclass.Fishingpole is 20 on Forever. Use item metadata
    -- so localized names and combat visibility do not affect the check.
    return ok and Number(class) and class == 2 and Number(subclass) and subclass == 20
end

function Buffs:Weapon(slot, weaponSlot, requireImbue)
    if not C_Item or not Enum or not Enum.ItemEnchantType or not Number(weaponSlot) then return end
    local id = Call(GetInventoryItemID, "player", slot)
    if not ID(id) or type(C_Item.GetItemInfoInstant) ~= "function" then return end
    local ok, _, _, _, equip, _, class = pcall(C_Item.GetItemInfoInstant, id)
    if not ok or not Number(class) or class ~= 2 or not Text(equip) then return end
    local enchants = Call(C_Item.GetWeaponEnchantInfo, weaponSlot)
    if not Read(enchants, "table") then return end
    local temporary, imbue = Enum.ItemEnchantType.Temporary, Enum.ItemEnchantType.Imbue
    if not Number(temporary) or not Number(imbue) then return end
    for _, enchant in pairs(enchants) do
        if not Read(enchant, "table") or not Read(enchant.hasEnchant, "boolean") or not Number(enchant.enchantType) then return end
        if enchant.hasEnchant and (enchant.enchantType == imbue or not requireImbue and enchant.enchantType == temporary) then return true end
    end
    return false
end

function Buffs:PoisonChoices(pass)
    if self.itemsDirty then
        self.itemsDirty = false
        self.items = Suite.MacroItems:Scan(pass)
    end
    local choices, names = {}, {}
    for _, id in ipairs({ 8679, 2823, 13219, 3408, 5761 }) do
        local spell = self:Spell(id)
        if spell then names[spell.name] = true end
    end
    for _, item in ipairs(self.items and self.items.list or {}) do
        -- Reuse Suite's guarded carried-item metadata, never a hardcoded bag slot.
        if item.class == 0 and item.subclass == 6 then
            local useSpell = C_Item and Call(C_Item.GetItemSpell, item.id)
            if Text(useSpell) and names[useSpell] or item.name:lower():find("poison", 1, true) then choices[#choices + 1] = item end
        end
    end
    return choices
end

function Buffs:Collect(context, trigger, checked)
    if Suite.CountActivity then Suite.CountActivity("buffCollect") end
    if not Enabled() or InCombatLockdown() or not checked and not self:Context() then return {} end
    local entries = {}
    context = context or {}
    if Suite.CountActivity then Suite.CountActivity(trigger or "buffCollectDirect") end
    local roster, hiddenMembers = self:Roster(false, context)
    local player = roster[1]
    if not player then return entries end
    if self.bookDirty then self.learned, self.learnedComplete = self:Learned(); self.bookDirty = false end
    local families = self:Families(player.class, self.learned or {}, context)
    local fishing = context.fishing
    if fishing == nil then fishing = self:FishingPoleEquipped() end
    self.weaponBuffAvailable, self.poisonOptionsAvailable = false, false
    for _, family in ipairs(families) do
        if family.catalog.weapon and #family.choices > 0 then self.weaponBuffAvailable = true end
    end
    if Suite.CountActivity and context.playerAuras then Suite.CountActivity("buffPlayerScanReuse") end
    local scanGroup, auras = false, { player = context.playerAuras or self:Auras("player", trigger) }
    context.playerAuras = nil
    context.completePlayer = auras.player ~= nil
    -- Compare public membership only. Durations still refresh on every aura notification.
    if Suite.CountActivity and auras.player then
        local previous, current = self.profileAuraIDs, auras.player.ids
        if previous then
            local same = true
            for id, name in pairs(current) do if previous[id] ~= name then same = false; break end end
            if same then for id in pairs(previous) do if not current[id] then same = false; break end end end
            Suite.CountActivity(same and "buffPlayerAuraSetSame" or "buffPlayerAuraSetChanged")
        end
        self.profileAuraIDs = current
    end
    for _, family in ipairs(families) do if family.spell and family.catalog.group and Suite.db.missingBuffOutgoing then scanGroup = true end end
    if scanGroup and hiddenMembers then Suite.BuffReminders:Due(1, "Hidden") end
    local previous = self.groupAuras
    self.groupAuras = nil
    if previous and Suite.CountActivity and not context.dirtyUnits then
        Suite.CountActivity(hiddenMembers and "buffAuraResetHidden" or "buffAuraResetFull")
    end
    if scanGroup and #roster > 1 then
        local now = Call(GetTime)
        local cache = Number(now) and not hiddenMembers and context.refreshGroup and {} or nil
        local dirty = cache and context.dirtyUnits
        local reused = 0
        for index = 2, #roster do
            local member = roster[index]
            local unit = member.unit
            local old = dirty and not dirty[unit] and previous and previous[unit]
            if old and old.guid == member.guid and now >= old.at and now - old.at < 0.95
                and (not old.expiry or old.expiry > now) then
                auras[unit], cache[unit] = old.data, old
                reused = reused + 1
            else
                local data = self:Auras(unit, trigger)
                auras[unit] = data
                if Suite.CountActivity and dirty then
                    Suite.CountActivity(dirty[unit] and "buffAuraDirty" or not old and "buffAuraCold"
                        or old.guid ~= member.guid and "buffAuraIdentity" or "buffAuraExpired")
                end
                if not data then context.uncertain = true end
                if cache and data then
                    local expiry
                    for _, aura in ipairs(data.records or {}) do
                        if aura.expiry and aura.expiry > 0 then expiry = math.min(expiry or math.huge, aura.expiry) end
                    end
                    cache[unit] = { guid = member.guid, at = now, data = data, expiry = expiry }
                end
            end
        end
        self.groupAuras = cache
        if Suite.CountActivity then Suite.CountActivity(reused > 0 and "buffGroupTargeted" or "buffGroupFull") end
        if Suite.CountWork and reused > 0 then Suite.CountWork("buffMemberReuse", reused) end
    end
    for _, family in ipairs(families) do
        local personalFamily = self:Recipient(family,player.class)
        local spell, catalog = personalFamily.spell, family.catalog
        local personalEntry
        if spell and not catalog.combatOnly and not (fishing and catalog.weapon) then
            local personal = not catalog.group or catalog.upkeep
            local present, remaining = self:Present(personalFamily, auras.player, true)
            if catalog.weapon then
                if Suite.BuffReminders:HasCoating(16) then present = true
                else present = self:Weapon(16, Enum and Enum.WeaponSlot and Enum.WeaponSlot.MainHand, true) end
            end
            if (personal and Suite.db.missingBuffClass or not personal and Suite.db.missingBuffSelf) and present == false then
                context.playerNames = context.playerNames or { player.name }
                personalEntry = { kind = "self", family = personalFamily, spell = spell, unit = "player", guid = player.guid, names = context.playerNames, remaining = remaining }
                entries[#entries + 1] = personalEntry
            end
        end
        if #roster > 1 and not catalog.combatOnly and catalog.group and Suite.db.missingBuffOutgoing and #family.choices > 0 then
            local buckets,ordered={},{}
            for index=2,#roster do
                local member=roster[index]
                local recipient=self:Recipient(family,member.class)
                local action=recipient.spell
                local need, seconds
                if action and (not self:PartyOnly(catalog,action.root or action.id) or member.party) then
                    need, seconds = self:GroupNeed(recipient, auras[member.unit], member)
                end
                if need then
                    -- Movement need not fire an aura/roster event. Keep checking
                    -- while an eligible group member needs this buff, even if
                    -- every recipient is currently out of range and the bar hides.
                    Suite.BuffReminders:Due(1, "Outgoing")
                    local range=C_Spell and Call(C_Spell.IsSpellInRange,action.id,member.unit)
                    if context.refreshGroup then
                        if Read(range, "boolean") then
                            member.ranges = member.ranges or {}
                            member.ranges[action.id] = range
                        else context.uncertain = true end
                    end
                    if range == true then
                        local bucket=buckets[action.id]
                        if not bucket then
                            bucket = { spell = action, family = recipient, members = {}, upgrades = {} }
                            buckets[action.id], ordered[#ordered + 1] = bucket, bucket
                        end
                        local recipients = need == "upgrade" and bucket.upgrades or bucket.members
                        recipients[#recipients + 1] = { member = member, need = need, remaining = seconds }
                    end
                end
            end
            for _,bucket in ipairs(ordered) do
                local names, reasons, soon = {}, { missing = {}, expiring = {}, upgrade = {} }, nil
                local first = (bucket.members[1] or bucket.upgrades[1]).member
                -- One actionable icon per spell, with the player in the same
                -- recipient list. Retain the normal per-recipient spell choices.
                if personalEntry and personalEntry.spell.id == bucket.spell.id then
                    local reason = personalEntry.remaining and "expiring" or "missing"
                    table.insert(bucket.members, 1, { member = player, need = reason, remaining = personalEntry.remaining })
                    first = player
                    for index,entry in ipairs(entries) do
                        if entry == personalEntry then table.remove(entries,index);break end
                    end
                    personalEntry=nil
                end
                for _, item in ipairs(bucket.upgrades) do bucket.members[#bucket.members + 1] = item end
                for _, item in ipairs(bucket.members) do
                    local name, reason = item.member.name, reasons[item.need]
                    names[#names + 1], reason[#reason + 1] = name, name
                    if item.remaining then soon = math.max(soon or 0, item.remaining) end
                end
                local target=catalog.party and player or first
                local present=self:Present(personalFamily,auras.player,true)
                local passive=catalog.toggle and present ~= false
                entries[#entries+1]={kind="group",family=bucket.family,spell=bucket.spell,unit=not passive and target.unit or nil,
                    guid=target.guid,names=names,reasons=reasons,passive=passive,checkUnit=first.unit,checkGUID=first.guid,remaining=soon}
            end
        end
    end
    if Suite.db.missingBuffIncoming and auras.player then
        local seen = {}
        local incomingFamilies = context.familyCache and context.familyCache.providers or {}
        for _, family in ipairs(families) do
            if #family.choices > 0 then seen[family.key] = true end
        end
        local providers = self:Roster(true, context)
        for index = 2, #providers do
            local provider = providers[index]
            if not incomingFamilies[provider.class] then
                incomingFamilies[provider.class] = self:Families(provider.class, {})
            elseif Suite.CountActivity then Suite.CountActivity("buffProviderFamilyHit") end
            for _, family in ipairs(incomingFamilies[provider.class]) do
                local catalog = family.catalog
                local recipient=self:Recipient(family,player.class)
                local present,remaining=self:Present(recipient,auras.player,true)
                if catalog.incoming and not catalog.combatOnly and Suite.db.missingBuffChoices[family.key] ~= 0
                    and not seen[family.key] and (provider.class ~= player.class or self.learnedComplete == true)
                    and present == false then
                    local spell
                    for _,root in ipairs(catalog.roots) do
                        if self:Relevant(catalog,player.class,root) and (not self:PartyOnly(catalog,root) or provider.party) then
                            local candidate=self:Spell(root)
                            local level=candidate and C_Spell and Call(C_Spell.GetSpellLevelLearned,candidate.id)
                            if Number(level) and level >= 0 and level % 1 == 0
                                and provider.level >= math.max(level,catalog.minimum or 1) then spell=candidate;break end
                        end
                    end
                    if spell then
                        -- Keep the deadline alive even beyond visibility, so
                        -- approaching providers need no aura/roster event.
                        Suite.BuffReminders:Due(1, "Incoming")
                        local nearby = provider.visible and self:ProviderInRange(provider.unit)
                        if context.refreshGroup then provider.nearby = nearby end
                        if nearby then
                            entries[#entries+1]={kind="incoming",spell=spell,names={provider.name},family=recipient,passive=true,remaining=remaining}
                            seen[family.key]=true
                        end
                    end
                end
            end
        end
    end
    if not fishing and player.class == "ROGUE" and Suite.db.missingBuffClass then
        local choices = self:PoisonChoices()
        self.poisonOptionsAvailable = #choices > 0
        local trained = C_SpellBook and Call(C_SpellBook.IsSpellKnown, 2842) == true
        if trained or #choices > 0 then
            for _, hand in ipairs({ { "main", 16, "MainHand", "MH" }, { "off", 17, "OffHand", "OH" } }) do
                if not Suite.BuffReminders:HasCoating(hand[2]) and self:Weapon(hand[2], Enum and Enum.WeaponSlot and Enum.WeaponSlot[hand[3]], true) == false then
                    local key, chosen = "ROGUE:poison:" .. hand[1], nil
                    local id = Suite.db.missingBuffChoices[key]
                    for _, item in ipairs(choices) do if item.id == id then chosen = item; break end end
                    local display = chosen or choices[1]
                    local icon = display and C_Item and Call(C_Item.GetItemIconByID, display.id)
                    entries[#entries + 1] = { kind = "poison", key = key, choices = choices, item = chosen, slot = hand[2], hand = hand[4],
                        spell = { name = chosen and chosen.name or "Choose poison", icon = ID(icon) and icon or 132273 }, names = { hand[4] },
                        unknownItems = not self.items or self.items.incomplete == true }
                end
            end
        end
    end
    if not fishing then Suite.BuffReminders:AddCoatings(entries) end
    return entries
end

-- Local notices never broadcast requests. Keep unavailable supplies off the action bar.
function Buffs:Route(entries)
    local display, notices = {}, {}
    for _, entry in ipairs(entries) do
        if entry.kind == "incoming" then
            display[#display + 1] = entry
            if self.learnedComplete == true then notices[#notices + 1] = entry end
        elseif entry.kind == "coating" or entry.kind == "poison" then
            local choices = entry.choices
            if entry.item or choices and #choices > 0 then display[#display + 1] = entry
            elseif self.learnedComplete == true and not entry.unknownItems and not (entry.slot == 16 and self.weaponBuffAvailable)
                and not self.poisonOptionsAvailable then notices[#notices + 1] = entry end
        else display[#display + 1] = entry end
    end
    return display, notices
end
function Buffs:Notify(entries)
    local active, lines, now = {}, {}, Call(GetTime)
    for _, entry in ipairs(entries) do
        local key, message
        if entry.kind == "incoming" then
            key = entry.family.key
            message = entry.spell.name .. " (a group member may provide it)"
        else
            key = "weapon:" .. entry.slot
            message = (entry.slot == 16 and "Main-hand" or "Off-hand") .. (entry.remaining and " weapon buff expires soon" or " weapon buff is missing")
                .. " (carry or choose compatible supplies)"
        end
        if self.notices[key] then active[key] = true
        elseif not active[key] and Number(now) and now >= 0 then
            local last = self.noticeTimes[key]
            if not Number(last) or now - last >= 60 then
                lines[#lines + 1] = message
                active[key], self.noticeTimes[key] = true, now
            end
        end
    end
    self.notices = active
    if #lines > 0 then Suite.Print("Missing buffs: " .. table.concat(lines, "; ") .. ".") end
end

function Buffs:Place(frame)
    if InCombatLockdown() then return end
    local saved = Suite.db.missingBuffPosition
    local scale = self:DisplayOptions()
    frame:SetScale(scale)
    local effective, parentScale = Call(frame.GetEffectiveScale, frame), Call(UIParent.GetEffectiveScale, UIParent)
    if not Number(effective) or effective <= 0 or not Number(parentScale) or parentScale <= 0 then return end
    local ratio = effective / parentScale
    frame:ClearAllPoints()
    if Read(saved, "table") and Number(saved.x) and Number(saved.y) and math.abs(saved.x) <= 0.5 and math.abs(saved.y) <= 0.5 then
        -- Saved coordinates locate the center of one row. Use its top edge for
        -- every host so the title stays put as the row widens.
        local _, oneRowHeight = self:BarLayout(1)
        frame:SetPoint("TOP", UIParent, "CENTER", saved.x * UIParent:GetWidth() / ratio,
            saved.y * UIParent:GetHeight() / ratio + oneRowHeight / 2)
    else frame:SetPoint("TOP", UIParent, "TOP", 0, -140 / ratio) end
end

function Buffs:StopMoving(frame)
    if not frame.moving then return end
    if InCombatLockdown() and frame == self.bar then self.cancelMove = true; return end
    frame:StopMovingOrSizing(); frame.moving = nil
    if self.cancelMove then self.cancelMove = nil; self:Place(frame); return end
    local x, y = frame:GetCenter()
    local scale, parentScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local frameHeight = frame:GetHeight()
    local _, oneRowHeight = self:BarLayout(1)
    if Number(x) and Number(y) and Number(scale) and Number(parentScale) and parentScale > 0
        and Number(width) and Number(height) and Number(frameHeight) and width > 0 and height > 0 then
        local ratio = scale / parentScale
        local px, py = Suite.GUI:SnapHUD(x * ratio, y * ratio, width, height)
        Suite.db.missingBuffPosition = { x = math.max(-0.5, math.min(0.5, (px - width / 2) / width)),
            y = math.max(-0.5, math.min(0.5, (py + (frameHeight - oneRowHeight) * ratio / 2 - height / 2) / height)) }
        if frame == self.preview and not InCombatLockdown() and (px ~= x * ratio or py ~= y * ratio) then self:Place(frame) end
        Suite.SleepingBag:Place()
    end
end

function Buffs:Header(frame, title, preview)
    frame:SetMovable(preview == true); frame:SetClampedToScreen(true)
    frame:EnableMouse(false)
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", 1, -1); header:SetPoint("TOPRIGHT", -1, -1); header:SetHeight(21)
    header:EnableMouse(preview == true)
    if preview then
        header:RegisterForDrag("LeftButton")
        header:SetScript("OnDragStart", function()
            if InCombatLockdown() or not self.settingsVisible or not frame:IsShown() then return end
            frame.moving = true; frame:StartMoving()
        end)
        header:SetScript("OnDragStop", function() self:StopMoving(frame) end)
        header:SetScript("OnHide", function() self:StopMoving(frame) end)
        header:SetScript("OnMouseUp", function(_, button)
            if not InCombatLockdown() and self.settingsVisible and button == "RightButton" and IsControlKeyDown() then self:ResetPosition() end
        end)
    end
    local caption = Label(header, 10); caption:SetPoint("CENTER", header, "CENTER", 0, 0); caption:SetJustifyH("CENTER"); caption:SetText(title)
    header.caption = caption
    frame.buffHeader = header
    header:Show()
    return header
end

function Buffs:Build()
    if self.bar then return true end
    if InCombatLockdown() or type(RegisterStateDriver) ~= "function" then return false end
    local controller = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    local bar = CreateFrame("Frame", nil, controller, "SecureHandlerBaseTemplate,BackdropTemplate")
    self.controller, self.bar = controller, bar
    bar:SetFrameStrata("MEDIUM"); bar:SetSize(242, 70); self:Place(bar)
    self.header = self:Header(bar, "Missing Buffs")
    bar:Hide()
    controller:SetFrameRef("bar", bar)
    controller:SetAttribute("_onstate-combat", [[
        if newstate == "combat" then
            self:GetFrameRef("bar"):Hide()
            self:Hide()
        else
            self:Show()
        end
    ]])
    RegisterStateDriver(controller, "combat", "[combat] combat; peaceful")
    return true
end

function Buffs:Cycle(entry)
    if InCombatLockdown() or not entry then return end
    if entry.kind == "incoming" then Suite.db.missingBuffChoices[entry.family.key] = 0; self:Queue(); return end
    local key, choices = entry.key or entry.family.key, entry.choices or entry.family.choices
    local current = Suite.db.missingBuffChoices[key]
    local nextID = choices[1] and choices[1].id or nil
    for index, choice in ipairs(choices) do
        if current == choice.id or not current and entry.spell.id == choice.id then
            nextID = choices[index + 1] and choices[index + 1].id or (entry.kind ~= "poison" and 0 or nil); break
        end
    end
    Suite.db.missingBuffChoices[key] = nextID
    self:Queue()
end

function Buffs:SyncImbueAnchor(button)
    local anchor = self.imbueAnchor
    if not anchor then return end
    if not button then anchor:Hide(); anchor.button = nil; return end
    if anchor.button ~= button then
        anchor:ClearAllPoints(); anchor:SetAllPoints(button)
        anchor.button = button
    end
    anchor:Show()
end

function Buffs:ChooseImbue(button)
    local entry = button.entry
    if not Enabled() or not self:Context() or not entry or not button:IsShown()
        or self:FishingPoleEquipped() then return end
    HideTooltip(button)
    -- Refreshes reuse buttons by position. Keep the menu attached to the
    -- weapon reminder even when a different button takes over its icon.
    if not self.imbueAnchor then self.imbueAnchor = CreateFrame("Frame", nil, self.bar) end
    self:SyncImbueAnchor(button)
    local anchor = self.imbueAnchor
    Suite.Menus.CreateContextMenu(anchor, function(_, root)
        root:CreateTitle("Weapon imbue")
        local function Option(label, id, rank)
            root:CreateRadio(label, function()
                local chosen = Suite.db.missingBuffChoices[IMBUE_KEY]
                return chosen == id or rank ~= nil and chosen == rank
            end, function()
                local current = anchor.button and anchor.button.entry
                if not Enabled() or not self:Context() or not anchor:IsVisible() or not current
                    or not current.family or current.family.key ~= IMBUE_KEY or self:FishingPoleEquipped() then return end
                if id then
                    local known = false
                    for _, spell in ipairs(current.family.choices) do
                        if (spell.root or spell.id) == id then known = true; break end
                    end
                    if not known then return end
                end
                Suite.db.missingBuffChoices[IMBUE_KEY] = id
                self:Refresh()
            end)
        end
        Option("Automatic", nil)
        for _, spell in ipairs(entry.family.choices) do
            Option(spell.name, spell.root or spell.id, spell.id)
        end
    end)
end

function Buffs:Tooltip(button)
    local entry = button.entry
    if not entry or not GameTooltip then return end
    if entry.kind == "coating" then Suite.BuffReminders:Tooltip(button, false); return end
    GameTooltip:SetOwner(button, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(entry.spell.name, 0.41, 0.84, 0.75)
    if entry.kind == "incoming" then
        GameTooltip:AddLine((entry.remaining and "Expiring soon on you. " or "Missing on you. ") .. "A nearby group member may provide it: " .. Suite.BuffReminders:Names(entry), 1, 1, 1, true)
        GameTooltip:AddLine("Left-click requests this buff in party, raid or instance chat. It cannot cast another player's spell. Right-click hides this family; restore it in settings. Requests have a 30-second cooldown per buff.", 0.66, 0.77, 0.77, true)
    elseif entry.kind == "poison" then
        GameTooltip:AddLine(entry.hand .. " poison missing. Right-click to choose a carried poison.", 1, 1, 1, true)
        GameTooltip:AddLine(entry.item and "Left-click to apply to this weapon." or "Right-click to choose from carried poisons before applying. Permanent enchants and oils do not satisfy poison upkeep.", 0.66, 0.77, 0.77, true)
    else
        if entry.reasons then
            for _, reason in ipairs(groupTooltipRows) do
                local names = entry.reasons[reason[1]]
                if #names > 0 then GameTooltip:AddLine(reason[2] .. Suite.BuffReminders:Names({ names = names }), 1, 1, 1, true) end
            end
        else
            GameTooltip:AddLine((entry.remaining and "Expiring: " or "Missing: ") .. Suite.BuffReminders:Names(entry), 1, 1, 1, true)
        end
        if entry.kind == "group" then
            GameTooltip:AddLine(entry.passive and "Check aura coverage and move closer to these members. This reminder will not toggle an active or unknown aura off."
                or "Left-click to buff " .. (entry.family.catalog.party and "your party" or entry.names[1]) .. ". Native range and reagent rules apply.", 0.66, 0.77, 0.77, true)
        end
        GameTooltip:AddLine(entry.family.key == IMBUE_KEY
            and "Right-click to choose your preferred weapon imbue."
            or "Right-click cycles learned alternatives, then hides this family. Restore buff choices in settings to show it again.", 0.66, 0.77, 0.77, true)
    end
    GameTooltip:Show()
end

-- This sender is called only by an incoming icon's deliberate left-button release.
-- API restrictions remain authoritative; never retry or fall back to another channel/sender.
function Buffs:RequestChannel()
    if not ID(LE_PARTY_CATEGORY_INSTANCE) or not ID(LE_PARTY_CATEGORY_HOME) then return end
    local instance=Call(IsInGroup,LE_PARTY_CATEGORY_INSTANCE)
    if instance==true then return "INSTANCE_CHAT" end
    if instance~=false or Call(IsInGroup,LE_PARTY_CATEGORY_HOME)~=true then return end
    local raid=Call(IsInRaid,LE_PARTY_CATEGORY_HOME)
    if raid==true then return "RAID" elseif raid==false then return "PARTY" end
end
function Buffs:Request(entry)
    local function Reject(message)
        Suite.Print(message);return false
    end
    if not Read(entry,"table") or not Read(entry.kind,"string") or entry.kind~="incoming" or not Read(entry.family,"table")
        or not Text(entry.family.key) or not Read(entry.spell,"table") or not ID(entry.spell.id) then return false end
    if not Enabled() or not Read(Suite.db.missingBuffIncoming,"boolean") or Suite.db.missingBuffIncoming~=true or not self:Context() then
        return Reject("Buff requests are available while reminders are enabled and you are alive, outside combat.")
    end
    local chat=C_ChatInfo
    if not chat or type(chat.SendChatMessage)~="function" or Call(chat.InChatMessagingLockdown)~=false then
        return Reject("Chat requests are restricted or unavailable right now. Please ask in group chat.")
    end
    local channel=self:RequestChannel()
    if not channel then return Reject("No available party, raid or instance chat. Please ask your group directly.") end
    local now=Call(GetTime)
    if not Number(now) or now<0 then return Reject("Unable to check the request cooldown. Please ask in group chat.") end
    self.requestTimes=self.requestTimes or {}
    local last=self.requestTimes[entry.family.key]
    local wait=Number(last) and math.max(0,30-(now-last)) or 0
    if Number(self.lastRequestAt) then wait=math.max(wait,3-(now-self.lastRequestAt)) end
    if wait>0 then return Reject("Please wait "..math.ceil(wait).." seconds before another buff request.") end
    -- Recheck the live family/provider and known absence/expiry at the click, not the old icon.
    self.bookDirty=true
    local current
    for _,candidate in ipairs(self:Collect()) do
        if candidate.kind=="incoming" and candidate.family.key==entry.family.key and candidate.spell.id==entry.spell.id then current=candidate;break end
    end
    if not current or not Text(current.spell.name) or #current.spell.name>200 then
        self:Queue();return Reject("That reminder changed or the buff is already present. Refreshing the bar.")
    end
    if InCombatLockdown() or Call(chat.InChatMessagingLockdown)~=false then
        return Reject("Chat requests are restricted right now. Please ask in group chat.")
    end
    local message="Could I get "..current.spell.name..(current.remaining and " refreshed, please?" or ", please?")
    self.requestTimes[entry.family.key],self.lastRequestAt=now,now
    local ok=pcall(chat.SendChatMessage,message,channel)
    if not ok then return Reject("The game could not send the buff request. Please ask in group chat.") end
    -- The native API has no delivery result. Success here means an attempt, not server confirmation.
    return true
end

local function MacroBody(index)
    if not ID(index) or type(GetMacroInfo) ~= "function" then return end
    local ok, _, _, body = pcall(GetMacroInfo, index)
    if ok and Read(body, "string") then return (body:gsub("\r\n", "\n")) end
end

local function CoatingMacro(body)
    -- Recognize the two explicit targets used by the Suite coating macros.
    local tooltip = body:match("^#showtooltip([^\n]*)\n")
    local commands = body:gsub("^#showtooltip[^\n]*\n", "")
    local uses, conditions = commands:gsub("/use %[nocombat%] ", "/use ")
    local item, hand = uses:match("^/use item:(%d+)\n/use (1[67])%s*$")
    if not item then return end
    local sameTooltip = tooltip == "" or tooltip == " item:" .. item or tooltip == " [nocombat] item:" .. item
    return tonumber(item), tonumber(hand), sameTooltip, conditions > 0
end

-- Only learned-spell conditions are stable between spellbook updates.
-- Let the client choose the branch, never guess from the tooltip or key.
local function KnownOptions(arguments)
    if not arguments:find(";", 1, true) or not arguments:find("%[%s*known:") then return false end
    for group in arguments:gmatch("%b[]") do
        for option in group:sub(2, -2):gmatch("[^,]+") do
            if not option:match("^%s*known:%s*[^%s]") then return false end
        end
    end
    return true
end

local function SpellMacro(body, scan)
    -- Read the cast commands. An explicit tooltip can display a different spell.
    local spell
    for line in body:gmatch("[^\n]+") do
        local command, arguments = line:match("^%s*(/%S+)%s+(.+)$")
        if command and command:lower() == "/cast" then
            if KnownOptions(arguments) then
                scan.known = true
                arguments = Call(SecureCmdOptionParse, arguments)
                if not Text(arguments) then return end
            end
            for clause in arguments:gmatch("[^;]+") do
                local choice = clause
                while choice:find("^%s*%b[]") do choice = choice:gsub("^%s*%b[]", "", 1) end
                local cast = choice:match("^[%s!]*(.-)%s*$")
                if cast ~= "" then
                    if not Text(cast) or cast:find("[%[%],]") then return end
                    if spell and spell:lower() ~= cast:lower() then return end
                    spell = cast
                end
            end
        elseif not line:find("^%s*#") and not line:find("^%s*$") then
            return
        end
    end
    if not spell then return end
    local name = spell:lower()
    local id = tonumber(name:match("^%d+$") or name:match("^spell:(%d+)$"))
    if not id and spell:find("%(") then
        id = Call(C_Spell and C_Spell.GetSpellIDForSpellIdentifier, spell)
        if not ID(id) then return end
    end
    return id or name
end

local function NamedMacroBody(name, scan)
    if not Text(name) then return end
    local body = MacroBody(Call(GetMacroIndexByName, name))
    if body then return body end
    -- Character macros can be present in the macro list before name lookup
    -- succeeds. Use only a unique match, once per action bar scan.
    if InCombatLockdown() or not Suite.Macros or not Suite.Macros.BuffMacroIndices then return end
    scan.indices = scan.indices or Suite.Macros:BuffMacroIndices()
    return MacroBody(scan.indices[name])
end

local function ResolveAction(slot, scan)
    if Suite.CountActivity then Suite.CountActivity("bindingNativeAction") end
    local ok,kind,id,subtype=pcall(GetActionInfo,slot)
    if not ok or not Read(kind,"string") then return end
    local actionSlot, peacefulOnly = slot, false
    if kind == "macro" or C_ActionBar and Call(C_ActionBar.IsMacroActionWithShowTooltip, slot) == true then
        -- An explicit #showtooltip can make a macro action report the displayed spell or item ID.
        local body
        if kind == "macro" and Suite.IsReadable(subtype) and subtype ~= "spell" and subtype ~= "item" then
            body = MacroBody(id)
        end
        if not body then
            local name = C_ActionBar and Call(C_ActionBar.GetActionText, slot)
            body = NamedMacroBody(name, scan)
        end
        if not body then return end
        local sameTooltip
        id, kind, sameTooltip, peacefulOnly = CoatingMacro(body)
        actionSlot = sameTooltip and slot or nil
        if not id then id, kind = SpellMacro(body, scan), "macroSpell" end
    end
    if not kind or not (kind == "spell" or kind == "item" or kind == "macroSpell" or kind == 16 or kind == 17) or not (ID(id) or kind == "macroSpell" and Text(id)) then return end
    return kind, id, actionSlot, peacefulOnly
end

local function ReadBinding(button, slot, scan)
    if Call(button.IsVisible, button) ~= true then return end
    -- Duplicate buttons can show one action with different shortcuts. Only
    -- share the action resolution within this synchronous batch.
    if scan.lastSlot ~= slot then
        scan.lastSlot, scan.known = slot, nil
        scan.kind, scan.id, scan.action, scan.peaceful = ResolveAction(slot, scan)
    elseif Suite.CountActivity then Suite.CountActivity("bindingActionReuse") end
    local kind, id, actionSlot, peacefulOnly = scan.kind, scan.id, scan.action, scan.peaceful
    if not kind then return nil, nil, nil, nil, nil, scan.known end
    local command=button.bindingAction
    local key=Text(command) and Call(GetBindingKey,command)
    if not Text(key) then
        local name=Call(button.GetName,button)
        if Text(name) then
            command="CLICK "..name..":LeftButton"
            key=Call(GetBindingKey,command)
        end
    end
    local label
    if Text(key) and (type(GetBindingAction) ~= "function" or Call(GetBindingAction,key,true) == command) then
        label = Suite.Keybinds:Shorten(key)
    end
    return kind, id, actionSlot, label, peacefulOnly, scan.known
end

local function IndexBindings(records)
    local labels = { spell = {}, macroSpell = {}, macroKey = {}, item = {}, [16] = {}, [17] = {}, records = records }
    -- Most slot notifications name only one or two buttons. Preserve
    -- duplicate sources (override bars) without walking unrelated buttons.
    labels.sources = {}
    for index, record in ipairs(records) do
        if record.known then
            labels.knownSlots = labels.knownSlots or {}
            labels.knownSlots[record.source] = true
        end
        local previousSource = labels.sources[record.source]
        if not previousSource then labels.sources[record.source] = index
        elseif type(previousSource) == "number" then labels.sources[record.source] = {previousSource, index}
        else previousSource[#previousSource + 1] = index end
        if record.kind then
            local entries = labels[record.kind]
            local previous = entries[record.id]
            if not previous or not previous.label and record.label then entries[record.id] = record end
        end
    end
    return labels
end

function Buffs:BuildBindingLabels()
    if Suite.CountActivity then Suite.CountActivity("bindingScan") end
    -- A combat entry may keep the peaceful records for restoration. Never
    -- overwrite those records while building the separate combat index.
    local previous = self.bindingLabels
    local reuse = previous and previous.records
    local records, scan = {}, {}
    if type(GetActionInfo) ~= "function" then return IndexBindings(records) end
    Suite.ActionBars:VisitButtons(function(button)
        if not Suite.IsReadable(button) or not button then return end
        if button.IsForbidden and Call(button.IsForbidden,button) ~= false then return end
        local slot = button.action
        if not ID(slot) then return end
        local kind, id, action, label, peacefulOnly, known = ReadBinding(button, slot, scan)
        local i = #records + 1
        local record = reuse and reuse[i]
        if record and record.button == button and record.source == slot and record.kind == kind
            and record.id == id and record.slot == action and record.label == label and record.peacefulOnly == peacefulOnly and record.known == known then
            if Suite.CountActivity then Suite.CountActivity("bindingRecordReuse") end
        else
            record = { button = button, source = slot, kind = kind, id = id,
                slot = action, label = label, peacefulOnly = peacefulOnly, known = known }
        end
        records[i] = record
    end)
    return IndexBindings(records)
end

-- Retain the original button order so removing a winning shortcut exposes
-- the next visible copy. Only changed slots need native action/macro reads.
local function SameButtonSlots(records)
    local index, stable = 0, true
    Suite.ActionBars:VisitButtons(function(button)
        if not stable then return end
        if not Suite.IsReadable(button) or not button or button.IsForbidden and Call(button.IsForbidden, button) ~= false then
            stable = false
            return
        end
        local slot = button.action
        if not Suite.IsReadable(slot) then stable = false; return end
        if not ID(slot) then return end
        index = index + 1
        local record = records[index]
        stable = record and record.button == button and record.source == slot
    end)
    return stable and index == #records
end

local function HarmfulOnly(added)
    if not Suite.IsReadable(added) or type(added) ~= "table" or not next(added) then return false end
    for _, aura in pairs(added) do
        if not Suite.IsReadable(aura) or type(aura) ~= "table" or not Suite.IsReadable(aura.isHelpful)
            or aura.isHelpful ~= false or not Suite.IsReadable(aura.isHarmful) or aura.isHarmful ~= true then return false end
    end
    return true
end
local function EmptyAuraDelta(values)
    return Suite.IsReadable(values) and (values == nil or type(values) == "table" and next(values) == nil)
end

local spareBindingScan
function Buffs:PatchBindings(slots)
    local records = self.bindingLabels and self.bindingLabels.records
    if not records or not slots or type(GetActionInfo) ~= "function" then return end
    local sources = self.bindingLabels.sources
    if not sources then return end
    local changed, scan = false, spareBindingScan or {}
    if spareBindingScan and Suite.CountActivity then Suite.CountActivity("bindingScanReuse") end
    spareBindingScan = nil
    local checked, count = false, 0
    for slot in pairs(slots) do
        local match = sources[slot]
        if not match then
            if Suite.CountActivity then Suite.CountActivity("bindingUnknownSlot") end
            if not checked then
                for _ in pairs(slots) do
                    count = count + 1
                    if count > 16 then
                        if Suite.CountActivity then Suite.CountActivity("bindingLargeFallback") end
                        return
                    end
                end
                if not SameButtonSlots(records) then
                    if Suite.CountActivity then Suite.CountActivity("bindingLayoutChanged") end
                    return
                end
                checked = true
                if Suite.CountActivity then
                    Suite.CountActivity(count > 1 and "bindingUnknownBatch" or "bindingUntracked")
                    Suite.CountActivity("bindingStableLayout")
                end
            end
        else
            local single = type(match) == "number"
            for i = 1, single and 1 or #match do
                local index = single and match or match[i]
                local record = records[index]
                local button = record.button
                if button.IsForbidden and Call(button.IsForbidden, button) ~= false then return end
                local current = button.action
                if not ID(current) or current ~= slot then return end
                if Suite.CountActivity then Suite.CountActivity("bindingSlotRead") end
                local kind, id, action, label, peacefulOnly, known = ReadBinding(button, slot, scan)
                if kind ~= record.kind or id ~= record.id or action ~= record.slot or label ~= record.label
                    or peacefulOnly ~= record.peacefulOnly or known ~= record.known then
                    records[index] = { button = button, source = slot, kind = kind, id = id,
                        slot = action, label = label, peacefulOnly = peacefulOnly, known = known }
                    changed = true
                end
            end
        end
    end
    -- Only recycle after success. A fallback or reentrant scan cannot
    -- observe the previous batch's macro indices or action information.
    for key in pairs(scan) do scan[key] = nil end
    spareBindingScan = scan
    if Suite.CountActivity then Suite.CountActivity("bindingIndexedBatch") end
    if Suite.CountActivity then Suite.CountActivity(changed and "bindingPatch" or "bindingUnchanged") end
    if not changed then return self.bindingLabels end
    return IndexBindings(records)
end

function Buffs:BindingLabel(owner, anchor)
    local overlay=CreateFrame("Frame",nil,owner)
    overlay:SetPoint("TOPRIGHT",anchor or owner,"TOPRIGHT",-3,-2)
    overlay:SetSize(1,1)
    if overlay.SetFrameLevel and owner.GetFrameLevel then overlay:SetFrameLevel(owner:GetFrameLevel()+4) end
    overlay:EnableMouse(false)
    local label=Label(overlay,11)
    label:SetPoint("TOPRIGHT",overlay,"TOPRIGHT")
    return label
end

-- A bar may expose the base spell while the reminder uses a learned
-- rank. Share only the shortcut, never the action slot or cast selection.
local function RankShortcut(self, labels, spellID)
    local cached = labels.rankKeys and labels.rankKeys[spellID]
    if cached ~= nil then return cached or nil end
    local ranks, series = self:RankIndex()
    local wanted = ranks[spellID]
    if not wanted or not wanted.rank then return end
    local best, key = 0
    for id in pairs(series[wanted.series]) do
        local action = labels.spell[id]
        local rank = ranks[id].rank
        if action and action.label and rank and rank > best then
            best, key = rank, action.label
        end
    end
    labels.rankKeys = labels.rankKeys or {}
    labels.rankKeys[spellID] = key or false
    return key
end

function Buffs:ActionBinding(spellID, itemID, hand)
    local labels = self.bindingLabels
    if not labels then return end
    if itemID then
        local specific = labels[hand] and labels[hand][itemID]
        local direct = labels.item[itemID]
        local slot = direct and direct.slot
        if not slot and specific and (not specific.peacefulOnly or not InCombatLockdown()) then slot = specific.slot end
        return specific and specific.label or direct and direct.label, slot
    end
    local spell = spellID and labels.spell[spellID]
    if spell and spell.label then return spell.label, spell.slot end
    local macros = labels.macroSpell
    if spellID and macros and next(macros) then
        local key = labels.macroKey[spellID]
        if key == nil then
            local macro = macros[spellID]
            if not macro or not macro.label then
                local name = Call(C_Spell and C_Spell.GetSpellName, spellID)
                if not Text(name) then
                    local info = Call(C_Spell and C_Spell.GetSpellInfo, spellID)
                    if Read(info, "table") then name = info.name end
                end
                -- A temporary spell-data miss must not suppress this rank
                -- for the lifetime of an otherwise unchanged binding index.
                if not Text(name) then return RankShortcut(self, labels, spellID), spell and spell.slot end
                macro = macros[name:lower()]
            end
            key = macro and macro.label or false
            labels.macroKey[spellID] = key
        end
        if key then return key, spell and spell.slot end
    end
    if spellID then return RankShortcut(self, labels, spellID), spell and spell.slot end
end

local function ReminderAction(entry)
    if not entry or entry.kind == "incoming" then return end
    return not entry.slot and entry.spell.id or nil, entry.item and entry.item.id, entry.slot
end

function Buffs:Hotkey(button, spellID, itemID, hand)
    if button.bindingLabel then button.bindingLabel:SetText(self:ActionBinding(spellID, itemID, hand) or "") end
end

function Buffs:UpdateButtonBinding(button)
    self:Hotkey(button, ReminderAction(button.entry))
end

function Buffs:UpdateButtonCooldown(button, cooldownEvent, rebind, batch)
    local spellID, itemID, hand = ReminderAction(button.entry)
    if batch and batch.bagOnly and spellID and not itemID then
        if Suite.CountActivity then Suite.CountActivity("cooldownBagSpellSkip") end
        return
    end
    if Suite.CountActivity and (itemID or spellID) then Suite.CountActivity(itemID and "cooldownItemTarget" or "cooldownSpellTarget") end
    local _, slot = self:ActionBinding(spellID, itemID, hand)
    Timers:UpdateCooldown(button, spellID, nil, cooldownEvent, rebind, slot, true, itemID, batch)
end

function Buffs:RefreshBindingLabels(saved, rebuilding)
    self.bindingSlots = nil
    if self.bindingTimer then
        if Suite.CountActivity then Suite.CountActivity("timerCancelBuff") end
        self.bindingTimer:Cancel(); self.bindingTimer = nil
    end
    self.bindingLabels = saved or self:BuildBindingLabels()
    if self.bar and not rebuilding and not InCombatLockdown() then
        for _, button in ipairs(self.buttons) do self:UpdateButtonBinding(button) end
    end
    local native=Suite.CombatBuffs
    if native then native:UpdateBindingLabels() end
    for _, button in ipairs(Suite.BuffReminders.combatButtons) do
        self:UpdateButtonBinding(button)
    end
end

function Buffs:Button(index)
    if Suite.CountActivity then Suite.CountActivity(self.buttons[index] and "buffButtonReuse" or "buffButtonCreate") end
    if self.buttons[index] then return self.buttons[index] end
    local button = CreateFrame("Button", nil, self.bar, "SecureActionButtonTemplate,BackdropTemplate")
    self.buttons[index] = button
    button:SetSize(34, 34); Surface(button)
    button:RegisterForClicks("AnyUp", "AnyDown"); button:SetAttribute("useOnKeyDown", false)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("TOPLEFT", 2, -2); button.icon:SetPoint("BOTTOMRIGHT", -2, 2); button.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    Timers:Create(button, 14)
    button.bindingLabel=self:BindingLabel(button)
    button:SetScript("OnEnter", function() self:Tooltip(button) end)
    button:SetScript("OnLeave", function() HideTooltip(button) end)
    button:SetScript("OnHide", function() HideTooltip(button) end)
    button:SetScript("PreClick", function(_, mouseButton)
        if InCombatLockdown() or mouseButton ~= "LeftButton" then return end
        self.presentCount = nil
        local entry = button.entry
        if not Enabled() or not self:Context() or not entry then button:SetAttribute("type1", nil); self:Queue(); return end
        if (entry.slot or entry.family and entry.family.catalog.weapon) and self:FishingPoleEquipped() then
            button:SetAttribute("type1", nil); self:Queue(); return
        end
        if entry.unit then
            local target = self:Unit(entry.unit)
            local check = entry.checkUnit and self:Unit(entry.checkUnit) or target
            local needed
            if entry.family.catalog.weapon then
                needed = self:Weapon(16, Enum and Enum.WeaponSlot and Enum.WeaponSlot.MainHand, true) == false
            elseif check then
                local auras = self:Auras(check.unit)
                if entry.kind == "group" and check.unit ~= "player" then
                    needed = self:GroupNeed(entry.family, auras, check) ~= nil
                else
                    needed = self:Present(entry.family, auras, true) == false
                end
            end
            local toggleReady = not entry.family.catalog.toggle or self:Present(entry.family, self:Auras("player")) == false
            if not target or target.guid ~= entry.guid or not check or entry.checkGUID and check.guid ~= entry.checkGUID
                or entry.kind == "group" and check.unit ~= "player" and Call(C_Spell and C_Spell.IsSpellInRange, entry.spell.id, check.unit) ~= true
                or entry.kind == "group" and self:PartyOnly(entry.family.catalog,entry.spell.root or entry.spell.id) and not check.party or not needed or not toggleReady then
                button:SetAttribute("type1", nil); self:Queue()
            end
        elseif entry.kind == "coating" then
            if not Suite.BuffReminders:CoatingClick(entry) then button:SetAttribute("type1", nil); self:Queue() end
        elseif entry.kind == "poison" then
            self.itemsDirty = true
            local carried = false
            for _, item in ipairs(self:PoisonChoices()) do if entry.item and item.id == entry.item.id then carried = true end end
            if not carried or self.items.incomplete or self:Weapon(entry.slot, Enum.WeaponSlot[entry.slot == 16 and "MainHand" or "OffHand"], true) ~= false then
                button:SetAttribute("type1", nil); self:Queue()
            end
        end
    end)
    button:SetScript("PostClick", function(_, mouseButton, down)
        if InCombatLockdown() or down then return end
        if mouseButton == "RightButton" then
            local entry = button.entry
            if entry and entry.family and entry.family.key == IMBUE_KEY then self:ChooseImbue(button)
            elseif entry and entry.kind ~= "coating" then self:Cycle(entry) end
        else
            if mouseButton == "LeftButton" and button.entry and button.entry.kind == "incoming" then
                self:Request(button.entry)
            elseif mouseButton == "LeftButton" and button.entry and button.entry.kind == "coating" and not button.entry.item then
                Suite.BuffReminders:ChooseCoating(button.entry)
            end
            self:Queue()
        end
    end)
    return button
end

function Buffs:BarLayout(count)
    -- Keep shared icon coordinates beneath the compact floating movement title.
    local _, size = self:DisplayOptions()
    local stride = size + 9
    local columns = math.max(1, count)
    local caption = self.header and self.header.caption
    local titleWidth = caption and Call(caption.GetUnboundedStringWidth, caption)
    if not Number(titleWidth) or titleWidth <= 0 or titleWidth > 4096 then titleWidth = 96 end
    local width = math.ceil(math.max(titleWidth + 14 + (columns - 1) * 9, columns * stride + 5))
    return width, size + 42, size, stride
end

function Buffs:IconOffset(index, count, size)
    return (index - (count + 1) / 2) * (size + 9) - size / 2, -25
end

local function WeaponHand(entry)
    return entry.slot or entry.family and entry.family.catalog.weapon and 16
end

function Buffs:CombatRowOrder(entries)
    local ordered = {}
    for hand = 16, 17 do
        for _, entry in ipairs(entries) do
            if WeaponHand(entry) == hand then ordered[#ordered + 1] = entry end
        end
    end
    local weapons = #ordered
    for _, entry in ipairs(entries) do
        if not WeaponHand(entry) then ordered[#ordered + 1] = entry end
    end
    return ordered, weapons
end

function Buffs:LayoutEntries(entries, size)
    local offsets = {}
    local function Position(entry, index)
        local x, y = self:IconOffset(index, #entries, size)
        offsets[entry] = { x = x, y = y }
    end

    -- Only the normal bar tracks arrival order. Keep the collected entries
    -- and combat preparation independent of this visual ordering.
    local ordered, weapons = entries, 0
    if Suite.db.missingBuffCombat then
        ordered, weapons = self:CombatRowOrder(entries)
        for i = 1, weapons do Position(ordered[i], i) end
    end

    -- A change of recipient or a warning becoming missing keeps its place.
    -- Forget cleared reminders so they join on the right next time.
    local previous, keys, scan, pending = self.normalOrder or {}, {}, {}, {}
    for i = weapons + 1, #ordered do
        local entry = ordered[i]
        local key = entry.family and entry.family.key .. ":" .. (entry.spell and entry.spell.id or 0)
            or entry.kind .. ":" .. entry.slot
        keys[entry] = key
        scan[entry] = i
        pending[#pending + 1] = entry
    end
    table.sort(pending, function(a, b)
        local left, right = previous[keys[a]] or math.huge, previous[keys[b]] or math.huge
        if left == right then return scan[a] < scan[b] end
        return left < right
    end)
    self.normalOrder = {}
    for i, entry in ipairs(pending) do
        self.normalOrder[keys[entry]] = i
        Position(entry, weapons + i)
    end
    return offsets
end

function Buffs:UpdateCooldowns(cooldownEvent, rebind, bagOnly)
    if InCombatLockdown() then return end
    local batch = (#self.buttons > 1 or bagOnly) and { bagOnly = bagOnly } or nil
    for _, button in ipairs(self.buttons) do self:UpdateButtonCooldown(button, cooldownEvent, rebind, batch) end
end

function Buffs:UpdateExpiry()
    if InCombatLockdown() or not self.bar:IsShown() then return end
    local now = Call(GetTime)
    if not Number(now) then return end
    local nextUpdate, expired
    for _, button in ipairs(self.buttons) do
        local entry = button.entry
        local remaining = entry and entry.expires and entry.expires - now
        if remaining and remaining <= 0 then
            entry.expires = nil
            expired = true
        end
        local due = Timers:Expiry(button, remaining)
        if due and (not nextUpdate or due < nextUpdate) then nextUpdate = due end
    end
    if nextUpdate and C_Timer and C_Timer.NewTimer then
        if Suite.CountActivity then Suite.CountActivity("timerStartBuff") end
        self.expiryTimer = C_Timer.NewTimer(nextUpdate, function()
            self.expiryTimer = nil
            self:UpdateExpiry()
        end)
    end
    if expired then self:Queue() end
end

local function NeedsSupplies()
    if Suite.BuffReminders:UsesCoatings() then return true end
    if not Suite.db.missingBuffClass then return false end
    local class = Class("player")
    return not class or class == "ROGUE"
end

-- A bag-only notification cannot change an aura. Keep the existing timers,
-- bindings and notices if all potentially relevant supply rows are identical.
local function SameSupplies(old, current)
    if not old or not current or old.incomplete or current.incomplete
        or old.carriedIncomplete or current.carriedIncomplete or not old.byID or not current.byID
        or next(old.pendingByID or {}) or next(current.pendingByID or {}) then return false end
    if old == current then return true end
    local function Matches(a, b)
        for id, item in pairs(a.byID) do
            if (item.family or item.class == 0 and item.subclass == 6) and b.byID[id] ~= item then return false end
        end
        return true
    end
    return Matches(old, current) and Matches(current, old)
end

-- Cache only readable uncoated weapons. Active or unknown enchant timing
-- always takes the normal refresh path, including a renewal of the same oil.
local function PlainWeapon(self, slot, hand)
    if type(GetInventoryItemID) ~= "function" then return end
    local ok, id = pcall(GetInventoryItemID, "player", slot)
    if not ok or not Suite.IsReadable(id) then return end
    if id == nil then return 0 end
    if not ID(id) or self:Weapon(slot, hand) ~= false then return end
    if Suite.BuffReminders:UsesCoatings() then
        local getter = C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo
        if type(getter) ~= "function" then return end
        local success, info = pcall(getter, slot)
        if not success or not Suite.IsReadable(info) or info ~= nil then return end
    end
    return id
end

function Buffs:SameWeapons(capture)
    local hands = Enum and Enum.WeaponSlot
    local main = PlainWeapon(self, 16, hands and hands.MainHand)
    local off = PlainWeapon(self, 17, hands and hands.OffHand)
    if capture then
        self.weaponSnapshot, self.offSnapshot = main, off
    else
        return main ~= nil and off ~= nil and main == self.weaponSnapshot and off == self.offSnapshot
    end
end

-- Probe only the public roster and the range decisions made on the last
-- complete pass. A pending event, uncertain result or approaching warning
-- always wins. Never extend the original validation horizon on a hit.
function Buffs:StableRanges()
    local previous, native = self.rangeState, Suite.CombatBuffs
    if not previous or self.timer or self.bindingTimer or self.bookDirty or self.descriptorsDirty
        or self.cancelMove or self.itemsDirty and NeedsSupplies() or InCombatLockdown()
        or native and (native.metadataDirty or native.layoutPending or native.suspended)
        or not self:Context() then return false end
    local now = Call(GetTime)
    if not Number(now) or now < previous.at or now - previous.at >= 5
        or previous.warning and now + 1 >= previous.warning then return false end
    local current = self:Roster(true)
    if #current ~= #previous.all then return false end
    for i, member in ipairs(current) do
        local old = previous.all[i]
        if old.unit ~= member.unit or old.guid ~= member.guid or old.level ~= member.level
            or old.name ~= member.name or old.class ~= member.class or old.party ~= member.party
            or old.visible ~= member.visible then return false end
        if old.nearby ~= nil and member.visible and self:ProviderInRange(member.unit) ~= old.nearby then return false end
        if old.ranges then
            for id, expected in pairs(old.ranges) do
                local actual = C_Spell and Call(C_Spell.IsSpellInRange, id, member.unit)
                if not Read(actual, "boolean") or actual ~= expected then return false end
            end
        end
    end
    return true
end

function Buffs:Refresh(pass, suppliesOnly, reuseDescriptors, trigger, dirtyUnits)
    if suppliesOnly and pass and Enabled() and not InCombatLockdown() and not self.bookDirty and self.itemsDirty then
        local previous = self.items
        self.items, self.itemsDirty = Suite.MacroItems:Scan(pass), false
        local native = Suite.CombatBuffs
        local same = SameSupplies(previous, self.items)
        if Suite.CountActivity then Suite.CountActivity(same and "buffSupplySame" or "buffSupplyChangedOrPending") end
        if same and not self.bindingTimer and not self.cancelMove
            and not (native and (native.metadataDirty or native.layoutPending or native.suspended)) then
            if Suite.CountWork then Suite.CountWork("buffUnchangedSupplies") end
            return
        end
    end
    self.rangeState = nil
    self:Cancel()
    if InCombatLockdown() then Suite.AfterCombat("missingBuffs", function() self:Apply() end); return end
    if Enabled() and (not self.bindingLabels or self.bindingTimer) then self:RefreshBindingLabels() end
    Suite.BuffReminders.nextDue, Suite.BuffReminders.timedDue, Suite.BuffReminders.dueReason = nil, nil, nil
    local reuse = (suppliesOnly or reuseDescriptors) and not self.bookDirty and not self.descriptorsDirty
    local reusableFamilies = reuse
    local context = {}
    if self.flagsPending and reuse then
        local native = Suite.CombatBuffs
        reuse = native and native.SameRecipients and native:SameRecipients(context)
        if Suite.CountActivity then Suite.CountActivity(reuse and "buffFlagStable" or "buffInvalidate_UNIT_FLAGS") end
    end
    self.descriptorsDirty, self.flagsPending = nil, nil
    self.soloChecked, self.weaponSnapshot, self.offSnapshot = nil, nil, nil
    -- Keep class/recipient descriptors separate from live membership,
    -- actions and durations. New choices and tracking events mark these dirty.
    local nowCache, cache = Call(GetTime), self.familyCache
    local complete = self.learnedComplete and not (self.pendingSpells and next(self.pendingSpells))
    if not reusableFamilies or not cache or not Number(nowCache) or nowCache < cache.at
        or nowCache - cache.at >= (complete and 15 or 5) then
        cache = Number(nowCache) and { at = nowCache, providers = {} } or nil
        if Suite.CountActivity then Suite.CountActivity("buffFamilyCacheReset") end
    elseif nowCache - cache.at >= 5 and Suite.CountActivity then Suite.CountActivity("buffFamilyExtended") end
    self.familyCache, context.familyCache = cache, cache
    if Suite.CountActivity then Suite.CountActivity(reuse and "buffDescriptorsReuse" or "buffDescriptorsBuild") end
    Suite.BuffReminders:Prepare(pass, reuse, context)
    if self.bar and self.cancelMove then self:StopMoving(self.bar) end
    if not Enabled() or not self:Context(context, trigger) then
        self:SyncImbueAnchor()
        if self.bar then self:StopMoving(self.bar); self.bar:Hide() end
        self.entries, self.normalOrder, self.presentCount = {}, nil, nil
        if Enabled() and Suite.CombatBuffs then Suite.CombatBuffs:Place() end
        if not Enabled() then self.notices = {} end
        return
    end
    context.refreshGroup, context.dirtyUnits = true, reuse and dirtyUnits
    local collected = self:Collect(context, trigger, true)
    if Suite.CountActivity then
        local stamp = Call(GetTime)
        if Number(stamp) then
            if trigger == "buffCollectExit" then self.lastExitScan = stamp
            elseif self.lastExitScan and stamp >= self.lastExitScan and stamp - self.lastExitScan <= 1 then
                Suite.CountActivity("postExit_" .. (trigger or "direct"))
            end
        end
    end
    local stamp = Call(GetTime)
    if context.completePlayer and not context.uncertain and context.all and #context.all > 1 and Number(stamp) then
        local timed = Suite.BuffReminders.timedDue
        self.rangeState = { at = stamp, all = context.all, warning = timed and stamp + timed }
    end
    if context.completePlayer and (self.weaponBuffAvailable or NeedsSupplies() or Suite.db.missingBuffWeapons) then
        self:SameWeapons(true)
    end
    if context.completePlayer and context.all and #context.all == 1 then self.soloChecked = context.all[1] end
    if Suite.CountActivity and self.entries and #self.entries == #collected then
        local same = true
        for i, entry in ipairs(collected) do
            local old = self.entries[i]
            if old.kind ~= entry.kind or old.guid ~= entry.guid or old.slot ~= entry.slot
                or (old.spell and old.spell.id) ~= (entry.spell and entry.spell.id) then same = false; break end
        end
        if same then Suite.CountActivity("buffSameActions") end
    end
    self.entries = collected
    local entries, notices = self:Route(collected)
    self:Notify(notices)
    -- Reuse the secure setup only for identical routed actions. Replace all
    -- tooltip/recipient data and recompute absolute warning times on every hit.
    local stable = reusableFamilies and self.presentCount == #entries and self.bar and self.bar:IsShown()
        and not self.bar.moving and not (self.preview and self.preview:IsShown())
        and not (Suite.CombatBuffs and Suite.CombatBuffs.previewActive)
    self.presentCount = nil
    if stable then
        for i, entry in ipairs(entries) do
            local button = self.buttons[i]
            local old = button and button.entry
            if not old or not button:IsShown() or entry.slot or entry.item or old.slot or old.item
                or not entry.family or not old.family or not entry.spell or not old.spell
                or old.kind ~= entry.kind or old.guid ~= entry.guid or old.unit ~= entry.unit
                or old.passive ~= entry.passive or old.family.key ~= entry.family.key
                or old.spell.id ~= entry.spell.id or old.spell.icon ~= entry.spell.icon then
                stable = false; break
            end
        end
    end
    if stable then
        for index, entry in ipairs(entries) do
            entry.expires = Number(stamp) and Number(entry.remaining) and entry.remaining > 0 and stamp + entry.remaining or nil
            self.buttons[index].entry = entry
        end
        self.presentCount = #entries
        if Suite.CountActivity then Suite.CountActivity("buffPresentationSkip") end
        self:UpdateCooldowns(false, true)
        self:UpdateExpiry()
        Suite.BuffReminders:PlaceCombat(); Suite.BuffReminders:Schedule(); return
    end
    if Suite.CountActivity then Suite.CountActivity("buffPresentationBuild") end
    if #entries == 0 then
        self.normalOrder = nil
        self:SyncImbueAnchor()
        for _, button in ipairs(self.buttons) do
            button:Hide(); button.entry = nil
            for _, attribute in ipairs({ "type1", "spell1", "unit", "macrotext1" }) do button:SetAttribute(attribute, nil) end
        end
        if self.bar then self:StopMoving(self.bar); self.bar:Hide() end
        Suite.BuffReminders:PlaceCombat(); Suite.BuffReminders:Schedule(); return
    end
    if not self:Build() then return end
    if not self.bar.moving then self:Place(self.bar) end
    self.header.caption:SetText("Missing Buffs")
    local width, height, size = self:BarLayout(#entries)
    local offsets = self:LayoutEntries(entries, size)
    local now = Call(GetTime)
    local imbueButton
    self.bar:SetSize(width, height)
    for index, entry in ipairs(entries) do
        local button = self:Button(index)
        button.entry = entry
        if entry.family and entry.family.key == IMBUE_KEY then imbueButton = button end
        entry.expires = Number(now) and Number(entry.remaining) and entry.remaining > 0 and now + entry.remaining or nil
        button:SetSize(size,size)
        Suite.Theme:HUDText(button.countdown, math.max(11, math.floor(size * 0.36)))
        local offset = offsets[entry]
        button:ClearAllPoints(); button:SetPoint("TOPLEFT", self.bar, "TOP", offset.x, offset.y)
        for _, attribute in ipairs({ "type1", "spell1", "unit", "macrotext1" }) do button:SetAttribute(attribute, nil) end
        if entry.unit then
            button:SetAttribute("type1", "spell"); button:SetAttribute("spell1", entry.spell.id); button:SetAttribute("unit", entry.unit)
        elseif entry.item then
            button:SetAttribute("type1", "macro"); button:SetAttribute("macrotext1", "/use item:" .. entry.item.id .. "\n/use " .. entry.slot)
        end
        button.icon:SetTexture(entry.spell.icon)
        self:UpdateButtonBinding(button)
        if entry.kind == "incoming" then Suite.Theme:BuffIconBorder(button, 0.9)
        else Suite.Theme:BuffIconBorder(button, 0.8) end
        button:Show()
    end
    for index = #entries + 1, #self.buttons do
        local button = self.buttons[index]
        button:Hide(); button.entry = nil; button:SetAttribute("type1", nil); button:SetAttribute("spell1", nil); button:SetAttribute("unit", nil); button:SetAttribute("macrotext1", nil)
    end
    if self.preview and self.preview:IsShown() or Suite.CombatBuffs and Suite.CombatBuffs.previewActive then self.bar:Hide()
    else self.bar:Show() end
    self.presentCount = #entries
    self:SyncImbueAnchor(self.bar:IsShown() and imbueButton)
    self:UpdateCooldowns(false, true)
    self:UpdateExpiry()
    Suite.BuffReminders:PlaceCombat(); Suite.BuffReminders:Schedule()
end

function Buffs:Cancel()
    Suite.BuffReminders:Cancel()
    local shared = self.work and self.work.shared
    self.work = nil
    if self.timer then
        if Suite.CountActivity then Suite.CountActivity(shared and "buffSharedCancel" or "timerCancelBuff") end
        self.timer:Cancel(); self.timer = nil
    end
    if self.expiryTimer then
        if Suite.CountActivity then Suite.CountActivity("timerCancelBuff") end
        self.expiryTimer:Cancel(); self.expiryTimer = nil
    end
end
-- A solo flag notification has no party range or provider changes to resolve.
-- Never consume an aura, deadline, binding or combat recovery refresh here.
function Buffs:StableSoloFlags()
    local last, native = self.soloChecked, Suite.CombatBuffs
    if not last or InCombatLockdown() or self.bookDirty or self.descriptorsDirty or self.bindingTimer
        or self.cancelMove or self.itemsDirty and NeedsSupplies()
        or native and (native.metadataDirty or native.layoutPending or native.suspended)
        or Call(GetNumGroupMembers) ~= 0 or not self:Context() then return false end
    local player = self:Unit("player")
    return player and player.guid == last.guid and player.class == last.class
        and player.level == last.level and player.name == last.name and player.visible == last.visible
end

function Buffs:Queue(suppliesOnly, auraOnly, trigger, unit, flagsOnly)
    if self.work then
        self.work.flagsOnly = self.work.flagsOnly and flagsOnly
        if unit and Suite.CountActivity then Suite.CountActivity(flagsOnly and "buffMergedFlags" or "buffMergedAura") end
        if not unit then self.work.dirtyUnits = nil
        elseif self.work.dirtyUnits then self.work.dirtyUnits[unit] = true end
    end
    if not suppliesOnly and not auraOnly then self.descriptorsDirty = true end
    if self.work and Suite.CountActivity and (self.work.trigger == "buffCollectExit" or trigger == "buffCollectExit") then
        Suite.CountActivity("buffExitMerged")
        if suppliesOnly then Suite.CountActivity("buffExitSupplyMerged") end
    end
    if self.work and suppliesOnly and not self.work.shared and self.itemsDirty and NeedsSupplies() then
        -- Merge a bag notification into a pending aura refresh without losing
        -- the full refresh or starting a second inventory walk.
        suppliesOnly = self.work.suppliesOnly
        trigger = self.work.trigger or trigger
        if Suite.CountActivity then Suite.CountActivity("timerCancelBuff") end
        self.timer:Cancel()
        self.timer, self.work = nil, nil
    end
    if self.work and Suite.CountActivity then Suite.CountActivity("buffQueueMerged") end
    if self.work and not suppliesOnly then self.work.suppliesOnly = false end
    if not Enabled() or InCombatLockdown() or self.timer then return end
    if not C_Timer or type(C_Timer.NewTimer) ~= "function" then self:Refresh(); return end
    local work = { flagsOnly = flagsOnly, suppliesOnly = suppliesOnly, trigger = trigger, dirtyUnits = unit and { [unit] = true } }
    self.work = work
    local function Refresh(pass)
        if self.work ~= work then return end
        self.timer, self.work = nil, nil
        if Enabled() and not InCombatLockdown() then
            if work.flagsOnly and self:StableRanges() then
                self.flagsPending = nil
                if Suite.CountActivity then Suite.CountActivity("buffGroupFlagsSkip") end
                return
            end
            self:Refresh(pass, work.suppliesOnly, true, work.trigger, work.dirtyUnits)
        end
    end
    if (self.itemsDirty or trigger == "buffCollectExit" and Suite.Inventory:HasPendingRead()) and NeedsSupplies() then
        work.shared = true
        self.timer = Suite.Inventory:QueueRead(Refresh, false, trigger == "buffCollectExit" and 0.25 or nil)
    else
        if Suite.CountActivity then Suite.CountActivity("timerStartBuff") end
        self.timer = C_Timer.NewTimer(0.15, function() Refresh() end)
    end
end
function Buffs:BindingChanged(batch, slot)
    if batch and C_Timer and C_Timer.NewTimer then
        if not self.bindingTimer then self.bindingSlots = {} end
        if not ID(slot) then
            self.bindingSlots = nil
            if Suite.CountActivity then Suite.CountActivity("bindingAllSlots") end
        elseif self.bindingSlots then
            if self.bindingSlots[slot] and Suite.CountActivity then Suite.CountActivity("bindingRepeatSlot") end
            self.bindingSlots[slot] = true
        end
        if self.bindingTimer then
            if Suite.CountActivity then Suite.CountActivity("bindingMerged") end
            return
        end
        local timer
        if Suite.CountActivity then Suite.CountActivity("timerStartBuff") end
        local combat = InCombatLockdown()
        if Suite.CountActivity then Suite.CountActivity(combat and "bindingCombatBatch" or "bindingPeaceBatch") end
        timer = C_Timer.NewTimer(combat and 0.05 or 0.10, function()
            if self.bindingTimer ~= timer then return end
            self.bindingTimer = nil
            local slots = self.bindingSlots
            self.bindingSlots = nil
            if Enabled() then self:BindingChanged(false, slots) end
        end)
        self.bindingTimer = timer
        return
    end
    local patched = slot and self:PatchBindings(slot)
    if patched and patched == self.bindingLabels then return end
    self:RefreshBindingLabels(patched)
    -- The swipe already tracks spell, item and action slot. A new key
    -- label alone doesn't change the underlying cooldown.
    self:UpdateCooldowns(false, false)
    Suite.BuffReminders:UpdateCombatCooldowns(false, false)
end

function Buffs:Apply()
    self.groupAuras, self.rangeState, self.familyCache, self.presentCount = nil, nil, nil, nil
    self:Cancel(); Suite.pending.missingBuffs = nil
    self.playerRecords = nil
    self.peaceBindings, self.descriptorsDirty = nil, true
    if self.events then self.events:UnregisterAllEvents() end
    if not Enabled() then
        if self.bindingTimer then
            if Suite.CountActivity then Suite.CountActivity("timerCancelBuff") end
            self.bindingTimer:Cancel(); self.bindingTimer = nil
        end
        self.bindingLabels, self.bindingSlots = nil, nil
        self:SetPreview(false)
        Suite.AfterCombat("missingBuffs", function() self:Refresh() end); return
    end
    Suite.AfterCombat("missingBuffs", function()
    if not Enabled() then return end
        if not self.events then
            self.events = CreateFrame("Frame")
            self.events:SetScript("OnEvent", function(_, event, unit, update)
                if Suite.CountActivity then Suite.CountActivity("dispatchBuffs") end
                if event == "UNIT_AURA" and not InCombatLockdown() and Suite.IsReadable(update)
                    and type(update) == "table" and Suite.IsReadable(update.isFullUpdate) and update.isFullUpdate == false
                    and EmptyAuraDelta(update.updatedAuraInstanceIDs) and EmptyAuraDelta(update.removedAuraInstanceIDs) then
                    local empty = EmptyAuraDelta(update.addedAuras)
                    if empty or HarmfulOnly(update.addedAuras) then
                        if Suite.CountActivity then Suite.CountActivity(empty and "buffEmptyDeltaSkip" or "buffHarmfulSkip") end
                        return
                    end
                end
                -- Initial action bars may still be populating during addon setup.
                if event == "PLAYER_ENTERING_WORLD" and not InCombatLockdown() then self.bindingLabels = nil end
                if event == "SPELLS_CHANGED" and self.bindingLabels and self.bindingLabels.knownSlots then
                    self.peaceBindings = nil
                    for slot in pairs(self.bindingLabels.knownSlots) do self:BindingChanged(true, slot) end
                end
                if event == "SPELL_DATA_LOAD_RESULT" then
                    if ID(unit) and not (self.pendingSpells and self.pendingSpells[unit])
                        and self.learnedComplete and not self.bookDirty then
                        if Suite.CountActivity then Suite.CountActivity("spellLoadIgnored") end
                        return
                    end
                    if ID(unit) and self.pendingSpells then self.pendingSpells[unit] = nil end
                    if Suite.CountActivity then Suite.CountActivity("spellLoadRefresh") end
                end
                if event == "ITEM_DATA_LOAD_RESULT" then
                    local items = self.items
                    local needed = ID(unit) and items and (items.unknownSlot or items.pendingByID and items.pendingByID[unit])
                    if Suite.CountItemLoad then Suite.CountItemLoad("Buffs", needed, unit) end
                    if not needed then return end
                    if self.itemsDirty and self.work and self.work.shared and not InCombatLockdown() then
                        if Suite.CountActivity then Suite.CountActivity("buffLoadMerged") end
                        return
                    end
                end
                if event == "BAG_UPDATE_DELAYED" and not NeedsSupplies() then
                    self.itemsDirty = true
                    if Suite.CountWork then Suite.CountWork("buffBagSkips") end
                    return
                end
                if event == "UNIT_AURA" or event == "UNIT_FLAGS" or event == "UNIT_CONNECTION"
                    or event == "UNIT_LEVEL" or event == "UNIT_INVENTORY_CHANGED" then
                    if not Text(unit) or not (unit == "player" or unit:match("^party%d+$") or unit:match("^raid%d+$")) then return end
                end
                if event == "UPDATE_BINDINGS" or event == "UPDATE_MACROS" or event == "ACTIONBAR_SLOT_CHANGED" or event == "ACTIONBAR_PAGE_CHANGED"
                    or event == "UPDATE_SHAPESHIFT_FORM" or event == "UPDATE_BONUS_ACTIONBAR" then
                    self.peaceBindings = nil
                    if Suite.CountActivity then
                        Suite.CountActivity("binding_" .. event)
                        if event == "ACTIONBAR_SLOT_CHANGED" and not Suite.IsReadable(unit) then Suite.CountActivity("bindingRestricted") end
                    end
                    self:BindingChanged(event == "ACTIONBAR_SLOT_CHANGED" or event == "UPDATE_MACROS",
                        event == "ACTIONBAR_SLOT_CHANGED" and ID(unit) and unit or nil)
                    return
                elseif event == "PLAYER_REGEN_DISABLED" then
                    self.groupAuras, self.rangeState, self.familyCache, self.presentCount = nil, nil, nil, nil
                    self.soloChecked, self.weaponSnapshot, self.offSnapshot = nil, nil, nil
                    self:Cancel(); self:SetPreview(false)
                    -- Preserve the last non-combat index only when no binding
                    -- event is pending. Still resolve combat-specific shortcuts.
                    self.peaceBindings = not self.bindingTimer and self.bindingLabels or nil
                    self:RefreshBindingLabels()
                    if self.bar and self.bar.moving then self.cancelMove = true end
                end
                -- Only the player's equipment can change our weapon actions.
                -- Leave actual weapon, coating, poison and enchant notifications live.
                if event == "UNIT_INVENTORY_CHANGED" then
                    if unit ~= "player" then
                        if Suite.CountActivity then Suite.CountActivity("buffInventoryPartySkip") end
                        return
                    end
                    if self.weaponBuffAvailable == false and not self.poisonOptionsAvailable
                        and not self.bookDirty and not self.descriptorsDirty and not NeedsSupplies()
                        and not Suite.db.missingBuffWeapons then
                        if Suite.CountActivity then Suite.CountActivity("buffInventoryInactiveSkip") end
                        return
                    end
                    if not InCombatLockdown() and self.weaponSnapshot and not self.bookDirty and not self.descriptorsDirty
                        and (not self.itemsDirty or not NeedsSupplies()) and self:SameWeapons() then
                        if self.itemsDirty and Suite.CountActivity then Suite.CountActivity("buffInventoryNoSupplies") end
                        if Suite.CountActivity then Suite.CountActivity("buffInventorySame") end
                        return
                    end
                    if Suite.CountActivity then Suite.CountActivity("buffInventoryRefresh") end
                end
                Suite.BuffReminders:OnEvent(event)
                if event == "PLAYER_REGEN_DISABLED" then return
                elseif Suite.BuffReminders:IsCooldownEvent(event) then
                    -- Combat swipes were handled by BuffReminders above.
                    if not InCombatLockdown() then self:UpdateCooldowns(true, false, event == "BAG_UPDATE_COOLDOWN")
                    elseif Suite.CountActivity then Suite.CountActivity("cooldownPeaceDispatchSkip") end
                elseif event == "PLAYER_REGEN_ENABLED" then
                    if Suite.CountActivity and self.peaceBindings then Suite.CountActivity("bindingReuse") end
                    -- Combat entry cleared presentCount. The mandatory exit
                    -- rebuild will bind the new visible buttons exactly once.
                    local rebuilding = not self.presentCount and not InCombatLockdown()
                    if rebuilding and Suite.CountActivity then Suite.CountActivity("buffExitBindingFold") end
                    self:RefreshBindingLabels(self.peaceBindings, rebuilding)
                    self.peaceBindings = nil
                    -- A settled inventory pass can already be waiting when
                    -- combat ends. Fold any following loot into that pass.
                    local pending = Suite.Inventory:HasPendingRead() and NeedsSupplies()
                    if (pending or self.itemsDirty and NeedsSupplies() or self.work or self.flagsPending) and not InCombatLockdown() then
                        if pending and Suite.CountActivity then Suite.CountActivity("buffExitInventoryJoin") end
                        -- Join pending flags, aura and inventory work without exposing stale actions.
                        if self.bar then self.bar:Hide() end
                        if Suite.CountActivity then Suite.CountActivity("buffExitDeferred") end
                        self:Queue(false, true, "buffCollectExit")
                        Suite.Inventory:MarkExit()
                    else
                        if Suite.CountActivity then Suite.CountActivity("buffExitImmediate") end
                        self:Refresh({}, false, true, "buffCollectExit")
                    end
                else
                    if event == "SPELLS_CHANGED" or event == "SKILL_LINES_CHANGED" or event == "SPELL_DATA_LOAD_RESULT" or event == "PLAYER_ENTERING_WORLD" then self.bookDirty = true end
                    if event == "BAG_UPDATE_DELAYED" or event == "ITEM_DATA_LOAD_RESULT" or event == "PLAYER_ENTERING_WORLD" then self.itemsDirty = true end
                    if Suite.CountWork and self.itemsDirty and NeedsSupplies() then Suite.CountWork("buffTrigger_" .. event) end
                    if self.bookDirty then self.peaceBindings = nil end
                    local liveOnly = event == "UNIT_AURA" or event == "UNIT_INVENTORY_CHANGED"
                        or event == "WEAPON_ENCHANT_CHANGED" or event == "WEAPON_SLOT_CHANGED"
                        or event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_UPDATE_RESTING"
                    if Suite.CountActivity then Suite.CountActivity("buffRequest_" .. event) end
                    if event == "UNIT_FLAGS" then
                        if unit == "player" and self:StableSoloFlags() then
                            if Suite.CountActivity then
                                Suite.CountActivity("buffFlagStable")
                                Suite.CountActivity(self.work and "buffFlagMerged" or "buffFlagCollectSkip")
                            end
                            return
                        end
                        self.flagsPending, liveOnly = true, true
                    elseif Suite.CountActivity and not liveOnly and event ~= "BAG_UPDATE_DELAYED" and event ~= "ITEM_DATA_LOAD_RESULT" then
                        Suite.CountActivity("buffInvalidate_" .. event)
                    end
                    self:Queue(event == "BAG_UPDATE_DELAYED" or event == "ITEM_DATA_LOAD_RESULT", liveOnly,
                        Suite.CountActivity and ("buffCollect_" .. event), (event == "UNIT_AURA" or event == "UNIT_FLAGS") and unit, event == "UNIT_FLAGS")
                end
            end)
        end
        for _, event in ipairs({ "UNIT_AURA", "GROUP_ROSTER_UPDATE", "UNIT_CONNECTION", "UNIT_LEVEL", "PLAYER_LEVEL_UP", "SPELLS_CHANGED", "SKILL_LINES_CHANGED", "SPELL_DATA_LOAD_RESULT",
            "PLAYER_ENTERING_WORLD", "PLAYER_UPDATE_RESTING", "MINIMAP_UPDATE_TRACKING", "ZONE_CHANGED_NEW_AREA", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "ITEM_DATA_LOAD_RESULT",
            "UNIT_INVENTORY_CHANGED", "WEAPON_ENCHANT_CHANGED", "WEAPON_SLOT_CHANGED", "UNIT_FLAGS", "PLAYER_ALIVE", "PLAYER_UNGHOST",
            "SPELL_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_COOLDOWN", "BAG_UPDATE_COOLDOWN",
            "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UPDATE_BINDINGS", "UPDATE_MACROS", "ACTIONBAR_SLOT_CHANGED",
            "ACTIONBAR_PAGE_CHANGED", "UPDATE_SHAPESHIFT_FORM", "UPDATE_BONUS_ACTIONBAR" }) do
            if C_EventUtils and type(C_EventUtils.IsEventValid) == "function" then
                if Call(C_EventUtils.IsEventValid, event) == true then self.events:RegisterEvent(event) end
            else
                -- Older clients may reject optional events without exposing a validity query.
                pcall(self.events.RegisterEvent, self.events, event)
            end
        end
        self:Refresh()
    end)
end

function Buffs:SetPreview(show)
    if Suite.CombatBuffs then Suite.CombatBuffs:SetPreview(false) end
    if not show then
        if self.preview and self.preview:IsShown() then self:StopMoving(self.preview); self.preview:Hide(); self:Queue() end
        return
    end
    if InCombatLockdown() or not self.settingsVisible then return end
    if not self.preview then
        local preview = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        self.preview = preview
        preview:SetFrameStrata("DIALOG")
        preview:EnableMouse(false); self:Header(preview, "Missing Buffs", true)
        preview.samples = {}
        preview:SetScript("OnHide", function()
            self:StopMoving(preview)
            if self.bar and not InCombatLockdown() then self:Place(self.bar) end
            Suite.GUI:EndWorldPreview(true, self)
        end)
    end
    local entries = self:PreviewEntries()
    local width, height, size, stride = self:BarLayout(#entries)
    self.preview:SetSize(width, height)
    for index, entry in ipairs(entries) do
        local sample = self.preview.samples[index]
        if not sample then
            sample = CreateFrame("Frame", nil, self.preview, "BackdropTemplate"); Surface(sample); sample:EnableMouse(false)
            sample.icon = sample:CreateTexture(nil, "ARTWORK")
            sample.icon:SetPoint("TOPLEFT", 2, -2); sample.icon:SetPoint("BOTTOMRIGHT", -2, 2)
            sample.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
            self.preview.samples[index] = sample
        end
        sample:SetSize(size, size); sample:ClearAllPoints()
        sample:SetPoint("TOPLEFT", self.preview, "TOPLEFT", (width - (#entries * stride - 9)) / 2 + (index - 1) * stride, -25)
        sample.icon:SetTexture(entry.spell.icon); sample:Show()
    end
    for index = #entries + 1, #self.preview.samples do self.preview.samples[index]:Hide() end
    self:Place(self.preview); self.preview:Show()
    if self.bar then self.bar:Hide() end
    return true
end

function Buffs:PreviewEntries()
    local entries, native = {}, Suite.CombatBuffs
    for _, key in ipairs(native and native.order or {}) do
        local record = native.records[key]
        if record then
            entries[#entries + 1] = { spell = record.descriptor.spell }
        end
        if #entries == 3 then break end
    end
    if #entries == 0 then
        for _, entry in ipairs(self.entries or {}) do
            if entry.spell then entries[#entries + 1] = { spell = entry.spell } end
            if #entries == 3 then break end
        end
    end
    if #entries == 0 then entries[1] = { spell = self:Spell(6673) or { name = "Sample buff", icon = 134400 } } end
    return entries
end
function Buffs:SetSettingsVisible(visible)
    self.settingsVisible = visible
    if not visible then self:SetPreview(false) end
end
function Buffs:ResetPosition()
    if InCombatLockdown() then return end
    Suite.db.missingBuffPosition = {}
    Suite.SleepingBag:Place()
    if self.bar then self:Place(self.bar) end
    if self.preview then self:Place(self.preview) end
    Suite.BuffReminders:PlaceCombat()
end
function Buffs:ResetChoices()
    Suite.db.missingBuffChoices = {}; self:Queue()
end
