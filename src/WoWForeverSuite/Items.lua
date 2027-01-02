local _, Suite = ...
local Items = { buttons = setmetatable({}, { __mode = "k" }), containers = setmetatable({}, { __mode = "k" }), requested = {} }
Suite.Items = Items
table.insert(Suite.modules, Items)

local function Number(value)
    return Suite.IsReadable(value) and type(value) == "number" and value == value and math.abs(value) < math.huge
end

local equipmentTypes = {
    INVTYPE_HEAD = true, INVTYPE_NECK = true, INVTYPE_SHOULDER = true,
    INVTYPE_BODY = true, INVTYPE_CHEST = true, INVTYPE_ROBE = true,
    INVTYPE_WAIST = true, INVTYPE_LEGS = true, INVTYPE_FEET = true,
    INVTYPE_WRIST = true, INVTYPE_HAND = true, INVTYPE_FINGER = true,
    INVTYPE_TRINKET = true, INVTYPE_CLOAK = true, INVTYPE_TABARD = true,
    INVTYPE_WEAPON = true, INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true,
    INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true,
    INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true,
    INVTYPE_RELIC = true,
}

function Items:IsEquipment(info)
    return info ~= nil and Suite.IsReadable(info.equipLoc) and type(info.equipLoc) == "string"
        and equipmentTypes[info.equipLoc] == true
end

function Items:GetInfo(item, record)
    if not Suite.IsReadable(item) or not item or not C_Item or not C_Item.GetItemInfo then return nil end
    local name, link, quality, level, _, _, _, _, equipLoc = C_Item.GetItemInfo(item)
    if not Suite.IsReadable(name) then return nil end
    if not name then
        local id = C_Item.GetItemInfoInstant and C_Item.GetItemInfoInstant(item)
        if record then record.waiting = Number(id) and id > 0 and id or true end
        if not Number(id) or id <= 0 then self.unidentified = true end
        if Suite.IsReadable(id) and type(id) == "number" and id > 0 and not self.requested[id] then
            if C_Item.RequestLoadItemDataByID then
                self.requested[id] = true
                C_Item.RequestLoadItemDataByID(id)
            end
        end
        return nil
    end
    if not Suite.IsReadable(link) then return nil end
    if not link then
        self.unidentified = true
        if record then record.waiting = true end
        return nil
    end
    local actual = C_Item.GetDetailedItemLevelInfo and C_Item.GetDetailedItemLevelInfo(link)
    if not Suite.IsReadable(actual) then return nil end
    local itemLevel = actual or level
    if not Number(itemLevel) or itemLevel <= 0 then
        if Suite.IsReadable(equipLoc) and equipmentTypes[equipLoc] then
            self.unidentified = true
            if record then record.waiting = true end
        end
        return nil
    end
    return { link = link, quality = quality, level = itemLevel, equipLoc = equipLoc }
end

local function Read(callback, ...)
    if type(callback) ~= "function" then return nil end
    local ok, value = pcall(callback, ...)
    if ok and Suite.IsReadable(value) then return value end
end

-- Suite-owned list presentation, independent of the optional item-level overlay.
-- Both supplies and Auto Open validate successful duplicate notifications.
-- Share one positive answer across two different consumers in the same
-- frame. Never reuse a negative, unknown, or same-consumer result.
local lastID, lastTime, lastOwner, lastReader
function Items:ConfirmLoad(id, owner)
    local reader = C_Item and C_Item.IsItemDataCachedByID
    local now = GetTime and GetTime()
    if not Number(id) or not Number(now) or type(reader) ~= "function" then
        lastID = nil
        return Number(id) and Read(reader, id) == true
    end
    if lastID == id and lastTime == now and lastOwner ~= owner and lastReader == reader then
        lastID = nil
        if Suite.CountWork then Suite.CountWork("sharedLoadChecks") end
        return true
    end
    lastID = nil
    if Read(reader, id) ~= true then return false end
    lastID, lastTime, lastOwner, lastReader = id, now, owner, reader
    return true
end

function Items:Icon(id)
    if not Number(id) or id < 1 or id > 2147483647 or id % 1 ~= 0 then return 134400, false end
    local icon = C_Item and Read(C_Item.GetItemIconByID, id)
    if Number(icon) and icon > 0 and icon <= 2147483647 and icon % 1 == 0 then return icon, true end
    return 134400, false
end
function Items:ListIconEvents()
    local pending = self.listIcons and next(self.listIcons) ~= nil
    if pending and not self.listIconEvents and InCombatLockdown() then
        Suite.AfterCombat("listIcons", function()
            for texture, id in pairs(self.listIcons) do self:SetListIcon(texture, id) end
        end)
    elseif not pending then Suite.pending.listIcons = nil end
    if pending and not self.listIconEvents and not InCombatLockdown() then
        self.listIconEvents = CreateFrame("Frame")
        self.listIconEvents:SetScript("OnEvent", function(_, event, id)
            if event == "ITEM_DATA_LOAD_RESULT" then
                -- Build once per change to the weak pending texture set.
                if not self.listIconIDs then
                    self.listIconIDs = {}
                    for _, pendingID in pairs(self.listIcons) do self.listIconIDs[pendingID] = true end
                end
                local needed = Number(id) and id > 0 and id % 1 == 0 and self.listIconIDs[id]
                if Suite.CountItemLoad then Suite.CountItemLoad("ListIcons", needed) end
                if not needed then return end
            end
            for texture, itemID in pairs(self.listIcons) do
                if event == "PLAYER_REGEN_ENABLED" or itemID == id then self:SetListIcon(texture, itemID) end
            end
        end)
    end
    if self.listIconEvents then
        self.listIconEvents:UnregisterAllEvents()
        if pending then
            self.listIconEvents:RegisterEvent("ITEM_DATA_LOAD_RESULT")
            self.listIconEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
        end
    end
