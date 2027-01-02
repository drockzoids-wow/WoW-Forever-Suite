local Suite, equal = ...
local boats = Suite.BoatTimer
equal(Suite.InitializeDB({}).transportTimers, false, "transport default off")
equal(Suite.InitializeDB({}).cityBoatTimers, false, "town boats default off")
equal(Suite.InitializeDB({transportTimers=true}).cityBoatTimers, false, "existing transport opt-in stays dock based")
local migrated = Suite.InitializeDB({ boatTimer=false, flightTimer=true })
equal(migrated.transportTimers, true, "any enabled timer preserves opt-in")
equal(migrated.flightTimer, nil, "retire separate flight switch")
migrated.transportTimers = false
equal(Suite.InitializeDB(migrated).transportTimers, false, "opt-out survives reload")
equal(Suite.Profiles:Settings({tramTimer=true}).transportTimers, true, "migrate saved profile")
equal(Suite.Profiles:Settings({zeppelinTimer=false}, true).transportTimers, false, "personal opt-out")
equal(Suite.Profiles:Settings({}, true).transportTimers, nil, "inherit personal setting")
equal(Suite.Profiles:Settings({transportTimers=false, boatTimer=true}).transportTimers, false, "shared choice wins")
local oldPosition, oldClock, oldTimer, oldSwim = UnitPosition, GetServerTime, C_Timer, IsSwimming
local oldDB = Suite.db
Suite.db = { transportTimers = false }
local x, y, world, now = -998.1, -3836, 1, 1800000000
UnitPosition = function() return x, y, 0, world end
GetServerTime = function() return now end
IsSwimming = function() return false end
C_Timer = { NewTimer = function(delay, callback)
    return { delay = delay, callback = callback, Cancel = function(t) t.cancelled = true end }
end }
boats:Apply()
equal(boats.timer, nil, "disabled boats idle")
Suite.db.transportTimers = true
boats:Apply()
local bar = boats.bar
equal(bar:IsShown(), true, "Ratchet landing")
equal(bar.title:GetText(), "Booty Bay Boat Docks", "outbound route")
equal(bar.width, math.ceil(bar.title:GetUnboundedStringWidth()) + 22, "compact boat timer")
local function CheckBoarding(phase, clock, label)
    equal(bar.phase:IsShown(), true, label .. " phase visible")
    equal(bar.phase:GetText(), phase, label .. " phase")
    equal(bar.time:GetText(), clock, label)
    equal(bar.phase.point[2], -(bar.width - 10) / 4, label .. " left half")
    equal(bar.time.point[2], (bar.width - 10) / 4, label .. " right half")
    equal(bar.phase.width >= bar.phase:GetUnboundedStringWidth(), true, label .. " phase fits")
