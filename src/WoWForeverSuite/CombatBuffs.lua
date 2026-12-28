local _, Suite = ...
local Timers = Suite.ReminderTimers
-- All combat aura decisions stay in Blizzard's native renderer. Inverse clips
-- reveal our art/text; Lua never reads the native frames, text or their bounds.
local Combat = { pool = {}, records = {}, coverage = {}, durations = {}, auraIDs = {}, auraDurations = {}, failed = {} }
Suite.CombatBuffs = Combat
table.insert(Suite.modules, Combat)
local TIP_PADDING, TIP_HEADING, TIP_LINE, TIP_GAP, TIP_MAX_WIDTH = 7, 21, 13, 10, 500
-- These bounds cover the icon, centered header and a full raid tooltip,
-- including reserve slots farther below the header.
local MASK_WIDTH, MASK_LEFT, MASK_TOP, MASK_DEPTH = 1024, -512, 2048, 1024
local WARNING_GLYPHS = string.rep("W", 128)
local CLIP = "DisableUntrustedLayoutScriptsTemplate"
local function Read(v, kind) return Suite.IsReadable(v) and type(v) == kind end
local function Number(v) return Read(v, "number") and v == v and v >= 0 and v < math.huge end
local function ID(v) return Number(v) and v > 0 and v % 1 == 0 end
local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, result = pcall(fn, ...)
    if ok and Suite.IsReadable(result) then return result end
end
local function Enabled()
    return Suite.db and Suite.db.missingBuffs == true and Suite.db.missingBuffCombat == true
end
local function Label(parent, text, size)
    local label = parent:CreateFontString(nil, "OVERLAY")
    Suite.Theme:HUDText(label, size or 10)
    label:SetTextColor(0.95, 0.95, 0.95, 1); label:SetText(text)
    return label
end
local function Clip(parent)
    local frame = CreateFrame("Frame", nil, parent, CLIP)
    frame:SetClipsChildren(true); frame:EnableMouse(false)
    return frame
end
local function TooltipFrame(cell)
    local tooltip = CreateFrame("Frame", nil, cell, "BackdropTemplate," .. CLIP)
    tooltip:SetPoint("TOP", cell, "BOTTOM", 0, -4)
    tooltip:SetFrameStrata("TOOLTIP"); tooltip:EnableMouse(false)
    tooltip:SetClampedToScreen(true)
    tooltip:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    tooltip:SetBackdropColor(0.035, 0.05, 0.065, 0.94)
    Suite.Theme:Backdrop(tooltip, 0.45)
    tooltip:Hide()
    return tooltip
end
local function SameIDs(ids, previous)
    if not previous then return false end
    for id in pairs(ids) do if not previous[id] then return false end end
    for id in pairs(previous) do if not ids[id] then return false end end
    return true
end

function Combat:IDs(family)
    local ids = {}
    local buffs = Suite.MissingBuffs
    for id in pairs(family.ids) do ids[id] = true end
    for _, spell in ipairs(family.choices) do buffs:AddRankIDs(ids, spell.id) end
    -- Learned outside-combat identity metadata, never cached presence or expiry.
    for name in pairs(family.names) do
        for id in pairs(self.auraIDs[name] or {}) do ids[id] = true end
    end
    return ids
end

function Combat:Observe(unit, aura)
    if not Enabled() or InCombatLockdown() or not Read(unit, "string") or not Read(aura, "table")
        or not Read(aura.name, "string") or not ID(aura.spellId) then return end
    -- Unrelated temporary effects cannot affect any prepared filter. Keep
    -- observing all ranks of a watched name, including newly learned ranks.
    if self.watchedNames and not self.watchedNames[aura.name] then
        if Suite.CountActivity then Suite.CountActivity("buffUnrelatedAura") end
        return
    end
    local ids = self.auraIDs[aura.name] or {}; self.auraIDs[aura.name] = ids
    if not ids[aura.spellId] then ids[aura.spellId] = true; self.metadataDirty = true end
    if Number(aura.duration) and aura.duration > 0 then
        local durations = self.auraDurations[unit] or {}; self.auraDurations[unit] = durations
        if durations[aura.name] ~= aura.duration then durations[aura.name] = aura.duration; self.metadataDirty = true end
    end
end

