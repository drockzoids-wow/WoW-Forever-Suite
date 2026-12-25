local _, Suite = ...
local Boats = {}
Suite.BoatTimer = Boats
table.insert(Suite.modules, Boats)

-- Landing positions and estimated server-clock departures adapted from
-- DockWatch 3.1.5, DockWatchPaths.lua (license below). One outbound stop per berth.
local docks = {}
local function Route(period, ...)
    local route = { period = period, correction = 0 }
    for _, stop in ipairs({...}) do
        local world, x, y, destination, departure, wait, master, height = unpack(stop)
        docks[world] = docks[world] or {}
        table.insert(docks[world], { route = route, x = x, y = y, destination = destination,
            arrival = departure - wait, wait = wait, master = master, height = height })
    end
end

Route(486.20714,
    { 1, 6405.3, 826.8, "Menethil Harbor", 1796741787.614, 61 },
    { 0, -3712.8, -574.3, "Southshore", 1796741440.874, 60.61 },
    { 0, -1095.7, -550.7, "Auberdine", 1796741643.013, 61.1 })
Route(329.315199,
    { 0, -3904.3, -591.8, "Theramore", 1796741807.219, 61.1 },
    { 1, -4017.4, -4746.8, "Menethil Harbor", 1796741641.587, 60.5 })
Route(350.82235,
    { 0, -14277.4, 570.9, "Ratchet", 1796741660.719, 61.1 },
    { 1, -998.1, -3836, "Booty Bay", 1796741844.668, 61.2 })
Route(246.63489,
    { 0, -8645.5, 1333.2, "Auberdine", 1796741831.845, 61 },
    { 1, 6547.4, 949.1, "Stormwind", 1796741704.577, 61.2 })
Route(316.10283,
    { 1, 6590, 765.8, "Rut'theran Village", 1796741818.153, 60.9 },
    { 1, 8547.3, 1019.6, "Auberdine", 1796741653.900, 61 })
Route(358.8131,
    { 0, 543.5, 429.5, "Valanaar", 1796741774.050, 61 },
    { 2991, 1851.8, 570.6, "Dalaran", 1796741582.850, 60.9 })
Route(347,
    { 2991, 1941.5, 1001.7, "Skywatcher Plateau", 1796741896.068, 31 },
    { 1, -793.8, 347.3, "Valanaar", 1796741762.676, 61.2 })
Route(271.032414,
    { 0, -8190.7, -5720.7, "Steamwheedle Port", 1796741729.662, 60.6 },
    { 1, -6936, -4943.3, "Powderfuse Port", 1796741864.226, 61.1 })
Route(317.0442,
    { 1, -4353.6, 2446.1, "Feathermoon", 1796741884.344, 61.05 },
    { 1, -4199.3, 3281.1, "Forgotten Coast", 1796741764.236, 61.03 })

-- Use the stationary master's platform coordinates, not the airship's center.
-- ClassicDB 1.12.1 z2815 creature positions, pending live Forever verification.
Route(356.2872,
    { 0, 2064.01, 288.57, "Orgrimmar", 1796741731.305, 61, 9566, 97.11 },
    { 1, 1331.11, -4649.45, "Undercity", 1796741896.673, 61.1, 9564, 53.63 })
Route(303.4662,
    { 0, -12441.3, 215.018, "Orgrimmar", 1796741837.798, 60.7, 3149, 31.32 },
    { 1, 1354.03, -4642.61, "Grom'gol", 1796741699.349, 61, 12136, 53.63 })
Route(335.2972,
    { 0, -12417.8, 208.329, "Undercity", 1796741574.537, 61, 12137, 31.32 },
    { 0, 2054.57, 241.679, "Grom'gol", 1796741753.815, 60.9, 3150, 99.85 })

local function Number(v)
    return Suite.IsReadable(v) and type(v) == "number" and math.abs(v) < math.huge
end

local function Blocked(fn, ...)
    if type(fn) ~= "function" then return false end
    local ok, active = pcall(fn, ...)
    return not ok or not Suite.IsReadable(active) or active