end
equal(bar.phase.fontSize, bar.time.fontSize, "phase and clock have equal emphasis")
equal(bar.fill.texture:match("TravelBar%.tga$") ~= nil, true, "travel fill uses the shared skin")
equal(bar.fill.height, bar.time.height, "countdown centered vertically on fill")
equal(bar.title.point[1], "TOP", "boat route above fill")
equal(bar.time.point[1], "BOTTOM", "boat clock inside fill")
equal(bar.fill.width <= bar.width, true, "boat progress stays inside bar")
do
    local parent, shift, ctrl, combat = UIParent, IsShiftKeyDown, IsControlKeyDown, InCombatLockdown
    UIParent = { GetWidth = function() return 1000 end, GetHeight = function() return 800 end }
    IsShiftKeyDown = function() return true end
    IsControlKeyDown = function() return false end
    equal(bar.point[1], "TOP", "default transport anchor")
    equal(bar.clamped, true, "transport stays on screen")
    local prior = boats.current.route.correction
    bar.centerX, bar.centerY = 750, 200
    bar:OnMouseDown("LeftButton")
    bar:OnDragStart()
    equal(bar.moving, true, "drag the whole timer")
    bar:OnDragStop()
    bar:OnClick("LeftButton")
    equal(boats.current.route.correction, prior, "shift-drag does not recalibrate")
    local profile = Suite.Profiles:Settings(Suite.db)
    equal(profile.transportTimerPosition.x, 0.75, "profile stores horizontal fraction")
    equal(profile.transportTimerPosition.y, 0.25, "profile stores vertical fraction")
    Suite.db = Suite.InitializeDB(profile)
    boats:Apply()
    equal(bar.point[4], 750, "reload restores moved timer")
    UIParent.GetWidth = function() return 1200 end
    bar:OnEvent("UI_SCALE_CHANGED")
    equal(bar.point[4], 900, "relative placement after scale change")
    bar:OnMouseDown("RightButton")
    bar:OnClick("RightButton")
    equal(bar.point[4], 900, "plain right-click preserves placement")
    bar:OnDragStart()
    InCombatLockdown = function() return true end
    bar:OnEvent("PLAYER_REGEN_DISABLED")
    equal(bar.moving, false, "combat interrupts movement")
    bar:OnEvent("PLAYER_STARTED_MOVING")
    local work = boats.moveWork
    for _ = 1, 50 do
        bar:OnEvent("PLAYER_STARTED_MOVING")
        bar:OnEvent("PLAYER_STOPPED_MOVING")
    end
    equal(boats.moveWork, work, "combat movement burst shares one poll")
    work.timer.callback()
    equal(boats.moveWork, nil, "movement worker releases its timer")
    equal(boats.moving, false, "last combat movement wins")
    bar:OnDragStart()
    equal(bar.moving, false, "combat blocks drag")
    InCombatLockdown = combat
    Suite.pending.transportTimerPosition()
    Suite.pending.transportTimerPosition = nil
    equal(bar.point[4], 900, "interrupted drag restores saved placement")
    IsControlKeyDown = function() return true end
    bar:OnMouseDown("RightButton")
    bar:OnClick("RightButton")
    equal(bar.point[1], "TOP", "Ctrl-right-click restores default position")
    equal(next(Suite.db.transportTimerPosition), nil, "position reset persists")
    bar:OnMouseDown("LeftButton")
    bar:OnClick("LeftButton")
    UIParent, IsShiftKeyDown, IsControlKeyDown = parent, shift, ctrl
end
CheckBoarding("Departs", "1:02", "mark arrival")
now = now + 62
boats.timer.callback()
CheckBoarding("Arrives", "4:49", "after departure")
now = now + 288
boats:Refresh()
CheckBoarding("Arrives", "0:01", "last second")
now = now + 1
boats:Refresh()
CheckBoarding("Departs", "1:02", "new cycle")
x = -973.1
boats:Refresh()
equal(bar:IsShown(), true, "approach from 25 yards")
x = -957.1
boats:Refresh()
equal(bar:IsShown(), false, "outside 40-yard boarding range")
do
    local oldMap, oldSub = C_Map, GetSubZoneText
    x = -810
    C_Map = { GetAreaInfo = function(id) if id == 392 then return "Cabestan" end end }
    GetSubZoneText = function() return "Cabestan" end
    bar:OnEvent("ZONE_CHANGED")
    equal(bar:IsShown(), true, "localized Ratchet town")
    equal(bar.title:GetText(), "Booty Bay Boat Docks", "town destination")
    GetSubZoneText = function() return {secret=true} end
    bar:OnEvent("ZONE_CHANGED")
    equal(bar:IsShown(), false, "restricted town name")
    C_Map, GetSubZoneText = oldMap, oldSub
    SlashCmdList.WOWFOREVERSUITE("dock")
    equal(bar:IsShown(), true, "saved approach immediately visible")
    Suite.db = Suite.InitializeDB(Suite.Profiles:Settings(Suite.db))
    boats:Apply()
    equal(bar:IsShown(), true, "range survives profile reload")
    x = -790
    boats:Refresh()
    equal(bar:IsShown(), false, "outside saved range")
    x = -850
    boats:Refresh()
    equal(bar:IsShown(), true, "continuous approach")
    SlashCmdList.WOWFOREVERSUITE("dock reset Booty Bay")
    equal(bar:IsShown(), false, "restore default dock")