end
function Items:SetListIcon(texture, id)
    if not Number(id) or id < 1 or id > 2147483647 or id % 1 ~= 0 then id = nil end
    local icon, known = self:Icon(id)
    texture.listItemID = id; texture:SetTexture(icon)
    self.listIcons = self.listIcons or setmetatable({}, { __mode = "k" })
    if self.listIcons[texture] then self.listIconIDs = nil end
    self.listIcons[texture] = nil
    if not known and id and C_Item and type(C_Item.GetItemIconByID) == "function"
        and Read(texture.listOwner.IsVisible, texture.listOwner) == true then
        self.listIcons[texture], self.listIconIDs = id, nil
        self:ListIconEvents()
        if not InCombatLockdown() and C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
            self.listIconRequested = self.listIconRequested or {}
            if not self.listIconRequested[id] then
                self.listIconRequested[id] = true
                pcall(C_Item.RequestLoadItemDataByID, id)
            end
        end
    end
    self:ListIconEvents()
end
function Items:CreateListIcon(parent, size, x, y)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size, size); icon:SetPoint("TOPLEFT", x, y); icon.listOwner = parent
    parent:HookScript("OnShow", function() self:SetListIcon(icon, icon.listItemID) end)
    parent:HookScript("OnHide", function()
        if self.listIcons then self.listIcons[icon], self.listIconIDs = nil, nil; self:ListIconEvents() end
    end)
    return icon
end
function Items:IconText(id, text)
    return "|T" .. self:Icon(id) .. ":16:16:0:0|t " .. text
end
function Items:ModifiedClick(id, button)
    if button ~= "LeftButton" or InCombatLockdown() or Read(IsModifiedClick, "CHATLINK") ~= true then return false end
    if not Number(id) or id < 1 or id > 2147483647 or id % 1 ~= 0 then
        Suite.Print("This item has no available link."); return true
    end
    local ok, _, link
    if C_Item and type(C_Item.GetItemInfo) == "function" then ok, _, link = pcall(C_Item.GetItemInfo, id) end
    if not ok or not Suite.IsReadable(link) or type(link) ~= "string" or #link > 4096
        or link:find("%c") or tonumber(link:match("|Hitem:(%d+):")) ~= id or not link:find("|h%[.-%]|h") then
        self.linkRequested = self.linkRequested or {}
        if not self.linkRequested[id] and C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
            self.linkRequested[id] = true; pcall(C_Item.RequestLoadItemDataByID, id)
        end
        Suite.Print("Item data is unavailable or loading. Shift-click the item again after it loads.")
        return true
    end
    if type(HandleModifiedItemClick) ~= "function" then Suite.Print("Item linking is unavailable right now."); return true end
    local success, handled = pcall(HandleModifiedItemClick, link)
    if not success or not Suite.IsReadable(handled) or handled ~= true then
        Suite.Print("Open the auction house search or a chat editor, then Shift-click the item again.")
    end
    return true
end

function Items:Resolve(button, record)
    -- Bag buttons inherit GetItemLink, but UpdateItems does not populate it.
    -- The current slot is authoritative, including when it has become empty.
    local bag, slot
    if button.GetBankTabID and button.GetContainerSlotID then
        bag, slot = button:GetBankTabID(), button:GetContainerSlotID()
    elseif button.GetBagID and button.GetID then
        bag, slot = button:GetBagID(), button:GetID()
    end
    if not Suite.IsReadable(bag) or not Suite.IsReadable(slot) then return nil end
    if bag ~= nil then
        if type(bag) ~= "number" or type(slot) ~= "number" or slot <= 0
            or not C_Container or not C_Container.GetContainerItemLink then return nil end
        local item = C_Container.GetContainerItemLink(bag, slot)
        if not Suite.IsReadable(item) then return nil end
        if not item and C_Container.GetContainerItemInfo then
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if not Suite.IsReadable(info) then return nil end
            if info == nil then
                record.emptyBag, record.emptySlot = bag, slot
                record.emptyTime = GetTime and GetTime()
            end
            if type(info) == "table" and Suite.IsReadable(info.itemID) then item = info.itemID end
        end
        return item, nil, bag, slot
    end
    if button.GetItemLocation then
        local location = button:GetItemLocation()
        if not Suite.IsReadable(location) then return nil end
        if type(location) == "table" and C_Item and C_Item.DoesItemExist and C_Item.GetItemLink then
            if not Suite.IsReadable(location.bagID) or not Suite.IsReadable(location.slotIndex)
                or not Suite.IsReadable(location.equipmentSlotIndex) then return nil end
            local exists = C_Item.DoesItemExist(location)
            if not Suite.IsReadable(exists) or not exists then return nil end
            local item = C_Item.GetItemLink(location)
            if not Suite.IsReadable(item) then return nil end
            if not item and C_Item.GetItemID then item = C_Item.GetItemID(location) end
            -- This is the actual equipped instance, not a second copy with the same link.
            return item, location
        end
    end
    if button.GetItemLink then
        local link = button:GetItemLink()
        if not Suite.IsReadable(link) then return nil end
        if link then return link end
    end
    return record.item
end

