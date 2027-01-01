local _, Suite = ...
local BagSpace = { requests = {} }
Suite.BagSpace = BagSpace
table.insert(Suite.modules, BagSpace)

local function Integer(value, maximum)
    return Suite.IsReadable(value) and type(value) == "number" and value == value
        and value >= 0 and value <= maximum and value == math.floor(value)
end

local function Number(value)
    return Suite.IsReadable(value) and type(value) == "number" and value == value
        and value > -math.huge and value < math.huge
end

local function String(value, maximum)
    return Suite.IsReadable(value) and type(value) == "string" and #value > 0 and #value <= maximum
end

local function Object(value)
    return Suite.IsReadable(value) and (type(value) == "table" or type(value) == "userdata")
end

local function Enabled()
    return Suite.db and Suite.IsReadable(Suite.db.bagSpaceAlert) and Suite.db.bagSpaceAlert == true
end

local function CursorEmpty()
    if type(GetCursorInfo) ~= "function" then return false end
    local kind = GetCursorInfo()
    return Suite.IsReadable(kind) and kind == nil
end

local function Same(a, b)
    return a and b and a.bag == b.bag and a.slot == b.slot and a.id == b.id
        and a.count == b.count and a.link == b.link and a.guid == b.guid and a.value == b.value
end

function BagSpace:InitializeBlacklist(saved)
    local result = {}
    if Suite.IsReadable(saved) and type(saved) == "table" then
        for id, value in pairs(saved) do
            if Integer(id, 2147483647) and id > 0 and Suite.IsReadable(value) and value == true then result[id] = true end
        end
    end
    return result
end

function BagSpace:InitializePosition(saved)
    if Suite.IsReadable(saved) and type(saved) == "table" and Number(saved.x) and Number(saved.y)
        and math.abs(saved.x) <= 0.5 and math.abs(saved.y) <= 0.5 then return { x = saved.x, y = saved.y } end
    return {}
end

function BagSpace:Place()
    if not self.button or self.moving then return end
    Suite.AfterCombat("bagSpacePosition", function()
        if not self.button or self.moving then return end
        local saved = self:InitializePosition(Suite.db.bagSpacePosition)
        local x, y = 0, 0
        if saved.x then
            local width, height = UIParent:GetWidth(), UIParent:GetHeight()
            if not Number(width) or not Number(height) or width <= 0 or height <= 0 then return end
            x, y = saved.x * width, saved.y * height
        end
        self.button:ClearAllPoints()
        self.button:SetPoint("CENTER", UIParent, "CENTER", x, y)
    end)
end

function BagSpace:StartDrag()
    if self.moving or not self.active or not Enabled() or InCombatLockdown() or not CursorEmpty() then return end
    local shown = self.button and self.button:IsShown()
    if not Suite.IsReadable(shown) or shown ~= true then return end
    self.moving, self.suppressClick = true, true
    self.hovered = nil
    self:HideTooltip()
    self.button:StartMoving()
end

function BagSpace:StopDrag(save)
    if not self.moving then return end
    if InCombatLockdown() then
        self.cancelMove = true
        Suite.AfterCombat("bagSpaceMove", function() self:StopDrag(false) end)
        return
    end
    Suite.pending.bagSpaceMove = nil
    self.button:StopMovingOrSizing()
    self.moving = nil
    if save and not self.cancelMove and Enabled() then
        local x, y = self.button:GetCenter()
        local scale, parentScale = self.button:GetEffectiveScale(), UIParent:GetEffectiveScale()
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        if Number(x) and Number(y) and Number(scale) and scale > 0 and Number(parentScale) and parentScale > 0
            and Number(width) and width > 0 and Number(height) and height > 0 then
            local ratio = scale / parentScale
            local nx, ny = x * ratio / width - 0.5, y * ratio / height - 0.5
            if Number(nx) and Number(ny) then
                Suite.db.bagSpacePosition = { x = math.max(-0.5, math.min(0.5, nx)), y = math.max(-0.5, math.min(0.5, ny)) }
            end
        end
    end
    self.cancelMove = nil
    self:Place()