end
x, world = -998.1, 0
boats:Refresh()
equal(bar:IsShown(), false, "other continent")
bar:OnEvent("PLAYER_STOPPED_MOVING")
equal(boats.timer, nil, "no idle timer away from a stop")
bar:OnEvent("PLAYER_STARTED_MOVING")
equal(boats.timer.delay, 2, "moving away from a stop uses low frequency checks")
world = 1
bar:OnEvent("PLAYER_STOPPED_MOVING")
equal(bar:IsShown(), true, "stop at dock refreshes immediately")
equal(boats.timer.delay, 1, "stationary dock countdown refreshes once a second")
world, x = 1, {secret = true}
boats:Refresh()
equal(bar:IsShown(), false, "restricted position")
x, y = 6405.3, 826.8
boats:Refresh()
equal(bar.title:GetText(), "Menethil Harbor Boat Docks", "circuit direction")
equal(bar.title.width >= bar.title:GetUnboundedStringWidth(), true, "long boat route fits")
for _, sample in ipairs({
    { 6484.46, 798.79, "Menethil Harbor" }, { 6490.95, 797.05, "Menethil Harbor" },
    { 6500, 793.81 }, { 6497, 784 }, { 6503, 795 },
    { 6512.39, 789.73, "Rut'theran Village" }, { 6558.89, 774.93, "Rut'theran Village" },
    { 6503.06, 806.36, "Stormwind" }, { 6510.89, 830.20, "Stormwind" },
    { 6530, 890, "Stormwind" }, { 6547.4, 949.1, "Stormwind" },
}) do
    x, y = sample[1], sample[2]
    boats:Refresh()
    equal(bar:IsShown(), sample[3] ~= nil, "Auberdine branch or shared approach")
    if sample[3] then equal(bar.title:GetText(), sample[3] .. " Boat Docks", "Auberdine branch destination") end
end
do
    local oldSub, oldReal, oldZone, oldMap, oldShift = GetSubZoneText, GetRealZoneText, GetZoneText, C_Map, IsShiftKeyDown
    local zone, sub = "Darkshore", "Auberdine"
    GetSubZoneText = function() return sub end
    GetRealZoneText = function() return zone end
    GetZoneText = function() return zone end
    C_Map = { GetAreaInfo = function(id) if id == 702 then return "Village de Rut'theran" end end }
    x, y = 6450, 510
    boats:Refresh()
    equal(bar:IsShown(), false, "town option off away from pier")
    Suite.db.cityBoatTimers = true
    Suite.db = Suite.InitializeDB(Suite.Profiles:Settings(Suite.db))
    boats:Apply()
    equal(Suite.db.cityBoatTimers, true, "town option survives profile reload")
    for i, name in ipairs({"Menethil Harbor", "Stormwind", "Rut'theran Village"}) do
        local row = boats.rows[i]
        equal(row:IsShown(), true, "town departure visible " .. name)
        equal(row.title:GetText(), name .. " Boat Docks", "departure order")
        equal(row.width, bar.width, "aligned town bars")
        equal(row.title.width >= row.title:GetUnboundedStringWidth(), true, "town name fits")
        equal(row.fill:IsShown(), true, "each route has progress")
    end
    local second, third = boats.rows[2], boats.rows[3]
    local firstTime, lastTime = bar.time:GetText(), third.time:GetText()
    IsShiftKeyDown = function() return true end
    second:OnMouseDown("LeftButton")
    second:OnClick("LeftButton")
    equal(second.phase:GetText(), "Departs", "correct second route")
    equal(second.time:GetText(), "1:02", "second route dwell")
    equal(bar.time:GetText(), firstTime, "first clock unchanged")
    equal(third.time:GetText(), lastTime, "third clock unchanged")
    sub, x, y = "", 6500, 794
    boats:Refresh()
    equal(third:IsShown(), true, "all boats at shared junction")
    world, zone, sub, x, y = 0, "Wetlands", "Menethil Harbor", -3800, -800
    bar:OnEvent("ZONE_CHANGED_NEW_AREA")
    equal(bar.title:GetText(), "Southshore Boat Docks", "Menethil circuit")
    equal(second.title:GetText(), "Theramore Boat Docks", "Menethil second ship")
    equal(third:IsShown(), false, "third ship cleared")
    world, zone, sub, x, y = 2991, "Valanaar", "Valanaar Skydocks", 1900, 800
    boats:Refresh()
    equal(bar.title:GetText(), "Dalaran Boat Docks", "Valanaar first ship")
    equal(second.title:GetText(), "Skywatcher Plateau Boat Docks", "Valanaar second ship")
    world, zone, sub, x, y = 0, "Stormwind City", "Trade District", -8860, 630
    boats:Refresh()
    equal(bar.title:GetText(), "Auberdine Boat Docks", "Stormwind city boat")
    equal(second:IsShown(), false, "single city boat")
    world, zone, sub, x, y = 1, "Darnassus", "Temple Gardens", 9900, 2300
    boats:Refresh()
    equal(bar:IsShown(), true, "Darnassus districts")
    equal(boats.current.port.area, 702, "Darnassus shows Rut'theran departure")
    zone, sub, x, y = "Teldrassil", "Village de Rut'theran", 8690, 980
    boats:Refresh()
    equal(bar:IsShown(), true, "localized Rut'theran Village")
    sub, x, y = "Dolanaar", 9800, 900
    bar:OnEvent("ZONE_CHANGED")
    equal(bar:IsShown(), false, "no boat across Teldrassil")
    sub = {secret=true}
    boats:Refresh()
    equal(bar:IsShown(), false, "restricted subzone")
    zone, sub, x, y = "Darkshore", "Auberdine", 6450, 510
    boats:Refresh()
    Suite.db.transportTimers = false
    boats:Apply()
    equal(bar:IsShown() or second:IsShown() or third:IsShown(), false, "master switch hides stack")
    Suite.db.transportTimers = true
    boats:Apply()
    equal(third:IsShown(), true, "master switch restores town preference")
    Suite.db.cityBoatTimers = false
    boats:Apply()
    equal(bar:IsShown() or second:IsShown() or third:IsShown(), false, "opt out hides stack")
    GetSubZoneText, GetRealZoneText, GetZoneText, C_Map, IsShiftKeyDown = oldSub, oldReal, oldZone, oldMap, oldShift