-- A single queued job replaces per-button closures. Resolve each button
-- live, and let the core scheduler release one small batch per timer.
local function FlushLabels()
    local pending = Items.pendingLabels
    if not pending then return end
    local limit = C_Timer and type(C_Timer.After) == "function" and 12 or math.huge
    local count = 0
    for button, record in pairs(pending) do
        pending[button] = nil
        if Items.buttons[button] == record then
            if Suite.CountActivity then Suite.CountActivity("itemDeferredRun") end
            Suite.RunOperation("itemLabel", Items.Update, Items, button, record)
        end
        count = count + 1
        if count >= limit then break end
    end
    if Suite.CountWork then Suite.CountWork("itemLabelBatches") end
    if next(pending) then Suite.pending.itemLabels = FlushLabels
    else Items.pendingLabels = nil end
end

function Items:Update(button, record, reason)
    if self.batchQueue and self.batchQueue[button] then self.batchQueue[button] = nil end
    if not self:UsableFrame(button) then return end
    if record.qualityPending and Suite.CountActivity then Suite.CountActivity("itemQualitySettled") end
    record.waiting, record.emptyBag, record.emptySlot, record.qualityPending = nil, nil, nil, nil
    if not Suite.db or not Suite.db.itemLevels then
        record.cachedLink, record.info = nil, nil
        if record.level then record.level:SetText("") end
        return
    end
    if not record.level and InCombatLockdown() then
        if Suite.CountActivity then
            Suite.CountActivity("itemLabelDeferred")
            Suite.CountActivity(button.GetBankTabID and "itemDeferredBank" or button.GetBagID and "itemDeferredBag"
                or button.GetItemLocation and "itemDeferredLocation" or "itemDeferredOther")
        end
        self.pendingLabels = self.pendingLabels or {}
        if self.pendingLabels[button] and Suite.CountActivity then Suite.CountActivity("itemDeferredMerged") end
        self.pendingLabels[button] = record
        if not Suite.pending.itemLabels then Suite.AfterCombat("itemLabels", FlushLabels) end
        return
    end
    if self.pendingLabels then self.pendingLabels[button] = nil end
    local item, location, bag, slot = self:Resolve(button, record)
    record.equippedSlot = location and Number(location.equipmentSlotIndex) and location.equipmentSlotIndex or nil
    -- A native bag refresh can reach this button via quality, container and
    -- delayed callbacks. The button cache requires the same link and physical slot.
    if not Suite.IsReadable(item) or not item then
        if record.level and record.displayed then record.level:SetText("")
        elseif Suite.CountActivity then Suite.CountActivity("itemEmptyWriteSkip") end
        record.cachedLink, record.info, record.displayed = nil, nil, nil
        if Suite.CountActivity then Suite.CountActivity("itemEmptySkip") end
        return
    end
    local exact = Suite.IsReadable(item) and type(item) == "string" and item:find("|Hitem:", 1, true)
    local now = (bag or exact) and GetTime and GetTime()
    local cacheable = Number(now) and Suite.IsReadable(item) and type(item) == "string" and item ~= ""
    local hit = bag and cacheable and record.cachedLink == item and record.bag == bag and record.slot == slot
        and now >= record.checked and now - record.checked < 0.2
    -- Recycled bag/bank widgets can lose their per-button cache several
    -- times in a frame. Share only confirmed metadata for the exact link.
    -- Instance levels are still read from the current location below.
    local links
    if cacheable and not hit then
        if self.linkTime ~= now then
            self.linkTime = now
            if self.frameLinks then
                for key in pairs(self.frameLinks) do self.frameLinks[key] = nil end
                if Suite.CountWork then Suite.CountWork("itemFrameMapReuse") end
            else self.frameLinks = {} end
        end
        links = self.frameLinks
    end
    local info
    if hit and record.displayed == false then
        if Suite.CountActivity then Suite.CountActivity("itemNonGearHit") end
        if Suite.CountWork then Suite.CountWork("itemCacheHits"); Suite.CountWork("itemDuplicates") end
        return
    end
    if hit then
        info = record.info
        if Suite.CountActivity then Suite.CountActivity("itemSameSlot") end
        if Suite.CountWork then Suite.CountWork("itemCacheHits") end
    else
        record.cachedLink, record.info = nil, nil
        info = links and links[item]
        if info then
            if Suite.CountActivity then Suite.CountActivity("itemLinkReuse") end
        else
            if Suite.CountWork then Suite.CountWork("itemLookups") end
            if Suite.CountActivity then
                Suite.CountActivity(reason or "itemFromHook")
                Suite.CountActivity(bag and (button.GetBankTabID and "itemLookupBank" or "itemLookupBag")
                    or location and "itemLookupEquipment" or "itemLookupOther")
                if bag then Suite.CountActivity(cacheable and "itemLinkMiss" or "itemMissingLink") end
            end
            info = self:GetInfo(item, record)
        end
        if cacheable and info and Suite.IsReadable(info.equipLoc) and type(info.equipLoc) == "string"
            and Number(info.quality) and Number(info.level) then
            if bag then
                record.cachedLink, record.bag, record.slot, record.checked, record.info = item, bag, slot, now, info
            end
            links[item] = info
        end
    end
    local gear = self:IsEquipment(info)
    local level = gear and info.level
    if gear and C_Item.GetCurrentItemLevel then
        if bag and ItemLocation and ItemLocation.CreateFromBagAndSlot then
            location = ItemLocation:CreateFromBagAndSlot(bag, slot)
        end
        if location then
            local current = C_Item.GetCurrentItemLevel(location)
            if not Suite.IsReadable(current) then
                record.cachedLink = nil
                if record.level then record.level:SetText("") end
                return
            end
            if Number(current) and current > 0 then level = current end
        end
    end
    if not gear and record.level and record.displayed then record.level:SetText("") end
    if hit and record.displayed == level then
        if Suite.CountWork then Suite.CountWork("itemDuplicates") end
        return
    end
    record.displayed = level
    if not gear then
        if Suite.CountActivity and not record.level then Suite.CountActivity("itemLabelSkipped") end
        return
    end
    if Suite.db.itemLevels and Number(level) and level > 0 then
        if not record.level then
            if Suite.CountActivity then Suite.CountActivity("itemLabelCreated") end
            record.level = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            record.level:SetDrawLayer("OVERLAY", 7)
            record.level:SetPoint("TOPRIGHT", button, "TOPRIGHT", -2, -2)
            record.level:SetJustifyH("RIGHT")
            Suite.Theme:HUDText(record.level, 11)
        end
        record.level:SetText(level)
        local color = Suite.IsReadable(info.quality) and type(info.quality) == "number" and ITEM_QUALITY_COLORS[info.quality]
        if color then record.level:SetTextColor(color.r, color.g, color.b)
        else record.level:SetTextColor(1, 1, 1) end
    end
