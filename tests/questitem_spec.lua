local Suite, equal, Frame, SetCombat = ...
local module = Suite.QuestItem
local names = { "CreateFrame", "RegisterStateDriver", "C_Timer", "C_QuestLog", "C_Item", "C_Map", "C_Minimap", "C_SuperTrack", "C_EventUtils",
    "GetQuestLogSpecialItemInfo", "IsQuestLogSpecialItemInRange", "UnitIsDeadOrGhost", "UnitGUID", "GetUnitSpeed", "GetCursorInfo", "IsControlKeyDown", "UIParent", "GameTooltip" }
local old, saved = {}, {}
for _, name in ipairs(names) do old[name] = _G[name] end
for key, value in pairs(module) do saved[key] = value end
local oldDB, oldPending = Suite.db, Suite.pending
Suite.db = Suite.Copy(Suite.defaults); Suite.pending = {}
local rows, carried, tracked, dead, cursor, ctrl, speed = {}, {}, nil, false, nil, false, 0
local timers, made, states = {}, 0, {}
local cooldownStart, cooldownDuration, cooldownEnabled, cooldownItem = 10, 30, true, nil
local function Drain()
    local pending = timers; timers = {}
    for _, timer in ipairs(pending) do if not timer.cancelled then timer.callback() end end
end
local function Count()
    local count = 0; for _, timer in ipairs(timers) do if not timer.cancelled then count = count + 1 end end; return count
