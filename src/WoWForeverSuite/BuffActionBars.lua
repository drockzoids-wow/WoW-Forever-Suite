local _, Suite = ...
local Bars = { delegates = {}, active = {}, roots = {} }
Suite.BuffActionBars = Bars
table.insert(Suite.modules, Bars)

-- Both native hotkeys and mouse clicks dispatch through SecureActionButton.
-- Only delegate an unmodified left press. Keep the original action, binding,
-- drag handlers and right-click behavior. The driver handles lockdown itself.
local driver = "[combat][mod][vehicleui][overridebar][possessbar] action; click"

local function Available(button)
    if not Suite.IsReadable(button) or not button or not button.GetAttribute or not button.SetAttribute then return false end
    if not button.IsForbidden then return true end
    local forbidden = button:IsForbidden()
    return Suite.IsReadable(forbidden) and forbidden == false
end

local function Slot(button)
    local slot = button:CalculateAction()
    if Suite.IsReadable(slot) and type(slot) == "number" and slot > 0 and slot % 1 == 0 then return slot end
end

local function MacroRoot(slot, index, pressing)
    if type(GetMacroInfo) ~= "function" then return end
    local name
    if not index then
        local ok, label = pcall(C_ActionBar.GetActionText, slot)
        if not ok or not Suite.IsReadable(label) or type(label) ~= "string" or label == "" then return end
        Bars.indices = Bars.indices or Suite.Macros:BuffMacroIndices()
        name, index = label, Bars.indices[label]
    end
    if not index then return end
    local ok, actual, _, body = pcall(GetMacroInfo, index)
    if not ok or not Suite.IsReadable(actual) or type(actual) ~= "string" or (name and name ~= actual)
        or not Suite.IsReadable(body) or type(body) ~= "string" then return end
    local root, cancel = Suite.Macros:BuffMacro(body, Bars.names)
    if root then return root, cancel and "/cancelform\n" or nil end
    if Suite.db.autoRankHeals then return Suite.HealRanks:Macro(body, pressing) end
end

local function Root(slot, pressing)
    if not slot then return end
    local kind, id, subtype = GetActionInfo(slot)
    if not Suite.IsReadable(kind) or not Suite.IsReadable(id) or type(id) ~= "number" then return end
    if kind == "macro" then
        if not Suite.IsReadable(subtype) then return end
        if subtype == "spell" or subtype == "item" then return MacroRoot(slot, nil, pressing) end
        return MacroRoot(slot, id, pressing)
    end
    if kind ~= "spell" then return end
    -- #showtooltip can make a macro look like a spell.
    local macro = C_ActionBar.IsMacroActionWithShowTooltip(slot)
    if not Suite.IsReadable(macro) then return end
    if macro == true then return MacroRoot(slot, nil, pressing) end
    if macro == false then return Bars.roots[id] or Suite.HealRanks.slots[id] end
end

local function RankedMacroCast(prefix, id, unit)
    local name = Suite.Macros:BuffSpellName(id)
    local ok, rank = pcall(C_Spell and C_Spell.GetSpellSubtext, id)
    if name and ok and Suite.IsReadable(rank) and type(rank) == "string" and rank ~= ""
        and not rank:find("[%c|;()]") then
        return prefix .. "/cast [@" .. unit .. "] " .. name .. "(" .. rank .. ")"
    end
end

local function Prepare(button, mouse)
    if InCombatLockdown() then return end
    button:SetAttribute("type1", nil)
    if mouse ~= "LeftButton" then return end
    -- Re-read at the hardware event, including during the frame between a
    -- page/slot change and the next scan. Never reuse a previous recipient.
    local slot = Slot(button.sourceButton)
    if not slot then return end
    local cursor = GetCursorInfo()
    local id, unit, command
    local modified = IsModifierKeyDown()
    if Suite.IsReadable(cursor) and cursor == nil and Suite.IsReadable(modified) and not modified then
        local root, prefix, recipient = Root(slot, true)
        if type(root) == "table" then
            id, unit = Suite.HealRanks:Cast(root, recipient)
        elseif root and Suite.db.autoRankBuffs then
            id, unit = Suite.Macros:BuffCast(root)
        end
        if id and prefix then command, id = RankedMacroCast(prefix, id, unit), nil end
    end
    -- With no eligible recipient, the original macro handles its own
    -- fallback (including [@player]) and any form cancellation.
    button:SetAttribute("macrotext1", command)
    if command then
        button:SetAttribute("unit", nil)
        button:SetAttribute("type1", "macro")
    elseif id then
        button:SetAttribute("unit", unit)
        button:SetAttribute("spell1", id)
        button:SetAttribute("type1", "spell")
    else
        -- Preserve normal self-cast and spell targeting when no rank applies.
        button:SetAttribute("unit", nil)
        button:SetAttribute("action1", slot)
        button:SetAttribute("type1", "action")
    end
