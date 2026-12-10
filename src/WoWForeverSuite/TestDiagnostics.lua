-- LOCAL TEST BUILD ONLY. Remove this file and its TOC entries and SavedVariable before release.
-- scripts/check-release.cjs blocks packaging/publication while it is present.
local addonName, Suite = ...
local Diagnostics = {}
Suite.TestDiagnostics = Diagnostics

function Diagnostics:EnableTaintLogging()
    if not C_CVar or type(C_CVar.SetCVar) ~= "function" or type(C_CVar.GetCVar) ~= "function" then return false end
    local written = pcall(C_CVar.SetCVar, "taintLog", "2")
    if not written then return false end
    local ok, value = pcall(C_CVar.GetCVar, "taintLog")
    return ok and Suite.IsReadable(value) and value == "2"
end

local function Read(value, kind)
    return Suite.IsReadable(value) and type(value) == kind
end

local function FieldState(owner, key)
    if not Read(owner, "table") then return "unavailable" end
    local ok, secure, source = pcall(issecurevariable, owner, key)
    if not ok or not Read(secure, "boolean") then return "unavailable" end
    if secure then return "secure" end
    if Read(source, "string") and #source <= 80 and source:match("^[%w_!%-]+$") then return "tainted: " .. source end
    return "tainted"
end

local function IsBlockedBagClick(action)
    if not Read(action, "string") then return false end
    if action == "UseContainerItem" or action == "UseContainerItem()" then return true end
    if action ~= "UNKNOWN()" and action ~= "UNKNOWN" then return false end
    if type(debugstack) ~= "function" then return false end

    -- Forever may report UNKNOWN() even when the native bag handler appears on the stack.
    -- Match the click without saving the stack or any locals.
    local ok, stack = pcall(debugstack, 1, 24, 0)
    return ok and Read(stack, "string")
        and stack:find("in function 'UseContainerItem'", 1, true) ~= nil
        and stack:find("in function 'ContainerFrameItemButton_OnClick'", 1, true) ~= nil
end

local bankFields = { "bankType", "bankPanel", "bankGetter", "panelGetter", "bagUse" }
local function NoteBankEvent(reason)
    if Diagnostics.recordedBankFailure then return end
    local bank = Read(BankFrame, "table") and BankFrame or nil
    local panel = bank and bank.BankPanel
    local sample = {
        reason = reason,
        bankType = FieldState(panel, "bankType"),
        bankPanel = FieldState(bank, "BankPanel"),
        bankGetter = FieldState(bank, "GetActiveBankType"),
        panelGetter = FieldState(panel, "GetActiveBankType"),
        bagUse = FieldState(C_Container, "UseContainerItem"),
    }
    local ok, at = pcall(GetServerTime)
    if ok and Read(at, "number") then sample.at = at end

    local history = Diagnostics.bankEvents
    local previous = history[#history]
    local changed = not previous or previous.reason ~= reason
    for _, field in ipairs(bankFields) do
        if previous and previous[field] ~= sample[field] then changed = true end
        if not Diagnostics.firstBankTaint and sample[field]:sub(1, 7) == "tainted" then
            Diagnostics.firstBankTaint = { field = field, previous = previous, observed = sample }
        end
    end
    if changed then
        history[#history + 1] = sample
        if #history > 24 then table.remove(history, 1) end
    end
end

function Diagnostics:StartBankTrace()
    if type(issecurevariable) ~= "function" then return end
    self.bankEvents = {}
    local frame = CreateFrame("Frame")
    for _, event in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "BAG_OPEN", "BAG_CLOSED", "WORLD_MAP_OPEN",
        "PLAYER_ENTERING_WORLD", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
        pcall(frame.RegisterEvent, frame, event)
    end
    frame:SetScript("OnEvent", function(_, event, addon, action)
        if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
            if self.recordedBankFailure or not Read(addon, "string") or addon ~= addonName
                or not IsBlockedBagClick(action) then return end
            NoteBankEvent(event)
            self.recordedBankFailure = true
            local history = {}
            for index, sample in ipairs(self.bankEvents) do history[index] = sample end
            WoWForeverSuiteTestDiagnosticsDB = { events = history, firstTaint = self.firstBankTaint, action = action }
            frame:UnregisterAllEvents()
            return
        end
        NoteBankEvent(event)
    end)
    if Suite.OfflineBank and type(Suite.OfflineBank.Toggle) == "function" and type(hooksecurefunc) == "function" then
        hooksecurefunc(Suite.OfflineBank, "Toggle", function() NoteBankEvent("Suite bank toggle") end)
    end
    NoteBankEvent("Login")
end

-- Start before the remaining Suite files load, including on /reload.
Diagnostics:EnableTaintLogging()
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
    -- Reassert at login and report the actual readback instead of assuming success.
    if Diagnostics:EnableTaintLogging() then
        Suite.Print("Test build: taint logging is active (level 2).")
    else
        Suite.Print("Test build: taint logging could not be enabled. Run /console taintLog 2 manually.")
    end
    events:UnregisterAllEvents()
    Diagnostics:StartBankTrace()
end)
