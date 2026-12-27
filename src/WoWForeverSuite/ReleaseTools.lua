local _, Suite = ...
local Supplies, Expiry = { page = 1 }, {}
Suite.SupplyChecklist, Suite.MailExpiry = Supplies, Expiry
table.insert(Suite.modules, Supplies)
table.insert(Suite.modules, Expiry)
local ROW_STEP = 44
local MAIL_WIDTH, MAIL_ROW_TOP, MAIL_ROW_STEP, MAIL_FOOTER, MAIL_COUNT_WIDTH = 440, 93, 40, 76, 68
local MAIL_LIST_WIDTH = MAIL_WIDTH - 48 -- 14 units of padding on each side and 20 for the scrollbar
local MAIL_COUNT_X = MAIL_LIST_WIDTH - MAIL_COUNT_WIDTH - 8
local function Read(v, kind) return Suite.IsReadable(v) and type(v) == kind end
local function Number(v, low, high) return Read(v, "number") and v >= low and v <= high and v == v end
local function Integer(v, low, high) return Number(v, low, high) and v % 1 == 0 end
local function Text(v, limit) return Read(v, "string") and #v > 0 and #v <= limit and not v:find("[%c|]") end
local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and Suite.IsReadable(value) then return value end
end
local function Label(parent, x, y, width, size)
    local label = parent:CreateFontString(nil, "OVERLAY")
    Suite.Theme:PanelLabel(label, size); label:SetPoint("TOPLEFT", x, y)
    label:SetWidth(width); label:SetJustifyH("LEFT"); return label
end
local function Button(parent, text, x, y, width, callback)
    local button = Suite.Theme:ActionButton(parent, text, width, 26, function() if not InCombatLockdown() then callback() end end)
    button:SetPoint("TOPLEFT", x, y)

    return button
end
local function Window(owner, name, title, width, height)
    local frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate"); Suite.Theme:Panel(frame)
    frame:SetSize(width, height)
    frame:SetPoint("CENTER"); frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true); frame:EnableMouse(true)
    if UISpecialFrames then table.insert(UISpecialFrames, name) end
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT"); header:SetSize(width - 46, 38)
    Label(header, 14, -11, width - 75, 17):SetText(title)
    Suite.BindWindowDrag(frame, header)
    local close = Suite.Theme:IconButton(frame, "Close " .. title, function() frame:Hide() end)
    close:SetSize(26, 26); close:SetPoint("TOPRIGHT", -8, -6)
    frame:SetScript("OnHide", function()
        owner.confirmRemove = nil
        frame:UnregisterAllEvents()
        if owner.OnHide then owner:OnHide() end
    end)
    frame:SetScript("OnShow", function() frame:RegisterEvent("PLAYER_REGEN_DISABLED"); frame:RegisterEvent("PLAYER_REGEN_ENABLED") end)
    frame:SetScript("OnEvent", function()
        if owner.CancelRefresh then owner:CancelRefresh() end
        owner:Refresh()
    end)
    frame:Hide(); owner.frame = frame; return frame
