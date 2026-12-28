local _, Suite = ...
local Restock = { page = 1, selected = {} }
Suite.MerchantRestock = Restock
table.insert(Suite.modules, Restock)
local ITEM_WIDTH = 204
local function Read(v, kind) return Suite.IsReadable(v) and type(v) == kind end
local function Int(v, low, high) return Read(v, "number") and v >= low and v <= high and v % 1 == 0 end
local function Text(v) return Read(v, "string") and #v > 0 and #v <= 240 and not v:find("[%c|]") end
local function Call(fn, ...)
    if not Read(fn, "function") then return end
    local ok, value = pcall(fn, ...)
    if ok and Suite.IsReadable(value) then return value end
end
local function SafeTooltip(tip)
    return Suite.IsReadable(tip) and (type(tip) == "table" or type(tip) == "userdata") and Call(tip.IsForbidden, tip) == false
end
local function Money(value)
    if not Int(value, 0, 1000000000000) then return "Unknown" end
    return string.format("%dg %ds %dc", math.floor(value / 10000), math.floor(value / 100) % 100, math.floor(value % 100))
end
local function Key(row)
    return table.concat({ row.id, row.index, row.target, row.carried or "?", row.quantity or 0,
        row.price or "?", row.bundle or "?", row.stack or "?", row.maximum or "?", row.reason or "" }, ":")
end
function Restock:Enabled() return Suite.db and Suite.IsReadable(Suite.db.merchantRestock) and Suite.db.merchantRestock == true end
function Restock:BulkEnabled()
    return Suite.db and Read(Suite.db.merchantBulkBuy, "boolean") and Suite.db.merchantBulkBuy
end
function Restock:Ready(once)
    if (once and not self:BulkEnabled()) or (not once and not self:Enabled()) or InCombatLockdown() or not Suite.Vendor:MerchantOpen() then return false end
    local guid = Call(UnitGUID, "npc")
    return Text(guid) and guid == self.merchant and Suite.IsReadable(MerchantFrame.selectedTab) and MerchantFrame.selectedTab == 1