end

function Bars:Attach(source)
    if self.active[source] then return end
    local base, left, delegate = source:GetAttribute("type"), source:GetAttribute("type1"), source:GetAttribute("clickbutton1")
    if not Suite.IsReadable(base) or base ~= "action" or not Suite.IsReadable(left) or left ~= nil
        or not Suite.IsReadable(delegate) or delegate ~= nil then return end
    local button = self.delegates[source]
    if not button then
        button = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
        button.sourceButton = source
        button:RegisterForClicks("LeftButtonUp")
        button:SetAttribute("useOnKeyDown", false)
        button:SetScript("PreClick", Prepare)
        button:SetScript("PostClick", function(self)
            if not InCombatLockdown() then self:SetAttribute("type1", nil) end
        end)
        button:Hide()
        self.delegates[source] = button
    end
    source:SetAttribute("clickbutton1", button)
    RegisterAttributeDriver(source, "type1", driver)
    self.active[source] = button
end

function Bars:Detach(source)
    if not self.active[source] or not Available(source) then return end
    UnregisterAttributeDriver(source, "type1")
    local delegate = source:GetAttribute("clickbutton1")
    if Suite.IsReadable(delegate) and delegate == self.active[source] then source:SetAttribute("clickbutton1", nil) end
    local kind = source:GetAttribute("type1")
    if Suite.IsReadable(kind) and (kind == "click" or kind == "action") then source:SetAttribute("type1", nil) end
    self.active[source] = nil
end

function Bars:Refresh()
    if InCombatLockdown() or not (Suite.db.autoRankBuffs or Suite.db.autoRankHeals) then return end
    Suite.HealRanks:RefreshNames()
    self.names = {}
    for root in pairs(self.buffRoots) do
        local name = Suite.Macros:BuffSpellName(root)
        if name then self.names[name] = root end
    end
    Suite.ActionBars:VisitStandardButtons(function(source)
        if Available(source) and source.CalculateAction then
            if Root(Slot(source)) then self:Attach(source) else self:Detach(source) end
        end
    end)
end

function Bars:Apply()
    Suite.AfterCombat("buffActionBars", function()
        if self.events then self.events:UnregisterAllEvents() end
        if self.timer then self.timer:Cancel(); self.timer = nil end
        self.roots, self.buffRoots, self.indices = {}, {}, nil
        if not (Suite.db.autoRankBuffs or Suite.db.autoRankHeals) or not RegisterAttributeDriver or not UnregisterAttributeDriver
            or not GetActionInfo or not C_ActionBar or not C_ActionBar.IsMacroActionWithShowTooltip
            or not SecureCmdOptionParse or not IsModifierKeyDown or not GetCursorInfo then
            for source in pairs(self.active) do self:Detach(source) end
            return
        end
        local class = Suite.Macros:PlayerClass()
        Suite.HealRanks:Build(class)
        for _, recipe in ipairs(Suite.Macros.recipes) do
            if Suite.db.autoRankBuffs and recipe.click and recipe.class == class then
                self.buffRoots[recipe.spell] = true
                local ids = {}
                Suite.MissingBuffs:AddRankIDs(ids, recipe.spell)
                for id in pairs(ids) do self.roots[id] = recipe.spell end
            end
        end
        if not self.events then
            self.events = CreateFrame("Frame")
            self.events:SetScript("OnEvent", function(_, event)
                if event == "UPDATE_MACROS" then self.indices = nil end
                if self.timer or InCombatLockdown() then return end
                self.timer = C_Timer.NewTimer(0, function() self.timer = nil; self:Refresh() end)
            end)
        end
        for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "ACTIONBAR_SLOT_CHANGED",
            "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "UPDATE_SHAPESHIFT_FORM", "SPELLS_CHANGED", "UPDATE_MACROS" }) do
            self.events:RegisterEvent(event)
        end
        self:Refresh()
    end)
end

