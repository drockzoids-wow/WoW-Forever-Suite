local _, Suite = ...
local Timers = Suite.ReminderTimers
local Extra = { combatButtons = {} }
Suite.BuffReminders = Extra
table.insert(Suite.modules, Extra)
local function Read(v, kind) return Suite.IsReadable(v) and type(v) == kind end
local function Number(v) return Read(v, "number") and v == v and v >= 0 and v < math.huge end
local function ID(v) return Number(v) and v > 0 and v % 1 == 0 and v <= 2147483647 end
local function Text(v) return Read(v, "string") and #v > 0 and #v <= 240 and not v:find("[%c|]") end
local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and Suite.IsReadable(value) then return value end
end
local function ClassForBuffs(unit)
    if type(UnitClass) ~= "function" then return end
    local ok,_,class=pcall(UnitClass,unit)
    if ok and Text(class) then return class end
end
local function Enabled() return Suite.db and Suite.db.missingBuffs == true end
local function ActiveCombat() return Enabled() and Suite.db.missingBuffCombat == true and InCombatLockdown() end
local function Surface(frame)
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    frame:SetBackdropColor(0.035, 0.05, 0.065, 0.94); Suite.Theme:BuffIconBorder(frame, 0.8)
end
local function Label(parent, size)
    local font = parent:CreateFontString(nil, "OVERLAY"); Suite.Theme:HUDText(font, size)
    font:SetTextColor(0.88, 0.91, 0.93); return font
