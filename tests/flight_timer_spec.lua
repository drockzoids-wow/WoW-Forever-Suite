local Suite, equal = ...
local transport, flight, oldDB = Suite.BoatTimer, Suite.FlightTimer, Suite.db
local names = { "WoWForeverSuiteCharDB", "GetTime", "UnitPosition", "UnitOnTaxi", "C_Timer", "GetNumRoutes",
    "GetTaxiMapID", "TaxiGetNodeSlot", "C_TaxiMap", "TakeTaxiNode", "TaxiRequestEarlyLanding", "C_Traits" }
local old = {}
for _, key in ipairs(names) do old[key] = _G[key] end
local now, airborne, fast = 1000, false, false
local nodes = {
    { slotIndex=1, nodeID=2, name="Stormwind" }, { slotIndex=2, nodeID=4, name="Sentinel Hill, Westfall" },
    { slotIndex=3, nodeID=5, name="Lakeshire" }, { slotIndex=4, nodeID=12, name="Darkshire" }
}
GetTime = function() return now end
UnitOnTaxi = function() return airborne end
local x, y, world = -7516, 2737, 0
local function Position() return x, y, 0, world end
UnitPosition = Position
local function Timer(delay, callback)
    return { delay=delay, callback=callback, Cancel=function(self) self.cancelled=true end }
end
C_Timer = { NewTimer = Timer, NewTicker = Timer }
C_Traits = { GetConfigIDByTreeID=function() return 1 end, GetNodeInfo=function() return {activeRank=fast and 1 or 0} end }
GetNumRoutes = function(slot) return slot - 1 end
GetTaxiMapID = function() return 1415 end
TaxiGetNodeSlot = function(_, i, from) return from and i or i + 1 end
C_TaxiMap = { GetAllTaxiNodes = function() return nodes end }
TakeTaxiNode = function() end
TaxiRequestEarlyLanding = function() end
WoWForeverSuiteCharDB = {}
Suite.db = { transportTimers=true }
transport:Apply()
local bar = transport.bar
equal(bar:IsShown(), false, "no transport bar at rest")
bar:OnEvent("PLAYER_STOPPED_MOVING")
equal(transport.timer, nil, "no taxi timer at rest")
TakeTaxiNode(4)
equal(bar:IsShown(), false, "route choice alone stays hidden")
now = now + 6
transport:Poll()
equal(flight.active, nil, "failed booking expires")
local function Start(slot)
    airborne = false
    TakeTaxiNode(slot)
    airborne = true
    bar:OnEvent("PLAYER_CONTROL_LOST")
    equal(bar:IsShown(), true, "visible on taxi")
end
local function Land()
    airborne = false
    bar:OnEvent("PLAYER_CONTROL_GAINED")
    equal(bar:IsShown(), false, "hide on landing")
    equal(WoWForeverSuiteCharDB.activeFlight, nil, "clear landed flight")
end
Start(4)
equal(bar.title:GetText(), "Arrive at Darkshire", "final destination")
bar:OnMouseDown("LeftButton")
bar:OnDragStart()
bar:OnDragStop()
equal(bar.point[1], "CENTER", "flight bar can be moved during a taxi ride")
equal(bar.time:GetText(), "4:27", "include all legs")
equal(bar.distance:GetText(), "5000 yd", "straight line to final stop while time includes all legs")
equal(bar.distance:IsShown(), true, "booked flight shows yardage")
equal(bar.phase:IsShown(), false, "flight hides boarding phase")
equal(bar.title.point[1], "TOP", "destination centered above progress")
local function CheckHalves()
    local quarter = (bar.width - 10) / 4
    equal(bar.distance.justifyH, "CENTER", "center yardage text")
    equal(bar.time.justifyH, "CENTER", "center clock text")
    equal(bar.distance.point[2], -quarter, "yardage centered in left half")
    equal(bar.time.point[2], quarter, "clock centered in right half")
    equal(bar.distance.width, bar.time.width, "equal value columns")
