local Suite, equal = ...
-- Test the optional test-build file in isolation, without changing real CVars.
if not Suite.TestDiagnostics then return end -- Release preparation removes the temporary file.
local oldCVar, oldCreate = C_CVar, CreateFrame
local oldSecure, oldBank, oldContainer, oldTime = issecurevariable, BankFrame, C_Container, GetServerTime
local oldTrace, oldStack = WoWForeverSuiteTestDiagnosticsDB, debugstack
issecurevariable = nil -- Keep the logging tests independent of the optional trace.
local value, writes, messages, frame = "0", 0, {}, nil
local fake = { IsReadable = Suite.IsReadable, Print = function(message) messages[#messages + 1] = message end }
local function Load()
    CreateFrame = function()
        frame = {
            RegisterEvent = function(self, event) self.event = event end,
            SetScript = function(self, _, callback) self.callback = callback end,
            UnregisterAllEvents = function(self) self.event = nil end,
        }
        return frame
    end
    assert(loadfile("src/WoWForeverSuite/TestDiagnostics.lua"))("WoWForeverSuite", fake)
end
C_CVar = {
    SetCVar = function(name, setting)
        equal(name, "taintLog", "test startup writes only taint logging")
        equal(setting, "2", "test startup requests verbose taint logging")
        writes = writes + 1; value = setting
    end,
    GetCVar = function() return value end,
}
Load()
equal(value, "2", "logging starts during file loading before login")
equal(writes, 1, "startup performs one immediate write")
equal(#messages, 0, "file loading does not announce an unconfirmed login state")
equal(frame.event, "PLAYER_LOGIN", "test diagnostics rechecks at login")
value = "0"; frame.callback()
equal(value, "2", "login restores requested logging after an earlier change")
equal(messages[1], "Test build: taint logging is active (level 2).", "login announces verified logging")
equal(frame.event, nil, "login listener stops without polling")
value = "0"; Load()
equal(value, "2", "reloading the addon re-enables logging")
C_CVar.SetCVar = function() error("unavailable") end
equal(fake.TestDiagnostics:EnableTaintLogging(), false, "rejected setter cannot interrupt startup")
C_CVar.SetCVar = function() end
C_CVar.GetCVar = function() return "0" end
equal(fake.TestDiagnostics:EnableTaintLogging(), false, "unchanged readback is not reported as enabled")
C_CVar.GetCVar = function() return { secret = true } end
equal(fake.TestDiagnostics:EnableTaintLogging(), false, "restricted readback is not compared")
C_CVar.GetCVar = function() error("unavailable") end
equal(fake.TestDiagnostics:EnableTaintLogging(), false, "failed readback cannot interrupt startup")
C_CVar = nil
Load(); frame.callback()
equal(messages[#messages], "Test build: taint logging could not be enabled. Run /console taintLog 2 manually.", "missing capabilities give a manual fallback")

local panel = {}
local tainted = false
BankFrame, C_Container = { BankPanel = panel }, {}
GetServerTime = function() return 200 end
issecurevariable = function(owner, key)
    if owner == panel and key == "bankType" and tainted then return false, "WoWForeverSuite" end
    return true
end
WoWForeverSuiteTestDiagnosticsDB = nil
Load()
fake.TestDiagnostics:StartBankTrace()
frame.callback(frame, "BANKFRAME_OPENED")
frame.callback(frame, "BANKFRAME_CLOSED")
equal(WoWForeverSuiteTestDiagnosticsDB, nil, "ordinary bank actions only keep the trace in memory")
tainted = true
frame.callback(frame, "BAG_OPEN")
for _ = 1, 30 do
    frame.callback(frame, "BAG_CLOSED")
    frame.callback(frame, "BAG_OPEN")
end
frame.callback(frame, "ADDON_ACTION_FORBIDDEN", "WoWForeverSuite", "PurchaseBankTab()")
equal(WoWForeverSuiteTestDiagnosticsDB, nil, "unrelated blocked actions leave the diagnostic untouched")
frame.callback(frame, "ADDON_ACTION_BLOCKED", "AnotherAddon", "UseContainerItem()")
equal(WoWForeverSuiteTestDiagnosticsDB, nil, "other addons' bag blocks do not replace the diagnostic")
frame.callback(frame, "ADDON_ACTION_FORBIDDEN", "WoWForeverSuite", "UseContainerItem()")
local captured = WoWForeverSuiteTestDiagnosticsDB
equal(#captured.events, 24, "only the latest event observations are kept")
equal(captured.events[#captured.events].reason, "ADDON_ACTION_FORBIDDEN", "the trace ends at the blocked bag click")
equal(captured.firstTaint.field, "bankType", "the first detected field is preserved beyond the recent history")
equal(captured.firstTaint.previous.reason, "BANKFRAME_CLOSED", "the trace preserves the preceding clean observation")
equal(captured.firstTaint.observed.reason, "BAG_OPEN", "the trace identifies when the change was first observed")
equal(captured.firstTaint.observed.bankType, "tainted: WoWForeverSuite", "the first tainted field retains its attribution")
frame.callback(frame, "ADDON_ACTION_FORBIDDEN", "WoWForeverSuite", "UseContainerItem()")
equal(WoWForeverSuiteTestDiagnosticsDB, captured, "later blocked clicks retain the first capture in the session")
WoWForeverSuiteTestDiagnosticsDB = nil
Load()
fake.TestDiagnostics:StartBankTrace()
debugstack = function() return "[C]: in function 'PurchaseBankTab'" end
frame.callback(frame, "ADDON_ACTION_FORBIDDEN", "WoWForeverSuite", "UNKNOWN()")
equal(WoWForeverSuiteTestDiagnosticsDB, nil, "an unnamed block outside the bag click is ignored")
debugstack = function() return { secret = true } end
frame.callback(frame, "ADDON_ACTION_FORBIDDEN", "WoWForeverSuite", "UNKNOWN()")
equal(WoWForeverSuiteTestDiagnosticsDB, nil, "a restricted stack does not produce a capture")
debugstack = function()
    return "[C]: in function 'UseContainerItem'\n[C]: in function 'ContainerFrameItemButton_OnClick'\n"
end
frame.callback(frame, "ADDON_ACTION_FORBIDDEN", "WoWForeverSuite", "UNKNOWN()")
captured = WoWForeverSuiteTestDiagnosticsDB
equal(captured and captured.action, "UNKNOWN()", "an unnamed native bag block still saves a trace")
equal(captured and captured.stack, nil, "the diagnostic does not retain the raw stack")
issecurevariable, BankFrame, C_Container, GetServerTime = oldSecure, oldBank, oldContainer, oldTime
WoWForeverSuiteTestDiagnosticsDB, debugstack = oldTrace, oldStack
C_CVar, CreateFrame = oldCVar, oldCreate