end
local function Paging(owner, rows)
    local frame = owner.frame
    owner.page = math.max(1, math.min(owner.page, math.max(1, math.ceil(#rows / 8))))
    frame.page:SetText(owner.page .. " / " .. math.max(1, math.ceil(#rows / 8)))
    frame.previous:SetEnabled(owner.page > 1 and not InCombatLockdown())
    frame.next:SetEnabled(owner.page * 8 < #rows and not InCombatLockdown())
    for index, widget in ipairs(frame.rows) do
        local row = rows[index + (owner.page - 1) * 8]
        widget:SetShown(row ~= nil); widget:SetEnabled(not InCombatLockdown())
        if row then
            widget.label:SetText(row.title); widget.detail:SetText(row.detail or "")
        end
    end
end

function Supplies:InitializeCharacter(saved)
    local result = { entries = {} }
    if Read(saved, "table") and Read(saved.entries, "table") then
        local seen = {}
        for index = 1, math.min(#saved.entries, 32) do
            local entry = saved.entries[index]
            if Read(entry, "table") and Integer(entry.id, 1, 2147483647) and Integer(entry.wanted, 1, 100000)
                and not seen[entry.id] then
                result.entries[#result.entries + 1] = { id = entry.id, wanted = entry.wanted,
                    automatic = Read(entry.automatic, "boolean") and entry.automatic or nil }
                seen[entry.id] = true
            end
        end
    end
    result.professionPlans = Suite.ShoppingList:Normalize(Read(saved, "table") and saved.professionPlans or nil)
    self.db = result; return result
end
function Supplies:Enabled() return Suite.db and Suite.IsReadable(Suite.db.supplyChecklist) and Suite.db.supplyChecklist == true end
-- An automatic target is also authorization to spend gold on a later visit.
-- Bind the second press to one editor, record and pair of quantities.
function Supplies:Save(id, wanted, editor)
    local review = editor and editor.increase
    if editor then editor.increase = nil end
    if InCombatLockdown() then return false, "Try again outside combat." end
    if not Integer(id, 1, 2147483647) or not Integer(wanted, 1, 100000) then return false, "Enter an item ID or item link, and a quantity from 1 to 100000." end
    if not self.db then self:InitializeCharacter(nil) end
    for _, entry in ipairs(self.db.entries) do
        if entry.id == id then
            if entry.automatic and wanted > entry.wanted and (not review or review.entry ~= entry
                or review.before ~= entry.wanted or review.wanted ~= wanted) then
                local prompt = "Automatic Purchase can spend gold to raise this target from " .. entry.wanted .. " to " .. wanted .. ". "
                    .. (editor == self and "Click Confirm to save." or "Press Enter again to confirm.")
                if editor then editor.increase = {entry = entry, before = entry.wanted, wanted = wanted, prompt = prompt} end
                return false, prompt
            end
            entry.wanted = wanted
            return true
        end
    end
    if #self.db.entries >= 32 then return false, "The checklist holds up to 32 items." end
    self.db.entries[#self.db.entries + 1] = { id = id, wanted = wanted }; return true
end
function Supplies:TargetChanged(id, editor)
    local restock = Suite.MerchantRestock
    self.increase, restock.increase = nil, nil
    if editor == self then
        restock.selected[id] = nil
        restock.message = nil
        if restock.frame and restock.frame:IsShown() then restock:Refresh() end
    elseif self.frame and self.frame:IsShown() then
        self:Refresh()
    end
end
function Supplies:SetAutomatic(id, enabled, editor)
    if InCombatLockdown() or not Integer(id, 1, 2147483647) or not Read(enabled, "boolean") then return false end
    for _, entry in ipairs(self.db and self.db.entries or {}) do
        if entry.id == id then
            entry.automatic = enabled or nil
            self:TargetChanged(id, editor)
            return true
        end
    end
    return false
end
function Supplies:Remove(id)
    if InCombatLockdown() or not Integer(id, 1, 2147483647) or not self.db then return false end
    for index, entry in ipairs(self.db.entries) do
        if entry.id == id then
            table.remove(self.db.entries, index)
            self.increase, Suite.MerchantRestock.increase = nil, nil
            if self.confirmRemove == id then self.confirmRemove = nil end
            return true
        end
    end
    return false
end
function Supplies:Counts()
    if not self:Enabled() or InCombatLockdown() then return end
    local maximum = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS
    if not Integer(maximum, 0, 5) then return end
    local ids = {}; for bag = 0, maximum do ids[#ids + 1] = bag end
    local ok, snapshot = pcall(Suite.Inventory.ScanContainers, Suite.Inventory, ids, false)
    if ok and Read(snapshot, "table") then return snapshot.items end
end
function Supplies:Rows(counts)
    local rows = {}
    for _, entry in ipairs(self.db and self.db.entries or {}) do
        local name = Call(C_Item and C_Item.GetItemNameByID, entry.id)
        local count = counts and counts[entry.id] or counts and 0
        rows[#rows + 1] = { id = entry.id, wanted = entry.wanted, count = count, automatic = entry.automatic == true,
            title = (Text(name, 240) and name or "Item " .. entry.id) .. " · target " .. entry.wanted,
            detail = count and ("Carried: " .. count .. " · " .. (count < entry.wanted and "Need " .. entry.wanted - count or "Stocked"))
                or "Carried quantity unavailable; no shortage assumed." }
        if not name and self.frame and self.frame:IsShown() and not InCombatLockdown() then
            self.requested = self.requested or {}
            if not self.requested[entry.id] then self.requested[entry.id] = true; Call(C_Item and C_Item.RequestLoadItemDataByID, entry.id) end
        end
    end
    if Suite.ShoppingList then
        for _, row in ipairs(Suite.ShoppingList:Rows()) do row.profession = true; rows[#rows + 1] = row end
    end
    return rows
end
function Supplies:Select(index)
    local row = self.db.entries[index]
    if not row then
        self.frame.item:SetText(""); self.frame.quantity:SetText("")
        Suite.ToggleWindow(Suite.ShoppingList, self.frame); return
    end
    self.confirmRemove = nil; self.frame.item:SetText(tostring(row.id)); self.frame.quantity:SetText(tostring(row.wanted))
    self.frame.remove.label:SetText("Remove item")
end
local function SafeTooltip(tip)
    if not Suite.IsReadable(tip) or (type(tip) ~= "table" and type(tip) ~= "userdata") then return false end
    for _, method in ipairs({ "IsForbidden", "SetOwner", "SetItemByID", "Show", "Hide", "IsOwned", "GetOwner" }) do
        if not Suite.IsReadable(tip[method]) then return false end
    end
    if type(tip.IsForbidden) == "function" and Call(tip.IsForbidden, tip) ~= false then return false end
    return true
end
local function OwnsTooltip(tip, row)
    if not SafeTooltip(tip) then return false end
    if type(tip.IsOwned) == "function" then return Call(tip.IsOwned, tip, row) == true end
    return type(tip.GetOwner) == "function" and Call(tip.GetOwner, tip) == row
end
function Supplies:HideTooltip()
    local tip, row = self.tooltip, self.hovered
    self.tooltip, self.hovered = nil, nil
    if row and OwnsTooltip(tip, row) and type(tip.Hide) == "function" then pcall(tip.Hide, tip) end
end
function Supplies:ItemTooltip(row)
    self:HideTooltip()
    if InCombatLockdown() or not self.frame or not self.frame:IsShown() or not row:IsShown()
        or not Integer(row.supplyID, 1, 2147483647) then return end
    local tip = GameTooltip
    if not SafeTooltip(tip) or type(tip.SetOwner) ~= "function" or type(tip.SetItemByID) ~= "function"
        or type(tip.Show) ~= "function" or type(tip.Hide) ~= "function"
        or (type(tip.IsOwned) ~= "function" and type(tip.GetOwner) ~= "function") then return end
    self.tooltip, self.hovered = tip, row
    if not pcall(tip.SetOwner, tip, row, "ANCHOR_RIGHT") then self:HideTooltip(); return end
    if not OwnsTooltip(tip, row) or not pcall(tip.SetItemByID, tip, row.supplyID) or not OwnsTooltip(tip, row) then self:HideTooltip(); return end
    if not pcall(tip.Show, tip) then self:HideTooltip() end
end
local function ItemInput(value)
    if not Read(value, "string") or #value > 512 then return end
    local id = value:match("^%s*(%d+)%s*$") or value:match("|Hitem:(%d+):") or value:match("^item:(%d+)")
    id = id and tonumber(id); return Integer(id, 1, 2147483647) and id or nil
end
function Supplies:Refresh()
    self:CancelRefresh()
    local hovered = self.hovered
    self:HideTooltip()
    if not self.frame or not self.frame:IsShown() then return end
    self.rows = self:Rows(self:Counts()); Paging(self, self.rows)
    local combat = InCombatLockdown()
    if combat then self.confirmRemove, self.increase = nil, nil end
    for index, widget in ipairs(self.frame.rows) do
        local row = self.rows[index + (self.page - 1) * 8]
        widget.supplyID = row and row.id or nil
        widget.manualTargetID = row and not row.profession and row.id or nil
        local manual = widget.manualTargetID ~= nil
        widget.automatic:SetShown(manual)
        widget.automatic:SetEnabled(manual and not combat)
        widget.automatic:SetChecked(manual and row.automatic)
        widget.automatic.label:SetText(manual and row.automatic and "Auto-buy on" or "Auto-buy off")
        local width = self.frame:GetWidth() - (manual and 230 or 108)
        widget.label:SetWidth(width); widget.detail:SetWidth(width)
        widget.remove:SetShown(widget.manualTargetID ~= nil)
        widget.remove:SetEnabled(not combat and widget.manualTargetID ~= nil)
        widget.remove:SetPending(widget.manualTargetID ~= nil and self.confirmRemove == widget.manualTargetID)
        if row then Suite.Items:SetListIcon(widget.icon, row.id) end
    end
    if not InCombatLockdown() and hovered and Call(MouseIsOver, hovered) == true then self:ItemTooltip(hovered) end
    self.frame.context:SetText("Manual targets count carried bags. Profession plans count all recorded characters and banks.\nAuto-buy spends gold on future vendor visits when Merchant restocking is enabled.")
    self.frame.save.label:SetText(self.increase and "Confirm" or "Save target")
    self.frame.status:SetText(combat and "Paused in combat. Retry after combat."
        or self.increase and self.increase.prompt
        or self.confirmRemove and "Click the remove control again to confirm."
        or not self:Enabled() and "Tracking is off. Enable it in Supply Checklist settings to count carried items."
        or #self.rows == 0 and "Your checklist is empty. Add an item below." or "Select an item to change its target. Use the trash icon to remove a manual target.")
    for _, widget in ipairs({ self.frame.save, self.frame.remove }) do widget:SetEnabled(not InCombatLockdown()) end
    self.frame.remove.label:SetText(self.confirmRemove and self.confirmRemove == ItemInput(self.frame.item:GetText())
        and "Confirm remove" or "Remove item")
end
function Supplies:ConfirmRemoveTarget(id)
    local frame = self.frame
    if InCombatLockdown() or not frame or not frame:IsShown() then return end
    self.increase = nil
    local found
    for _, entry in ipairs(self.db.entries) do if entry.id == id then found = true; break end end
    if not found then frame.status:SetText("Select a saved item first."); return end
    if self.confirmRemove ~= id then
        self.confirmRemove = id
        self:Refresh()
        return
    end
    if not self:Remove(id) then return end
    if ItemInput(frame.item:GetText()) == id then frame.item:SetText(""); frame.quantity:SetText("") end
    self.confirmRemove = nil; frame.remove.label:SetText("Remove item")
    self:Refresh()
    frame.status:SetText("Supply target removed.")
    local restock = Suite.MerchantRestock
    if restock.frame and restock.frame:IsShown() then
        restock.selected[id] = nil
        if restock.confirmRemove == id then restock.confirmRemove = nil end
        restock:Refresh()
    end
end
function Supplies:TakeCursorItem(merchantItemID)
    if InCombatLockdown() then return end
    if not Read(GetCursorInfo, "function") or not Read(ClearCursor, "function") then
        return nil, "Item drops are unavailable."
    end
    local ok, kind, value = pcall(GetCursorInfo)
    if not ok or not Suite.IsReadable(kind) then
        return nil, "The cursor item is unavailable."
    end
    if kind == nil then return end
    local id
    if kind == "item" then id = value
    elseif kind == "merchant" and merchantItemID then id = merchantItemID(value) end
    if not Integer(id, 1, 2147483647) then
        return nil, "Drop an available item here."
    end
    local cleared, result = pcall(ClearCursor)
    if not cleared or not Suite.IsReadable(result) or (result ~= nil and result ~= true) then
        return nil, "The item drop could not finish."
    end
    if not InCombatLockdown() then return id end
end
function Supplies:ReceiveItem()
    if InCombatLockdown() or not self.frame or not self.frame:IsShown() then return false end
    local id, message = self:TakeCursorItem()
    if not id then
        if message then self.frame.status:SetText(message .. " Paste an item ID or link instead.") end
        return false
    end
    self.frame.item:SetText(tostring(id))
    self.confirmRemove = nil; self.frame.remove.label:SetText("Remove item")
    self.frame.item:ClearFocus(); self.frame.quantity:SetFocus()
    self.frame.status:SetText("Item selected. Choose a quantity and click Save target.")
    return true
end
function Supplies:Open(owner)
    if InCombatLockdown() then Suite.Print("Open the Supply Checklist outside combat."); return end
    if not self.db then self:InitializeCharacter(nil) end
    if not self.frame then
        local frame = Window(self, "WoWForeverSuiteSupplies", "Supply Checklist", 620, 580)
        local rowWidth = frame:GetWidth() - 28
        frame.context = Label(frame, 14, -48, rowWidth, 11); frame.context:SetHeight(46)
        frame.status = Label(frame, 14, -460, rowWidth, 11); frame.status:SetHeight(30)
        frame.rows = {}
        for index = 1, 8 do
            local row = Button(frame, "", 14, -104 - (index - 1) * ROW_STEP, rowWidth, function()
                if Suite.Items:ModifiedClick(frame.rows[index].supplyID, "LeftButton") then return end
                self:Select(index + (self.page - 1) * 8)
            end)
            row:SetHeight(ROW_STEP - 4); row.label:SetJustifyH("LEFT"); row.label:SetWidth(rowWidth - 14)
            row.detail = Label(row, 5, -23, rowWidth - 14, 10)
            row.detail:SetWordWrap(false); row.detail:SetHeight(12)
            frame.rows[index] = row
        end
        frame.previous = Button(frame, "Previous", 14, -544, 90, function() self.page = self.page - 1; self.confirmRemove = nil; self:Refresh() end)
        frame.next = Button(frame, "Next", 112, -544, 90, function() self.page = self.page + 1; self.confirmRemove = nil; self:Refresh() end)
        frame.page = Label(frame, 218, -550, 90)
        frame.wheelArea = Suite.Theme:PageWheel(frame, frame.rows, frame.previous, frame.next, frame.next)
        -- The drop target only fills this editor; saving remains explicit.
        local function Input(x, width, maximum)
            local box = CreateFrame("EditBox", nil, frame, "BackdropTemplate"); Suite.Theme:Field(box)
            box:SetSize(width, 26); box:SetPoint("TOPLEFT", x, -502)
            Suite.Theme:Font(box, 12); box:SetAutoFocus(false)
            box:SetTextInsets(6, 6, 0, 0); box:SetMaxLetters(maximum)
            box:SetScript("OnEscapePressed", function() box:ClearFocus(); frame:Hide() end)
            box:SetScript("OnTextChanged", function()
                if self.increase then
                    self.increase = nil
                    frame.save.label:SetText("Save target")
                    frame.status:SetText("Automatic purchase change canceled.")
                end
                if not self.confirmRemove then return end
                self.confirmRemove = nil
                for _, row in ipairs(frame.rows) do row.remove:SetPending(false) end
                frame.remove.label:SetText("Remove item")
                frame.status:SetText("Removal canceled.")
            end)
            return box
        end
        Label(frame, 14, -486, 250, 10):SetText("Drop item, ID or pasted link")
        Label(frame, 274, -486, 90, 10):SetText("Target quantity")
        frame.item, frame.quantity = Input(14, 250, 512), Input(274, 90, 6)
        frame.item:EnableMouse(true)
        frame.item:SetScript("OnReceiveDrag", function() self:ReceiveItem() end)
        frame.item:HookScript("OnMouseDown", function(_, button) if button == "LeftButton" then self:ReceiveItem() end end)
        for _, row in ipairs(frame.rows) do
            row.icon = Suite.Items:CreateListIcon(row, 30, 5, -5)
            row.automatic = Suite.Theme:CheckButton(row)
            row.automatic:SetPoint("RIGHT", -128, 0)
            row.automatic.label = Label(row.automatic, 28, -5, 88, 11)
            if row.automatic.SetHitRectInsets then row.automatic:SetHitRectInsets(0, -92, 0, 0) end
            row.automatic:SetScript("OnClick", function(check)
                if not row.manualTargetID or not row:IsShown() or not frame:IsShown() then return end
                self:SetAutomatic(row.manualTargetID, Call(check.GetChecked, check), self)
                self:Refresh()
            end)
            row.label:ClearAllPoints(); row.label:SetPoint("TOPLEFT", 44, -4); row.label:SetWidth(rowWidth - 80)
            row.label:SetWordWrap(false); row.label:SetHeight(17)
            row.detail:ClearAllPoints(); row.detail:SetPoint("TOPLEFT", 44, -23); row.detail:SetWidth(rowWidth - 80)
            row.remove = Suite.Theme:RemoveButton(row, "Remove supply target", function()
                if row:IsShown() and row.manualTargetID then self:ConfirmRemoveTarget(row.manualTargetID) end
            end)
            row.remove:SetPoint("RIGHT", -6, 0)
            row:SetScript("OnEnter", function(owner) self:ItemTooltip(owner) end)
            row:SetScript("OnLeave", function(owner) if self.hovered == owner then self:HideTooltip() end end)
            row:HookScript("OnHide", function(owner)
                if self.hovered == owner then self:HideTooltip() end
                owner.supplyID, owner.manualTargetID = nil, nil
            end)
        end
        frame.save = Button(frame, "Save target", 374, -502, 108, function()
            local quantity = frame.quantity:GetText()
            local id, wanted = ItemInput(frame.item:GetText()), Read(quantity, "string") and tonumber(quantity) or nil
            local ok, message = self:Save(id, wanted, self)
            if ok then self:TargetChanged(id, self) end
            self.confirmRemove = nil; frame.remove.label:SetText("Remove item")
            self:Refresh(); if not ok then frame.status:SetText(message) end
        end)
        frame.remove = Button(frame, "Remove item", 490, -502, 116, function()
            self:ConfirmRemoveTarget(ItemInput(frame.item:GetText()))
        end)
        Suite.Theme:StyleAction(frame.save, "primary")
        Suite.Theme:StyleAction(frame.remove, "danger")
        frame.settings = Button(frame, "Settings", 498, -544, 108, function() Suite.GUI:TogglePage("supplies", self.frame) end)
        frame.shopping = Button(frame, "Shopping list", 330, -544, 158, function() Suite.ToggleWindow(Suite.ShoppingList, self.frame) end)
    end
    Suite.PlaceWindow(self.frame, owner)
    self.requested = {}; Suite.ShowToolWindow(self.frame); self:Apply()
end
function Supplies:OnHide()
    self.increase = nil
    self:CancelRefresh()
    self:HideTooltip()
    self.requested = nil
    if self.events then self.events:UnregisterAllEvents() end
    if self.frame then
        self.frame.item:ClearFocus(); self.frame.quantity:ClearFocus()
        self.frame.remove.label:SetText("Remove item")
    end
end
function Supplies:CancelRefresh()
    if self.refreshTimer then self.refreshTimer:Cancel(); self.refreshTimer = nil end
end
function Supplies:QueueRefresh(event, itemID)
    if not self.frame or not self.frame:IsShown() or InCombatLockdown() then return end
    if event == "ITEM_DATA_LOAD_RESULT" then
        local needed = Integer(itemID, 1, 2147483647) and self.requested and self.requested[itemID]
        if Suite.CountItemLoad then Suite.CountItemLoad("ReleaseTools", needed) end
        if not needed then return end
    elseif event ~= "BAG_UPDATE_DELAYED" or not self:Enabled() then return end
    if self.refreshTimer then return end
    if not C_Timer or type(C_Timer.NewTimer) ~= "function" then self:Refresh(); return end
    self.refreshTimer = C_Timer.NewTimer(0.1, function()
        self.refreshTimer = nil
        if self.frame and self.frame:IsShown() and not InCombatLockdown() then self:Refresh() end
    end)
end
function Supplies:Apply()
    self:CancelRefresh()
    if self.events then self.events:UnregisterAllEvents() end
    if not self.frame or not self.frame:IsShown() then return end
    if not self.events then
        if InCombatLockdown() then return end
        self.events = CreateFrame("Frame")
        self.events:SetScript("OnEvent", function(_, event, itemID) self:QueueRefresh(event, itemID) end)
    end
    -- The visible window already owns combat events and immediate status refreshes.
    self.events:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    if self:Enabled() then self.events:RegisterEvent("BAG_UPDATE_DELAYED") end
    self:Refresh()
end

function Expiry:Enabled() return Suite.db and Suite.IsReadable(Suite.db.mailExpiry) and Suite.db.mailExpiry == true end
function Expiry:Validate(value)
    if not Read(value, "table") or not Integer(value.at, 1, 10000000000) or not Integer(value.count, 0, 10000)
        or not Integer(value.total, value.count, 10000) then return end
    if value.count > 0 and not Number(value.deadline, value.at, value.at + 366 * 86400) then return end
    return { at = value.at, count = value.count, total = value.total, deadline = value.count > 0 and value.deadline or nil }
end
function Expiry:Capture(allowEmpty)
    if not self:Enabled() or not self.mailOpen or InCombatLockdown() then return end
    if type(GetInboxNumItems) ~= "function" or type(GetInboxHeaderInfo) ~= "function" then return end
    local ok, count, total = pcall(GetInboxNumItems)
    local now = Call(GetServerTime)
    if not ok or not Integer(count, 0, 10000) or not Integer(total, count, 10000) or not Integer(now, 1, 10000000000)
        or (count == 0 and (not allowEmpty or total > 0)) then return end
    local deadline
    for index = 1, count do
        -- Native MailFrame reads daysLeft from return seven, in fractional days.
        local success, _, _, _, _, _, _, days = pcall(GetInboxHeaderInfo, index)
        if not success or not Number(days, 0, 366) then return end
        local at = now + days * 86400; deadline = deadline and math.min(deadline, at) or at
    end
    local character = Suite.Inventory:Character(); if not character then return end
    character.mailExpiry = { at = now, count = count, total = total, deadline = deadline }
    self:Refresh(); Suite.CharacterDashboard:RefreshView()
end
local function DeadlineText(saved, now, compact)
    if not saved.deadline or not Integer(now, 1, 10000000000) then return "" end
    local remaining = saved.deadline - now
    if remaining <= 0 then
        return compact and " · Deadline passed" or " · Recorded deadline passed; check mailbox"
    end
    local prefix = compact and " · Due in " or " · Earliest deadline in "
    if remaining < 60 then return prefix .. "under 1m" end
    local hours = math.floor(remaining / 3600)
    local minutes = math.floor(remaining % 3600 / 60)
    if hours >= 24 then
        return prefix .. math.floor(hours / 24) .. "d" .. (hours % 24 > 0 and " " .. (hours % 24) .. "h" or "")
    end
    if hours == 0 then return prefix .. minutes .. "m" end
    return prefix .. hours .. "h" .. (minutes > 0 and " " .. minutes .. "m" or "")
end
local function ClassNameText(name, class)
    local color = Read(RAID_CLASS_COLORS, "table") and Text(class, 32) and RAID_CLASS_COLORS[class]
    if not Read(color, "table") or not Number(color.r, 0, 1)
        or not Number(color.g, 0, 1) or not Number(color.b, 0, 1) then return name end
    return string.format("|cff%02x%02x%02x%s|r", math.floor(color.r * 255 + 0.5),
        math.floor(color.g * 255 + 0.5), math.floor(color.b * 255 + 0.5), name)
end
function Expiry:Rows()
    local rows, region, now = {}, Call(GetCurrentRegion), Call(GetServerTime)
    if not Integer(region, 1, 1000000) then return rows end
    local hasRecords = false
    for guid, character in pairs(Suite.Inventory:Database().characters) do
        if Text(guid, 128) and Read(character, "table") and Integer(character.region, 1, 1000000) and character.region == region
            and Text(character.name, 128) then
            local saved = self:Validate(character.mailExpiry)
            local name = Text(character.fullName, 128) and character.fullName or character.name
            local ruleset = Suite.Mail:RecordedCharacterRuleset(character, guid, region)
            local title = ClassNameText(name, character.class) .. (ruleset and " · " .. ruleset or "")
            local row = { guid = guid, name = name, title = title, snapshot = saved,
                mailCount = "—", detail = "Mailbox not recorded" }
            if saved then
                hasRecords = true
                local stamp = Call(date, "%b %d, %H:%M", saved.at)
                if saved.deadline and Integer(now, 1, 10000000000) then
                    row.remaining = saved.deadline - now
                end
                local partial = saved.total > saved.count
                local count = partial and (saved.count .. " / " .. saved.total) or tostring(saved.count)
                row.mailCount = (saved.count > 0 and "|cff68d6bf" or "|cff8ca6b3") .. count .. "|r"
                row.detail = "Checked " .. (Text(stamp, 80) and stamp or "date unavailable")
                    .. (partial and " · Partial inbox" or "") .. DeadlineText(saved, now, true)
            end
            rows[#rows + 1] = row
        end
    end
    table.sort(rows, function(a, b)
        if (a.snapshot == nil) ~= (b.snapshot == nil) then return a.snapshot ~= nil end
        local left = a.snapshot and a.snapshot.deadline or math.huge
        local right = b.snapshot and b.snapshot.deadline or math.huge
        if left ~= right then return left < right end
        if a.name ~= b.name then return a.name < b.name end
        return a.guid < b.guid
    end)
    return rows, hasRecords
end
function Expiry:Summary(value, now)
    local saved = self:Validate(value); if not saved then return "Mail not recorded" end
    local result = saved.count .. (saved.count == 1 and " recorded letter" or " recorded letters")
    result = result .. DeadlineText(saved, now)
    if saved.total > saved.count then result = result .. " · Partial inbox (" .. saved.count .. "/" .. saved.total .. ")" end
    return result
end
local function UpdateMailList(frame, rows)
    local scroll, content = frame.scroll, frame.content
    for index, entry in ipairs(rows) do
        local row = frame.rows[index]
        if not row then
            row = CreateFrame("Frame", nil, content, "BackdropTemplate")
            row:SetSize(MAIL_LIST_WIDTH, MAIL_ROW_STEP - 4)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * MAIL_ROW_STEP)
            Suite.Theme:FlatBackdrop(row, 0.85)
            row:SetBackdropColor(0.07, 0.095, 0.11, 1)
            row.label = Label(row, 6, -4, MAIL_COUNT_X - 12, 13)
            row.label:SetHeight(17); row.label:SetWordWrap(false)
            row.detail = Label(row, 6, -20, MAIL_LIST_WIDTH - 14, 10)
            row.detail:SetHeight(12); row.detail:SetWordWrap(false)
            row.detail:SetTextColor(unpack(Suite.Theme.secondary))
            row.mailCount = Label(row, MAIL_COUNT_X, -4, MAIL_COUNT_WIDTH, 13)
            row.mailCount:SetJustifyH("RIGHT"); row.mailCount:SetWordWrap(false)
            Suite.Theme:RouteWheel(row, scroll:GetScript("OnMouseWheel"))
            frame.rows[index] = row
        end
        row.label:SetText(entry.title)
        row.detail:SetText(entry.detail)
        local remaining = entry.remaining
        row.detail:SetTextColor(unpack(remaining and remaining <= 0 and { 1, 0.56, 0.52 }
            or remaining and remaining <= 86400 and { 1, 0.81, 0.44 } or Suite.Theme.secondary))
        row.mailCount:SetText(entry.mailCount)
        row:Show()
    end
    for index = #rows + 1, #frame.rows do frame.rows[index]:Hide() end
    frame.empty:SetShown(#rows == 0)
    local height = math.max(1, #rows) * MAIL_ROW_STEP
    local range = math.max(0, height - scroll:GetHeight())
    if range ~= scroll.suiteMaximum then Suite.GUI:StopScrollDrag(scroll) end
    scroll.suiteMaximum = range
    content:SetHeight(height)
    scroll.suiteOffset = math.min(scroll.suiteOffset, range)
    scroll:SetVerticalScroll(scroll.suiteOffset)
    Suite.GUI:SyncScrollBar(scroll)
end
function Expiry:Refresh(rows, hasRecords)
    local frame = self.frame
    if not frame or not frame:IsShown() then return end
    local combat = InCombatLockdown()
    frame.refresh:SetEnabled(not combat)
    if combat then return end
    if not rows then rows, hasRecords = self:Rows() end
    UpdateMailList(frame, rows)
    frame.status:SetText(not self:Enabled() and "Recording and login reminders are off. Saved records remain available."
        or not hasRecords and "No mailbox recorded. Open a mailbox with recording enabled."
        or "Inbox loading can leave partial records. Visit a mailbox to refresh.")
end
function Expiry:Open(owner)
    if InCombatLockdown() then Suite.Print("Open Mail Deadlines outside combat."); return end
    if not self.frame then
        local frame = Window(self, "WoWForeverSuiteMailDeadlines", "Mail Deadlines",
            MAIL_WIDTH, MAIL_ROW_TOP + MAIL_ROW_STEP + MAIL_FOOTER)
        local context = Label(frame, 14, -34, MAIL_LIST_WIDTH, 11)
        context:SetHeight(26); context:SetJustifyV("MIDDLE"); context:SetText("Counts are from the last mailbox visit.")
        frame.status = Label(frame, 14, 0, MAIL_WIDTH - 28, 11)
        frame.status:ClearAllPoints(); frame.status:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 14, 66)
        frame.status:SetHeight(26); frame.status:SetJustifyV("TOP"); frame.status:SetWordWrap(true)
        local band = frame:CreateTexture(nil, "BORDER")
        band:SetPoint("TOPLEFT", 14, -64); band:SetSize(MAIL_LIST_WIDTH, 24)
        band:SetColorTexture(0.08, 0.11, 0.14, 1)
        local function ColumnHeader(text, x, width, justify)
            local label = Label(frame, x, -64, width, 16)
            label:SetHeight(24); label:SetJustifyH(justify); label:SetJustifyV("MIDDLE")
            label:SetText(text)
        end
        ColumnHeader("Character", 20, MAIL_COUNT_X - 12, "LEFT")
        ColumnHeader("Mail", 14 + MAIL_COUNT_X, MAIL_COUNT_WIDTH, "RIGHT")
        local scroll = Suite.GUI:CreateSuiteScrollFrame(frame)
        scroll:SetPoint("TOPLEFT", 14, -MAIL_ROW_TOP); scroll:SetSize(MAIL_LIST_WIDTH, MAIL_ROW_STEP)
        local content = CreateFrame("Frame", nil, scroll)
        content:SetSize(MAIL_LIST_WIDTH, MAIL_ROW_STEP); scroll:SetScrollChild(content)
        scroll:Show()
        frame.scroll, frame.content, frame.rows = scroll, content, {}
        frame.empty = Label(content, 6, -10, MAIL_LIST_WIDTH - 12, 11)
        frame.empty:SetText("No characters recorded in this region.")
        frame.refresh = Button(frame, "Refresh times", 0, 0, 108, function() self:Refresh() end)
        frame.refresh:ClearAllPoints(); frame.refresh:SetPoint("BOTTOMRIGHT", -104, 10)
        local settings = Button(frame, "Settings", 0, 0, 82, function() Suite.GUI:TogglePage("deadlines", self.frame) end)
        settings:ClearAllPoints(); settings:SetPoint("BOTTOMRIGHT", -14, 10)
    end
    local frame = self.frame
    local rows, hasRecords = self:Rows()
    if not frame:IsShown() then
        -- Size once for this opening. Wheel input and refresh only move the list.
        local viewport = math.max(1, math.min(8, #rows)) * MAIL_ROW_STEP
        frame.scroll:SetHeight(viewport)
        frame:SetHeight(MAIL_ROW_TOP + viewport + MAIL_FOOTER)
    end
    Suite.ShowToolWindow(frame)
    self:Refresh(rows, hasRecords)
    Suite.PlaceWindow(frame, owner)
end
function Expiry:Cancel()
    if self.timer then self.timer:Cancel(); self.timer = nil end
    self.token = nil
end
function Expiry:Queue(allowEmpty)
    self:Cancel()
    if allowEmpty and self.mailOpen then self.inboxUpdated = true end
    if not self:Enabled() or not self.mailOpen or InCombatLockdown() then return end
    local function CaptureUpdate()
        local confirmed = self.inboxUpdated
        self.inboxUpdated = nil
        self:Capture(confirmed)
    end
    if not C_Timer or type(C_Timer.NewTimer) ~= "function" then CaptureUpdate(); return end
    local token = {}; self.token = token
    self.timer = C_Timer.NewTimer(0.2, function()
        if self.token ~= token then return end
        self.timer, self.token = nil, nil; CaptureUpdate()
    end)
end
function Expiry:OnEvent(event)
    if not self:Enabled() then return end
    if event == "MAIL_SHOW" or event == "MAIL_CLOSED" or event == "PLAYER_ENTERING_WORLD" then
        self.inboxUpdated = nil
    end
    if event == "PLAYER_ENTERING_WORLD" then self.mailOpen = nil; self:Cancel() end
    if event == "MAIL_SHOW" then self.mailOpen = true; self:Queue(false)
    elseif event == "MAIL_CLOSED" then self.mailOpen = nil; self:Cancel()
    elseif event == "MAIL_INBOX_UPDATE" then self:Queue(true)
    elseif event == "PLAYER_REGEN_DISABLED" then
        self:Cancel()
    elseif event == "PLAYER_REGEN_ENABLED" then self:Queue(false); self:Refresh()
    elseif event == "PLAYER_ENTERING_WORLD" and not self.warned then
        self.warned = true
        local now, due = Call(GetServerTime), 0
        if Integer(now, 1, 10000000000) then
            for _, row in ipairs(self:Rows()) do
                local deadline = row.snapshot and row.snapshot.deadline
                if deadline and deadline - now <= 3 * 86400 then due = due + 1 end
            end
        end
        if due > 0 then Suite.Print("Recorded mail deadlines need attention on " .. due .. " character(s). Open /wfs maildeadlines to review; visit mailboxes to refresh.") end
    end
end
function Expiry:Apply()
    Suite.pending.mailExpiryApply = nil
    self:Cancel()
    if self.events then self.events:UnregisterAllEvents() end
    if not self:Enabled() then self.mailOpen, self.inboxUpdated = nil, nil; self:Refresh(); return end
    if not self.events then
        if InCombatLockdown() then Suite.AfterCombat("mailExpiryApply", function() self:Apply() end); return end
        self.events = CreateFrame("Frame"); self.events:SetScript("OnEvent", function(_, event) self:OnEvent(event) end)
    end
    for _, event in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_INBOX_UPDATE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do self.events:RegisterEvent(event) end
    if not InCombatLockdown() and MailFrame and Call(MailFrame.IsShown, MailFrame) == true then self.mailOpen = true; self:Queue(false) end
    self:Refresh()
end
