local _, Suite = ...
local Inventory = {}
Suite.Inventory = Inventory
table.insert(Suite.modules, Inventory)

local function Integer(value, minimum, maximum)
    return Suite.IsReadable(value) and type(value) == "number" and value >= minimum
        and value <= maximum and value == math.floor(value)
end

local function Text(value)
    return Suite.IsReadable(value) and type(value) == "string" and value ~= ""
end

local function RegionID(value)
    -- Beta region IDs are not limited to the normal live-region range (Forever uses 110).
    return Suite.IsReadable(value) and type(value) == "number" and value > 0
        and value < math.huge and value == math.floor(value)
end

local function Region()
    local region = GetCurrentRegion and GetCurrentRegion()
    if RegionID(region) then return region end
end

local function Timestamp()
    local value = GetServerTime and GetServerTime()
    if Integer(value, 1, 10000000000) then return value end
end

local function BagLimit()
    if Integer(NUM_TOTAL_EQUIPPED_BAG_SLOTS, 0, 5) then return NUM_TOTAL_EQUIPPED_BAG_SLOTS end
    if Integer(NUM_BAG_SLOTS, 0, 5) then return NUM_BAG_SLOTS end
end

-- Only known non-carried containers may be excluded from a mixed
-- BAG_UPDATE burst. Unknown or restricted IDs always need a fresh walk.
function Inventory:BagSignal(id)
    if not Suite.IsReadable(id) then return "Restricted" end
    if not Integer(id, -1000, 1000) then return "Invalid" end
    local limit = BagLimit()
    if limit and id >= 0 and id <= limit then return "Carried" end
    local indices = Enum and Enum.BagIndex
    if indices then
        if id < 0 and (id == indices.Keyring or id == indices.Characterbanktab or id == indices.Accountbanktab) then
            return "External"
        end
        local first, last = indices.CharacterBankTab_1, indices.AccountBankTab_9 or indices.AccountBankTab_1
        if Integer(first, 6, 1000) and Integer(last, first, 1000) and id >= first and id <= last then
            return "External"
        end
    end
    return id < 0 and "Negative" or "Outside"
end

function Inventory:Database()
    local db = Suite.db.inventory
    if not Suite.IsReadable(db) or type(db) ~= "table" or not Suite.IsReadable(db.schema) or db.schema ~= 1 then
        db = { schema = 1, characters = {}, accountBanks = {} }
        Suite.db.inventory = db
    end
    if not Suite.IsReadable(db.characters) or type(db.characters) ~= "table" then db.characters = {} end
    if not Suite.IsReadable(db.accountBanks) or type(db.accountBanks) ~= "table" then db.accountBanks = {} end
    return db
end

function Inventory:RealmName()
    local normalized = GetNormalizedRealmName and GetNormalizedRealmName()
    if Text(normalized) then return normalized end
    local realm = GetRealmName and GetRealmName()
    if Text(realm) then return realm end
end

function Inventory:Character()
    local guid = UnitGUID and UnitGUID("player")
    local name, surname
    if UnitName then name, surname = UnitName("player") end
    local region = Region()
    if not Text(guid) or not Text(name) or not region then return end
    local realm = self:RealmName()
    local db = self:Database()
    local character = db.characters[guid]
    if not Suite.IsReadable(character) or type(character) ~= "table" then character = {}; db.characters[guid] = character end
    local previousName = character.name
    if not realm and RegionID(character.region) and character.region == region and Text(character.realm) then
        realm = character.realm
    end
    character.name, character.realm, character.region = name, realm, region
    -- Forever's second UnitName return is a surname. Keep the old name field for existing consumers.
    if #name <= 77 and not name:find("[%c|]") then
        if name:find("%s") then character.fullName = name
        elseif Text(surname) and #surname <= 48 and not surname:find("[%c|]") then
            character.fullName = name .. " " .. surname
        elseif not Suite.IsReadable(previousName) or previousName ~= name then
            character.fullName = nil
        end
    end
    local _, class = UnitClass("player")
    character.class = Text(class) and class or nil
    self.guid = guid
    return character, region
