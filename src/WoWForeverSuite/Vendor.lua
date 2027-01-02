local _, Suite = ...
local Vendor = { interval = 0.2, buybackLimit = 12, marks = {} }
Suite.Vendor = Vendor
table.insert(Suite.modules, Vendor)

local function Number(value)
    return Suite.IsReadable(value) and type(value) == "number" and value == value
        and value > -math.huge and value < math.huge
end

local function Read(callback, ...)
    if type(callback) ~= "function" then return nil end
    return callback(...)
end

local function Yes(value)
    return Suite.IsReadable(value) and value == true
end

local function Enabled()
    return Suite.db and (Suite.db.autoRepair or Suite.db.autoSellJunk)
end

function Vendor:Normalize()
    if Suite.db.repairSource ~= "personal" and Suite.db.repairSource ~= "guild" then Suite.db.repairSource = "personal" end
    if Suite.db.junkMode ~= "slow" and Suite.db.junkMode ~= "instant" then Suite.db.junkMode = "slow" end
end

function Vendor:MerchantOpen()
    if not MerchantFrame or type(MerchantFrame.IsShown) ~= "function" or not Yes(MerchantFrame:IsShown()) then return false end
    local kind = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.Merchant
    if not Number(kind) then return false end
    return Yes(Read(C_PlayerInteractionManager and C_PlayerInteractionManager.IsInteractingWithNpcOfType, kind))
end

function Vendor:CancelTimer()
    if self.timer then self.timer:Cancel(); self.timer = nil end
end