end
CheckHalves()
equal(bar.fill.width, bar.width - 10, "flight starts with full inset progress")
equal(bar.distance.textColor[2] < bar.time.textColor[2], true, "orange yardage and gold time are distinct")
equal(bar.distance.width + bar.time.width + 20 <= bar.width and bar.width < 160, true, "compact flight row with gap and margins")
equal(bar.distance.width >= #"12345 yd" * 7.5 and bar.time.width >= #"12:34" * 7.5, true, "long distance and time fit")
equal(bar.time.fontSize > bar.title.fontSize and bar.distance.fontSize == bar.time.fontSize, true, "flight values lead the heading")
local ticker = flight.distanceTicker
equal(ticker.delay, 0.1, "distance refreshes ten times a second")
equal(transport.timer.delay, 0.5, "flight checks keep their slower cadence")
x, y = -7519, 2733
ticker.callback()
equal(bar.distance:GetText(), "4995 yd", "movement updates yards independently of elapsed time")
world = 1
ticker.callback()
equal(bar.distance:IsShown(), false, "unrelated worlds have no direct distance")
equal(bar.time.point[1], "BOTTOM", "center time without yardage")
equal(bar.time.point[2], 0, "standalone clock at midpoint")
equal(bar.time.width, bar.title.width, "standalone clock has room for status messages")
world, x = 0, {secret=true}
ticker.callback()
equal(bar.distance:IsShown(), false, "restricted position hides distance")
x, y = -9429, 2639
now = now + 10
TaxiRequestEarlyLanding()
equal(bar.title:GetText(), "Arrive at Sentinel Hill", "get off before first connection")
equal(bar.time:GetText(), "1:08", "early landing retains elapsed time")
equal(bar.distance:GetText(), "2000 yd", "early landing immediately switches to first stop")
equal(ticker.cancelled, true, "previous destination ticker cancelled")
TaxiRequestEarlyLanding()
equal(#flight.active.legs, 1, "repeat request cannot extend itinerary")
Land()
equal(flight.distanceTicker, nil, "landing stops fast updates")
nodes[1].nodeID, nodes[2].nodeID = 11, 21
x, y = -6632, -1185
Start(2)
equal(bar.distance:GetText(), "1000 yd", "one-yard catalog rounding preserves the landing point")
Land()
nodes[1].nodeID, nodes[2].nodeID = 2, 4
x, y = -8116, 1937
Start(4)
now = now + 90
local function Reload()
    flight:Restore(WoWForeverSuiteCharDB.activeFlight)
    flight.active = nil
    WoWForeverSuiteCharDB = {}
    bar:OnEvent("PLAYER_ENTERING_WORLD")
end
do
    local original, active, saved = UnitOnTaxi, flight.active, WoWForeverSuiteCharDB.activeFlight
    UnitOnTaxi = function() error("temporary taxi failure") end
    transport:Poll()
    equal(flight.active, active, "an API exception keeps the active route")
    equal(WoWForeverSuiteCharDB.activeFlight, saved, "an API exception keeps the recovery record")
    equal(bar:IsShown(), false, "unknown taxi status hides uncertain timing")
    equal(transport.timer ~= nil, true, "a temporary failure schedules recovery")
    UnitOnTaxi = function() return {secret=true} end
    transport.timer.callback()
    equal(flight.active, active, "restricted taxi status is not a landing")
    UnitOnTaxi = original
    transport.timer.callback()
    equal(bar:IsShown(), true, "the next readable poll restores the flight bar without a reload")
    equal(bar.time:GetText(), "2:57", "recovery retains the original departure time")
    UnitOnTaxi = function() return nil end
    Reload()
    equal(WoWForeverSuiteCharDB.activeFlight ~= nil, true, "unavailable world-entry status preserves the saved itinerary")
    now = now + 6
    transport:Poll()
    equal(transport.timer, nil, "persistent failures stop polling until a transport event")
    UnitOnTaxi = original
    bar:OnEvent("PLAYER_STARTED_MOVING")
    equal(bar.title:GetText(), "Arrive at Darkshire", "taxi confirmation recovers the final destination")
    equal(bar.distance:GetText(), "4000 yd", "recovery uses current position")
    Land()
    Start(4)
    now = now + 90
end
Reload()
equal(bar.title:GetText(), "Arrive at Darkshire", "reload on second leg")
x, y = -7633, 162
TaxiRequestEarlyLanding()
equal(bar.title:GetText(), "Arrive at Lakeshire", "request after connection")
equal(bar.time:GetText(), "1:56", "second stop remaining time")
Reload()
equal(bar.title:GetText(), "Arrive at Lakeshire", "early landing survives reload")
equal(bar.distance:GetText(), "3000 yd", "reloaded early landing uses the new destination")
Land()
Start(4)
now = now + 71
UnitPosition = function() return -10536, 1032, 0, 0 end
TaxiRequestEarlyLanding()
equal(bar.title:GetText(), "Arrive at Lakeshire", "second leg position corrects slow clock")
Land()
UnitPosition = Position
x, y = -9429, 2639
fast = true
Start(2)
TaxiRequestEarlyLanding()
equal(bar.time:GetText(), "1:05", "Frequent Flier direct route")
equal(bar.distance:GetText(), "2000 yd", "flight speed does not change direct distance")
now = now + 70
transport:Poll()
equal(bar.time:GetText(), "Landing soon", "overdue estimate avoids a negative timer")
equal(bar.distance:IsShown(), false, "overdue estimate hides stale distance")
Land()
nodes[3].nodeID = {secret=true}
TakeTaxiNode(4)
equal(flight.active, nil, "restricted intermediate node")
nodes[3].nodeID = 9999
TakeTaxiNode(4)
equal(flight.active, nil, "no partial countdown for missing leg")
Start(2)
Suite.db.transportTimers = false
transport:Apply()
equal(bar:IsShown(), false, "disable during flight")
equal(transport.timer, nil, "no remaining flight timer")
equal(flight.distanceTicker, nil, "disabling transport cancels distance ticker")
Suite.db.transportTimers = true
transport:Apply()
equal(bar:IsShown(), true, "reenable on taxi")
equal(bar.title:GetText(), "Arrive at Sentinel Hill", "recover active booking")
Land()
Suite.db.transportTimers = false
transport:Apply()
fast, nodes[3].nodeID = false, 5
TakeTaxiNode(4)
equal(flight.active, nil, "disabled hook does not start timer")
equal(transport.timer, nil, "no polling for disabled booking")
equal(WoWForeverSuiteCharDB.activeFlight, nil, "no saved trip while off")
airborne, now = true, now + 90
Suite.db.transportTimers = true
transport:Apply()
equal(bar.title:GetText(), "Arrive at Darkshire", "enable after takeoff retains final destination")
equal(bar.time:GetText(), "2:57", "late enable deducts elapsed flight")
TaxiRequestEarlyLanding()
equal(bar.title:GetText(), "Arrive at Lakeshire", "late enable supports next stop")
Land()
airborne = true
local samples = 0
UnitPosition = function() samples = samples + 1; return -9944, 636, 0, 0 end
transport:Poll()
equal(bar:IsShown(), true, "taxi without booking still shows bar")
equal(bar.time:GetText(), "ETA unknown", "no guessed ETA from one sample")
equal(bar.distance:IsShown(), false, "no guessed yardage from one sample")
now = now + 1
transport:Poll()
equal(samples, 1, "countdown refresh does not repeat flight search")
now = now + 1
UnitPosition = function() return -9989, 674, 0, 0 end
transport:Poll()
equal(bar.title:GetText(), "Next stop", "identify current leg only")
equal(bar.time:GetText(), "0:30", "remaining time to next stop")
equal(bar.distance:GetText(), "737 yd", "sampled leg shows straight-line distance to next stop")
equal(bar.distance:IsShown(), true, "matching a route reveals yardage")
Land()
local long = "A very long flight destination name"
bar:SetTravelLayout(true, long)
bar:ShowYards(true)
bar:SetProgress(1, 60)
CheckHalves()
equal(bar.title.width >= bar.title:GetUnboundedStringWidth(), true, "wide destination expands the heading")
bar:SetTravelLayout(false, "Auberdine Boat Docks")
bar:SetProgress(30, 60)
equal(bar.fill.width, (bar.width - 10) / 2, "dock fill uses new inset width")
equal(bar.time.point[2], (bar.width - 10) / 4, "dock clock in right half after flight")
equal(bar.title.point[1], "TOP", "dock keeps heading above progress")
equal(bar.distance:IsShown(), false, "dock layout drops flight yardage")
equal(bar.phase:IsShown(), true, "dock restores phase after flight")
equal(bar.phase.textColor[2] < bar.time.textColor[2], true, "orange phase and gold countdown")
Suite.db.transportTimers = false
transport:Apply()
flight.hooked = nil
Suite.db = oldDB
for _, key in ipairs(names) do _G[key] = old[key] end
