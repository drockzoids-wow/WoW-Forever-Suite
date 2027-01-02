local Suite, equal, Frame, SetCombat = ...
local combat = Suite.CombatBuffs
combat.pool = {}
local globals = { "CreateFrame", "C_AddOns", "CustomAuraContainerAuraProcessingPolicy", "AuraContainerSortMethod",
    "AuraContainerSortDirection", "C_StringUtil", "C_Timer", "C_Spell", "C_UnitAuras", "UnitIsDeadOrGhost", "IsResting", "UnitGUID",
    "UnitExists", "UnitIsConnected", "UnitIsVisible", "UnitCanAssist" }
local old = {}; for _, name in ipairs(globals) do old[name] = _G[name] end
local oldDB, oldPending = Suite.db, Suite.pending
local buffs = Suite.MissingBuffs
local oldCombatSlots = Suite.BuffReminders.combatSlots
Suite.BuffReminders.combatSlots = 0
local saved = { roster = buffs.Roster, auras = buffs.Auras, spell = buffs.Spell, learned = buffs.Learned,
    bookDirty = buffs.bookDirty, book = buffs.learned, complete = buffs.learnedComplete }
Suite.db, Suite.pending = Suite.InitializeDB(nil), {}
Suite.db.missingBuffs, Suite.db.missingBuffCombat, Suite.db.missingBuffExpiry = true, true, true
local roster = { { unit = "player", guid = "one", name = "Caster", class = "MAGE", level = 60, party = true },
    { unit = "party1", guid = "two", name = "Friend", class = "PRIEST", level = 60, party = true } }
UnitGUID = function(unit)
    for _, member in ipairs(roster) do if member.unit == unit then return member.guid end end
end
local widgets, containers, snapshots, made = {}, {}, {}, 0
local reject, rejectUnit, dead, resting = false, nil, false, false
local blockedHandlers = 0
local selectedSpell, selectedName, known = 1461, "Intellect", true
local spellRange = false
local memberState = { exists = true, connected = true, visible = true, dead = false, assist = true }
UnitExists = function() return memberState.exists end
UnitIsConnected = function() return memberState.connected end
UnitIsVisible = function() return memberState.visible end
UnitCanAssist = function() return memberState.assist end
C_Spell = { IsSpellInRange = function(id, unit)
    equal(id, selectedSpell, "combat range uses the recipient's learned spell")
    equal(unit, "party1", "self combat reminders need no range query")
    return spellRange
end }
local function NoRead() error("Lua must never inspect native aura display state") end
local function Outside() assert(not InCombatLockdown(), "native discovery/setup must wait for combat") end
local function CheckActionDecoration(frame)
    while frame do
        local anchor = frame.points and frame.points.TOPLEFT
        if anchor and anchor[1] and anchor[1].nativeDurationText then
            error("Attempt to access forbidden object from code tainted by an AddOn")
        end
        frame = frame.parent
    end
