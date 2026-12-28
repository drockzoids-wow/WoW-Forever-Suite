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
    -- token. Sparse or unidentifiable tooltips always get a fresh probe.
    if Suite.CountActivity and not inspect and not info.hasLoot then
        Suite.CountActivity(populated < 2 and "autoTipSparse" or data.id ~= info.itemID and "autoTipIdentity"
            or not Int(data.dataInstanceID, 2147483647) and "autoTipNoToken" or "autoTipCacheable")
    end
    local negative = not info.hasLoot and data.id == info.itemID and populated >= 2
        and Int(data.dataInstanceID, 2147483647) and data.dataInstanceID
    return false, "native opening prompt absent, loading or restricted", negative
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

function Open:Candidate(bag, slot, inspect, carried, cursor, pass)
    local info, status = Probe(pass and pass.read or C_Container and C_Container.GetContainerItemInfo, bag, slot)
    local key = bag * 1024 + slot
    if carried then
        local id = type(info) == "table" and info.itemID
        if Int(id, 10000000) and id > 0 then carried[id] = true
        elseif info ~= nil or status ~= "readable" then carried.unknown = true
        elseif C_Container.GetContainerItemID then
            local pending, state = Probe(pass and pass.readID or C_Container.GetContainerItemID, bag, slot)
            if Int(pending, 10000000) and pending > 0 then carried[pending] = true; id = pending
            elseif state ~= "readable" or pending ~= nil then carried.unknown = true end
        else carried.unknown = true end
        if carried.slots and Int(id, 10000000) and id > 0 then carried.slots[key] = id end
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
    local openable, reason, token = self:Openable(info, bag, slot, inspect)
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
    self.inFlight = nil
    self.retryIDs, self.carried = nil, nil
    self.pendingBags, self.changedBags, self.unknownBag, self.softWake = nil, nil, nil, nil
    -- Combat and loot closure end work, but do not change stack identity.
    -- Keep the token map so native invalidations still reach cached stacks.
    if not keepConfirmed then
        if self.negatives and Suite.CountWork then Suite.CountWork("autoCacheResets") end
        self.negatives, self.tooltipWait = nil, nil
    end
end
function Open:PruneAttempts(bags)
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
            local info, state = Probe(api.GetContainerItemInfo, bag.id, slot)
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
function Open:Run(retryIDs, changed, pass)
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
            self:PruneAttempts(bags)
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
    local cursor = ScanCursor()
    for _, bag in ipairs(bags) do
        for slot = 1, bag.count do
            local item
            local key = bag.id * 1024 + slot
            if old and not changed[bag.id] then
                local id = old.slots[key]
                if id then
                    carried.slots[key], carried[id] = id, true
                    if old.unresolved and old.unresolved[id] then
                        carried.unresolved = carried.unresolved or {}
                        carried.unresolved[id] = true
                    end
                end
                if Suite.CountActivity then Suite.CountActivity("autoSlotSkip") end
            elseif not retryIDs or retryIDs[carried.slots[key]] then
                if Suite.CountActivity then Suite.CountActivity("autoSlotRead") end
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
    if wake and self.timer and (self.changedBags or self.softWake) then
        if Suite.CountActivity then Suite.CountActivity("autoWakeMerged") end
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
        self.changedBags, self.retryIDs = bags, nil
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
    local function Finish(pass)
        if pass and pass.read and Suite.CountWork then Suite.CountWork("autoSharedWalk") end
        local ids, dirty = self.retryIDs, self.changedBags
        if self.softWake and Suite.CountActivity then Suite.CountActivity("autoWakeFull") end
        self.softWake, self.castWake, self.merchantWake = nil, nil, nil
        self.timer, self.retryIDs, self.changedBags = nil, nil, nil
        self:Run(ids, dirty, pass)
    end
    if settleEvent and not unresolved then
        local delayed = recent and settleEvent == "BAG_UPDATE_DELAYED"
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
function Open:WatchLoot()
    if self.lootRegistry or not Suite.IsReadable(EventRegistry) or type(EventRegistry) ~= "table"
        or type(EventRegistry.RegisterCallback) ~= "function" or type(EventRegistry.UnregisterCallback) ~= "function" then return end
    self.lootRegistry = EventRegistry
    self.lootRegistry:RegisterCallback("LootFrame.Hide", function() self:Queue(nil, nil, true) end, self)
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
    if event == "MERCHANT_CLOSED" then
        if self.merchantWake and self.timer == self.merchantWake then
            if Suite.CountActivity then Suite.CountActivity("autoMerchantCloseMerged") end
            return
        end
    else self.merchantWake = nil end
    local retry, changed
    if event == "BAG_UPDATE" then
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
        end
    elseif event == "ITEM_DATA_LOAD_RESULT" and Int(value, 10000000) then
        if self.carried and not self.carried[value] then
            if Suite.CountItemLoad then Suite.CountItemLoad("AutoOpen", false, value) end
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
        for key, entry in pairs(self.negatives) do
            if value == nil or value == (event == "TOOLTIP_DATA_UPDATE" and entry.token or entry.id) then
                -- A successful duplicate load cannot complete an already loaded
                -- tooltip. Still retry other slots and check current stack identity.
                if event == "ITEM_DATA_LOAD_RESULT" and Suite.IsReadable(slot) and slot == true
                    and entry.loaded and Read(C_Item and C_Item.IsItemDataCachedByID, entry.id) == true then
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
        local castOnly = self.timer and self.softWake and self.castWake
        local index = (not self.timer or castOnly) and not self.pendingBags and not self.unknownBag
            and not self.inFlight and not self.settle and self.carried
        if castOnly and index and Suite.CountActivity then Suite.CountActivity("autoCombatCastRetained") end
        self:Cancel(true)
        if index then
            self.carried, self.combatBags = index, {}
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
        self.lootOpen = Read(GetNumLootItems) ~= 0 or nil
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
    self:Queue(retry, changed, wake, closing[event], settle and event)
    if event == "MERCHANT_CLOSED" then self.merchantWake = self.timer end
    if freshCast and self.timer and self.softWake then self.castWake = true end
end
function Open:Apply()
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
            "BAG_UPDATE", "BAG_UPDATE_DELAYED", "ITEM_UNLOCKED", "LOOT_READY", "LOOT_OPENED", "LOOT_CLOSED", "MERCHANT_CLOSED",
            "BANKFRAME_CLOSED", "MAIL_CLOSED", "TRADE_CLOSED", "AUCTION_HOUSE_CLOSED", "CURSOR_CHANGED", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP",
            "ITEM_DATA_LOAD_RESULT", "TOOLTIP_DATA_UPDATE" }) do
            pcall(self.events.RegisterEvent, self.events, event)
        end
        self:Queue()
    end)
end
