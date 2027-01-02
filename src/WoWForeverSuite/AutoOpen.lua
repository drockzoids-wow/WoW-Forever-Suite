local _, Suite = ...
local Open = {}
Suite.AutoOpen = Open
table.insert(Suite.modules, Open)

local function Probe(fn, ...)
    if type(fn) ~= "function" then return nil, "unavailable" end
    local ok, value = pcall(fn, ...)
    if not ok then return nil, "rejected" end
    if not Suite.IsReadable(value) then return nil, "restricted" end
    return value, "readable"
end
local function Read(fn, ...)
    local value = Probe(fn, ...)
    return value
end
local function Int(value, max)
    return Suite.IsReadable(value) and type(value) == "number" and value >= 0 and value <= max and value == math.floor(value)
end
function Open:Enabled()
    return Suite.db and Suite.IsReadable(Suite.db.autoOpenContainers) and Suite.db.autoOpenContainers == true
end
local contexts = { "MerchantFrame", "BankFrame", "BankPanel", "GuildBankFrame", "MailFrame", "TradeFrame",
    "AuctionHouseFrame", "AuctionFrame", "ItemInteractionFrame", "ScrappingMachineFrame", "ItemUpgradeFrame", "LootFrame" }
function Open:Idle()
    if InCombatLockdown() then return false, "combat" end
    if self.lootOpen then return false, "waiting for loot to close" end
    if Read(UnitIsDeadOrGhost, "player") ~= false then return false, "player dead or state unavailable" end
    for _, name in ipairs(contexts) do
        local frame = _G[name]
        if not Suite.IsReadable(frame) then return false, name .. " restricted" end
        -- BankPanel stays locally shown under a hidden BankFrame. Keep checking
        -- the bank root, and use effective visibility only for this child panel.
        local method = name == "BankPanel" and "IsVisible" or "IsShown"
        if frame and Read(frame[method], frame) ~= false then return false, name .. " open or state unavailable" end
    end
    for _, name in ipairs({ "GetCursorInfo", "UnitCastingInfo", "UnitChannelInfo" }) do
        local fn = _G[name]
        if type(fn) ~= "function" then return false, name .. " unavailable" end
        local ok, value
        if name == "GetCursorInfo" then ok, value = pcall(fn) else ok, value = pcall(fn, "player") end
        if not ok or not Suite.IsReadable(value) or value ~= nil then return false, name .. " active or unavailable" end
    end
    -- Native bag code tests SpellIsTargeting by truthiness. A successful nil
    -- result means no targeting; missing/rejected/restricted calls still block.
    local targeting, state = Probe(SpellIsTargeting)
    if state ~= "readable" then return false, "SpellIsTargeting " .. state end
    if targeting ~= nil and targeting ~= false then return false, "spell targeting active" end
    if Read(GetNumLootItems) ~= 0 then return false, "loot present or count unavailable" end
    return true, "ready"