end

function Inventory:Enabled()
    return Suite.db and (Suite.db.itemInventory or Suite.db.inventorySearch or Suite.db.characterDashboard or Suite.db.professionShopping)
end

-- Purchased bank bag positions can be unequipped. A zero-slot container alone
-- cannot distinguish that from an equipped bag whose contents are still loading.
function Inventory:IsEmptyBankBag(bankType, index)
    if not Integer(bankType, 0, 2) or index <= 1 or not C_Bank or not C_Bank.ShouldUsePlayerBagsInBank
        or not C_Bank.BankBagTypeAndIDToInvSlot or not GetInventoryItemID then return false end
    local mode = C_Bank.ShouldUsePlayerBagsInBank()
    if not Suite.IsReadable(mode) or mode ~= true then return false end
    local slot = C_Bank.BankBagTypeAndIDToInvSlot(bankType, index)
    if not Integer(slot, 0, 999) then return false end
    local id = GetInventoryItemID("player", slot + 1)
    return Suite.IsReadable(id) and id == nil
end

-- Zero slots are also reported while an equipped bag is loading.
function Inventory:IsEmptyBagSlot(bag)
    local map = C_Container and C_Container.ContainerIDToInventoryID
    if bag == 0 or type(map) ~= "function" or type(GetInventoryItemID) ~= "function" then return false end
    local ok, slot = pcall(map, bag)
    if not ok or not Integer(slot, 1, 1000) then return false end
    local read, id = pcall(GetInventoryItemID, "player", slot)
    return read and Suite.IsReadable(id) and id == nil
end

-- Missing artwork or links invalidate the slot view alone. Continue counting
-- from the same native records so both snapshots describe one pass.
-- Validate live contents before sharing immutable rows across snapshots.
function Inventory:PreviousSlots(view, index, bag)
    if not Suite.IsReadable(view) or type(view) ~= "table" or not Suite.IsReadable(view.tabs)
        or type(view.tabs) ~= "table" then return end
    local tab = view.tabs[index]
    if Suite.IsReadable(tab) and type(tab) == "table" and Suite.IsReadable(tab.bag) and tab.bag == bag
        and Suite.IsReadable(tab.slots) and type(tab.slots) == "table" then return tab.slots end
end

local fields = { id=true, count=true, link=true, icon=true, quality=true, name=true, isBound=true }
function Inventory:SlotRecord(info, prior, bank, name)
    local quality = Integer(info.quality, 0, 8) and info.quality or nil
    local bound
    if Suite.IsReadable(info.isBound) and type(info.isBound) == "boolean" then bound = info.isBound end
    -- Reject moves and stack changes before walking the remaining saved fields.
    local readable = Suite.IsReadable
    if readable(prior) and type(prior) == "table" and getmetatable(prior) == nil
        and readable(prior.id) and prior.id == info.itemID
        and readable(prior.count) and prior.count == info.stackCount
        and readable(prior.link) and prior.link == info.hyperlink
        and readable(prior.icon) and prior.icon == info.iconFileID
        and readable(prior.quality) and prior.quality == quality
        and readable(prior.name) and prior.name == name
        and readable(prior.isBound) and prior.isBound == bound then
        for key in pairs(prior) do
            if not readable(key) or not fields[key] then prior = nil; break end
        end
        if prior then
            if Suite.CountWork then Suite.CountWork(bank and "bankRowReuse" or "bagRowReuse") end
            return prior
        end
    end
    if Suite.CountWork then Suite.CountWork(bank and "bankRowBuild" or "bagRowBuild") end
    return { id = info.itemID, count = info.stackCount, link = info.hyperlink,
        icon = info.iconFileID, quality = quality, name = name, isBound = bound }
end

local function SlotRecord(info, prior)
    if not Text(info.hyperlink) or #info.hyperlink > 4096
        or tonumber(info.hyperlink:match("item:(%d+)")) ~= info.itemID
        or not Integer(info.iconFileID, 1, 2147483647) then return end
    return Inventory:SlotRecord(info, prior, false, Text(info.itemName) and info.itemName or nil)