end

function BagSpace:ResetBlacklist()
    if not Suite.db then return end
    self.bagCache = nil
    Suite.db.bagSpaceBlacklist = {}
    Suite.Print("Trash blacklist cleared.")
    self:Queue()
end

function BagSpace:CancelWork()
    self.work = nil
    if self.timer then self.timer:Cancel(); self.timer = nil end
end

function BagSpace:OwnsTooltip()
    if not self.button then return false end
    local tip = GameTooltip
    if tip and type(tip.GetOwner) == "function" then
        local owner = tip:GetOwner()
        return Suite.IsReadable(owner) and owner == self.button
    end
    return false
end

function BagSpace:HideTooltip()
    if self:OwnsTooltip() and type(GameTooltip.Hide) == "function" then GameTooltip:Hide() end
end

function BagSpace:Hide()
    self:StopDrag(false)
    self.candidate, self.ranked = nil, nil
    self.free, self.status, self.hovered = nil, nil, nil
    self:HideTooltip()
    if self.button then self.button:Hide() end
end

function BagSpace:CursorGUID()
    if not C_Cursor or type(C_Cursor.GetCursorItem) ~= "function" or not C_Item or type(C_Item.GetItemGUID) ~= "function" then return nil end
    local location = C_Cursor.GetCursorItem()
    if not Object(location) then return nil end
    local guid = C_Item.GetItemGUID(location)
    if String(guid, 128) then return guid end
end

function BagSpace:CancelDelete()
    local guid = self.heldGUID
    self.heldGUID = nil
    -- Never clear an item or other cursor payload acquired independently by the user.
    if guid and self:CursorGUID() == guid and type(ClearCursor) == "function" then ClearCursor() end
end

function BagSpace:ReadSlot(bag, slot, request, reader, summary, readID)
    local api = C_Container
    local info = (reader or api.GetContainerItemInfo)(bag, slot)
    if not Suite.IsReadable(info) then return nil, "unavailable" end
    if info == nil then
        -- A loading occupied slot must not disappear from the minimum-value comparison.
        local id = (readID or api.GetContainerItemID)(bag, slot)
        if not Suite.IsReadable(id) or id ~= nil then return nil, "unavailable" end
        return nil
    end
    if type(info) ~= "table" then return nil, "unavailable" end
    if not Integer(info.itemID, 2147483647) or info.itemID == 0
        or not Integer(info.stackCount, 1000000) or info.stackCount == 0
        or not Suite.IsReadable(info.quality) or (info.quality ~= nil and not Integer(info.quality, 8)) or not Suite.IsReadable(info.isLocked)
        or not Suite.IsReadable(info.hasNoValue) then return nil, "unavailable" end
    if (info.quality ~= nil and info.quality > 1) or info.isLocked ~= false or info.hasNoValue ~= false then return nil end
    local blacklist = Suite.db.bagSpaceBlacklist
    if not Suite.IsReadable(blacklist) or type(blacklist) ~= "table" then return nil, "unavailable" end
    local blocked = blacklist[info.itemID]
    if not Suite.IsReadable(blocked) then return nil, "unavailable" end
    if blocked == true then return nil end
    -- A reserve depends on stacks in other bags, even when this bag
    -- did not change. Recheck those bags after any carried item change.
    if summary and Suite.ItemRules:Enabled() and Suite.ItemRules:Reserve(info.itemID) ~= 0 then
        summary.reserve = true
    end
    local removable, reason = Suite.ItemRules:CanRemove(info.itemID, "delete", info.stackCount)
    if not removable then return nil, reason == "unavailable" and "unavailable" or nil end
    if summary then summary.questSensitive = true end
    local quest = api.GetContainerItemQuestInfo(bag, slot)
    if not Suite.IsReadable(quest) or type(quest) ~= "table" or not Suite.IsReadable(quest.isQuestItem)
        or not Suite.IsReadable(quest.questID) or not Suite.IsReadable(quest.isActive) then return nil, "unavailable" end
    if quest.isQuestItem ~= false or quest.questID ~= nil or quest.isActive ~= false then return nil end
    if not String(info.hyperlink, 2048) then return nil, "unavailable" end
    local name, _, quality, _, _, _, _, _, _, icon, price, class = C_Item.GetItemInfo(info.hyperlink)
    if not Suite.IsReadable(name) then return nil, "unavailable" end
    if not String(name, 256) then
        local state = self.requests[info.itemID]
        if request and state == nil and self.requestBudget > 0 and type(C_Item.RequestLoadItemDataByID) == "function" then
            self.requestBudget = self.requestBudget - 1
            self.requests[info.itemID] = "pending"
            local ok = pcall(C_Item.RequestLoadItemDataByID, info.itemID)
            if not ok then self.requests[info.itemID] = "failed" end
            state = self.requests[info.itemID]
        end
        return nil, (state == "pending" or (state == nil and type(C_Item.RequestLoadItemDataByID) == "function")) and "loading" or "unavailable"
    end
    if not Integer(quality, 8) or (info.quality ~= nil and quality ~= info.quality) or not Integer(class, 30)
        or not Integer(price, 100000000000) then return nil, "unavailable" end
    if request then self.requests[info.itemID] = nil end
    if quality > 1 or class == 12 or price == 0 then return nil end -- Quest class includes inactive quest starters.
    local value = price * info.stackCount
    if not Integer(value, 9007199254740991) then return nil, "unavailable" end
    local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
    if not Object(location) then return nil, "unavailable" end
    local guid = C_Item.GetItemGUID(location)
    if not String(guid, 128) then return nil, "unavailable" end
    return { bag = bag, slot = slot, id = info.itemID, count = info.stackCount, link = info.hyperlink,
        guid = guid, name = name, icon = Integer(icon, 2147483647) and icon or 134400,
        value = value, quality = quality }
