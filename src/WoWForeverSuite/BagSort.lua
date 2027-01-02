local _, Suite = ...
local BagSort = {}
Suite.BagSort = BagSort
table.insert(Suite.modules, BagSort)

local function Enabled()
    return Suite.db and Suite.IsReadable(Suite.db.sortBagsOnOpen) and Suite.db.sortBagsOnOpen == true
end

local function Boolean(value)
    return Suite.IsReadable(value) and type(value) == "boolean"
end

local function NativeDirection()
    if not C_Container or type(C_Container.GetSortBagsRightToLeft) ~= "function"
        or type(C_Container.SetSortBagsRightToLeft) ~= "function" then return end
    local success, value = pcall(C_Container.GetSortBagsRightToLeft)
    if success and Boolean(value) then return value end
end

function BagSort:RestoreDirection()
    Suite.pending.bagSortDirection = nil
    if not Suite.db or not Boolean(Suite.db.bagSortDirectionRestore) then return end
    Suite.AfterCombat("bagSortDirection", function()
        if not Suite.db then return end
        local restore = Suite.db.bagSortDirectionRestore
        if not Boolean(restore) then return end
        local current = NativeDirection()
        if current == nil then return end
        if current ~= restore then
            -- Retire 0.2.46's native bag-priority override; only restore its captured preference.
            local success = pcall(C_Container.SetSortBagsRightToLeft, restore)
            if not success or NativeDirection() ~= restore then return end
        end
        Suite.db.bagSortDirectionRestore = nil
    end)
end

local function Integer(value, maximum)
    return Suite.IsReadable(value) and type(value) == "number" and value == value
        and value >= 0 and value <= maximum and value == math.floor(value)
end

local function CarriedBag(frame)
    if not Suite.IsReadable(frame) or (type(frame) ~= "table" and type(frame) ~= "userdata") then return false end
    if type(frame.IsForbidden) == "function" then
        local forbidden = frame:IsForbidden()
        if not Suite.IsReadable(forbidden) or forbidden ~= false then return false end
    end
    if frame == ContainerFrameCombinedBags then return true end
    local getID = frame.GetBagID or frame.GetID
    if type(getID) ~= "function" then return false end
    local id = getID(frame)
    if not Integer(id, 32) then return false end
    if id == 0 then return true end
    return Integer(NUM_TOTAL_EQUIPPED_BAG_SLOTS, 32) and id <= NUM_TOTAL_EQUIPPED_BAG_SLOTS
end

local function Shown(frame)
    if not CarriedBag(frame) or type(frame.IsShown) ~= "function" then return false end
    local shown = frame:IsShown()
    return Suite.IsReadable(shown) and shown == true
end

function BagSort:CancelWork()
    self.work = nil
    if self.timer then self.timer:Cancel(); self.timer = nil end
end

function BagSort:Clear()
    self:CancelWork()
    self.visit = nil
end

function BagSort:HasOpenBag()
    if not self.visit then return false end
    for frame in pairs(self.visit.frames) do
        if Shown(frame) then return true end
        self.visit.frames[frame] = nil
    end
    return false
end

-- A request can return before native slot changes arrive. Time the call
-- separately from the subsequent bag and item-data events.
function BagSort:NativeSort()
    C_Container.SortBags()
end

local function Now()
    local now = GetTime and GetTime()
    if Suite.IsReadable(now) and type(now) == "number" and now >= 0 and now < math.huge then return now end
end

-- A sort call does not confirm a rearrangement. Only reuse a short-lived
-- observation of carried updates followed by the native settled event.
function BagSort:Invalidate()
    if self.cleanAt and Suite.CountActivity then Suite.CountActivity("sortInvalidated") end
    self.cleanAt, self.requestAt, self.sawBag, self.direction = nil, nil, nil, nil
end

-- Consumers keep their own cancellable timers. Never extend this deadline
-- on more bag events, and never retain a reader across a timer boundary.
function BagSort:Remaining()
    if not self.untilTime then return end
    local now = Now()
    if now and self.untilTime > now and self.untilTime - now <= 0.41 then return self.untilTime - now end
    self.untilTime = nil
end

function BagSort:Queue()
    if self.work or not self.active or not Enabled() or not self.visit or self.visit.requested then return end
    if InCombatLockdown() or not C_Timer or type(C_Timer.NewTimer) ~= "function" then return end
    local visit, work = self.visit, {}
    self.work = work
    -- Let the bags render first. All bags in this visit share the initial timer.
    self.timer = C_Timer.NewTimer(0.25, function()
        if self.work ~= work then return end
        self.work, self.timer = nil, nil
        if self.visit ~= visit or visit.requested or not self.active or not Enabled() or InCombatLockdown() then return end
        if not self:HasOpenBag() then self:Clear(); return end
        if not C_Container or type(C_Container.SortBags) ~= "function" or type(CursorHasItem) ~= "function" then return end
        local held = CursorHasItem()
        if self.visit ~= visit or visit.requested or not self.active or not Enabled() or InCombatLockdown() then return end
        -- Leave an item being moved alone; reopen the bags to request another pass.
        visit.requested = true
        if not Suite.IsReadable(held) or held ~= false then
            if Suite.CountActivity then Suite.CountActivity("sortCursorSkip") end
            return
        end
        local now = Now()
        if self.cleanAt and now and now >= self.cleanAt and now - self.cleanAt <= 60
            and self.direction ~= nil and self.direction == NativeDirection() then
            if Suite.CountActivity then Suite.CountActivity("sortUnchangedSkip") end
            return
        end
        if not Suite.ItemRules:MaySort() then
            if Suite.CountActivity then Suite.CountActivity("sortRuleSkip") end
            Suite.Print("Automatic bag sorting paused by keep rules or unavailable inventory."); return
        end
        if InCombatLockdown() or self.visit ~= visit or not self.active or not Enabled() or not self:HasOpenBag() then return end
        self:Invalidate()
        self.requestAt, self.direction = now, NativeDirection()
        self.untilTime = now and now + 0.35 or nil
        if Suite.Items then Suite.Items:BeginBagSort() end
        if Suite.CountActivity then Suite.CountActivity("sortRequest") end
        self:NativeSort()
    end)