end

-- Coalesce delayed, read-only consumers. The reader lives only for the
-- synchronous batch. The optional Auto Open walk runs last. Clicks,
-- pre-use checks, direct bank scans and other direct reads stay live.
local function SharedReader()
    local slots, ids = {}, nil
    local function ReadSlot(bag, slot)
        local key = bag * 1024 + slot
        local info = slots[key]
        if info == nil then
            if Suite.CountWork then Suite.CountWork("sharedSlotReads") end
            info = C_Container.GetContainerItemInfo(bag, slot)
            if Suite.IsReadable(info) and (info == nil or type(info) == "table") then
                slots[key] = info or false
            end
        else
            if Suite.CountWork then Suite.CountWork("sharedSlotHits") end
            if info == false then return nil end
        end
        return info
    end
    local function ReadID(bag, slot)
        local key = bag * 1024 + slot
        if not ids then ids = {} end
        local id = ids[key]
        if id == nil then
            id = C_Container.GetContainerItemID(bag, slot)
            if Suite.IsReadable(id) and (id == nil or type(id) == "number") then ids[key] = id or false end
        else
            if Suite.CountWork then Suite.CountWork("sharedSlotIDHits") end
            if id == false then return nil end
        end
        return id
    end
    local sizes = {}
    local function ReadSize(bag)
        if sizes[bag] ~= nil then
            if Suite.CountWork then Suite.CountWork("sharedBagSizeHits") end
            return sizes[bag]
        end
        local size = C_Container.GetContainerNumSlots(bag)
        if Suite.IsReadable(size) and type(size) == "number" and size >= 0 then sizes[bag] = size end
        return size
    end
    return ReadSlot, ReadID, ReadSize
end

local batch
-- Loading screens can expire every outstanding timer in one frame. Tag
-- both already-queued work and readers arriving later in this event frame.
function Inventory:MarkWorldEntry()
    local now = GetTime and GetTime()
    self.entryFrame = Suite.IsReadable(now) and type(now) == "number" and now or nil
    if batch then batch.entry = true end
end

local function CancelRead(job)
    job.cancelled = true
    if not batch or not batch.jobs[job] then return end
    batch.jobs[job] = nil
    if batch.autoJob == job then batch.autoJob = nil end
    if not next(batch.jobs) then batch.timer:Cancel(); batch = nil end
end

-- Publish after both snapshots when the same pass has two producers.
-- A cancelled inventory job must not swallow a completed bank update.
function Inventory:NotifyViews(pass)
    if pass and pass.deferViews then
        if pass.viewsPending and Suite.CountActivity then Suite.CountActivity("bankViewsMerged") end
        pass.viewsPending = true
        return
    end
    if Suite.InventorySearch then Suite.InventorySearch:InventoryChanged() end
    if Suite.CharacterDashboard then Suite.CharacterDashboard:RefreshView() end
end

