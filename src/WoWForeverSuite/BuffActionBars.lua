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

local function Root(slot)
    if not slot then return end
    local kind, id = GetActionInfo(slot)
    if not Suite.IsReadable(kind) or kind ~= "spell" or not Suite.IsReadable(id) or type(id) ~= "number" then return end
    -- #showtooltip can make a macro look like a spell.
    local macro = C_ActionBar.IsMacroActionWithShowTooltip(slot)
    if Suite.IsReadable(macro) and macro == false then return Bars.roots[id] end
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
    local root = Suite.db.autoRankBuffs and Suite.IsReadable(cursor) and cursor == nil and Root(slot)
    local id, unit
    local modified = IsModifierKeyDown()
    if root and Suite.IsReadable(modified) and not modified then id, unit = Suite.Macros:BuffCast(root) end
    if id then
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
    if InCombatLockdown() or not Suite.db.autoRankBuffs then return end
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
        self.roots = {}
        if not Suite.db.autoRankBuffs or not RegisterAttributeDriver or not UnregisterAttributeDriver
            or not GetActionInfo or not C_ActionBar or not C_ActionBar.IsMacroActionWithShowTooltip
            or not SecureCmdOptionParse or not IsModifierKeyDown or not GetCursorInfo then
            for source in pairs(self.active) do self:Detach(source) end
            return
        end
        local class = Suite.Macros:PlayerClass()
        for _, recipe in ipairs(Suite.Macros.recipes) do
            if recipe.click and recipe.class == class then
                local ids = {}
                Suite.MissingBuffs:AddRankIDs(ids, recipe.spell)
                for id in pairs(ids) do self.roots[id] = recipe.spell end
            end
        end
        if not self.events then
            self.events = CreateFrame("Frame")
            self.events:SetScript("OnEvent", function()
                if self.timer or InCombatLockdown() then return end
                self.timer = C_Timer.NewTimer(0, function() self.timer = nil; self:Refresh() end)
            end)
        end
        for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "ACTIONBAR_SLOT_CHANGED",
            "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "UPDATE_SHAPESHIFT_FORM", "SPELLS_CHANGED" }) do
            self.events:RegisterEvent(event)
        end
        self:Refresh()
    end)
end
