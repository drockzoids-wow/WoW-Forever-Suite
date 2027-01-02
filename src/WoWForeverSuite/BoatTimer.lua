local addonName, Suite = ...
local Boats = {}
Suite.BoatTimer = Boats
table.insert(Suite.modules, Boats)

-- Landing positions and estimated server-clock departures adapted from
-- DockWatch 3.1.5, DockWatchPaths.lua (license below). One outbound stop per berth.
local docks, ports = {}, {}
-- Forever AreaTable IDs for departure towns and their associated areas.
local towns = {
    [442] = "Auberdine", [150] = "Menethil Harbor", [271] = "Southshore",
    [513] = "Theramore Isle", [35] = "Booty Bay", [392] = "Ratchet",
    [1519] = "Stormwind City", [702] = "Rut'theran Village", [279] = "Dalaran",
    [16638] = "Valanaar", [17045] = "Skywatcher Plateau", [16727] = "Powderfuse Port",
    [977] = "Steamwheedle Port", [1108] = "The Forgotten Coast", [1116] = "Feathermoon Stronghold",
    [1657] = "Darnassus", [17203] = "Stormwind Harbor", [16628] = "Valanaar Skydocks",
    [16544] = "City of Dalaran",
}
local auberdine = {}
local function Route(period, ...)
    local route = { period = period, correction = 0 }
    for _, stop in ipairs({...}) do
        local world, x, y, destination, departure, wait, master, height = unpack(stop)
        docks[world] = docks[world] or {}
        local dock = { route = route, x = x, y = y, destination = destination,
            arrival = departure - wait, wait = wait, master = master, height = height }
        if stop.pier then auberdine[stop.pier] = dock end
        dock.key = world .. "/" .. x .. "/" .. y
        if stop.port then
            local port = ports[stop.port] or { area = stop.port, world = world }
            ports[stop.port] = port
            dock.port = port
            table.insert(port, dock)
        end
        table.insert(docks[world], dock)
    end
end

Route(486.20714,
    { 1, 6405.3, 826.8, "Menethil Harbor", 1796741787.614, 61, pier = "left", port = 442 },
    { 0, -3712.8, -574.3, "Southshore", 1796741440.874, 60.61, port = 150 },
    { 0, -1095.7, -550.7, "Auberdine", 1796741643.013, 61.1, port = 271 })
Route(329.315199,
    { 0, -3904.3, -591.8, "Theramore", 1796741807.219, 61.1, port = 150 },
    { 1, -4017.4, -4746.8, "Menethil Harbor", 1796741641.587, 60.5, port = 513 })
Route(350.82235,
    { 0, -14277.4, 570.9, "Ratchet", 1796741660.719, 61.1, port = 35 },
    { 1, -998.1, -3836, "Booty Bay", 1796741844.668, 61.2, port = 392 })
Route(246.63489,
    { 0, -8645.5, 1333.2, "Auberdine", 1796741831.845, 61, port = 1519 },
    { 1, 6547.4, 949.1, "Stormwind", 1796741704.577, 61.2, pier = "ahead", port = 442 })
Route(316.10283,
    { 1, 6590, 765.8, "Rut'theran Village", 1796741818.153, 60.9, pier = "right", port = 442 },
    { 1, 8547.3, 1019.6, "Auberdine", 1796741653.900, 61, port = 702 })
Route(358.8131,
    { 0, 543.5, 429.5, "Valanaar", 1796741774.050, 61, port = 279 },
    { 2991, 1851.8, 570.6, "Dalaran", 1796741582.850, 60.9, port = 16638 })
Route(347,
    { 2991, 1941.5, 1001.7, "Skywatcher Plateau", 1796741896.068, 31, port = 16638 },
    { 1, -793.8, 347.3, "Valanaar", 1796741762.676, 61.2, port = 17045 })
Route(271.032414,
    { 0, -8190.7, -5720.7, "Steamwheedle Port", 1796741729.662, 60.6, port = 16727 },
    { 1, -6936, -4943.3, "Powderfuse Port", 1796741864.226, 61.1, port = 977 })
Route(317.0442,
    { 1, -4353.6, 2446.1, "Feathermoon", 1796741884.344, 61.05, port = 1108 },
    { 1, -4199.3, 3281.1, "Forgotten Coast", 1796741764.236, 61.03, port = 1116 })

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