-- Roster rows are fresh public snapshots. Compare after the event burst,
-- outside lockdown, before reusing any prepared recipients.
function Combat:SameRecipients(context)
    local old = self.preparedRoster
    if not old or not old[1] then return false end
    local current = Suite.MissingBuffs:Roster(true, context)
    if #current ~= #old then return false end
    for index, member in ipairs(current) do
        local prior = old[index]
        if member.unit ~= prior.unit or member.guid ~= prior.guid or member.name ~= prior.name
            or member.level ~= prior.level or member.class ~= prior.class or member.party ~= prior.party
            or member.visible ~= prior.visible then return false end
    end
    return true
end

function Combat:Descriptors(context, watched)
    local buffs, descriptors = Suite.MissingBuffs, {}
    local roster = buffs:Roster(true, context)
    self.preparedRoster = roster
    local player = roster[1]
    if not player then return descriptors end
    if buffs.bookDirty then buffs.learned, buffs.learnedComplete = buffs:Learned(); buffs.bookDirty = false end
    for _, family in ipairs(buffs:Families(player.class, buffs.learned or {}, context)) do
        if family.spell and not family.catalog.weapon and not family.catalog.outOfCombatOnly then
            if Suite.CountActivity then Suite.CountActivity("buffDescriptorBuild") end
            local descriptor = { key = family.key, family = family, spell = family.spell, members = {} }
            for _, member in ipairs(roster) do
                local personal = not family.catalog.group or family.catalog.upkeep
                local allowed = member.unit == "player" and (personal and Suite.db.missingBuffClass or not personal and Suite.db.missingBuffSelf)
                    or member.unit ~= "player" and family.catalog.group and Suite.db.missingBuffOutgoing
                local recipient = buffs:Recipient(family, member.class)
                local spell = recipient.spell
                -- Prepare every eligible member, including distant members who
                -- may approach during combat. Public range gates filter display.
                if allowed and spell and (not buffs:PartyOnly(family.catalog, spell.root or spell.id) or member.party) then
                    local seconds
                    for name in pairs(recipient.names) do
                        if watched then watched[name] = true end
                        local duration = (self.auraDurations[member.unit] or {})[name]
                        if Number(duration) and duration > 0 then seconds = duration end
                    end
                    local durationKey = family.key .. ":" .. spell.id
                    if seconds then self.durations[durationKey] = seconds end
                    local warning = Suite.db.missingBuffExpiry and not family.catalog.toggle
                        and Suite.BuffReminders:Warning(self.durations[durationKey]) or 0
                    descriptor.members[#descriptor.members + 1] = {
                        unit = member.unit, guid = member.guid, name = member.name, spellID = spell.id,
                        ids = self:IDs(recipient), warning = warning,
                    }
                end
            end
            if #descriptor.members > 0 then descriptors[#descriptors + 1] = descriptor end
        end
    end
    return descriptors
end