end

local function Read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and Suite.IsReadable(value) then return value end
end

local function MasterNear(unit, master)
    if type(unit) ~= "string" then return false end
    local guid = Read(UnitGUID, unit)
    if type(guid) ~= "string" or tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) ~= master then return false end
    return Read(CheckInteractDistance, unit, 2)
end

local function OnPlatform(dock, z)
    if Blocked(IsFalling) or not Suite.IsReadable(z) then return false end
    if Number(z) and z ~= 0 then return math.abs(z - dock.height) <= 2 end
    -- UnitPosition usually supplies a zero placeholder. A short NPC range
    -- check confirms the upper level. Keep that confirmation within this pad
    -- so moving the mouse off the master to click the bar doesn't hide it.
    if Boats.current == dock then return true end
    if InCombatLockdown() or not CheckInteractDistance then return false end
    for _, unit in ipairs({ "mouseover", "target", "softinteract", "npc", "focus" }) do
        if MasterNear(unit, dock.master) then return true end
    end
    local plates = Read(C_NamePlate and C_NamePlate.GetNamePlates)
    if type(plates) == "table" then
        for _, plate in ipairs(plates) do
            if Suite.IsReadable(plate) and plate and MasterNear(Read(plate.GetUnit, plate), dock.master) then return true end
        end
    end
    return false
end

-- DockWatch 3.1.5 TRAM_PATHS. Each track has its own departure clock.
local function TramTrack(side, ironforge, stormwind)
    local route = { period = 143.333, correction = 0 }
    return {
        { route = route, side = side, destination = "Stormwind", arrival = ironforge - 12.29, wait = 12.29 },
        { route = route, side = side, destination = "Ironforge", arrival = stormwind - 12.07, wait = 12.07 },
    }
end
local portal = TramTrack("portal", 1796741843.537, 1796741771.371)
local far = TramTrack("far", 1796741771.080, 1796741843.246)

local function TramPlatform(x, y, z)
    -- The Y axis runs along the tunnel. Limit detection to the boarding
    -- length at each terminal, excluding the ramps beyond the car stops.
    local station
    if y >= -23 and y <= 43 then station = 1
    elseif y >= 2459 and y <= 2525 then station = 2
    else return nil, y < 150 or y > 2350 end
    if Blocked(IsFalling) or not Suite.IsReadable(z) then return nil, true end
    if Number(z) and z ~= 0 and math.abs(z + 4.3) > 2 then return nil, true end
    -- Rail centers run at X = 5.1 and -46.4. Keep the car and pit lanes
    -- clear even when the client reports zero for elevation.
    if x >= 12 and x <= 23 then return portal[station], true end
    if x >= -64 and x <= -53 then return far[station], true end
    if x >= -39 and x <= -2 then return portal[station], true, far[station] end
    return nil, true
end

local function Nearby()
    if not UnitPosition or Blocked(UnitOnTaxi, "player") or Blocked(IsFlying) or Blocked(IsSwimming) then return end
    local ok, x, y, z, world = pcall(UnitPosition, "player")
    if not ok or not Number(world) or not Number(x) or not Number(y) then return end
    if world == 369 then return TramPlatform(x, y, z) end
    if not docks[world] then return end
    local nearest, distance = nil, math.huge
    for _, dock in ipairs(docks[world]) do
        local squared = (dock.x - x)^2 + (dock.y - y)^2
        if squared < distance then nearest, distance = dock, squared end
    end
    if nearest and nearest.master then
        if distance <= 10^2 then
            if OnPlatform(nearest, z) then return nearest end
            return nil, true, nil, true
        end
    elseif distance <= 24^2 then return nearest end
    return nil, distance <= 150^2
end

local function Elapsed(dock, now)
    local route = dock.route
    return ((now - dock.arrival) % route.period - route.correction) % route.period
end