end
-- Only the shape is shared. Every walk still reads current space, family
-- and slot counts. Replace a resized bag without changing an active walk.
local bagShapes = {}
function Open:Bags()
    local api = C_Container
    if not api or type(api.GetContainerNumFreeSlots) ~= "function" then return nil, nil, "bag API unavailable" end
    local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS
    if not Int(last, 32) then last = NUM_BAG_SLOTS end
    if not Int(last, 32) then return nil, nil, "equipped bag range unavailable" end
    local bags, free = {}, 0
    for bag = 0, last do
        local count = Read(api.GetContainerNumSlots, bag)
        if not Int(count, 200) then return nil, nil, "bag " .. bag .. " size unavailable" end
        local shape = bagShapes[bag]
        if not shape or shape.count ~= count then
            shape = { id = bag, count = count }
            bagShapes[bag] = shape
            if Suite.CountWork then Suite.CountWork("autoShapeBuild") end
        elseif Suite.CountWork then Suite.CountWork("autoShapeReuse") end
        bags[#bags + 1] = shape
        if count > 0 then
            local ok, available, family = pcall(api.GetContainerNumFreeSlots, bag)
            if not ok or not Int(available, count) or not Int(family, 2147483647) then return nil, nil, "bag " .. bag .. " space/type unavailable" end
            if family == 0 then free = free + available end
        end
    end
    if free >= 1 then return bags, free, "ready" end
    return nil, free, "no free regular bag slot"
end
local function LockLabel(text, label)
    if not Suite.IsReadable(label) or type(label) ~= "string" or label == "" then return false end
    return text == label or text:sub(1, #label) == label and text:sub(#label + 1):match("^%s*%(%d+%)$")
end
function Open:Openable(info, bag, slot, inspect)
    -- Some openable items expose their native opening prompt without hasLoot.
    -- Use that exact localized signal, never an item name or a generic use spell.
    if not Suite.IsReadable(info.hasLoot) or type(info.hasLoot) ~= "boolean" then return false, "loot flag unavailable or restricted" end
    -- The bag slot's busy flag is independent of a lock that needs picking.
    if info.hasLoot and not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then return true, "loot flag" end
    local prompt = Suite.IsReadable(ITEM_OPENABLE) and type(ITEM_OPENABLE) == "string" and ITEM_OPENABLE ~= "" and ITEM_OPENABLE
    if not info.hasLoot and not prompt then return false, "localized opening prompt unavailable" end
    if Suite.CountWork then Suite.CountWork("autoTooltipReads") end
    local data, state = Probe(C_TooltipInfo and C_TooltipInfo.GetBagItem, bag, slot)
    if state ~= "readable" then return false, "bag tooltip " .. state end
    if type(data) ~= "table" then return false, "bag tooltip not ready" end
    if not Suite.IsReadable(data.id) or data.id ~= nil and data.id ~= info.itemID then return false, "tooltip item ID mismatched or restricted" end
    local lines = data.lines
    local found, populated = false, 0
    if Suite.IsReadable(lines) and type(lines) == "table" then
        for _, line in ipairs(lines) do
            if not Suite.IsReadable(line) or type(line) ~= "table" or not Suite.IsReadable(line.leftText) then
                return false, "tooltip line unavailable or restricted"
            end
            if type(line.leftText) == "string" and line.leftText ~= "" then
                populated = populated + 1
                if line.leftText == prompt then found = true end
            end
        end
    end
    if (info.hasLoot and populated > 0) or found then
        for _, line in ipairs(lines) do
            if type(line.leftText) == "string" then
                local text = line.leftText:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                if LockLabel(text, LOCKED) or LockLabel(text, ITEM_LOCKED) or LockLabel(text, "Locked") then
                    return false, "container requires unlocking"
                end
            end
        end
        return true, info.hasLoot and "loot flag" or "native opening prompt"
    end
    -- Sparse native tooltips can fill asynchronously. Only their own update
    -- wakes another scan; hovering unrelated UI must not cause repeated work.
    if not inspect and Int(data.dataInstanceID, 2147483647) then
        self.tooltipWait = self.tooltipWait or {}; self.tooltipWait[data.dataInstanceID] = info.itemID
    end
    -- Only reuse a populated negative with a matching ID and an update
    -- token. A sparse result stays unresolved, even when a second
    -- notification in the same loot burst can share that observation.
    if Suite.CountActivity and not inspect and not info.hasLoot then
        Suite.CountActivity(populated < 2 and "autoTipSparse" or data.id ~= info.itemID and "autoTipIdentity"
            or not Int(data.dataInstanceID, 2147483647) and "autoTipNoToken" or "autoTipCacheable")
    end
    local negative = not info.hasLoot and data.id == info.itemID and populated >= 2
        and Int(data.dataInstanceID, 2147483647) and data.dataInstanceID
    local sparse = populated == 1 and data.id == info.itemID and not info.hasLoot
        and Int(data.dataInstanceID, 2147483647) and data.dataInstanceID
    return false, "native opening prompt absent, loading or restricted", negative, sparse
end
-- One private cursor per synchronous walk. Never pass it to item use,
-- store it in a candidate, or share it with a reentrant walk.
local function ScanCursor()
    local cursor = Read(ItemLocation and ItemLocation.CreateEmpty, ItemLocation)
    if type(cursor) == "table" and type(cursor.SetBagAndSlot) == "function"
        and type(cursor.GetBagAndSlot) == "function" then return cursor end
end

local function BagLocation(cursor, bag, slot)
    if cursor and pcall(cursor.SetBagAndSlot, cursor, bag, slot) then
        local ok, currentBag, currentSlot = pcall(cursor.GetBagAndSlot, cursor)
        if ok and Suite.IsReadable(currentBag) and Suite.IsReadable(currentSlot)
            and currentBag == bag and currentSlot == slot then
            if Suite.CountWork then Suite.CountWork("autoLocationReuse") end
            return cursor
        end
    end
    if Suite.CountWork then Suite.CountWork("autoLocationBuild") end
    return Read(ItemLocation and ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
end

-- A unique slot can confirm duplicate load notifications in constant time.
-- Multiple stacks retain the ordinary whole-index validation path.
local function RememberSlot(index, key, id)
    index.slots[key] = id
    local prior = index[id]
    index[id] = prior and prior ~= key and true or key
end

function Open:Candidate(bag, slot, inspect, carried, cursor, pass)
    local info, status = Probe(pass and pass.read or C_Container and C_Container.GetContainerItemInfo, bag, slot)
    local key = bag * 1024 + slot
    if carried then
        local id = type(info) == "table" and info.itemID
        if not (Int(id, 10000000) and id > 0) and (info ~= nil or status ~= "readable") then carried.unknown = true
        elseif info == nil and C_Container.GetContainerItemID then
            local pending, state = Probe(pass and pass.readID or C_Container.GetContainerItemID, bag, slot)
            if Int(pending, 10000000) and pending > 0 then id = pending
            elseif state ~= "readable" or pending ~= nil then carried.unknown = true end
        elseif info == nil then carried.unknown = true end
        if Int(id, 10000000) and id > 0 then
            if carried.slots then RememberSlot(carried, key, id) else carried[id] = true end
        end
    end
    if type(info) ~= "table" then return nil, "empty or unreadable slot" end
    if not Suite.IsReadable(info.isLocked) or info.isLocked ~= false then return nil, "item locked or lock state unavailable" end
    if not Int(info.itemID, 10000000) or info.itemID == 0
        or not Int(info.stackCount, 1000000000) or info.stackCount == 0 then return nil, "item ID/count unavailable" end
    local location = BagLocation(cursor, bag, slot)
    if not location then return nil, "item location unavailable" end
    local guid, state = Probe(C_Item and C_Item.GetItemGUID, location)
    if type(guid) ~= "string" or guid == "" then return nil, "item GUID " .. (state == "readable" and "missing" or state) end
    if carried and carried.trace then
        carried.trace.counts[key], carried.trace.guids[key] = info.stackCount, guid
    end
    -- One attempt per unchanged physical stack. Sorting/moving cannot cause an
    -- unopenable lockbox or a rejected native request to loop indefinitely.
    if self.attempted and self.attempted[guid] == info.stackCount then return nil, "unchanged stack already attempted" end
    -- Only the background walk passes carried. Inspection and the final
    -- pre-use identity check always consult the current native tooltip.
    local old = carried and self.negatives and self.negatives[key]
    if old and old.guid == guid and old.id == info.itemID and old.count == info.stackCount
        and Suite.IsReadable(info.hasLoot) and info.hasLoot == false then
        self.tooltipWait = self.tooltipWait or {}
        self.tooltipWait[old.token] = old.id
        if Suite.CountWork then Suite.CountWork("autoNegativeHits") end
        return nil, "no opening prompt"
    end
    if carried and self.negatives then self.negatives[key] = nil end
    -- During unrelated readable loot, fold one repeat of a recent one-line
    -- tooltip. Never treat it as resolved or suppress a native retry.
    local recent = carried and self.sparse and self.sparse[key]
    if recent then self.sparse[key] = nil end
    if recent and Suite.CountActivity then
        Suite.CountActivity(not carried.loot and "autoSparseNoHint" or carried.loot[info.itemID] and "autoSparseMatched"
            or (not carried.stamp or carried.stamp < recent.time or carried.stamp - recent.time >= 4)
                and "autoSparseExpired" or "autoSparseCheck")
    end
    if recent and carried.loot and not carried.loot[info.itemID] and recent.id == info.itemID
        and recent.guid == guid and recent.count == info.stackCount and Suite.IsReadable(info.hasLoot)
        and info.hasLoot == false and carried.stamp and carried.stamp >= recent.time and carried.stamp - recent.time < 4 then
        carried.unresolved = carried.unresolved or {}
        carried.unresolved[info.itemID] = true
        self.tooltipWait = self.tooltipWait or {}
        self.tooltipWait[recent.token] = info.itemID
        if Suite.CountActivity then Suite.CountActivity("autoLootSparseFold") end
        return nil, "waiting for tooltip"
    end
    local openable, reason, token, sparse = self:Openable(info, bag, slot, inspect)
    if carried and sparse and carried.stamp then
        self.sparse = self.sparse or {}
        local entry = recent or {}
        entry.id, entry.guid, entry.count = info.itemID, guid, info.stackCount
        entry.time, entry.token = carried.stamp, sparse
        self.sparse[key] = entry
        if Suite.CountActivity then Suite.CountActivity("autoSparseTracked") end
    end
    if carried and not openable and not token and carried.slots then
        if Suite.CountWork then
            Suite.CountWork(carried.unresolved and carried.unresolved[info.itemID] and "autoUnresolvedExtraStack" or "autoUnresolvedFirst")
        end
        -- An unresolved result is never a negative. Keep it eligible for
        -- a fresh probe on the next matching load, unlock or tooltip event.
        carried.unresolved = carried.unresolved or {}
        carried.unresolved[info.itemID] = true
    end
    if carried and token then
        self.negatives = self.negatives or {}
        self.negatives[key] = { guid = guid, id = info.itemID, count = info.stackCount, token = token,
            loaded = Read(C_Item and C_Item.IsItemDataCachedByID, info.itemID) == true }
    end
    if carried and Suite.CountActivity then
        Suite.CountActivity(openable and "autoPromptFound" or token and "autoPromptConfirmed"
            or Suite.IsReadable(info.hasLoot) and info.hasLoot == true and "autoPromptLootPending" or "autoPromptUnconfirmed")
    end
    if not openable then return nil, reason end
    return { bag = bag, slot = slot, id = info.itemID, count = info.stackCount, guid = guid }, reason
end
function Open:Cancel(keepConfirmed)
    for _, key in ipairs({ "timer", "settle" }) do
        if self[key] then self[key]:Cancel(); self[key] = nil end
    end
    self.combatBags, self.castWake, self.merchantWake = nil, nil, nil
    self.sparse, self.lootHint, self.pendingLoot, self.lootSession = nil, nil, nil, nil
    self.inFlight, self.merchantFiltered = nil, nil
    self.unlockDelta, self.unlockWake = nil, nil
    self.retryIDs, self.carried = nil, nil
    self.pendingBags, self.changedBags, self.unknownBag, self.softWake = nil, nil, nil, nil
    -- Combat and loot closure end work, but do not change stack identity.
    -- Keep the token map so native invalidations still reach cached stacks.
    if not keepConfirmed then
        if self.negatives and Suite.CountWork then Suite.CountWork("autoCacheResets") end
        self.negatives, self.tooltipWait = nil, nil
    end
end
function Open:PruneAttempts(bags, pass)
    if not self.attempted or not next(self.attempted) then return end
    local api, item = C_Container or {}, C_Item or {}
    local present, cursor = {}, ScanCursor()
    for _, bag in ipairs(bags) do
        -- A temporarily unavailable backpack must not look like an empty inventory.
        if bag.id == 0 and bag.count == 0 then return end
        if bag.count == 0 then
            local inventorySlot = Read(api.ContainerIDToInventoryID, bag.id)
            if not Int(inventorySlot, 1000) or inventorySlot == 0 then return end
            local equipped, state = Probe(GetInventoryItemID, "player", inventorySlot)
            if state ~= "readable" or equipped ~= nil then return end
        end
        for slot = 1, bag.count do
            local location = BagLocation(cursor, bag.id, slot)
            if not location then return end
            local exists = Read(item.DoesItemExist, location)
            local info, state = Probe(pass and pass.read or api.GetContainerItemInfo, bag.id, slot)
            if Suite.CountWork then Suite.CountWork(pass and pass.read and "autoPruneShared" or "autoPruneDirect") end
            if state ~= "readable" then return end
            if exists == true and type(info) == "table" and Int(info.itemID, 10000000) and info.itemID > 0
                and Int(info.stackCount, 1000000000) and info.stackCount > 0 then
                local guid = Read(item.GetItemGUID, location)
                if type(guid) ~= "string" or guid == "" then return end
                present[guid] = true
            elseif exists ~= false or info ~= nil then return end
        end
        if Read(api.GetContainerNumSlots, bag.id) ~= bag.count then return end
    end
    -- Commit only a complete scan. Keep unchanged carried stacks deduplicated,
    -- including locked or rejected containers, but retire vanished identities.
    for guid in pairs(self.attempted) do
        if not present[guid] then self.attempted[guid] = nil end
    end
end
function Open:Run(retryIDs, changed, pass, loot)
    if not self.active or not self:Enabled() or self.inFlight then return end
    if not self:Idle() then
        if Suite.CountActivity then Suite.CountActivity("autoBlockedInteraction") end
        self.carried = nil
        return
    end
    if not C_Container or type(C_Container.UseContainerItem) ~= "function" then return end
    local bags = self:Bags()
    if not bags then
        if Suite.CountActivity then Suite.CountActivity("autoBlockedBags") end
        self.carried = nil
        return
    end
    local now = Read(GetTime)
    if type(now) == "number" then self.lastRun = now end
    if Suite.CountActivity then
        if type(now) == "number" then
            if self.lastProfileScan and now >= self.lastProfileScan and now - self.lastProfileScan <= 1 then
                Suite.CountActivity("autoRepeatScan")
                Suite.CountActivity(now - self.lastProfileScan < 0.5 and "autoRepeatUnderHalf" or "autoRepeatUnderOne")
            end
            self.lastProfileScan = now
        end
    end
    -- A metadata-only retry can revisit the last known matching slots.
    -- A known bag change can reuse the other bags from a completed walk.
    local prior = self.carried
    local carried = retryIDs and prior
    local old = changed and self.carried
    if old and old.sizes and #old.sizes == #bags then
        for index, bag in ipairs(bags) do
            if old.sizes[index] ~= bag.count then old = nil; break end
        end
    else old = nil end
    if carried then
        local sizes = carried.sizes
        if not sizes or #sizes ~= #bags then carried = nil
        else
            for index, bag in ipairs(bags) do
                if sizes[index] ~= bag.count then carried = nil; break end
            end
        end
        if not carried and Suite.CountActivity then Suite.CountActivity("autoRetryResize") end
    end
    if Suite.CountActivity and not carried and not old then
        Suite.CountActivity(not self.carried and "autoFullNoIndex" or changed and "autoFullSize" or "autoFullBroad")
    end
    if Suite.CountActivity then
        local full = not (carried or old)
        if self.profileFull ~= nil then
            Suite.CountActivity(self.profileFull and (full and "autoFullAfterFull" or "autoTargetAfterFull")
                or (full and "autoFullAfterTarget" or "autoTargetAfterTarget"))
        end
        self.profileFull = full
    end
    if Suite.CountWork then Suite.CountWork((carried or old) and "autoTargetedScans" or "autoFullScans") end
    if Suite.CountActivity and old then Suite.CountActivity("autoChangedBagPass") end
    if carried then
        if carried.unresolved then
            for id in pairs(retryIDs) do
                if carried.unresolved[id] and Suite.CountWork then Suite.CountWork("autoUnresolvedRetry") end
                carried.unresolved[id] = nil
            end
        end
        for token, id in pairs(self.tooltipWait or {}) do
            if retryIDs[id] then self.tooltipWait[token] = nil end
        end
    else
        retryIDs = nil
        if not old then
            self:PruneAttempts(bags, pass)
            self.tooltipWait = nil
        end
        -- Opening an earlier slot can end this walk before another cached
        -- stack is visited. Keep its native invalidation token reachable.
        if self.negatives then
            self.tooltipWait = self.tooltipWait or {}
            for _, entry in pairs(self.negatives) do self.tooltipWait[entry.token] = entry.id end
        end
        carried = { slots = {}, sizes = {} }
        if not old and Suite.ProfileStacks then carried.trace = Suite.ProfileStacks() end
        for index, bag in ipairs(bags) do carried.sizes[index] = bag.count end
    end
    self.carried = nil
    carried.stamp = type(now) == "number" and now or nil
    carried.loot = not retryIDs and loot or nil
    if loot and Suite.CountActivity then
        Suite.CountActivity(old and "autoLootDelta" or "autoLootFallback")
        Suite.CountActivity(next(loot) and "autoHintItems" or "autoHintCoins")
        if not old then
            Suite.CountActivity(not prior and "autoFallbackNoIndex" or changed and "autoFallbackResize"
                or self.unknownBag and "autoFallbackUnknown" or self.pendingBags and "autoFallbackPending"
                or "autoFallbackNoDelta")
        end
    end
    local lootReads = 0
    local cursor = ScanCursor()
    for _, bag in ipairs(bags) do
        for slot = 1, bag.count do
            local item
            local key = bag.id * 1024 + slot
            if old and not changed[bag.id] then
                local id = old.slots[key]
                if id then
                    RememberSlot(carried, key, id)
                    if old.unresolved and old.unresolved[id] then
                        carried.unresolved = carried.unresolved or {}
                        carried.unresolved[id] = true
                    end
                end
                if Suite.CountActivity then Suite.CountActivity("autoSlotSkip") end
            elseif not retryIDs or retryIDs[carried.slots[key]] then
                if Suite.CountActivity then Suite.CountActivity("autoSlotRead") end
                if loot then lootReads = lootReads + 1 end
                item = self:Candidate(bag.id, slot, false, carried, cursor, pass)
                if old and old.slots[key] ~= carried.slots[key] and Suite.CountActivity then Suite.CountActivity("autoSlotChanged") end
            end
            if item then
                -- Recheck current slot identity, space and interaction context
                -- immediately before using it. No vendor/bank use is permitted.
                if not self:Idle() or not self:Bags() then return end
                local current = self:Candidate(item.bag, item.slot)
                if not current or current.guid ~= item.guid or current.id ~= item.id or current.count ~= item.count then return end
                self.attempted = self.attempted or {}; self.attempted[item.guid] = item.count
                self.inFlight = true
                local ok = pcall(C_Container.UseContainerItem, item.bag, item.slot)
                self.lastAttempt = { id = item.id, bag = item.bag, slot = item.slot, result = ok and "request sent; loot not confirmed" or "native request rejected" }
                if not ok then
                    self.inFlight = nil
                    self:Queue() -- Skip this attempted stack and continue with other containers.
                    return
                end
                if self.active and self:Enabled() and self.inFlight then
                    -- Bounded settling for containers that close without a loot
                    -- window (e.g. currency). This is not an idle polling timer.
                    self.settle = C_Timer.NewTimer(2, function()
                        self.settle = nil; self.inFlight = nil; self:Queue()
                    end)
                end
                return
            end
        end
    end
    if loot and Suite.CountWork then
        Suite.CountWork("autoHintCompletedSlots", lootReads)
        Suite.CountWork(old and "autoDeltaSlots" or "autoFallbackSlots", lootReads)
        Suite.CountWork(old and "autoDeltaCompleted" or "autoFallbackCompleted")
    end
    if carried.unknown and Suite.CountActivity then Suite.CountActivity("autoIndexIncomplete") end
    if not carried.unknown then
        if carried.trace and Suite.ProfileStacks then
            Suite.ProfileStacks(carried)
            carried.trace = nil
        end
        if Suite.CountWork and not retryIDs and not old then
            local same = prior and prior.sizes and #prior.sizes == #bags
            if same then
                for i, bag in ipairs(bags) do
                    if prior.sizes[i] ~= bag.count then same = false; break end
                    for slot = 1, bag.count do
                        local key = bag.id * 1024 + slot
                        if prior.slots[key] ~= carried.slots[key] then same = false; break end
                    end
                    if not same then break end
                end
            end
            Suite.CountWork(not prior and "autoFullNoBaseline" or same and "autoFullSameIDs" or "autoFullChangedIDs")
        end
        if retryIDs and carried.unresolved and Suite.CountWork then
            for id in pairs(retryIDs) do
                if carried.unresolved[id] then Suite.CountWork("autoRetryStillUnresolved") end
            end
        end
        carried.loot, carried.stamp = nil, nil
        self.carried = carried
        if self.tooltipWait then
            for token, id in pairs(self.tooltipWait) do
                if not carried[id] then
                    self.tooltipWait[token] = nil
                    if Suite.CountWork then Suite.CountWork("autoTokenPruned") end
                end
            end
        end
        if not retryIDs and self.negatives then
            for key, old in pairs(self.negatives) do
                if carried.slots[key] ~= old.id then
                    self.negatives[key] = nil
                    if Suite.CountWork then Suite.CountWork("autoNegativePruned") end
                end
            end
        end
    end
end
local closing = { MERCHANT_CLOSED=true, BANKFRAME_CLOSED=true, MAIL_CLOSED=true, TRADE_CLOSED=true, AUCTION_HOUSE_CLOSED=true }
local bankNoise = { ITEM_UNLOCKED=true, ITEM_DATA_LOAD_RESULT=true, TOOLTIP_DATA_UPDATE=true,
    BAG_UPDATE=true, BAG_UPDATE_DELAYED=true, CURSOR_CHANGED=true }
local blockers = { "MerchantFrame", "BankFrame", "MailFrame", "TradeFrame", "AuctionHouseFrame", "AuctionFrame" }
function Open:Queue(id, changed, wake, closingFrame, settleEvent)
    if not self.active or not self:Enabled() or self.inFlight or InCombatLockdown()
        or not C_Timer or type(C_Timer.NewTimer) ~= "function" then return end
    -- Only park work for frames with a registered close event. Keep a
    -- close-triggered timer alive while the native frame finishes hiding.
    if not closingFrame and not self.timer then
        for _, name in ipairs(blockers) do
            local frame = _G[name]
            if Suite.IsReadable(frame) and frame and Read(frame.IsShown, frame) == true then
                self.carried = nil
                if Suite.CountActivity then Suite.CountActivity("autoPark_" .. name) end
                return
            end
        end
    end
    -- A pending metadata retry or an unrelated wakeup must not disappear
    -- behind a partial bag walk. Unknown bags always promote to a full walk.
    -- Loot closure and cast completion wake a blocked worker. A settled
    -- bag delta in the same timer window already covers these signals.
    if id and self.timer and self.retryIDs and self.retryIDs[id] then
        if Suite.CountActivity then Suite.CountActivity("autoRetryCoalesced") end
        return
    end
    if wake and self.unlockDelta then self.unlockWake = true end
    if wake and self.timer and (self.changedBags or self.softWake) then
        if Suite.CountActivity then Suite.CountActivity("autoWakeMerged") end
        return
    end
    -- Hold metadata separately until settled bags arrive. A wake alone
    -- must still visit every slot if no authoritative bag delta follows.
    if self.timer and self.carried and (wake and self.retryIDs or id and self.softWake) then
        self.softWake = true
        if id then
            self.retryIDs = self.retryIDs or {}
            self.retryIDs[id] = true
        end
        if Suite.CountActivity then Suite.CountActivity(self.pendingLoot and "autoHintRetryHeld" or "autoWakeRetryHeld") end
        return
    end
    -- A mixed metadata/bag burst only needs the changed bags plus the
    -- bags containing the requested IDs. A broad request still wins.
    if self.carried and self.timer and (changed and self.retryIDs or id and self.changedBags) then
        local bags = self.changedBags or changed
        local added = false
        for key, cached in pairs(self.carried.slots) do
            if cached == id or self.retryIDs and self.retryIDs[cached] then
                local bag = math.floor(key / 1024)
                if not bags[bag] then bags[bag], added = true, true end
            end
        end
        if not added and Suite.CountActivity then Suite.CountActivity("autoRetryCovered") end
        self.changedBags, self.retryIDs, self.softWake = bags, nil, nil
        if Suite.CountActivity then Suite.CountActivity("autoMixedTargeted") end
        return
    end
    if Suite.CountActivity and self.timer and (self.retryIDs or id and self.changedBags) and not (id and self.retryIDs) then
        Suite.CountActivity("autoPromoteMixed")
    end
    if changed and self.carried and (not self.timer or self.changedBags or self.softWake) then
        self.changedBags = self.changedBags or {}
        for bag in pairs(changed) do self.changedBags[bag] = true end
    else self.changedBags = nil end
    self.softWake = wake and not self.timer or nil
    if not id or not self.carried then self.retryIDs = nil
    elseif not self.timer or self.retryIDs then
        self.retryIDs = self.retryIDs or {}
        self.retryIDs[id] = true
    end
    if self.timer then return end
    local now = Read(GetTime)
    local recent = type(now) == "number" and self.lastRun and now >= self.lastRun and now - self.lastRun < 0.5
    if recent and Suite.CountActivity then Suite.CountActivity("autoBurstWait") end
    local unresolved = id and self.carried and self.carried.unresolved and self.carried.unresolved[id]
    if unresolved and Suite.CountWork then Suite.CountWork("autoUnresolvedBatch") end
    local function Finish(pass, resumed)
        local pause = not pass and not resumed and Suite.BagSort:Remaining()
        if pause then
            if Suite.CountActivity then Suite.CountActivity("sortAutoWait") end
            local delayed
            delayed = C_Timer.NewTimer(pause, function()
                if self.timer == delayed then Finish(nil, true) end
            end)
            self.timer = delayed
            return
        end
        -- Keep the first broad walk off the same frame as supply scans.
        -- Never carry a shared reader or a previous slot across this delay.
        if pass and pass.read and (pass.worldEntry or settleEvent == "PLAYER_ENTERING_WORLD") then
            if Suite.CountActivity then Suite.CountActivity("autoEntryYield") end
            local delayed
            delayed = C_Timer.NewTimer(0.1, function()
                if self.timer ~= delayed then return end
                if Suite.CountActivity then Suite.CountActivity("autoEntryResume") end
                Finish()
            end)
            self.timer = delayed
            return
        end
        if pass and pass.read and Suite.CountWork then Suite.CountWork("autoSharedWalk") end
        local ids, dirty = self.retryIDs, self.changedBags
        if self.softWake then
            local coins = self.pendingLoot and not next(self.pendingLoot)
            -- Cast completion and coin-only loot can unblock existing
            -- candidates. Neither reports a newly carried item. Revisit
            -- every unconfirmed bag and keep resize detection in Run.
            if (coins or self.castWake) and self.carried and not self.pendingBags and not self.unknownBag then
                dirty = {}
                for key, itemID in pairs(self.carried.slots) do
                    if not (self.negatives and self.negatives[key]) or ids and ids[itemID] then
                        dirty[math.floor(key / 1024)] = true
                    end
                end
                if Suite.CountActivity then Suite.CountActivity(coins and "autoCoinRecheck" or "autoCastRecheck") end
            elseif Suite.CountActivity then
                Suite.CountActivity("autoWakeFull")
                Suite.CountActivity(self.unknownBag and "autoWakeUnknown" or self.pendingBags and "autoWakeUnsettled"
                    or self.pendingLoot and "autoWakeItem" or self.castWake and "autoWakeCast" or "autoWakeNoHint")
            end
            ids = nil
        end
        -- An unlock identifies one slot, not every item in a loot session.
        -- Only a settled bag event can narrow an overlapping loot wake.
        if self.unlockWake then
            dirty, ids = nil, nil
            if Suite.CountActivity then Suite.CountActivity("autoUnlockFallback") end
        end
        self.unlockDelta, self.unlockWake = nil, nil
        if self.pendingLoot and Suite.CountActivity then Suite.CountActivity("autoHintDispatched") end
        self.softWake, self.castWake, self.merchantWake = nil, nil, nil
        self.timer, self.retryIDs, self.changedBags = nil, nil, nil
        local loot = self.pendingLoot
        self.pendingLoot = nil
        if Suite.CountActivity and not ids and not dirty then
            Suite.CountActivity(loot and "autoWalkLoot" or settleEvent == "PLAYER_REGEN_ENABLED" and "autoWalkExit"
                or settleEvent == "BAG_UPDATE_DELAYED" and "autoWalkBags" or closingFrame and "autoWalkClose" or "autoWalkOther")
        end
        self:Run(ids, dirty, pass, loot)
    end
    if settleEvent and not unresolved then
        local delayed = recent and (settleEvent == "BAG_UPDATE_DELAYED" or settleEvent == "LOOT_CLOSED")
        local job = Suite.Inventory:QueueSettled(Finish, delayed and 0.4 or 0.25)
        if job and settleEvent == "PLAYER_REGEN_ENABLED" then Suite.Inventory:MarkExit() end
        if delayed and job and Suite.CountWork then Suite.CountWork("autoBurstShared") end
        if job then
            self.timer = job
            if Suite.CountActivity then Suite.CountActivity("autoSettled_" .. settleEvent) end
            return
        end
    end
    local timer
    timer = C_Timer.NewTimer((recent or unresolved) and 0.4 or 0.25, function()
        if self.timer ~= timer then return end
        local joined = Suite.Inventory:JoinPending(Finish)
        if joined then self.timer = joined else Finish() end
    end)
    self.timer = timer
end
-- Loot can already be empty when another addon loots synchronously.
-- Only a complete public list can narrow work. Never use it to authorize use.
local function LootHint(count)
    local types = Enum and Enum.LootSlotType
    if not types or not Int(count, 64) or count == 0 or not Int(types.Item, 100)
        or not Int(types.Money, 100) then return end
    local ids = {}
    for i = 1, count do
        local kind = Read(GetLootSlotType, i)
        if kind == types.Item then
            local link = Read(GetLootSlotLink, i)
            local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
            if not Int(id, 10000000) or id == 0 then return end
            ids[id] = true
        elseif kind ~= types.Money then return end
    end
    return ids
end
function Open:WatchLoot()
    if self.lootRegistry or not Suite.IsReadable(EventRegistry) or type(EventRegistry) ~= "table"
        or type(EventRegistry.RegisterCallback) ~= "function" or type(EventRegistry.UnregisterCallback) ~= "function" then return end
    self.lootRegistry = EventRegistry
    self.lootRegistry:RegisterCallback("LootFrame.Hide", function()
        self.castWake = nil
        self:Queue(nil, nil, true)
    end, self)
end
function Open:UnwatchLoot()
    if not self.lootRegistry then return end
    self.lootRegistry:UnregisterCallback("LootFrame.Hide", self)
    self.lootRegistry = nil
end
local function Summary(value)
    if not Suite.IsReadable(value) then return "restricted" end
    if value == nil then return "nil" end
    if type(value) == "boolean" then return value and "true" or "false" end
    if Int(value, 1000000000) then return tostring(value) end
    return "present"
end
function Open:Status(itemID)
    if not Suite.IsReadable(itemID) or itemID ~= nil and (not Int(itemID, 10000000) or itemID == 0) then
        Suite.Print("Usage: /wfs containerstatus [itemID]"); return
    end
    Suite.Print("Auto-open v" .. Suite.version .. ": enabled=" .. Summary(self:Enabled()) .. ", active=" .. Summary(self.active == true))
    local idle, reason = self:Idle()
    Suite.Print("Context: " .. reason .. "; in flight=" .. Summary(self.inFlight == true))
    if InCombatLockdown() then return end
    local targeting, state = Probe(SpellIsTargeting)
    Suite.Print("SpellIsTargeting: " .. state .. ", value=" .. Summary(targeting))
    local bags, free, bagReason = self:Bags()
    Suite.Print("Bags: " .. bagReason .. "; free regular slots=" .. Summary(free))
    local last = self.lastAttempt
    if last then Suite.Print("Last item " .. last.id .. " @ " .. last.bag .. ":" .. last.slot .. ": " .. last.result)
    else Suite.Print("No open request recorded.") end
    if not bags then return end
    local shown = 0
    for _, bag in ipairs(bags) do
        for slot = 1, bag.count do
            local info = Read(C_Container and C_Container.GetContainerItemInfo, bag.id, slot)
            if type(info) == "table" and Int(info.itemID, 10000000) and info.itemID > 0
                and (itemID == nil or info.itemID == itemID) then
                local openable, signal = self:Openable(info, bag.id, slot, true)
                if itemID or openable then
                    local item, why = self:Candidate(bag.id, slot, true)
                    Suite.Print("Item " .. info.itemID .. " @ " .. bag.id .. ":" .. slot .. ": count=" .. Summary(info.stackCount)
                        .. ", loot=" .. Summary(info.hasLoot) .. ", slot busy=" .. Summary(info.isLocked)
                        .. (not item and signal == why and "" or "; " .. signal)
                        .. "; " .. (item and (idle and "eligible" or "paused: " .. reason) or "stopped: " .. why))
                    shown = shown + 1
                    if shown == 5 then Suite.Print("Showing at most five item slots."); return end
                end
            end
        end
    end
    if shown == 0 then Suite.Print(itemID and "No readable carried slot matches that item ID." or "No readable openable item found. Add an item ID to inspect it.") end
end
function Open:OnEvent(event, value, slot)
    if not self.active then return end
    if Suite.CountActivity then Suite.CountActivity("dispatchAutoOpen") end
    if event == "MERCHANT_SHOW" then
        self.merchantPaused, self.merchantFiltered = true, nil
        if Suite.CountActivity then Suite.CountActivity("autoMerchantPause") end
        return
    elseif event == "MERCHANT_CLOSED" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_LOGOUT" then
        self.merchantPaused = nil
    end
    if self.sparse then
        if event == "ITEM_UNLOCKED" then
            if Int(value, 255) and Int(slot, 200) and slot > 0 then
                self.sparse[value * 1024 + slot] = nil
            else self.sparse = nil end
        elseif event == "TOOLTIP_DATA_UPDATE" or event == "ITEM_DATA_LOAD_RESULT" then
            local byToken = event == "TOOLTIP_DATA_UPDATE"
            if not Int(value, 2147483647) then self.sparse = nil
            elseif not byToken or not self.tooltipWait or self.tooltipWait[value] then
                for key, entry in pairs(self.sparse) do
                    if value == (byToken and entry.token or entry.id) then
                        self.sparse[key] = nil
                        if Suite.CountActivity then Suite.CountActivity("autoSparseInvalidated") end
                    end
                end
            end
        end
    end
    if event == "BANKFRAME_OPENED" then
        self.bankPaused, self.merchantFiltered = true, nil
        if Suite.CountActivity then Suite.CountActivity("autoBankPause") end
        return
    elseif event == "BANKFRAME_CLOSED" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_LOGOUT" then
        if self.bankPaused and Suite.CountActivity then Suite.CountActivity("autoBankResume") end
        self.bankPaused = nil
    elseif (self.bankPaused or self.merchantPaused) and bankNoise[event] then
        local bank = self.bankPaused and Suite.IsReadable(BankFrame) and BankFrame and Read(BankFrame.IsShown, BankFrame) == true
        if bank or self.merchantPaused and Suite.IsReadable(MerchantFrame) and MerchantFrame and Read(MerchantFrame.IsShown, MerchantFrame) == true then
            self.sparse, self.pendingLoot = nil, nil
            -- No suppressed metadata result may leave a stale negative.
            -- Close always requests a full walk and native use stays gated.
            if not bank and self.negatives then
                -- No bag reads here. Preserve only confirmed loaded entries.
                -- Matching native invalidations retire them even while paused.
                local filter = self.merchantFiltered
                if not filter or filter.entries ~= self.negatives then
                    filter = { entries = self.negatives, ids = {}, tokens = {} }
                    for index, entry in pairs(self.negatives) do
                        if entry.loaded and entry.token and entry.guid then
                            filter.ids[entry.id], filter.tokens[entry.token] = true, entry.id
                        else
                            self.negatives[index] = nil
                            if Suite.CountActivity then Suite.CountActivity("autoMerchantRetired") end
                        end
                    end
                    self.merchantFiltered = filter
                end
                if event == "ITEM_UNLOCKED" then
                    if Int(value, 255) and Suite.IsReadable(slot) and (slot == nil or value > 5) then
                        if Suite.CountActivity then Suite.CountActivity("autoMerchantEquipmentUnlock") end
                    elseif Int(value, 255) and Int(slot, 200) and slot > 0 then
                        local key = value * 1024 + slot
                        if self.negatives[key] and Suite.CountActivity then
                            Suite.CountActivity("autoMerchantRetired")
                            Suite.CountActivity("autoMerchantUnlockRetired")
                        end
                        self.negatives[key] = nil
                    else self.negatives = nil end
                elseif event == "ITEM_DATA_LOAD_RESULT" or event == "TOOLTIP_DATA_UPDATE" then
                    local byItem = event == "ITEM_DATA_LOAD_RESULT"
                    local keys = byItem and filter.ids or filter.tokens
                    if not Int(value, 2147483647) then
                        self.negatives = nil
                        if Suite.CountActivity then Suite.CountActivity("autoMerchantUnknownReset") end
                    elseif keys[value] and byItem and Suite.IsReadable(slot) and slot == true
                        and Read(C_Item and C_Item.IsItemDataCachedByID, value) == true then
                        -- Filter membership requires an already loaded, tokenized result.
                        if Suite.CountActivity then Suite.CountActivity("autoMerchantDuplicateLoad") end
                    elseif keys[value] then
                        keys[value] = nil
                        for index, entry in pairs(self.negatives) do
                            if value == (byItem and entry.id or entry.token) then
                                if Suite.CountActivity then Suite.CountActivity(byItem and "autoMerchantLoadRetired" or "autoMerchantTokenRetired") end
                                self.negatives[index] = nil
                                if Suite.CountActivity then Suite.CountActivity("autoMerchantRetired") end
                            end
                        end
                    end
                end
                if not self.negatives or not next(self.negatives) then self.negatives, self.merchantFiltered = nil, nil end
                -- Native updates can arrive after the merchant hides but
                -- before the close worker runs. Keep token routing live.
                self.tooltipWait = self.merchantFiltered and filter.tokens or nil
            elseif self.negatives or self.tooltipWait then
                self.negatives, self.tooltipWait = nil, nil
                if Suite.CountActivity then Suite.CountActivity(bank and "autoBankInvalidate" or "autoMerchantInvalidate") end
            end
            self.carried, self.pendingBags, self.changedBags, self.unknownBag = nil, nil, nil, nil
            if Suite.CountActivity then Suite.CountActivity((bank and "autoBankSkip_" or "autoMerchantSkip_") .. event) end
            return
        end
        self.bankPaused, self.merchantPaused, self.merchantFiltered = nil, nil, nil
    end
    if event == "MERCHANT_CLOSED" then
        if self.merchantFiltered and self.negatives and Suite.CountActivity then
            for _ in pairs(self.negatives) do Suite.CountActivity("autoMerchantRetained") end
        end
        self.merchantFiltered = nil
        if self.merchantWake and self.timer == self.merchantWake then
            if Suite.CountActivity then Suite.CountActivity("autoMerchantCloseMerged") end
            return
        end
    else self.merchantWake = nil end
    local retry, changed
    if event == "BAG_UPDATE" then
        -- A full fallback already covers every subsequent slot in this burst.
        if self.unknownBag then
            if Suite.CountActivity then Suite.CountActivity("autoBagCovered") end
            return
        end
        local signal = Suite.Inventory:BagSignal(value)
        if signal == "External" then
            -- Never widen an otherwise known carried delta for a native
            -- bank or keyring event. A missing carried delta still scans.
            if Suite.CountActivity then Suite.CountActivity("autoBagExternal") end
            return
        end
        if signal == "Carried" and self.carried and self.carried.sizes and self.carried.sizes[value + 1] then
            self.pendingBags = self.pendingBags or {}
            self.pendingBags[value] = true
            if Suite.CountActivity then Suite.CountActivity("autoBagChanged") end
        else
            self.unknownBag = true
            if Suite.CountActivity then
                Suite.CountActivity(signal ~= "Carried" and "autoBag" .. signal
                    or not self.carried and "autoBagNoIndex" or "autoBagNoSize")
            end
        end
        return
    elseif event == "CURSOR_CHANGED" then
        -- A finished walk has nothing to resume. A blocked worker clears
        -- carried so releasing the cursor can still resume pending work.
        if self.carried then
            if Suite.CountWork then Suite.CountWork("autoCursorSkips") end
            return
        end
    elseif event == "ITEM_UNLOCKED" and self.carried and Int(value, 255) and Suite.IsReadable(slot) then
        if slot == nil or value > 5 then
            if Suite.CountWork then Suite.CountWork("autoUnlockSkips") end
            return
        elseif Int(slot, 200) and slot > 0 then
            retry = self.carried.slots[value * 1024 + slot]
            if retry and Suite.CountWork then Suite.CountWork("autoUnlockTargets") end
            if not retry and self.carried.sizes and slot <= (self.carried.sizes[value + 1] or 0) then
                -- A newly occupied slot has no previous ID. Its public
                -- location is enough to recheck that bag on an unlock.
                changed = { [value] = true }
                if not self.changedBags and not InCombatLockdown() then
                    self.unlockDelta, self.unlockWake = true, self.softWake
                end
                if Suite.CountActivity then Suite.CountActivity("autoUnlockNewSlot") end
            end
        end
    elseif event == "ITEM_DATA_LOAD_RESULT" and Int(value, 10000000) then
        if self.carried and not self.carried[value] then
            if Suite.CountItemLoad then Suite.CountItemLoad("AutoOpen", false, value) end
            return
        end
        local key = self.carried and self.carried[value]
        local entry = type(key) == "number" and self.negatives and self.negatives[key]
        if entry and entry.loaded and entry.id == value and self.carried.slots[key] == value
            and not self.pendingBags and not self.unknownBag and Suite.IsReadable(slot) and slot == true
            and Suite.Items:ConfirmLoad(value, self) then
            if Suite.CountItemLoad then Suite.CountItemLoad("AutoOpen", true, value) end
            if Suite.CountActivity then
                Suite.CountActivity("autoSingleLoadSkip")
                Suite.CountActivity("autoDuplicateLoadSkip")
                Suite.CountActivity("autoLoadSkip")
            end
            return
        end
        if Suite.CountItemLoad then Suite.CountItemLoad("AutoOpen", true, value) end
        retry = value
    elseif event == "TOOLTIP_DATA_UPDATE" then
        if not Suite.IsReadable(value) or not self.tooltipWait then return end
        if value ~= nil then
            if not Int(value, 2147483647) or not self.tooltipWait[value] then return end
            retry = self.tooltipWait[value]
        end
    end
    -- A pending full walk will read all slots. Still process every
    -- native invalidation below before coalescing the wake.
    if self.negatives and (event == "TOOLTIP_DATA_UPDATE" or event == "ITEM_DATA_LOAD_RESULT") then
        if not Suite.IsReadable(value) then return end
        local cached
        for key, entry in pairs(self.negatives) do
            if value == nil or value == (event == "TOOLTIP_DATA_UPDATE" and entry.token or entry.id) then
                -- A successful duplicate load cannot complete an already loaded
                -- tooltip. Still retry other slots and check current stack identity.
                if event == "ITEM_DATA_LOAD_RESULT" and Suite.IsReadable(slot) and slot == true
                    and entry.loaded and value ~= nil and cached == nil then
                    cached = Suite.Items:ConfirmLoad(entry.id, self)
                end
                if entry.loaded and cached then
                    if Suite.CountActivity then Suite.CountActivity("autoLoadSkip") end
                else
                    self.negatives[key] = nil
                    if Suite.CountActivity then Suite.CountActivity(event == "ITEM_DATA_LOAD_RESULT" and "autoItemInvalidation" or "autoTooltipInvalidation") end
                    if Suite.CountWork then Suite.CountWork("autoInvalidations") end
                end
            end
        end
    end
    if retry and self.timer and not self.softWake and not self.retryIDs and not self.changedBags and not InCombatLockdown() then
        if Suite.CountActivity then Suite.CountActivity("autoLoadCoveredByFull_" .. event) end
        return
    end
    if event == "ITEM_DATA_LOAD_RESULT" and retry and self.carried and self.negatives
        and Suite.IsReadable(slot) and slot == true and not self.pendingBags and not self.unknownBag then
        local confirmed = true
        for key, id in pairs(self.carried.slots) do
            if id == retry then
                local entry = self.negatives[key]
                if not entry or entry.id ~= id or not entry.loaded then confirmed = false; break end
            end
        end
        if confirmed then
            if Suite.CountActivity then Suite.CountActivity("autoDuplicateLoadSkip") end
            return
        end
    end
    if event == "BAG_UPDATE_DELAYED" then
        if Suite.CountActivity then
            Suite.CountActivity(self.unknownBag and "autoDeltaUnknown" or self.pendingBags and "autoDeltaKnown" or "autoDeltaMissing")
        end
        self.unlockDelta, self.unlockWake = nil, nil
        if not self.unknownBag then changed = self.pendingBags end
        self.pendingBags, self.unknownBag = nil, nil
        if not changed then
            if Suite.CountActivity then Suite.CountActivity("autoPromoteUnknownBag") end
            self.carried = nil
        end
    end
    if event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        if not Suite.IsReadable(value) or value ~= "player" then return end
    end
    if event == "PLAYER_LOGOUT" then self:Cancel(); self:UnwatchLoot(); self.active = nil; return end
    if event == "PLAYER_REGEN_DISABLED" then
        -- Only freeze a completed, settled walk. Record subsequent public bag
        -- deltas without scanning slots or attempting use during lockdown.
        -- A queued cast-stop wake has no new bag information. Preserve the
        -- settled index and include unresolved stacks in combat recovery.
        local castOnly = self.timer and self.softWake and self.castWake and not self.retryIDs and not self.pendingLoot
        -- A settled dirty-bag set is still authoritative if combat starts
        -- before the scheduled scan. Carry it into the post-combat pass.
        local dirty = self.timer and self.changedBags and not self.unlockWake and not self.retryIDs
            and not self.pendingLoot and not self.softWake and self.changedBags
        local index = (not self.timer or castOnly or dirty) and not self.pendingBags and not self.unknownBag
            and not self.inFlight and not self.settle and self.carried
        if castOnly and index and Suite.CountActivity then Suite.CountActivity("autoCombatCastRetained") end
        self:Cancel(true)
        if index then
            self.carried, self.combatBags = index, dirty or {}
            if dirty and Suite.CountActivity then Suite.CountActivity("autoCombatDeltaRetained") end
            -- Retry locked, pending and tokenless slots after combat. Only
            -- confirmed negatives can safely sit out the recovery walk.
            for key in pairs(index.slots) do
                if not (self.negatives and self.negatives[key]) then
                    self.combatBags[math.floor(key / 1024)] = true
                end
            end
            if Suite.CountActivity then Suite.CountActivity("autoCombatRetained") end
        elseif Suite.CountActivity then Suite.CountActivity("autoCombatUnsettled") end
        return
    end
    if self.combatBags then
        if event == "PLAYER_REGEN_ENABLED" then
            if self.carried and not self.pendingBags and not self.unknownBag then
                changed = self.combatBags
                if Suite.CountActivity then Suite.CountActivity(next(changed) and "autoCombatDirty" or "autoCombatClean") end
            elseif Suite.CountActivity then Suite.CountActivity("autoCombatFallback") end
            self.combatBags = nil
        elseif changed then
            for bag in pairs(changed) do self.combatBags[bag] = true end
        elseif retry and self.carried then
            for key, id in pairs(self.carried.slots) do
                if id == retry then self.combatBags[math.floor(key / 1024)] = true end
            end
        elseif event == "ITEM_UNLOCKED" or event == "TOOLTIP_DATA_UPDATE" or event == "ITEM_DATA_LOAD_RESULT" then
            self.carried = nil
            if Suite.CountActivity then Suite.CountActivity("autoCombatUnknown") end
        end
    end
    if event == "LOOT_OPENED" or event == "LOOT_READY" then
        -- Another synchronous loot listener may have emptied/closed this session
        -- before this handler runs. Never latch a completed session as still open.
        -- Unknown/restricted counts remain blocked; visible loot is checked by Idle.
        local count = Read(GetNumLootItems)
        self.lootOpen = count ~= 0 or nil
        self.lootSession = true
        if event == "LOOT_READY" or not self.lootHint then
            self.lootHint = not InCombatLockdown() and LootHint(count) or nil
            if Suite.CountActivity then Suite.CountActivity(self.lootHint and "autoLootReadable" or "autoLootUnknown") end
        end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        if Suite.CountActivity then Suite.CountActivity("autoWorldReset") end
        self.lootOpen = nil
        self:Cancel()
    end
    local castStop = event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP"
    local wake = castStop or event == "LOOT_CLOSED"
    if not castStop then self.castWake = nil end
    if event == "LOOT_CLOSED" then
        self.lootOpen = nil
        local hint, session = self.lootHint, self.lootSession
        self.lootHint, self.lootSession = nil, nil
        if hint and not next(hint) and self.carried and not self.timer and not self.pendingBags
            and not self.unknownBag and not self.inFlight and not self.settle and not self.carried.unresolved then
            if Suite.CountActivity then Suite.CountActivity("autoLootMoneySkip") end
            return
        end
        -- A second close without another ready/open belongs to the same
        -- settling window. An unreadable *new* session forces a fallback.
        if hint then
            if self.pendingLoot then
                for id in pairs(hint) do self.pendingLoot[id] = true end
                if Suite.CountActivity then Suite.CountActivity("autoHintUnion") end
            else self.pendingLoot = hint end
        elseif self.pendingLoot then
            if session then
                self.pendingLoot = nil
                if Suite.CountActivity then Suite.CountActivity("autoHintUnknownReset") end
            elseif Suite.CountActivity then Suite.CountActivity("autoHintDuplicateClose") end
        end
        if self.inFlight or self.settle then
            self:Cancel(true)
            if Suite.CountActivity then Suite.CountActivity("autoCloseAttempt") end
        elseif Suite.CountActivity then
            if self.timer then Suite.CountActivity("autoCloseOverlap") end
            if self.carried then Suite.CountActivity("autoIndexRetained") end
        end
    end
    if Suite.CountActivity and retry then Suite.CountActivity("autoRetry_" .. event) end
    if Suite.CountWork then Suite.CountWork("autoTrigger_" .. event) end
    -- A scheduled bag walk already checks every unlocked slot in that bag.
    if event == "ITEM_UNLOCKED" and self.changedBags and Int(value, 32) and self.changedBags[value] then
        if Suite.CountActivity then Suite.CountActivity("autoUnlockMerged") end
        return
    end
    local freshCast = castStop and not self.timer
    local settle = event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD" or event == "BAG_UPDATE_DELAYED"
    -- When loot arrives first, start the shared pass so other bag readers
    -- can join. A subsequent BAG_UPDATE_DELAYED narrows it to dirty bags.
    if event == "LOOT_CLOSED" and self.pendingLoot then settle = true end
    self:Queue(retry, changed, wake, closing[event], settle and event)
    if not self.timer then self.pendingLoot, self.unlockDelta, self.unlockWake = nil, nil, nil end
    if event == "MERCHANT_CLOSED" then self.merchantWake = self.timer end
    if freshCast and self.timer and self.softWake then self.castWake = true end
end
function Open:Apply()
    self.bankPaused, self.merchantPaused, self.merchantFiltered = nil, nil, nil
    Suite.pending.autoOpen = nil
    if not self:Enabled() then
        self.active, self.lootOpen, self.attempted, self.lastAttempt = nil, nil, nil, nil; self:Cancel(); self:UnwatchLoot()
        if self.events then self.events:UnregisterAllEvents() end
        return
    end
    Suite.AfterCombat("autoOpen", function()
        if not self:Enabled() then return end
        if not self.events then
            self.events = CreateFrame("Frame")
            self.events:SetScript("OnEvent", function(_, event, value, slot) self:OnEvent(event, value, slot) end)
        end
        self.active = true
        self:WatchLoot()
        for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT",
            "BAG_UPDATE", "BAG_UPDATE_DELAYED", "ITEM_UNLOCKED", "LOOT_READY", "LOOT_OPENED", "LOOT_CLOSED", "MERCHANT_SHOW", "MERCHANT_CLOSED",
            "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "MAIL_CLOSED", "TRADE_CLOSED", "AUCTION_HOUSE_CLOSED", "CURSOR_CHANGED", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP",
            "ITEM_DATA_LOAD_RESULT", "TOOLTIP_DATA_UPDATE" }) do
            pcall(self.events.RegisterEvent, self.events, event)
        end
        self:Queue()
    end)
end
