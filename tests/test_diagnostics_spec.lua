local Suite, equal = ...
-- Test the optional test-build file in isolation, without changing real CVars.
if not Suite.TestDiagnostics then return end -- Release preparation removes the temporary file.
local oldCVar, oldCreate = C_CVar, CreateFrame
local oldSecure, oldBank, oldContainer, oldTime = issecurevariable, BankFrame, C_Container, GetServerTime
local oldTrace, oldStack = WoWForeverSuiteTestDiagnosticsDB, debugstack
local oldMemoryCommand = SlashCmdList.WOWFOREVERSUITEMEMORY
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
local oldTimers, pending = C_Timer, {}
C_Timer = { After = function(_, callback) pending[#pending + 1] = callback end }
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

pending = {}
tainted = false
local oldCombined = ContainerFrameCombinedBags
ContainerFrameCombinedBags = { IsShown = function() return tainted end }
BankFrame.TabIDToBankType = { [1] = 0 }
Load()
fake.TestDiagnostics:StartBankTrace()
frame.callback(frame, "BANKFRAME_OPENED")
frame.callback(frame, "BANKFRAME_CLOSED")
frame.callback(frame, "BANKFRAME_OPENED")
tainted = true
pending[1]()
equal(#fake.TestDiagnostics.bankEvents, 4, "an old visit cannot sample a reopened bank")
pending[2]()
local opening = WoWForeverSuiteTestDiagnosticsDB.taintedOpening
equal(opening.before.bankType, "secure", "retain opening state before any forbidden action")
equal(opening.after.bankType, "tainted: WoWForeverSuite", "capture a transition without requiring a blocked click")
equal(opening.after.bagItems, "secure", "check the native item table without reading its contents")
equal(WoWForeverSuiteTestDiagnosticsDB.action, "UNKNOWN()", "opening samples preserve the prior failure")
frame.callback(frame, "BANKFRAME_CLOSED")
frame.callback(frame, "BAG_UPDATE_DELAYED")
frame.callback(frame, "AUCTION_HOUSE_SHOW")
frame.callback(frame, "ADDON_ACTION_FORBIDDEN", "WoWForeverSuite", "UseContainerItem()")
captured = WoWForeverSuiteTestDiagnosticsDB
equal(captured.firstTaint.observed.reason, "After bank open", "the trace distinguishes opening taint from closing taint")
equal(captured.firstTaint.previous.combinedShown, false, "the initial closed bag state survives capture")
equal(captured.firstTaint.observed.combinedShown, true, "the trace records bags opening with the bank")
equal(captured.firstTaint.observed.defaultTab, "secure", "the default bank tab is checked separately")
equal(captured.firstTaint.observed.currentPage, "secure", "the next native write is sampled independently")
ContainerFrameCombinedBags = oldCombined
equal(captured.events[5].reason, "After bank open", "a deferred sample follows native bank initialization")
equal(captured.events[7].reason, "AUCTION_HOUSE_SHOW", "auction context survives without unrelated inventory updates")
C_Timer = oldTimers

local oldAddOns, oldGC, oldGCInfo, oldCombat = C_AddOns, collectgarbage, gcinfo, InCombatLockdown
local oldUpdateMemory, oldGetMemory = UpdateAddOnMemoryUsage, GetAddOnMemoryUsage
local heap, reported, updates, combat = 1000, 1024, 0, false
C_AddOns = {
    UpdateAddOnMemoryUsage = function() updates = updates + 1 end,
    GetAddOnMemoryUsage = function(name)
        equal(name, "WoWForeverSuite", "memory sample uses the loaded addon name")
        return reported
    end,
}
collectgarbage = function(mode)
    equal(mode, "count", "memory capture only reads the Lua heap")
    return heap
end
InCombatLockdown = function() return combat end
local pin = {}
fake.WorldMap = { pins = {}, Prepare = function() heap = heap + 30 end }
fake.Items = { buttons = {}, Update = function(_, item)
    heap = heap + 15
    return nil, item, nil
end }
fake.WorldMap.Render = function(self, item)
    heap = heap + 25
    self.pins[pin] = { textures = { true }, coverTextures = { true }, outlines = { true, true } }
    self:Prepare()
    return fake.Items:Update(item)
end
local render, update = fake.WorldMap.Render, fake.Items.Update
local memory = SlashCmdList.WOWFOREVERSUITEMEMORY
local function OutputContains(part)
    for _, message in ipairs(messages) do if message:find(part, 1, true) then return true end end
    return false
end
combat = true; memory("map")
equal(fake.WorldMap.Render, render, "a combat start leaves the original method in place")
combat = false; memory("  MAP ")
equal(fake.WorldMap.Render == render, false, "capture instruments the selected Suite methods on demand")
memory("bags")
equal(updates, 1, "an overlapping request leaves the active baseline in place")
local function VerifyReturns(...)
    equal(select("#", ...), 3, "profiling preserves all return positions")
    equal(select(1, ...), nil, "profiling preserves a leading nil")
    equal(select(2, ...), pin, "profiling returns opaque call results directly")
end
VerifyReturns(fake.WorldMap:Render(pin))
reported = 4096; memory("stop")
equal(updates, 2, "refresh the addon counter only at capture boundaries")
equal(fake.WorldMap.Render, render, "stop restores the original map method")
equal(fake.Items.Update, update, "stop restores the original item method")
equal(OutputContains("Memory map · 1.00 → 4.00 MiB (+3.00 MiB)"), true, "capture labels the overall jump")
equal(OutputContains("map outlines +2 · map tiles and covers +2 · item-level labels +0"), true, "capture reports widget changes")
equal(OutputContains("WorldMap · +55.0 KiB heap (2/2 sampled) · Render 1, Prepare 1"), true, "nested map and item spans are only attributed once")
equal(OutputContains("Items · +15.0 KiB heap (1/1 sampled) · Update 1"), true, "cross-module work appears under its own module")
memory("idle"); memory("cancel")
equal(updates, 3, "cancel does not take a final memory sample")
equal(fake.Items.Update, update, "cancel restores profiled methods")

C_AddOns, UpdateAddOnMemoryUsage, GetAddOnMemoryUsage = nil, nil, nil
collectgarbage = function() error("restricted") end
gcinfo = function() return { secret = true } end
memory("character")
VerifyReturns(fake.WorldMap:Render(pin))
memory("stop")
equal(OutputContains("Memory character · Suite memory counter unavailable"), true, "missing addon counter is reported instead of a false zero")
equal(OutputContains("Items · heap unavailable · Update 1"), true, "method counts survive an unreadable heap counter")

local oldClock, oldTimer, oldMap, oldBuild = GetTime, C_Timer, WorldMapFrame, GetBuildInfo
local now, ticker, watcher = 100, nil, nil
GetTime = function() return now end
GetBuildInfo = function() return "1.60.1", "71346", "", 16001 end
WorldMapFrame = { IsVisible = function() return true end }
UpdateAddOnMemoryUsage = function() updates = updates + 1 end
GetAddOnMemoryUsage = function() return reported end
C_Timer = { NewTicker = function(interval, callback)
    equal(interval, 5, "background capture uses a five second timer")
    ticker = { callback = callback, Cancel = function(self) self.canceled = true end }
    return ticker
end }
CreateFrame = function()
    watcher = { events = {},
        RegisterEvent = function(self, event) self.events[event] = true end,
        SetScript = function(self, _, callback) self.callback = callback end,
        UnregisterAllEvents = function(self) self.events = {} end,
    }
    return watcher
end
local bankEvents = captured.events
local priorTaxi = UnitOnTaxi
UnitOnTaxi = function() return false end
memory("watch")
local watchLog = WoWForeverSuiteTestDiagnosticsDB.memoryWatch
equal(fake.WorldMap.Render, render, "background watch leaves module methods in place")
equal(WoWForeverSuiteTestDiagnosticsDB.events, bankEvents, "background watch preserves bank diagnostics")
equal(watchLog.status, "running", "background capture starts explicitly")
equal(watchLog.build, "71346", "watch records the client build")
equal(watchLog.interface, 16001, "watch records the client interface")
equal(watchLog.samples[1].suiteKiB, 4096, "watch starts with an immediate baseline")
equal(watchLog.samples[1].map, true, "watch captures window visibility")
equal(watchLog.samples[1].onTaxi, false, "watch distinguishes grounded from unknown")
UnitOnTaxi = function() return true end
memory("watch")
equal(WoWForeverSuiteTestDiagnosticsDB.memoryWatch, watchLog, "repeat start leaves the ongoing capture intact")
watcher.callback(watcher, "ITEM_DATA_LOAD_RESULT", 12345)
watcher.callback(watcher, "ITEM_DATA_LOAD_RESULT", 67890)
now, reported = 105, 8192
ticker.callback()
equal(watchLog.samples[2].seconds, 5, "samples use time since the baseline")
equal(watchLog.samples[2].onTaxi, true, "watch identifies flight samples")
UnitOnTaxi = function() return { secret = true } end
equal(watchLog.samples[2].events.ITEM_DATA_LOAD_RESULT, 2, "watch counts item data events without storing arguments")
equal(watchLog.samples[2].events[12345], nil, "item IDs are excluded from the recorded event counts")
equal(watchLog.riseKiB, 4096, "watch bookmarks the largest positive jump")
equal(watchLog.riseSample, 2, "jump bookmark points to its context row")
now, reported = 110, 9216
ticker.callback()
equal(watchLog.samples[3].events, nil, "event counts reset between samples")
equal(watchLog.samples[3].onTaxi, nil, "watch omits unreadable taxi state")
UnitOnTaxi = priorTaxi
equal(watchLog.peakSample, 3, "watch bookmarks the peak independently of the largest jump")
for index = 3, 720 do
    now = 100 + 5 * index
    ticker.callback()
end
equal(watchLog.status, "complete", "the watch stops automatically at one hour")
equal(#watchLog.samples, 721, "hourly log has a bounded number of samples including baseline")
equal(ticker.canceled, true, "completion cancels the timer")
equal(next(watcher.events), nil, "completion unregisters listeners")
ticker.callback()
equal(#watchLog.samples, 721, "late timer callback cannot extend a finished log")
memory("watch"); memory("watch stop")
equal(WoWForeverSuiteTestDiagnosticsDB.memoryWatch.status, "stopped", "manual stop leaves a saved record")
memory("watch"); watcher.callback(watcher, "PLAYER_LOGOUT")
equal(WoWForeverSuiteTestDiagnosticsDB.memoryWatch.status, "logout", "reload or logout finalizes a partial session")
equal(WoWForeverSuiteTestDiagnosticsDB.events, bankEvents, "watch lifecycle retains the existing bank report")
combat = true
memory("profile")
equal(fake.WorldMap.Render, render, "profiling cannot start in combat")
combat = false
memory("profile")
local unavailable = WoWForeverSuiteTestDiagnosticsDB.memoryWatch
VerifyReturns(fake.WorldMap:Render(pin))
memory("watch stop")
equal(unavailable.samples[2].modules.Items[1], 1, "count calls even without heap access")
equal(unavailable.samples[2].modules.Items[3], nil, "unknown heap changes are omitted")
equal(fake.WorldMap.Render, render, "manual stop removes wrappers")
collectgarbage = function() return heap end
local oldGroupCount, oldInstance = GetNumGroupMembers, IsInInstance
GetNumGroupMembers = function() assert(not combat); return 5 end
IsInInstance = function() assert(not combat); return true, "party" end
memory("profile")
local profile = WoWForeverSuiteTestDiagnosticsDB.memoryWatch
equal(profile.profilerRevision, 19, "saved profile identifies the new instrumentation")
equal(profile.samples[1].groupSize, 5, "public party size saved")
equal(profile.samples[1].instanceType, "dungeon", "instance context contains only the category")
fake.CountItemLoad("Inventory", false)
fake.CountItemLoad("Camping", true)
equal(profile.activity.peace.loadIgnored_Inventory, 1, "ignored callbacks counted independently")
equal(profile.activity.peace.loadHandled_Camping, 1, "relevant callbacks retain module attribution")
equal(profile.samples[1].sizes.itemButtons, 0, "initial pool counts are saved without widget identities")
equal(profile.lowsKiB[1], profile.samples[1].suiteKiB, "first interval includes the baseline")
equal(type(profile.samples[1].sizes.itemOwners), "table", "item ownership totals exclude identities")
equal(profile.samples[1].sizes.profilerSamples, 1, "profiler reports the baseline sample")
local baselineCost = profile.sampleEstimateKiB
local wrapped = fake.Items.Update
watcher.callback(watcher, "PLAYER_ENTERING_WORLD")
fake.CountDeferred("meterLayout", "queue")
fake.CountDeferred("unitFrames", "replace")
equal(profile.activity.peace.replace_unitFrames, 1, "previously unclassified work has fixed counters")
fake.CountDeferred("private-key", "replace")
fake.CountDeferred({}, "run")
equal(profile.activity.peace.queue_Meters, 1, "deferred operations use fixed groups")
equal(profile.activity.peace.replace_Other, 1, "unknown deferred keys stay anonymous")
equal(profile.activity.peace.run_Widget, 1, "widget identities never enter the log")
equal(profile.samples[1].sizes.meterRows, 0, "missing optional pools are safe")
fake.CountActivity("meterRead")
fake.CountWork("itemDuplicates")
fake.CountWork("itemDuplicates", 3)
fake.CountWork("inventoryScans")
fake.CountWork("inventoryScans")
equal(profile.counters.repeatInventory250, 1, "repeat scan counters use a short per-scanner window")
memory("idle")
equal(fake.Items.Update, wrapped, "short captures cannot stack profiling wrappers")
VerifyReturns(fake.WorldMap:Render(pin))
ticker.callback()
equal(profile.samples[2].activity.peace.world_WorldMap_Render, 1, "entry window counts method calls")
equal(profile.samples[2].counters.itemDuplicates, 4, "work counters accumulate within an interval")
equal(profile.sampleEstimateKiB > baselineCost, true, "sample storage estimate includes new rows")
local span = profile.samples[2].modules
equal(span.WorldMap[1], 2, "module interval counts nested calls")
equal(span.WorldMap[2], 2, "module interval counts valid heap measurements")
equal(span.WorldMap[3], 55, "module change excludes nested item work")
equal(span.Items[3], 15, "nested item work has its own attribution")
memory("watch status")
watcher.callback(watcher, "PLAYER_REGEN_DISABLED")
watcher.callback(watcher, "PLAYER_REGEN_ENABLED")
memory("watch status")
equal(OutputContains("Combat entries 1 · exits 1"), true, "live transitions include fights between samples")
equal(OutputContains("Profiler r19"), true, "the loaded revision is visible during profiling")
equal(OutputContains("4 duplicate writes skipped"), true, "status includes skipped work")
equal(OutputContains("WorldMap · +55.0 KiB · 2 sampled calls"), true, "profile status ranks measured modules")
fake.CountActivity("buffPrepare")
combat = true
fake.CountActivity("meterRefresh")
fake.CountActivity("bindingPatch")
fake.CountActivity("cooldownMerged")
fake.CountDeferred("meterLayout", "queue")
fake.CountDeferred("unitFrames", "replace")
equal(profile.activity.peace.replace_unitFrames, 1, "previously unclassified work has fixed counters")
fake.CountDeferred("private-key", "replace")
fake.CountDeferred({}, "run")
equal(profile.activity.peace.queue_Meters, 1, "deferred operations use fixed groups")
equal(profile.activity.peace.replace_Other, 1, "unknown deferred keys stay anonymous")
equal(profile.activity.peace.run_Widget, 1, "widget identities never enter the log")
equal(profile.samples[1].sizes.meterRows, 0, "missing optional pools are safe")
fake.CountActivity("meterRead")
fake.CountWork("itemDuplicates")
watcher.callback(watcher, "LOOT_CLOSED")
watcher.callback(watcher, "BAG_UPDATE_DELAYED")
reported = reported + 512
VerifyReturns(fake.WorldMap:Render(pin))
ticker.callback()
equal(profile.samples[3].memoryPhase, "transition", "combat boundary is not charged to a combat interval")
equal(profile.samples[3].activity.peace.buffPrepare, 1, "a transition keeps its out-of-combat operations")
equal(profile.samples[3].activity.combat.meterRead, 1, "combat counts are separate within the same sample")
equal(profile.activity.combat.bindingPatch, 1, "slot patches survive in combat totals")
equal(profile.samples[3].activity.combat.cooldownMerged, 1, "cooldown merges survive in the interval")
equal(profile.activity.combat.meterRead, 1, "combat total excludes peaceful reads")
equal(profile.activity.peace.meterRead, 1, "peaceful total excludes combat reads")
equal(profile.transition.netKiB, 512, "transition tracks change in the Suite counter")
watcher.callback(watcher, "BAG_UPDATE_DELAYED")
reported = reported + 100
ticker.callback()
equal(profile.combat.maxRiseKiB, 100, "samples within combat measure Suite growth without method instrumentation")
equal(profile.samples[3].counters, nil, "combat does not measure suppressed work")
equal(profile.samples[3].sizes, nil, "combat samples never inspect module caches")
equal(profile.samples[3].contextCached, true, "combat labels indicate cached context")
equal(profile.samples[3].groupSize, 5, "combat preserves last public group size")
equal(profile.samples[3].modules, nil, "combat bypasses profiling and idle rows have no module payload")
equal(profile.lootBags.intervals, 2, "loot overlaps same and following bag intervals")
equal(profile.exitLootBags.netKiB, 512, "combat exit and loot overlap")
equal(profile.otherLootBags.netKiB, 100, "other loot has its own interval")
equal(profile.exitBags.netKiB, 512, "exit attribution only includes matching intervals")
equal(profile.bagUpdates.positiveKiB, 612, "bag counters preserve combat and transition samples")
combat = false
watcher.callback(watcher, "MERCHANT_SHOW")
fake.CountWork("supplySlotScans", 2)
watcher.callback(watcher, "PLAYER_EQUIPMENT_CHANGED")
fake.CountActivity("trainingVisibleRefresh")
fake.CountActivity("talentSnapshot")
fake.CountItemLoad("AutoOpen", true, 42)
fake.CountItemLoad("AutoOpen", false, 42)
do
    local function Scan(count, guid)
        local trace = fake.ProfileStacks()
        trace.counts[1], trace.guids[1] = count, guid
        fake.ProfileStacks({trace = trace, slots = {[1] = 42}, sizes = {10}})
    end
    Scan(1, "a"); Scan(1, "a"); Scan(2, "a"); Scan(2, "b"); Scan(2, nil)
    equal(profile.counters.autoStacksSame, 1, "only a fully identical scan matches")
    equal(profile.counters.autoStacksChanged, 2, "count and identity changes both matter")
    equal(profile.counters.autoStacksUnverified, 1, "unknown identity cannot match")
end
fake.CountActivity("vendorSaleRequest")
fake.CountActivity("restockPurchaseRequest")
watcher.callback(watcher, "MERCHANT_CLOSED")
watcher.callback(watcher, "MERCHANT_CLOSED")
watcher.callback(watcher, "BAG_UPDATE_DELAYED")
reported = reported - 2048
VerifyReturns(fake.WorldMap:Render(pin))
watcher.callback(watcher, "PLAYER_LOGOUT")
equal(profile.merchantOpen.intervals, 1, "merchant opening measured")
equal(profile.activity.peace.merchantDuplicateClose, 1, "repeat close measured separately")
equal(profile.activity.peace.loadRepeat_AutoOpen, 1, "consecutive repeated IDs counted by path")
equal(profile.equipmentChanges.intervals, 1, "equipment event window")
equal(profile.training.intervals, 1, "training refresh window")
equal(profile.talentSnapshots.intervals, 1, "talent snapshot window")
equal(fake.ProfileStacks, nil, "stack comparison state released at logout")
equal(profile.merchantClose.intervals, 1, "merchant closing measured")
equal(profile.merchantCloseWork.supplySlotScans, 2, "merchant closure retains measured scan counts")
equal(profile.merchantSell.intervals, 1, "sale requests counted separately")
equal(profile.merchantBuy.intervals, 1, "purchase requests counted separately")
equal(profile.samples[5].merchantClosed, true, "merchant closure records cache sizes")
equal(profile.sampleHeapReads, 3, "only peaceful samples estimate sampling cost")
equal(profile.largeDrops, 1, "final drop recorded")
equal(profile.lastDropKiB, reported, "post-drop level is measured independently of the peak")
equal(profile.merchantBags.netKiB, -2048, "merchant interval includes decreases")
equal(profile.lootBags.intervals, 2, "loot attribution expires")
equal(profile.samples[5].sizes.sampleKiB, profile.sampleEstimateKiB, "final cache reading records profiler growth")
equal(profile.samples[5].modules.WorldMap[3], 55, "partial interval is independent at logout")
equal(profile.counters.itemDuplicates, 4, "session counters exclude combat")
equal(fake.CountWork, nil, "logout removes work instrumentation")
equal(fake.CountItemLoad, nil, "logout removes load attribution")
GetNumGroupMembers, IsInInstance = oldGroupCount, oldInstance
equal(fake.CountDeferred, nil, "logout removes deferred counters")
equal(fake.CountActivity, nil, "logout also removes activity counting")
equal(profile.methods[1].delta, 110, "session totals include both measured intervals")
equal(profile.methods[1][1].positiveSamples, 2, "positive samples are retained separately")
equal(profile.methods[1][1].positiveKiB, 50, "nested growth is excluded from positive totals")
equal(profile.methods[1][1].calls, 2, "individual method calls survive logout")
equal(fake.Items.Update, update, "logout restores nested methods")
equal(fake.WorldMap.Render, render, "logout restores parent methods")
equal(WoWForeverSuiteTestDiagnosticsDB.events, bankEvents, "profiling preserves bank records")
fake.Items.Update = function() heap = heap - 20 end
memory("profile")
fake.Items:Update(pin)
memory("watch stop")
for _, group in ipairs(WoWForeverSuiteTestDiagnosticsDB.memoryWatch.methods) do
    if group.name == "Items" then
        equal(group[1].heapDrops, 1, "falling heap marks a possibly interrupted span")
        equal(group[1].delta, -20, "signed heap delta remains compatible")
        equal(group[1].positiveKiB, nil, "heap drops do not enter the positive estimate")
    end
end
fake.Items.Update = update
memory("profile")
local closes = WoWForeverSuiteTestDiagnosticsDB.memoryWatch
combat = true
watcher.callback(watcher, "BANKFRAME_CLOSED")
ticker.callback()
equal(closes.samples[2].sizes, nil, "combat defers the bank close sample")
combat = false
ticker.callback()
equal(closes.samples[3].bankClosed, true, "safe sample records bank closure")
now = now + 30
ticker.callback()
equal(closes.samples[4].closeFollowup, true, "post-close cache followup uses the existing ticker")
equal(closes.samples[4].bankFollowSeconds, 30, "first safe bank followup")
watcher.callback(watcher, "MERCHANT_CLOSED")
ticker.callback()
now = now + 30
ticker.callback()
equal(closes.samples[6].merchantFollowSeconds, 30, "merchant followup runs independently")
equal(closes.samples[6].bankFollowSeconds, 60, "bank followup survives merchant closure")
now = now + 60
ticker.callback()
equal(closes.samples[7].bankFollowSeconds, 120, "two minute bank followup")
for i = 1, 40 do fake.CountActivity("test" .. i) end
fake.CountActivity("test5")
ticker.callback()
local packed = closes.samples[8].activity.peace
equal(type(packed), "string", "busy intervals use compact activity storage")
local decoded = {}
for index, count in packed:gmatch("(%d+),(%d+)") do decoded[closes.activityNames[tonumber(index)]] = tonumber(count) end
for i = 1, 40 do equal(decoded["test"..i], i == 5 and 2 or 1, "packed counters round trip") end
equal(closes.activity.peace.test5, 2, "named session totals survive compression")
fake.CountActivity("test6")
ticker.callback()
equal(closes.samples[9].activity.peace.test6, 1, "recycled phase has no prior counts")
equal(closes.uniqueSampleKiB < closes.sampleEstimateKiB, true, "retained estimate reflects packed data")
local total = 0
for _, amount in pairs(closes.sampleBreakdownKiB) do total = total + amount end
equal(total, closes.sampleEstimateKiB, "sample breakdown reconciles to logical size")
memory("watch stop")
GetTime, C_Timer, WorldMapFrame, GetBuildInfo = oldClock, oldTimer, oldMap, oldBuild
C_AddOns, collectgarbage, gcinfo, InCombatLockdown = oldAddOns, oldGC, oldGCInfo, oldCombat
UpdateAddOnMemoryUsage, GetAddOnMemoryUsage = oldUpdateMemory, oldGetMemory
SlashCmdList.WOWFOREVERSUITEMEMORY = oldMemoryCommand
issecurevariable, BankFrame, C_Container, GetServerTime = oldSecure, oldBank, oldContainer, oldTime
WoWForeverSuiteTestDiagnosticsDB, debugstack = oldTrace, oldStack
C_CVar, CreateFrame = oldCVar, oldCreate