end
x, y = 6503.06, 806.36
IsSwimming = function() return true end
boats:Refresh()
equal(bar:IsShown(), false, "swimming under dock")
IsSwimming = function() return false end
bar:OnEvent("PLAYER_STOPPED_MOVING")
local timer = boats.timer
Suite.db.transportTimers = false
boats:Apply()
equal(timer.cancelled, true, "cancel on disable")
equal(bar:IsShown(), false, "hide on disable")
local oldGUID, oldRange, oldFall, oldPlates = UnitGUID, CheckInteractDistance, IsFalling, C_NamePlate
local z, master, inRange, falling = 0, 9564, false, false
UnitPosition = function() return x, y, z, world end
UnitGUID = function(unit)
    if unit == "mouseover" and master then return "Creature-0-1-2-3-" .. master .. "-123" end
end
CheckInteractDistance = function(unit, index) return index == 2 and inRange end
IsFalling = function() return falling end
C_NamePlate = nil
Suite.db.transportTimers = true
boats:Apply()
equal(bar:IsShown(), true, "shared switch still shows boats")
x, y = 1331.11, -4649.45
boats:Refresh()
equal(bar:IsShown(), false, "under platform with zero altitude and distant NPC")
inRange, master = true, 12136
boats:Refresh()
equal(bar:IsShown(), false, "other master cannot confirm platform")
master = 9564
boats:Refresh()
equal(bar.title:GetText(), "Undercity Zeppelin Tower", "Durotar south platform")
equal(bar.width < 240 and bar.time.point[1] == "BOTTOM", true, "compact zeppelin with centered clock")
equal(bar.fill.width <= bar.width, true, "zeppelin progress stays inside bar")
master = nil
boats:Refresh(true)
CheckBoarding("Departs", "1:02", "can move mouse to sync zeppelin")
falling = true
boats:Refresh()
equal(bar:IsShown(), false, "fall clears confirmation")
falling = false
boats:Refresh()
equal(bar:IsShown(), false, "no stale confirmation after landing")
C_NamePlate = { GetNamePlates = function() return {{ GetUnit = function() return "nameplate1" end }} end }
UnitGUID = function(unit) if unit == "nameplate1" then return "Creature-0-1-2-3-9564-123" end end
boats:Refresh()
equal(bar:IsShown(), true, "friendly nameplate automatically confirms platform")
z = {secret = true}
boats:Refresh()
equal(bar:IsShown(), false, "restricted height")
x, y, z = 1354.03, -4642.61, 24
boats:Refresh()
equal(bar:IsShown(), false, "below north platform")
z = 53.63
boats:Refresh()
equal(bar.title:GetText(), "Grom'gol Zeppelin Tower", "north platform with altitude")
x, y = 1342, -4646
boats:Refresh()
equal(bar:IsShown(), false, "between platforms")
z = 0
C_NamePlate = nil
x = 1390
SlashCmdList.WOWFOREVERSUITE("dock Undercity")
equal(bar.title:GetText(), "Undercity Zeppelin Tower", "named zeppelin approach")
x, y, z = 1354.03, -4642.61, 53.63
boats:Refresh()
equal(bar.title:GetText(), "Grom'gol Zeppelin Tower", "confirmed platform overrides custom range")
x, y, z = 1331.11, -4649.45, 0
boats:Refresh()
equal(bar:IsShown(), true, "custom approach includes tower base")
SlashCmdList.WOWFOREVERSUITE("dock reset")
equal(bar:IsShown(), false, "custom range never confirms platform")
world, x, y, z, now = 369, -20, 10, 0, 1796741760
boats:Refresh()
equal(bar:IsShown(), true, "shared switch includes Ironforge center platform")
equal(bar.title:GetText(), "Next tram to Stormwind (far side)", "prefer boarding car")
CheckBoarding("Departs", "0:12", "far side dwell")
now = now + 12
boats:Refresh()
equal(bar.title:GetText(), "Next tram to Stormwind (portal side)", "center switches after departure")
equal(bar.title.width >= bar.title:GetUnboundedStringWidth(), true, "tram platform fits above countdown")
equal(bar.time.point[1], "BOTTOM", "tram clock inside fill")
CheckBoarding("Arrives", "1:00", "next center arrival")
x = -59
boats:Refresh()
equal(bar.title:GetText(), "Next tram to Stormwind (portal side)", "far platform points across to earlier tram")
CheckBoarding("Arrives", "1:00", "same ETA across platforms")
x = 16
now = 1796741844
boats:Refresh()
equal(bar.title:GetText(), "Next tram to Stormwind (far side)", "portal platform switches after departure")
CheckBoarding("Arrives", "0:59", "far track arrives first")
for _, point in ipairs({
    { 5.1, 8, 0, "aboard portal car" }, { -46.4, 11, 0, "far track pit" },
    { 45, 8, 0, "entrance" }, { -20, 73, 0, "ramp" }, { -20, 1200, 0, "tunnel" },
    { -20, 2492, -13.86, "below platform" }, { 45, 2550, 0, "Stormwind entrance" },
    { -20, 1250, 0, "before midpoint" }, { -20, 1251, 0, "at midpoint" },
}) do
    x, y, z = point[1], point[2], point[3]
    boats:Refresh()
    equal(bar:IsShown(), true, "tram visible at " .. point[4])
    equal(boats.current.destination, y < 1251 and "Stormwind" or "Ironforge", "nearest station at " .. point[4])