local function OnPlatform(dock, z, confirmed)
    if Blocked(IsFalling) or not Suite.IsReadable(z) then return false end
    if Number(z) and z ~= 0 then return math.abs(z - dock.height) <= 2 end
    -- UnitPosition usually supplies a zero placeholder. A short NPC range
    -- check confirms the upper level. Keep that confirmation within this pad
    -- so moving the mouse off the master to click the bar doesn't hide it.
    if confirmed == dock then return true end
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

local function TramStation(y)
    -- The two stops are centered at Y = 10 and 2492 on world 369.
    local station = y < 1251 and 1 or 2
    return portal[station], true, far[station]
end

-- Local axes from the Auberdine pier patrol (ClassicDB 38997). The shared
-- approach and first few yards around the junction don't identify a route.
local function AuberdinePier(x, y)
    local dx, dy = x - 6500, y - 794
    local across = 0.953 * dx - 0.303 * dy
    local ahead = 0.303 * dx + 0.953 * dy
    if math.abs(ahead) <= 8 then
        if across < -8 and across >= -100 then return auberdine.left end
        if across > 8 and across <= 94 then return auberdine.right end
    elseif ahead > 8 and ahead <= 162 and math.abs(across) <= 8 then
        return auberdine.ahead
    end
end

local function Position(allowSwimming)
    if not UnitPosition or Blocked(UnitOnTaxi, "player") or Blocked(IsFlying) then return end
    local ok, x, y, z, world = pcall(UnitPosition, "player")
    if not ok or not Number(world) or not Number(x) or not Number(y) then return end
    if not allowSwimming and world ~= 369 and Blocked(IsSwimming) then return end
    return x, y, z, world
end

local maxRange = 500
local function Closest(stops, x, y, destination, ranges)
    local nearest, distance = nil, math.huge
    for _, dock in ipairs(stops) do
        local squared = (dock.x - x)^2 + (dock.y - y)^2
        local radius = ranges and ranges[dock.key]
        if squared < distance and (not destination or dock.destination:lower() == destination)
            and (not ranges or (Number(radius) and radius > 0 and radius <= maxRange and squared <= radius^2)) then
            nearest, distance = dock, squared
        end
    end
    return nearest, distance
end

function Boats:SetRange(args)
    local reset = args == "reset" or args:match("^reset%s")
    local name = reset and args:sub(6):match("^%s*(.*)") or args
    local x, y, _, world = Position()
    if not docks[world] then return Suite.Print("Stand on land near a boat dock or zeppelin tower.") end
    local dock, distance = Closest(docks[world], x, y, name ~= "" and name)
    if not dock or distance > maxRange^2 then
        return Suite.Print("No matching stop within 500 yards. Use /wfs dock [reset] [destination].")
    end
    local ranges = Suite.db.transportDockRanges
    if not Suite.IsReadable(ranges) or type(ranges) ~= "table" then
        ranges = {}
        Suite.db.transportDockRanges = ranges
    end
    local label = dock.destination .. (dock.master and " zeppelin" or " boat")
    if reset then
        ranges[dock.key] = nil
        Suite.Print(label .. " restored to default range.")
    else
        local radius = math.min(maxRange, math.ceil(math.sqrt(distance)) + 5)
        ranges[dock.key] = radius
        Suite.Print(label .. " will also show within " .. radius .. " yards of this stop. Use /wfs dock reset " .. dock.destination .. " to undo.")
    end
    if Suite.IsReadable(Suite.db.transportTimers) and Suite.db.transportTimers == true then
        if self.bar then self:Poll() end
    else
        Suite.Print("Enable Transport timers to see the countdown.")
    end
end

-- Darnassus shares Rut'theran's boat. Never match the parent zone Teldrassil.
local sharedPorts = { [1657] = 702, [17203] = 1519, [16628] = 16638, [16544] = 279 }
local portNames
local function CityPort(world)
    if not portNames then
        portNames = {}
        for area, name in pairs(towns) do
            local port = ports[sharedPorts[area] or area]
            portNames[name] = port
            local translated = Read(C_Map and C_Map.GetAreaInfo, area)
            if type(translated) == "string" and translated ~= "" then portNames[translated] = port end
        end
    end
    local port = portNames[Read(GetSubZoneText)] or portNames[Read(GetRealZoneText)] or portNames[Read(GetZoneText)]
    if port and (port.world == world or (world == 2940 and port.area == 1519)
        or (world == 2959 and port.area == 279)) then return port end