end

local function WaitingForBank(frame)
    if not BankFrame or Suite.LiveBankReady() then return false end
    -- The global quality observer can see a bank item before container discovery.
    while Suite.IsReadable(frame) and frame do
        if frame == BankFrame then return true end
        frame = Read(frame.GetParent, frame)
    end
    return false
end

local function BagChanged(button, record, bags)
    if record.waiting or not record.cachedLink and not (bags and record.emptyBag) then return true end
    local bag, slot
    if button.GetBankTabID and button.GetContainerSlotID then
        bag, slot = button:GetBankTabID(), button:GetContainerSlotID()
    elseif button.GetBagID and button.GetID then
        bag, slot = button:GetBagID(), button:GetID()
    else return true end
    if bags and Number(bag) and Number(slot) and bag == record.emptyBag and slot == record.emptySlot and not bags[bag] then
        if Suite.CountActivity then Suite.CountActivity("itemUnchangedEmptyBag") end
        return false
    end
    if not Number(bag) or not Number(slot) or bag ~= record.bag or slot ~= record.slot then return true end
    if bags and not bags[bag] then return false end
    -- A link alone cannot establish the current level of an equipment instance.
    if Items:IsEquipment(record.info) or not C_Container or not C_Container.GetContainerItemLink then return true end
    local link = C_Container.GetContainerItemLink(bag, slot)
    return not Suite.IsReadable(link) or link ~= record.cachedLink
end

function Items:BeginBagSort()
    if Suite.db.itemLevels and GetTime then
        local now = GetTime()
        if Number(now) then self.sortAt = now end
    end
end

-- During a rearrangement, native quality callbacks can repeat for the same
-- slot before the final link is known. Keep a single live read pending.
local function QualityKind(button, record)
    if record.windowKind then return record.windowKind end
    if button.GetBankTabID then return "BankSlot" end
    if button.GetBagID then return "BagSlot" end
    if button.GetItemLocation then return "Location" end
    if button.GetItemLink then return "Link" end
    return "Other"
end

local function DeferQuality(record, merchantOnly, button)
    if not Suite.db.itemLevels or not C_Timer or type(C_Timer.NewTimer) ~= "function" then return false end
    local now = GetTime and GetTime()
    local bag = record.windowKind == "CombinedBags" or record.windowKind == "IndividualBags"
    -- Some native slot buttons have no discovered window. Require a resolved
    -- container location before treating them as bags (gear mixins may have GetBagID).
    local generic = button and not record.windowKind and button.GetBagID and not button.GetBankTabID
        and (record.emptyBag or record.bag)
    local crowded, entering
    if not merchantOnly and Number(now) then
        if Items.qualityFrame ~= now then Items.qualityFrame, Items.qualityCount = now, 0 end
        Items.qualityCount = Items.qualityCount + 1
        crowded = Items.qualityCount > 64
        entering = Items.worldUntil and now < Items.worldUntil
    end
    if not bag and not generic and not crowded and not entering then return false end
    local sameEmpty = record.emptyBag and Number(now) and Number(record.emptyTime) and now == record.emptyTime
    local sorting = Items.sortAt and Number(now) and now >= Items.sortAt and now - Items.sortAt < 0.35
    local merchant = Items.merchantAt and Number(now) and now >= Items.merchantAt and now - Items.merchantAt < 0.18
    if merchantOnly and not merchant then return false end
    local repeated = Number(now) and record.qualityTime == now
    record.qualityTime = Number(now) and now or nil
    if not (crowded or entering or sameEmpty or sorting or merchant or repeated or (Items.burst or 0) >= 2) then return false end
    if Suite.CountActivity and (entering or crowded) then
        Suite.CountActivity(entering and "itemWorldDeferred" or "itemBurstDeferred")
    end
    if generic and Suite.CountActivity then Suite.CountActivity("itemGenericFold") end
    if merchant and Suite.CountActivity then Suite.CountActivity("itemMerchantFold") end
    if not record.qualityPending then
        record.qualityPending = true
        if record.displayed and record.level then record.level:SetText(""); record.displayed = nil end
        Items.qualityRefresh = true
        if not Items.refreshTimer then Items:QueueRefresh() end
    end
    if Suite.CountActivity then Suite.CountActivity(sameEmpty and "itemEmptyFold" or "itemQualityFold") end
    return true
end