function Inventory:QueueRead(callback, bankCapture, settle, camping)
    if Suite.CountActivity then Suite.CountActivity(batch and "inventoryJoined" or "inventoryBatch") end
    if not batch then
        local now = self.entryFrame and GetTime and GetTime()
        local entering = self.entryFrame and Suite.IsReadable(now) and self.entryFrame == now
        self.entryFrame = nil
        local pending = { jobs = {}, entry = entering }
        batch = pending
        pending.run = function()
            if batch ~= pending then return end
            self.entryFrame = nil -- The first live batch consumes the entry marker, including bank reads.
            local pause = not pending.bankJob and not pending.sortWait and Suite.BagSort:Remaining()
            if pause then
                pending.sortWait = true
                pending.timer = C_Timer.NewTimer(pause, pending.run)
                if Suite.CountActivity then Suite.CountActivity("sortInventoryWait") end
                return
            end
            if pending.entry and not pending.bankJob and not pending.yielded then
                pending.yielded = true
                pending.timer = C_Timer.NewTimer(0.05, pending.run)
                if Suite.CountActivity then Suite.CountActivity("inventoryEntryYield") end
                return
            end
            batch = nil
            local now = GetTime and GetTime()
            self.lastReadFrame = Suite.IsReadable(now) and type(now) == "number" and now or nil
            local jobs = pending.jobs
            local first = next(jobs)
            local pass = { worldEntry = pending.entry }
            if Suite.CountActivity and pending.afterExit then
                Suite.CountActivity(pending.loot and "inventoryExitWithBags" or "inventoryExitOnly")
            end
            if first and next(jobs, first) then pass.read, pass.readID, pass.slots = SharedReader() end
            if pass.read and Suite.CountActivity then Suite.CountActivity("inventorySharedPass") end
            -- A complete detailed bank view already publishes aggregate totals.
            local bankJob = pending.bankJob
            if bankJob and jobs[bankJob] then
                pass.deferViews = self.timer and jobs[self.timer] ~= nil
                local ok, err = pcall(jobs[bankJob], pass)
                jobs[bankJob] = nil
                if not ok then
                    if geterrorhandler then geterrorhandler()(err) else error(err) end
                end
            end
            local tail = pending.autoJob
            for job, run in pairs(jobs) do
                if job ~= tail and job ~= pending.campJob and not job.cancelled then
                    local ok, err = pcall(run, pass)
                    if not ok then
                        if geterrorhandler then geterrorhandler()(err) else error(err) end
                    end
                end
            end
            -- Camping can consume the grouped supply totals once every producer has run.
            local camp = pending.campJob
            if camp and jobs[camp] and not camp.cancelled then
                local ok, err = pcall(jobs[camp], pass)
                if not ok then
                    if geterrorhandler then geterrorhandler()(err) else error(err) end
                end
            end
            if pass.viewsPending then
                pass.deferViews, pass.viewsPending = nil, nil
                local ok, err = pcall(self.NotifyViews, self)
                if not ok then
                    if geterrorhandler then geterrorhandler()(err) else error(err) end
                end
            end
            -- No read-only consumer can run after a possible native item use.
            if tail and jobs[tail] and not tail.cancelled then jobs[tail](pass) end
        end
        local firstTimer
        firstTimer = C_Timer.NewTimer(settle or 0.15, function()
            if pending.timer == firstTimer then pending.run() end
        end)
        pending.timer = firstTimer
    end
    local job = { Cancel = CancelRead }
    if bankCapture then
        batch.bankJob = job
        -- Only follow-up bank changes settle longer. Do not postpone the
        -- first snapshot or repeatedly extend a busy inventory batch.
        if settle and not batch.extended and not batch.autoJob then
            batch.extended = true
            if next(batch.jobs) then
                batch.timer:Cancel()
                batch.timer = C_Timer.NewTimer(settle, batch.run)
            end
            if Suite.CountActivity then Suite.CountActivity("bankFollowBatch") end
        end
    end
    if camping then batch.campJob = job end
    batch.jobs[job] = callback
    return job
end

-- Mark the existing exit read. If loot arrives while that read is
-- pending, give the same batch one short settling window.
function Inventory:MarkExit()
    if batch then batch.afterExit = true end
end

function Inventory:HasPendingRead()
    return batch ~= nil
end

-- Start or extend one batch to respect Auto Open's minimum settling
-- delay. A later burst can never keep extending the same timer.
function Inventory:QueueSettled(callback, delay)
    if batch and (batch.autoJob or batch.extended) then return end
    local pending = batch
    delay = delay or 0.25
    local job = self:QueueRead(callback, false, delay)
    batch.autoJob = job
    if delay > 0.25 then batch.extended = true end
    if pending then
        pending.timer:Cancel()
        pending.extended = true
        pending.timer = C_Timer.NewTimer(delay, pending.run)
    end
    return job
end

-- Join an existing batch only after Auto Open's own settling delay.
function Inventory:JoinPending(callback)
    if not batch or batch.autoJob then return end
    local job = self:QueueRead(callback)
    batch.autoJob = job
    return job
end