function Vendor:EndVisit()
    Suite.Journey:ReconcileVendor(Suite.Leveling, true)
    local totals = self.visit and self.visit.confirmed
    local visit = self.visit
    local attempted = visit and (visit.repairRequested or visit.fastSold or (visit.sent or 0) > 0)
    if totals then
        local function Money(amount) return Suite.CharacterDashboard:Money(amount) end
        local parts = {}
        if totals.sales then parts[#parts + 1] = "Sales +" .. Money(totals.sales) end
        if totals.repairs then parts[#parts + 1] = "Repairs −" .. Money(totals.repairs) end
        if totals.guild then parts[#parts + 1] = "Guild repairs " .. Money(totals.guild) end
        if totals.restock then parts[#parts + 1] = "Supplies −" .. Money(totals.restock) end
        local title = "Last visit · confirmed Suite actions only"
        if visit.journalOff then title = "Last visit · journal off for some actions, confirmed totals only" end
        self.lastSummary = title .. "\n" .. table.concat(parts, "     ")
    elseif attempted then
        self.lastSummary = visit.journalOff
            and "Last visit · Sales and repair totals unavailable because the leveling journal was off."
            or "Last visit · No sale or repair totals could be confirmed."
    end
    self:CancelTimer()
    self.visit = nil
    self.eventPending = nil
end

function Vendor:BeginVisit()
    self:EndVisit()
    self.lastSummary = nil
    self.visit = { sent = 0 }
    self:Queue(0.1)
end

-- A session-only receipt, fed by existing confirmation paths. No inferred
-- gold deltas or pending requests, and no extra merchant hooks.
function Vendor:Confirmed(key, cost, visit)
    if not visit or visit ~= self.visit or not Number(cost) or cost < 0 then return end
    visit.confirmed = visit.confirmed or {}
    visit.confirmed[key] = (visit.confirmed[key] or 0) + cost
end

function Vendor:Notice(key, text)
    if self.visit and self.visit[key] ~= text then
        self.visit[key] = text
        Suite.Print(text)
    end
end

function Vendor:Repair()
    local visit = self.visit
    if not Suite.db.autoRepair or visit.repairRequested then return end
    if type(GetRepairAllCost) ~= "function" or type(RepairAllItems) ~= "function"
        or not Yes(Read(CanMerchantRepair)) then return end
    local cost, canRepair = GetRepairAllCost()
    if not Number(cost) or cost <= 0 or not Yes(canRepair) then return end
    local guild = Suite.db.repairSource == "guild"
    if guild then
        local permission = Read(CanGuildBankRepair)
        local funds, allowance = Read(GetGuildBankMoney), Read(GetGuildBankWithdrawMoney)
        if not Yes(permission) or not Number(funds) or not Number(allowance) or funds < cost
            or (allowance ~= -1 and allowance < cost) then
            self:Notice("repairNotice", "Guild repair skipped: permission or sufficient guild funds are unavailable.")
            return
        end
    else
        local money = Read(GetMoney)
        if not Number(money) or money < cost then
            self:Notice("repairNotice", "Personal repair skipped: not enough available gold.")
            return
        end
    end
    -- The native guild path can charge personal gold for a shortfall. Require full guild coverage first.
    visit.repairRequested = true
    if not Suite.Leveling:Enabled() then visit.journalOff = true end
    local journal = Suite.Journey:BeginVendor("repair", nil, cost, guild)
    if Suite.CountActivity then Suite.CountActivity("vendorRepairRequest") end
    RepairAllItems(guild)
    Suite.Journey:EndVendor(journal)
end

function Vendor:BagExcluded(bag)
    local api = C_Container or {}
    local excluded
    if bag == 0 then
        if type(api.GetBackpackSellJunkDisabled) ~= "function" then return true end
        excluded = api.GetBackpackSellJunkDisabled()
    else
        local flag = Enum and Enum.BagSlotFlags and Enum.BagSlotFlags.ExcludeJunkSell
        if not Number(flag) or type(api.GetBagSlotFlag) ~= "function" then return true end
        excluded = api.GetBagSlotFlag(bag, flag)
    end
    return not Suite.IsReadable(excluded) or excluded ~= false
end

function Vendor:LoadMarks(saved)
    local marks = {}
    if Suite.IsReadable(saved) and type(saved) == "table" then
        for guid, mark in pairs(saved) do
            if Suite.IsReadable(guid) and type(guid) == "string" and guid ~= ""
                and Suite.IsReadable(mark) and type(mark) == "table"
                and Number(mark.id) and mark.id > 0 and Number(mark.count) and mark.count > 0 then
                marks[guid] = { id = mark.id, count = mark.count }
            end
        end
    end
    self.marks = marks
    return marks
end

local function StackGUID(bag, slot)
    local location = Read(ItemLocation and ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
    if not Suite.IsReadable(location) or not location then return end
    local guid = Read(C_Item and C_Item.GetItemGUID, location)
    if Suite.IsReadable(guid) and type(guid) == "string" and guid ~= "" then return guid end
end

local function Carried(bag, slot)
    return Number(bag) and bag >= 0 and bag <= 5 and Number(slot) and slot > 0 and slot <= 200
end

function Vendor:MarkedGUID(bag, slot, info)
    if not next(self.marks) then return end
    local guid = StackGUID(bag, slot)
    local mark = self.marks[guid]
    if mark and mark.id == info.itemID and mark.count == info.stackCount then return guid end
end

-- Keep Blizzard's JunkIcon independent so merchant updates cannot erase a manual mark.
local badges = {}
function Vendor:UpdateBadge(button)
    if not Suite.Items:UsableFrame(button) then return end
    local badge = badges[button]
    if badge then badge:Hide() end
    local bag, slot = Read(button.GetBagID, button), Read(button.GetID, button)
    if not Carried(bag, slot) then return end
    local info = Read(C_Container and C_Container.GetContainerItemInfo, bag, slot)
    if not Suite.IsReadable(info) or type(info) ~= "table" or not Number(info.itemID)
        or not Number(info.stackCount) or not self:MarkedGUID(bag, slot, info) then return end
    if not badge then
        if InCombatLockdown() then
            Suite.pending.vendorBadges = function() self:RefreshBadges() end
            return
        end
        if type(button.CreateTexture) ~= "function" then return end
        badge = button:CreateTexture(nil, "OVERLAY", nil, 7)
        badge:SetAtlas("bags-junkcoin", true)
        badge:SetPoint("TOPLEFT", button, "TOPLEFT", 1, 0)
        badges[button] = badge
    end
    badge:Show()
end

function Vendor:RefreshBadges()
    for button, badge in pairs(badges) do
        if Suite.Items:UsableFrame(button) then badge:Hide() end
    end
    if Suite.db.autoSellJunk and next(self.marks) then
        Suite.AfterCombat("vendorBadges", function() Suite.Items:ScanBags() end)
    end
end

local function Clear(callback)
    local value = Read(callback)
    return Suite.IsReadable(value) and value == false
end

function Vendor:OnMouseDown(button)
    if not Suite.IsReadable(button) or button ~= "MiddleButton" or not Suite.db.autoSellJunk
        or InCombatLockdown() or self.visit or not Yes(Read(IsShiftKeyDown))
        or not Clear(IsAltKeyDown) or not Clear(IsControlKeyDown) or not Clear(CursorHasItem) then return end
    local foci = Read(GetMouseFoci)
    if not Suite.IsReadable(foci) or type(foci) ~= "table" then return end
    local owner, bag, slot = Suite.ProfessionHelper:Slot(foci[1])
    if not owner or not Carried(bag, slot) then return end
    local info = Read(C_Container and C_Container.GetContainerItemInfo, bag, slot)
    if not Suite.IsReadable(info) or type(info) ~= "table" or not Number(info.itemID)
        or not Number(info.stackCount) or info.stackCount <= 0 then return end
    local guid = StackGUID(bag, slot)
    if not guid then return Suite.Print("Cannot identify this stack for sale.") end
    local name = Suite.IsReadable(info.hyperlink) and type(info.hyperlink) == "string" and info.hyperlink or "Item " .. info.itemID
    if self.marks[guid] then
        self.marks[guid] = nil
        self:RefreshBadges()
        return Suite.Print("Removed vendor mark from " .. name)
    end
    if not Number(info.quality) or info.quality < 0 or not Suite.IsReadable(info.isLocked) or info.isLocked ~= false
        or not Suite.IsReadable(info.hasNoValue) or info.hasNoValue ~= false or self:BagExcluded(bag)
        or not Suite.ItemRules:CanRemove(info.itemID, "sell", info.stackCount) then
        return Suite.Print("Cannot mark this stack. Check its sale value, lock, bag exclusions and keep rules.")
    end
    if info.quality == 0 then return Suite.Print("Gray items already sell automatically.") end
    self.marks[guid] = { id = info.itemID, count = info.stackCount }
    self:RefreshBadges()
    Suite.Print("Marked for the next vendor visit: " .. name .. " x" .. info.stackCount .. ". Shift + middle-click to undo.")
end

function Vendor:InstallMarkTooltip()
    if self.markHook or not GameTooltip or type(GameTooltip.SetBagItem) ~= "function" then return end
    hooksecurefunc(GameTooltip, "SetBagItem", function(tip, bag, slot)
        if not Suite.db.autoSellJunk or not next(self.marks) or not Carried(bag, slot) then return end
        local info = Read(C_Container and C_Container.GetContainerItemInfo, bag, slot)
        if not Suite.IsReadable(info) or type(info) ~= "table" or not Number(info.itemID) or not Number(info.stackCount) then return end
        local mark = self.marks[StackGUID(bag, slot)]
        if not mark then return end
        tip:AddLine(mark.id == info.itemID and mark.count == info.stackCount and "Marked for vendor sale" or "Stack changed - sale paused", 1, 0.75, 0.2)
        tip:Show()
    end)
    self.markHook = true
end

function Vendor:JunkInfo(bag, slot, filter, remaining)
    if self:BagExcluded(bag) then return nil end
    local info = Read(C_Container and C_Container.GetContainerItemInfo, bag, slot)
    if not Suite.IsReadable(info) or type(info) ~= "table" then return nil end
    if not Number(info.itemID) or info.itemID <= 0 or not Number(info.stackCount) or info.stackCount <= 0
        or not Number(info.quality) or info.quality < 0
        or not Suite.IsReadable(info.isLocked) or info.isLocked ~= false
        or not Suite.IsReadable(info.hasNoValue) or info.hasNoValue ~= false then return nil end
    local guid
    if info.quality == 0 then
        if filter == "marked" then return nil end
    else
        if filter == "gray" then return nil end
        guid = self:MarkedGUID(bag, slot, info)
        if not guid then return nil end
    end
    if not Suite.ItemRules:CanRemove(info.itemID, "sell", info.stackCount, remaining) then return nil end
    return info, guid
end

function Vendor:SnapshotJunk(filter)
    local queue, gray = {}, {}
    local api = C_Container or {}
    local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS
    if not Number(last) then last = NUM_BAG_SLOTS end
    if not Number(last) then last = 4 end
    for bag = 0, math.min(5, last) do
        if not self:BagExcluded(bag) then
            local slots = Read(api.GetContainerNumSlots, bag)
            if Number(slots) then
                for slot = 1, math.min(200, slots) do
                    local info, guid = self:JunkInfo(bag, slot, filter)
                    if info then
                        local list = guid and queue or gray
                        list[#list + 1] = { bag = bag, slot = slot, id = info.itemID, count = info.stackCount, guid = guid }
                    end
                end
            end
        end
    end
    for _, item in ipairs(gray) do queue[#queue + 1] = item end
    return queue
end

local function SaleReady(self, visit)
    if self.visit ~= visit or not Suite.db.autoSellJunk or InCombatLockdown() or not self:MerchantOpen()
        or (Suite.MerchantRestock and Suite.MerchantRestock.job) then return false end
    local cursor, repairing = Read(CursorHasItem), Read(InRepairMode)
    return Suite.IsReadable(cursor) and cursor == false and Suite.IsReadable(repairing) and repairing == false
end

function Vendor:BatchSale(filter)
    local visit, api = self.visit, C_Container or {}
    if visit.saleDone then return end
    if type(api.UseContainerItem) ~= "function" or type(api.GetContainerItemInfo) ~= "function" then
        visit.saleDone = true
        self:Notice("saleNotice", "Buyback selling is unavailable on this client.")
        return
    end
    local pending = visit.pendingSale
    if pending then
        local waiting = false
        for _, item in ipairs(pending) do
            local info = api.GetContainerItemInfo(item.bag, item.slot)
            if not Suite.IsReadable(info) or (info ~= nil and (type(info) ~= "table"
                or not Number(info.itemID) or not Number(info.stackCount))) then
                visit.saleDone = true
                self:Notice("saleNotice", "Junk selling stopped because bag data is unavailable.")
                return
            end
            if info and info.itemID == item.id and info.stackCount == item.count then waiting = true end
        end
        if waiting then
            visit.waits = visit.waits + 1
            if visit.waits < 10 then return self.interval end
            visit.saleDone = true
            self:Notice("saleNotice", "Some sales were unconfirmed. Check your bags and Buyback before marking stacks again.")
            return
        end
        visit.pendingSale = nil
    end
    if visit.sent >= self.buybackLimit then
        visit.saleDone = true
        self:Notice("saleNotice", "Stopped after 12 individual sales. Later sales can replace them in Buyback.")
        return
    end
    if not SaleReady(self, visit) then return end
    if not visit.queue then visit.queue, visit.nextItem = self:SnapshotJunk(filter), 1 end
    local batch, remaining = {}, {}
    local counts = Suite.ItemRules:Enabled() and Suite.ItemRules:Counts()
    local journal, refresh
    while visit.nextItem <= #visit.queue and visit.sent < self.buybackLimit do
        if not SaleReady(self, visit) then break end
        local item = visit.queue[visit.nextItem]
        visit.nextItem = visit.nextItem + 1
        -- Charge outstanding requests even when bag events have not arrived yet.
        local total = remaining[item.id]
        if total == nil then
            total = counts and counts[item.id]
            if not Number(total) then total = 0 end
        end
        local info, guid = self:JunkInfo(item.bag, item.slot, filter, total)
        if info and guid == item.guid and info.itemID == item.id and info.stackCount == item.count then
            if #batch == 0 then
                if not Suite.Leveling:Enabled() then visit.journalOff = true end
                journal = Suite.Journey:BeginVendor("sale", {})
                visit.pendingSale, visit.waits = batch, 0
            end
            batch[#batch + 1] = item
            remaining[item.id] = total - item.count
            visit.sent = visit.sent + 1
            if item.guid then self.marks[item.guid] = nil; refresh = true end
            if Suite.CountActivity then Suite.CountActivity("vendorSaleRequest") end
            api.UseContainerItem(item.bag, item.slot)
        end
    end
    if #batch > 0 then
        Suite.Journey:EndVendor(Suite.Journey:PriceVendorSale(journal, batch))
        if refresh then self:RefreshBadges() end
        if self.visit == visit then return self.interval end
        return
    end
    visit.saleDone = true
    if visit.sent > 0 then
        self:Notice("saleNotice", filter == "marked"
            and "Marked stacks sold. Check Buyback before later sales replace them. Instant gray sales are permanent."
            or "Junk selling finished. Sold items can be recovered from Buyback until displaced by later sales.")
    end
end

function Vendor:InstantAvailable()
    local api = C_MerchantFrame or {}
    if type(api.SellAllJunkItems) ~= "function" or type(api.GetNumJunkItems) ~= "function"
        or not Yes(Read(api.IsSellAllJunkEnabled)) then return false end
    local count = api.GetNumJunkItems()
    return Number(count) and count > 0
end

function Vendor:SellInstant(callback)
    if not Suite.db or not Suite.db.autoSellJunk or Suite.db.junkMode ~= "instant"
        or InCombatLockdown() or not self:MerchantOpen() or not self:InstantAvailable() then return false end
    if not Suite.ItemRules:MayBulkSell() then return false end
    if self.visit then self.visit.fastSold = true end
    if self.visit and not Suite.Leveling:Enabled() then self.visit.journalOff = true end
    local journal = Suite.Journey:BeginVendor("sale", self:SnapshotJunk("gray"))
    if Suite.CountActivity then Suite.CountActivity("vendorBulkRequest") end
    if callback then callback() else C_MerchantFrame.SellAllJunkItems() end
    Suite.Journey:EndVendor(journal)
    self:Queue(0.1)
    return true
end

function Vendor:AcceptNativeJunkPopup(data)
    if not Suite.IsReadable(data) or type(data) ~= "table" then return end
    local callback = data.callback
    if not Suite.IsReadable(callback) or type(callback) ~= "function"
        or type(MerchantFrame_OnSellAllJunkButtonConfirmed) ~= "function"
        or callback ~= MerchantFrame_OnSellAllJunkButtonConfirmed then return end
    -- This shared popup also serves unrelated actions. Recognize only Blizzard's exact junk-sale callback.
    if type(StaticPopup_Hide) ~= "function" or not self:SellInstant(callback) then return end
    StaticPopup_Hide("GENERIC_CONFIRMATION", data)
end

function Vendor:InstallPopupHook()
    if self.popupHooked or InCombatLockdown() or not Suite.db.autoSellJunk or Suite.db.junkMode ~= "instant"
        or type(StaticPopup_ShowCustomGenericConfirmation) ~= "function" then return end
    hooksecurefunc("StaticPopup_ShowCustomGenericConfirmation", function(data) self:AcceptNativeJunkPopup(data) end)
    self.popupHooked = true
end

function Vendor:Work()
    if not Enabled() or not self.visit or InCombatLockdown() or not self:MerchantOpen() then return end
    if Suite.MerchantRestock and Suite.MerchantRestock.job then return self.interval end
    Suite.Journey:ReconcileVendor(Suite.Leveling)
    self:Repair()
    if not self.visit or not Suite.db.autoSellJunk then return end
    if Suite.db.junkMode == "instant" then
        if not Suite.ItemRules:MayBulkSell() then
            self:Notice("keepNotice", "Using Buyback selling to honor keep rules and carried reserves.")
            return self:BatchSale()
        end
        self:InstallPopupHook()
        if not self.visit.fastSold and self:SellInstant() then return self.interval end
        if next(self.marks) or self.visit.pendingSale then return self:BatchSale("marked") end
    else return self:BatchSale() end
end

function Vendor:Queue(delay)
    -- MERCHANT_SHOW can precede the native window's show handler. Validate visibility at execution time.
    if not Enabled() or not self.visit or self.visit.failed or InCombatLockdown() then return end
    if self.working then self.eventPending = true; return end
    if self.timer or not C_Timer or type(C_Timer.NewTimer) ~= "function" then return end
    local visit = self.visit
    self.timer = C_Timer.NewTimer(delay or 0.05, function()
        self.timer = nil
        if self.visit ~= visit then return end
        self.working = true
        local ok, again = pcall(self.Work, self)
        self.working = nil
        if not ok then
            -- A native request may already have gone through. Stop this visit
            -- before passing the error back to the client's timer handler.
            visit.failed = true
            self.eventPending = nil
            error(Suite.IsReadable(again) and type(again) == "string" and again or "Vendor operation failed", 0)
        end
        if not again and self.eventPending then again = 0.05 end
        self.eventPending = nil
        if again then self:Queue(again) end
    end)
end

function Vendor:Apply()
    self:Normalize()
    self:RefreshBadges()
    Suite.pending.vendor = nil
    if not Enabled() then
        self:EndVisit()
        if self.events then self.events:UnregisterAllEvents() end
        self.settings = nil
        return
    end
    local settings = { repair = Suite.db.autoRepair, source = Suite.db.repairSource,
        junk = Suite.db.autoSellJunk, mode = Suite.db.junkMode }
    local old = self.settings
    self.settings = settings
    if self.visit and old then
        if old.repair ~= settings.repair or old.source ~= settings.source then
            self.visit.repairRequested, self.visit.repairNotice = nil, nil
        end
        if old.junk ~= settings.junk or old.mode ~= settings.mode then
            self:CancelTimer()
            self.visit.queue, self.visit.pendingSale, self.visit.nextItem = nil, nil, nil
            self.visit.saleDone, self.visit.fastSold, self.visit.saleNotice = nil, nil, nil
        end
    end
    Suite.AfterCombat("vendor", function()
        if not Enabled() then return end
        if not self.events then
            self.events = CreateFrame("Frame")
            self.events:SetScript("OnEvent", function(_, event, button)
                if event == "GLOBAL_MOUSE_DOWN" then return self:OnMouseDown(button) end
                if event == "BAG_UPDATE_DELAYED" and next(self.marks) then self:RefreshBadges() end
                if event == "MERCHANT_SHOW" then self:BeginVisit()
                elseif event == "MERCHANT_CLOSED" then
                    local journal = Suite.Leveling and Suite.Leveling.journeyRuntime
                    if self.visit or self.timer or self.eventPending or journal and journal.vendorPending then
                        if Suite.CountActivity then Suite.CountActivity("vendorCloseWork") end
                        self:EndVisit()
                    elseif Suite.CountActivity then Suite.CountActivity("vendorIdleClose") end
                elseif event == "PLAYER_ENTERING_WORLD" then self:EndVisit()
                elseif event == "PLAYER_REGEN_DISABLED" then
                    self:CancelTimer()
                else
                    if event == "ADDON_LOADED" then self:InstallPopupHook() end
                    self:Queue()
                end
            end)
        end
        self:InstallPopupHook()
        if Suite.db.autoSellJunk then
            self:InstallMarkTooltip()
            self.events:RegisterEvent("GLOBAL_MOUSE_DOWN")
        else self.events:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
        for _, event in ipairs({ "ADDON_LOADED", "MERCHANT_SHOW", "MERCHANT_CLOSED", "MERCHANT_UPDATE", "PLAYER_MONEY",
            "GUILDBANK_UPDATE_MONEY", "GUILDBANK_UPDATE_WITHDRAWMONEY",
            "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_SLOT_FLAGS_UPDATED", "PLAYER_REGEN_DISABLED",
            "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do self.events:RegisterEvent(event) end
        if self:MerchantOpen() then
            if not self.visit then self:BeginVisit() else self:Queue() end
        else self:EndVisit() end
    end)
end