-- A native quality update and its container refresh often visit the same
-- slot within the existing cache window. Keep gear, empty, changed and pending slots live.
local function HookUpdate(button, record, source)
    if Suite.CountActivity then Suite.CountActivity(source) end
    -- The hook has already saved the latest supplied item. Pending bag
    -- buttons will resolve their live slot once, including newly filled slots.
    if record.qualityPending and (source == "itemHookQuality" or source == "itemHookBag") then
        if Suite.CountActivity then
            Suite.CountActivity(source == "itemHookQuality" and "itemQualityRepeat" or "itemBagRepeat")
            if source == "itemHookQuality" then Suite.CountActivity("itemQualityFold") end
        end
        return
    end
    if source == "itemHookBag" and Items.merchantAt and DeferQuality(record, true) then
        if Suite.CountActivity then Suite.CountActivity("itemMerchantBagQueued") end
        return
    end
    if source == "itemHookQuality" then
        if Items:UsableFrame(button) and DeferQuality(record, false, button) then
            if Suite.CountActivity then
                Suite.CountActivity("itemQualityQueued")
                Suite.CountActivity("qualityLater_" .. QualityKind(button, record))
            end
            return
        end
        if Suite.CountActivity then
            Suite.CountActivity("itemQualityImmediate")
            if Items:UsableFrame(button) then Suite.CountActivity("qualityNow_" .. QualityKind(button, record)) end
        end
    end
    if record.cachedLink and record.info and not Items:IsEquipment(record.info) and GetTime then
        local now = GetTime()
        if Number(now) and now >= record.checked and now - record.checked < 0.2
            and Items:UsableFrame(button) and not BagChanged(button, record) then
            if Suite.CountWork then Suite.CountWork("itemHookMerged") end
            return
        end
    end
    Items:Update(button, record)
end

function Items:Track(button, item, supplied, discoverOnly, source, windowKind)
    if not Suite.db or not Suite.db.itemLevels then return end
    if not self:UsableFrame(button) or type(button.CreateFontString) ~= "function" or WaitingForBank(button) then return end
    local record = self.buttons[button]
    if not record then
        record = {}
        self.buttons[button] = record
        -- Some buttons inherit the already hooked mixin verbatim. Copies
        -- made before the hook and local overrides still need a direct hook.
        if button.SetItemButtonQuality and button.SetItemButtonQuality == self.hookedQuality then
            if Suite.CountActivity then Suite.CountActivity("itemInheritedQuality") end
        elseif button.SetItemButtonQuality then
            record.qualityHook = true
            hooksecurefunc(button, "SetItemButtonQuality", function(_, _, newItem)
                record.item = nil
                if Suite.IsReadable(newItem) then record.item = newItem end
                HookUpdate(button, record, "itemHookQuality")
            end)
        end
        if button.Reset then hooksecurefunc(button, "Reset", function()
            record.emptyBag, record.emptySlot = nil, nil
            record.item, record.cachedLink, record.info = nil, nil, nil
            HookUpdate(button, record, "itemHookReset")
        end) end
        button:HookScript("OnShow", function() HookUpdate(button, record, "itemHookShow") end)
        button:HookScript("OnHide", function()
            record.cachedLink, record.info, record.checked, record.displayed = nil, nil, nil, nil
            record.bag, record.slot, record.emptyBag, record.emptySlot = nil, nil, nil, nil
            record.qualityPending, record.emptyTime, record.qualityTime = nil, nil, nil
            if record.level then record.level:SetText("") end
        end)
    end
    if windowKind then record.windowKind = windowKind end
    if supplied then
        record.item = nil
        if Suite.IsReadable(item) then record.item = item end
    end
    if not discoverOnly then HookUpdate(button, record, source or (supplied and "itemHookQuality" or "itemHookDiscover")) end
end

function Items:UsableFrame(frame)
    if not Suite.IsReadable(frame) or (type(frame) ~= "table" and type(frame) ~= "userdata") then return false end
    local predicate = frame.IsForbidden
    if not Suite.IsReadable(predicate) then return false end
    if predicate ~= nil and (type(predicate) ~= "function" or Read(predicate, frame) ~= false) then return false end
    return true
end

function Items:VisibleFrame(frame)
    return self:UsableFrame(frame) and Read(frame.IsVisible, frame) == true
end

function Items:VisitContainer(frame, carried, discoverOnly)
    if not Suite.db then return end
    local showMarks = carried and Suite.db.autoSellJunk and next(Suite.Vendor.marks)
    if not Suite.db.itemLevels and not showMarks then return end
    if not self:UsableFrame(frame) or WaitingForBank(frame) then return end
    if not self.containers[frame] then
        self.containers[frame] = true
        frame:HookScript("OnShow", function() self:VisitContainer(frame, carried) end)
        for _, method in ipairs({ "UpdateItems", "GenerateItemSlotsForSelectedTab", "RefreshAllItemsForSelectedTab" }) do
            if frame[method] then hooksecurefunc(frame, method, function() self:VisitContainer(frame, carried) end) end
        end
    end
    if not self:VisibleFrame(frame) then return end
    if frame.EnumerateValidItems then
        -- Bags yield index/button; bank pools yield button/active-marker.
        for first, second in frame:EnumerateValidItems() do
            if Suite.IsReadable(first) then
                local button = type(first) == "number" and second or first
                if showMarks then Suite.Vendor:UpdateBadge(button) end
                if Suite.db.itemLevels then self:Track(button, nil, false, discoverOnly, carried and "itemHookBag" or "itemHookBank",
                    not carried and "BankPanel" or frame == ContainerFrameCombinedBags and "CombinedBags" or "IndividualBags") end
            end
        end
    end
end

function Items:ScanBags(discoverOnly)
    self:VisitContainer(ContainerFrameCombinedBags, true, discoverOnly)
    if ContainerFrameContainer and ContainerFrameContainer.ContainerFrames then
        for _, frame in ipairs(ContainerFrameContainer.ContainerFrames) do self:VisitContainer(frame, true, discoverOnly) end
    end
end

function Items:ScanContainers(discoverOnly)
    self:ScanBags(discoverOnly)
    self:VisitContainer(BankFrame and BankFrame.BankPanel or BankPanel, false, discoverOnly)