end
C_Timer = setmetatable({}, { __index = function() error("native combat buffs must not poll") end })
C_UnitAuras = setmetatable({}, { __index = function() error("combat code must not query raw auras") end })
UnitIsDeadOrGhost = function(unit) if unit == "party1" then return memberState.dead end; return dead end
IsResting = function() return resting end
C_AddOns = { LoadAddOn = function() Outside() end }
CustomAuraContainerAuraProcessingPolicy = { None = 0 }
AuraContainerSortMethod, AuraContainerSortDirection = { ExpirationOnly = 5 }, { Reverse = 1 }
C_StringUtil = { CreateNumericRuleFormatter = function()
    Outside(); return { SetBreakpoints = function(self, points) self.points = points end }
end }
local New
New = function(kind, name, parent, template)
    Outside(); made = made + 1
    local frame = Frame(name)
    frame.kind, frame.parent, frame.shown, frame.points = kind, parent, true, {}
    frame.secretShown = kind == "AuraButton" or parent and parent.secretShown or false
    local setScript = frame.SetScript
    frame.SetScript = function(self, event, handler)
        if self.secretShown and (event == "OnHide" or event == "OnShow") then
            blockedHandlers = blockedHandlers + 1
            error("Cannot assign script handler for 'onhide' (blocked by secret aspects)")
        end
        setScript(self, event, handler)
    end
    frame.layoutOptIn = template and template:find("DisableUntrustedLayoutScriptsTemplate", 1, true) ~= nil or parent and parent.layoutOptIn or false
    frame.SetPoint = function(self, point, relative, relativePoint, x, y)
        assert(not self.forbidden, "Attempt to access forbidden object from code tainted by an AddOn")
        assert(not relative or not relative.layoutOptIn or self.layoutOptIn,
            "Anchoring disallowed as dependent object would inherit forbidden aspects: UntrustedLayoutScriptExecution")
        Outside(); self.points[point] = { relative, relativePoint, x or 0, y or 0 }
    end
    frame.ClearAllPoints = function(self)
        assert(not self.forbidden, "Attempt to access forbidden object from code tainted by an AddOn")
        Outside(); self.points = {}
    end
    frame.SetAllPoints = function(self, relative)
        self:SetPoint("TOPLEFT", relative, "TOPLEFT", 0, 0)
        self:SetPoint("BOTTOMRIGHT", relative, "BOTTOMRIGHT", 0, 0)
    end
    frame.SetClipsChildren = function(self, value) self.clips = value end
    if kind == "Cooldown" then
        frame.SetDrawSwipe = function(self, value) self.drawSwipe = value end
        frame.SetDrawEdge = function() end
        frame.SetDrawBling = function() end
        frame.SetHideCountdownNumbers = function(self, value) self.hideNumbers = value end
    end
    frame.SetVertexColor = function(self, ...) self.vertex = { ... } end
    frame.SetTexCoord = function(self, ...) self.texCoords = { ... } end
    frame.SetAlpha = function(self, value) self.alpha = value end
    frame.Show = function(self) local before = self.shown; self.shown = true; if not before and self.OnShow then self:OnShow() end end
    frame.Hide = function(self) local before = self.shown; self.shown = false; if before and self.OnHide then self:OnHide() end end
    frame.SetShown = function(self, value) if value then self:Show() else self:Hide() end end
    frame.CreateTexture = function(self) return New("Texture", nil, self) end
    frame.CreateFontString = function(self) return New("FontString", nil, self) end
    frame.SetText = function(self, text)
        if InCombatLockdown() then CheckActionDecoration(self) end
        self.text = text; self.width = #text * (self.fontSize or 10); self.height = self.fontSize or 10
    end
    widgets[#widgets + 1] = frame
    if kind == "AuraContainer" then
        containers[#containers + 1] = frame
        frame.SetEnabled = function(self, value) Outside(); self.enabled = value end
        frame.SetEditModePreviewEnabled = function(self, value) Outside(); self.preview = value end
        frame.SetAuraProcessingPolicy = function() Outside() end
        frame.SetUnit = function(self, unit)
            Outside()
            if unit == rejectUnit then error("rejected native unit") end
            self.unit = unit
        end
        local function MakeButton(self, options)
            local button = New("AuraButton", nil, self)
            button:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
            button.SetDurationText = function(_, gate, binding)
                button.gate, button.formatter = gate, binding.textFormatter
                gate.nativeDurationText = true
                gate.GetText, gate.GetWidth, gate.GetHeight = NoRead, NoRead, NoRead
            end
            button.SetDurationCooldown = function(_, cooldown)
                Outside()
                button.durationCooldown = cooldown
            end
            options.initializeFrame(button)
            -- Native descendants stay forbidden after their initializer returns.
            for _, widget in ipairs(widgets) do
                local ancestor = widget
                while ancestor do
                    if ancestor == button then widget.forbidden = true; break end
                    ancestor = ancestor.parent
                end
            end
            button.IsShown, button.GetWidth, button.GetHeight, button.GetPoint = NoRead, NoRead, NoRead, NoRead
            button.shown = false
            return button
        end
        frame.AddAuraGroup = function(self, _, filter, options)
            Outside()
            if reject then error("rejected native setup") end
            equal(filter, "HELPFUL", "only helpful auras can cover reminders")
            equal(options.maxFrameCount, 1, "one native match per member/family")
            self.options, self.buttons = options, { MakeButton(self, options), MakeButton(self, options) }
        end
        frame.SetAuraGroupCandidateFilters = function(self, _, filters)
            Outside()
            if reject then error("rejected native filter update") end
            self.options.candidateFilters = filters
        end
        frame.AddAuraSlot = function(self, _, filter, options)
            Outside()
            equal(filter, "HELPFUL", "only helpful auras can drive the expiry slot")
            equal(options.candidateFilters.maxDuration, 864000, "the expiry slot only admits finite auras")
            self.slotOptions = options
            self.buttons[#self.buttons + 1] = MakeButton(self, options)
        end
        frame.SetAuraSlotCandidateFilters = function(self, _, filters)
            Outside()
            self.slotOptions.candidateFilters = filters
        end
        frame.IsShown, frame.GetWidth, frame.GetHeight, frame.GetPoint = NoRead, NoRead, NoRead, NoRead
        frame.GetAuraGroupFrameCount, frame.GetChildren = NoRead, NoRead
    end
    return frame
end
CreateFrame = New
buffs.Roster = function() Outside(); return roster end
buffs.Auras = function(_, unit) Outside(); return snapshots[unit] or { records = {}, byName = {} } end
buffs.Spell = function(_, id)
    if selectedName == "Intellect" and (id == 1459 or id == 1461) or id == selectedSpell then
        return { id = id, name = selectedName, icon = 123 }
    end
end
buffs.Learned = function()
    Outside(); return known and { [selectedName] = { id = selectedSpell, name = selectedName, icon = 123 } } or {}, true
end
buffs.bookDirty = true

-- A minimal renderer evaluates anchors/clipping independently of addon logic.
-- These fixture reads represent the engine; native getters above throw for Lua.
local xFactor = { TOPLEFT = 0, LEFT = 0, BOTTOMLEFT = 0, TOP = 0.5, CENTER = 0.5, BOTTOM = 0.5, TOPRIGHT = 1, RIGHT = 1, BOTTOMRIGHT = 1 }
local yFactor = { TOPLEFT = 0, TOP = 0, TOPRIGHT = 0, LEFT = 0.5, CENTER = 0.5, RIGHT = 0.5, BOTTOMLEFT = 1, BOTTOM = 1, BOTTOMRIGHT = 1 }
local function Rect(frame)
    if not frame then return 0, 0, 0, 0 end
    local width, height = frame.width or 0, frame.height or 0
    local left, right, top, bottom, cx, cy
    for point, anchor in pairs(frame.points or {}) do
        local l, t, r, b = Rect(anchor[1])
        local x = l + (r - l) * xFactor[anchor[2]] + anchor[3]
        local y = t - (t - b) * yFactor[anchor[2]] + anchor[4]
        if xFactor[point] == 0 then left = x elseif xFactor[point] == 1 then right = x else cx = x end
        if yFactor[point] == 0 then top = y elseif yFactor[point] == 1 then bottom = y else cy = y end
    end
    left = left or (right and right - width) or (cx and cx - width / 2) or 0
    right = right or left + width
    top = top or (bottom and bottom + height) or (cy and cy + height / 2) or 0
    bottom = bottom or top - height
    return left, top, right, bottom
end
local function Drawn(widget)
    local left, top, right, bottom = Rect(widget)
    local parent = widget
    while parent do
        if parent.shown == false or parent.alpha == 0 then return false end
        if parent.clips then
            local l, t, r, b = Rect(parent)
            left, right, top, bottom = math.max(left, l), math.min(right, r), math.min(top, t), math.max(bottom, b)
        end
        parent = parent.parent
    end
    return right > left and top > bottom
end
local function Names()
    local names = {}
    for _, widget in ipairs(widgets) do
        if widget.kind == "FontString" and (widget.text == "Caster" or widget.text == "Friend" or widget.text == "New Friend")
            and Drawn(widget) then names[widget.text] = true end
    end
    return names
end
local function TitleDrawn()
    for _, widget in ipairs(widgets) do
        if widget.kind == "FontString" and widget.text == "Missing Buffs" and Drawn(widget) then return true end
    end
    return false
end
local function Icons()
    local positions = {}
    for _, widget in ipairs(widgets) do
        if widget.kind == "Texture" and widget.texture == 123 and Drawn(widget) then
            local x, y = Rect(widget); positions[x .. ":" .. y] = true
        end
    end
    local count = 0; for _ in pairs(positions) do count = count + 1 end; return count
end
local function Aura(unit, present, remaining, permanent, spellID)
    for _, container in ipairs(containers) do
        if container.unit == unit and container.options then
            local active = present and not (permanent and container.options.candidateFilters.maxDuration)
                and (not spellID or container.options.candidateFilters.includeSpellIDs[spellID])
            local layout = container.options.layout
            container.width, container.height = active and layout.elementWidth or 0, active and layout.elementHeight or 0
            for index, button in ipairs(container.buttons) do
                local slotActive = button.gate and active and (not spellID or container.slotOptions.candidateFilters.includeSpellIDs[spellID])
                button.shown = slotActive or (not button.gate and active and index == 1) or false
                if slotActive then
                    local format = ""
                    for _, rule in ipairs(button.formatter.points) do if remaining >= rule.threshold then format = rule.format end end
                    button.gate:SetText(format)
                end
                if button.durationCooldown then button.durationCooldown.remaining = button.shown and remaining or nil end
            end
        end
    end
end

combat:Prepare()
do
    equal(combat:SameRecipients({}), true, "ordinary flags keep the prepared recipient set")
    local previous = roster
    roster = { previous[1] }
    equal(combat:SameRecipients({}), false, "lost eligibility invalidates prepared recipients")
    roster = { previous[1], setmetatable({guid="replacement"}, {__index=previous[2]}) }
    equal(combat:SameRecipients({}), false, "a replacement in the same slot requires fresh preparation")
    roster = previous
end
equal(blockedHandlers, 0, "native aura descendants never receive secret visibility scripts")
equal(combat.count, 1, "one family slot covers all eligible members")
equal(#containers, 4, "two members have native presence and expiry displays")
equal(#combat.records["MAGE:intellect"].descriptor.members, 2, "out-of-range teammates are prepared before combat")
spellRange = true
equal(containers[1].options.candidateFilters.includeSpellIDs[1461], true, "learned rank is covered")
equal(containers[1].options.candidateFilters.includeSpellIDs[10157], true, "other classic ranks are included without spellbook API guesses")
equal(combat.frame:IsShown(), false, "native combat host stays hidden outside combat")
local record = combat.records["MAGE:intellect"]
do
    local oldButton,oldInfo,oldKey,oldAction=ActionButton1,GetActionInfo,GetBindingKey,GetBindingAction
    local oldLabels=buffs.bindingLabels
    local command="ACTIONBUTTON1"
    ActionButton1={action=1,bindingAction=command,IsVisible=function() return true end}
    GetActionInfo=function() return "spell",1461 end
    GetBindingKey=function() return "CTRL-R" end
    GetBindingAction=function() return command end
    buffs:RefreshBindingLabels()
    local row = record.rangeGates[1]
    local label = row.cooldownPlate.bindingLabel
    equal(label.text,"CR","combat missing icon shows the action bar's compact keybind")
    local warningKey = row.expiryKeyLabel
    equal(warningKey.text, "CR", "expiry shortcut prepared before combat")
    SetCombat(true); combat:RefreshVisibility()
    Aura("player", true, 8)
    equal(Drawn(warningKey), true, "eight-second native warning displays its shortcut")
    equal(Drawn(label), false, "missing shortcut is clipped during the countdown")
    Aura("player", true, 120)
    equal(Drawn(warningKey), false, "refreshing coverage hides the warning shortcut")
    Aura("player", false, 0)
    equal(Drawn(warningKey), false, "expiry shortcut disappears with the countdown")
    equal(Drawn(label), true, "missing shortcut takes over on expiry")
    Aura("player", true, 8)
    SetCombat(false); combat:RefreshVisibility()
    local duration = {}
    C_Spell.GetSpellCooldownDuration = function(id, ignoreGCD)
        equal(id, 1461, "combat reminder samples the actual buff spell")
        equal(ignoreGCD, false, "native combat aura icons include the GCD")
        return duration
    end
    local swipe = row.cooldownPlate.cooldownSwipe
    swipe.SetCooldownFromDurationObject = function(self, value)
        CheckActionDecoration(self)
        self.durationObject = value
    end
    command="ACTIONBUTTON2"
    SetCombat(true); buffs:RefreshBindingLabels(); combat:UpdateCooldowns(true)
    equal(row.expiryKeyHost:IsShown(), false, "a changed binding hides stale expiry text without writing it")
    SetCombat(false)
    equal(label.text,"","a different effective binding clears the label during combat")
    equal(swipe.durationObject, duration, "a missing combat aura gets the native cooldown")
    do
        local original, calls = C_Spell.GetSpellCooldownDuration, 0
        C_Spell.GetSpellCooldownDuration = function(...) calls = calls + 1; return original(...) end
        command = "ACTIONBUTTON1"
        SetCombat(true)
        buffs:RefreshBindingLabels()
        Suite.ReminderTimers:UpdateCooldown(row.cooldownPlate, 1461, nil, false, false, 1, true)
        equal(calls, 0, "changing a shortcut label leaves the bound native swipe intact")
        command = "ACTIONBUTTON2"
        buffs:RefreshBindingLabels()
        SetCombat(false)
        local batch = {}
        for i = 1, 3 do
            local plate = { cooldownSwipe = { SetCooldownFromDurationObject = function(self, object) self.value = object end,
                Show = function() end } }
            Suite.ReminderTimers:UpdateCooldown(plate, 1461, nil, true, false, nil, true, nil, batch)
            equal(plate.cooldownSwipe.value, duration, "each reminder receives the native duration")
        end
        equal(calls, 1, "one synchronous group update shares the native duration read")
        local plate = { cooldownSwipe = { SetCooldownFromDurationObject = function() end, Show = function() end } }
        local oldBar = C_ActionBar
        C_ActionBar = nil
        Suite.ReminderTimers:UpdateCooldown(plate, 1461, nil, true, false, 3, true, nil, batch)
        Suite.ReminderTimers:UpdateCooldown(plate, 1461, nil, true, false, nil, true, nil, batch)
        equal(calls, 2, "separated recipients share a duration without conflating action slots")
        Suite.ReminderTimers:UpdateCooldown(plate, 1461, nil, true, false, nil, true, nil, { actionOnly = true })
        equal(calls, 2, "pure action notifications skip an already bound spell-only source")
        Suite.ReminderTimers:UpdateCooldown(plate, 1461, nil, true, false, nil, true, nil, { bagAndAction = true })
        equal(calls, 2, "merged bag and action events keep the spell-only skip")
        Suite.ReminderTimers:UpdateCooldown(plate, 1461, nil, true, false, nil, true, nil, {})
        equal(calls, 3, "mixed or spell notifications refresh the same source")
        local writes, active, restricted = 0, false, false
        duration.HasSecretValues = function() return restricted end
        duration.IsActive = function() assert(not restricted); return active end
        plate.cooldownSwipe.SetCooldownFromDurationObject = function() writes = writes + 1 end
        local function Notify()
            Suite.ReminderTimers:UpdateCooldown(plate, 1461, nil, true, false, nil, true)
        end
        Notify(); Notify()
        equal(writes,1,"only a confirmed repeat of inactive cooldown can skip writing")
        active=true; Notify(); Notify()
        equal(writes,3,"active native duration may change in place")
        active=false; Notify()
        restricted=true; Notify(); Notify()
        equal(writes,6,"a restricted duration always reaches the widget")
        duration.HasSecretValues, duration.IsActive = nil, nil
        C_ActionBar = oldBar
        C_Spell.GetSpellCooldownDuration = original
    end
    equal(row.expiryArt.plate.bindingLabel, nil, "native expiry art has no writable shortcut")
    equal(row.expiryArt.plate.cooldownSwipe, nil, "native expiry art has no writable spell swipe")
    local oldMacro, oldMacroIndex, oldActionBar = GetMacroInfo, GetMacroIndexByName, C_ActionBar
    local macro = "#showtooltip Other Spell\n/cast [@mouseover,help,nodead][] Intellect"
    GetActionInfo = function() return "macro", 9 end
    GetMacroInfo = function(index)
        equal(index, 9, "read the macro assigned to the bound button")
        return "Buff", nil, macro
    end
    C_Spell.GetSpellName = function(id) if id == 1461 then return "Intellect" end end
    command = "ACTIONBUTTON1"
    SetCombat(true)
    buffs:RefreshBindingLabels()
    equal(label.text, "CR", "the macro's cast spell gets the keybind in combat")
    equal(row.expiryKeyHost:IsShown(), true, "returning to the prepared key restores the warning shortcut")
    local _, source = buffs:ActionBinding(1461)
    equal(source, nil, "an explicit macro tooltip cannot provide another spell's cooldown")
    macro = "#showtooltip Intellect\n/cast Other Spell"
    buffs:RefreshBindingLabels()
    equal(label.text, "", "a tooltip mentioning the buff does not assign the key")
    macro = "/cast [mod:shift] Other Spell; Intellect"
    buffs:RefreshBindingLabels()
    equal(label.text, "", "ambiguous multi-spell macros do not label either reminder")
    macro = "#showtooltip\n/cast [@player] Intellect"
    GetActionInfo = function() return "spell", 1461 end
    C_ActionBar = { IsMacroActionWithShowTooltip = function() return true end, GetActionText = function() return "Buff" end }
    GetMacroIndexByName = function(name) return name == "Buff" and 9 end
    buffs:RefreshBindingLabels()
    equal(label.text, "CR", "spell-shaped action info still resolves the bound macro")
    macro = "#showtooltip Inner Fire\n/cast Inner Fire"
    C_Spell.GetSpellName = function(id) if id == 588 then return "Inner Fire" end end
    GetActionInfo = function() return "macro", 588, "spell" end
    buffs:RefreshBindingLabels()
    equal(buffs:ActionBinding(588), "CR", "a macro's tooltip spell ID is resolved through the action's macro name")
    do
        local oldInfo, oldName, oldIndices = C_Spell.GetSpellInfo, C_Spell.GetSpellName, Suite.Macros.BuffMacroIndices
        local oldKeyReader = GetBindingKey
        SetCombat(false)
        do
            local parse, selected, key = SecureCmdOptionParse, "Rockbiter Weapon", "CE"
            local names = { [8018]="Rockbiter Weapon", [8024]="Flametongue Weapon", [8232]="Windfury Weapon",
                [324]="Lightning Shield", [24398]="Water Shield" }
            C_Spell.GetSpellName = function(id) return names[id] end
            GetBindingKey = function() return key == "CE" and "CTRL-E" or "CTRL-Q" end
            ActionButton1.action = 46
            C_ActionBar.GetActionText = function() return key end
            GetMacroIndexByName = function(name) return name == key and 9 end
            SecureCmdOptionParse = function(args)
                if args == macro:match("/cast (.+)") then return selected end
            end
            macro = Suite.Macros.byRecipe.shamanWeaponImbue.body
            buffs:RefreshBindingLabels()
            equal(buffs:ActionBinding(8018), "CE", "CE labels the active Rockbiter rank")
            equal(buffs:ActionBinding(8024), nil, "unlearned Flametongue does not inherit CE")
            equal(buffs.bindingLabels.knownSlots[46], true, "learning spells can recheck CE without scanning every bar")
            selected = "Flametongue Weapon"
            buffs:RefreshBindingLabels(buffs:PatchBindings({ [46]=true }))
            equal(buffs:ActionBinding(8018), nil, "learning Flametongue clears the previous branch")
            equal(buffs:ActionBinding(8024), "CE", "CE follows the new weapon choice")
            equal(select(2, buffs:ActionBinding(8024)), nil, "conditional casts never supply a tooltip cooldown")
            SetCombat(true)
            selected = "Windfury Weapon"
            buffs:RefreshBindingLabels()
            equal(buffs:ActionBinding(8232), "CE", "combat CE follows the combined learned conditions")
            key, macro, selected = "CQ", Suite.Macros.byRecipe.shamanWaterShield.body, "Lightning Shield"
            buffs:RefreshBindingLabels()
            equal(buffs:ActionBinding(324), "CQ", "combat CQ labels Lightning Shield")
            equal(buffs:ActionBinding(24398), nil, "inactive Water Shield stays unlabeled")
            SetCombat(false)
            selected = "Water Shield"
            buffs:RefreshBindingLabels()
            equal(buffs:ActionBinding(24398), "CQ", "CQ follows Water Shield when learned")
            macro = "/cast [known:Water Shield,mod:shift] Water Shield; Lightning Shield"
            buffs:RefreshBindingLabels()
            equal(buffs:ActionBinding(24398), nil, "mixed modifier conditions are never guessed")
            macro = Suite.Macros.byRecipe.shamanWaterShield.body
            SecureCmdOptionParse = nil
            buffs:RefreshBindingLabels()
            equal(buffs:ActionBinding(324), nil, "missing parser cannot assign the fallback")
            SecureCmdOptionParse, ActionButton1.action = parse, 1
        end
        macro = "#showtooltip Divine Spirit\n/cast [@mouseover,help,nodead][@target,help,nodead][@player] Divine Spirit"
        GetBindingKey = function() return "CTRL-E" end
        GetActionInfo = function() return "macro", 14752, "spell" end
        C_ActionBar.GetActionText = function() return "CE" end
        GetMacroIndexByName = function() return 0 end
        Suite.Macros.BuffMacroIndices = function() return { CE = 9 } end
        C_Spell.GetSpellName = function() end
        C_Spell.GetSpellInfo = function() end
        buffs:RefreshBindingLabels()
        equal(buffs:ActionBinding(14818), nil, "unloaded rank cannot guess a shortcut")
        C_Spell.GetSpellInfo = function(id) if id == 14818 then return {name="Divine Spirit"} end end
        equal(buffs:ActionBinding(14818), "CE", "rank two recovers a character macro after a temporary spell name miss")
        GetMacroIndexByName = function(name) if name == "CE" then return 9 end end
        SetCombat(true)
        buffs:RefreshBindingLabels()
        equal(buffs:ActionBinding(14818), "CE", "Divine Spirit mouseover resolves in a fresh combat index")
        -- Live Ctrl+E reports a plain spell in slot 46 with no action text.
        SetCombat(false)
        local member = record.descriptor.members[1]
        local priorID, priorBar = member.spellID, C_ActionBar
        member.spellID = 14818
        ActionButton1.action = 46
        C_ActionBar = nil
        GetActionInfo = function(slot) if slot == 46 then return "spell", 14752 end end
        buffs:RefreshBindingLabels()
        local shortcut, cooldownSlot = buffs:ActionBinding(14818)
        equal(shortcut, "CE", "rank one Divine Spirit key labels rank two")
        equal(cooldownSlot, nil, "a different rank cannot supply the cooldown slot")
        equal(select(2, buffs:ActionBinding(14752)), 46, "the exact rank keeps its cooldown slot")
        equal(buffs:ActionBinding(27681), nil, "Prayer of Spirit cannot borrow Divine Spirit's key")
        equal(warningKey.text, "CE", "prepare the shared rank shortcut for the countdown")
        local button = { entry = { kind = "self", spell = { id = 14818 } }, bindingLabel = { SetText = function(self, text) self.text = text end } }
        buffs:UpdateButtonBinding(button)
        equal(button.bindingLabel.text, "CE", "out-of-combat Divine Spirit displays the same key")
        SetCombat(true)
        buffs:RefreshBindingLabels()
        equal(row.expiryKeyHost:IsShown(), true, "combat retains the matching countdown shortcut")
        equal(label.text, "CE", "fully missing combat reminder has the shared rank shortcut")
        SetCombat(false)
        command = "ACTIONBUTTON2"
        buffs:RefreshBindingLabels()
        equal(buffs:ActionBinding(14818), nil, "binding override drops the cached rank shortcut")
        command = "ACTIONBUTTON1"
        member.spellID, ActionButton1.action, C_ActionBar = priorID, 1, priorBar
        GetActionInfo = function() return "macro", 588, "spell" end
        buffs:RefreshBindingLabels()
        SetCombat(true)
        C_Spell.GetSpellInfo, C_Spell.GetSpellName, Suite.Macros.BuffMacroIndices = oldInfo, oldName, oldIndices
        GetBindingKey = oldKeyReader
        C_ActionBar.GetActionText = function() return "Buff" end
        GetMacroIndexByName = function(name) return name == "Buff" and 9 end
    end
    macro = "#showtooltip item:9001\n/use item:9001\n/use 16"
    GetActionInfo = function() return "macro", 9001, "item" end
    buffs:RefreshBindingLabels()
    equal(buffs:ActionBinding(nil, 9001, 16), "CR", "a tooltip item ID still resolves the bound coating macro")
    SetCombat(false)
    buffs:RefreshBindingLabels()
    equal(warningKey.text, "", "an unbound spell clears the prepared shortcut after combat")
    GetMacroInfo, GetMacroIndexByName, C_ActionBar = oldMacro, oldMacroIndex, oldActionBar
    C_Spell.GetSpellName = nil
    C_Spell.GetSpellCooldownDuration = nil
    swipe.SetCooldownFromDurationObject = nil
    ActionButton1,GetActionInfo,GetBindingKey,GetBindingAction=oldButton,oldInfo,oldKey,oldAction
    buffs.bindingLabels=oldLabels
end
local oldCombatFrame = Suite.BuffReminders.combatFrame
local legacy = New("Frame", nil, UIParent, "BackdropTemplate")
Suite.BuffReminders.combatFrame = legacy
Suite.BuffReminders:PlaceCombat()
equal(legacy.points.TOP[1], UIParent, "weapon reminders anchor to the ordinary root instead of native aura layout")
equal(legacy.points.TOP[4], -140, "weapon reminders share the native default row instead of dropping below it")
Suite.db.missingBuffPosition = { x = 0.1, y = -0.2 }
Suite.BuffReminders:PlaceCombat()
equal(legacy.points.TOP[1], UIParent, "saved placement also avoids the native forbidden-aspect dependency")
equal(legacy.points.TOP[2], "CENTER", "saved center position provides an independent shared-row anchor")
equal(legacy.points.TOP[3], 0.1 * UIParent:GetWidth(), "weapon row retains the saved horizontal position")
local _, singleRowHeight=buffs:BarLayout(1)
equal(legacy.points.TOP[4], -0.2 * UIParent:GetHeight()+singleRowHeight/2, "weapon row follows the shared top edge")
equal(legacy.points.TOP[4],combat.origin.points.TOP[4],"both combat hosts match the reference row's top")
Suite.BuffReminders.combatSlots = 1
local savedEntries = buffs.entries
buffs.entries = { { family = { key = combat.order[1] } } }
Suite.BuffReminders:PlaceCombat()
local pairWidth,pairHeight,pairSize,pairStride=buffs:BarLayout(1)
equal(combat.frame.width,pairWidth,"weapon capacity does not widen the native aura host")
equal(legacy.width,pairWidth,"ordinary weapon host sizes from its own row")
equal(legacy.height,pairHeight,"a single weapon row retains the shared reference height")
equal(record.cell.points.TOPLEFT[3],-pairSize/2,"lone aura stays centered despite a reserved weapon reminder")
local defaultAuraX, defaultAuraY = Rect(record.cell)
local weapon = { slot = 16 }
local spell = { family = record.descriptor.family }
local normalOffsets = buffs:LayoutEntries({ spell, weapon }, pairSize)
SetCombat(true)
combat:SetLeadingIcons(1)
local shiftedAuraX, shiftedAuraY = Rect(record.cell)
equal(shiftedAuraY, defaultAuraY, "a visible weapon keeps the native spell on the same line")
equal(shiftedAuraX - defaultAuraX, pairStride / 2, "the pair centers under the title")
equal(normalOffsets[spell].x, record.cell.points.TOPLEFT[3] + shiftedAuraX - defaultAuraX, "spell position matches both modes")
equal(normalOffsets[weapon].x + pairStride, normalOffsets[spell].x, "weapon sits immediately left of spell")
equal(normalOffsets[weapon].y, record.cell.points.TOPLEFT[4], "weapon and native spell share the same baseline")
combat:SetLeadingIcons(0)
equal(Rect(record.cell), defaultAuraX, "covering the weapon recenters the aura")
SetCombat(false)
buffs.entries = savedEntries
Suite.BuffReminders.combatSlots = 0
Suite.db.missingBuffPosition = {}; Suite.BuffReminders:PlaceCombat()
Suite.BuffReminders.combatFrame = oldCombatFrame
equal(record.tooltip.points.TOP[1], record.cell, "combat tooltip is anchored below its icon cell")
equal(record.tooltip.points.TOP[2], "BOTTOM", "combat tooltip opens beneath the icon")
equal(record.tooltip.points.TOP[4], -4, "hover shows the tooltip close to the icon")
equal(record.cell.height, record.size, "cell adds no blank gap between icon and tooltip")
equal(record.tooltip.clamped, true, "the tooltip is kept within the screen")
equal(record.tipHeight < 62, true, "a short recipient list uses a compact tooltip")
equal(record.tipWidth < 260, true, "short tooltip text does not reserve the native masking plane's full width")
local barWidth, barHeight = buffs:BarLayout(1)
equal(combat.frame.width, barWidth, "combat layout uses the normal bar width")
equal(combat.frame.height, barHeight, "combat layout uses the normal bar height for saved-center alignment")
equal(record.cell.points.TOPLEFT[3], -record.size / 2, "single combat icon is centered like the normal bar")
equal(record.cell.points.TOPLEFT[4], -25, "combat icon preserves the normal header offset")
do
    local oldPrint, oldLabels = Suite.Print, Suite.BuffReminders.combatSlotLabels
    local output = {}
    Suite.Print = function(message) output[#output + 1] = message end
    Suite.BuffReminders.combatSlots, Suite.BuffReminders.combatSlotLabels = 1, { "MH Oil" }
    SetCombat(true)
    combat:Status()
    SetCombat(false)
    equal(output[2], "Aura slots: Intellect.", "combat diagnostics list public prepared aura identities without native visibility reads")
    equal(output[3], "Additional slots reserved: 1; MH Oil.", "combat diagnostics identify the fallback consuming layout space")
    Suite.Print = oldPrint
    Suite.BuffReminders.combatSlots, Suite.BuffReminders.combatSlotLabels = 0, oldLabels
end
for _, widget in ipairs(widgets) do
    if widget.kind == "FontString" and widget.text == "Missing Buffs" then
        equal(widget.points.CENTER[3],0,"native title text has no horizontal offset from the shared row center")
        equal(widget.points.CENTER[4],-11.5,"native title and the normal title share the same height")
    end
    if widget.kind == "Texture" and widget.texture == 123 then
        equal(widget.width, record.size - 4, "combat artwork uses the normal icon inset")
    end
end
local prepared = made
SetCombat(true); combat:RefreshVisibility()
Suite.db.missingBuffRested=false;Suite.db.missingBuffCampfire=true;resting=true
combat:RefreshVisibility()
equal(combat.frame:IsShown(),true,"combat reminders ignore rested and campfire hiding preferences")
resting=nil;combat:RefreshVisibility()
equal(combat.frame:IsShown(),true,"unknown resting state cannot suppress combat reminders")
resting=false;Suite.db.missingBuffRested=true;Suite.db.missingBuffCampfire=false
Aura("player", false, 0); Aura("party1", false, 0)
equal(Icons(), 1, "two missing members draw one shared icon position")
equal(TitleDrawn(),true,"missing coverage reveals a passive floating title")
record.tooltip:Show()
equal(Names().Caster, true, "missing caster name is shown")
equal(Names().Friend, true, "missing teammate name is shown")
Aura("player", true, 120)
equal(Icons(), 1, "missing teammate retains the shared family icon")
equal(Names().Caster, nil, "covered caster name is hidden by native geometry")
equal(Names().Friend, true, "missing teammate name remains")
Aura("party1", true, 120, false, 1460)
equal(Names().Friend, nil, "an active lower rank covers a teammate during combat")
Aura("party1", false, 0)
do
    spellRange = false; combat:RefreshVisibility()
    equal(Icons(), 0, "out-of-range missing teammate cannot reveal the shared combat icon")
    equal(TitleDrawn(), false, "out-of-range missing teammate cannot reveal the combat title")
    equal(Names().Friend, nil, "out-of-range teammate is excluded from the combat tooltip")
    spellRange = true; combat:RefreshVisibility()
    equal(Icons(), 1, "entering range during combat restores the prepared missing reminder")
    equal(Names().Friend, true, "entering range restores the teammate's tooltip name")
    for _, state in ipairs({ "exists", "connected", "visible", "dead", "assist" }) do
        local original = memberState[state]
        memberState[state] = not original; combat:RefreshVisibility()
        equal(Icons(), 0, "ineligible combat member is hidden after " .. state .. " changes")
        equal(Names().Friend, nil, "ineligible combat member is removed from tooltip after " .. state .. " changes")
        memberState[state] = original; combat:RefreshVisibility()
        equal(Icons(), 1, "eligible combat member returns after " .. state .. " recovers")
    end
    local extra, queued = Suite.BuffReminders, {}
    local oldTimerAPI, oldWatches, oldFrame = C_Timer, extra.watches, extra.combatFrame
    local oldTimer, oldToken = extra.combatTimer, extra.combatToken
    C_Timer = { NewTimer = function(delay, callback)
        local timer = { delay = delay, callback = callback, Cancel = function(self) self.cancelled = true end }
        queued[#queued + 1] = timer; return timer
    end }
    extra.watches, extra.combatFrame, extra.combatTimer = {}, nil, nil
    extra:RefreshCombat()
    equal(queued[1].delay, 1, "native group combat reminders schedule a one-second range recheck")
    spellRange = false; queued[1].callback()
    equal(Icons(), 0, "scheduled combat work hides a distant teammate without aura events")
    spellRange = true; queued[2].callback()
    equal(Icons(), 1, "scheduled combat work reveals an approaching teammate without aura events")
    local staleTimer = queued[3]
    extra:Cancel()
    equal(staleTimer.cancelled, true, "combat cancellation stops repeating range work")
    local queuedCount = #queued; staleTimer.callback()
    equal(#queued, queuedCount, "cancelled range callbacks cannot restart the combat worker")
    C_Timer, extra.watches, extra.combatFrame = oldTimerAPI, oldWatches, oldFrame
    extra.combatTimer, extra.combatToken = oldTimer, oldToken
    Aura("party1", true, 15)
    spellRange = false; combat:RefreshVisibility()
    equal(Icons(), 0, "out-of-range expiry warnings are also hidden")
    spellRange = true; combat:RefreshVisibility()
    equal(Icons(), 1, "entering range restores native expiry warnings")
    spellRange = nil; combat:RefreshVisibility()
    equal(Icons(), 0, "unknown combat spell range suppresses group warnings")
    local query = C_Spell.IsSpellInRange
    C_Spell.IsSpellInRange = function() return { secret = true } end; combat:RefreshVisibility()
    equal(Icons(), 0, "unreadable combat range suppresses group warnings")
    C_Spell.IsSpellInRange = function() error("restricted range") end; combat:RefreshVisibility()
    equal(Icons(), 0, "failed combat range suppresses group warnings")
    C_Spell.IsSpellInRange = nil; combat:RefreshVisibility()
    equal(Icons(), 0, "unavailable combat range suppresses group warnings")
    Aura("player", false, 0)
    equal(Icons(), 1, "self combat reminders remain independent of group range")
    Aura("player", true, 120)
    C_Spell.IsSpellInRange, spellRange = query, true
    combat:RefreshVisibility()
    equal(made, prepared, "combat range transitions never construct native widgets")
end
Aura("party1", true, 120)
equal(Icons(), 0, "all healthy buffs render no icon or permanent panel")
equal(TitleDrawn(),false,"healthy buffs also hide the combat title through native masks")
equal(next(Names()), nil, "healthy member names do not appear in tooltip")
Aura("player", true, 15)
equal(Icons(), 1, "native warning window reveals the near-expiry icon")
local function DrawnCountdown()
    for _, container in ipairs(containers) do
        for _, button in ipairs(container.buttons or {}) do
            local cooldown=button.durationCooldown
            if cooldown and Drawn(cooldown) then return cooldown.remaining end
        end
    end
end
equal(DrawnCountdown(),15,"the native cooldown displays the player's remaining buff time")
Aura("player", true, 12)
equal(DrawnCountdown(),12,"the countdown follows the native duration in combat")
equal(TitleDrawn(),true,"native near-expiry warning also reveals the floating title")
equal(Names().Caster, true, "near-expiry member is listed")
equal(Names().Friend, nil, "healthy teammate remains absent from tooltip")
Aura("player", true, 120)
equal(Icons(), 0, "refreshing in combat clears the near-expiry reminder")
equal(DrawnCountdown(),nil,"refreshing before expiry hides the countdown")
equal(TitleDrawn(),false,"refreshing clears the combat title without Lua visibility queries")
Aura("player", false, 0)
equal(Icons(), 1, "expiry in combat reveals the missing icon")
equal(DrawnCountdown(),nil,"an expired buff shows the missing icon without a countdown")
record.tooltip:Hide()
equal(next(Names()), nil, "hiding tooltip also clips names parented to native buttons")
record.tooltip:Show(); record.cell:Hide()
equal(record.tooltip:IsShown(), false, "public cell hiding cleans up its tooltip without a native OnHide hook")
record.cell:Show()
Aura("player", true, 0, true)
equal(Icons(), 0, "permanent coverage cannot reuse a stale soon warning")
equal(made, prepared, "combat display transitions create no widgets")
combat:RefreshVisibility("GROUP_ROSTER_UPDATE")
equal(combat.frame:IsShown(), true, "unchanged combat roster notifications retain reminders")
combat:RefreshVisibility("UNIT_CONNECTION")
equal(combat.frame:IsShown(), true, "connection notifications retain unchanged unit bindings")
local unitGUID = UnitGUID
UnitGUID = function(unit) return unit == "party1" and "replacement" or unitGUID(unit) end
combat:RefreshVisibility("GROUP_ROSTER_UPDATE")
equal(combat.frame:IsShown(), false, "combat roster changes suspend stale member bindings")
UnitGUID = unitGUID
combat:RefreshVisibility("UNIT_AURA")
equal(combat.frame:IsShown(), false, "changed bindings remain suspended until out-of-combat preparation")
combat:Apply()
equal(type(Suite.pending.combatBuffs), "function", "combat option changes queue native reconfiguration")
equal(made, prepared, "queued combat reconfiguration creates no widgets")
SetCombat(false); combat:Prepare()
equal(made, prepared, "unchanged descriptors reuse native widgets")
do
    local member = roster[2]
    for index = 1, 5 do
        member.guid, member.name = "replacement" .. index, "New Friend"
        combat:Prepare()
    end
    equal(made, prepared, "new group identities reuse existing frames")
    combat:Observe("party1", { name = "Unrelated temporary aura", spellId = 876543, duration = 20 })
    equal(combat.metadataDirty, nil, "unrelated aura changes leave descriptors clean")
    equal(combat.auraIDs["Unrelated temporary aura"], nil, "unrelated aura names are not retained")
    combat:Observe("party1", { name = "Intellect", spellId = 9999, duration = 20 })
    equal(combat.metadataDirty, true, "new ranks of a watched aura still invalidate descriptors")
    combat:Prepare()
    equal(made, prepared, "new aura filters reuse existing frames")
    SetCombat(true); combat:RefreshVisibility()
    Aura("player", true, 120); Aura("party1", true, 15, false, 9999)
    record.tooltip:Show()
    equal(Names()["New Friend"], true, "the rebound expiry uses the current member's name and aura filter")
    equal(Names().Friend, nil, "the rebound tooltip drops the former member's name")
    Aura("party1", false, 0)
    equal(Names()["New Friend"], true, "the replacement name stays on the missing reminder after expiry")
    member.guid, member.name = "two", "Friend"
    SetCombat(false); combat:Prepare()
    equal(made, prepared, "returning members reuse the same native frames")
end
combat:Observe("player", { name = "Intellect", spellId = 1461, duration = 1800 })
combat:Prepare()
equal(combat.records["MAGE:intellect"].descriptor.members[1].warning, 60, "known long buffs use the selected warning interval")
local formatter = record.rangeGates[1].formatter
local setBreakpoints = formatter.SetBreakpoints
formatter.SetBreakpoints = function() error("native duration formatter rejected its breakpoints") end
Suite.db.missingBuffWarning = 120; combat:Prepare()
equal(combat.coverage["MAGE:intellect"], true, "missing detection survives an unavailable expiry formatter")
equal(combat.soonUnavailable, true, "unavailable expiry binding is recorded without a misleading timer fallback")
formatter.SetBreakpoints = setBreakpoints
combat.soonUnavailable, combat.expiryFailure = nil, nil
Suite.db.missingBuffOutgoing = false; combat:Prepare()
equal(#combat.records["MAGE:intellect"].descriptor.members, 1, "outgoing opt-out removes party tracking")
Suite.db.missingBuffSelf = false; combat:Prepare()
equal(combat.count, 0, "all scopes off leave no native reminders")
Suite.db.missingBuffSelf = true; Suite.db.missingBuffExpiry = false; reject = true
combat:Observe("player", { name = "Intellect", spellId = 98765, duration = 1800 })
combat:Prepare(); local failedMade = made; combat:Prepare()
equal(made, failedMade, "rejected setup is not retried on every aura refresh")
reject = false
do
    local spellLookup = buffs.Spell
    roster[1].class, selectedSpell, selectedName = "WARRIOR", 11549, "Battle Shout"
    buffs.Spell = function(self, id)
        if id == 6673 then return { id = id, name = selectedName, icon = 123 } end
        return spellLookup(self, id)
    end
    buffs.bookDirty = true
    Suite.db.missingBuffExpiry = true
    Suite.db.missingBuffChoices["WARRIOR:shout"] = 0
    combat:Prepare()
    equal(combat.count, 0, "saved Off choice reproduces the absent Battle Shout reminder")
    equal(Suite.db.missingBuffChoices["WARRIOR:shout"], 0, "preparing combat reminders preserves explicit Off")
    Suite.db.missingBuffChoices["WARRIOR:shout"] = nil
    combat:Prepare()
    local shout = combat.records["WARRIOR:shout"]
    equal(combat.coverage["WARRIOR:shout"], true, "combat-only shout still prepares native combat detection")
    equal(shout.descriptor.spell.id, 11549, "Battle Shout uses learned rank four instead of its root")
    equal(shout.descriptor.members[1].ids[5242], true, "Battle Shout covers lower aura ranks")
    equal(shout.descriptor.members[1].ids[11549], true, "Battle Shout covers the learned aura rank")
    combat:RefreshVisibility()
    equal(Icons(), 0, "missing Battle Shout is hidden outside combat")
    local shoutMade = made
    SetCombat(true); combat:RefreshVisibility(); Aura("player", false, 0)
    equal(Icons(), 1, "missing Battle Shout appears on combat entry")
    combat:RefreshVisibility("GROUP_ROSTER_UPDATE")
    combat:RefreshVisibility("UNIT_CONNECTION")
    equal(Icons(), 1, "harmless roster and connection events cannot silence missing Battle Shout")
    Aura("player", true, 120)
    equal(Icons(), 0, "healthy Battle Shout hides its combat reminder")
    Aura("player", true, 15)
    equal(Icons(), 1, "Battle Shout still warns at the short expiry boundary")
    Aura("player", false, 0)
    equal(Icons(), 1, "Battle Shout removal reveals the combat reminder again")
    equal(made, shoutMade, "Battle Shout transitions create no combat widgets")
    SetCombat(false); combat:RefreshVisibility()
    equal(Icons(), 0, "missing Battle Shout disappears on combat exit")
    buffs.Spell = spellLookup
    Suite.db.missingBuffExpiry = false
end
do
    local lookup, labels = buffs.Spell, buffs.bindingLabels
    roster[1].class, selectedSpell, selectedName = "PRIEST", 10958, "Shadow Protection"
    buffs.Spell = function(self, id)
        if id == 976 then return { id = id, name = selectedName, icon = 123 } end
        return lookup(self, id)
    end
    Suite.db.missingBuffExpiry = true
    buffs.bookDirty = true
    buffs.bindingLabels = { spell = { [10958] = { label = "F" } } }
    combat:Prepare()
    local row = combat.records["PRIEST:shadow"].rangeGates[1]
    SetCombat(true); combat:RefreshVisibility(); Aura("player", true, 8, false, 10958)
    equal(DrawnCountdown(), 8, "Shadow Protection keeps its native timer")
    equal(row.expiryKeyLabel.text, "F", "warning uses the learned Shadow Protection rank's key")
    equal(Drawn(row.expiryKeyLabel), true, "Shadow Protection shows the key alongside eight seconds")
    Aura("player", false, 0)
    equal(Drawn(row.cooldownPlate.bindingLabel), true, "Shadow Protection keeps the key after expiry")
    SetCombat(false); combat:RefreshVisibility()
    buffs.Spell, buffs.bindingLabels = lookup, labels
    Suite.db.missingBuffExpiry = false
end
for _, sample in ipairs({ {"PRIEST",1243}, {"DRUID",1126}, {"HUNTER",13165}, {"WARLOCK",687},
    {"PALADIN",465}, {"SHAMAN",324}, {"WARRIOR",6673}, {"ROGUE",9005} }) do
    roster[1].class, selectedSpell = sample[1], sample[2]
    selectedName = "Buff " .. selectedSpell
    Suite.db.missingBuffCustom = sample[1] == "ROGUE" and { {id=9005,group=false} } or {}
    buffs.bookDirty = true; combat:Prepare()
    equal(combat.count, 1, sample[1] .. " learned aura family is supported, including custom reminders")
end
local oldSliding = Suite.BuffSettings.sliding
Suite.BuffSettings.sliding = true
Suite.db.missingBuffIconSize = 64
local beforeDrag = made
combat:Prepare()
equal(made, beforeDrag, "dragging sliders does not rebuild native aura groups")
equal(combat.layoutPending, true, "native appearance waits for slider release")
Suite.BuffSettings.sliding = nil; combat:Prepare()
equal(combat.records["CUSTOM:9005"].size, 64, "slider release commits the shared enlarged native icon size")
equal(combat.layoutPending, nil, "native layout deferral clears after release")
Suite.BuffSettings.sliding = oldSliding
do
    local originalDescriptors = combat.Descriptors
    local descriptor = combat.records["CUSTOM:9005"].descriptor
    local layouts = {}
    for index = 1, 9 do
        layouts[index] = { key = "layout:" .. index, spell = descriptor.spell, members = descriptor.members }
    end
    combat.Descriptors = function() return layouts end
    Suite.db.missingBuffExpiry = true
    -- Include expiry descendants, not just ordinary presence-title clips.
    local member = descriptor.members[1]
    local expiryMember = { unit = member.unit, guid = member.guid, name = member.name, ids = member.ids, warning = 15 }
    for _, layout in ipairs(layouts) do layout.members = { expiryMember } end
    layouts[9].members = {
        { unit = member.unit, guid = member.guid, name = member.name, ids = { [99999] = true }, warning = 15 },
    }
    combat:Prepare()
    equal(combat.count, 9, "native layout prepares all covered families")
    local last = combat.records["layout:9"]
    local _, lastY = Rect(last.cell)
    local _, firstY = Rect(combat.records["layout:1"].cell)
    equal(firstY, lastY, "the ninth covered family stays on the first row")
    equal(last.cell.points.TOPLEFT[3], -32 - 4 * 73, "the ninth family has its own reserved column")
    SetCombat(true); combat:RefreshVisibility()
    Aura(member.unit, true, 120, false, 9005)
    equal(Icons(), 1, "only the uncovered reserve icon is drawn")
    equal(TitleDrawn(), true, "a distant reserve slot alone can reveal the shared title")
    Aura(member.unit, true, 15, false, 99999)
    equal(Drawn(last.rangeGates[1].expiryArt.icon), true, "an aura expiring during combat uses the reserve icon")
    equal(last.cell.points.TOPLEFT[3], -32 - 4 * 73, "the expiry warning keeps its reserved column")
    SetCombat(false)
    local entries = buffs.entries
    local visible = { family = { key = "layout:9", catalog = {} }, kind = "self" }
    buffs.entries = { visible }
    combat:Place()
    local shown = combat.records["layout:9"].cell
    local reserve = combat.records["layout:1"]
    local offsets = buffs:LayoutEntries(buffs.entries, 64)
    equal(shown.points.TOPLEFT[3], -32, "a lone missing spell is centered when other combat slots are covered")
    equal(shown.points.TOPLEFT[4], -25, "the currently missing spell stays directly below the title")
    equal(offsets[visible].x, shown.points.TOPLEFT[3], "normal layout and combat preparation center the same spell")
    equal(offsets[visible].y, shown.points.TOPLEFT[4], "the centered spell keeps its height on entering combat")
    equal(reserve.cell.points.TOPLEFT[4], -25, "covered spells share the visible reminder row")
    local secondReserve = combat.records["layout:2"].cell
    equal(reserve.cell.points.TOPLEFT[3], -32 + 73, "first reserve is beside the visible icon")
    equal(secondReserve.points.TOPLEFT[3], -32 - 73, "next reserve uses the opposite side")
    equal(secondReserve.points.TOPLEFT[4], -25, "simultaneous reminders share the row")
    SetCombat(true); combat:RefreshVisibility()
    Aura(member.unit, true, 120, false, 9005)
    equal(Icons(), 1, "covered spells do not add visible icons at combat entry")
    Aura(member.unit, false, 0)
    equal(Drawn(reserve.rangeGates[1].missingArt.icon), true, "a spell can still reveal its reserved slot mid-fight")
    equal(shown.points.TOPLEFT[3], -32, "combat changes never reposition the centered spell")
    SetCombat(false)
    buffs.entries = entries
    local unchanged, first = made, combat.records["layout:1"]
    combat:Prepare(); combat:Place()
    equal(made, unchanged, "repeated dungeon refreshes reuse immutable native title masks")
    equal(combat.records["layout:1"], first, "unchanged layout preserves its native record")
    local originalLayouts = layouts
    layouts = {}
    for i, key in ipairs({"fortitude", "spirit", "shadow", "inner"}) do
        layouts[i] = { key = "PRIEST:" .. key, family = { catalog = { group = i < 4 } },
            spell = descriptor.spell, members = { expiryMember } }
    end
    buffs.entries = {}
    combat:Prepare()
    SetCombat(true); combat:RefreshVisibility()
    Aura(member.unit, true, 120, false, 9005)
    equal(Icons(), 0, "all four priest buffs start covered")
    Aura(member.unit, true, 15, false, 9005)
    equal(Icons(), 4, "four expiry warnings appear together")
    Aura(member.unit, false, 0)
    equal(Icons(), 4, "all four missing reminders remain visible")
    for i, layout in ipairs(layouts) do
        local point = combat.records[layout.key].cell.points.TOPLEFT
        equal(point[4], -25, "priest reminders stay on the first row")
        equal(point[3], -32 + ({1, -1, 2, 0})[i] * 73, "distinct priest slots keep Inner Fire centered")
    end
    SetCombat(false)
    buffs.entries = entries
    layouts = originalLayouts
    layouts = { layouts[9], layouts[1] }
    combat:Prepare()
    equal(combat.count, 2, "removing and reordering families recomposes the public layout")
    equal(combat.records["layout:9"], first, "reordered families reuse the frames in their display slots")
    for _ = 1, 5 do
        Suite.db.missingBuffIconSize = 34; combat:Prepare()
        Suite.db.missingBuffIconSize = 64; combat:Prepare()
    end
    equal(made, unchanged, "repeated icon size changes allocate no additional frames")
    SetCombat(true); combat:RefreshVisibility()
    Aura(member.unit, true, 120)
    equal(TitleDrawn(), false, "rebuilt title masks stay hidden for healthy coverage")
    Aura(member.unit, true, 15)
    equal(TitleDrawn(), true, "rebuilt expiry masks reveal the shared title")
    SetCombat(false)
    rejectUnit = "rejected"
    layouts[2] = { key = "layout:rejected", spell = descriptor.spell, members = {
        { unit = rejectUnit, guid = "rejected", name = "Rejected", ids = member.ids, warning = 15 } } }
    combat:Prepare()
    equal(combat.count, 1, "a native setup failure is excluded from the final layout")
    local x = Rect(combat.records["layout:9"].cell)
    local hostX = Rect(combat.frame)
    equal(x - hostX, (combat.frame.width - 64) / 2, "a surviving icon stays centered after a native setup failure")
    unchanged = made; combat:Prepare()
    equal(made, unchanged, "failed layouts are not retried and successful layouts stay reusable")
    rejectUnit = nil
    combat.Descriptors = originalDescriptors
    combat:Prepare()
end
do
    local originalDescriptors, range = combat.Descriptors, C_Spell.IsSpellInRange
    local descriptor = combat.records["CUSTOM:9005"].descriptor
    local group = { key = "raid", spell = descriptor.spell, members = {} }
    for index = 1, 40 do
        group.members[index] = { unit = "raid" .. index, guid = "raid" .. index,
            name = "Recipient " .. index .. " Longname", ids = { [9005] = true }, warning = 0 }
    end
    combat.Descriptors = function() return { group } end
    C_Spell.IsSpellInRange = function() return true end
    combat:Prepare()
    local raid = combat.records.raid
    equal(raid.tipColumns, 4, "forty recipients fit in four columns")
    equal(raid.tipHeight < 180, true, "raid tooltip fits in ten rows")
    equal(raid.tipWidth <= 500, true, "long names cannot push the tooltip past its width limit")
    SetCombat(true); combat:RefreshVisibility()
    for index = 1, 40 do Aura("raid" .. index, index ~= 40, 120) end
    local art = raid.rangeGates[40].missingArt
    art.chip:OnEnter()
    equal(raid.tooltip:IsShown(), true, "the reminder hover opens the raid tooltip")
    equal(Drawn(art.name), true, "a missing recipient fits in the last column and row")
    equal(Drawn(raid.rangeGates[39].missingArt.name), false, "healthy recipients are still masked in the grid")
    art.chip:OnLeave()
    equal(raid.tooltip:IsShown(), false, "leaving the reminder closes the tooltip")
    SetCombat(false)
    combat.Descriptors, C_Spell.IsSpellInRange = originalDescriptors, range
end
known = false; buffs.bookDirty = true; combat:Prepare()
equal(combat.count, 0, "another player's capabilities never authorize a buff the caster does not know")
Suite.db.missingBuffs = false; combat:Prepare()
for _, container in ipairs(containers) do equal(container.enabled, false, "disable stops native processing, including retired records") end

combat.pool, combat.records, combat.coverage, combat.durations, combat.auraIDs, combat.failed = {}, {}, {}, {}, {}, {}
combat.auraDurations, combat.metadataDirty = {}, nil
combat.frame, combat.origin, combat.count, combat.suspended, combat.failure = nil, nil, nil, nil, nil
combat.leadingIcons, combat.stride, combat.currentCount = nil, nil, nil
combat.soonUnavailable, combat.expiryFailure = nil, nil
Suite.db, Suite.pending = oldDB, oldPending
Suite.BuffReminders.combatSlots = oldCombatSlots
buffs.Roster, buffs.Auras, buffs.Spell, buffs.Learned = saved.roster, saved.auras, saved.spell, saved.learned
buffs.bookDirty, buffs.learned, buffs.learnedComplete = saved.bookDirty, saved.book, saved.complete
for _, name in ipairs(globals) do _G[name] = old[name] end
SetCombat(false)