function Inventory:ScanContainers(ids, bank, bankType, captureView, reader, trackPending, previous, readID, readSize)
    if not C_Container or not C_Container.GetContainerNumSlots or not C_Container.GetContainerItemInfo
        or not C_Container.GetContainerItemID then return end
    if Suite.CountWork then Suite.CountWork(bank and "bankScans" or "inventoryScans") end
    local counts, seen = {}, {}
    local view = captureView and { schema = 1, tabs = {}, totalSlots = 0, inWorld = true }
    for index, bag in ipairs(ids) do
        if not Integer(bag, 0, 1000) or seen[bag] then return end
        seen[bag] = true
        local slots = (readSize or C_Container.GetContainerNumSlots)(bag)
        if not Integer(slots, 0, 1000) then return end
        if slots == 0 then
            if bank then
                if not self:IsEmptyBankBag(bankType, index) then return end
            elseif not self:IsEmptyBagSlot(bag) then return end
        end
        local tab, prior
        if view and slots > 0 then
            view.totalSlots = view.totalSlots + slots
            if view.totalSlots > 2816 then view = nil
            else
                tab = { bag = bag, size = slots, slots = {} }
                view.tabs[#view.tabs + 1] = tab
                prior = self:PreviousSlots(previous, #view.tabs, bag)
            end
        end
        for slot = 1, slots do
            local info = (reader or C_Container.GetContainerItemInfo)(bag, slot)
            if not Suite.IsReadable(info) then return end
            if info == nil then
                local id = (readID or C_Container.GetContainerItemID)(bag, slot)
                -- Distinguish an empty slot from an occupied slot whose record is loading.
                if not Suite.IsReadable(id) then return end
                if id ~= nil then
                    -- This is the first blocking slot. No later slot can
                    -- complete this snapshot until its record arrives.
                    if trackPending and Integer(id, 1, 2147483647) then
                        if bank then trackPending[bankType] = id else self.pendingBagItem = id end
                    end
                    return
                end
            else
                if type(info) ~= "table" or not Integer(info.itemID, 1, 2147483647)
                    or not Integer(info.stackCount, 1, 1000000000) then return end
                local count = (counts[info.itemID] or 0) + info.stackCount
                if count > 1000000000 then return end
                counts[info.itemID] = count
                if view then
                    tab.slots[slot] = SlotRecord(info, prior and prior[slot])
                    if not tab.slots[slot] then
                        if trackPending and not bank then self.pendingBagItem = info.itemID end
                        view = nil
                    end
                end
            end
        end
    end
    local at = Timestamp()
    if view and view.totalSlots > 0 then view.at = at else view = nil end
    return { items = counts, at = at }, view
end

function Inventory:ScanBank(bankType, reader, pending)
    if not self.bankOpen or not Integer(bankType, 0, 2) or not C_Bank or not C_Bank.CanViewBank
        or not C_Bank.FetchPurchasedBankTabIDs or not C_Bank.FetchNumPurchasedBankTabs then return end
    local viewable = C_Bank.CanViewBank(bankType)
    if not Suite.IsReadable(viewable) or viewable ~= true then return end
    local ids = C_Bank.FetchPurchasedBankTabIDs(bankType)
    local purchased = C_Bank.FetchNumPurchasedBankTabs(bankType)
    if not Suite.IsReadable(ids) or type(ids) ~= "table" or not Integer(purchased, 0, 100)
        or #ids ~= purchased then return end
    -- The personal bank does not have readable contents before the first tab.
    if bankType == Enum.BankType.Character and purchased == 0 then return end
    local limit = BagLimit()
    if not limit then return end
    for _, id in ipairs(ids) do if not Integer(id, limit + 1, 1000) then return end end
    return self:ScanContainers(ids, true, bankType, false, reader, pending)
end

function Inventory:ScanBagView(ids)
    local _, view = self:ScanContainers(ids, false, nil, true)
    return view
end

function Inventory:Refresh(pass, bankOnly)
    if not self:Enabled() or self.loggingOut then return end
    if not bankOnly then self.bagsComplete, self.pendingBagItem = nil, nil end
    local character, region = self:Character()
    if not character then return end
    local limit = not bankOnly and BagLimit()
    if bankOnly and Suite.CountWork then Suite.CountWork("inventoryBagScanSkipped") end
    if limit then
        local ids = {}
        for bag = 0, limit do ids[#ids + 1] = bag end
        local snapshot, view = self:ScanContainers(ids, false, nil, true, pass and pass.read, true, character.bagView, pass and pass.readID, pass and pass.slots)
        if snapshot then character.bags = snapshot end
        if view then
            character.bagView = view
            self.bagsComplete = true
        end
    end
    self.pendingBanks = self.bankOpen and {} or nil
    local types = Enum and Enum.BankType
    if types then
        if pass and (pass.personal or pass.account) and Suite.CountActivity then Suite.CountActivity("bankAggregateReuse") end
        local bank = not (pass and pass.personal) and self:ScanBank(types.Character, pass and pass.read, self.pendingBanks)
        if bank then character.bank = bank end
        local account = not (pass and pass.account) and self:ScanBank(types.Account, pass and pass.read, self.pendingBanks)
        if account then self:Database().accountBanks[region] = account end
    end
    self:NotifyViews(pass)
    if Suite.ProfessionLeveling then Suite.ProfessionLeveling:InventoryChanged() end
    if Suite.ShoppingList then Suite.ShoppingList:Changed() end
end

function Inventory:Cancel()
    if self.timer then self.timer:Cancel(); self.timer = nil end
end

function Inventory:Schedule(bankOnly, worldEntry)
    if self.timer then
        if not bankOnly then self.bankOnly = nil end
        if Suite.CountActivity then Suite.CountActivity("inventoryMerged") end
    end
    if not self:Enabled() or self.loggingOut or self.timer or not C_Timer or not C_Timer.NewTimer then return end
    self.bankOnly = bankOnly
    self.timer = self:QueueRead(function(pass)
        local only = self.bankOnly
        self.timer, self.bankOnly = nil, nil
        self:Refresh(pass, only)
    end, false, worldEntry and 0.35 or nil)
end

function Inventory:OnEvent(event, id)
    if Suite.CountActivity then Suite.CountActivity("dispatchInventory") end
    if not self:Enabled() then return end
    if event == "BAG_UPDATE_DELAYED" then
        if Suite.CountActivity then Suite.CountActivity("inventoryBagEvent") end
        -- Allow one short extension per batch when another loot event
        -- arrives before the scheduled read. Continuous loot cannot starve it.
        if batch then batch.loot = true end
        if batch and not batch.extended and (batch.afterExit or self.timer and batch.jobs[self.timer]) then
            batch.extended = true
            batch.timer:Cancel()
            batch.timer = C_Timer.NewTimer(0.25, batch.run)
            if Suite.CountActivity then Suite.CountActivity("inventoryLootBurst") end
        end
    end
    -- An inaccessible tab cannot be completed by a random item load.
    if event == "ITEM_DATA_LOAD_RESULT" then
        local known = Integer(id, 1, 2147483647)
        local needed = not self.bagsComplete and (not self.pendingBagItem or not known or id == self.pendingBagItem)
        if self.bankOpen and self.pendingBanks then
            for _, blocked in pairs(self.pendingBanks) do
                if not known or blocked == id then needed = true; break end
            end
            if Suite.CountWork then Suite.CountWork(needed and "inventoryPendingLoad" or "inventoryBankFiltered") end
        end
        if Suite.CountItemLoad then Suite.CountItemLoad("Inventory", needed, id) end
        if not needed then return end
        if self.timer and not self.bankOnly then
            if Suite.CountActivity then Suite.CountActivity("inventoryLoadMerged") end
            return
        end
    else self.pendingBanks, self.pendingBagItem = nil, nil end
    if event == "PLAYER_ENTERING_WORLD" then
        self.loggingOut = nil
        local view = Suite.OfflineBags and Suite.OfflineBags.frame
        if view then view:Hide() end
    elseif event == "BANKFRAME_OPENED" then self.bankOpen = true
    elseif event == "BANKFRAME_CLOSED" then
        -- Never read empty/inaccessible bank containers after leaving the bank.
        self.bankOpen = false
    elseif event == "PLAYER_LOGOUT" then
        -- Container capacities can remain readable after the client has cleared item data.
        self.loggingOut = true
        self:Cancel(); return
    end
    -- Allow the first world frame to settle. Keep existing shared reads and
    -- bank jobs intact if another consumer already needs an earlier pass.
    self:Schedule(event == "ITEM_DATA_LOAD_RESULT" and self.bankOpen and self.bagsComplete, event == "PLAYER_ENTERING_WORLD")
end

function Inventory:Apply()
    if not self:Enabled() then
        self:Cancel()
        Suite.pending.inventory = nil
        if self.events then self.events:UnregisterAllEvents() end
        self.active, self.bankOpen = nil, nil
        return
    end
    Suite.AfterCombat("inventory", function()
        if not self:Enabled() or self.active then return end
        if not self.events then
            self.events = CreateFrame("Frame")
            self.events:SetScript("OnEvent", function(_, event, id) self:OnEvent(event, id) end)
        end
        self.active = true
        local shown = BankFrame and BankFrame.IsShown and BankFrame:IsShown()
        self.bankOpen = Suite.IsReadable(shown) and shown == true
        for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED",
            "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED",
            "BANK_TABS_CHANGED", "ITEM_DATA_LOAD_RESULT", "PLAYER_LOGOUT" }) do self.events:RegisterEvent(event) end
        self:Refresh()
    end)
end

local function Count(snapshot, id)
    if not Suite.IsReadable(snapshot) or type(snapshot) ~= "table"
        or not Suite.IsReadable(snapshot.items) or type(snapshot.items) ~= "table" then return end
    local value = snapshot.items[id]
    if not Suite.IsReadable(value) then return end
    if value == nil then return 0 end
    if Integer(value, 0, 1000000000) then return value end
end

function Inventory:Summary(id, includeEmpty, carriedSnapshot)
    if not Integer(id, 1, 2147483647) then return end
    local region = Region()
    if not region then return end
    local db, rows, total, incomplete, observed = self:Database(), {}, 0, false, false
    local current, found, oldestAt, undated
    if carriedSnapshot ~= nil and type(UnitGUID) == "function" then
        local ok, guid = pcall(UnitGUID, "player")
        if ok and Text(guid) then current = guid end
    end
    -- Without identity we cannot tell which saved bags the live scan replaces.
    if carriedSnapshot ~= nil and not current then return nil, "identity" end
    local function Age(snapshot, count)
        if count == nil then return end
        local at = Suite.IsReadable(snapshot) and type(snapshot) == "table" and snapshot.at
        if Integer(at, 1, 10000000000) then oldestAt = oldestAt and math.min(oldestAt, at) or at
        else undated = true end
    end
    for guid, character in pairs(db.characters) do
        if Text(guid) and Suite.IsReadable(character) and type(character) == "table" and Text(character.name)
            and RegionID(character.region) and character.region == region then
            local bagSnapshot = guid == current and carriedSnapshot or character.bags
            if guid == current then found = true end
            local bags, bank = Count(bagSnapshot, id), Count(character.bank, id)
            Age(bagSnapshot, bags); Age(character.bank, bank)
            if bags ~= nil or bank ~= nil then observed = true end
            if bags == nil or bank == nil then incomplete = true end
            local amount = (bags or 0) + (bank or 0)
            if amount > 0 then
                rows[#rows + 1] = { name = character.name, realm = Text(character.realm) and character.realm or nil, guid = guid, class = character.class,
                    bags = bags, bank = bank, current = guid == self.guid }
                total = total + amount
            end
        end
    end
    if current and not found then
        local count = Count(carriedSnapshot, id)
        if count ~= nil then total, observed = total + count, true end
        incomplete = true -- This character's bank has not been recorded.
        Age(carriedSnapshot, count)
    end
    table.sort(rows, function(a, b)
        if a.current ~= b.current then return a.current end
        if a.name ~= b.name then return a.name < b.name end
        local leftRealm, rightRealm = a.realm or "", b.realm or ""
        if leftRealm ~= rightRealm then return leftRealm < rightRealm end
        return a.guid < b.guid
    end)
    local account = Count(db.accountBanks[region], id)
    Age(db.accountBanks[region], account)
    if account ~= nil then observed = true end
    if account == nil then incomplete = true end
    total = total + (account or 0)
    if total == 0 and not includeEmpty then return end
    return { rows = rows, total = total, account = account, incomplete = incomplete, observed = observed,
        oldestAt = oldestAt, undated = undated == true }
end

local function Component(value)
    return Suite.IsReadable(value) and type(value) == "number" and value >= 0 and value <= 1
end

local function CharacterStyle(class)
    local icon, r, g, b = "", 1, 0.82, 0
    if not Text(class) then return icon, r, g, b end
    local color = Suite.IsReadable(RAID_CLASS_COLORS) and type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[class]
    if Suite.IsReadable(color) and type(color) == "table"
        and Component(color.r) and Component(color.g) and Component(color.b) then
        r, g, b = color.r, color.g, color.b
    end
    local coords = Suite.IsReadable(CLASS_ICON_TCOORDS) and type(CLASS_ICON_TCOORDS) == "table" and CLASS_ICON_TCOORDS[class]
    if Suite.IsReadable(coords) and type(coords) == "table" and Component(coords[1]) and Component(coords[2])
        and Component(coords[3]) and Component(coords[4]) then
        -- Native class artwork, cropped with Blizzard's shared class coordinates.
        icon = string.format("|TInterface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes:16:16:0:0:256:256:%d:%d:%d:%d|t ",
            coords[1] * 256, coords[2] * 256, coords[3] * 256, coords[4] * 256)
    end
    return icon, r, g, b
end

local function CountLabel(label, amount)
    return "|cff80bfff" .. label .. ":|r " .. string.format("%d", amount)
end

function Inventory:AddTooltip(tooltip, item, record)
    if not Suite.db.itemInventory or record.inventoryDone then return end
    if not Suite.IsReadable(item) then return end
    local id = item
    if type(item) == "string" then
        id = tonumber(item:match("item:(%d+)"))
        if not id and C_Item and C_Item.GetItemInfoInstant then id = C_Item.GetItemInfoInstant(item) end
    end
    local summary = self:Summary(id)
    if not summary then return end
    record.inventoryDone = true
    tooltip:AddLine(" ")
    tooltip:AddDoubleLine("Inventory", CountLabel(summary.incomplete and "Known total" or "Total", summary.total),
        1, 0.82, 0, 1, 1, 1)
    if Suite.db.inventoryDetail == "total" then return end
    if Suite.db.inventoryDetail == "shift" then
        local shift = IsShiftKeyDown and IsShiftKeyDown()
        if not Suite.IsReadable(shift) or shift ~= true then return end
    end
    local names = {}
    for _, row in ipairs(summary.rows) do names[row.name] = (names[row.name] or 0) + 1 end
    for _, row in ipairs(summary.rows) do
        local icon, r, g, b = CharacterStyle(row.class)
        local label = names[row.name] > 1 and row.realm and row.name .. "-" .. row.realm or row.name
        local counts = {}
        if row.bags and row.bags > 0 then counts[#counts + 1] = CountLabel("Bags", row.bags) end
        if row.bank and row.bank > 0 then counts[#counts + 1] = CountLabel("Bank", row.bank) end
        tooltip:AddDoubleLine(icon .. label, table.concat(counts, ", "), r, g, b, 1, 1, 1)
    end
    if summary.account and summary.account > 0 then
        tooltip:AddDoubleLine("|TInterface\\Icons\\Spell_Fire_Fire:16:16|t Warband", CountLabel("Bank", summary.account),
            1, 0.82, 0, 1, 1, 1)
    end
end