end
function Extra:Custom(value)
    local result, seen = {}, {}
    if not Read(value, "table") then return result end
    local count = #value
    if not Number(count) or count > 8 then return result end
    for index = 1, count do
        local item = value[index]
        if Read(item, "table") and ID(item.id) and not seen[item.id] then
            result[#result + 1] = { id = item.id, group = Read(item.group, "boolean") and item.group or false }; seen[item.id] = true
        end
    end
    return result
end
function Extra:Warning(duration)
    return Number(duration) and duration >= 1800 and Suite.db.missingBuffWarning or 15
end
function Extra:Due(seconds, reason)
    if not Number(seconds) or seconds <= 0 then return end
    if not self.nextDue then self.timedDue, self.dueReason = nil, nil end
    local range = reason == "Outgoing" or reason == "Incoming" or reason == "Hidden"
    if not range then self.timedDue = math.min(self.timedDue or math.huge, seconds) end
    if not self.nextDue or seconds < self.nextDue or seconds == self.nextDue and not range then
        self.nextDue, self.dueReason = seconds, reason or "Aura"
    end
    if Suite.CountActivity then Suite.CountActivity("buffDue_" .. (reason or "Aura")) end
end
function Extra:AuraRecord(aura, previous)
    local duration = Number(aura.duration) and aura.duration or nil
    local expiry = Number(aura.expirationTime) and aura.expirationTime or nil
    -- Callers have validated the public name and spell ID. Share only
    -- immutable fields after re-reading timing, including same-ID renewals.
    if previous and previous.name == aura.name and previous.id == aura.spellId
        and previous.duration == duration and previous.expiry == expiry then
        if Suite.CountActivity then Suite.CountActivity("buffTimingReuse") end
        return previous
    end
    if Suite.CountActivity then Suite.CountActivity("buffTimingBuild") end
    return { name = aura.name, id = aura.spellId, duration = duration, expiry = expiry }
end
function Extra:Presence(family, auras)
    if not auras then return end
    local now = Call(GetTime)
    if not Number(now) then return true end -- Unknown timing cannot authorize a refresh action.
    local found, remaining, covering = false, nil, nil
    for _, aura in ipairs(auras.records or {}) do
        if family.names[aura.name] or family.ids[aura.id] then
            found = true
            if not aura.expiry or aura.expiry == 0 or family.catalog.toggle then return true end
            local seconds = aura.expiry - now
            local warning = self:Warning(aura.duration)
            if seconds > warning then covering = math.max(covering or 0, seconds - warning) end
            remaining = math.max(remaining or 0, seconds)
        end
    end
    if covering then self:Due(covering + 0.05); return true end
    return false, found and remaining and remaining > 0 and remaining or nil
end
function Extra:AppendCustom(families, learned)
    local seen = {}
    for _, family in ipairs(families) do for name in pairs(family.names) do seen[name] = true end end
    for _, record in ipairs(Suite.db.missingBuffCustom or {}) do
        local reference = Suite.MissingBuffs:Spell(record.id)
        local spell = reference and learned[reference.name]
        if spell and not seen[spell.name] and Suite.db.missingBuffChoices["CUSTOM:" .. record.id] ~= 0 then
            local key = "CUSTOM:" .. record.id
            families[#families + 1] = { key = key, spell = spell,
                choices = { spell }, names = { [spell.name] = true }, ids = { [record.id] = true, [spell.id] = true },
                catalog = { key = key, roots = { record.id }, group = record.group, custom = true } }
            seen[spell.name] = true
        end
    end
end
function Extra:CoatingState(record)
    if not C_PaperDollInfo or type(C_PaperDollInfo.GetTemporaryEnchantmentInfo) ~= "function" then return end
    local weapon = Call(GetInventoryItemID, "player", record.slot)
    if not ID(weapon) or weapon ~= record.weapon then return end
    local ok, info = pcall(C_PaperDollInfo.GetTemporaryEnchantmentInfo, record.slot)
    if not ok or not Suite.IsReadable(info) then return end
    if info == nil then return true end
    if not Read(info, "table") or not Read(info.hasExpirationTime, "boolean") then return end
    if not info.hasExpirationTime or not Number(info.remainingTimeMs) then return false end
    if info.remainingTimeMs == 0 then return true end
    local seconds = info.remainingTimeMs / 1000
    if Suite.db.missingBuffExpiry and seconds <= Suite.db.missingBuffWarning then return true, seconds end
    if Suite.db.missingBuffExpiry then self:Due(seconds - Suite.db.missingBuffWarning + 0.05, "Weapon") end
    return false
end
function Extra:CoatingItem(snapshot, entry, slot)
    if entry.item then
        if snapshot.pendingByID and snapshot.pendingByID[entry.item] then return nil, true end
        local item = snapshot.byID and snapshot.byID[entry.item]
        if item and not Suite.MacroItems:IsWeaponCoating(item) then return nil, false end
        if item and item.family then
            local matching, _, pending = Suite.MacroItems:WeaponStone({ list = { item }, pending = snapshot.pending }, slot)
            return matching, pending
        end
        return item, false
    end
    local item, _, pending = Suite.MacroItems:WeaponStone(snapshot, slot)
    return item, pending
end
function Extra:CoatingChoices(snapshot, recipe, slot)
    local choices = {}
    for _, candidate in ipairs(Suite.MacroItems:Choices(snapshot, recipe)) do
        local compatible = self:CoatingItem(snapshot, { item = candidate.id }, slot)
        if compatible then choices[#choices + 1] = compatible end
    end
    return choices
end
function Extra:ChooseCoating(entry)
    if InCombatLockdown() or not Enabled() or not entry or entry.item then return end
    for _, choice in ipairs(Suite.macroDB and Suite.macroDB.entries or {}) do
        if choice.recipe == (entry.slot == 16 and "mainhand" or "offhand") then
            Suite.GUI.macroSelected = choice
            Suite.GUI:OpenPage("macros")
            return
        end
    end
end
function Extra:UsesCoatings()
    if not Suite.db.missingBuffWeapons then return false end
    for _, entry in ipairs(Suite.macroDB and Suite.macroDB.entries or {}) do
        if entry.recipe == "mainhand" or entry.recipe == "offhand" then return true end
    end
    return false
end

function Extra:Prepare(pass, reuseDescriptors, context)
    if InCombatLockdown() or not Enabled() then return end
    self.combatSlots, self.combatSlotLabels = 0, {}
    self.combatFallback = {}
    local native = Suite.CombatBuffs
    if native and (not reuseDescriptors or native.metadataDirty or native.layoutPending or native.suspended) then
        if Suite.CountActivity then
            Suite.CountActivity(native.metadataDirty and "buffPrepareMetadata" or native.layoutPending and "buffPrepareLayout"
                or native.suspended and "buffPrepareSuspended" or "buffPrepareRefresh")
        end
        reuseDescriptors = false
        native:Prepare(context)
    elseif native then
        native:SetLeadingRows(0)
        if Suite.CountActivity then Suite.CountActivity("buffDescriptorReuse") end
    end
    local buffs = Suite.MissingBuffs
    local previous = reuseDescriptors and self.watches
    self.watches, self.coatings, self.poisons = nil, nil, nil
    if not Suite.db.missingBuffCombat and not Suite.db.missingBuffWeapons then return end
    self.watches, self.coatings = previous or {}, {}
    local fishing = buffs:FishingPoleEquipped()
    if context then context.fishing = fishing end
    if Suite.db.missingBuffCombat then
        if buffs.bookDirty then buffs.learned, buffs.learnedComplete = buffs:Learned(); buffs.bookDirty = false end
        local class
        if type(UnitClass) == "function" then local ok, _, token = pcall(UnitClass, "player"); if ok and Text(token) then class = token end end
        if class then
            if not previous then
                for _, family in ipairs(buffs:Families(class, buffs.learned or {}, context)) do
                    local catalog = family.catalog
                    -- Prepare an imbue even with a pole equipped so an in-combat
                    -- weapon swap can show the passive reminder without rebuilding.
                    if family.spell and (catalog.combat or catalog.weapon)
                        and not catalog.custom and not catalog.outOfCombatOnly
                        and ((not catalog.group or catalog.upkeep) and Suite.db.missingBuffClass or catalog.group and Suite.db.missingBuffSelf or catalog.group and Suite.db.missingBuffOutgoing) then
                        self.watches[#self.watches + 1] = family
                    end
                end
            end
            if not fishing and class == "ROGUE" and Suite.db.missingBuffClass then
                local choices = buffs:PoisonChoices(pass)
                if #choices > 0 or C_SpellBook and Call(C_SpellBook.IsSpellKnown, 2842) == true then
                    self.poisons = {}
                    for _, hand in ipairs({ {16, "main", "MainHand", "MH"}, {17, "off", "OffHand", "OH"} }) do
                        local weapon = Call(GetInventoryItemID, "player", hand[1])
                        if ID(weapon) and buffs:Weapon(hand[1], Enum and Enum.WeaponSlot and Enum.WeaponSlot[hand[3]], true) ~= nil then
                            local chosen
                            local selected = Suite.db.missingBuffChoices["ROGUE:poison:" .. hand[2]]
                            for _, item in ipairs(choices) do if item.id == selected then chosen = item end end
                            chosen = chosen or choices[1]
                            self.poisons[#self.poisons + 1] = { kind = "poison", slot = hand[1], hand = hand[4], weapon = weapon, item = chosen,
                                spell = { name = chosen and chosen.name or "Poison", icon = ID(chosen and chosen.icon) and chosen.icon or 132273 }, names = { hand[4] } }
                        end
                    end
                end
            end
        end
    end
    if not fishing and self:UsesCoatings() then
        if buffs.itemsDirty or not buffs.items then buffs.items = Suite.MacroItems:Scan(pass); buffs.itemsDirty = false end
        local snapshot = buffs.items
        if snapshot and not snapshot.incomplete then
            for _, entry in ipairs(Suite.macroDB and Suite.macroDB.entries or {}) do
                local slot = entry.recipe == "mainhand" and 16 or entry.recipe == "offhand" and 17 or nil
                local selected = entry.item and snapshot.byID and snapshot.byID[entry.item]
                if slot and ID(entry.item) and not selected then
                    selected = Suite.MacroItems:Read(entry.item, nil, nil, Call(UnitLevel, "player"), snapshot.english)
                end
                if slot and not (selected and not Suite.MacroItems:IsWeaponCoating(selected)) then
                    local weapon = Call(GetInventoryItemID, "player", slot)
                    local ok, _, _, _, _, _, class
                    if ID(weapon) and C_Item and type(C_Item.GetItemInfoInstant) == "function" then
                        ok, _, _, _, _, _, class = pcall(C_Item.GetItemInfoInstant, weapon)
                    end
                    if ok and Number(class) and class == 2 then
                        local item, pending = self:CoatingItem(snapshot, entry, slot)
                        local choices = not item and self:CoatingChoices(snapshot, entry.recipe, slot) or nil
                        local display = item or choices and choices[1]
                        local icon = display and Call(C_Item.GetItemIconByID, display.id)
                        if not ID(icon) then icon = display and display.icon end
                        local name = item and item.name or choices and #choices > 0 and "Choose weapon coating"
                            or entry.item and Call(C_Item.GetItemNameByID, entry.item) or "Weapon coating"
                        local record = { kind = "coating", slot = slot, hand = slot == 16 and "MH" or "OH", weapon = weapon,
                            item = item, choices = choices, chosenID = entry.item, names = { slot == 16 and "Main hand" or "Off hand" },
                            spell = { name = Text(name) and name or "Weapon coating", icon = ID(icon) and icon or 134400 } }
                        if not pending then self.coatings[#self.coatings + 1] = record end
                    end
                end
            end
        end
    end
    if Suite.db.missingBuffCombat then
        local coverage = Suite.CombatBuffs and Suite.CombatBuffs.coverage or {}
        local slots = #(self.poisons or {})
        for _, record in ipairs(self.poisons or {}) do
            self.combatSlotLabels[#self.combatSlotLabels + 1] = record.hand .. " poison"
        end
        -- Selection/no-supply prompts are outside-combat only. AddCoatings
        -- cannot display them in combat, so they must not displace aura icons.
        for _, record in ipairs(self.coatings or {}) do
            if record.item then
                slots = slots + 1
                self.combatSlotLabels[#self.combatSlotLabels + 1] = record.hand .. " " .. record.item.name
            end
        end
        for _, family in ipairs(self.watches or {}) do
            if not coverage[family.key] then
                slots = slots + 1
                self.combatFallback[family.key] = true
                self.combatSlotLabels[#self.combatSlotLabels + 1] = family.spell.name
            end
        end
        self.combatSlots = math.min(8, slots)
        self:BuildCombat()
    end
    self:PlaceCombat()
end
function Extra:AddCoatings(entries)
    if not Suite.db.missingBuffWeapons then return end
    for _, record in ipairs(self.coatings or {}) do
        local needed, remaining = self:CoatingState(record)
        if needed and (not InCombatLockdown() or record.item and not Suite.MissingBuffs.itemsDirty) then
            local entry = {}
            for key, value in pairs(record) do entry[key] = value end
            entry.remaining = remaining; entries[#entries + 1] = entry
        end
    end
end
function Extra:HasCoating(slot)
    if not Suite.db.missingBuffWeapons then return false end
    for _, record in ipairs(self.coatings or {}) do if record.slot == slot and (record.item or record.choices and #record.choices > 0) then return true end end
    return false
end
function Extra:CoatingClick(entry)
    local needed = self:CoatingState(entry)
    if not needed or not entry.item then return false end
    if not Suite.db.missingBuffWeapons then return false end
    local choice
    for _, candidate in ipairs(Suite.macroDB and Suite.macroDB.entries or {}) do
        if candidate.recipe == (entry.slot == 16 and "mainhand" or "offhand") then choice = candidate; break end
    end
    if not choice or choice.item ~= entry.chosenID then return false end
    local snapshot = Suite.MacroItems:Scan()
    if not snapshot or snapshot.incomplete then return false end
    local item = self:CoatingItem(snapshot, choice, entry.slot)
    return item and item.id == entry.item.id or false
end
function Extra:AddCombatPoisons(entries)
    if not Suite.db.missingBuffClass then return end
    for _, entry in ipairs(self.poisons or {}) do
        local weapon = Call(GetInventoryItemID, "player", entry.slot)
        if ID(weapon) and weapon == entry.weapon and not self:HasCoating(entry.slot) then
            local present = Suite.MissingBuffs:Weapon(entry.slot, Enum and Enum.WeaponSlot and Enum.WeaponSlot[entry.slot == 16 and "MainHand" or "OffHand"], true)
            local needed, remaining = self:CoatingState(entry)
            if present == false or present == true and needed == true and remaining then
                local reminder = {}; for key, value in pairs(entry) do reminder[key] = value end
                reminder.remaining = present == true and remaining or nil
                entries[#entries + 1] = reminder
            end
        end
    end
end
function Extra:Cancel()
    self.lastCooldown, self.cooldownBagOnly, self.cooldownActionOnly, self.cooldownSpell = nil, nil, nil, nil
    if self.cooldownTimer then
        if Suite.CountActivity then Suite.CountActivity("timerCancelReminder") end
        self.cooldownTimer:Cancel(); self.cooldownTimer = nil
    end
    self.token = nil
    if self.deadline then
        if Suite.CountActivity then Suite.CountActivity("timerCancelReminder") end
        self.deadline:Cancel(); self.deadline = nil
    end
    if self.combatTimer then
        if Suite.CountActivity then Suite.CountActivity("timerCancelReminder") end
        self.combatTimer:Cancel(); self.combatTimer = nil
    end
end
function Extra:Schedule()
    if self.deadline then
        if Suite.CountActivity then Suite.CountActivity("timerCancelReminder") end
        self.deadline:Cancel(); self.deadline = nil
    end
    if not Enabled() or not self.nextDue or not C_Timer or type(C_Timer.NewTimer) ~= "function" then return end
    local token = {}; self.token = token
    if Suite.CountActivity then Suite.CountActivity("timerStartReminder") end
    local reason = self.dueReason or "Other"
    self.deadline = C_Timer.NewTimer(math.max(0.2, self.nextDue), function()
        if self.token ~= token then return end
        self.deadline = nil
        if ActiveCombat() then self:RefreshCombat()
        elseif Enabled() and not InCombatLockdown() then
            if Suite.CountActivity then Suite.CountActivity("buffDeadline_" .. reason) end
            local buffs = Suite.MissingBuffs
            if (reason == "Outgoing" or reason == "Incoming" or reason == "Hidden")
                and buffs:StableRanges() then
                if Suite.CountActivity then Suite.CountActivity("buffRangeOnly") end
                self:Schedule()
            else
                if Suite.CountActivity then Suite.CountActivity("buffDeadlineFull") end
                buffs:Refresh(nil, false, true, "buffCollectDeadline")
            end
        end
    end)
end
function Extra:Names(entry)
    local names = {}
    for index = 1, math.min(5, #entry.names) do names[#names + 1] = entry.names[index] end
    return table.concat(names, ", ") .. (#entry.names > 5 and (" +" .. (#entry.names - 5) .. " more") or "")
end
function Extra:Tooltip(button, combat)
    local entry = button.entry
    if not entry or not GameTooltip then return end
    GameTooltip:SetOwner(button, "ANCHOR_BOTTOM"); GameTooltip:AddLine(entry.spell.name, 0.41, 0.84, 0.75)
    GameTooltip:AddLine(entry.remaining and ((#entry.names > 1 and "Missing or expiring within " or "Expiring within ") .. math.ceil(entry.remaining) .. " seconds") or "Missing", 1, 0.82, 0.4)
    GameTooltip:AddLine(self:Names(entry), 1, 1, 1, true)
    GameTooltip:AddLine(combat and "Reminder only. Refresh from your action bar during combat."
        or entry.item and "Left-click applies the selected coating. Native replacement rules apply."
        or "Carried coatings are available. Click to choose this hand's item in Macros.", 0.7, 0.8, 0.8, true)
    GameTooltip:Show()
end
function Extra:BuildCombat()
    if self.combatFrame or InCombatLockdown() then return end
    -- Independent, unprotected presentation. Never parent this to secure buff widgets.
    local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate"); self.combatFrame = frame
    frame:SetFrameStrata("MEDIUM"); frame:EnableMouse(false)
    local title = Label(frame, 10); title:SetPoint("CENTER", frame, "TOP", 0, -11.5); title:SetText("Missing Buffs")
    self.combatTitle = title
    for index = 1, 8 do
        local button = CreateFrame("Frame", nil, frame, "BackdropTemplate"); Surface(button); button:SetSize(34, 34)
        button:EnableMouse(true)
        if button.SetMouseClickEnabled then button:SetMouseClickEnabled(false) end
        if button.SetMouseMotionEnabled then button:SetMouseMotionEnabled(true) end
        button.icon = button:CreateTexture(nil, "ARTWORK")
        button.icon:SetPoint("TOPLEFT", 2, -2); button.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        button.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
        Timers:Create(button, 14)
        button.bindingLabel = Suite.MissingBuffs:BindingLabel(button)
        button:SetScript("OnEnter", function() self:Tooltip(button, true) end)
        button:SetScript("OnLeave", function() if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button) then GameTooltip:Hide() end end)
        button:SetScript("OnHide", button:GetScript("OnLeave"))
        self.combatButtons[index] = button
    end
    self:PlaceCombat(); frame:Hide()
end
function Extra:PlaceCombat()
    if Suite.CombatBuffs then
        if Suite.CombatBuffs.metadataDirty then Suite.CombatBuffs:Prepare()
        else Suite.CombatBuffs:Place() end
    end
    if not self.combatFrame or InCombatLockdown() then return end
    local width, height = Suite.MissingBuffs:BarLayout(self.combatSlots or 0)
    self.combatFrame:SetSize(width, height)
    Suite.MissingBuffs:Place(self.combatFrame)
end
function Extra:CombatAuras(family, unit)
    local getter = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
    if type(getter) ~= "function" then return end
    local secrets = C_Secrets or {}
    if Suite.CountActivity then Suite.CountActivity("buffCombatAuraScan") end
    local auras = { records = {} }
    for name in pairs(family.names) do
        local permitted
        if type(secrets.ShouldSpellAuraBeSecret) == "function" then permitted = Call(secrets.ShouldSpellAuraBeSecret, name) == false
        else permitted = Call(secrets.HasSecretRestrictions) == false end
        if not permitted then return end
        local ok, aura = pcall(getter, unit, name, "HELPFUL")
        if not ok or not Suite.IsReadable(aura) then return end
        if aura ~= nil then
            if not Read(aura, "table") or not Text(aura.name) or not ID(aura.spellId)
                or not (family.names[aura.name] or family.ids[aura.spellId]) then return end
            auras.records[#auras.records + 1] = self:AuraRecord(aura)
        end
    end
    return auras
end
function Extra:CombatUnits()
    local result, tokens = {}, { "player" }
    local raid = Call(IsInRaid)
    if not Read(raid, "boolean") then return result end
    local count = Call(raid and GetNumGroupMembers or GetNumSubgroupMembers)
    if not Number(count) or count % 1 ~= 0 or count > (raid and 40 or 4) then return result end
    for index = 1, count do tokens[#tokens + 1] = (raid and "raid" or "party") .. index end
    local seenPlayer = false
    for _, unit in ipairs(tokens) do
        local isPlayer = unit == "player" or Call(UnitIsUnit, unit, "player") == true
        if not (isPlayer and seenPlayer) and Call(UnitExists, unit) == true and Call(UnitIsConnected, unit) == true
            and Call(UnitIsVisible, unit) == true and Call(UnitIsDeadOrGhost, unit) == false then
            local name = Call(UnitName, unit)
            result[#result + 1] = { unit = unit, player = isPlayer, name = Text(name) and name or unit,
                party = isPlayer or Call(UnitInParty, unit) == true }
            if isPlayer then seenPlayer = true end
        end
    end
    return result
end
local function InRange(spell, unit)
    if Suite.CountActivity then Suite.CountActivity("buffRange") end
    return Call(C_Spell and C_Spell.IsSpellInRange, spell, unit) == true
end

function Extra:RefreshCombat(event)
    if Suite.CountActivity then Suite.CountActivity("buffCombat") end
    local buffs, native = Suite.MissingBuffs, Suite.CombatBuffs
    -- Range can change without aura events. Reuse the cancellable combat
    -- worker; never rebuild or inspect native aura widgets during combat.
    local group = false
    for _, key in ipairs(native and native.order or {}) do
        for _, member in ipairs(native.records[key].descriptor.members) do
            if member.unit ~= "player" then group = true end
        end
    end
    for _, family in ipairs(self.watches or {}) do
        if family.catalog.group and Suite.db.missingBuffOutgoing then group = true end
    end
    if group then self:ScheduleCombat(1) end
    if not self.combatFrame or not ActiveCombat() or Call(UnitIsDeadOrGhost, "player") ~= false then
        if self.combatFrame then self.combatFrame:Hide() end
        if native then native:SetLeadingRows(0); native:RefreshVisibility(event) end
        return
    end
    self.nextDue = nil
    local entries, units = {}, nil
    local fishing = Suite.MissingBuffs:FishingPoleEquipped()
    for _, family in ipairs(self.watches or {}) do
        if not (native and native.coverage[family.key]) then
            if Suite.CountActivity then Suite.CountActivity("buffFallbackFamily") end
            units = units or self:CombatUnits()
            local names, remaining = {}, nil
            for _, member in ipairs(units) do
                local catalog = family.catalog
                local selfFilter = (not catalog.group or catalog.upkeep) and Suite.db.missingBuffClass or catalog.group and Suite.db.missingBuffSelf
                if not (fishing and catalog.weapon)
                    and Suite.MissingBuffs:Relevant(catalog,ClassForBuffs(member.unit),family.spell.root or family.spell.id) and (member.player and selfFilter or not member.player and catalog.group and Suite.db.missingBuffOutgoing)
                    and (member.player or InRange(family.spell.id, member.unit))
                    and (not Suite.MissingBuffs:PartyOnly(catalog,family.spell.root or family.spell.id) or member.party) then
                    local auras = not catalog.weapon and self:CombatAuras(family, member.unit) or nil
                    local present, seconds
                    if catalog.weapon then
                        if self:HasCoating(16) then present = true
                        else
                            present = Suite.MissingBuffs:Weapon(16, Enum and Enum.WeaponSlot and Enum.WeaponSlot.MainHand, true)
                            if present == true then
                                local weapon = Call(GetInventoryItemID, "player", 16)
                                local needed, remaining = self:CoatingState({ slot = 16, weapon = weapon })
                                if needed == true and remaining then present, seconds = false, remaining end
                            end
                        end
                    elseif Suite.db.missingBuffExpiry then present, seconds = self:Presence(family, auras)
                    elseif auras then
                        present = #auras.records > 0
                    end
                    if present == false then names[#names + 1] = member.name; if seconds then remaining = math.max(remaining or 0, seconds) end end
                end
            end
            if #names > 0 then entries[#entries + 1] = { family = family, spell = family.spell, names = names, remaining = remaining } end
        end
    end
    if not fishing then
        self:AddCoatings(entries)
        self:AddCombatPoisons(entries)
    end
    local weapons
    entries, weapons = buffs:CombatRowOrder(entries)
    local count = math.min(#entries, self.combatSlots or 0, 8)
    weapons = math.min(weapons, count)
    local weaponRows = weapons > 0 and 1 or 0
    local _, size = buffs:DisplayOptions()
    for index, button in ipairs(self.combatButtons) do
        local entry = index <= count and entries[index] or nil; button.entry = entry
        Suite.MissingBuffs:UpdateButtonBinding(button)
        if entry then
            local x, y
            if index <= weapons then x, y = buffs:IconOffset(index, weapons, size, 0)
            else x, y = buffs:IconOffset(index - weapons, count - weapons, size, weaponRows) end
            button:SetSize(size,size)
            button:ClearAllPoints(); button:SetPoint("TOPLEFT", self.combatFrame, "TOP", x, y)
            button.icon:SetTexture(entry.spell.icon)
            Suite.Theme:HUDText(button.countdown, math.max(11, math.floor(size * 0.36)))
            self:Due(Timers:Expiry(button, entry.remaining), "CombatExpiry")
        end
        Suite.MissingBuffs:UpdateButtonCooldown(button)
        button:SetShown(entry ~= nil)
    end
    if native then
        native:SetLeadingRows(weaponRows + (count > weapons and 1 or 0))
        native:RefreshVisibility(event)
    end
    self.combatFrame:SetShown(count > 0); self:Schedule()
end
function Extra:ScheduleCombat(delay)
    if ActiveCombat() and not self.combatTimer and C_Timer and C_Timer.NewTimer then
        local timer
        if Suite.CountActivity then Suite.CountActivity("timerStartReminder") end
        timer = C_Timer.NewTimer(delay, function()
            if self.combatTimer ~= timer then return end
            self.combatTimer = nil; self:RefreshCombat()
        end)
        self.combatTimer = timer
    end
end
function Extra:IsCooldownEvent(event)
    return event == "SPELL_UPDATE_COOLDOWN" or event == "ACTIONBAR_UPDATE_COOLDOWN" or event == "BAG_UPDATE_COOLDOWN"
end

function Extra:UpdateCombatCooldowns(cooldownEvent, rebind, bagOnly, actionOnly, bagAndAction)
    if not ActiveCombat() then return end
    if Suite.CountActivity then Suite.CountActivity("cooldownPass") end
    local batch = self.freeBatch or {}
    self.freeBatch, batch.bagOnly, batch.actionOnly = nil, bagOnly, actionOnly
    batch.bagAndAction = bagAndAction
    if bagAndAction and Suite.CountActivity then Suite.CountActivity("cooldownBagActionPass") end
    if actionOnly and Suite.CountActivity then Suite.CountActivity("cooldownActionPass") end
    if Suite.CountActivity then Suite.CountActivity(bagOnly and "cooldownBagPass" or "cooldownFullPass") end
    for _, button in ipairs(self.combatButtons) do
        if button.entry then Suite.MissingBuffs:UpdateButtonCooldown(button, cooldownEvent, rebind, batch) end
    end
    if Suite.CombatBuffs and not bagOnly then Suite.CombatBuffs:UpdateCooldowns(cooldownEvent, rebind, batch)
    elseif bagOnly and Suite.CountActivity then Suite.CountActivity("cooldownNativeSkip") end
    for i = 1, batch.used or 0 do batch[i] = nil end
    batch.used, batch.bagOnly, batch.actionOnly, batch.bagAndAction = nil, nil, nil, nil
    self.freeBatch = batch
end

function Extra:OnEvent(event)
    if self:IsCooldownEvent(event) then
        if Suite.CountActivity then Suite.CountActivity("cooldown_" .. event) end
        if not ActiveCombat() then return end
        -- Keep isolated notifications immediate. Give adjacent action,
        -- bag and spell events a common trailing read within 50 ms.
        local now = not self.cooldownTimer and Call(GetTime)
        local bagOnly = event == "BAG_UPDATE_COOLDOWN"
        local actionOnly = event == "ACTIONBAR_UPDATE_COOLDOWN"
        if self.cooldownTimer then
            if Suite.CountActivity and ((self.cooldownBagOnly and not bagOnly) or (self.cooldownActionOnly and not actionOnly)) then
                Suite.CountActivity("cooldownMergedFull")
            end
            if not bagOnly and not actionOnly then self.cooldownSpell = true end
            self.cooldownBagOnly = self.cooldownBagOnly and bagOnly
            self.cooldownActionOnly = self.cooldownActionOnly and actionOnly
            if Suite.CountActivity then Suite.CountActivity("cooldownMerged") end
        elseif Number(now) and Number(self.lastCooldown) and now >= self.lastCooldown
            and now - self.lastCooldown < 0.075 and C_Timer and C_Timer.NewTimer then
            if Suite.CountActivity and now - self.lastCooldown >= 0.05 then Suite.CountActivity("cooldownAdjacentFold") end
            self.cooldownBagOnly, self.cooldownActionOnly = bagOnly, actionOnly
            self.cooldownSpell = not bagOnly and not actionOnly
            local timer
            if Suite.CountActivity then Suite.CountActivity("timerStartReminder") end
            timer = C_Timer.NewTimer(0.05, function()
                if self.cooldownTimer ~= timer then return end
                self.cooldownTimer, self.lastCooldown = nil, Call(GetTime)
                local itemsOnly = self.cooldownBagOnly
                local actionsOnly = self.cooldownActionOnly
                local mixed = not itemsOnly and not actionsOnly and not self.cooldownSpell
                self.cooldownBagOnly, self.cooldownActionOnly, self.cooldownSpell = nil, nil, nil
                if Suite.CountActivity then Suite.CountActivity("cooldownTrailingPass") end
                self:UpdateCombatCooldowns(true, false, itemsOnly, actionsOnly, mixed)
            end)
            self.cooldownTimer = timer
        else
            if Suite.CountActivity then Suite.CountActivity("cooldownImmediatePass") end
            self.lastCooldown = now
            self:UpdateCombatCooldowns(true, false, bagOnly, actionOnly)
        end
        return
    end
    if event == "PLAYER_REGEN_DISABLED" then
        self:Cancel(); self:RefreshCombat(event)
        return
    end
    -- Native aura widgets update themselves. Batch ordinary aura bursts
    -- through the existing combat worker, keeping identity events immediate.
    if event == "UNIT_AURA" and ActiveCombat() and C_Timer and C_Timer.NewTimer then
        self:ScheduleCombat(0.15)
        return
    end
    if Suite.CombatBuffs then
        if event == "PLAYER_REGEN_ENABLED" or InCombatLockdown() then Suite.CombatBuffs:RefreshVisibility(event)
        elseif Suite.CountActivity then Suite.CountActivity("buffPeaceVisibilitySkip") end
    end
    if not Enabled() then return end
    if event == "PLAYER_REGEN_ENABLED" then
        self:Cancel(); if self.combatFrame then self.combatFrame:Hide() end; return
    end
    self:ScheduleCombat(0.15)
end
function Extra:AddCustom(text, group)
    if InCombatLockdown() or not Read(text, "string") or #text > 20 then return false end
    local id = tonumber(text:match("^%s*(%d+)%s*$"))
    if not ID(id) then return false end
    local entries = Suite.db.missingBuffCustom
    local candidate=Suite.MissingBuffs:Spell(id)
    for _,entry in ipairs(entries) do
        if entry.id==id then return false end
        local existing=Suite.MissingBuffs:Spell(entry.id)
        if candidate and existing and candidate.name==existing.name then return false end
    end
    if #entries >= 8 then return false end
    entries[#entries + 1] = { id = id, group = group == true }
    Suite.MissingBuffs.bookDirty = true; Suite.MissingBuffs:Queue(); self:RefreshOptions(); return true
end
function Extra:RefreshOptions()
    if Suite.BuffSettings.mode then Suite.BuffSettings:Queue() end
end
function Extra:OpenOptions()
    Suite.BuffSettings:Open("spells")
end
function Extra:Apply()
    if self.combatFrame then self.combatFrame:Hide() end
    if not Enabled() then
        self:Cancel()
        self.watches, self.coatings, self.poisons = nil, nil, nil; Suite.pending.buffOptions = nil
        return
    end
    if not InCombatLockdown() then self:Prepare(); self:PlaceCombat(); self:Schedule()
    elseif Suite.db.missingBuffCombat then self:OnEvent("OPTIONS_CHANGED") end
end
