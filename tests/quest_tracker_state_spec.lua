local Suite, equal, Frame, SetCombat = ...
local state = Suite.QuestTrackerState
local saved = { db = Suite.db, char = WoWForeverSuiteCharDB, tracker = ObjectiveTrackerFrame,
    pending = Suite.pending, editor = EditModeManagerFrame, events = state.events, buttons = state.buttons }

Suite.db, Suite.pending, WoWForeverSuiteCharDB = Suite.InitializeDB(nil), {}, {}
state.events, state.buttons = nil, {}
SetCombat(false)

local function LeaveCombat()
    SetCombat(false)
    local pending = Suite.pending
    Suite.pending = {}
    for _, callback in pairs(pending) do callback() end
end

local function Tracker(collapsed)
    local tracker = Frame()
    tracker:Show()
    tracker.collapsed = collapsed
    tracker.IsForbidden = function(self) return self.forbidden or false end
    tracker.IsCollapsed = function(self)
        assert(not self.forbidden, "Suite must skip forbidden trackers")
        return self.collapsed
    end
    tracker.SetCollapsed = function()
        error("Suite must never call Blizzard's collapse setter")
    end
    tracker.Update = function()
        error("Suite must never request a native tracker layout")
    end

    local button = Frame()
    button:SetScript("OnClick", function()
        tracker.collapsed = not tracker.collapsed
    end)
    local hookScript = button.HookScript
    button.hooks = 0
    button.HookScript = function(self, event, callback)
        self.hooks = self.hooks + 1
        hookScript(self, event, callback)
    end
    tracker.Header = Frame()
    tracker.Header.MinimizeButton = button
    return tracker, button
end

local tracker, button = Tracker(false)
ObjectiveTrackerFrame = tracker
state:Apply()
equal(state.events, nil, "disabled persistence creates no controller")
equal(WoWForeverSuiteCharDB.questTrackerCollapsed, nil, "disabled persistence does not save")

Suite.db.questTrackerRemember = true
state:Apply()
equal(WoWForeverSuiteCharDB.questTrackerCollapsed, false, "first enable records the readable state")
button:OnClick()
equal(tracker.collapsed, true, "native minimize click still changes the tracker")
equal(WoWForeverSuiteCharDB.questTrackerCollapsed, true, "post-click observer records the native result")

-- A reload creates a new tracker, with the previous choice still in SavedVariables.
local oldButton = button
tracker, button = Tracker(false)
ObjectiveTrackerFrame = tracker
state:Apply()
state.events:OnEvent("PLAYER_ENTERING_WORLD")
state.events:OnEvent("ADDON_LOADED")
equal(tracker.collapsed, false, "reload and loading events leave the native state alone")
equal(WoWForeverSuiteCharDB.questTrackerCollapsed, true, "previous choice survives reload")
equal(button.hooks, 1, "only one click observer is attached")
equal(tracker:IsShown(), false, "saved minimize hides the body without changing native collapse")
equal(state.plus:IsShown(), true, "the restored plus remains accessible")
equal(state.plus.point[2], button, "plus follows the native control without moving the tracker")
tracker:Show(); tracker:OnShow()
equal(tracker:IsShown(), false, "native refresh keeps the saved compact view")
equal(state.plus:IsShown(), true, "native refresh preserves the expand control")
oldButton:OnClick()
equal(WoWForeverSuiteCharDB.questTrackerCollapsed, true, "replaced tracker clicks cannot write the choice")

state.plus:OnClick()
equal(tracker:IsShown(), true, "plus restores the actual tracker")
equal(state.plus:IsShown(), false, "expanding releases the sibling")
equal(WoWForeverSuiteCharDB.questTrackerCollapsed, false, "plus saves the expanded choice")
state.events:OnEvent("PLAYER_ENTERING_WORLD")
equal(tracker:IsShown(), true, "expanded choice survives world entry")
SetCombat(true)
button:OnClick()
button:OnClick()
equal(tracker.collapsed, false, "the native button still expands the tracker in combat")
equal(WoWForeverSuiteCharDB.questTrackerCollapsed, false, "combat click records the expanded choice")
LeaveCombat()

local editMode = true
EditModeManagerFrame = { IsEditModeActive = function() return editMode end }
button:OnClick()
equal(WoWForeverSuiteCharDB.questTrackerCollapsed, false, "Edit Mode does not change the saved choice")
editMode = false

local secret = { secret = true }
tracker.collapsed = secret
state:Refresh()
equal(tracker.collapsed, secret, "unreadable native state is left alone")
tracker.forbidden = true
button:OnClick()
state:Refresh()
equal(WoWForeverSuiteCharDB.questTrackerCollapsed, false, "forbidden tracker is never read or saved")

ObjectiveTrackerFrame = nil
state:Refresh()
tracker, button = Tracker(false)
ObjectiveTrackerFrame = tracker
SetCombat(true)
state.events:OnEvent("ADDON_LOADED")
equal(button.hooks, 0, "late tracker hook installation waits until combat ends")
LeaveCombat()
equal(button.hooks, 1, "deferred setup hooks the newly available button")
button:OnClick()
equal(WoWForeverSuiteCharDB.questTrackerCollapsed, true, "late tracker records native choice")

SetCombat(true)
state:Apply()
equal(type(Suite.pending.questTrackerState), "function", "applying in combat defers observer setup")
Suite.db.questTrackerRemember = false
state:Apply()
equal(Suite.pending.questTrackerState, nil, "disabling cancels deferred setup")
LeaveCombat()
button:OnClick()
equal(tracker.collapsed, false, "disabled observer leaves native click working")
equal(WoWForeverSuiteCharDB.questTrackerCollapsed, true, "disabled observer leaves saved choice alone")
Suite.db.questTrackerRemember = true
state:Apply()
equal(tracker:IsShown(), false, "re-enable respects saved minimize on a new character table")
SetCombat(true)
state.plus:OnClick()
equal(tracker:IsShown(), false, "a restored tracker cannot be forced open during combat")
LeaveCombat()
equal(tracker:IsShown(), true, "deferred restore runs after combat")
WoWForeverSuiteCharDB.questTrackerCollapsed = true
state:Refresh()
state.editing = true
state:Refresh()
equal(tracker:IsShown(), true, "Edit Mode releases the hidden tracker")
state.editing = nil
state:Refresh()
equal(state.plus:IsShown(), true, "leaving Edit Mode restores the compact view")
Suite.db.questTrackerRemember = false
state:Apply()
equal(tracker:IsShown(), true, "disabling restores the frame hidden by Suite")
equal(state.plus:IsShown(), false, "disabling removes the restored button")
state.plus, state.watched = nil, nil

Suite.db, Suite.pending, WoWForeverSuiteCharDB = saved.db, saved.pending, saved.char
ObjectiveTrackerFrame, EditModeManagerFrame = saved.tracker, saved.editor
state.events, state.buttons = saved.events, saved.buttons