end

function BagSort:Opened(frame)
    if not self.active or not Enabled() or not Shown(frame) then return end
    if not self:HasOpenBag() then
        self:Clear()
        self.visit = { frames = {} }
        if Suite.CountActivity then Suite.CountActivity("sortVisit") end
    end
    self.visit.frames[frame] = true
    self:Queue()
end

function BagSort:Closed(frame)
    if not self.active or not self.visit or not Suite.IsReadable(frame) then return end
    if type(frame) ~= "table" and type(frame) ~= "userdata" then return end
    self.visit.frames[frame] = nil
    if not self:HasOpenBag() then self:Clear() end
end

function BagSort:OnEvent(event, bag)
    if not self.active then return end
    if event == "BAG_UPDATE" then
        if self.cleanAt then self:Invalidate() end
        if self.requestAt then
            if not Suite.IsReadable(bag) or type(bag) ~= "number" then self:Invalidate()
            elseif Integer(bag, 32) and (bag == 0 or Integer(NUM_TOTAL_EQUIPPED_BAG_SLOTS, 32)
                and bag <= NUM_TOTAL_EQUIPPED_BAG_SLOTS) then self.sawBag = true end
        end
    elseif event == "BAG_UPDATE_DELAYED" then
        if not self.requestAt then self:Invalidate(); return end
        local now = Now()
        if self.sawBag and now and now >= self.requestAt and now - self.requestAt <= 0.5 then
            if Suite.CountActivity then Suite.CountActivity("sortSettled") end
            if self.policyEvents and self.direction ~= nil then self.cleanAt = now end
        elseif Suite.CountActivity then Suite.CountActivity("sortUnconfirmed") end
        self.requestAt, self.sawBag = nil, nil
    elseif event == "PLAYER_REGEN_ENABLED" then self:Queue()
    else
        self:Invalidate()
        if event == "PLAYER_ENTERING_WORLD" then self:Clear(); self.untilTime = nil
        elseif event == "PLAYER_REGEN_DISABLED" then self:CancelWork(); self.untilTime = nil end
    end
end

function BagSort:Apply()
    self:RestoreDirection()
    Suite.pending.bagSort = nil
    if not Enabled() then
        self.active, self.untilTime = nil, nil
        self:Invalidate()
        self:Clear()
        if self.registry then
            self.registry:UnregisterCallback("ContainerFrame.OpenBag", self)
            self.registry:UnregisterCallback("ContainerFrame.CloseBag", self)
            self.registry = nil
        end
        if self.events then self.events:UnregisterAllEvents() end
        return
    end
    if self.active then return end
    Suite.AfterCombat("bagSort", function()
        if not Enabled() or not EventRegistry or type(EventRegistry.RegisterCallback) ~= "function"
            or type(EventRegistry.UnregisterCallback) ~= "function" then return end
        if not self.events then
            self.events = CreateFrame("Frame")
            self.events:SetScript("OnEvent", function(_, event, bag) self:OnEvent(event, bag) end)
        end
        self.active, self.registry = true, EventRegistry
        self.registry:RegisterCallback("ContainerFrame.OpenBag", self.Opened, self)
        self.registry:RegisterCallback("ContainerFrame.CloseBag", self.Closed, self)
        self.policyEvents = true
        for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
            "BAG_UPDATE", "BAG_UPDATE_DELAYED", "BAG_SLOT_FLAGS_UPDATED", "BAG_CONTAINER_UPDATE",
            "PLAYER_EQUIPMENT_CHANGED", "LOOT_OPENED" }) do
            local ok, registered = pcall(self.events.RegisterEvent, self.events, event)
            if not ok or not Suite.IsReadable(registered) or registered == false then self.policyEvents = false end
        end
        -- Enabling affects the next opening rather than rearranging bags already on screen.
        self.visit = { frames = {}, requested = true }
        if Shown(ContainerFrameCombinedBags) then self.visit.frames[ContainerFrameCombinedBags] = true end
        if Integer(NUM_CONTAINER_FRAMES, 64) then
            for index = 1, NUM_CONTAINER_FRAMES do
                local frame = _G["ContainerFrame" .. index]
                if Shown(frame) then self.visit.frames[frame] = true end
            end
        end
        if not self:HasOpenBag() then self.visit = nil end
    end)
end