end

-- Discover arbitrary addon buttons without walking the entire UI in one frame.
-- Container updates stay synchronous. A later batch paints its own discoveries
-- because the caller's initial full refresh has already happened.
function Items:ScanFrameBatch(previous, discoverOnly)
    local canYield = C_Timer and type(C_Timer.NewTimer) == "function"
    local visited, found = 0, 0
    local frame
    if previous then frame = EnumerateFrames(previous) else frame = EnumerateFrames() end
    while Suite.IsReadable(frame) and frame do
        visited = visited + 1
        if self:UsableFrame(frame) and type(frame.SetItemButtonQuality) == "function"
            and (type(frame.GetItemLink) == "function" or type(frame.GetItemLocation) == "function" or type(frame.GetBagID) == "function")
            and Read(frame.IsVisible, frame) == true then
            found = found + 1
            self:Track(frame, nil, false, discoverOnly)
        end
        if canYield and visited >= 512 then
            local work = { cursor = frame }
            self.frameWork = work
            work.timer = C_Timer.NewTimer(0.01, function()
                if self.frameWork ~= work then return end
                Suite.AfterCombat("itemFrameScan", function()
                    if self.frameWork ~= work then return end
                    self.frameWork = nil
                    if Suite.db.itemLevels and EnumerateFrames then self:ScanFrameBatch(work.cursor) end
                end)
            end)
            break
        end
        frame = EnumerateFrames(frame)
    end
    if Suite.CountWork then
        Suite.CountWork("itemFrameBatches")
        Suite.CountWork("itemFramesVisited", visited)
        Suite.CountWork("itemFrameCandidates", found)
    end
end

function Items:CancelFrameScan()
    Suite.pending.itemFrameScan = nil
    if self.frameWork then self.frameWork.timer:Cancel(); self.frameWork = nil end
end

function Items:ScanVisible(discoverOnly)
    if InCombatLockdown() then return end
    self:CancelFrameScan()
    self:ScanContainers(discoverOnly)
    if EnumerateFrames then self:ScanFrameBatch(nil, discoverOnly) end
end

-- An equipment event identifies a physical inventory slot. Only skip a
-- location when the live button still represents the same unaffected slot.
local function NeedsEquipment(button, record, slots)
    if record.waiting then
        if Suite.CountActivity then Suite.CountActivity("itemGearWaiting") end
        return true
    end
    if Number(Read(button.GetBagID, button)) or Number(Read(button.GetBankTabID, button)) then
        if Suite.CountActivity then Suite.CountActivity("itemGearContainer") end
        return false, true
    end
    if not button.GetItemLocation then
        if Suite.CountActivity then Suite.CountActivity("itemGearNoLocation") end
        return true
    end
    local location = Read(button.GetItemLocation, button)
    if type(location) ~= "table" then
        if Suite.CountActivity then Suite.CountActivity("itemGearNoLocation") end
        return true
    end
    local slot = location.equipmentSlotIndex
    if not Number(slot) or slot ~= record.equippedSlot or slots[slot] then
        if Suite.CountActivity then Suite.CountActivity(Number(slot) and slots[slot] and "itemEquipmentMatch" or "itemEquipmentFallback") end
        return true
    end
    if Suite.CountActivity then Suite.CountActivity("itemEquipmentSkipped") end
    return false
end

-- Store buttons, never links or locations. A newer hook supersedes queued
-- work. Recheck visibility and resolve the live slot at the time of painting.
local batchLimit = 24
function Items:PaintBatch()
    local queue = self.batchQueue
    if not queue or not Suite.db.itemLevels then return end
    local count, visited = 0, 0
    for button, reason in pairs(queue) do
        queue[button] = nil
        visited = visited + 1
        local record = self.buttons[button]
        if record and self:VisibleFrame(button) then
            self:Update(button, record, reason)
            count = count + 1
        end
        if visited >= batchLimit then break end
    end
    local more = next(queue) ~= nil
    if Suite.CountWork then Suite.CountWork("itemBatchPainted", count) end
    if Suite.CountActivity then
        Suite.CountActivity(more and "itemBatchYield" or "itemBatchDone")
        Suite.CountActivity("itemBatchSize_" .. count)
    end
    if more and not self.batchTimer then
        self.batchTimer = C_Timer.NewTimer(0.01, function()
            self.batchTimer = nil
            self:PaintBatch()
        end)
    end
end

function Items:Refresh(loaded, bagRefresh, bags, qualityOnly, equipment, cause)
    local full = not (qualityOnly or bagRefresh or loaded or equipment)
    if Suite.CountActivity and full then Suite.CountActivity("itemFull_" .. (cause or "Direct")) end
    if Suite.CountWork then
        Suite.CountWork(qualityOnly and "itemQualityRefreshes" or bagRefresh and "itemBagRefreshes"
            or equipment and "itemEquipmentRefreshes" or loaded and "itemTargetedRefreshes" or "itemFullRefreshes")
    end
    local batch = Suite.db.itemLevels and C_Timer and type(C_Timer.NewTimer) == "function"
    if batch then self.batchQueue = self.batchQueue or {} end
    local queued = 0
    for button, record in pairs(self.buttons) do
        local waiting = loaded and (record.waiting == true or loaded[record.waiting])
        if (record.qualityPending or full or waiting or equipment or bagRefresh) and self:VisibleFrame(button) then
            local selected = record.qualityPending or full or waiting
            local container
            if selected and equipment and Suite.CountActivity then
                Suite.CountActivity(record.qualityPending and "itemGearPendingQuality" or "itemGearWaiting")
            end
            if not selected and equipment then selected, container = NeedsEquipment(button, record, equipment) end
            if not selected and bagRefresh and (not equipment or container) then
                selected = BagChanged(button, record, bags)
            end
            if selected then
                if Suite.CountActivity then Suite.CountActivity(qualityOnly and "itemPassQuality" or bagRefresh and "itemPassBag"
                    or equipment and "itemPassEquipment" or loaded and "itemPassLoad" or "itemPassFull") end
                local reason = bagRefresh and "itemFromBags" or loaded and "itemFromLoad" or "itemFromRefresh"
                if batch then
                    if not self.batchQueue[button] then queued = queued + 1 end
                    self.batchQueue[button] = reason
                else self:Update(button, record, reason) end
            elseif Suite.CountWork then Suite.CountWork("itemUnchangedSlots") end
        end
    end
    if batch and queued > 0 and Suite.CountWork then
        local delayed = self.batchTimer and queued or math.max(0, queued - batchLimit)
        if delayed > 0 then Suite.CountWork("itemBatchDeferred", delayed) end
    end
    if batch and not self.batchTimer and next(self.batchQueue) then self:PaintBatch() end