function Boats:Refresh(sync)
    local flying, retry = Suite.FlightTimer:Display(self.bar)
    if flying then
        self.current = nil
        return 0.5
    end
    if Suite.FlightTimer.distanceTicker or Suite.FlightTimer.landingPoint then Suite.FlightTimer:StopDistance(self.bar) end
    if retry ~= nil then
        self.current = nil
        self.bar:Hide()
        if retry then return 0.5 end
        return
    end
    local dock, close, other, nearMaster = Nearby()
    local now = dock and GetServerTime and GetServerTime()
    if not Number(now) or now <= 0 then
        self.current = nil
        self.bar:Hide()
        if Suite.FlightTimer.active then return 0.5 end
        if self.moving then return close and 0.5 or 2 end
        if nearMaster then return 1 end
        return
    end
    if other then
        -- Prefer a car already boarding. Otherwise the longer elapsed time
        -- means the next arrival is sooner (both tracks have equal periods).
        local a, b = Elapsed(dock, now), Elapsed(other, now)
        local keepDisplayed = sync and self.current == dock
        if (sync and self.current == other) or
            (not keepDisplayed and a >= dock.wait and (b < other.wait or b > a)) then
            dock, other = other, dock
        end
    end
    local route = dock.route
    if sync and self.current == dock then
        route.correction = (now - dock.arrival) % route.period
    end
    self.current = dock
    local elapsed = Elapsed(dock, now)
    local boarding = elapsed < dock.wait
    local remaining = (boarding and dock.wait or route.period) - elapsed
    local seconds = math.ceil(remaining)
    self.bar:SetFlightLayout(false)
    if dock.side then
        self.bar.title:SetText(dock.destination .. " tram (" .. dock.side .. " side)")
    else
        self.bar.title:SetText((dock.master and "Zeppelin to " or "Boat to ") .. dock.destination)
    end
    self.bar.time:SetText(string.format("%s ~%d:%02d", boarding and "Departs" or "Arrives",
        math.floor(seconds / 60), seconds % 60))
    local maximum = boarding and dock.wait or route.period - dock.wait
    if other and not boarding then
        maximum = remaining + math.min(elapsed - dock.wait, Elapsed(other, now) - other.wait)
    end
    self.bar.track:Update(remaining, maximum)
    self.bar:Show()
    return self.moving and 0.5 or 1
end

function Boats:Place()
    if self.dragging then return end
    Suite.AfterCombat("transportTimerPosition", function()
        local bar, saved = self.bar, Suite.db.transportTimerPosition
        bar:ClearAllPoints()
        if Suite.IsReadable(saved) and type(saved) == "table"
            and Number(saved.x) and saved.x >= 0 and saved.x <= 1
            and Number(saved.y) and saved.y >= 0 and saved.y <= 1 then
            bar:SetPoint("CENTER", UIParent, "BOTTOMLEFT", saved.x * UIParent:GetWidth(), saved.y * UIParent:GetHeight())
        else
            bar:SetPoint("TOP", UIParent, "TOP", 0, -148)
        end
    end)
end

function Boats:StopDrag(save)
    if not self.dragging then return end
    self.dragging = nil
    self.bar:StopMovingOrSizing()
    if save and not InCombatLockdown() then
        local x, y = self.bar:GetCenter()
        local w, h = UIParent:GetWidth(), UIParent:GetHeight()
        if Number(x) and Number(y) and Number(w) and w > 0 and Number(h) and h > 0 then
            Suite.db.transportTimerPosition = {
                x = math.max(0, math.min(1, x / w)), y = math.max(0, math.min(1, y / h)),
            }
        end
    end
    self:Place()
end