end

local function Nearby(confirmed)
    local all = Suite.IsReadable(Suite.db.cityBoatTimers) and Suite.db.cityBoatTimers == true
    local x, y, z, world = Position(all)
    if world == 369 then return TramStation(y) end
    if all and world then
        local city = CityPort(world)
        if city then return city[1], true, nil, nil, city end
        if Blocked(IsSwimming) then return end
    end
    if not docks[world] then return end
    if world == 1 and x > 6390 and x < 6610 and y > 750 and y < 960 then
        local pier = AuberdinePier(x, y)
        if all and (pier or (x - 6500)^2 + (y - 794)^2 <= 16^2) then
            return auberdine.left, true, nil, nil, ports[442]
        end
        if pier then return pier end
    end
    local nearest, distance = Closest(docks[world], x, y)
    local port = nearest and nearest.port
    if all and port and distance <= 40^2 then
        return port[1], true, nil, nil, port
    end
    if not all and port and port.area == 392 and distance <= maxRange^2 then
        local town = Read(C_Map and C_Map.GetAreaInfo, 392)
        if type(town) ~= "string" or town == "" then town = "Ratchet" end
        if Read(GetSubZoneText) == town or Read(GetRealZoneText) == town then return nearest end
    end
    local nearMaster = nearest and nearest.master and distance <= 10^2
    if nearest and nearest.master then
        if nearMaster and OnPlatform(nearest, z, confirmed) then return nearest, true, nil, true end
    elseif distance <= 40^2 then return nearest end
    local ranges = Suite.db.transportDockRanges
    if distance <= maxRange^2 and Suite.IsReadable(ranges) and type(ranges) == "table" and next(ranges) then
        local custom = Closest(docks[world], x, y, nil, ranges)
        if custom then return custom end
    end
    return nil, distance <= 150^2, nil, nearMaster
end

local function Elapsed(dock, now)
    local route = dock.route
    return ((now - dock.arrival) % route.period - route.correction) % route.period
end

local function RenderStop(bar, dock, now, other, syncDock, width)
    local route = dock.route
    if syncDock == dock then
        route.correction = (now - dock.arrival) % route.period
    end
    bar.dock = dock
    local elapsed = Elapsed(dock, now)
    local boarding = elapsed < dock.wait
    local remaining = (boarding and dock.wait or route.period) - elapsed
    local seconds = math.ceil(remaining)
    local title
    if dock.side then
        title = "Next tram to " .. dock.destination .. " (" .. dock.side .. " side)"
    else
        title = dock.destination .. (dock.master and " Zeppelin Tower" or " Boat Docks")
    end
    bar:SetTravelLayout(false, title, width)
    bar.phase:SetText(boarding and "Departs" or "Arrives")
    bar.time:SetText(string.format("%d:%02d", math.floor(seconds / 60), seconds % 60))
    local maximum = boarding and dock.wait or route.period - dock.wait
    if other and not boarding then
        maximum = remaining + math.min(elapsed - dock.wait, Elapsed(other, now) - other.wait)
    end
    bar:SetProgress(remaining, maximum)
    bar:Show()
end

local spacing = 50
function Boats:SetRowCount(count)
    if self.rowCount == count then return end
    self.rowCount = count
    for i = count + 1, #self.rows do
        self.rows[i].dock = nil
        self.rows[i]:Hide()
    end
    if self.bar.SetClampRectInsets then
        self.bar:SetClampRectInsets(0, 0, 0, -(count - 1) * spacing)
    end
end