end

function Items:QueueRefresh(sortDelay)
    if self.refreshTimer then
        if Suite.CountActivity then Suite.CountActivity("itemRefreshMerged") end
        return
    end
    local now = self.worldUntil and Read(GetTime)
    local delay = sortDelay or Number(now) and self.worldUntil > now and math.min(0.35, self.worldUntil - now) or 0.1
    self.refreshTimer = C_Timer.NewTimer(delay, function()
        self.refreshTimer = nil
        local pause = not sortDelay and not self.fullRefresh and not self.equipmentRefresh and Suite.BagSort:Remaining()
        if pause then
            if Suite.CountActivity then Suite.CountActivity("sortLabelWait") end
            self:QueueRefresh(pause)
            return
        end
        -- Allow one extra tick for an unsettled burst. Never wait forever
        -- if a delayed event is missed or the inventory keeps changing.
        if self.unsettled and not self.waited and (self.burst or 0) >= 2 then
            self.waited = true
            if Suite.CountActivity then Suite.CountActivity("itemWaitForSettle") end
            self:QueueRefresh()
            return
        end
        -- A slow frame can make both the shared inventory pass and label timer
        -- due together. Yield once for large settled bursts, then read live slots.
        if (self.burst or 0) >= 32 and not self.waited and not self.fullRefresh and not self.equipmentRefresh then
            local inventory, stamp = Suite.Inventory, Read(GetTime)
            if inventory and (inventory:HasPendingRead() or Number(stamp) and stamp == inventory.lastReadFrame) then
                self.waited = true
                if Suite.CountActivity then Suite.CountActivity("itemLargeBurstYield") end
                self:QueueRefresh()
                return
            end
        end
        self.burst, self.unsettled, self.waited = nil, nil, nil
        local qualityOnly = self.qualityRefresh and not (self.bagRefresh or self.fullRefresh or self.equipmentRefresh or self.loaded)
        self.qualityRefresh = nil
        if qualityOnly then
            self:Refresh(nil, false, nil, true)
            return
        end
        self.unidentified = nil
        local loaded = self.loaded
        local equipment = self.equipmentSlots
        local cause = self.fullReason
        self.equipmentSlots, self.fullReason = nil, nil
        local equipmentOnly = self.equipmentRefresh and not (self.fullRefresh or self.bagRefresh or loaded)
        if self.equipmentRefresh then
            if Suite.CountActivity then Suite.CountActivity(equipmentOnly and "itemEquipmentOnly" or "itemEquipmentMerged") end
            self.equipmentRefresh = nil
        end
        local bagRefresh, bags = self.bagRefresh and not self.fullRefresh, self.pendingBags
        if self.allBags or self.unknownBag then bags = nil end
        if self.bagRefresh then self.pendingBags, self.unknownBag = nil, nil end
        if self.fullRefresh then loaded, equipment = nil, nil
        elseif self.bagRefresh then loaded = nil end
        self.bagRefresh, self.allBags = nil, nil
        self.loaded, self.fullRefresh = nil, nil
        if self.scanQueued then
            self.scanQueued = nil
            Suite.AfterCombat("itemScan", function() self:Initialize(); self:ScanVisible(true); self:Refresh(nil, nil, nil, nil, nil, "ADDON_LOADED") end)
        else
            -- An equipment change alone needs new comparisons for tracked buttons.
            -- Container discovery still runs on any accompanying bag change.
            if not loaded and not equipmentOnly then self:ScanContainers(true) end
            self:Refresh(loaded, bagRefresh, bags, false, equipment, cause)
        end
    end)
end

