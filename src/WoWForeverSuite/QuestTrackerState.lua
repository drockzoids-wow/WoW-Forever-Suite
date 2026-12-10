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

function State:Refresh()
    if not Enabled() then return end
    if InCombatLockdown() then
        Suite.AfterCombat("questTrackerState", function() self:Refresh() end)
        return
    end
    local tracker, db = ObjectiveTrackerFrame, Character()
    if not db or not Usable(tracker) then return end
    local header = tracker.Header
    local button = Usable(header) and header.MinimizeButton
    if Usable(button) and type(button.HookScript) == "function" and not self.buttons[button] then
        -- Calling the native collapse setter can taint the layout for later combat updates.
        -- Only record the result of Blizzard's own click handler.
        button:HookScript("OnClick", function()
            if not Enabled() or tracker ~= ObjectiveTrackerFrame or Editing() then return end
            local character, current = Character(), Collapsed(tracker)
            if character and Boolean(current) then
                character.questTrackerCollapsed = current
            end
        end)
        self.buttons[button] = true
    end
    if not Boolean(db.questTrackerCollapsed) and not Editing() then
        local current = Collapsed(tracker)
        if Boolean(current) then db.questTrackerCollapsed = current end
    end
end

function State:Apply()
    Suite.pending.questTrackerState = nil
    if self.events then self.events:UnregisterAllEvents() end
    if not Enabled() then return end
    Suite.AfterCombat("questTrackerState", function()
        if not Enabled() then return end
        if not self.events then
            self.events = CreateFrame("Frame")
            self.events:SetScript("OnEvent", function() self:Refresh() end)
        end
        self.events:RegisterEvent("ADDON_LOADED")
        self.events:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:Refresh()
    end)
end
