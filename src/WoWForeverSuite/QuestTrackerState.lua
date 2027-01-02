local _, Suite = ...
local State = { buttons = {} }
Suite.QuestTrackerState = State
table.insert(Suite.modules, State)

local function Boolean(value) return Suite.IsReadable(value) and type(value) == "boolean" end
local function Enabled() return Suite.db and Boolean(Suite.db.questTrackerRemember) and Suite.db.questTrackerRemember end
local function Character()
    local db = WoWForeverSuiteCharDB
    if Suite.IsReadable(db) and type(db) == "table" then return db end
end
local function Usable(frame)
    if not Suite.IsReadable(frame) or (type(frame) ~= "table" and type(frame) ~= "userdata") then return false end
    if type(frame.IsForbidden) == "function" then
        local forbidden = frame:IsForbidden()
        if not Boolean(forbidden) or forbidden then return false end
    end
    return true
end
local function Collapsed(frame)
    if not Usable(frame) or type(frame.IsCollapsed) ~= "function" then return end
    local value = frame:IsCollapsed()
    if Boolean(value) then return value end
end
local function Editing()
    local editor = EditModeManagerFrame
    if not Usable(editor) or type(editor.IsEditModeActive) ~= "function" then return false end
    local active = editor:IsEditModeActive()
    return Boolean(active) and active
end

-- Keep Blizzard's isCollapsed field and layout code untouched. Only hide
-- the whole tracker when its native state is expanded but the saved choice
-- is minimized. A sibling button remains reachable at the native anchor.
local function CreateExpand()
    local plus = CreateFrame("Button", nil, UIParent)
    plus:Hide()
    plus:SetSize(20, 22)
    local edge = plus:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints(plus)
    edge:SetColorTexture(0.41, 0.84, 0.75, 0.45)
    local face = plus:CreateTexture(nil, "BORDER")
    face:SetPoint("TOPLEFT", plus, "TOPLEFT", 1, -1)
    face:SetPoint("BOTTOMRIGHT", plus, "BOTTOMRIGHT", -1, 1)
    face:SetColorTexture(0.035, 0.065, 0.08, 0.95)
    for _, vertical in ipairs({ false, true }) do
        local mark = plus:CreateTexture(nil, "ARTWORK")
        mark:SetSize(vertical and 2 or 8, vertical and 8 or 2)
        mark:SetPoint("CENTER", plus, "CENTER", 0, 0)
        mark:SetColorTexture(0.41, 0.84, 0.75, 1)
    end
    plus:SetScript("OnEnter", function()
        face:SetColorTexture(0.07, 0.15, 0.15, 1)
    end)
    plus:SetScript("OnLeave", function()
        face:SetColorTexture(0.035, 0.065, 0.08, 0.95)
    end)
    plus:SetScript("OnClick", function()
        if not Enabled() or not State.hidden or State.hidden ~= ObjectiveTrackerFrame then return end
        local db = Character()
        if not db or Editing() or not Usable(State.hidden) then return end
        db.questTrackerCollapsed = false
        State:Refresh()
        if InCombatLockdown() then Suite.Print("Objectives will expand after combat.") end
    end)
    return plus
end

function State:Release()
    local tracker = self.hidden
    self.hidden = nil
    if self.plus then self.plus:Hide(); self.plus:ClearAllPoints() end
    if tracker and Usable(tracker) and tracker == ObjectiveTrackerFrame then
        local shown = tracker:IsShown()
        if Boolean(shown) and not shown then tracker:Show() end
    end
end

function State:Refresh()
    if InCombatLockdown() then
        Suite.AfterCombat("questTrackerState", function() self:Refresh() end)
        return
    end
    local tracker, db = ObjectiveTrackerFrame, Character()
    if not Enabled() or self.editing or Editing() or not db or not Usable(tracker) then
        self:Release()
        return
    end
    if self.hidden and self.hidden ~= tracker then self:Release() end
    local header = tracker.Header
    local button = Usable(header) and header.MinimizeButton
    if Usable(button) and type(button.HookScript) == "function" and not self.buttons[button] then
        -- Calling the native collapse setter can taint the layout for later combat updates.
        -- Observe Blizzard's own click without replaying it.
        button:HookScript("OnClick", function()
            if not Enabled() or tracker ~= ObjectiveTrackerFrame or Editing() then return end
            local character, current = Character(), Collapsed(tracker)
            if character and Boolean(current) then
                character.questTrackerCollapsed = current
                if self.hidden then self:Refresh() end
            end
        end)
        self.buttons[button] = true
    end
    local current = Collapsed(tracker)
    if not Boolean(current) then return end
    if not Boolean(db.questTrackerCollapsed) then db.questTrackerCollapsed = current end
    if not db.questTrackerCollapsed or current then
        if self.hidden then self:Release() end
        return
    end
    if not Usable(button) or not self.buttons[button] or type(tracker.HookScript) ~= "function" then return end
    if button.IsAnchoringRestricted then
        local restricted = button:IsAnchoringRestricted()
        if not Boolean(restricted) or restricted then return end
    end
    if self.watched ~= tracker then
        self.watched = tracker
        tracker:HookScript("OnShow", function()
            if Enabled() and tracker == ObjectiveTrackerFrame and not self.editing then
                if self.plus then self.plus:Hide() end
                self:Refresh()
            end
        end)
    end
    local shown = tracker:IsShown()
    if not Boolean(shown) or not shown then return end
    if not self.plus then self.plus = CreateExpand() end
    self.plus:ClearAllPoints()
    self.plus:SetPoint("CENTER", button, "CENTER", 0, 0)
    self.hidden = tracker
    tracker:Hide()
    self.plus:Show()
end

function State:Apply()
    Suite.pending.questTrackerState = nil
    if self.events then self.events:UnregisterAllEvents() end
    if not Enabled() then
        if self.hidden then Suite.AfterCombat("questTrackerState", function() self:Release() end) end
        return
    end
    Suite.AfterCombat("questTrackerState", function()
        if not Enabled() then return end
        if not self.editorHooked and EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
            self.editorHooked = true
            EventRegistry:RegisterCallback("EditMode.Enter", function()
                self.editing = true
                if self.hidden then self:Refresh() end
            end, self)
            EventRegistry:RegisterCallback("EditMode.Exit", function()
                self.editing = nil
                if Enabled() then self:Refresh() end
            end, self)
        end
        if not self.events then
            self.events = CreateFrame("Frame")
            self.events:SetScript("OnEvent", function() self:Refresh() end)
        end
        self.events:RegisterEvent("ADDON_LOADED")
        self.events:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:Refresh()
    end)
end