function Boats:Refresh(sync)
    local syncDock = sync == true and self.current or sync
    local previous = self.confirmed
    self.confirmed = nil
    local flying, retry = Suite.FlightTimer:Display(self.bar)
    if flying then
        self:SetRowCount(1)
        self.current = nil
        return 0.5
    end
    if Suite.FlightTimer.distanceTicker or Suite.FlightTimer.landingPoint then Suite.FlightTimer:StopDistance(self.bar) end
    if retry ~= nil then
        self:SetRowCount(1)
        self.current = nil
        self.bar:Hide()
        if retry then return 0.5 end
        return
    end
    local dock, close, other, nearMaster, port = Nearby(previous)
    local now = dock and GetServerTime and GetServerTime()
    if not Number(now) or now <= 0 then
        self:SetRowCount(1)
        self.current = nil
        self.bar:Hide()
        if Suite.FlightTimer.active then return 0.5 end
        if self.moving then return close and 0.5 or 2 end
        if nearMaster then return 1 end
        return
    end
    self.confirmed = nearMaster and dock or nil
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
    self.current = dock
    self:SetRowCount(port and #port or 1)
    if port and #port > 1 then
        if not port.width then
            local width = 0
            for _, stop in ipairs(port) do
                width = math.max(width, self.bar.TextWidth(stop.destination .. " Boat Docks", 210))
            end
            port.width = width
        end
        for i, stop in ipairs(port) do
            RenderStop(self.rows[i], stop, now, nil, syncDock, port.width)
        end
    else
        RenderStop(self.bar, dock, now, other, syncDock)
    end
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

-- Fixed end caps keep the corners and shadow intact as route names change.
local skin = "Interface\\AddOns\\" .. addonName .. "\\Media\\TravelBar.tga"
local function TravelPanel(bar)
    local function Slice(left, right)
        local part = bar:CreateTexture(nil, "BACKGROUND")
        part:SetTexture(skin)
        part:SetTexCoord(left / 64, right / 64, 0, 53.5 / 64)
        part:SetHeight(53.5)
        return part
    end
    local left, middle, right = Slice(0, 14), Slice(14, 50), Slice(50, 64)
    left:SetPoint("TOPLEFT", -6, 4)
    right:SetPoint("TOPRIGHT", 6, 4)
    left:SetWidth(14)
    right:SetWidth(14)
    middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
    middle:SetPoint("TOPRIGHT", right, "TOPLEFT")
end

local function TravelLabel(bar, size)
    local text = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    Suite.Theme:Font(text, size, true)
    text:SetShadowColor(0, 0, 0, 0.8)
    text:SetShadowOffset(0, -1)
    text:SetWordWrap(false)
    text:SetHeight(19)
    return text
end

local function BuildRow(self, index)
    local bar = CreateFrame("Button", nil, self.bar or UIParent)
    self.rows[index] = bar
    bar:SetSize(160, 46)
    if index == 1 then
        self.bar = bar
        bar:SetClampedToScreen(true)
        bar:SetMovable(true)
    else
        bar:SetPoint("TOP", self.bar, "TOP", 0, -(index - 1) * spacing)
    end
    bar:RegisterForDrag("LeftButton")
    bar:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    bar:SetScript("OnMouseDown", function() self.dragged = nil end)
    bar:SetScript("OnDragStart", function()
        if self.dragging or InCombatLockdown() then return end
        self.dragging, self.dragged = true, true
        self.bar:StartMoving()
    end)
    bar:SetScript("OnDragStop", function() self:StopDrag(true) end)
    bar:SetScript("OnHide", function() self:StopDrag(false) end)
    TravelPanel(bar)
    bar.title = TravelLabel(bar, 13)
    bar.title:SetTextColor(unpack(Suite.Theme.text))
    bar.title:SetPoint("TOP", 0, -2)
    bar.title:SetJustifyH("CENTER")
    bar.distance = TravelLabel(bar, 15)
    bar.distance:SetJustifyH("CENTER")
    bar.distance:SetTextColor(1, 0.57, 0.35)
    bar.phase = TravelLabel(bar, 15)
    bar.phase:SetJustifyH("CENTER")
    bar.phase:SetTextColor(1, 0.57, 0.35)
    bar.time = TravelLabel(bar, 15)
    bar.time:SetTextColor(1, 0.87, 0.25)
    bar.time:SetJustifyH("CENTER")
    -- Draw underneath both OVERLAY labels on the same frame.
    bar.fill = bar:CreateTexture(nil, "ARTWORK")
    bar.fill:SetTexture(skin)
    bar.fill:SetTexCoord(0.25, 0.75, 54.25 / 64, 63.75 / 64)
    bar.fill:SetPoint("BOTTOMLEFT", 5, 4)
    bar.fill:SetHeight(19)
    bar.fill:Hide()
    function bar:SetProgress(remaining, duration)
        local visible = Number(remaining) and Number(duration) and remaining > 0 and duration > 0
        self.fill:SetShown(visible)
        if visible then
            self.fill:SetWidth(math.max(1, (self:GetWidth() - 10) * math.min(1, remaining / duration)))
        end
    end
    local measure = TravelLabel(bar, 15)
    measure:Hide()
    local function TextWidth(text, fallback)
        measure:SetText(text)
        local size = measure.GetUnboundedStringWidth and measure:GetUnboundedStringWidth()
        if Number(size) and size > 0 then return math.ceil(size) + 2 end
        return fallback
    end
    bar.TextWidth = TextWidth
    function bar:ShowYards(show)
        if self.hasYards == show then return end
        self.hasYards = show
        self.distance:SetShown(show)
        self.time:ClearAllPoints()
        -- Use the full inset track, independent of how much progress remains.
        local left = self.flying and self.distance or self.phase
        local split = show or not self.flying
        local offset = split and (self:GetWidth() - 10) / 4 or 0
        local width = self.title:GetWidth()
        if split then
            width = width / 2
            left:ClearAllPoints()
            left:SetPoint("BOTTOM", -offset, 4)
            left:SetWidth(width)
        end
        self.time:SetWidth(width)
        self.time:SetPoint("BOTTOM", offset, 4)
    end
    function bar:SetTravelLayout(flying, title, width)
        if self.flying == flying and self.layoutLabel == title and self.stackWidth == width then return end
        self.stackWidth = width
        self.flying, self.layoutLabel = flying, title
        self.phase:SetShown(not flying)
        self.title:SetText(title)
        local rowWidth
        if flying then
            rowWidth = 2 * math.max(TextWidth("88888 yd", 72), TextWidth("88:88", 46))
        else
            rowWidth = 2 * math.max(TextWidth("Arrives", 60), TextWidth("Departs", 60), TextWidth("8:88", 40))
        end
        local heading = self.title.GetUnboundedStringWidth and self.title:GetUnboundedStringWidth()
        local contentWidth = math.max(rowWidth, width or 0, Number(heading) and heading > 0 and math.ceil(heading) + 2 or 180)
        self.title:SetWidth(contentWidth)
        self:SetWidth(contentWidth + 20)
        local show = flying and self.hasYards or false
        self.hasYards = nil
        self:ShowYards(show)
    end
    bar:SetScript("OnClick", function(_, button)
        if self.dragged then return end
        if button == "RightButton" and Read(IsControlKeyDown) and not InCombatLockdown() then
            Suite.db.transportTimerPosition = {}
            self:Place()
        elseif button == "LeftButton" and Read(IsShiftKeyDown) then
            self:Refresh(bar.dock)
        end
    end)
    bar:Hide()
end

function Boats:Build()
    self.rows = {}
    local count = 1
    for _, port in pairs(ports) do count = math.max(count, #port) end
    for i = 1, count do BuildRow(self, i) end
    local bar = self.bar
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
        elseif event == "PLAYER_STARTED_MOVING" or event == "PLAYER_STOPPED_MOVING" then
            self.moving = event == "PLAYER_STARTED_MOVING"
            -- Some fights emit hundreds of alternating movement notifications.
            -- Keep the latest state and bound position reads during those bursts.
            if InCombatLockdown() then
                if not self.moveWork then
                    local work = {}
                    self.moveWork = work
                    work.timer = C_Timer.NewTimer(0.1, function()
                        if self.moveWork ~= work then return end
                        self.moveWork = nil
                        if Suite.CountActivity then Suite.CountActivity("boatMovementPoll") end
                        self:Poll()
                    end)
                elseif Suite.CountActivity then Suite.CountActivity("boatMovementMerged") end
                return
            end
        elseif event == "PLAYER_CONTROL_GAINED" then
            self.moving = false
        end
        self:Poll(event == "PLAYER_LEAVING_WORLD")
    end)
    bar:Hide()
end

function Boats:Poll(stop)
    if self.moveWork then self.moveWork.timer:Cancel(); self.moveWork = nil end
    if self.timer then self.timer:Cancel(); self.timer = nil end
    if stop then
        self:SetRowCount(1)
        self.confirmed = nil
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
        self.bar:RegisterEvent("ZONE_CHANGED")
        self.bar:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        self.bar:RegisterEvent("ZONE_CHANGED_INDOORS")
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