function Items:Initialize()
    if not self.qualityHook and type(SetItemButtonQuality) == "function" then
        hooksecurefunc("SetItemButtonQuality", function(button, _, item) self:Track(button, item, true) end)
        self.qualityHook = true
    end
    if ItemButtonMixin and self.qualityMixin ~= ItemButtonMixin and type(ItemButtonMixin.SetItemButtonQuality) == "function" then
        hooksecurefunc(ItemButtonMixin, "SetItemButtonQuality", function(button, _, item) self:Track(button, item, true) end)
        self.qualityMixin = ItemButtonMixin
        self.hookedQuality = ItemButtonMixin.SetItemButtonQuality
    end
    if self.initialized then return end
    self.initialized = true
    self.events = CreateFrame("Frame")
    self.events:SetScript("OnEvent", function(_, event, itemID)
        if event == "MERCHANT_SHOW" then
            self.merchantAt = Read(GetTime)
            return
        end
        if event == "MERCHANT_CLOSED" or event == "PLAYER_ENTERING_WORLD" then self.merchantAt = nil end
        if event == "BAG_CLOSED" or event == "MERCHANT_CLOSED" or event == "BANKFRAME_CLOSED" then
            if not self.frameLinks and event == "MERCHANT_CLOSED" and Suite.CountActivity then Suite.CountActivity("itemCloseEmpty") end
            if self.frameLinks and Suite.CountWork then
                local count = 0
                for _ in pairs(self.frameLinks) do count = count + 1 end
                Suite.CountWork("itemLinksReleased_" .. event, count)
            end
            self.frameLinks, self.linkTime = nil, nil
            return
        elseif event == "PLAYER_ENTERING_WORLD" then
            local now = Read(GetTime)
            self.worldUntil = Number(now) and now + 0.35 or nil
            self.frameLinks, self.linkTime = nil, nil
            for _, record in pairs(self.buttons) do record.cachedLink, record.info = nil, nil end
            if Suite.CountActivity then Suite.CountActivity("itemWorldEntry") end
            return
        elseif event == "BAG_UPDATE" then
            self.unsettled = true
            self.burst = (self.burst or 0) + 1
            if self.unknownBag then return end
            if Number(itemID) and itemID >= 0 and itemID % 1 == 0 then
                self.pendingBags = self.pendingBags or {}
                self.pendingBags[itemID] = true
            else self.unknownBag = true end
            return
        elseif event == "BAG_UPDATE_DELAYED" then
            self.unsettled, self.bagRefresh = nil, true
            if (self.burst or 0) >= 4 and Suite.CountActivity then Suite.CountActivity("itemBurstSettled") end
            if self.unknownBag or not self.pendingBags then self.allBags = true end
        elseif event == "GET_ITEM_INFO_RECEIVED" then
            local targeted = C_Item and C_Item.GetItemInfoInstant and C_Item.RequestLoadItemDataByID
            local needed = Number(itemID) and (not targeted
                or self.requested[itemID] or self.unidentified)
            if Suite.CountItemLoad then Suite.CountItemLoad("ItemsInfo", needed, itemID) end
            if not needed then return end
            -- Anonymous waiters already match every targeted pass. Keep
            -- only requested IDs when the native request API is available.
            if self.fullRefresh or self.bagRefresh then
                -- The queued scan includes every visible waiter even for
                -- unchanged bags. Do not build a second loaded-ID set.
                self.requested[itemID] = nil
                if Suite.CountActivity then Suite.CountActivity("itemLoadCovered") end
                return
            end
            if self.loaded and (self.loaded[itemID] or targeted and self.unidentified and not self.requested[itemID]) then
                if Suite.CountActivity then Suite.CountActivity("itemLoadBatchSkip") end
                return
            end
            self.loaded = self.loaded or {}
            if self.requested[itemID] or not targeted then
                self.loaded[itemID] = true
            elseif Suite.CountActivity then Suite.CountActivity("itemAnonymousLoadMerged") end
            self.requested[itemID] = nil
        elseif event == "PLAYER_EQUIPMENT_CHANGED" and Number(itemID) and itemID >= 1 and itemID <= 23 and itemID % 1 == 0 then
            self.equipmentRefresh = true
            self.equipmentSlots = self.equipmentSlots or {}
            self.equipmentSlots[itemID] = true
        else
            self.fullRefresh = true
            self.fullReason = self.fullReason and self.fullReason ~= event and "Merged" or event
            if Suite.CountActivity then Suite.CountActivity("itemFullTrigger_" .. event) end
        end
        if Suite.CountWork then Suite.CountWork("itemTrigger_" .. event) end
        if event == "ADDON_LOADED" then self.scanQueued = true end
        self:QueueRefresh()
    end)
end

function Items:Apply()
    local enabled = Suite.db.itemLevels
    if enabled then self:Initialize() end
    if self.events then
        self.events:UnregisterAllEvents()
        if enabled then
            for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "GET_ITEM_INFO_RECEIVED",
                "ADDON_LOADED", "BANKFRAME_OPENED", "BANK_TABS_CHANGED", "BAG_CLOSED", "BANKFRAME_CLOSED", "MERCHANT_SHOW", "MERCHANT_CLOSED" }) do self.events:RegisterEvent(event) end
        end
    end
    if not enabled then
        self.requested, self.unidentified = {}, nil
        self.frameLinks, self.linkTime = nil, nil
        if self.refreshTimer then self.refreshTimer:Cancel(); self.refreshTimer = nil end
        self.scanQueued, self.loaded, self.fullRefresh, self.equipmentRefresh = nil, nil, nil, nil
        self.pendingBags, self.unknownBag, self.bagRefresh, self.allBags = nil, nil, nil, nil
        self.burst, self.sortAt, self.qualityRefresh = nil, nil, nil
        if self.batchTimer then self.batchTimer:Cancel(); self.batchTimer = nil end
        self.batchQueue, self.equipmentSlots, self.fullReason = nil, nil, nil
        self.qualityFrame, self.qualityCount, self.worldUntil = nil, nil, nil
        self.unsettled, self.waited, self.merchantAt = nil, nil, nil
        for _, record in pairs(self.buttons) do record.qualityPending, record.qualityTime = nil, nil end
        self:CancelFrameScan()
        Suite.pending.itemScan = nil
        Suite.pending.itemLabels, self.pendingLabels = nil, nil
    end
    if enabled and not self.wasEnabled then Suite.AfterCombat("itemScan", function() self:ScanVisible() end) end
    self.wasEnabled = enabled
    self:Refresh(nil, nil, nil, nil, nil, enabled and "Apply" or "Disable")
end