end
for _, point in ipairs({
    { -20, 2492, -4.3, "wrong world", 0 },
    { -20, {secret = true}, 0, "restricted station" },
    { {secret = true}, 2492, 0, "restricted location" },
}) do
    x, y, z, world = point[1], point[2], point[3], point[5] or 369
    boats:Refresh()
    equal(bar:IsShown(), false, "tram hidden at " .. point[4])
end
x, y, z, now = -20, 2492, -4.3, 1796741772
boats:Refresh()
equal(bar.title:GetText(), "Next tram to Ironforge (far side)", "Stormwind center platform")
boats:Refresh(true)
CheckBoarding("Departs", "0:13", "sync displayed far car")
x = 17
boats:Refresh()
equal(bar.title:GetText(), "Next tram to Ironforge (far side)", "boarding car across from portal platform")
CheckBoarding("Departs", "0:13", "sync follows the displayed track")
now = now + 13
boats:Refresh()
equal(bar.title:GetText(), "Next tram to Ironforge (portal side)", "switch after corrected departure")
CheckBoarding("Arrives", "1:58", "sync leaves portal track unchanged")
falling = true
boats:Refresh()
equal(bar:IsShown(), true, "falling off tram platform")
Suite.db.transportTimers = false
boats:Apply()
equal(boats.timer, nil, "tram timer cancelled")
UnitGUID, CheckInteractDistance, IsFalling, C_NamePlate = oldGUID, oldRange, oldFall, oldPlates
UnitPosition, GetServerTime, C_Timer, IsSwimming = oldPosition, oldClock, oldTimer, oldSwim
Suite.db = oldDB