end
function Restock:Targets()
    local targets = {}
    local entries = Suite.SupplyChecklist.db and Suite.SupplyChecklist.db.entries
    if Read(entries, "table") then for index = 1, math.min(#entries, 32) do
        local entry = entries[index]
        if Read(entry, "table") and Int(entry.id, 1, 2147483647) and Int(entry.wanted, 1, 100000) then targets[entry.id] = entry end
    end end
    return targets
end
function Restock:CanEdit()
    return self:Enabled() and not InCombatLockdown() and not self.job and self.frame and self.frame:IsShown()
end
function Restock:SaveTarget(id, wanted)
    if not self:CanEdit() then return false end
    if not Int(wanted, 1, 100000) then
        self.increase = nil
        self.frame.status:SetText("Enter a target quantity from 1 to 100000.")
        return false
    end
    local supplies = Suite.SupplyChecklist
    local saved, message = supplies:Save(id, wanted, self)
    if not saved then self.frame.status:SetText(message); return false end
    supplies:TargetChanged(id, self)
    self.confirmRemove = nil
    self.message = "Restock target saved."
    return true
end
function Restock:ReceiveTarget()
    if not self:CanEdit() then return end
    local bundle = 1
    local id, message = Suite.SupplyChecklist:TakeCursorItem(function(index)
        -- A merchant cursor carries the offer index, not the item ID.
        if not self:Ready() then return end
        local count = Call(GetMerchantNumItems)
        if not Int(count, 1, 2000) or not Int(index, 1, count) then return end
        local info = Call(C_MerchantFrame and C_MerchantFrame.GetItemInfo, index)
        if Read(info, "table") then
            if Int(info.stackCount, 1, 100000) then bundle = info.stackCount end
        end
        return Call(GetMerchantItemID, index)
    end)
    if not id then
        if message then self.frame.status:SetText(message) end
        return
    end
    local existing = self:Targets()[id]
    if existing then
        self.message = "Already on your restock list."
    elseif not self:SaveTarget(id, bundle) then return end
    self.revealID = id
    self:Refresh()
end
function Restock:SavedRows()
    local rows = {}
    for id, entry in pairs(self:Targets()) do
        local name = Call(C_Item and C_Item.GetItemNameByID, id)
        if not Text(name) and not InCombatLockdown() and not self.requested[id] then
            self.requested[id] = true
            Call(C_Item and C_Item.RequestLoadItemDataByID, id)
        end
        rows[#rows + 1] = { id = id, name = Text(name) and name or "Item " .. id, target = entry.wanted,
            automatic = Read(entry.automatic, "boolean") and entry.automatic == true }
    end
    table.sort(rows, function(a, b) return a.name == b.name and a.id < b.id or a.name < b.name end)
    return rows
end
function Restock:RemoveTarget(id)
    if not self:CanEdit() or not self:Targets()[id] then return end
    if self.confirmRemove ~= id then
        self.confirmRemove = id
    else
        local supplies = Suite.SupplyChecklist
        if supplies:Remove(id) and supplies.frame and supplies.frame:IsShown() then supplies:Refresh() end
        self.confirmRemove, self.selected[id], self.message = nil, nil, "Restock target removed."
    end
    self:Refresh()
end
function Restock:Offer(index)
    local id = Call(GetMerchantItemID, index)
    if not Int(id, 1, 2147483647) then return end
    local info = Call(C_MerchantFrame and C_MerchantFrame.GetItemInfo, index)
    if not Read(info, "table") then return { id = id, index = index, name = "Item " .. id, reason = "Merchant data unavailable", waiting = true } end
    local row = { id = id, index = index, name = Text(info.name) and info.name or "Item " .. id }
    row.price = Int(info.price, 0, 1000000000) and info.price or nil
    row.bundle = Int(info.stackCount, 1, 100000) and info.stackCount or nil
    row.stock = Int(info.numAvailable, -1, 1000000000) and info.numAvailable or nil
    row.maximum = Call(GetMerchantItemMaxStack, index)
    if not Int(row.maximum, 1, 100000) then row.maximum = nil end
    local ok, _, _, _, _, _, _, _, stack
    if C_Item and Read(C_Item.GetItemInfo, "function") then ok, _, _, _, _, _, _, _, stack = pcall(C_Item.GetItemInfo, id) end
    row.stack = ok and Int(stack, 1, 100000) and stack or nil
    if not row.stack and (self.visitAttempts or self.frame and self.frame:IsShown()) and not InCombatLockdown() then
        self.requested = self.requested or {}
        if not self.requested[id] then self.requested[id] = true; Call(C_Item and C_Item.RequestLoadItemDataByID, id) end
    end
    if not Suite.IsReadable(info.hasExtendedCost) or info.hasExtendedCost ~= false
        or not Suite.IsReadable(info.currencyID) or info.currencyID ~= nil and info.currencyID ~= 0
        or not Suite.IsReadable(info.spellID) or info.spellID ~= nil and info.spellID ~= 0 then
        row.reason = "Currency / special cost · buy manually"
    elseif not Suite.IsReadable(info.isPurchasable) or info.isPurchasable ~= true then row.reason = "Not purchasable"
    elseif not row.price or not row.bundle or row.stock == nil or not row.maximum or not row.stack then
        row.reason, row.waiting = "Price / item data unavailable", true
    elseif row.maximum < row.bundle or row.stack < row.bundle then row.reason = "Purchase bundle unavailable · buy manually"
    elseif row.stock == 0 then row.reason = "Out of stock" end
    return row
end
-- A fresh, complete carried-bag observation, independent of recording preferences.
-- Only general empty slots and unlocked partial stacks count as safe purchase space.
function Restock:Bags(stacks, offers, purpose)
    if Suite.CountWork then Suite.CountWork(purpose or "restockDisplayScan") end
    if Suite.CountWork then Suite.CountWork("restockBagScans") end
    local maximum = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS
    local api = C_Container
    if not Int(maximum, 0, 5) or not api or not Read(api.GetContainerNumFreeSlots, "function") then return end
    local counts, partial, empty = {}, {}, 0
    for bag = 0, maximum do
        local size = Call(api.GetContainerNumSlots, bag)
        if not Int(size, 0, 200) or size == 0 and not Suite.Inventory:IsEmptyBagSlot(bag) then return end
        local free, family = 0, 0
        if size > 0 then
            local ok
            ok, free, family = pcall(api.GetContainerNumFreeSlots, bag)
            if not ok or not Int(free, 0, size) or not Int(family, 0, 2147483647) then return end
        end
        local observedFree = 0
        for slot = 1, size do
            if not Read(api.GetContainerItemInfo, "function") then return end
            local success, info = pcall(api.GetContainerItemInfo, bag, slot)
            if not success or not Suite.IsReadable(info) then return end
            if info == nil then
                if not Read(api.GetContainerItemID, "function") then return end
                local available, id = pcall(api.GetContainerItemID, bag, slot)
                if not available or not Suite.IsReadable(id) or id ~= nil then return end
                observedFree = observedFree + 1
            else
                if not Read(info, "table") or not Int(info.itemID, 1, 2147483647) or not Int(info.stackCount, 1, 100000)
                    or not Suite.IsReadable(info.isLocked) or info.isLocked ~= false then return end
                -- Validate every slot, even when only a few offers need totals.
                local stack = stacks[info.itemID]
                if stack or offers and offers[info.itemID] then
                    counts[info.itemID] = (counts[info.itemID] or 0) + info.stackCount
                elseif Suite.CountWork then Suite.CountWork("restockUnrelatedSlots") end
                if stack then partial[info.itemID] = (partial[info.itemID] or 0) + math.max(0, stack - info.stackCount) end
            end
        end
        if free ~= observedFree then return end
        if family == 0 then empty = empty + free end
    end
    return { counts = counts, partial = partial, empty = empty }
end
function Restock:Rows(purpose)
    if not self:Ready() then return {}, "Open a merchant's Buy tab outside combat." end
    local count = Call(GetMerchantNumItems)
    if not Int(count, 0, 2000) then return {}, "Merchant list unavailable.", true end
    local targets, offers, stacks, seen = self:Targets(), {}, {}, {}
    if not next(targets) then return offers end
    local waiting
    for index = 1, count do
        local id = Call(GetMerchantItemID, index)
        local offer = Int(id, 1, 2147483647) and targets[id] and self:Offer(index) or nil
        if offer and targets[offer.id] and not seen[offer.id] then
            -- Ambiguous duplicate offers stay manual, even if their prices differ.
            seen[offer.id] = offer; offers[#offers + 1] = offer
            if offer.stack then stacks[offer.id] = offer.stack end
        elseif offer and seen[offer.id] then
            seen[offer.id].reason, seen[offer.id].waiting = "Multiple merchant offers · buy manually", nil
        end
    end
    if #offers == 0 then return offers, nil, count == 0 end
    local bags = self:Bags(stacks, seen, purpose)
    for _, row in ipairs(offers) do
        local target = targets[row.id]
        row.target = target.wanted
        row.automatic = Read(target.automatic, "boolean") and target.automatic == true
        waiting = waiting or row.waiting
        row.carried = bags and (bags.counts[row.id] or 0) or nil
        row.need = row.carried and math.max(0, row.target - row.carried) or nil
        row.quantity, row.cost = 0, 0
        if not bags then row.reason = "Carried bags unavailable / busy"
        elseif not row.reason then
            local capacity = (bags.partial[row.id] or 0) + bags.empty * row.stack
            local available = row.stock == -1 and row.need or row.stock
            row.quantity = math.floor(math.min(row.need, available, capacity) / row.bundle) * row.bundle
            row.cost = row.quantity / row.bundle * row.price
            if row.need == 0 then row.reason = "Stocked"
            elseif row.quantity == 0 then
                row.reason = capacity < row.bundle and "No safe bag space"
                    or (row.need < row.bundle and "Bundles of " .. row.bundle .. " · exceeds target" or "Not enough stock for a bundle")
            elseif row.quantity < row.need then
                if capacity < row.need and capacity <= available then row.limit = "Bag space"
                elseif available < row.need then row.limit = "Vendor stock" end
            end
        end
        row.key = Key(row)
    end
    table.sort(offers, function(a, b) return a.id < b.id end)
    return offers, not bags and "Carried bags unavailable / busy. No purchases allowed." or nil, waiting or not bags, bags
end

-- Reserve general slots in display order. Partial stacks belong only to their item.
-- Keep the original offer key so changing a selection can release space for other rows.
local function AllocateSlots(rows, selected, bags)
    if not bags then return end
    local empty = bags.empty
    for _, row in ipairs(rows) do
        if selected[row.id] and not row.reason then
            local partial = bags.partial[row.id] or 0
            local capacity = partial + empty * row.stack
            if row.quantity > capacity then
                row.quantity = math.floor(capacity / row.bundle) * row.bundle
                row.cost = row.quantity / row.bundle * row.price
                row.limit = "Bag space"
            end
            empty = empty - math.ceil(math.max(0, row.quantity - partial) / row.stack)
        end
    end
end
function Restock:Stop(message)
    local job = self.job
    if job and job.pending then self.unconfirmed = job.pending end
    self.confirmClear = nil
    if self.timer then self.timer:Cancel(); self.timer = nil end
    if self.deadline then self.deadline:Cancel(); self.deadline = nil end
    if self.viewTimer then self.viewTimer:Cancel(); self.viewTimer = nil end
    self.job = nil
    if message then
        if job and job.bought > 0 then
            local entry = #job.entries == 1 and job.entries[1]
            local items = entry and #entry.name <= 48 and " × " .. entry.name or (job.bought == 1 and " item" or " items")
            message = "Bought " .. job.bought .. items .. ". " .. message
        end
        if job and job.once then Suite.Print(message) else self.message = message end
    end
    if job and job.once then self.bulkOwner = nil end
end
local function Confirmed(pending, bags, money)
    if not bags or not Int(money, 0, 1000000000000) or money > pending.money - pending.cost then return false end
    for id, expected in pairs(pending.expected) do
        if (bags.counts[id] or 0) < expected then return false end
    end
    return true
end
function Restock:ReconcileUnconfirmed(once)
    local pending = self.unconfirmed
    if not pending or not self:Ready(once) then return end
    local bags = self:Bags(pending.stacks, nil, "restockConfirmScan")
    if Confirmed(pending, bags, Call(GetMoney)) then self.unconfirmed, self.confirmClear = nil, nil end
end
function Restock:ClearUnconfirmed(once)
    if self.job or not self:Ready(once) then return end
    self:ReconcileUnconfirmed(once)
    if self.unconfirmed then
        if self.confirmClear then
            self.unconfirmed, self.confirmClear, self.selected = nil, nil, {}
            self.message = "Pending purchase cleared. Review and select items again before buying."
        else self.confirmClear = true end
    end
    if once then self:UpdateBulk() else self:Refresh() end
end
function Restock:QueueView()
    if self.viewTimer or InCombatLockdown() or not self.frame or not self.frame:IsShown() then return end
    if not C_Timer or not Read(C_Timer.NewTimer, "function") then self:Refresh(); return end
    self.viewTimer = C_Timer.NewTimer(0.1, function()
        self.viewTimer = nil
        if self.frame and self.frame:IsShown() then self:Refresh() end
    end)
end
function Restock:Schedule()
    if self.timer or not self.job then return end
    local job = self.job
    self.timer = C_Timer.NewTimer(0.2, function()
        self.timer = nil
        if self.job == job then self:Advance(); self:Refresh() end
    end)
end
function Restock:Start(automatic)
    if self.bulkOffer or self.job or self.view ~= "vendor" or not self:Ready() then return false end
    self:ReconcileUnconfirmed()
    if self.unconfirmed then self:Refresh(); return false end
    if self.viewTimer then self.viewTimer:Cancel(); self.viewTimer = nil end
    local fresh, reason, _, bags = self:Rows("restockVerifyScan")
    AllocateSlots(fresh, self.selected, bags)
    local byID = {}; for _, row in ipairs(fresh) do byID[row.id] = row end
    local entries, total, quantity = {}, 0, 0
    for _, row in ipairs(self.rows or {}) do if self.selected[row.id] then
        local current = byID[row.id]
        if not current or current.key ~= row.key or row.reason or current.quantity ~= row.quantity or automatic and not current.automatic then
            self.message = "Stock, targets or prices changed. Review and select again."; self:Refresh(); return false
        end
        -- Dispatch skips zero allocations, but the final shortage still includes them.
        entries[#entries + 1] = Suite.Copy(row)
        total, quantity = total + row.cost, quantity + row.quantity
    end end
    local money = Call(GetMoney)
    if reason or quantity == 0 or not Int(money, 0, 1000000000000) or total > money
        or not C_Timer or not Read(C_Timer.NewTimer, "function") or not Read(BuyMerchantItem, "function") then
        self.message = reason or "Check available gold and select an affordable purchase."
        self:Refresh(); return false
    end
    self.job = { window = self.frame, entries = entries, budget = total, spent = 0, bought = 0, visit = Suite.Vendor.visit,
        requests = 0, merchant = self.merchant, automatic = automatic }
    self.message = "Buying selected items · waiting for observed bag and money changes."
    self:Dispatch(); self:Refresh(); return true
end
local function PurchaseResult(entries, counts)
    local short, remaining = 0, 0
    for _, entry in ipairs(entries) do
        local need = math.max(0, entry.target - (counts[entry.id] or 0))
        if need > 0 then short, remaining = short + 1, remaining + need end
    end
    if short == 0 then return "Selected targets met." end
    if #entries > 1 then return ("Still need %d across %d %s."):format(remaining, short, short == 1 and "target" or "targets") end
    local entry = entries[1]
    local message = "Still need " .. remaining .. "."
    if remaining < entry.bundle then return message .. " Sold in bundles of " .. entry.bundle .. "." end
    if entry.limit then return message .. " Purchase limited by " .. entry.limit:lower() .. "." end
    return message
end
-- Reserve room for requests that have not appeared in the latest bag scan.
-- Matching partial stacks are private to an item, but all items share empty slots.
local function SpaceFor(entry, bags, pending)
    local empty = bags.empty
    for id, expected in pairs(pending.expected) do
        if id ~= entry.id then
            local outstanding = expected - (bags.counts[id] or 0) - (bags.partial[id] or 0)
            empty = empty - math.ceil(math.max(0, outstanding) / pending.stacks[id])
        end
    end
    local carried = bags.counts[entry.id] or 0
    local reserved = math.max(0, (pending.expected[entry.id] or carried) - carried)
    return (bags.partial[entry.id] or 0) + empty * entry.stack - reserved
end
function Restock:NextQuantity(job, entry, pending, left)
    if job.requests >= 100 then return nil, "Purchase batch limit reached. Review the remaining targets before buying again." end
    if not self:Ready(job.once) or self.merchant ~= job.merchant or not job.window:IsShown() then
        return nil, "Restocking stopped: merchant unavailable or combat."
    end
    local currentTarget
    if job.once then
        if not self:BulkOwner(entry) then return nil, "Vendor item changed. Shift-click it again." end
        currentTarget = { wanted = entry.target }
    else
        currentTarget = self:Targets()[entry.id]
    end
    local offer = self:Offer(entry.index)
    if not currentTarget or currentTarget.wanted ~= entry.target
        or job.automatic and not (Read(currentTarget.automatic, "boolean") and currentTarget.automatic == true)
        or not offer or offer.id ~= entry.id or offer.reason or offer.price ~= entry.price
        or offer.bundle ~= entry.bundle or offer.stack ~= entry.stack or offer.maximum ~= entry.maximum then
        return nil, "Restocking stopped: target, merchant item or price changed. Review again."
    end
    local bags, money = self:Bags(pending.stacks, nil, "restockAdvanceScan"), Call(GetMoney)
    if not bags or not Int(money, 0, 1000000000000) then return nil, "Restocking stopped: bags or money unavailable." end
    local carried = bags.counts[entry.id] or 0
    local expected = pending.expected[entry.id] or entry.carried
    if carried < entry.carried or carried > expected then return nil, "Carried quantity changed. Review again." end
    local stock = offer.stock == -1 and left or offer.stock
    local capacity = SpaceFor(entry, bags, pending)
    local limit = math.min(left, entry.target - expected, stock, entry.maximum, entry.stack, capacity)
    local quantity = math.floor(limit / entry.bundle) * entry.bundle
    if quantity <= 0 then return nil, "Restocking stopped: no safe space or purchasable bundle remains." end
    local cost = quantity / entry.bundle * entry.price
    if cost > money or pending.cost + cost > math.min(job.budget, pending.money) then
        return nil, "Restocking stopped: available gold or planned total reached."
    end
    return quantity, cost
end
function Restock:Dispatch()
    local job = self.job
    local pending = { stacks = {}, expected = {}, money = Call(GetMoney), cost = 0, quantity = 0 }
    if not Int(pending.money, 0, 1000000000000) then self:Stop("Restocking stopped: money unavailable."); return end
    for _, entry in ipairs(job.entries) do pending.stacks[entry.id] = entry.stack end
    for _, entry in ipairs(job.entries) do
        local left = entry.quantity
        while left > 0 and self.job == job do
            local quantity, cost = self:NextQuantity(job, entry, pending, left)
            if not quantity then
                if not job.pending then self:Stop(cost) else job.halt = cost end
                return
            end
            if not job.pending then
                job.pending = pending
                self.deadline = C_Timer.NewTimer(4, function()
                    if self.job == job then self:Stop("Purchase not confirmed. Check your bags before trying again."); self:Refresh() end
                end)
            end
            -- Record before calling the client so a synchronous interruption retains the receipt.
            pending.expected[entry.id] = (pending.expected[entry.id] or entry.carried) + quantity
            pending.quantity, pending.cost = pending.quantity + quantity, pending.cost + cost
            job.spent, job.requests = pending.cost, job.requests + 1
            left = left - quantity
            if Suite.CountActivity then Suite.CountActivity("restockPurchaseRequest") end
            local ok = pcall(BuyMerchantItem, entry.index, quantity)
            if self.job ~= job then return end
            if not ok then self:Stop("The game rejected the purchase. Restocking stopped."); return end
        end
    end
end
function Restock:Advance()
    local job = self.job
    if not job or not job.pending then return end
    if not self:Ready(job.once) or self.merchant ~= job.merchant or not job.window:IsShown() then self:Stop("Restocking stopped: merchant unavailable or combat."); return end
    local pending = job.pending
    local bags = self:Bags(pending.stacks, nil, "restockAdvanceScan")
    if not Confirmed(pending, bags, Call(GetMoney)) then return end
    job.bought, job.pending = pending.quantity, nil
    if Suite.CountActivity then Suite.CountActivity("restockConfirmed") end
    Suite.Vendor:Confirmed("restock", pending.cost, job.visit)
    if job.once then self:Stop(job.halt or "Purchase confirmed."); return end
    self:Stop(job.halt or PurchaseResult(job.entries, bags.counts))
    self.selected = {}
    if job.automatic then self:Refresh("confirm") end
end
function Restock:HideTooltip()
    local tip, row = self.tooltip, self.hovered
    self.tooltip, self.hovered = nil, nil
    if row and SafeTooltip(tip) and Call(tip.GetOwner, tip) == row and Read(tip.Hide, "function") then pcall(tip.Hide, tip) end
end
function Restock:Tooltip(button)
    self:HideTooltip()
    local tip, row = GameTooltip, button.entry
    if InCombatLockdown() or not self.frame or not self.frame:IsShown() or not button:IsShown() or not row or not SafeTooltip(tip) then return end
    for _, method in ipairs({ "SetOwner", "GetOwner", "SetItemByID", "Show", "Hide" }) do if not Read(tip[method], "function") then return end end
    self.tooltip, self.hovered = tip, button
    if not pcall(tip.SetOwner, tip, button, "ANCHOR_CURSOR") or Call(tip.GetOwner, tip) ~= button
        or not pcall(tip.SetItemByID, tip, row.id) or Call(tip.GetOwner, tip) ~= button or not pcall(tip.Show, tip) then self:HideTooltip() end
end
local function Label(parent, text, x, y, width, size)
    local label = parent:CreateFontString(nil, "OVERLAY"); Suite.Theme:PanelLabel(label, size or 11)
    label:SetPoint("TOPLEFT", x, y); label:SetWidth(width); label:SetJustifyH("LEFT"); label:SetText(text)
    return label
end
-- Only take over an actual vendor quantity picker. Chat links, Buyback,
-- special costs and native confirmations keep their original click path.
function Restock:BulkOwner(row)
    local button = self.bulkOwner
    if not button or not Suite.IsReadable(button.showNonrefundablePrompt) then return false end
    -- The native confirmation handler buys inexpensive gold-only items directly
    -- even when this flag is set. Leave unknown or special costs to Blizzard.
    if button.showNonrefundablePrompt and not (Int(button.price, 1, 1000000000)
        and button.price == row.price and Int(MERCHANT_HIGH_PRICE_COST, 1, 1000000000000)
        and button.price < MERCHANT_HIGH_PRICE_COST and Call(GetMerchantItemCostInfo, row.index) == 0) then return false end
    return Call(button.IsShown, button) == true and Call(button.GetID, button) == row.index
        and Suite.IsReadable(button.extendedCost) and not button.extendedCost
        and Call(GetMerchantItemID, row.index) == row.id
end
function Restock:BulkQuote(row, quantity)
    if not row or not self:Ready(true) or not self:BulkOwner(row) then return nil, "Shift-click the item again." end
    local offer = self:Offer(row.index)
    if not offer or offer.reason or offer.id ~= row.id or offer.price ~= row.price or offer.bundle ~= row.bundle
        or offer.maximum ~= row.maximum or offer.stack ~= row.stack then return nil, "Offer changed. Shift-click the item again." end
    if not Int(quantity, 1, 2147483647) then return nil, "Invalid purchase quantity." end
    if quantity % row.bundle ~= 0 then return nil, "Enter a multiple of " .. row.bundle .. "." end
    local perCall = math.floor(math.min(row.maximum, row.stack) / row.bundle) * row.bundle
    if quantity > perCall * 100 then return nil, "Maximum per order: " .. perCall * 100 .. "." end
    if offer.stock ~= -1 and offer.stock < quantity then return nil, "Only " .. offer.stock .. " available." end
    local cost, money = quantity / row.bundle * row.price, Call(GetMoney)
    if not Int(money, 0, 1000000000000) or cost > money then return nil, "Not enough gold or balance unavailable." end
    local bags = self:Bags({ [row.id] = row.stack }, nil, "restockVerifyScan")
    if not bags then return nil, "Bags busy or unavailable. Try again." end
    if quantity > (bags.partial[row.id] or 0) + bags.empty * row.stack then return nil, "Not enough bag space." end
    offer.carried = bags.counts[row.id] or 0
    offer.target, offer.quantity, offer.cost = offer.carried + quantity, quantity, cost
    return offer
end
-- The picker reports item units, including the multiplier for bundled offers.
-- Keep the native arrows and confirmation buttons. Only the Suite
-- owner receives the approved amount, never the merchant's single-call handler.
function Restock:CloseBulk()
    local split = StackSplitFrame
    if self.bulkOffer and split and Suite.IsReadable(split.owner) and split.owner == self.bulkProxy then
        split:Hide()
    end
    self.bulkOffer, self.bulkAccept, self.confirmClear = nil, nil, nil
    if self.bulk then self.bulk.input:ClearFocus(); self.bulk.input:Hide(); self.bulk:Hide() end
end
-- Keep the vendor price compact even when the picker only costs a few copper.
local function BulkPrice(copper)
    if copper == 0 then return "Free" end
    local parts = {}
    local function Coin(value, texture, suffix)
        if value == 0 then return end
        local icon = Read(texture, "string") and Call(string.format, texture, value, 12, 12)
        parts[#parts + 1] = Read(icon, "string") and icon or (value .. suffix)
    end
    Coin(math.floor(copper / 10000), GOLD_AMOUNT_TEXTURE, "g")
    Coin(math.floor(copper / 100) % 100, SILVER_AMOUNT_TEXTURE, "s")
    Coin(math.floor(copper % 100), COPPER_AMOUNT_TEXTURE, "c")
    return table.concat(parts, "  ")
end
local function ShowBulkPrice(frame, caption, amount)
    frame.caption:SetText(caption)
    frame.total:SetText(BulkPrice(amount))
    local width = Call(frame.total.GetUnboundedStringWidth, frame.total)
    local label = Call(frame.caption.GetUnboundedStringWidth, frame.caption)
    local stacked = not width or not label or width + label + 10 > 130
    local panelWidth = math.max(152, math.ceil(width or 0) + 22)
    frame:SetSize(panelWidth, stacked and 46 or 28)
    frame.total:SetWidth(panelWidth - 22)
    frame.caption:SetWidth(panelWidth - 22)
    frame.caption:Show()
    frame.caption:SetJustifyH(stacked and "CENTER" or "LEFT")
    frame.total:SetJustifyH(stacked and "CENTER" or "RIGHT")
    frame.total:ClearAllPoints()
    frame.total:SetPoint("TOPRIGHT", -11, stacked and -23 or -5)
end
function Restock:UpdateBulk()
    local row, split = self.bulkOffer, StackSplitFrame
    if not row or self.job then return end
    if not Suite.IsReadable(split.owner) or split.owner ~= self.bulkProxy then self:CloseBulk(); return end
    local frame = self.bulk
    local quantity = split.split
    if not self.bulkInvalid and Int(quantity, 1, 2147483647) and quantity % row.bundle == 0 then
        local stacks = math.floor(quantity / row.bundle)
        if tonumber(frame.input:GetText()) ~= stacks then frame.input:SetText(tostring(stacks)) end
    end
    frame.clear:SetShown(self.unconfirmed ~= nil)
    local notice
    local perCall = math.floor(math.min(row.maximum, row.stack) / row.bundle) * row.bundle
    if self.unconfirmed then
        notice = "Check bags and gold before clearing."
        frame.clear:SetText(self.confirmClear and "Confirm clear" or "Clear pending")
    elseif self.bulkInvalid or not Int(quantity, 1, 2147483647) or quantity % row.bundle ~= 0 then
        notice = "Enter whole stacks."
    elseif quantity > perCall * 100 then
        notice = "Order limit: " .. perCall * 100 .. " items"
    end
    if notice then
        frame.caption:Hide()
        frame.total:SetText(notice)
        frame.total:ClearAllPoints()
        frame.total:SetPoint("TOP", 0, -7)
        frame.total:SetJustifyH("CENTER")
        local width = math.max(152, math.ceil(Call(frame.total.GetUnboundedStringWidth, frame.total) or 228) + 22)
        frame:SetSize(self.unconfirmed and math.max(164, width) or width, self.unconfirmed and 64 or 30)
        frame.total:SetWidth(width - 22)
        return
    end
    local stacks = math.floor(quantity / row.bundle)
    local caption = row.bundle == 1 and "Cost" or (stacks == 1 and "1 stack" or stacks .. " stacks")
    ShowBulkPrice(frame, caption, stacks * row.price)
end
function Restock:BuyOnce(quantity)
    -- Blizzard hides the picker just before calling its owner's SplitStack.
    local row = self.bulkAccept
    self.bulkAccept = nil
    if self.job or not row or not self:Ready(true) then return end
    if self.unconfirmed then Suite.Print("Previous purchase unconfirmed. Check bags and gold before clearing."); return end
    local entry, reason = self:BulkQuote(row, quantity)
    if not entry then Suite.Print(reason); return end
    self.job = { once = true, window = MerchantFrame, entries = { entry }, budget = entry.cost, spent = 0,
        bought = 0, requests = 0, merchant = self.merchant, visit = Suite.Vendor.visit }
    self:Dispatch()
end
function Restock:PrepareBulk(split)
    if self.bulkProxy then return end
    local proxy = CreateFrame("Frame", nil, UIParent)
    self.bulkProxy = proxy
    proxy.SplitStack = function(_, quantity) self:BuyOnce(quantity) end
    local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    self.bulk = frame
    frame:Hide(); frame:SetFrameStrata("DIALOG"); frame:SetClampedToScreen(true)
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    frame:SetBackdropColor(0.055, 0.05, 0.045, 0.97)
    frame:SetBackdropBorderColor(0.50, 0.40, 0.24, 0.92)
    frame.caption = Label(frame, "", 11, -6, 130, 11)
    frame.caption:SetTextColor(1, 0.82, 0.46)
    frame.total = Label(frame, "", 0, 0, 130, 12)
    frame.total:SetWordWrap(false)
    frame.clear = Suite.Theme:ActionButton(frame, "Clear pending", 142, 24, function()
        if self.bulkOffer and self.unconfirmed then self:ClearUnconfirmed(true) end
    end)
    frame.clear:SetPoint("BOTTOM", 0, 7)
    -- StackSplitText is a FontString. Give just this merchant split a real
    -- keyboard focus target, independent of the frame's OnChar delivery.
    local input = CreateFrame("EditBox", nil, UIParent)
    frame.input = input
    input:Hide(); input:SetAutoFocus(false); input:SetNumeric(true)
    input:SetFrameStrata("DIALOG"); input:SetSize(104, 19)
    input:SetJustifyH("CENTER"); Suite.Theme:Font(input, 13)
    local background = input:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(input); background:SetColorTexture(0.025, 0.025, 0.025, 1)
    input:SetScript("OnTextChanged", function(box, user)
        local row = self.bulkOffer
        if not user or not row or self.job or not Suite.IsReadable(split.owner) or split.owner ~= proxy then return end
        local text = box:GetText()
        local stacks = Read(text, "string") and tonumber(text)
        self.bulkInvalid = not Int(stacks, 1, math.floor(2147483647 / row.bundle))
        if self.bulkInvalid then self:UpdateBulk(); return end
        split.split = stacks * row.bundle
        split:UpdateStackText()
        if split.LeftButton then split.LeftButton:SetEnabled(stacks > 1) end
        if split.RightButton then split.RightButton:SetEnabled(split.split < split.maxStack) end
    end)
    input:SetScript("OnEscapePressed", function() self:CloseBulk() end)
    input:SetScript("OnEnterPressed", function()
        if self.bulkInvalid or not self.bulkOffer or not Suite.IsReadable(split.owner) or split.owner ~= proxy then return end
        local quantity = split.split
        split:Hide()
        self:BuyOnce(quantity)
    end)
    hooksecurefunc(split, "UpdateStackText", function()
        if self.bulkOffer then self.bulkInvalid = nil; self:UpdateBulk() end
    end)
    split:HookScript("OnHide", function()
        local row = self.bulkOffer
        if not row then return end
        self.bulkOffer, self.confirmClear = nil, nil
        input:ClearFocus(); input:Hide(); frame:Hide()
        if not self.bulkInvalid and Suite.IsReadable(split.owner) and split.owner == proxy then
            self.bulkAccept = row
            C_Timer.NewTimer(0, function() if self.bulkAccept == row then self.bulkAccept = nil end end)
        end
    end)
end
function Restock:OpenBulk(button)
    if not self:BulkEnabled() or not self:Ready(true) or not Suite.IsReadable(button) or not button then return end
    local split = StackSplitFrame
    if not split or Call(split.IsShown, split) ~= true or not Suite.IsReadable(split.owner) or split.owner ~= button
        or Call(split.IsForbidden, split) ~= false or Call(split.IsProtected, split) ~= false
        or not Read(split.OpenStackSplitFrame, "function") or not Read(split.UpdateStackText, "function")
        or not Read(split.HookScript, "function") or not Read(split.Hide, "function") or not Read(BuyMerchantItem, "function")
        or not C_Timer or not Read(C_Timer.NewTimer, "function") then return end
    local index = Call(button.GetID, button)
    local row = Int(index, 1, 2000) and self:Offer(index)
    if not row or row.reason or row.maximum <= 1 or row.stack <= 1
        or not Int(MERCHANT_HIGH_PRICE_COST, 1, 1000000000000) or row.price >= MERCHANT_HIGH_PRICE_COST then return end
    if self.job then split:Hide(); Suite.Print("Wait for the current purchase to finish."); return end
    self.bulkOwner = button
    if not self:BulkOwner(row) then self.bulkOwner = nil; return end
    self:PrepareBulk(split)
    self:CancelVisit()
    if self.frame and self.frame:IsShown() then self.frame:Hide() end
    self:ReconcileUnconfirmed(true)
    self.bulkOffer, self.bulkAccept, self.confirmClear, self.bulkInvalid = row, nil, nil, nil
    local proxy = self.bulkProxy
    proxy:ClearAllPoints(); proxy:SetAllPoints(button)
    -- Keep native integer formatting in range, independently of the order limit.
    local maximum = math.floor(2147483647 / row.bundle) * row.bundle
    split:OpenStackSplitFrame(maximum, proxy, "BOTTOMLEFT", "TOPLEFT", row.bundle)
    self.bulk:ClearAllPoints()
    self.bulk:SetPoint("TOP", split, "BOTTOM", 0, 9)
    self:UpdateBulk()
    self.bulk:Show()
    local input = self.bulk.input
    input:ClearAllPoints()
    input:SetPoint("CENTER", split, "CENTER", 4, row.bundle > 1 and 30 or 18)
    input:Show(); input:SetFocus(); input:HighlightText()
end
function Restock:InstallBulkHook()
    if self.bulkHook or not Read(hooksecurefunc, "function") then return end
    local split = StackSplitFrame
    if not split or not Read(split.OpenStackSplitFrame, "function") then return end
    -- Observe the actual picker opening instead of rechecking the Shift key
    -- after the merchant's modified-click handler has returned.
    hooksecurefunc(split, "OpenStackSplitFrame", function(_, _, owner)
        if not self:BulkEnabled() or not Suite.IsReadable(owner) or not owner or owner == self.bulkProxy then return end
        if self.bulkOffer then self:CloseBulk() end
        for slot = 1, 20 do
            if owner == _G["MerchantItem" .. slot .. "ItemButton"] then
                self:OpenBulk(owner)
                return
            end
        end
    end)
    self.bulkHook = true
end
function Restock:Refresh(selection, review)
    self:HideTooltip()
    if not self.frame or not self.frame:IsShown() then return end
    if InCombatLockdown() then self:Stop("Paused in combat. Review again afterward.") end
    self:ReconcileUnconfirmed()
    local frame = self.frame
    local editing, ready, vendor = self:CanEdit(), self:Ready(), self.view == "vendor"
    if not editing then self.confirmRemove, self.increase = nil, nil end
    frame.dropTarget:SetEnabled(editing)
    Suite.Theme:StyleAction(frame.listTab, nil, not vendor)
    Suite.Theme:StyleAction(frame.vendorTab, nil, vendor)
    frame.listTab:SetEnabled(editing and vendor)
    frame.vendorTab:SetEnabled(editing and ready and not vendor)
    for _, control in ipairs(frame.vendorControls) do control:SetShown(vendor) end
    local old = {}; for _, row in ipairs(self.rows or {}) do old[row.id] = row.key end
    local reason, waiting, available, bags
    if vendor and ready and review and not self.job and not self.unconfirmed then
        self.rows, bags = review.rows, review.bags
        if Suite.CountWork then Suite.CountWork("restockDisplayReuse") end
    elseif vendor then self.rows, reason, waiting, bags = self:Rows()
    else self.rows = {} end
    if selection then self.selected = {} end
    for _, row in ipairs(self.rows) do
        if selection then
            self.selected[row.id] = not row.reason and row.quantity > 0
                and (selection == "all" or row.automatic == (selection == "automatic")) or nil
        elseif not self.job and row.key ~= old[row.id] then self.selected[row.id] = nil end
        if not row.reason and row.quantity > 0 and not self.selected[row.id] then available = true end
    end
    AllocateSlots(self.rows, self.selected, bags)
    local rows = vendor and self.rows or self:SavedRows()
    frame.empty:SetShown(#rows == 0)
    if #rows == 0 then
        frame.empty:SetText(reason or waiting and "Waiting for merchant offers…"
            or vendor and next(self:Targets()) and "No matching offers. Check your targets on the Saved list."
            or ready and "No targets yet. Drag a shop or bag item to the drop area above."
            or "No targets yet. Drag a bag item to the drop area above to get started.")
    end
    if self.revealID then
        for index, row in ipairs(rows) do
            if row.id == self.revealID then self.page = math.ceil(index / 8); break end
        end
        self.revealID = nil
    end
    self.page = math.max(1, math.min(self.page, math.max(1, math.ceil(#rows / 8))))
    local total, quantity = 0, 0
    for _, row in ipairs(self.rows) do if self.selected[row.id] and not row.reason then total, quantity = total + row.cost, quantity + row.quantity end end
    for index, button in ipairs(self.frame.rows) do
        local row = rows[index + (self.page - 1) * 8]
        if not row or not button.entry or button.entry.id ~= row.id or not editing then button.target:ClearFocus() end
        button.entry = row; button:SetShown(row ~= nil)
        button:SetEnabled(row ~= nil and editing)
        button.target:SetEnabled(row ~= nil and editing)
        button.automatic:SetShown(row ~= nil)
        button.automatic:SetEnabled(row ~= nil and editing)
        button.remove:SetShown(row ~= nil)
        button.remove:SetEnabled(row ~= nil and editing)
        button.remove:SetPending(row ~= nil and self.confirmRemove == row.id)
        button.carried:SetShown(vendor); button.need:SetShown(vendor)
        button.buy:SetShown(vendor); button.cost:SetShown(vendor); button.note:SetShown(vendor)
        if row then
            button.automatic:SetChecked(row.automatic)
            button.automatic.label:SetText(row.automatic and "On" or "Off")
            Suite.Items:SetListIcon(button.icon, row.id)
            local mark = vendor and not row.reason and (self.selected[row.id] and "[x] " or "[ ] ") or ""
            button.name:SetText(mark .. row.name)
            if not Call(button.target.HasFocus, button.target) then button.target:SetText(tostring(row.target)) end
        end
        if row and vendor then
            button.carried:SetText(row.carried or "?")
            button.need:SetText(row.need or "?")
            button.buy:SetText(row.quantity); button.cost:SetText(row.reason and "—" or Money(row.cost))
            local note = row.reason
            if not note then
                note = row.limit or (row.bundle > 1 and "Bundles of " .. row.bundle or Money(row.price) .. " each")
                if row.quantity < row.need then note = note .. " · " .. (row.need - row.quantity) .. " still needed" end
            end
            button.note:SetText(note)
        end
    end
    local money = Call(GetMoney)
    local removeHint = self.increase and self.increase.prompt
        or self.confirmRemove and "Click the trash icon again to remove the restock target."
    self.frame.total:SetText(self.job and ("Reviewed budget: " .. Money(self.job.budget) .. " · Requested: " .. Money(self.job.spent) .. " · Available: " .. Money(money))
        or "Selected: " .. quantity .. " items · " .. Money(total) .. "    Available: " .. Money(money))
    self.frame.buy:SetText(quantity > 0 and ("Buy " .. quantity .. (quantity == 1 and " item" or " items")) or "Buy selected")
    self.frame.buy:SetEnabled(editing and vendor and ready and not self.unconfirmed and quantity > 0 and Int(money, 0, 1000000000000) and total <= money)
    self.frame.clearPending:SetShown(vendor and self.unconfirmed ~= nil)
    self.frame.clearPending:SetEnabled(vendor and self.unconfirmed ~= nil and ready)
    self.frame.clearPending:SetText(self.confirmClear and "Confirm clear" or "Clear pending purchase")
    self.frame.stop:SetEnabled(self.job ~= nil)
    self.frame.select:SetEnabled(editing and vendor and ready and available == true)
    self.frame.previous:SetEnabled(not self.job and not InCombatLockdown() and self.page > 1)
    self.frame.next:SetEnabled(not self.job and not InCombatLockdown() and self.page * 8 < #rows)
    self.frame.page:SetText(self.page .. " / " .. math.max(1, math.ceil(#rows / 8)))
    if not vendor then
        frame.status:SetText(InCombatLockdown() and "Editing pauses in combat."
            or removeHint or self.message or (#rows == 0 and (ready and "Open Vendor offers to review this shop." or "Visit a merchant to review available offers.")
                or "Press Enter to save a quantity. Automatic Purchase applies on future vendor visits."))
        return
    end
    self.frame.status:SetText(removeHint
        or (self.confirmClear and "Check bags and gold first. Clearing a purchase that is still pending can lead to a duplicate.")
        or (self.unconfirmed and "Previous purchase unconfirmed. Wait for bag and gold updates, or check them before clearing.")
        or reason
        or (not self.job and quantity > 0 and Int(money, 0, 1000000000000) and total > money and "Not enough gold for the selected items.")
        or self.message
        or (quantity > 0 and "Review the selected quantities and cost before buying.")
        or (available and "Click an item to select it, or choose Select available.")
        or (waiting and "Waiting for merchant offers…")
        or (#self.rows > 0 and "No items are ready to buy. Check the details under each item.")
        or (next(self:Targets()) and "Your targets stay saved when you switch merchants.")
        or "Drop an item above to add a restock target.")
end
function Restock:Open(owner, selection, review)
    if not self:Enabled() then
        local settings = Suite.GUI:NavigationPreviewEnabled() and "Supplies → Restock" or "/wfs supplies"
        Suite.Print("Enable Merchant restocking in " .. settings .. " first.")
        return
    end
    if InCombatLockdown() then Suite.Print("Open Restock outside combat."); return end
    if self.bulkOffer or self.job and self.job.once then return end
    self:CancelVisit()
    self:Stop()
    if not self.frame then
        local frame = CreateFrame("Frame", "WoWForeverSuiteRestock", UIParent, "BackdropTemplate"); self.frame = frame
        frame:SetSize(740, 520); frame:SetPoint("CENTER", UIParent, "CENTER"); frame:SetFrameStrata("DIALOG"); frame:SetClampedToScreen(true)
        Suite.Theme:Panel(frame)
        if UISpecialFrames then table.insert(UISpecialFrames, "WoWForeverSuiteRestock") end
        local header = Suite.WindowDragHeader(frame, 40, 40)
        Label(header, "Restock", 16, -14, 650, 17)
        Suite.BindWindowDrag(frame, header)
        local close = Suite.Theme:IconButton(frame, "Close restocking", function() frame:Hide() end)
        close:SetPoint("TOPRIGHT", -8, -8); close:SetSize(24, 24)
        local function Button(text, x, y, width, callback)
            local button = Suite.Theme:ActionButton(frame, text, width, 26, function() if not InCombatLockdown() then callback() end end)
            button:SetPoint("TOPLEFT", x, y); return button
        end
        local function View(view)
            if not self:CanEdit() or view == "vendor" and not self:Ready() then return end
            self.view, self.page, self.message, self.confirmRemove = view, 1, nil, nil
            self:Refresh()
        end
        frame.listTab = Button("Saved list", 16, -47, 108, function() View("list") end)
        frame.vendorTab = Button("Vendor offers", 132, -47, 128, function() View("vendor") end)
        frame.empty = Label(frame, "", 30, -152, 680, 13)
        frame.empty:SetJustifyH("CENTER")
        frame.dropTarget = Button("Drop an item to add it", 426, -47, 298, function() self:ReceiveTarget() end)
        frame.dropTarget:SetScript("OnReceiveDrag", function() self:ReceiveTarget() end)
        frame.vendorControls = {}
        for _, column in ipairs({ { "ITEM", 54, ITEM_WIDTH }, { "CARRIED", 292, 55 }, { "TARGET", 355, 60 },
            { "NEED", 425, 50 }, { "BUY", 485, 50 }, { "COST", 545, 81 } }) do
            local label = Label(frame, column[1], column[2], -90, column[3], 10)
            if column[2] > 54 then label:SetJustifyH("RIGHT") end
            if column[1] ~= "ITEM" and column[1] ~= "TARGET" then table.insert(frame.vendorControls, label) end
        end
        local automatic = Label(frame, "Automatic\nPurchase", 638, -80, 82, 10)
        automatic:SetHeight(28); automatic:SetJustifyH("CENTER")
        frame.rows = {}
        for index = 1, 8 do
            local button
            button = Button("", 16, -109 - (index - 1) * 36, 708, function()
                local row = button.entry
                if row and Suite.Items:ModifiedClick(row.id, "LeftButton") then return end
                if row and self.view == "vendor" and not row.reason and not self.job then
                    self.selected[row.id] = not self.selected[row.id]; self.message = nil; self:Refresh()
                end
            end)
            button:SetHeight(34); button.label:Hide()
            if Read(button.SetMotionScriptsWhileDisabled, "function") then button:SetMotionScriptsWhileDisabled(true) end
            button.icon = Suite.Items:CreateListIcon(button, 26, 2, -4)
            button.name = Label(button, "", 38, -3, ITEM_WIDTH, 12)
            button.name:SetWordWrap(false); button.name:SetHeight(16)
            button.carried = Label(button, "", 276, -4, 55)
            local target = CreateFrame("EditBox", nil, button, "BackdropTemplate")
            Suite.Theme:Field(target); target:SetTextInsets(4, 4, 0, 0); Suite.Theme:Font(target, 11)
            target:SetPoint("TOPLEFT", 339, -5); target:SetSize(60, 22)
            target:SetAutoFocus(false); target:SetMaxLetters(6); target:SetNumeric(true)
            target:SetScript("OnEnterPressed", function(box)
                local row, value = button.entry, box:GetText()
                if row and self:SaveTarget(row.id, Text(value) and tonumber(value)) then
                    box:ClearFocus(); self:Refresh()
                end
            end)
            target:SetScript("OnEscapePressed", function(box) box:ClearFocus() end)
            local function CancelIncrease()
                if self.increase and button.entry and self.increase.entry.id == button.entry.id then
                    self.increase = nil
                    frame.status:SetText("Automatic purchase change canceled.")
                end
            end
            target:SetScript("OnTextChanged", function(_, user) if user then CancelIncrease() end end)
            target:SetScript("OnEditFocusLost", function(box)
                CancelIncrease()
                if button.entry then box:SetText(tostring(button.entry.target)) end
            end)
            button.target = target
            button.need = Label(button, "", 409, -4, 50)
            button.buy = Label(button, "", 469, -4, 50); button.buy:SetTextColor(1, 0.64, 0.4)
            button.cost = Label(button, "", 529, -4, 81)
            for _, label in ipairs({ button.carried, button.target, button.need, button.buy, button.cost }) do label:SetJustifyH("RIGHT") end
            button.note = Label(button, "", 38, -21, ITEM_WIDTH, 10)
            button.note:SetHeight(12); button.note:SetWordWrap(false); button.note:SetTextColor(0.6, 0.72, 0.76)
            button.remove = Suite.Theme:RemoveButton(button, "Remove restock target", function()
                if button:IsShown() and button.entry then self:RemoveTarget(button.entry.id) end
            end)
            button.remove:SetPoint("TOPLEFT", 246, -5)
            local automatic = Suite.Theme:CheckButton(button)
            automatic:SetPoint("RIGHT", -49, 0)
            automatic.label = Label(automatic, "", 29, -6, 30, 11)
            if automatic.SetHitRectInsets then automatic:SetHitRectInsets(0, -35, 0, 0) end
            automatic:RegisterForClicks("LeftButtonUp")
            automatic:SetScript("OnClick", function(check)
                local row = button.entry
                if not row or not self:CanEdit() then return end
                local target = self:Targets()[row.id]
                if not target then return end
                if not Suite.SupplyChecklist:SetAutomatic(row.id, Call(check.GetChecked, check), self) then return end
                self.message = target.automatic and "This item will be purchased automatically on future visits."
                    or "This item now requires confirmation."
                self:Refresh()
            end)
            button.automatic = automatic
            button:HookScript("OnEnter", function() self:Tooltip(button) end)
            button:HookScript("OnLeave", function() if self.hovered == button then self:HideTooltip() end end)
            button:HookScript("OnHide", function() if self.hovered == button then self:HideTooltip() end end)
            frame.rows[index] = button
        end
        frame.previous = Button("Previous", 16, -404, 90, function() self.page = self.page - 1; self.confirmRemove = nil; self:Refresh() end)
        frame.next = Button("Next", 114, -404, 90, function() self.page = self.page + 1; self.confirmRemove = nil; self:Refresh() end)
        frame.page = Label(frame, "", 220, -412, 80)
        frame.total = Label(frame, "", 16, -438, 704, 12)
        frame.buy = Button("Buy selected", 16, -455, 144, function() self:Start() end)
        frame.stop = Button("Stop", 168, -455, 80, function() self:Stop("Stopped future purchases. An in-flight purchase may still finish."); self:Refresh() end)
        Suite.Theme:StyleAction(frame.buy, "primary")
        Suite.Theme:StyleAction(frame.stop, "danger")
        frame.select = Button("Select available", 256, -455, 154, function()
            self.message = nil
            self:Refresh("all")
        end)
        frame.clearPending = Button("Clear pending purchase", 418, -455, 200, function() self:ClearUnconfirmed() end)
        local skip = Button("Skip", 626, -455, 98, function() frame:Hide() end)
        for _, control in ipairs({ frame.total, frame.buy, frame.stop, frame.select, skip }) do
            table.insert(frame.vendorControls, control)
        end
        frame.status = Label(frame, "", 16, -490, 704, 10); frame.status:SetHeight(25)
        frame:SetScript("OnHide", function()
            self:HideTooltip(); self:Stop(); self.confirmRemove, self.increase = nil, nil
            for _, row in ipairs(frame.rows) do row.target:ClearFocus() end
            if self.launcher and not InCombatLockdown() then self.launcher:SetText("Show Restock") end
        end)
        frame:Hide()
    end
    self.selected, self.rows, self.page, self.message, self.requested = {}, {}, 1, nil, {}
    self.confirmRemove, self.increase = nil, nil
    local ready = self:Ready()
    self.view = ready and "vendor" or "list"
    local placed = ready and Suite.PlaceWindow(self.frame, MerchantFrame, true)
    if not placed and owner and owner ~= MerchantFrame then placed = Suite.PlaceWindow(self.frame, owner) end
    if not ready and not placed and self.openedAtVendor and not self.frame.suiteManualPosition and not self.frame.suiteDragging then
        self.frame:ClearAllPoints()
        self.frame:SetPoint("CENTER", UIParent, "CENTER")
    end
    self.openedAtVendor = ready
    Suite.ShowToolWindow(self.frame); self:Refresh(selection, review)
    if ready then self:Launcher() end
    return true
end
function Restock:Launcher()
    if InCombatLockdown() then return end
    if not self:Ready() then if self.launcher then self.launcher:Hide() end; return end
    if not self.launcher then
        self.launcher = Suite.Theme:ActionButton(MerchantFrame, "Show Restock", 104, 22, function()
            if InCombatLockdown() then return end
            if self.frame and self.frame:IsShown() then self.frame:Hide()
            elseif self:Ready() then self:Open(MerchantFrame) end
        end)
        self.launcher:SetPoint("TOPRIGHT", MerchantFrame, "BOTTOMRIGHT", -14, -4)
    end
    self.launcher:SetText(self.frame and self.frame:IsShown() and "Hide Restock" or "Show Restock")
    self.launcher:Show()
end
function Restock:CancelVisit()
    self.visitAttempts, self.vendorWaits = nil, nil
    if self.launchTimer then self.launchTimer:Cancel(); self.launchTimer = nil end
end
function Restock:QueueVisit()
    self.launchTimer = C_Timer.NewTimer(0.25, function()
        self.launchTimer = nil
        if self.visitAttempts then self:ReviewVisit() end
    end)
end
function Restock:ReviewVisit()
    if not self:Enabled() or InCombatLockdown() then self:CancelVisit(); return end
    if not self.merchant and Suite.Vendor:MerchantOpen() then
        local guid = Call(UnitGUID, "npc")
        self.merchant = Text(guid) and guid or nil
    end
    local ready = self:Ready()
    if ready then self:Launcher() end
    local vendor = Suite.Vendor
    local busy = vendor.working or vendor.timer
    local canRetry = C_Timer and Read(C_Timer.NewTimer, "function")
    -- Selling can free slots and change funds. Allow up to 30 seconds for
    -- vendor actions and sale confirmations, separate from item-data retries.
    if ready and busy and canRetry and (self.vendorWaits or 0) < 120 then
        for _, target in pairs(self:Targets()) do
            if Read(target.automatic, "boolean") and target.automatic then
                self.vendorWaits = (self.vendorWaits or 0) + 1
                self:QueueVisit()
                return
            end
        end
    end
    local rows, _, waiting, bags = self:Rows()
    local automatic, missing
    for _, row in ipairs(rows) do
        if row.carried == nil or row.carried < row.target then missing = true end
        if row.automatic and not row.reason and row.quantity > 0 then automatic = true end
    end
    if (not ready or waiting) and self.visitAttempts < 8 and canRetry and (self.vendorWaits or 0) < 120 then
        self.visitAttempts = self.visitAttempts + 1
        self:QueueVisit()
        return
    end
    self:CancelVisit()
    if not ready or not missing then return end
    self:ReconcileUnconfirmed()
    -- Only the synchronous initial display may borrow this visit's complete scan.
    local review = bags and not waiting and not self.unconfirmed and { rows = rows, bags = bags }
    if automatic and not busy and not (vendor.visit and vendor.visit.failed) and not waiting and not self.unconfirmed then
        if self:Open(MerchantFrame, "automatic", review) and not self:Start(true) then self:Refresh("all") end
    else
        self:Open(MerchantFrame, "all", review)
    end
end
function Restock:OnEvent(event, id)
    if self.bulkOffer then
        if event == "MERCHANT_CLOSED" or event == "PLAYER_REGEN_DISABLED" or event == "MERCHANT_SHOW"
            or not self:Ready(true) or not self:BulkOwner(self.bulkOffer) then self:CloseBulk()
        elseif event == "MERCHANT_UPDATE" and not self.job then self:UpdateBulk() end
    end
    if event == "ITEM_DATA_LOAD_RESULT" then
        local needed = self.job or self.frame and self.frame:IsShown()
            and (not Int(id, 1, 2147483647) or self.requested and self.requested[id])
        if Suite.CountItemLoad then Suite.CountItemLoad("Restock", needed) end
        if not needed then return end
    end
    if event == "MERCHANT_SHOW" then
        self.closedHandled = nil
        if self:BulkEnabled() and not InCombatLockdown() then self:InstallBulkHook() end
        local guid = Call(UnitGUID, "npc")
        if self.visitOpen and Text(guid) and self.merchant == guid then return end
        self:CancelVisit()
        if self.frame and self.openedAtVendor then self.frame:Hide() end
        self:Stop()
        self.visitOpen, self.merchant, self.requested = true, Text(guid) and guid or nil, {}
        if not self:Enabled() then return end
        self.visitAttempts = 1
        -- Let the native panel lay out and the initial vendor tasks run first.
        if C_Timer and Read(C_Timer.NewTimer, "function") then self:QueueVisit() else self:ReviewVisit() end
    elseif event == "MERCHANT_CLOSED" then
        if self.closedHandled and not (self.visitOpen or self.job or self.launchTimer or self.viewTimer
            or self.frame and self.frame:IsShown() or self.launcher and self.launcher:IsShown()) then
            if Suite.CountActivity then Suite.CountActivity("restockDuplicateClose") end
            return
        end
        self.closedHandled = true
        if Suite.CountActivity then Suite.CountActivity("restockCloseWork") end
        self:CancelVisit()
        self:Stop(); self.visitOpen, self.merchant, self.requested = nil, nil, {}; self:HideTooltip()
        if self.frame and self.openedAtVendor then self.frame:Hide()
        elseif self.frame and self.frame:IsShown() then self:Refresh() end
        if self.launcher then self.launcher:Hide() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        self:CancelVisit()
        self:Stop("Restocking stopped in combat."); self:Refresh()
    elseif event == "UI_ERROR_MESSAGE" then
        if self.job then self:Stop("The game reported an error. Restocking stopped; check bags and merchant stock."); self:Refresh() end
    elseif self.job then self:Schedule()
    elseif self.frame and self.frame:IsShown() then self:QueueView() end
    if event == "PLAYER_REGEN_ENABLED" or event == "MERCHANT_UPDATE" then self:Launcher() end
end
function Restock:Apply()
    if not self:BulkEnabled() then
        if self.bulkOffer then self:CloseBulk() end
        if self.job and self.job.once then self:Stop() end
    end
    if not self:Enabled() then
        Suite.pending.merchantRestock = nil
        self:CancelVisit()
        self.visitOpen = nil
        if not self.job or not self.job.once then self:Stop() end
        self:HideTooltip()
        if self.events then self.events:UnregisterAllEvents() end
        if self.frame then self.frame:Hide() end
        if self.launcher then self.launcher:Hide() end
        if not self:BulkEnabled() then return end
    end
    Suite.AfterCombat("merchantRestock", function()
        if not self:Enabled() and not self:BulkEnabled() then return end
        if self:BulkEnabled() then self:InstallBulkHook() end
        if not self.events then
            self.events = CreateFrame("Frame"); self.events:SetScript("OnEvent", function(_, event, id) self:OnEvent(event, id) end)
        end
        self.events:UnregisterAllEvents()
        for _, event in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "MERCHANT_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "ITEM_DATA_LOAD_RESULT", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UI_ERROR_MESSAGE" }) do self.events:RegisterEvent(event) end
        local guid = Call(UnitGUID, "npc"); self.merchant = Suite.Vendor:MerchantOpen() and Text(guid) and guid or nil
        self:Launcher()
    end)
end