local function Signature(descriptor)
    local parts = { descriptor.key, descriptor.spell.id, descriptor.spell.icon or "", descriptor.spell.name }
    for _, member in ipairs(descriptor.members) do
        parts[#parts + 1] = member.unit; parts[#parts + 1] = member.guid
        parts[#parts + 1] = member.name; parts[#parts + 1] = member.warning
        parts[#parts + 1] = member.spellID or descriptor.spell.id
        local ids = {}; for id in pairs(member.ids) do ids[#ids + 1] = id end; table.sort(ids)
        for _, id in ipairs(ids) do parts[#parts + 1] = id end
    end
    return table.concat(parts, ":")
end

function Combat:Chip(parent, record, anchor)
    local size = record.size
    local chip = CreateFrame("Frame", nil, parent, CLIP)
    chip:SetSize(size, size); chip:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, 0)
    local plate = CreateFrame("Frame", nil, chip, "BackdropTemplate")
    plate:SetSize(size, size); plate:SetPoint("TOPLEFT", chip, "TOPLEFT", 0, 0)
    plate:EnableMouse(false)
    plate:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    plate:SetBackdropColor(0.035, 0.05, 0.065, 0.94); Suite.Theme:BuffIconBorder(plate, 0.8)
    local icon = plate:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size - 4, size - 4); icon:SetPoint("TOPLEFT", plate, "TOPLEFT", 2, -2)
    icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    icon:SetTexture(record.descriptor.spell.icon)
    icon:SetVertexColor(1, 1, 1, 1)
    -- A family can contain both missing and expiring members. Do not invent a
    -- Lua-derived summary/severity for their native-composited union.
    chip:EnableMouse(false)
    if chip.SetMouseClickEnabled and chip.SetMouseMotionEnabled then
        chip:SetMouseClickEnabled(false); chip:SetMouseMotionEnabled(true)
    end
    chip:SetScript("OnEnter", function() record.tooltip:Show() end)
    chip:SetScript("OnLeave", function() record.tooltip:Hide() end)
    -- Expiry chips inherit secret Shown from native aura buttons. OnHide and
    -- OnShow are forbidden there; public cell context owns visibility cleanup.
    return chip, plate, icon
end

function Combat:SetPreview(show)
    if not show then
        local active = self.previewActive
        self.previewActive = nil
        if self.previewRoot then self.previewRoot:Hide() end
        if active then
            Suite.MissingBuffs:Queue()
            Suite.GUI:EndWorldPreview(true, self)
        end
        return
    end
    if InCombatLockdown() or not Suite.MissingBuffs.settingsVisible then return end
    Suite.MissingBuffs:SetPreview(false)
    self.previewActive = true
    self:UpdatePreview()
    if Suite.MissingBuffs.bar then Suite.MissingBuffs.bar:Hide() end
    return true
end

function Combat:UpdatePreview()
    if not self.previewActive or InCombatLockdown() then return end
    if not self.previewRoot then
        self.previewRoot = CreateFrame("Frame", nil, UIParent, CLIP)
        self.previewRoot:SetFrameStrata("DIALOG"); self.previewRoot:EnableMouse(false)
        local title = Label(self.previewRoot, "Missing Buffs", 10)
        title:SetTextColor(0.88, 0.91, 0.93); title:SetPoint("TOP", self.previewRoot, "TOP", 0, -6)
        self.previewSamples = {}
    end
    local entries = Suite.MissingBuffs:PreviewEntries()
    local width, height, size, stride = Suite.MissingBuffs:BarLayout(#entries)
    self.previewRoot:SetSize(width, height)
    for index, entry in ipairs(entries) do
        local sample = self.previewSamples[index]
        if not sample then
            sample = { descriptor = { spell = entry.spell }, size = size }
            sample.cell = CreateFrame("Frame", nil, self.previewRoot, CLIP)
            sample.tooltip = TooltipFrame(sample.cell)
            sample.tooltip:SetSize(100, 24)
            local text = Label(sample.tooltip, "Preview only", 10); text:SetPoint("CENTER", sample.tooltip, "CENTER", 0, 0)
            sample.cell:SetScript("OnHide", function() sample.tooltip:Hide() end)
            sample.chip, sample.plate, sample.icon = self:Chip(sample.cell, sample, sample.cell)
            self.previewSamples[index] = sample
        end
        sample.size = size
        sample.cell:SetSize(size, size); sample.cell:ClearAllPoints()
        sample.cell:SetPoint("TOPLEFT", self.previewRoot, "TOPLEFT", (width - (#entries * stride - 9)) / 2 + (index - 1) * stride, -25)
        sample.chip:SetSize(size, size); sample.plate:SetSize(size, size)
        sample.icon:SetSize(size - 4, size - 4); sample.icon:SetTexture(entry.spell.icon)
        sample.cell:Show()
    end
    for index = #entries + 1, #self.previewSamples do self.previewSamples[index].cell:Hide() end
    Suite.MissingBuffs:Place(self.previewRoot); self.previewRoot:Show()
end

-- The native group's width is zero or MASK_WIDTH. These clips let the
-- renderer compose the icon, title and tooltip without reading aura state.
local function MissingClip(parent, container, cell)
    local clip = Clip(parent)
    clip:SetPoint("TOPLEFT", container, "TOPRIGHT", 0, 0)
    clip:SetPoint("BOTTOMRIGHT", cell, "TOPLEFT", MASK_LEFT + MASK_WIDTH, -MASK_DEPTH)
    return clip
end

local function PresentClip(parent, container)
    local clip = Clip(parent)
    clip:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
    clip:SetPoint("BOTTOMRIGHT", container, "TOPRIGHT", 0, -MASK_DEPTH - MASK_TOP)
    return clip
end

local function WarningClip(parent, gate)
    local clip = Clip(parent)
    clip:SetPoint("TOPLEFT", gate, "TOPLEFT", 0, 0)
    clip:SetPoint("BOTTOMRIGHT", gate, "TOPRIGHT", 0, -MASK_DEPTH - MASK_TOP)
    return clip
end

local function Filters(member, expiry)
    return { includeSpellIDs = member.ids, maxDuration = expiry and 864000 or nil }
end

function Combat:Visuals(record, display, tooltip)
    local chip, plate, icon = self:Chip(display, record, record.cell)
    local title = Label(display, "Missing Buffs", 10)
    title:SetTextColor(0.88, 0.91, 0.93)
    title:SetPoint("CENTER", self.origin, "TOP", 0, -11.5)
    return { display = display, tooltip = tooltip, chip = chip, plate = plate, icon = icon, name = Label(tooltip, "") }
end

local function MakeContainer(parent, cell)
    local container = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
    container:SetEnabled(false)
    container:SetEditModePreviewEnabled(false)
    container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
    container:SetPoint("TOPLEFT", cell, "TOPLEFT", MASK_LEFT, MASK_TOP)
    return container
end

local function AddGroup(container, filters)
    container:AddAuraGroup("Buff", "HELPFUL", {
        maxFrameCount = 1, candidateFilters = filters,
        layout = { elementWidth = MASK_WIDTH, elementHeight = 1 },
        sortMethod = AuraContainerSortMethod.ExpirationOnly, sortDirection = AuraContainerSortDirection.Reverse,
        initializeFrame = function(button) button:EnableMouse(false); button:SetSize(MASK_WIDTH, 1) end,
    })
end

function Combat:PreparePresence(record, row, member)
    local cell = record.cell
    if not row.presence then
        local container = MakeContainer(row.display, cell)
        row.presence = container
        local art = self:Visuals(record, MissingClip(row.display, container, cell), MissingClip(row.tooltip, container, cell))
        row.missingArt = art
        -- Only the missing-aura display accepts live text and swipe changes.
        local plate = art.plate
        plate.icon = art.icon
        Timers:Create(plate)
        plate.bindingLabel = Suite.MissingBuffs:BindingLabel(plate)
        row.cooldownPlate = plate
    end
    local container = row.presence
    if row.unit ~= member.unit then container:SetUnit(member.unit) end
    if not row.presenceReady then
        AddGroup(container, Filters(member))
        row.presenceReady = true
    elseif not SameIDs(member.ids, row.ids) then
        container:SetAuraGroupCandidateFilters("Buff", Filters(member))
    end
    container:SetEnabled(true)
end

function Combat:PrepareExpiry(record, row, member)
    local cell = record.cell
    if not row.expiry then
        local container = MakeContainer(row.display, cell)
        row.expiry = container
        row.clock = CreateFrame("Frame", nil, row.display, CLIP)
        row.clock:SetPoint("TOPLEFT", cell, "TOPLEFT", 2, -2)
        row.formatter = C_StringUtil.CreateNumericRuleFormatter()
    end
    local container = row.expiry
    if row.expiryUnit ~= member.unit then container:SetUnit(member.unit) end
    if row.warning ~= member.warning then
        row.formatter:SetBreakpoints({ { threshold = 0, format = WARNING_GLYPHS },
            { threshold = member.warning + 0.001, format = "" } })
    end
    local filters = Filters(member, true)
    if not row.expiryReady then
        -- A single slot owns the duration text for this lane. Its sibling group
        -- collapses when no finite aura matches, covering any retired glyphs.
        AddGroup(container, filters)
        container:AddAuraSlot("Warning", "HELPFUL", {
            candidateFilters = filters,
            sortMethod = AuraContainerSortMethod.ExpirationOnly, sortDirection = AuraContainerSortDirection.Reverse,
            initializeFrame = function(button)
                button:EnableMouse(false)
                local gate = Label(button, "", 20)
                gate:SetPoint("TOPLEFT", cell, "TOPLEFT", MASK_LEFT, MASK_TOP)
                gate:SetWordWrap(false)
                gate:SetAlpha(0)
                button:SetDurationText(gate, { textFormatter = row.formatter })
                -- Anchor to the native gate in the initializer. The engine
                -- owns the countdown after the aura provider restricts access.
                row.expiryArt = self:Visuals(record, WarningClip(PresentClip(row.display, container), gate),
                    WarningClip(PresentClip(row.tooltip, container), gate))
                -- Keep a public parent above the two native clips. A changed
                -- action page can hide a stale key without touching gated text.
                local host = CreateFrame("Frame", nil, row.display, CLIP)
                host:SetAllPoints(cell)
                host:EnableMouse(false)
                host:Hide()
                local warning = WarningClip(PresentClip(host, container), gate)
                row.expiryKeyLabel = Suite.MissingBuffs:BindingLabel(warning, cell)
                row.expiryKeyHost = host
                if type(button.SetDurationCooldown) == "function" then
                    local clip = Clip(WarningClip(button, gate))
                    clip:SetAllPoints(row.clock)
                    local cooldown = CreateFrame("Cooldown", nil, clip, "CooldownFrameTemplate")
                    cooldown:SetAllPoints(row.clock)
                    cooldown:EnableMouse(false)
                    cooldown:SetDrawSwipe(false)
                    cooldown:SetDrawEdge(false)
                    cooldown:SetDrawBling(false)
                    cooldown:SetHideCountdownNumbers(false)
                    if cooldown.SetMinimumCountdownDuration then cooldown:SetMinimumCountdownDuration(0) end
                    if cooldown.SetCountdownMillisecondsThreshold then cooldown:SetCountdownMillisecondsThreshold(0) end
                    cooldown:Show()
                    if not pcall(button.SetDurationCooldown, button, cooldown) then cooldown:Hide() end
                end
            end,
        })
        row.expiryReady = true
    elseif not SameIDs(member.ids, row.expiryIDs) then
        container:SetAuraGroupCandidateFilters("Buff", filters)
        container:SetAuraSlotCandidateFilters("Warning", filters)
    end
    row.expiryUnit, row.expiryIDs, row.warning = member.unit, member.ids, member.warning
    container:SetEnabled(true)
end

local function UpdateShortcuts(row, id)
    local key = Suite.MissingBuffs:ActionBinding(id)
    row.cooldownPlate.bindingLabel:SetText(key or "")
    if not row.expiryKeyHost then return end
    -- The native duration anchor restricts writes during combat. Prepare
    -- text at peace and let the renderer reveal it alongside the countdown.
    if not InCombatLockdown() and row.preparedKey ~= key then
        row.expiryKeyLabel:SetText(key or "")
        row.preparedKey = key
    end
    row.expiryKeyHost:SetShown(row.expiryEnabled and key ~= nil and row.preparedKey == key)
end

local function HideRow(row)
    row.rangeVisible = nil
    row.display:Hide()
    row.tooltip:Hide()
    if row.presence then row.presence:SetEnabled(false) end
    if row.expiry then row.expiry:SetEnabled(false) end
end

local function PlaceArt(art, member, record, row)
    art.chip:SetSize(record.size, record.size)
    art.plate:SetSize(record.size, record.size)
    art.icon:SetSize(record.size - 4, record.size - 4)
    art.icon:SetTexture(record.descriptor.spell.icon)
    local column = (row - 1) % record.tipColumns
    local line = math.floor((row - 1) / record.tipColumns)
    art.name:SetWordWrap(false)
    art.name:SetJustifyH("LEFT")
    art.name:SetText(member.name)
    art.name:SetSize(record.tipColumnWidth, 15)
    art.name:ClearAllPoints()
    art.name:SetPoint("TOPLEFT", record.tooltip, "TOPLEFT", TIP_PADDING + column * (record.tipColumnWidth + TIP_GAP),
        -TIP_HEADING - line * TIP_LINE)
end

function Combat:Build(descriptor, size, index, signature)
    -- Pool by concurrent display slot and recipient count, independent of
    -- character names, aura filters, warning time and icon size.
    local record = self.pool[index]
    if Suite.CountActivity then Suite.CountActivity(record and "buffWidgetReuse" or "buffWidgetCreate") end
    if record and record.signature == signature and record.size == size then
        if Suite.CountActivity then Suite.CountActivity("buffSignatureReuse") end
        return record
    end
    if not record then
        record = { rangeGates = {} }
        self.pool[index] = record
        local cell = CreateFrame("Frame", nil, self.frame, CLIP)
        record.cell = cell
        cell:Hide()
        local tooltip = TooltipFrame(cell)
        record.tooltip = tooltip
        cell:SetScript("OnHide", function() tooltip:Hide() end)
        tooltip:SetClipsChildren(true)
        record.title = Label(tooltip, "", 11)
        record.title:SetPoint("TOPLEFT", tooltip, "TOPLEFT", TIP_PADDING, -5)
        record.title:SetTextColor(0.41, 0.84, 0.75)
        record.title:SetJustifyH("LEFT"); record.title:SetWordWrap(false)
        record.measure = Label(tooltip, "", 10)
        record.measure:SetAlpha(0)
        tooltip:SetScript("OnShow", function() tooltip:SetSize(record.tipWidth, record.tipHeight) end)
        tooltip:SetScript("OnHide", function() tooltip:SetSize(0, 0) end)
        tooltip:SetSize(0, 0)
    end

    record.descriptor, record.size, record.signature = descriptor, size, nil
    record.cell:SetSize(size, size)
    record.title:SetText(descriptor.spell.name)
    local titleWidth = Call(record.title.GetUnboundedStringWidth, record.title) or 120
    local nameWidth = 48
    for _, member in ipairs(descriptor.members) do
        record.measure:SetText(member.name)
        local width = Call(record.measure.GetUnboundedStringWidth, record.measure)
        if Number(width) then nameWidth = math.max(nameWidth, width) end
    end
    -- Fixed slots preserve recipient names through the native combat masks.
    local columns = math.min(4, math.ceil(#descriptor.members / 3))
    local inset = 2 * TIP_PADDING + (columns - 1) * TIP_GAP
    local columnWidth = math.min(math.ceil(nameWidth), math.floor((TIP_MAX_WIDTH - inset) / columns))
    record.tipColumns, record.tipColumnWidth = columns, columnWidth
    record.tipWidth = math.min(TIP_MAX_WIDTH, math.max(76, inset + columns * columnWidth,
        2 * TIP_PADDING + (Number(titleWidth) and math.ceil(titleWidth) or 120)))
    record.tipHeight = TIP_HEADING + math.ceil(#descriptor.members / columns) * TIP_LINE + 4
    record.title:SetSize(record.tipWidth - 2 * TIP_PADDING, 16)

    local ok, failure = pcall(function()
        for index, member in ipairs(descriptor.members) do
            local row = record.rangeGates[index]
            if not row then
                local display = CreateFrame("Frame", nil, record.cell, CLIP)
                local tipGate = CreateFrame("Frame", nil, record.tooltip, CLIP)
                display:EnableMouse(false)
                tipGate:EnableMouse(false)
                row = { display = display, tooltip = tipGate }
                record.rangeGates[index] = row
            end
            self:PreparePresence(record, row, member)
            PlaceArt(row.missingArt, member, record, index)
            row.unit, row.ids = member.unit, member.ids
            local expiry = false
            if member.warning > 0 and not self.soonUnavailable then
                local ready, reason = pcall(self.PrepareExpiry, self, record, row, member)
                if ready then
                    expiry = true
                    PlaceArt(row.expiryArt, member, record, index)
                    local clockSize = (member.unit == "player" or #descriptor.members == 1) and size - 4 or 0
                    row.clock:SetSize(clockSize, clockSize)
                else
                    self.soonUnavailable = true
                    self.expiryFailure = Read(reason, "string") and reason:sub(1, 240) or "Native expiry binding unavailable"
                end
            end
            row.expiryEnabled = expiry
            UpdateShortcuts(row, member.spellID or descriptor.spell.id)
            if row.expiryArt then
                row.expiryArt.display:SetShown(expiry)
                row.expiryArt.tooltip:SetShown(expiry)
            end
            if row.expiry and not expiry then row.expiry:SetEnabled(false) end
        end
    end)
    if not ok then
        for _, row in ipairs(record.rangeGates) do HideRow(row) end
        record.cell:Hide()
        self.failure = Read(failure, "string") and failure:sub(1, 240) or "Native aura setup unavailable"
        return
    end
    for index = #descriptor.members + 1, #record.rangeGates do HideRow(record.rangeGates[index]) end
    record.signature = signature
    record.cell:Show()
    return record
end

function Combat:LayoutOrder(visible)
    local current, reserve, groupReserve = {}, {}, {}
    for _, key in ipairs(self.order or {}) do
        local family = self.records[key].descriptor.family
        local order = reserve
        if visible[key] then
            order = current
        elseif family and family.catalog.group and not family.catalog.upkeep then
            order = groupReserve
        end
        order[#order + 1] = key
    end
    for _, key in ipairs(groupReserve) do reserve[#reserve + 1] = key end
    return current, reserve, #reserve > #groupReserve
end

function Combat:Place()
    if not self.frame or InCombatLockdown() then return end
    local buffs = Suite.MissingBuffs
    -- Center the reminders from the ordinary precombat scan. Other auras can
    -- still reveal their prepared slots when they expire during combat.
    local visible = {}
    for _, entry in ipairs(buffs.entries or {}) do
        if entry.kind ~= "incoming" and entry.family then visible[entry.family.key] = true end
    end
    local current, reserve, hasPersonal = self:LayoutOrder(visible)
    local width, height, size, stride, rowStride = buffs:BarLayout(#current + #reserve)
    local first = current[1] or reserve[1]
    if first and self.records[first].size ~= size then self:Prepare(); return end
    self.rowStride = rowStride
    local scale = buffs:DisplayOptions()
    self.frame:SetScale(scale)
    local function Position(key, index, count, leading, shift)
        local cell = self.records[key].cell
        local x, y = buffs:IconOffset(index, count, size, leading)
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", self.frame, "TOP", x + (shift or 0), y)
    end
    for index, key in ipairs(current) do Position(key, index, #current, 0) end
    -- Keep the last visible row fixed. With no visible spells, give the
    -- first personal reminder (e.g. Inner Fire) the center instead.
    local leading, occupied = math.floor(#current / 8), #current % 8
    local used = 0
    if #current == 0 and hasPersonal then
        Position(reserve[1], 1, 1, 0)
        occupied, used = 1, 1
    end
    if occupied > 0 then
        local extra = math.min(8 - occupied, #reserve - used)
        for i = 1, extra do
            local right = i % 2 == 1
            local distance = math.ceil(i / 2) * stride
            Position(reserve[used + i], right and occupied or 1, occupied, leading, right and distance or -distance)
        end
        -- An unpaired slot extends half a stride beyond a centered row.
        if extra % 2 == 1 then width = math.max(width, (occupied + extra + 1) * stride + 5) end
        used, leading = used + extra, leading + 1
    end
    for i = used + 1, #reserve do
        Position(reserve[i], i - used, #reserve - used, leading)
    end
    self.frame:SetSize(width, height)
    buffs:Place(self.origin)
    self.origin:SetHeight(1 + (self.leadingRows or 0) * rowStride)
end

function Combat:SetLeadingRows(rows)
    if not self.origin or not self.rowStride or (self.leadingRows or 0) == rows then return end
    -- Only the ordinary spacer changes size in combat. Native aura anchors
    -- stay fixed, and the offset depends solely on Suite's ordinary icons.
    self.origin:SetHeight(1 + rows * self.rowStride)
    self.leadingRows = rows
end

function Combat:Prepare(context)
    if InCombatLockdown() then return end
    if Suite.BuffSettings and Suite.BuffSettings.sliding then self.layoutPending = true; return end
    if Suite.CountActivity then Suite.CountActivity("buffPrepare") end
    self.layoutPending, self.metadataDirty, self.suspended, self.leadingRows = nil, nil, nil, nil
    self.watchedNames, self.preparedRoster = nil, nil
    local previousFailures = self.failed
    self.failed, self.records, self.coverage, self.order, self.count = {}, {}, {}, {}, 0
    if self.frame then self.frame:Hide() end
    if Enabled() then
        if C_AddOns and type(C_AddOns.LoadAddOn) == "function" then pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer") end
        if Read(CustomAuraContainerAuraProcessingPolicy, "table") and Read(AuraContainerSortMethod, "table")
            and Read(AuraContainerSortDirection, "table") then
            local watched = {}
            local descriptors = self:Descriptors(context, watched)
            self.watchedNames = watched
            if not self.frame then
                self.origin = CreateFrame("Frame", nil, UIParent)
                self.origin:SetSize(1, 1); self.origin:EnableMouse(false)
                self.frame = CreateFrame("Frame", nil, UIParent, CLIP)
                self.frame:SetFrameStrata("MEDIUM"); self.frame:Hide(); self.frame:EnableMouse(false)
                self.frame:SetPoint("TOP", self.origin, "BOTTOM", 0, 1)
            end
            local _, size = Suite.MissingBuffs:DisplayOptions()
            for _, descriptor in ipairs(descriptors) do
                local signature = Signature(descriptor)
                local record
                if not previousFailures[signature] then record = self:Build(descriptor, size, self.count + 1, signature) end
                if record then
                    self.count = self.count + 1
                    self.records[descriptor.key], self.coverage[descriptor.key], self.order[self.count] = record, true, descriptor.key
                else
                    self.failed[signature] = true
                end
            end
        end
    end
    for index = self.count + 1, #self.pool do
        local record = self.pool[index]
        record.signature = nil
        record.cell:Hide()
        for _, row in ipairs(record.rangeGates) do HideRow(row) end
    end
    self:Place()
end

function Combat:UpdateBindingLabels()
    for _, key in ipairs(self.order or {}) do
        local record=self.records[key]
        for index, member in ipairs(record.descriptor.members) do
            local row = record.rangeGates[index]
            local id = member.spellID or record.descriptor.spell.id
            UpdateShortcuts(row, id)
        end
    end
end

function Combat:UpdateCooldowns(cooldownEvent, rebind, batch)
    batch = batch or {}
    local lastID, lastSlot
    for _, key in ipairs(self.order or {}) do
        local record = self.records[key]
        for index, member in ipairs(record.descriptor.members) do
            local row = record.rangeGates[index]
            local id = member.spellID or record.descriptor.spell.id
            -- A group can have many recipients for the same spell. Reuse
            -- the binding only within this dispatch, never a duration value.
            local slot = lastSlot
            if not id or id ~= lastID then
                local _, current = Suite.MissingBuffs:ActionBinding(id)
                slot, lastID, lastSlot = current, id, current
            elseif Suite.CountActivity then Suite.CountActivity("cooldownBindingReuse") end
            if Suite.CountActivity then Suite.CountActivity("cooldownNativeTarget") end
            Timers:UpdateCooldown(row.cooldownPlate, id, nil, cooldownEvent, rebind, slot, true, nil, batch)
        end
    end
end

function Combat:RefreshVisibility(event)
    if Suite.CountActivity then Suite.CountActivity("buffVisibility") end
    local inCombat = InCombatLockdown()
    if inCombat then self:SetPreview(false) end
    if not self.frame then return end
    -- The host hides every row together. Re-evaluate range on combat
    -- entry instead of querying the entire roster while at peace.
    if not inCombat then self.frame:Hide(); return end
    if event == "PLAYER_ENTERING_WORLD" then
        self.suspended = true
    elseif event == "GROUP_ROSTER_UPDATE" or event == "UNIT_CONNECTION" then
        -- Notifications do not imply that a prepared unit token changed.
        -- Only public identity is checked here, never aura/display state.
        for _, key in ipairs(self.order or {}) do
            for _, member in ipairs(self.records[key].descriptor.members) do
                local guid = Call(UnitGUID, member.unit)
                if not Read(guid, "string") or guid ~= member.guid then self.suspended = true end
            end
        end
    end
    local allowed = Enabled() and not self.suspended and (self.count or 0) > 0
        and Call(UnitIsDeadOrGhost, "player") == false
    if not allowed then self.frame:Hide(); return end
    local availability
    for _, key in ipairs(self.order or {}) do
        local record = self.records[key]
        for row, member in ipairs(record.descriptor.members) do
            local unit = member.unit
            local visible = unit == "player"
            if not visible then
                availability = availability or {}
                if availability[unit] == nil then
                    availability[unit] = Call(UnitExists, unit) == true and Call(UnitIsConnected, unit) == true
                        and Call(UnitIsVisible, unit) == true and Call(UnitIsDeadOrGhost, unit) == false
                        and Call(UnitCanAssist, "player", unit) == true
                end
                if availability[unit] then
                    if Suite.CountActivity then Suite.CountActivity("buffRange") end
                    visible = Call(C_Spell and C_Spell.IsSpellInRange, member.spellID or record.descriptor.spell.id, unit) == true
                end
            end
            local gates = record.rangeGates[row]
            if gates.rangeVisible ~= visible then
                gates.rangeVisible = visible
                gates.display:SetShown(visible)
                gates.tooltip:SetShown(visible)
            end
        end
    end
    -- The host is transparent, contains no protected widgets and has no input.
    -- Its visibility is driven by public context only, never aura display state.
    self.frame:SetShown(allowed == true)
    if allowed and event == "PLAYER_REGEN_DISABLED" then self:UpdateCooldowns(false, true) end
end

function Combat:Apply()
    if InCombatLockdown() then self.suspended = true end
    self:RefreshVisibility()
    Suite.AfterCombat("combatBuffs", function() self:Prepare() end)
end

function Combat:Status()
    Suite.Print("Combat buff families prepared: " .. tostring(self.count or 0) .. ".")
    local names = {}
    for _, key in ipairs(self.order or {}) do
        local record = self.records[key]
        if record then names[#names + 1] = record.descriptor.spell.name end
    end
    Suite.Print("Aura slots: " .. (#names > 0 and table.concat(names, ", ") or "none") .. ".")
    local extra = Suite.BuffReminders
    local labels = extra.combatSlotLabels or {}
    Suite.Print("Additional slots reserved: " .. tostring(extra.combatSlots or 0) .. "; "
        .. (#labels > 0 and table.concat(labels, ", ") or "none") .. ".")
    Suite.Print("Layout: visible weapon and fallback reminders first. Native aura slots have fixed positions.")
    if self.failure then Suite.Print("Native setup: " .. self.failure) end
    if self.expiryFailure then Suite.Print("Expiry display: " .. self.expiryFailure) end
end