-- Slot upgrades persist in the client's bar layout and are independent of
-- click routing. Never pick up the existing action or clear a user's drag.
local Upgrades = {}
Suite.BuffSlotUpgrades = Upgrades
table.insert(Suite.modules, Upgrades)

local function EmptyCursor()
    local kind = GetCursorInfo()
    return Suite.IsReadable(kind) and kind == nil
end

local function DirectSpell(slot, expected)
    local kind, id = GetActionInfo(slot)
    if not Suite.IsReadable(kind) or kind ~= "spell" or not Suite.IsReadable(id) or id ~= expected then return false end
    local macro = C_ActionBar.IsMacroActionWithShowTooltip(slot)
    return Suite.IsReadable(macro) and macro == false
end

local function CursorSpell()
    local kind, _, _, id = GetCursorInfo()
    if Suite.IsReadable(kind) and kind == "spell" and Suite.IsReadable(id) then return id end
end

local function UpgradeSlot(slot, old, best)
    if not DirectSpell(slot, old) then return true end
    if InCombatLockdown() or not EmptyCursor() then return false end
    local picked = pcall(C_Spell.PickupSpell, best)
    if not picked or CursorSpell() ~= best or InCombatLockdown() then return false end
    -- Pickup can trigger other addons. Recheck the destination before
    -- placing, then release only our pickup or the displaced lower rank.
    local placed = DirectSpell(slot, old) and pcall(PlaceAction, slot)
    local held = CursorSpell()
    if not InCombatLockdown() and (held == best or held == old) then ClearCursor() end
    return placed and DirectSpell(slot, best)
end

function Upgrades:Scan()
    if not self.enabled or not Suite.db.upgradeBuffSlots then return end
    if InCombatLockdown() or not EmptyCursor() then self.waiting = true; return end
    self.waiting = nil
    local ranks, series = Suite.MissingBuffs:RankIndex()
    for root, previous in pairs(self.known) do
        local best = Suite.Macros:HighestBuffRank(root)
        if best and best ~= previous then
            for id in pairs(series[ranks[best].series]) do
                if ranks[id].rank and ranks[id].rank < ranks[best].rank then
                    local ok, slots = pcall(C_ActionBar.FindSpellActionButtons, id, Enum.ActionBarSet.Mkb)
                    if ok and Suite.IsReadable(slots) and type(slots) == "table" then
                        for _, slot in ipairs(slots) do
                            if Suite.IsReadable(slot) and type(slot) == "number" and slot > 0 and slot % 1 == 0
                                and not UpgradeSlot(slot, id, best) then
                                Suite.Print("Couldn't upgrade a buff button. Check its rank on your action bar.")
                                return
                            end
                        end
                    end
                end
            end
            self.known[root] = best
        end
    end
end

function Upgrades:Queue()
    if self.timer then return end
    self.timer = C_Timer.NewTimer(0, function() self.timer = nil; self:Scan() end)
end

function Upgrades:Apply()
    Suite.AfterCombat("buffSlotUpgrades", function()
        if not Suite.db.upgradeBuffSlots then
            if self.timer then self.timer:Cancel(); self.timer = nil end
            if self.events then self.events:UnregisterAllEvents() end
            self.enabled, self.waiting, self.known = nil, nil, nil
            return
        end
        if self.enabled then return end
        if not (C_ActionBar and C_ActionBar.FindSpellActionButtons and C_ActionBar.IsMacroActionWithShowTooltip
            and Enum and Enum.ActionBarSet and Enum.ActionBarSet.Mkb and C_Spell and C_Spell.PickupSpell
            and GetActionInfo and GetCursorInfo and PlaceAction and ClearCursor) then
            Suite.Print("Buff button upgrades are unavailable on this client.")
            return
        end
        self.enabled, self.known = true, {}
        local class = Suite.Macros:PlayerClass()
        for _, recipe in ipairs(Suite.Macros.recipes) do
            if recipe.click and recipe.class == class then self.known[recipe.spell] = false end
        end
        self.events = self.events or CreateFrame("Frame")
        self.events:SetScript("OnEvent", function(_, event)
            if event == "CURSOR_CHANGED" or event == "PLAYER_REGEN_ENABLED" then
                if not self.waiting then return end
            end
            self:Queue()
        end)
        for _, event in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "CURSOR_CHANGED", "PLAYER_REGEN_ENABLED" }) do
            self.events:RegisterEvent(event)
        end
        self:Queue()
    end)
end