function Boats:Build()
    local bar = CreateFrame("Button", nil, UIParent)
    self.bar = bar
    local width = 400
    bar:SetSize(width, 32)
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:RegisterForDrag("LeftButton")
    bar:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    bar:SetScript("OnMouseDown", function() self.dragged = nil end)
    bar:SetScript("OnDragStart", function()
        if self.dragging or InCombatLockdown() then return end
        self.dragging, self.dragged = true, true
        bar:StartMoving()
    end)
    bar:SetScript("OnDragStop", function() self:StopDrag(true) end)
    bar:SetScript("OnHide", function() self:StopDrag(false) end)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.045, 0.075, 0.10, 0.94)
    bar.title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    bar.title:SetPoint("LEFT", 10, 1)
    bar.title:SetJustifyH("LEFT")
    bar.title:SetWordWrap(false)
    bar.title:SetTextColor(1, 1, 1)
    bar.distance = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    bar.distance:SetPoint("CENTER", 0, 1)
    bar.distance:SetWidth(84)
    bar.distance:SetJustifyH("CENTER")
    bar.distance:SetWordWrap(false)
    bar.distance:SetTextColor(1, 0.58, 0.28)
    bar.time = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    bar.time:SetPoint("RIGHT", -10, 1)
    bar.time:SetJustifyH("RIGHT")
    bar.time:SetWordWrap(false)
    function bar:SetFlightLayout(flying)
        if self.flying == flying then return end
        self.flying = flying
        self.title:SetWidth(flying and 142 or 254)
        self.time:SetWidth(flying and 142 or 120)
        if flying then
            self.time:SetTextColor(1, 0.85, 0.27)
        else
            self.distance:Hide()
            self.time:SetTextColor(unpack(Suite.Theme.accent))
        end
    end
    bar:SetFlightLayout(false)
    bar.track = Suite.Theme:Progress(bar, width, 29)
    bar:SetScript("OnClick", function(_, button)
        if self.dragged then return end
        if button == "RightButton" and Read(IsControlKeyDown) and not InCombatLockdown() then
            Suite.db.transportTimerPosition = {}
            self:Place()
        elseif button == "LeftButton" and Read(IsShiftKeyDown) then
            self:Refresh(true)
        end
    end)
    bar:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            self:StopDrag(false)
            return
        elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
            self:Place()
            return
        elseif event == "PLAYER_ENTERING_WORLD" then
            Suite.FlightTimer:Resume()
            local speed = Read(GetUnitSpeed, "player")
            self.moving = Number(speed) and speed > 0
        elseif event == "PLAYER_STARTED_MOVING" then
            self.moving = true
        elseif event == "PLAYER_STOPPED_MOVING" or event == "PLAYER_CONTROL_GAINED" then
            self.moving = false
        end
        self:Poll(event == "PLAYER_LEAVING_WORLD")
    end)
    bar:Hide()
end

function Boats:Poll(stop)
    if self.timer then self.timer:Cancel(); self.timer = nil end
    if stop then
        Suite.FlightTimer:StopDistance(self.bar)
        self.current = nil
        self.bar:Hide()
        return
    end
    local delay = self:Refresh()
    if not delay then return end
    self.timer = C_Timer.NewTimer(delay, function()
        self.timer = nil
        self:Poll()
    end)
end

function Boats:Apply()
    Suite.pending.transportTimers = nil
    local enabled = Suite.IsReadable(Suite.db.transportTimers) and Suite.db.transportTimers == true
    Suite.FlightTimer:Configure(enabled)
    if not enabled then
        if self.bar then self.bar:UnregisterAllEvents(); self:Poll(true) end
        return
    end
    Suite.AfterCombat("transportTimers", function()
        if not self.bar then self:Build() end
        self:Place()
        self.bar:RegisterEvent("PLAYER_REGEN_DISABLED")
        self.bar:RegisterEvent("UI_SCALE_CHANGED")
        self.bar:RegisterEvent("DISPLAY_SIZE_CHANGED")
        local speed = Read(GetUnitSpeed, "player")
        self.moving = Number(speed) and speed > 0
        self.bar:RegisterEvent("PLAYER_STARTED_MOVING")
        self.bar:RegisterEvent("PLAYER_STOPPED_MOVING")
        self.bar:RegisterEvent("PLAYER_LEAVING_WORLD")
        self.bar:RegisterEvent("PLAYER_ENTERING_WORLD")
        self.bar:RegisterEvent("PLAYER_CONTROL_LOST")
        self.bar:RegisterEvent("PLAYER_CONTROL_GAINED")
        self:Poll()
    end)
end

--[[
MIT License

Copyright (c) 2026 Wyveryx

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
]]