end
C_Timer = { NewTimer = function(delay, callback)
    local timer = { delay = delay, callback = callback, Cancel = function(self) self.cancelled = true end }
    timers[#timers + 1] = timer; return timer
end }
CreateFrame = function(kind, name, parent, template)
    assert(not InCombatLockdown(), "quest-item construction must wait outside combat")
    made = made + 1
    local frame = old.CreateFrame(kind, name, parent, template)
    frame.attributes, frame.references, frame.registered = {}, {}, {}
    frame.SetAttribute = function(self, key, value) assert(not InCombatLockdown()); self.attributes[key] = value end
    frame.GetAttribute = function(self, key) return self.attributes[key] end
    frame.SetFrameRef = function(self, key, value) self.references[key] = value end
    frame.RegisterEvent = function(self, event) self.registered[event] = true end
    frame.UnregisterEvent = function(self, event) self.registered[event] = nil end
    frame.UnregisterAllEvents = function(self) self.registered = {} end
    frame.SetCooldown = function(self, start, duration) self.cooldownStart, self.cooldownDuration = start, duration end
    frame.Clear = function(self) self.cooldownStart, self.cooldownDuration = nil, nil end
    local createTexture = frame.CreateTexture
    frame.CreateTexture = function(self, ...)
        local texture = createTexture(self, ...)
        texture.SetVertexColor = function(region, ...) region.vertexColor = { ... } end
        return texture
    end
    for _, key in ipairs({ "SetPoint", "ClearAllPoints", "SetSize", "StartMoving", "StopMovingOrSizing", "Show", "Hide" }) do
        local original = frame[key]
        frame[key] = function(self, ...) assert(not InCombatLockdown(), "protected quest-item layout/visibility must defer"); return original(self, ...) end
    end
    return frame
end
RegisterStateDriver = function(controller, key, condition) states[#states + 1] = { controller, key, condition } end
C_EventUtils = { IsEventValid = function(event) return event ~= "QUEST_POI_UPDATE" end }
UIParent = Frame(); UIParent:SetSize(1000, 800)
GameTooltip = Frame(); GameTooltip.IsForbidden = function() return false end
GameTooltip.GetOwner = function(self) return self.owner end
GameTooltip.SetOwner = function(self, owner) self.owner = owner end
GameTooltip.SetHyperlink = function(self, link) self.link = link end
UnitIsDeadOrGhost = function() return dead end
GetUnitSpeed = function() return speed end
GetCursorInfo = function() return cursor end
IsControlKeyDown = function() return ctrl end
C_QuestLog = {
    GetNumQuestLogEntries = function() return #rows end,
    GetInfo = function(index) local row = rows[index]; return row and { questID = row.id, title = row.title or "Test quest", isHeader = row.header, isHidden = row.hidden } end,
    IsComplete = function(id) for _, row in ipairs(rows) do if row.id == id then return row.complete end end end,
    GetDistanceSqToQuest = function(id) for _, row in ipairs(rows) do if row.id == id then return row.distance, row.same end end end,
}
C_Item = { GetItemCount = function(id, bank, uses, reagent, account)
    assert(bank == false and uses == false and reagent == false and account == false, "bank contents cannot authorize quest item use")
    return carried[id] or 0
end, GetItemCooldown = function(id)
    cooldownItem = id
    return cooldownStart, cooldownDuration, cooldownEnabled
end }
C_Minimap = { IsInsideQuestBlob = function(id) for _, row in ipairs(rows) do if row.id == id then return row.inside end end end }
C_SuperTrack = { GetSuperTrackedQuestID = function() return tracked end }
GetQuestLogSpecialItemInfo = function(index) local row = rows[index]; return row.link, row.icon or 134400, 1, row.showComplete end
IsQuestLogSpecialItemInRange = function(index) return rows[index].range end
local function Row(id, item, distance)
    return { id = id, link = "item:" .. item, distance = distance or 100, same = true, complete = false, range = 1 }
end
SetCombat(false); module:Apply()
equal(made, 0, "default-off quest helper creates no frames")
equal(Count(), 0, "default-off helper leaves no work")
Suite.db.questItemButton = true; SetCombat(true); module:Apply()
equal(made, 0, "combat enable defers secure construction")
Suite.db.questItemButton = false; module:Apply()
equal(Suite.pending.questItemApply, nil, "disable cancels deferred enable")
SetCombat(false); Suite.pending.questItemDisable(); Suite.pending.questItemDisable = nil
rows, carried = { Row(1, 100), Row(2, 200, 400) }, { [100] = 2, [200] = 1 }
Suite.db.questItemButton = true; module:Apply()
equal(module.candidate.id, 100, "nearest objective supplies the item")
equal(module.button:GetAttribute("macrotext1"), "/use [nodead] item:100", "secure click allows combat use while retaining stable item identity and native death gating")
equal(module.button:GetAttribute("type1"), "macro", "guarded native action is prepared only after valid selection")
equal(module.button.width, 48, "quest button matches the compact trash icon footprint")
equal(module.button.icon.width, 44, "icon retains the trash button's inset")
equal(module.button.cooldown.cooldownDuration, 30, "native cooldown widget receives public timing")
equal(#states, 0, "no combat state driver clears the prepared item action")
equal(module.events.registered.QUEST_POI_UPDATE, nil, "unsupported optional events are skipped")
equal(Count(), 0, "stationary helper has no idle polling timer")
do
    local previous, clock, now = rows, GetTime, 100
    GetTime = function() return now end
    rows = {}; module:Refresh()
    speed, module.traveling = 5, true
    module:MovingScan(); Drain()
    equal(module.timer, nil, "an empty movement index skips redundant button work")
    equal(module.movementIndex.ticks, 1, "empty movement advances the late-data deadline")
    module.movementIndex.ticks = 9; Drain()
    equal(module.timer, nil, "a movement burst cannot force early empty discovery")
    now = 105; Drain()
    equal(type(module.timer), "table", "empty movement still checks periodically for late item data")
    speed = 0; module:OnEvent("PLAYER_STOPPED_MOVING"); Drain()
    rows, GetTime = previous, clock; module:Refresh()
end
do
    local original, calls = C_QuestLog.GetInfo, 0
    C_QuestLog.GetInfo = function(i) calls = calls + 1; return original(i) end
    rows[3] = {id=3}
    module:Find()
    calls = 0
    rows[1].distance = 500
    equal(module:Find(true).id, 200, "movement reevaluates current distance")
    equal(calls, 2, "movement skips log rows without item candidates")
    C_QuestLog.GetQuestIDForLogIndex = function(i) return rows[i].id end
    module:OnEvent("PLAYER_STARTED_MOVING"); module:OnEvent("PLAYER_STOPPED_MOVING"); Drain()
    equal(calls, 2, "validated movement candidates avoid new quest info tables")
    calls = 0
    module:Find()
    equal(calls, 2, "full discovery skips info tables for rows with no special item")
    local clock = GetTime
    GetTime = function() return 105 end
    module.movementIndex.created, module.movementIndex.ticks = 104, 15
    module.moveTimer = {}
    module:OnEvent("BAG_UPDATE_DELAYED"); Drain()
    module.moveTimer = nil
    equal(calls,2,"a bag change rechecks indexed active quests within the discovery deadline")
    GetTime = function() return 109 end
    module:Find(true)
    equal(calls,4,"active candidates still trigger periodic full discovery")
    GetTime = clock
    rows[2].id = 20
    equal(module:Find(true).questID, 20, "changed native index identity forces a complete discovery")
    rows[2].id = 2
    C_QuestLog.GetQuestIDForLogIndex = nil
    rows[3] = Row(3,100,20)
    module:OnEvent("QUEST_LOG_UPDATE"); Drain()
    equal(module.candidate.questID, 3, "the log event discovers a newly available item")
    rows[3], rows[1].distance, C_QuestLog.GetInfo = nil, 100, original
    module:Refresh()
end
tracked = 2; equal(module:Find().id, 200, "tracked quest wins between nearby candidates")
rows[1].inside = true; equal(module:Find().id, 100, "inside quest area takes priority over a merely nearby tracked objective")
rows[1].inside, tracked = false, nil
rows[1].distance, rows[2].distance = 62501, 62501
equal(module:Find(), nil, "distant objectives do not appear even if item range claims usable")
rows[1].inside = true; equal(module:Find().id, 100, "inside blob can authorize proximity independently of distance")
rows[1].inside, rows[1].distance, rows[1].same = false, 100, false
rows[2].same = false; equal(module:Find(), nil, "different-continent objectives cannot appear")
rows[1].same, rows[1].complete = true, true
equal(module:Find().id, 100, "completed quests retain their carried item until the quest leaves the log")
rows[1].showComplete = true; equal(module:Find().id, 100, "native explicit show-when-complete items remain available")
rows[1].complete, rows[1].showComplete = false, nil
for _, key in ipairs({ "id", "link", "distance", "same", "hidden", "header" }) do
    local original = rows[1][key]; rows[1][key] = { secret = true }
    equal(module:Find(), nil, "unreadable quest " .. key .. " cannot authorize an offer")
    rows[1][key] = original
end
rows[1].inside = { secret = true }
equal(module:Find().id, 100, "public nearby distance remains usable without relying on a restricted blob flag")
rows[1].inside = false
carried[100] = { secret = true }; equal(module:Find(), nil, "secret carried counts cannot authorize actions")
carried[100] = 0; equal(module:Find(), nil, "quest log entry without carried item is suppressed")
carried[100], rows[1].range = 2, 0; module:Refresh()
equal(module.button.icon.vertexColor[2], 0.25, "native out-of-range result uses subdued red tint")
for _, range in ipairs({ 0, 1, false, { secret = true } }) do
    rows[1].range = range; module:OnEvent("PLAYER_TARGET_CHANGED"); Drain()
    equal(module.button:IsShown(), true, "target range never hides a nearby carried quest item")
    equal(module.candidate.id, 100, "target changes retain the nearby quest item")
end
rows[1].complete, rows[1].showComplete = true, false
module:OnEvent("QUEST_LOG_UPDATE"); Drain()
equal(module.button:IsShown(), true, "completed quest remains visible even when native show-when-complete is false")
rows[1].distance = 62501; module:Refresh()
equal(module.button:IsShown(), false, "leaving the quest area hides even a completed quest item")
rows[1].distance = 100; module:Refresh()
equal(module.button:IsShown(), true, "returning to the area restores the completed quest item")
local retainedRows = rows; rows = {}; module:Refresh()
equal(module.button:IsShown(), false, "removing the quest hides its item despite retaining the item in bags")
rows = retainedRows; rows[1].complete = false; module:Refresh()
dead = true; equal(module:Find().id, 100, "death does not remove the quest item icon"); dead = false
module.button.PreClick(module.button, "LeftButton", false)
equal(module.button:GetAttribute("type1"), "macro", "fresh hardware click retains its prepared native action")
cursor = "item"; module.button.PreClick(module.button, "LeftButton", false)
equal(module.button:GetAttribute("type1"), nil, "occupied cursor blocks item use")
cursor = nil; module:Refresh(); rows[1].complete = true
module.button.PreClick(module.button, "LeftButton", false)
equal(module.button:GetAttribute("type1"), "macro", "completion between refresh and click retains the carried quest item")
rows[1].complete = false; module:Refresh(); rows[1].link = "item:200"
module.button.PreClick(module.button, "LeftButton", false)
equal(module.button:GetAttribute("type1"), nil, "changed item identity is never substituted during a click")
rows[1].link = "item:100"; module:Refresh()
module.button.OnEnter()
equal(GameTooltip.link, "item:100", "hover uses the actual item tooltip")
equal(GameTooltip.lines[2][1], "Test quest", "quest title is available on hover without an always-visible label")
module.button.OnLeave()
module.button.OnDragStart(); module.button.centerX, module.button.centerY = 700, 600; module.button.OnDragStop()
equal(math.abs(Suite.db.questItemPosition.x - 0.2) < 0.000001, true, "drag persists normalized horizontal placement")
equal(Suite.db.questItemPosition.y, 0.25, "drag persists normalized vertical placement")
module.button.PreClick(module.button, "LeftButton", false)
equal(module.button:GetAttribute("type1"), nil, "drag release cannot activate a quest item")
module.button.OnMouseDown(); module.button.PreClick(module.button, "LeftButton", false)
equal(module.button:GetAttribute("type1"), "macro", "first deliberate click after dragging works before the refresh timer")
Drain()
module.button.OnDragStart(); module.button.OnDragStop(); Drain()
equal(module.button:GetAttribute("type1"), "macro", "drag completion re-arms the binding without needing another click or event")
module.button.PreClick(module.button, "LeftButton", false)
equal(module.button:GetAttribute("type1"), "macro", "binding-style PreClick without mouse-down works after the deferred drag refresh")
module.button.OnMouseDown(); module:Refresh(); ctrl = true
module.button.PreClick(module.button, "RightButton", false); ctrl = false
equal(next(Suite.db.questItemPosition), nil, "Ctrl-right-click resets only quest button placement")
module:OnEvent("QUEST_LOG_UPDATE"); module:OnEvent("BAG_UPDATE_DELAYED")
equal(Count(), 1, "quest and bag work coalesce")
Drain(); equal(Count(), 0, "ordinary refresh settles without idle work")
module:OnEvent("PLAYER_STARTED_MOVING")
equal(module.moveTimer.delay, 0.5, "movement enables a bounded proximity check")
module:OnEvent("PLAYER_STOPPED_MOVING"); Drain()
equal(module.moveTimer, nil, "stopping movement cancels repeated checks")
module:OnEvent("PLAYER_STARTED_MOVING"); Drain()
equal(module.traveling, nil, "a fresh stationary speed cancels checks even if the stop event was missed")
equal(module.moveTimer, nil, "missing movement-stop notification cannot leave an idle poller")
local savedX, savedY = Suite.db.questItemPosition.x, Suite.db.questItemPosition.y
module.button.OnDragStart(); SetCombat(true); module:OnEvent("PLAYER_REGEN_DISABLED"); module.button.OnDragStop()
equal(module.button:GetAttribute("type1"), nil, "combat interrupting a drag cannot restore an action on its release")
equal(module.events.registered.PLAYER_STARTED_MOVING, nil, "combat parks start notifications")
equal(module.events.registered.PLAYER_STOPPED_MOVING, nil, "combat parks stop notifications")
equal(module.events.registered.BAG_UPDATE_COOLDOWN, true, "combat preserves cooldown notifications")
equal(module.moving, true, "protected drag cleanup waits for combat exit")
SetCombat(false); module:OnEvent("PLAYER_REGEN_ENABLED"); Drain()
equal(module.events.registered.PLAYER_STARTED_MOVING, true, "exit resumes start notifications")
equal(module.events.registered.PLAYER_STOPPED_MOVING, true, "exit resumes stop notifications")
equal(module.moving, nil, "combat-exit drag cleanup completes")
equal(Suite.db.questItemPosition.x, savedX, "interrupted drag does not overwrite saved horizontal placement")
equal(Suite.db.questItemPosition.y, savedY, "interrupted drag does not overwrite saved vertical placement")
equal(module.button:GetAttribute("type1"), "macro", "combat-exit refresh restores a drag-interrupted action")
module:Queue(); SetCombat(true); Drain()
equal(type(Suite.pending.questItemRefresh), "function", "timer crossing combat defers protected refresh")
module:OnEvent("PLAYER_REGEN_DISABLED")
equal(Count(), 0, "combat entry cancels work")
do
    local before = module.traveling
    module:OnEvent(before and "PLAYER_STOPPED_MOVING" or "PLAYER_STARTED_MOVING")
    equal(module.traveling, before, "movement stays parked during combat")
end
equal(module.button:IsShown(), true, "combat events and deferred refresh leave the icon visible")
equal(module.button:GetAttribute("type1"), "macro", "combat entry retains the secure action type")
equal(module.button:GetAttribute("macrotext1"), "/use [nodead] item:100", "prepared item has no combat exclusion")
rows[1].link = "item:200"
cooldownStart, cooldownDuration = 50, 60
module:OnEvent("BAG_UPDATE_COOLDOWN")
equal(module.button.cooldown.cooldownStart, 50, "combat cooldown event starts the retained item's swipe immediately")
equal(module.button.cooldown.cooldownDuration, 60, "combat cooldown event updates duration")
equal(cooldownItem, 100, "combat presentation queries the prepared item despite changed quest data")
equal(module.candidate.id, 100, "cooldown events cannot switch the retained candidate")
equal(Count(), 0, "combat cooldown updates add no timers")
cooldownStart, cooldownDuration = 70, 90
module:OnEvent("SPELL_UPDATE_COOLDOWN")
equal(module.button.cooldown.cooldownStart, 70, "a later combat use updates the existing swipe")
for _, values in ipairs({ { { secret = true }, 30, true }, { 10, { secret = true }, true },
    { 10, 30, { secret = true } }, { 10, 30, false }, { -1, 30, true }, { 10, math.huge, true } }) do
    cooldownStart, cooldownDuration, cooldownEnabled = unpack(values)
    module:OnEvent("BAG_UPDATE_COOLDOWN")
    equal(module.button.cooldown.cooldownStart, nil, "restricted or invalid combat timing clears stale cooldown presentation")
end
cooldownStart, cooldownDuration, cooldownEnabled = 10, 30, true
module:OnEvent("SPELL_UPDATE_COOLDOWN")
module:OnEvent("PLAYER_TARGET_CHANGED"); module:OnEvent("QUEST_ITEM_UPDATE")
module:Refresh(); module.button.OnDragStart()
for _, down in ipairs({ true, false }) do
    module.button.PreClick(module.button, "LeftButton", down)
    module.button.PostClick(module.button, "LeftButton", down)
end
equal(module.button:GetAttribute("type1"), "macro", "combat mouse or binding click leaves secure activation enabled")
equal(module.button:GetAttribute("macrotext1"), "/use [nodead] item:100", "combat quest updates never substitute another item on click")
equal(module.moving, nil, "combat clicks cannot start movement")
equal(Count(), 0, "combat use queues no insecure refresh timer")
rows[1].link = "item:100"

SetCombat(false); Suite.pending.questItemRefresh(); Suite.pending.questItemRefresh = nil
equal(module.candidate.id, 100, "post-combat refresh uses fresh public quest data")
module:OnEvent("PLAYER_REGEN_ENABLED")
equal(Count(), 0, "a deferred rebuild is not repeated on combat exit")

-- Quest 4512 provides the jars inside a container, without a native shortcut.
do
    local originalRows, originalCarried = rows, carried
    local target, targetRange
    UnitGUID = function(unit)
        assert(unit == "target", "corpse item detection reads only the selected target")
        return target
    end
    C_Item.GetItemIconByID = function(item) return item + 100000 end
    C_Item.IsItemInRange = function(_, unit)
        assert(unit == "target", "corpse item range is checked against the selected target")
        return targetRange
    end
    rows, carried = {{ id = 4512, distance = 9000000, same = false }}, { [11914] = 4, [11948] = 6 }
    equal(module:Find(), nil, "carried jars alone do not select a quest item")
    target = "Creature-0-1-2-3-7086-000000001A"
    module:OnEvent("PLAYER_TARGET_CHANGED"); Drain()
    equal(module.candidate.id, 11914, "Cursed Ooze selects the Cursed Ooze Jar without a native shortcut")
    equal(module.candidate.icon, 111914, "fallback reads the carried jar's icon by item ID")
    equal(module.candidate.count, 4, "fallback shows the carried jar quantity")
    equal(module.button:GetAttribute("macrotext1"), "/use [@target,dead] item:11914", "jar uses the selected corpse")
    target, targetRange = "Creature-0-1-2-3-7092-000000001B", false
    module.button.PreClick(module.button, "LeftButton", false)
    equal(module.button:GetAttribute("type1"), nil, "a target change before refresh cannot use the old jar")
    module:OnEvent("PLAYER_TARGET_CHANGED"); Drain()
    equal(module.candidate.id, 11948, "Tainted Ooze selects the Tainted Ooze Jar")
    equal(module.button.icon.vertexColor[2], 0.25, "native false range tints the fallback item")
    carried[11948] = 0; equal(module:Find(), nil, "the other carried jar cannot substitute for a missing jar")
    carried[11948] = 6
    rows[1].id = 4513; equal(module:Find(), nil, "a similarly named quest cannot authorize a jar")
    rows[1].id = 4512
    for _, guid in ipairs({ "Creature-0-1-2-3-9999-000000001B", "Player-0-1-2-3-7092-000000001B", { secret = true } }) do
        target = guid
        equal(module:Find(), nil, "unrelated or unreadable targets do not authorize the fallback")
    end
    rows, carried = {{ id = 5163, distance = 9000000, same = false }}, { [12928] = 1 }
    local map, x, y = 1446, 0.52, 0.2687
    C_Map = {
        GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end,
        GetMapWorldSize = function() return 7000, 7000 end,
    }
    target = nil
    module:OnEvent("PLAYER_STOPPED_MOVING"); Drain()
    equal(module.candidate.id, 12928, "approaching Sprinkle offers the Yeti without a native shortcut or target")
    equal(module.button:GetAttribute("type1"), nil, "proximity is enough to show the icon but not use it")
    equal(module.button:GetAttribute("macrotext1"), "/use [@target,exists,nodead,nocombat] item:12928", "Yeti uses a deliberate living-target click")
    target = "Creature-0-1-2-3-7583-000000001B"
    module.button.PreClick(module.button, "LeftButton", false)
    equal(module.button:GetAttribute("type1"), "macro", "targeting Sprinkle re-arms the click even before the refresh")
    target = "Creature-0-1-2-3-9999-000000001B"
    module.button.PreClick(module.button, "LeftButton", false)
    equal(module.button:GetAttribute("type1"), nil, "changing to an unrelated target blocks the cached click")
    x = 0.55
    equal(module:Find(), nil, "the item is hidden outside Sprinkle's vicinity")
    map, x, y = 1449, 0.4366, 0.0937
    equal(module:Find().id, 12928, "Quixxil's location offers the same quest tool")
    map, x, y = 1452, 0.6154, 0.3861
    equal(module:Find().id, 12928, "Legacki's location offers the same quest tool")
    carried[12928] = 0
    equal(module:Find(), nil, "Yeti still needs to be carried")

    rows, carried = {{ id = 4005, distance = 9000000, same = false }}, { [11169] = 1, [11617] = 1 }
    map, x, y, target = 1446, 0.705, 0.500, nil
    module:OnEvent("PLAYER_STOPPED_MOVING"); Drain()
    equal(module.candidate.id, 11169, "the circle offers Book of Aquor despite a remote quest marker and no native shortcut")
    equal(module.button:GetAttribute("macrotext1"), "/use [nodead] item:11169", "summoning uses the book without an NPC target")
    module.button.PreClick(module.button, "LeftButton", false)
    equal(module.button:GetAttribute("type1"), "macro", "the book can be clicked with no selected target")
    x = 0.735
    module.button.PreClick(module.button, "LeftButton", false)
    equal(module.button:GetAttribute("type1"), nil, "leaving the circle's vicinity before refresh disarms the cached click")
    map, x, y = 1449, 0.7042, 0.4990
    rows[1].link, rows[1].distance, rows[1].same = "item:11617", 0, true
    equal(module:Find(), nil, "the quest turn-in marker cannot offer the book or its supplies container")
    map, carried[11169] = 1446, 0
    equal(module:Find(), nil, "carrying the supplies container alone cannot offer the book")
    carried[11169], rows[1].id = 1, 4006
    rows[1].link = nil
    equal(module:Find(), nil, "having the book nearby still requires the Aquementas quest")
    C_Map = old.C_Map
    rows, carried = originalRows, originalCarried
    module:Refresh()
end
Suite.db.questItemButton = false; SetCombat(true); module:Apply()
equal(next(module.events.registered), nil, "disable removes quest helper events immediately")
SetCombat(false); Suite.pending.questItemDisable(); Suite.pending.questItemDisable = nil
equal(module.button:IsShown(), false, "deferred disable hides the protected button")
equal(module.button:GetAttribute("macrotext1"), nil, "disable removes the saved native action")
equal(Count(), 0, "disabled feature retains no timer")
Suite.db.questItemButton = true; module:Apply(); module:OnEvent("PLAYER_LOGOUT"); module:Queue()
equal(Count(), 0, "logout cannot requeue work")
equal(Suite.SettingsCatalog:Search("smart quest item")[1].key, "questItemButton", "settings search finds the new optional feature")
module:Cancel(); SetCombat(false)
for _, name in ipairs(names) do _G[name] = old[name] end
for key in pairs(module) do module[key] = nil end
for key, value in pairs(saved) do module[key] = value end
Suite.db, Suite.pending = oldDB, oldPending