end

function BagSpace:Snapshot(request, reader, pass)
    -- Only a settled public bag delta may reuse complete per-bag lists.
    -- Clicks always re-evaluate every stack before taking action.
    local previous, dirty = self.bagCache, self.changedBags
    self.bagCache, self.changedBags = nil, nil
    if not request or self.pendingBags then previous = nil end
    local api = C_Container
    if not api or type(api.GetContainerNumSlots) ~= "function" or type(api.GetContainerNumFreeSlots) ~= "function"
        or type(api.GetContainerItemInfo) ~= "function" or type(api.GetContainerItemID) ~= "function"
        or type(api.GetContainerItemQuestInfo) ~= "function"
        or not C_Item or type(C_Item.GetItemInfo) ~= "function" or type(C_Item.GetItemGUID) ~= "function"
        or not ItemLocation or type(ItemLocation.CreateFromBagAndSlot) ~= "function" then return nil end
    local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS
    if not Integer(last, 32) then last = NUM_BAG_SLOTS end
    if not Integer(last, 32) then return nil end
    local free, bags = 0, {}
    local readSize = pass and pass.slots or api.GetContainerNumSlots
    if pass and pass.slots and Suite.CountWork then Suite.CountWork("bagSpaceSharedSizes") end
    for bag = 0, last do
        local slots = readSize(bag)
        if not Integer(slots, 200) or slots == 0 and not Suite.Inventory:IsEmptyBagSlot(bag) then return nil end
        if slots > 0 then
            local available, family = api.GetContainerNumFreeSlots(bag)
            if not Integer(available, slots) or not Integer(family, 2147483647) then return nil end
            -- Specialized and reagent slots cannot relieve general inventory pressure.
            if family == 0 then
                free = free + available
                -- A background warning only needs to know that the threshold
                -- was exceeded. Manual confirmation keeps its independent walk.
                if request and free > 2 then
                    if Suite.CountWork then Suite.CountWork("bagSpaceEarlyClear") end
                    return free
                end
                bags[#bags + 1] = { id = bag, slots = slots, free = available }
            end
        end
    end
    if free > 2 then return free end
    if Suite.CountWork then Suite.CountWork("bagSpaceScans") end
    local best, status, ranked = nil, nil, request and {}
    local reuse = previous and dirty and #previous == #bags
    if reuse then
        for index, bag in ipairs(bags) do
            local old = previous[index]
            if old.id ~= bag.id or old.slots ~= bag.slots then reuse = false; break end
        end
    end
    if Suite.CountActivity then
        Suite.CountActivity(not request and "bagSpaceClickFull" or reuse and "bagSpaceDelta"
            or not previous and "bagSpaceCold" or not dirty and "bagSpaceUnknown" or "bagSpaceResize")
    end
    self.requestBudget = 32
    for index, bag in ipairs(bags) do
        local prior = reuse and previous[index]
        if prior and not dirty[bag.id] and prior.free == bag.free and not (prior.reserve and next(dirty)) then
            bag.items, bag.reserve, bag.questSensitive = prior.items, prior.reserve, prior.questSensitive
            if Suite.CountWork then Suite.CountWork("bagSpaceBagReuse") end
            if Suite.CountWork then Suite.CountWork("bagSpaceSlotSkips", bag.slots) end
            if Suite.CountActivity and #bag.items > 0 then Suite.CountActivity("bagSpaceCandidateReuse") end
        else
            if Suite.CountWork then Suite.CountWork("bagSpaceSlotReads", bag.slots) end
            if request then bag.items = {} end
            for slot = 1, bag.slots do
                local item, unknown = self:ReadSlot(bag.id, slot, request, reader, bag, pass and pass.readID)
                if unknown == "loading" then status = "loading"
                elseif unknown and status ~= "loading" then status = "unavailable" end
                if item then
                    if request then bag.items[#bag.items + 1] = item
                    elseif not best or item.value < best.value then best = item end
                end
            end
        end
        if request then
            for _, item in ipairs(bag.items) do ranked[#ranked + 1] = item end
        end
    end
    if request and not status and not self.pendingBags then self.bagCache = bags end
    -- An unresolved item could be cheaper. Do not offer a misleading minimum.
    if status then return free, nil, status end
    if ranked then
        table.sort(ranked, function(a, b)
            if a.value ~= b.value then return a.value < b.value end
            if a.bag ~= b.bag then return a.bag < b.bag end
            return a.slot < b.slot
        end)
        best = ranked[1]
    end
    return free, best, nil, ranked
end

local function Money(value)
    local gold = math.floor(value / 10000)
    local silver = math.floor(value / 100) % 100
    local copper = value % 100
    return (gold > 0 and gold .. "g " or "") .. (silver > 0 and silver .. "s " or "") .. copper .. "c"
end

local PAGE_SIZE = 7

local function StackLine(tip, item)
    local label = "|T" .. item.icon .. ":16:16|t " .. item.count .. "x " .. item.name
    local shade = item.quality == 0 and 0.72 or 1
    if type(tip.AddDoubleLine) == "function" then
        tip:AddDoubleLine(label, Money(item.value), shade, shade, shade, 1, 0.8, 0.45)
    else
        tip:AddLine(label .. "  " .. Money(item.value), shade, shade, shade, true)
    end
end

function BagSpace:ShowTooltip()
    local item, tip = self.candidate, GameTooltip
    if self.moving or not Integer(self.free, 2) or InCombatLockdown() or not tip or type(tip.SetOwner) ~= "function"
        or type(tip.AddLine) ~= "function" or type(tip.Show) ~= "function" then return end
    if type(tip.ClearLines) ~= "function" then return end
    tip:SetOwner(self.button, "ANCHOR_RIGHT")
    tip:ClearLines()
    tip:AddLine("Low bag space", 0.88, 0.91, 0.93)
    tip:AddLine(" ")
    tip:AddLine(self.free .. (self.free == 1 and " bag slot left" or " bag slots left"), 0.41, 0.84, 0.75)
    if item then
        tip:AddLine("Shift-left-click to destroy this stack immediately", 1, 0.65, 0.4)
        StackLine(tip, item)
        tip:AddLine("Right-click to blacklist this item type", 0.75, 0.8, 0.84)
        local total = #self.ranked - 1
        if total > 0 then
            local pages = math.ceil(total / PAGE_SIZE)
            self.page = math.min(self.page or 1, pages)
            local first = 2 + (self.page - 1) * PAGE_SIZE
            tip:AddLine(" ")
            tip:AddLine("Other stacks by vendor value", 0.41, 0.84, 0.75)
            for i = first, math.min(first + PAGE_SIZE - 1, #self.ranked) do
                StackLine(tip, self.ranked[i])
            end
            if pages > 1 then tip:AddLine("Scroll for more (" .. self.page .. "/" .. pages .. ")", 0.75, 0.8, 0.84) end
        end
    else
        tip:AddLine(self.status == "loading" and "Loading item values..."
            or self.status and "Item values unavailable" or "No eligible gray or white items", 0.88, 0.91, 0.93)
        tip:AddLine("Quest, no-value and blacklisted items are skipped", 0.55, 0.65, 0.7, true)
    end
    tip:AddLine("Left-drag: move this button", 0.55, 0.65, 0.7)
    tip:Show()
end

function BagSpace:Build()
    if self.button then return end
    local button = CreateFrame("Button", nil, UIParent, "BackdropTemplate")
    self.button = button
    button:Hide()
    button:SetSize(48, 48)
    button:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    button:SetMovable(true)
    button:RegisterForDrag("LeftButton")
    button:SetFrameStrata("LOW")
    button:SetFrameLevel(1)
    button:SetClampedToScreen(true)
    button:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    button:SetBackdropColor(0.035, 0.05, 0.065, 0.96)
    Suite.Theme:Backdrop(button, 0.7)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(44, 44)
    button.icon:SetPoint("CENTER")
    local banner = button:CreateTexture(nil, "ARTWORK", nil, 1)
    banner:SetPoint("BOTTOMLEFT", 1, 1)
    banner:SetPoint("BOTTOMRIGHT", -1, 1)
    banner:SetHeight(12)
    banner:SetColorTexture(0.035, 0.05, 0.065, 0.94)
    local label = button:CreateFontString(nil, "OVERLAY")
    label:SetPoint("CENTER", banner, "CENTER", 0, 0)
    Suite.Theme:HUDText(label, 10)
    label:SetTextColor(0.75, 0.93, 0.88)
    label:SetText("Trash")
    button:SetScript("OnClick", function(_, mouse) self:Click(mouse) end)
    button:SetScript("OnMouseDown", function(_, mouse)
        if not self.moving and Suite.IsReadable(mouse) and (mouse == "LeftButton" or mouse == "RightButton") then
            self.suppressClick = nil
        end
    end)
    button:SetScript("OnDragStart", function() self:StartDrag() end)
    button:SetScript("OnDragStop", function() self:StopDrag(true) end)
    button:EnableMouseWheel(true)
    button:SetScript("OnMouseWheel", function(_, delta)
        if not self.ranked or not self:OwnsTooltip() or not Number(delta) or delta == 0 then return end
        self.page = math.max(1, (self.page or 1) + (delta < 0 and 1 or -1))
        self:ShowTooltip()
    end)
    button:SetScript("OnEnter", function()
        self.page = 1
        self.hovered = true
        Suite.Theme:Backdrop(button, 1)
        self:ShowTooltip()
    end)
    local function EndHover()
        self.hovered = nil
        Suite.Theme:Backdrop(button, 0.7)
        self:HideTooltip()
    end
    button:SetScript("OnLeave", EndHover)
    button:SetScript("OnHide", function() self:StopDrag(false); EndHover() end)
    self:Place()
end

function BagSpace:Refresh(pass)
    if not self.active or not Enabled() or InCombatLockdown() then self:Hide(); return end
    if not CursorEmpty() then self:Hide(); return end
    self:CancelDelete()
    local free, item, status, ranked = self:Snapshot(true, pass and pass.read, pass)
    if free == nil or free > 2 then self:Hide(); return end
    self:Build()
    local refreshTooltip = self.hovered and self:OwnsTooltip()
    if not Same(self.candidate, item) then self.page = 1; self:HideTooltip() end
    self.ranked = ranked
    self.candidate, self.free, self.status = item, free, status
    local button = self.button
    button.icon:SetTexture(item and item.icon or "Interface\\Buttons\\Button-Backpack-Up")
    button:Show()
    if refreshTooltip then self:ShowTooltip() end
end

function BagSpace:Click(mouse)
    -- A drag release can also dispatch OnClick. Suppress it until a fresh mouse press.
    if self.moving or self.suppressClick then return end
    if not Suite.IsReadable(mouse) or (mouse ~= "LeftButton" and mouse ~= "RightButton") then return end
    if not self.active or not Enabled() or InCombatLockdown() or not CursorEmpty() or not self.candidate then return end
    if mouse == "LeftButton" then
        if type(IsShiftKeyDown) ~= "function" then return end
        local shift = IsShiftKeyDown()
        if not Suite.IsReadable(shift) or shift ~= true then return end
    end
    local offered = self.candidate
    local free, current = self:Snapshot(false)
    local verified = free ~= nil and free <= 2 and Same(offered, current)
    if Suite.CountWork then Suite.CountWork(verified and "bagSpaceVerified" or "bagSpaceRejected") end
    if not verified then self:Queue(); return end
    if mouse == "RightButton" then
        Suite.db.bagSpaceBlacklist[offered.id] = true
        Suite.Print(offered.name .. " added to the trash blacklist.")
        self:Hide(); self:Queue(); return
    end
    if not C_Cursor or type(C_Cursor.GetCursorItem) ~= "function" or type(DeleteCursorItem) ~= "function"
        or type(C_Container.PickupContainerItem) ~= "function" or type(ClearCursor) ~= "function"
        or type(StaticPopup_IsAnyDialogShown) ~= "function" then
        Suite.Print("Item deletion is unavailable."); return
    end
    local popupShown = StaticPopup_IsAnyDialogShown()
    if not Suite.IsReadable(popupShown) or popupShown ~= false then return end
    self.heldGUID = offered.guid
    local pickedUp = pcall(C_Container.PickupContainerItem, offered.bag, offered.slot)
    if not pickedUp or self.heldGUID ~= offered.guid or self:CursorGUID() ~= offered.guid
        or InCombatLockdown() or not self.active or not Enabled() then
        self:CancelDelete(); self:Queue(); return
    end
    -- One synchronous attempt from the player's Shift-click. Never accept a dialog or retry.
    local ok = pcall(DeleteCursorItem)
    local stillHeld = self:CursorGUID() == offered.guid
    self:CancelDelete()
    self:Hide()
    self:Queue()
    if not ok or stillHeld then Suite.Print("The game did not complete item deletion.") end
end

function BagSpace:Queue()
    if self.work or not self.active or not Enabled() or InCombatLockdown() then return end
    if not C_Timer or type(C_Timer.NewTimer) ~= "function" then return end
    local work = {}
    self.work = work
    self.timer = Suite.Inventory:QueueRead(function(pass)
        if self.work ~= work then return end
        self.work, self.timer = nil, nil
        self:Refresh(pass)
    end)
end

function BagSpace:OnEvent(event, id, success)
    if not self.active then return end
    if event == "ITEM_DATA_LOAD_RESULT" then
        local state = Integer(id, 2147483647) and self.requests[id]
        local needed = state and (state == "pending" or not self.work or not Suite.IsReadable(success)
            or (success == true) ~= (state == "done"))
        if not needed and Integer(id, 2147483647) and self.requests[id] and Suite.CountActivity then
            Suite.CountActivity("bagSpaceRepeatLoad")
        end
        if Suite.CountItemLoad then Suite.CountItemLoad("BagSpace", needed, id) end
        if not needed then return end
    end
    local populated = self.bagCache ~= nil
    if event == "QUEST_LOG_UPDATE" then
        if populated then
            self.changedBags = self.changedBags or {}
            for _, bag in ipairs(self.bagCache) do
                if bag.questSensitive then self.changedBags[bag.id] = true end
            end
            if Suite.CountActivity then Suite.CountActivity("bagQuestTargeted") end
        end
        return
    end
    if event == "BAG_UPDATE" then
        local signal = Suite.Inventory:BagSignal(id)
        if signal == "External" then
            if Suite.CountActivity then Suite.CountActivity("bagExternalIgnored") end
            return
        end
        if signal == "Carried" then
            self.pendingBags = self.pendingBags or {}
            self.pendingBags[id] = true
        else
            self.bagCache = nil
            if Suite.CountActivity then
                Suite.CountActivity("bagSpaceUnreadableBag")
                Suite.CountActivity("bagSignal_" .. signal)
                if populated then Suite.CountActivity("bagDiscard_unknown") end
            end
        end
        return
    elseif event == "BAG_UPDATE_DELAYED" then
        if self.pendingBags then
            self.changedBags = self.changedBags or {}
            for bag in pairs(self.pendingBags) do self.changedBags[bag] = true end
        else self.bagCache = nil end
        self.pendingBags = nil
    elseif event == "ITEM_LOCK_CHANGED" and Integer(id, 32) and Integer(success, 1000) and success > 0 then
        self.changedBags = self.changedBags or {}
        self.changedBags[id] = true
        if Suite.CountActivity then Suite.CountActivity("bagLockTargeted") end
    elseif event == "CURSOR_CHANGED" or event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        -- Cursor and combat state alone cannot change a stack. Continue
        -- collecting dirty bags during combat and recheck capacity on exit.
        if populated then
            self.changedBags = self.changedBags or {}
            if Suite.CountActivity then Suite.CountActivity(event == "CURSOR_CHANGED" and "bagCursorPreserve" or "bagCombatPreserve") end
        end
    elseif event == "ITEM_LOCK_CHANGED" and Integer(id, 1000) and Suite.IsReadable(success) and success == nil then
        -- A one-argument inventory-slot lock has no carried bag location.
        if populated then
            self.changedBags = self.changedBags or {}
            if Suite.Inventory:BagSignal(id) == "Carried" then self.changedBags[id] = true end
        end
        if Suite.CountActivity then Suite.CountActivity("bagInventoryLock") end
    else
        self.bagCache, self.changedBags = nil, nil
        if Suite.CountActivity then Suite.CountActivity("bagSpaceReset_" .. event) end
    end
    if populated and not self.bagCache and Suite.CountActivity then Suite.CountActivity("bagDiscard_" .. event) end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_LOGOUT" then
        self:CancelWork(); self:CancelDelete(); self:Hide(); return
    elseif event == "ITEM_DATA_LOAD_RESULT" then
        self.requests[id] = Suite.IsReadable(success) and success == true and "done" or "failed"
    elseif event == "PLAYER_ENTERING_WORLD" then
        self:CancelDelete(); self:Hide(); self.requests = {}
    elseif event == "CURSOR_CHANGED" and self.heldGUID and self:CursorGUID() ~= self.heldGUID then
        self:CancelDelete()
    elseif event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
        self:StopDrag(false); self:Place()
    elseif event == "PLAYER_REGEN_ENABLED" and self.cancelMove then
        self:StopDrag(false)
    end
    self:Queue()
end

function BagSpace:Apply()
    self.bagCache, self.pendingBags, self.changedBags = nil, nil, nil
    Suite.pending.bagSpace = nil
    if not Enabled() then
        self.active = nil
        self:CancelWork(); self:CancelDelete(); self:Hide()
        self.requests = {}
        if self.events then self.events:UnregisterAllEvents() end
        return
    end
    Suite.AfterCombat("bagSpace", function()
        if not Enabled() then return end
        if not self.events then
            self.events = CreateFrame("Frame")
            self.events:SetScript("OnEvent", function(_, event, ...) self:OnEvent(event, ...) end)
        end
        if not self.active then
            self.active = true
            for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE", "BAG_UPDATE_DELAYED", "BAG_CONTAINER_UPDATE", "QUEST_LOG_UPDATE", "ITEM_LOCK_CHANGED",
                "ITEM_DATA_LOAD_RESULT", "CURSOR_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT",
                "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do
                self.events:RegisterEvent(event)
            end
        end
        self:Queue()
    end)
end
