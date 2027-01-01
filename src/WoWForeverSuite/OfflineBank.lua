local _, Suite = ...
local View = {}
View.__index = View
local Bank = setmetatable({ buttons = {}, pageTabs = {}, bagButtons = {}, requested = {}, page = 1, bankType = 0,
    frameName = "WoWForeverSuiteBankView", refreshKey = "bankViewRefresh" }, View)
local Bags = setmetatable({ buttons = {}, pageTabs = {}, bagMode = true, page = 1, bankType = 0,
    frameName = "WoWForeverSuiteBagView", refreshKey = "bagViewRefresh" }, View)
Suite.OfflineBank = Bank
Suite.OfflineBags = Bags
table.insert(Suite.modules, Bank)

local PAGE_SIZE = 88
local FRAME_NAME = Bank.frameName
local pageIcons = { "INV_SideTab_Bank_c60", "ACHIEVEMENT_GUILDPERK_MOBILEBANKING",
    "TRADE_ARCHAEOLOGY_CHESTOFTINYGLASSANIMALS", "Ability_Racial_PackHobgoblin" }

local function Integer(value, low, high)
    return Suite.IsReadable(value) and type(value) == "number" and value >= low
        and value <= high and value == math.floor(value)
end

local function Text(value)
    return Suite.IsReadable(value) and type(value) == "string" and value ~= "" and #value <= 4096
end

local function BagItemID(link)
    local id = Text(link) and tonumber(link:match("item:(%d+)"))
    return Integer(id, 1, 2147483647) and id or nil
end

local function BagIcon(icon)
    return Integer(icon, 1, 2147483647) and icon ~= 134400 and icon or nil
end

local function Number(value)
    return Suite.IsReadable(value) and type(value) == "number" and value == value
        and value > -math.huge and value < math.huge
end

local function Layout(value)
    return Suite.IsReadable(value) and type(value) == "table" and Number(value.x) and Number(value.y)
        and math.abs(value.x) <= 10 and math.abs(value.y) <= 10
        and Number(value.scale) and value.scale >= 0.05 and value.scale <= 10
end

local function ReadLayout(frame)
    if not frame or not frame.GetRect or not frame.GetEffectiveScale or not UIParent then return end
    if frame.IsForbidden then
        local forbidden = frame:IsForbidden()
        if not Suite.IsReadable(forbidden) or forbidden ~= false then return end
    end
    local left, bottom, width, height = frame:GetRect()
    local scale, parentScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    if not Number(left) or not Number(bottom) or not Number(width) or width <= 0
        or not Number(height) or height <= 0 or not Number(scale) or scale <= 0
        or not Number(parentScale) or parentScale <= 0 or not Number(screenWidth) or screenWidth <= 0
        or not Number(screenHeight) or screenHeight <= 0 then return end
    local ratio = scale / parentScale
    local layout = { x = left * ratio / screenWidth, y = (bottom + height) * ratio / screenHeight, scale = ratio }
    if Layout(layout) then return layout end
end

local function Visible(frame)
    if not frame or not frame.IsShown then return false end
    local shown = frame:IsShown()
    return Suite.IsReadable(shown) and shown == true
end

local function GridSize(columns, slots)
    return 480 + (columns - 8) * 50, 460 + math.max(0, math.ceil(slots / columns) - 6) * 47
end

local function PlaceSlot(button, parent, index, columns)
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", 47 + ((index - 1) % columns) * 50,
        -63 - math.floor((index - 1) / columns) * 47)
end

local function Accessible(frame)
    if not Suite.IsReadable(frame) or not frame or type(frame.IsForbidden) ~= "function" then return false end
    local forbidden = frame:IsForbidden()
    return Suite.IsReadable(forbidden) and forbidden == false
end

-- Keep the offsets from the original 480-wide bank. Only move the roots of
-- the native chains so the price, Purchase and Deposit Reagents still follow Cost.
local function FooterAnchor(frame, region, wide, scaled)
    if not Suite.IsReadable(region) or not region or type(region.GetPoint) ~= "function"
        or type(region.GetNumPoints) ~= "function" then return end
    local count = region:GetNumPoints()
    if not Suite.IsReadable(count) or count ~= 1 then return end
    local point, relative, edge, x, y = region:GetPoint(1)
    local from = wide and "BOTTOMLEFT" or "BOTTOMRIGHT"
    if not Suite.IsReadable(point) or not Suite.IsReadable(relative) or relative ~= frame
        or not Suite.IsReadable(edge) or edge ~= from or not Number(x) or not Number(y) then return end
    -- Bank bag buttons use 0.75 scale. SetPoint offsets use the child's units.
    local scale = 1
    if scaled then
        if type(region.GetScale) ~= "function" then return end
        scale = region:GetScale()
        if not Number(scale) or scale <= 0 then return end
    end
    region:ClearAllPoints()
    region:SetPoint(point, frame, wide and "BOTTOMRIGHT" or "BOTTOMLEFT",
        x + (wide and -480 or 480) / scale, y)
end

local function LayoutFooter(frame, wide)
    FooterAnchor(frame, frame.BagText, wide)
    FooterAnchor(frame, frame.BagCost, wide)
    local pool = frame.itemButtonBagPool
    if not Suite.IsReadable(pool) or not pool or type(pool.EnumerateActive) ~= "function" then return end
    for button in pool:EnumerateActive() do
        if Accessible(button) then FooterAnchor(frame, button, wide, true) end
    end
end

function Bank:LayoutLive()
    if InCombatLockdown() or not Suite.LiveBankReady() or not Accessible(BankFrame) then return end
    local panel = BankFrame.BankPanel
    if not Accessible(panel) or type(panel.EnumerateValidItems) ~= "function" then return end
    local columns = Suite.db.bankColumns
    if columns == 8 and not self.widePanel then return end
    if not Visible(BankFrame) then
        if self.widePanel == panel then
            panel:SetWidth(480)
            BankFrame:SetWidth(480)
            LayoutFooter(BankFrame, false)
            self.widePanel = nil
        end
        return
    end
    if not C_Bank or type(C_Bank.ShouldUsePlayerBagsInBank) ~= "function" then return end
    local combined = C_Bank.ShouldUsePlayerBagsInBank()
    local tabs = panel.purchasedBankTabData
    if not Suite.IsReadable(combined) or combined ~= true or not Suite.IsReadable(tabs) or type(tabs) ~= "table" then return end
    -- Pool enumeration is unordered. Follow the same tab order as the native page generator.
    local order, slots = {}, {}
    for index, tab in ipairs(tabs) do
        if not Suite.IsReadable(tab) or type(tab) ~= "table" or not Integer(tab.ID, -100, 1000) then return end
        order[tab.ID] = index
    end
    for button in panel:EnumerateValidItems() do
        if not Accessible(button) or type(button.GetBankTabID) ~= "function"
            or type(button.GetContainerSlotID) ~= "function" or #slots >= PAGE_SIZE then return end
        local tab, slot = button:GetBankTabID(), button:GetContainerSlotID()
        if not Suite.IsReadable(tab) or not order[tab] or not Integer(slot, 1, 1000) then return end
        slots[#slots + 1] = { button = button, tab = order[tab], slot = slot }
    end
    if #slots == 0 then return end
    table.sort(slots, function(a, b)
        if a.tab ~= b.tab then return a.tab < b.tab end
        return a.slot < b.slot
    end)
    local width, height = GridSize(columns, #slots)
    BankFrame:SetSize(width, height)
    panel:SetSize(width, height)
    LayoutFooter(BankFrame, columns ~= 8)
    for index, record in ipairs(slots) do PlaceSlot(record.button, panel, index, columns) end
    self.widePanel = columns ~= 8 and panel or nil
end

function Bank:QueueLayout()
    -- PageInfoChanged fires before the native pool has finished acquiring buttons.
    if self.gridTimer or not C_Timer or type(C_Timer.NewTimer) ~= "function" then return end
    self.gridTimer = C_Timer.NewTimer(0, function()
        self.gridTimer = nil
        Suite.AfterCombat("bankGrid", function() self:LayoutLive() end)
    end)
end

local function SearchText(box)
    if not Suite.IsReadable(box) or not box or type(box.IsForbidden) ~= "function"
        or type(box.GetText) ~= "function" then return end
    local permitted, forbidden = pcall(box.IsForbidden, box)
    if not permitted or not Suite.IsReadable(forbidden) or forbidden ~= false then return end
    local ok, text = pcall(box.GetText, box)
    if ok and Suite.IsReadable(text) and type(text) == "string" and #text <= 100
        and not text:find("[%c|]") then return text end
end

function View:SyncSearch(source)
    if self.syncingSearch or not Visible(self.frame) then return end
    if InCombatLockdown() then
        Suite.AfterCombat("bankSearchSync", function() self:SyncSearch(source) end)
        return
    end
    local text = SearchText(source)
    if text == nil then return end
    self.syncingSearch = true
    if source == self.search then
        -- Let Blizzard's own edit-box handler synchronize live fields and dim items.
        -- Do not replace native scripts or write item-button search state.
        local target = BagItemSearchBox or BankItemSearchBox
        local current = SearchText(target)
        if current ~= nil and current ~= text and type(target.SetText) == "function" then
            pcall(target.SetText, target, text)
            text = SearchText(target) or text
        end
    end
    if SearchText(self.search) ~= text then self.search:SetText(text) end
    self.syncingSearch = nil
end

function View:WatchSearch()
    if self.searchHooked or type(hooksecurefunc) ~= "function" or type(BagSearch_OnTextChanged) ~= "function" then return end
    hooksecurefunc("BagSearch_OnTextChanged", function(box) self:SyncSearch(box) end)
    self.searchHooked = true
end

function Bank:Context()
    local character, region = Suite.Inventory:Character()
    if not character then return end
    local db = Suite.Inventory:Database()
    if type(db.accountBankViews) ~= "table" then db.accountBankViews = {} end
    return character, db.accountBankViews, region
end

function Bank:RequestItem(id)
    if not self.requested[id] and C_Item and C_Item.RequestLoadItemDataByID then
        self.requested[id] = true
        C_Item.RequestLoadItemDataByID(id)
    end
end

function Bank:Scan(bankType, reader, previous, pending)
    if not self.bankOpen or not C_Bank or not C_Container or not Enum or not Enum.BankType
        or not C_Bank.CanViewBank or not C_Bank.FetchPurchasedBankTabIDs
        or not C_Bank.FetchNumPurchasedBankTabs or not C_Bank.FetchPurchasedBankTabData
        or not C_Bank.ShouldUsePlayerBagsInBank or not C_Container.GetContainerNumSlots
        or not C_Container.GetContainerItemInfo or not C_Container.GetContainerItemID then return nil, "Bank closed or required API missing" end
    local allowed, bagMode = C_Bank.CanViewBank(bankType), C_Bank.ShouldUsePlayerBagsInBank()
    if not Suite.IsReadable(allowed) or not Suite.IsReadable(bagMode) then return nil, "Restricted bank access" end
    if allowed ~= true then return nil, "Bank access unavailable" end
    if bagMode ~= true then return nil, "Bank bag mode unavailable" end
    local ids, purchased = C_Bank.FetchPurchasedBankTabIDs(bankType), C_Bank.FetchNumPurchasedBankTabs(bankType)
    local metadata = C_Bank.FetchPurchasedBankTabData(bankType)
    if not Suite.IsReadable(ids) or type(ids) ~= "table" or not Integer(purchased, 0, 32)
        or #ids ~= purchased or not Suite.IsReadable(metadata) or type(metadata) ~= "table"
        or #metadata ~= purchased or (bankType == Enum.BankType.Character and purchased == 0) then
        return nil, "Purchased bank lists incomplete"
    end
    local seen, details, snapshot = {}, {}, { schema = 1, tabs = {}, totalSlots = 0 }
    local counts = pending and {}
    local incomplete
    for _, tab in ipairs(metadata) do
        if not Suite.IsReadable(tab) or type(tab) ~= "table" or not Integer(tab.ID, 6, 1000)
            or details[tab.ID] then return nil, "Invalid bank metadata" end
        details[tab.ID] = tab
    end
    for index, bag in ipairs(ids) do
        if not Integer(bag, 6, 1000) or seen[bag] or not details[bag] then return nil, "Invalid bank container list" end
        seen[bag] = true
        local size, metadataTab = C_Container.GetContainerNumSlots(bag), details[bag]
        if not Integer(size, 0, 1000) or snapshot.totalSlots + size > 2816 then return nil, "Invalid bank capacity" end
        if size == 0 and not Suite.Inventory:IsEmptyBankBag(bankType, index) then return nil, "Bank bag capacity still loading" end
        local tab = { bag = bag, size = size, slots = {} }
        local prior = Suite.Inventory:PreviousSlots(previous, index, bag)
        tab.name = Text(metadataTab.name) and metadataTab.name or (BANK_BAG or "Bank bag")
        tab.icon = BagIcon(metadataTab.icon)
        if index > 1 and C_Bank.BankBagTypeAndIDToInvSlot then
            local inventorySlot = C_Bank.BankBagTypeAndIDToInvSlot(bankType, index)
            if Integer(inventorySlot, 0, 1000) then
                local link = GetInventoryItemLink and GetInventoryItemLink("player", inventorySlot + 1)
                if BagItemID(link) then tab.link = link end
                local texture = GetInventoryItemTexture and GetInventoryItemTexture("player", inventorySlot + 1)
                tab.icon = BagIcon(texture) or tab.icon
            end
        end
        for slot = 1, size do
            local info = (reader or C_Container.GetContainerItemInfo)(bag, slot)
            if not Suite.IsReadable(info) then return nil, "Restricted bank slot" end
            if info == nil then
                local id = C_Container.GetContainerItemID(bag, slot)
                if not Suite.IsReadable(id) then return nil, "Restricted bank slot" end
                if id ~= nil then
                    if Integer(id, 1, 2147483647) then
                        if pending then pending[id] = true end
                        self:RequestItem(id)
                    end
                    incomplete = "Occupied bank slot still loading"
                end
            else
                if type(info) ~= "table" or not Integer(info.itemID, 1, 2147483647)
                    or not Integer(info.stackCount, 1, 1000000000) then return nil, "Invalid bank item ID or count" end
                if not Suite.IsReadable(info.hyperlink) or not Suite.IsReadable(info.iconFileID) then return nil, "Restricted bank item link or icon" end
                if not Text(info.hyperlink) or not Integer(info.iconFileID, 1, 2147483647) then
                    if pending then pending[info.itemID] = true end
                    self:RequestItem(info.itemID); incomplete = "Bank item link or icon still loading"
                else
                    -- Keep the full instance link: enchants, gems and random properties matter to tooltips.
                    if tonumber(info.hyperlink:match("item:(%d+)")) ~= info.itemID then return nil, "Bank link does not match item ID" end
                    local name = Text(info.itemName) and info.itemName or info.hyperlink:match("%[(.-)%]")
                    tab.slots[slot] = Suite.Inventory:SlotRecord(info, prior and prior[slot], true, name)
                    -- Accumulate from validated, live stacks in this same walk.
                    -- Publish nothing if any slot is still loading.
                    if counts then
                        local count = (counts[info.itemID] or 0) + info.stackCount
                        if count > 1000000000 then counts = nil else counts[info.itemID] = count end
                    end
                end
            end
        end
        snapshot.tabs[#snapshot.tabs + 1] = tab
        snapshot.totalSlots = snapshot.totalSlots + size
    end
    if incomplete then return nil, incomplete end
    local now = GetServerTime and GetServerTime()
    snapshot.at = Integer(now, 1, 10000000000) and now or nil
    return snapshot, nil, counts and { items = counts, at = snapshot.at }
end

function Bank:Status()
    Suite.Print("Bank snapshots: enabled=" .. tostring(Suite.db.offlineBank == true)
        .. ", active=" .. tostring(self.active == true) .. ", open=" .. tostring(self.bankOpen == true)
        .. ", shown=" .. tostring(Visible(BankFrame)))
    local character = self:Context()
    Suite.Print("Bank character record: " .. (character and "available" or "unavailable"))
    local snapshot, reason = self:Scan(0)
    Suite.Print(snapshot and ("Bank scan complete: " .. snapshot.totalSlots .. " slots") or ("Bank scan stopped: " .. (reason or "unknown")))
end

local function CompareTabs(old, snapshot)
    if not Suite.CountWork then return end
    local changed = 0
    local tabs = type(old) == "table" and type(old.tabs) == "table" and old.tabs
    for index, tab in ipairs(snapshot.tabs) do
        local prior = tabs and tabs[index]
        local same = type(prior) == "table" and prior.bag == tab.bag and prior.size == tab.size and type(prior.slots) == "table"
            and prior.name == tab.name and prior.icon == tab.icon and prior.link == tab.link
        if same then
            for slot = 1, tab.size do
                local a, b = prior.slots[slot], tab.slots[slot]
                if a ~= b and (type(a) ~= "table" or not b or a.id ~= b.id or a.count ~= b.count or a.link ~= b.link
                    or a.isBound ~= b.isBound or a.quality ~= b.quality or a.icon ~= b.icon or a.name ~= b.name) then
                    same = false; break
                end
            end
        end
        if not same then changed = changed + 1 end
    end
    if tabs and #tabs > #snapshot.tabs then changed = changed + #tabs - #snapshot.tabs end
    if changed > 0 then Suite.CountWork("bankChangedTabs", changed)
    elseif tabs then Suite.CountWork("bankDuplicateView") end
end

-- Only native bank changes start a fresh capture of both sides. A metadata
-- retry cannot make an inaccessible bank readable or invalidate a good view.
local reasons = {
    ["Bank access unavailable"] = "Unavailable", ["Bank bag mode unavailable"] = "BagMode",
    ["Bank closed or required API missing"] = "MissingAPI", ["Purchased bank lists incomplete"] = "Tabs",
    ["Bank bag capacity still loading"] = "Capacity", ["Occupied bank slot still loading"] = "Item",
    ["Bank item link or icon still loading"] = "Artwork",
    ["Restricted bank access"] = "Restricted", ["Restricted bank slot"] = "Restricted",
    ["Restricted bank item link or icon"] = "Restricted",
}
local function CaptureSide(self, side, kind, reader, old, retry)
    local state = self.captureState[side]
    if retry and state and not state.loading then
        if Suite.CountWork then Suite.CountWork("bank" .. side .. "RetrySkip") end
        return
    end
    local pending = {}
    local view, reason, totals = self:Scan(kind, reader, old, pending)
    local status = view and "Complete" or reasons[reason] or "Invalid"
    self.captureState[side] = {
        status = status, pending = pending,
        loading = status == "Tabs" or status == "Capacity" or status == "Item" or status == "Artwork",
    }
    if Suite.CountWork then Suite.CountWork("bank" .. side .. status) end
    if totals and Suite.CountWork then Suite.CountWork("bankInlineTotals") end
    return view, totals
end

function Bank:Capture(pass, retry)
    if not Suite.db.offlineBank or not self.bankOpen then return end
    local character, accounts, region = self:Context()
    if not character then return end
    self.viewsComplete = nil
    self:CaptureLayout(character)
    local types = Enum and Enum.BankType
    if not types or not Integer(types.Character, 0, 2) or not Integer(types.Account, 0, 2) then return end
    self.captureState = self.captureState or {}
    local personal, personalTotals = CaptureSide(self, "Personal", types.Character, pass and pass.read, character.bankView, retry)
    local account, accountTotals = CaptureSide(self, "Account", types.Account, pass and pass.read, accounts[region], retry)
    local p, a = self.captureState.Personal, self.captureState.Account
    self.viewsComplete = p.status == "Complete" and a.status == "Complete"
    if Suite.CountWork then Suite.CountWork(self.viewsComplete and "bankComplete" or "bankPartial") end
    if personal then
        CompareTabs(character.bankView, personal)
        character.bankView = personal
        if personalTotals and pass then pass.personal = true end
        character.bank = personalTotals or character.bank
    end
    if account then
        CompareTabs(accounts[region], account)
        accounts[region] = account
        if accountTotals and pass then pass.account = true end
        if accountTotals then Suite.Inventory:Database().accountBanks[region] = accountTotals end
    end
    Suite.Inventory:NotifyViews(pass)
    return p.loading or a.loading
end

function Bank:CaptureLayout(character)
    if not Suite.db.offlineBank or not Visible(BankFrame) or not Suite.LiveBankReady() then return end
    local layout = ReadLayout(BankFrame)
    if character and layout then character.bankViewLayout = layout end
end

function Bank:WatchLayout()
    local frame = BankFrame
    if not frame or self.layoutFrame == frame or InCombatLockdown() or not frame.HookScript then return end
    if not Suite.LiveBankReady() then return end
    if frame.IsForbidden then
        local forbidden = frame:IsForbidden()
        if not Suite.IsReadable(forbidden) or forbidden ~= false then return end
    end
    self.layoutFrame = frame
    local function Remember()
        if Suite.db.offlineBank and frame == BankFrame and Visible(frame) then
            local character = self:Context()
            self:CaptureLayout(character)
        end
    end
    -- Remember final shown geometry independently of item-data timers. Hidden reflows are ignored.
    -- The parent builds the bag row and the child resets its item pool on show.
    -- Either may finish last. Apply the selected grid before the first paint.
    local function OpenGrid()
        if frame == BankFrame and Suite.db.bankColumns ~= 8 then self:LayoutLive() end
    end
    frame:HookScript("OnShow", function()
        OpenGrid()
        Remember()
    end)
    local panel = frame.BankPanel
    if Accessible(panel) and type(panel.HookScript) == "function" then
        panel:HookScript("OnShow", OpenGrid)
    end
    frame:HookScript("OnSizeChanged", Remember)
    for _, method in ipairs({ "SetPoint", "SetScale", "StopMovingOrSizing" }) do
        if type(frame[method]) == "function" then hooksecurefunc(frame, method, Remember) end
    end
end

function Bank:DefaultLayout()
    if Visible(BankFrame) then
        local live = ReadLayout(BankFrame)
        if live then return live end
    end
    -- A hidden bank may have been reflowed. Its last visible top edge is authoritative.
    local character = self:Context()
    if character and Layout(character.bankViewLayout) then return character.bankViewLayout end
    -- Window tools may have a saved native-bank position before BankFrame has been opened this session.
    local saved = Suite.db.windowTools and Suite.Windows.positions.BankFrame
    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    if Layout(saved) and Number(screenWidth) and screenWidth > 0 and Number(screenHeight) and screenHeight > 0 then
        local width, height = BankFrame:GetWidth(), BankFrame:GetHeight()
        if Number(width) and width > 0 and Number(height) and height > 0 then
            local scale = math.max(0.55, math.min(1.8, saved.scale))
            local limitX, limitY = math.max(0, (screenWidth - width * scale) / 2), math.max(0, (screenHeight - height * scale) / 2)
            local x = math.max(-limitX, math.min(limitX, saved.x * screenWidth))
            local y = math.max(-limitY, math.min(limitY, saved.y * screenHeight))
            return { x = (screenWidth / 2 + x - width * scale / 2) / screenWidth,
                y = (screenHeight / 2 + y + height * scale / 2) / screenHeight, scale = scale }
        end
    end
end

function Bank:PlaceView(reset)
    if not self.frame or InCombatLockdown() then return end
    if reset then self.frame.suiteManualPosition = nil end
    if self.frame.suiteDragging or not Suite.db.windowTools and self.frame.suiteManualPosition then return end
    local layout = self:DefaultLayout()
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local scale, x, y = 1, 16, -116
    if Layout(layout) and Number(width) and width > 0 and Number(height) and height > 0 then
        scale, x, y = layout.scale, layout.x * width / layout.scale, (layout.y - 1) * height / layout.scale
    elseif GetUIPanelLayoutAttribute then
        local left, top = GetUIPanelLayoutAttribute("LEFT_OFFSET"), GetUIPanelLayoutAttribute("TOP_OFFSET")
        if Number(left) then x = left end
        if Number(top) then y = top end
    end
    -- Keep the mover's reset target current even when the snapshot has its own saved placement.
    local record = Suite.Windows and Suite.Windows.tracked and Suite.Windows.tracked[FRAME_NAME]
    if record then
        record.originalScale = scale
        record.originalPoints = { { "TOPLEFT", UIParent, "TOPLEFT", x, y } }
    end
    local saved = Suite.db.windowTools and Suite.Windows.positions[FRAME_NAME]
    if record and (record.dragging or Layout(saved)) then return end
    self.frame:SetScale(scale); self.frame:ClearAllPoints()
    self.frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y)
end

function View:ViewContext(guid)
    local ok, region = pcall(function() return GetCurrentRegion and GetCurrentRegion() end)
    if not ok or not Integer(region, 1, 1000000) then return end
    if not Suite.IsReadable(guid) or type(guid) ~= "string" or #guid == 0 or #guid > 128 or guid:find("[%c|]") then return end
    local db = Suite.Inventory:Database()
    local accounts = Suite.IsReadable(db.accountBankViews) and type(db.accountBankViews) == "table" and db.accountBankViews or {}
    if guid == "account" then return { name = "Shared bank", region = region }, accounts, region end
    local character = db.characters[guid]
    if not Suite.IsReadable(character) or type(character) ~= "table" or not Integer(character.region, 1, 1000000)
        or character.region ~= region or not Text(character.name) or #character.name > 128 or character.name:find("[%c|]") then return end
    return character, accounts, region
end

function View:GetSnapshot(bankType, guid, bags)
    if not Suite.IsReadable(guid) or not Suite.IsReadable(bankType) or (bankType ~= 0 and bankType ~= 2) then return end
    local character, accounts, region
    if guid ~= nil then character, accounts, region = self:ViewContext(guid)
    elseif self.viewGUID then character, accounts, region = self:ViewContext(self.viewGUID)
    else character, accounts, region = self:Context() end
    if not character then return end
    local snapshot
    bags = bags or self.bagMode
    if bags then snapshot = character.bagView
    elseif bankType == 2 then snapshot = accounts[region] else snapshot = character.bankView end
    if not Suite.IsReadable(snapshot) or type(snapshot) ~= "table" or not Suite.IsReadable(snapshot.schema) or snapshot.schema ~= 1
        or not Integer(snapshot.totalSlots, 0, 2816) or not Suite.IsReadable(snapshot.tabs) or type(snapshot.tabs) ~= "table"
        or #snapshot.tabs > 32 then return end
    -- Validate persisted data again, before arithmetic, indexing or presentation.
    local total, seen, occupied = 0, {}, false
    for _, tab in ipairs(snapshot.tabs) do
        if not Suite.IsReadable(tab) or type(tab) ~= "table" or not Integer(tab.bag, bags and 0 or 6, bags and 5 or 1000)
            or seen[tab.bag] or not Integer(tab.size, bags and 1 or 0, 1000) or not Suite.IsReadable(tab.slots) or type(tab.slots) ~= "table" then return end
        seen[tab.bag] = true; total = total + tab.size
        for slot, item in pairs(tab.slots) do
            if not Integer(slot, 1, tab.size) or not Suite.IsReadable(item) or type(item) ~= "table"
                or not Integer(item.id, 1, 2147483647) or not Integer(item.count, 1, 1000000000)
                or not Integer(item.icon, 1, 2147483647) or not Text(item.link)
                or tonumber(item.link:match("item:(%d+)")) ~= item.id then return end
            occupied = true
        end
    end
    if total ~= snapshot.totalSlots then return end
    -- Older snapshots could record empty slots during logout while bags were unloading.
    if bags and not occupied and (not Suite.IsReadable(snapshot.inWorld) or snapshot.inWorld ~= true) then return end
    return snapshot
end

function View:Slots(snapshot, page)
    local rows, offset = {}, 0
    local first, last = (page - 1) * PAGE_SIZE + 1, page * PAGE_SIZE
    for _, tab in ipairs(snapshot.tabs) do
        for slot = 1, tab.size do
            local index = offset + slot
            if index >= first and index <= last then
                rows[#rows + 1] = { item = tab.slots[slot], bag = tab.bag, slot = slot }
            end
        end
        offset = offset + tab.size
    end
    return rows
end

function View:HideTooltip()
    if self.hovered and GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(self.hovered) then GameTooltip:Hide() end
    self.hovered = nil
end

function View:ShowTooltip(button)
    self:HideTooltip()
    local item = button.bankItem
    if not item or not Text(item.link) or not GameTooltip or not GameTooltip.SetHyperlink then return end
    self.hovered = button
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(item.link)
    GameTooltip:Show()
    if IsModifiedClick and IsModifiedClick("COMPAREITEMS") and GameTooltip_ShowCompareItem then
        GameTooltip_ShowCompareItem(GameTooltip)
    end
end

local function Font(parent, template, point, x, y)
    local text = parent:CreateFontString(nil, "OVERLAY", template)
    text:SetPoint(point, x, y)
    return text
end

function View:CreateView()
    if self.frame then return true end
    if InCombatLockdown() or (not self.bagMode and not BankFrame) then return false end
    -- Compose native visual templates only. BankFrameTemplate/BankPanelTemplate contain live bank actions.
    local frame = CreateFrame("Frame", self.frameName, UIParent, "PortraitFrameTemplate")
    self.frame = frame
    frame:SetClampedToScreen(true)
    local header = Suite.WindowDragHeader(frame, 22, 40, 54)
    header:SetFrameLevel((frame.TitleContainer or frame):GetFrameLevel() + 1)
    Suite.BindWindowDrag(frame, header, function()
        if Suite.InventorySearch then Suite.InventorySearch:WindowChanged(frame) end
    end, function() return self.bagMode or not Suite.db.windowTools end)
    header:SetShown(self.bagMode or not Suite.db.windowTools)
    frame:Hide(); frame:SetSize(480, 460)
    self:PlaceView()
    frame:SetFrameStrata("DIALOG"); frame:EnableMouse(true)
    frame:SetToplevel(true)
    frame:SetTitle(BANK or "Bank")
    frame:SetPortraitToAsset("Interface\\Icons\\INV_Misc_Bag_10")
    frame.CloseButton:SetScript("OnClick", function() frame:Hide() end)
    frame:SetScript("OnHide", function()
        self:HideTooltip(); self.viewGUID = nil
        Suite.pending[self.refreshKey] = nil
        if not self.bagMode then Suite.pending.bankSearchSync = nil end
    end)
    if UISpecialFrames then table.insert(UISpecialFrames, self.frameName) end
    local background = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    if self.bagMode then background:SetColorTexture(0.035, 0.05, 0.065, 1)
    else background:SetAtlas("bank-frame-background"); background:SetHorizTile(true); background:SetVertTile(true) end
    background:SetPoint("TOPLEFT", 0, -20); background:SetPoint("BOTTOMRIGHT", 0, 30)
    local inset = CreateFrame("Frame", nil, frame, "InsetFrameTemplate")
    inset:SetPoint("TOPLEFT", 0, -20); inset:SetPoint("BOTTOMRIGHT", 0, 30)
    if inset.Bg then inset.Bg:Hide() end
    local shadows = CreateFrame("Frame", nil, frame, "BankPanelEdgeShadowTemplate")
    shadows:SetPoint("TOPLEFT"); shadows:SetPoint("BOTTOMRIGHT", 0, 30)
    self.status = Font(frame, "GameFontHighlightSmall", "BOTTOMLEFT", 20, 14)
    Suite.Theme:PanelLabel(self.status, 11); self.status:SetWidth(438); self.status:SetJustifyH("LEFT")
    self.empty = Font(frame, "GameFontHighlight", "CENTER", 0, 0)
    Suite.Theme:PanelLabel(self.empty, 13); self.empty:SetSize(370, 80); self.empty:SetWordWrap(true)
    self.bagLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge2")
    self.bagLabel:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 43 - 480, 80)
    Suite.Theme:Font(self.bagLabel, 15)
    self.bagLabel:SetText(BAGSLOTTEXT_COLON or "Bag Slots:")
    local search = CreateFrame("EditBox", nil, frame, "SearchBoxTemplate")
    self.search = search
    search:SetSize(110, 20); search:SetPoint("TOPRIGHT", -56, -33); search:SetAutoFocus(false)
    search:SetMaxLetters(100)
    search:SetScript("OnTextChanged", function(box)
        if SearchBoxTemplate_OnTextChanged then SearchBoxTemplate_OnTextChanged(box) end
        if not self.bagMode then self:SyncSearch(box) end
        self:Refresh()
    end)
    if not self.bagMode then
        frame:SetScript("OnShow", function()
            self:WatchSearch()
            self:SyncSearch(BagItemSearchBox or BankItemSearchBox)
        end)
        self:WatchSearch()
    end
    search:SetScript("OnEscapePressed", function(box) box:ClearFocus(); frame:Hide() end)
    search:SetScript("OnEnterPressed", function(box) box:ClearFocus() end)
    if Suite.InventorySelectors then Suite.InventorySelectors:Attach(frame, self.bagMode and "savedBags" or "saved") end
    if Suite.InventorySearch then Suite.InventorySearch:Discover() end
    for index = 1, PAGE_SIZE do
        local button = CreateFrame("ItemButton", nil, frame, "WoWForeverSuiteBankSlotTemplate")
        self.buttons[index] = button
        button:SetSize(37, 37)
        button.Background = button:CreateTexture(nil, "BACKGROUND")
        button.Background:SetAllPoints(button); button.Background:SetAtlas("bags-item-bankslot64")
        -- No live bag/slot methods, item locations, pickup, use, split or receive-drag handlers.
        button:SetScript("OnEnter", function() self:ShowTooltip(button) end)
        button:SetScript("OnLeave", function() self:HideTooltip() end)
        button:SetScript("OnHide", function() if self.hovered == button then self:HideTooltip() end end)
        button:SetScript("OnClick", function()
            local item = button.bankItem
            if item and HandleModifiedItemClick and IsModifiedClick
                and (IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP")) then HandleModifiedItemClick(item.link) end
        end)
        button:Hide()
    end
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta)
        if InCombatLockdown() or not Suite.IsReadable(delta) or type(delta) ~= "number"
            or delta ~= delta or delta == 0 or math.abs(delta) == math.huge then return end
        local snapshot = self:GetSnapshot(self.bankType)
        local pages = snapshot and math.max(1, math.ceil(snapshot.totalSlots / PAGE_SIZE)) or 1
        self.page = math.max(1, math.min(pages, self.page + (delta > 0 and -1 or 1)))
        self:Refresh()
    end)
    Suite.Theme:RouteWheel(frame, frame:GetScript("OnMouseWheel"))
    return true
end

function View:Refresh()
    if not self.frame then return end
    if InCombatLockdown() then
        Suite.pending[self.refreshKey] = function()
            if Visible(self.frame) then self:Refresh() end
        end
        return
    end
    local hovered = self.hovered
    local hoverLink = hovered and hovered.bankItem and hovered.bankItem.link
    self:HideTooltip()
    if self.bankType == 2 and self.viewGUID ~= "account" then
        local account = self:GetSnapshot(2)
        if not account or account.totalSlots == 0 then self.bankType, self.page = 0, 1 end
    end
    local snapshot = self:GetSnapshot(self.bankType)
    local pages = snapshot and math.max(1, math.ceil(snapshot.totalSlots / PAGE_SIZE)) or 1
    self.page = math.max(1, math.min(self.page, pages))
    local slots = snapshot and self:Slots(snapshot, self.page) or {}
    local slotsPerPage = snapshot and math.min(snapshot.totalSlots, PAGE_SIZE) or 0
    local columns = self.bagMode and 8 or Suite.db.bankColumns
    self.frame:SetSize(GridSize(columns, slotsPerPage))
    if self.columns ~= columns then
        for index, button in ipairs(self.buttons) do PlaceSlot(button, self.frame, index, columns) end
        self.columns = columns
    end
    local title = self.bankType == 2 and (ACCOUNT_BANK_PANEL_TITLE or "Account Bank") or (BANK or "Bank")
    if self.bagMode then title = "Saved bags" end
    if self.viewGUID and self.bankType ~= 2 then
        local owner = self:ViewContext(self.viewGUID)
        if owner then title = (Text(owner.fullName) and #owner.fullName <= 128 and not owner.fullName:find("[%c|]") and owner.fullName or owner.name)
            .. (self.bagMode and " · Saved bags" or " · Saved bank") end
    end
    self.frame:SetTitle(title)
    local search = self.search:GetText()
    search = Text(search) and search:lower() or ""
    for index, button in ipairs(self.buttons) do
        local row, item = slots[index], slots[index] and slots[index].item
        button.bankItem, button.itemLink = item, item and item.link or nil
        SetItemButtonTexture(button, item and item.icon or nil)
        SetItemButtonCount(button, item and item.count or 0)
        local bound
        if item and Suite.IsReadable(item.isBound) and type(item.isBound) == "boolean" then bound = item.isBound end
        button:SetItemButtonQuality(item and Integer(item.quality, 0, 8) and item.quality or nil, button.itemLink, false, bound)
        button:GetNormalTexture():SetAtlas(item and "bank-frame-bag-slotframe" or "bank-frame-item-slotframe", false)
        button.Background:ClearAllPoints()
        if self.bankType == 2 then
            button.Background:SetAtlas("warband-bank-slot")
            button.Background:SetPoint("TOPLEFT", -6, 5); button.Background:SetPoint("BOTTOMRIGHT", 6, -7)
        else
            button.Background:SetAtlas(self.bagMode and "bags-item-slot64" or "bags-item-bankslot64")
            button.Background:SetAllPoints(button)
        end
        local name = item and (Text(item.name) and item.name or item.link) or ""
        button.searchOverlay:SetShown(search ~= "" and (not item or not name:lower():find(search, 1, true)))
        button:SetShown(row ~= nil)
        if Suite.Items and Suite.db.itemLevels then Suite.Items:Track(button, button.itemLink, true) end
    end
    self.empty:SetText(snapshot and "No slots recorded." or (self.bagMode and "Log into this character to record its bags."
        or "Visit a bank on this character to record its contents."))
    self.empty:SetShown(#slots == 0)
    local timestamp = snapshot and Integer(snapshot.at, 1, 10000000000) and date and date("%b %d, %H:%M", snapshot.at)
    self.status:SetText((self.bagMode and "Saved bags · " or "Saved bank · ") .. (timestamp or "Not recorded") .. " · View only")
    if Suite.InventorySelectors then Suite.InventorySelectors:UpdateLabels() end
    self:RefreshTabs()
    if not self.bagMode then self:RefreshBags(snapshot) else self.bagLabel:Hide() end
    Suite.Theme:RouteWheel(self.frame, self.frame:GetScript("OnMouseWheel"))
    if Suite.db.windowTools and not self.bagMode then Suite.Windows:Track(FRAME_NAME, self.frame) end
    if hovered and hoverLink and hovered.bankItem and hovered.bankItem.link == hoverLink
        and Visible(self.frame) and hovered.IsMouseOver then
        local over = hovered:IsMouseOver()
        if Suite.IsReadable(over) and over == true then self:ShowTooltip(hovered) end
    end
end

function View:RefreshTabs()
    local choices = {}
    for _, bankType in ipairs(self.bagMode and { 0 } or self.viewGUID == "account" and { 2 } or { 0, 2 }) do
        local snapshot = self:GetSnapshot(bankType)
        local pages = snapshot and math.ceil(snapshot.totalSlots / PAGE_SIZE) or 0
        if self.bagMode and pages == 1 then pages = 0
        elseif not self.bagMode and bankType == 0 then pages = math.max(1, pages) end
        for page = 1, pages do choices[#choices + 1] = { bankType = bankType, page = page } end
    end
    for index, choice in ipairs(choices) do
        local tab = self.pageTabs[index]
        if not tab then
            tab = CreateFrame("Frame", nil, self.frame, "LargeSideTabButtonTemplate")
            self.pageTabs[index] = tab
            tab:SetFillToInterior(true)
            tab:SetCustomOnMouseUpHandler(function(button, mouse, inside)
                if mouse == "LeftButton" and inside and not InCombatLockdown() then
                    self.bankType, self.page = button.bankType, button.page
                    self:Refresh()
                end
            end)
        end
        tab.bankType, tab.page = choice.bankType, choice.page
        tab:ClearAllPoints()
        if index == 1 then tab:SetPoint("TOPLEFT", self.frame, "TOPRIGHT", 3, -60)
        else tab:SetPoint("TOPLEFT", self.pageTabs[index - 1], "BOTTOMLEFT", 0, -2) end
        tab.Icon:SetTexture("Interface\\Icons\\" .. (self.bagMode and "INV_Misc_Bag_10"
            or choice.bankType == 2 and "UI_Warbands" or pageIcons[choice.page] or pageIcons[1]))
        tab.tooltipText = (self.bagMode and "Saved bags" or choice.bankType == 2 and (ACCOUNT_BANK_PANEL_TITLE or "Account Bank") or (BANK or "Bank")) .. " · " .. choice.page
        tab:SetChecked(choice.bankType == self.bankType and choice.page == self.page); tab:Show()
    end
    for index = #choices + 1, #self.pageTabs do self.pageTabs[index]:Hide() end
end

function Bank:RefreshBags(snapshot)
    local tabs = snapshot and snapshot.tabs or {}
    self.bagLabel:SetShown(#tabs > 1)
    for index = 2, #tabs do
        local button = self.bagButtons[index]
        if not button then
            button = CreateFrame("ItemButton", nil, self.frame, "WoWForeverSuiteBankBagTemplate")
            self.bagButtons[index] = button
            button:SetSize(37, 37); button:SetScale(0.75)
            button:SetScript("OnEnter", function()
                if button.bankItem then self:ShowTooltip(button); return end
                self:HideTooltip()
                if GameTooltip then
                    self.hovered = button; GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
                    GameTooltip:SetText(button.bankBagName); GameTooltip:Show()
                end
            end)
            button:SetScript("OnLeave", function() self:HideTooltip() end)
        end
        button.bankBagName = Text(tabs[index].name) and tabs[index].name or (BANK_BAG or "Bank bag")
        local bagLink = tabs[index].link
        local bagID = BagItemID(bagLink)
        button.bankItem = bagID and { link = bagLink } or nil
        button:ClearAllPoints()
        if index == 2 then button:SetPoint("TOPLEFT", self.bagLabel, "TOPRIGHT", 20, 5)
        else button:SetPoint("TOPLEFT", self.bagButtons[index - 1], "TOPLEFT", 50, 0) end
        local icon = BagIcon(tabs[index].icon)
        if not icon and bagID and C_Item and type(C_Item.GetItemIconByID) == "function" then
            local ok, itemIcon = pcall(C_Item.GetItemIconByID, bagID)
            if ok then icon = BagIcon(itemIcon) end
        end
        SetItemButtonTexture(button, icon or "Interface\\Icons\\INV_Misc_Bag_10")
        button:Show()
    end
    for index, button in pairs(self.bagButtons) do if index > #tabs then button:Hide() end end
end

function Bank:ToggleFor(guid, bankType, owner)
    if not InCombatLockdown() and Visible(self.frame) and Suite.IsReadable(guid) and Suite.IsReadable(bankType)
        and self.viewGUID == guid and self.bankType == bankType then
        self.frame:Hide()
        return true
    end
    return self:OpenFor(guid, bankType, owner)
end

function Bank:OpenFor(guid, bankType, owner)
    if not Suite.IsReadable(bankType) or not Suite.IsReadable(guid) then return false end
    bankType = bankType == nil and 0 or bankType
    if bankType ~= 0 and bankType ~= 2 then return false end
    if InCombatLockdown() then Suite.Print("Open a saved bank outside combat."); return false end
    if Visible(BankFrame) then Suite.Print("Close the live bank before opening a saved view."); return false end
    if not self:GetSnapshot(bankType, guid) then Suite.Print("No bank slot view is recorded for this selection."); return false end
    if not self:CreateView() then Suite.Print("Visit a bank once before opening its saved slot view."); return false end
    self.viewGUID, self.bankType, self.page = guid, bankType, 1
    if not owner and Suite.GUI and Suite.GUI.frame then Suite.GUI.frame:Hide() end
    self:Refresh(); self:PlaceView(); self.frame:Show(); Suite.PlaceWindow(self.frame, owner); self.frame:Raise()
    return true
end

function Bags:PlaceView()
    self.frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -16, -116)
end

function Bags:Open(guid, owner)
    if InCombatLockdown() or not self:GetSnapshot(0, guid, true) then return false end
    local fromBackpack = owner and owner ~= self.frame
    if fromBackpack and (not Visible(owner) or not CloseAllBags) then return false end
    if not self:CreateView() then return false end
    if fromBackpack then
        local right, top = owner:GetRight(), owner:GetTop()
        local scale, parentScale = owner:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if Number(right) and Number(top) and Number(scale) and scale > 0
            and Number(parentScale) and parentScale > 0 then
            local ratio = scale / parentScale
            self.frame:ClearAllPoints()
            self.frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right * ratio, top * ratio)
        end
        CloseAllBags()
        if Visible(owner) then return false end
    end
    self.viewGUID, self.page = guid, 1
    self:Refresh(); self.frame:Show(); self.frame:Raise()
    return true
end

function Bank:Toggle()
    if not Suite.db or not Suite.db.offlineBank then
        Suite.Print("The saved bank is unavailable."); return
    end
    if InCombatLockdown() then
        if Suite.pending.bankViewToggle then Suite.pending.bankViewToggle = nil
        else
            Suite.pending.bankViewToggle = function() if Suite.db.offlineBank then self:Toggle() end end
            Suite.Print("Bank view will open after combat. Press again to cancel.")
        end
        return
    end
    if Visible(BankFrame) then
        self:Capture()
        if HideUIPanel then HideUIPanel(BankFrame) end
        return
    end
    if Visible(self.frame) then self.frame:Hide(); return end
    self.viewGUID = nil
    if not self:CreateView() then Suite.Print("The bank view is unavailable on this client."); return end
    if Suite.GUI and Suite.GUI.frame then Suite.GUI.frame:Hide() end
    self:Refresh(); self:PlaceView(); self.frame:Show()
end

function Bank:Cancel()
    if self.timer then self.timer:Cancel(); self.timer = nil end
end

function Bank:RetryCapture()
    if not self.bankOpen or (self.captureRetries or 0) >= 4 then return end
    if Suite.CountWork then Suite.CountWork("bankRetryScheduled") end
    self.captureRetries = (self.captureRetries or 0) + 1
    self:Schedule(0.5, true)
end

function Bank:Schedule(delay, retry, follow)
    if self.timer then
        if not retry then self.retryOnly = false end
        if Suite.CountWork then Suite.CountWork("bankCaptureMerged") end
        return
    end
    self.retryOnly = retry
    if not Suite.db.offlineBank or not C_Timer or not C_Timer.NewTimer then return end
    local function Run(pass)
        self.timer = nil
        if pass and pass.read and Suite.CountActivity then Suite.CountActivity("bankSharedPass") end
        if not Suite.db.offlineBank then return end
        if self.bankOpen then self:WatchLayout() end
        if self:Capture(pass, self.retryOnly) then self:RetryCapture() end
        if Visible(self.frame) then self:Refresh() end
    end
    if delay then self.timer = C_Timer.NewTimer(delay, function() Run() end)
    else self.timer = Suite.Inventory:QueueRead(Run, true, follow and 0.30 or nil) end
end

function Bank:OnEvent(event, id)
    if not Suite.db.offlineBank then return end
    local follow = event == "BAG_UPDATE_DELAYED" and self.bankOpen and self.captureState
        and self.captureState.Personal and self.captureState.Personal.status == "Complete"
    if event == "ITEM_DATA_LOAD_RESULT" then
        local states = self.bankOpen and self.captureState
        local personal, account = states and states.Personal, states and states.Account
        local known = Integer(id, 1, 2147483647)
        local matches = personal and (known and personal.pending[id] or not known and next(personal.pending))
            or account and (known and account.pending[id] or not known and next(account.pending))
        local visible = Visible(self.frame)
        if Suite.CountItemLoad then Suite.CountItemLoad("OfflineBank", matches or visible) end
        if Suite.CountWork and self.bankOpen then
            Suite.CountWork(matches and "bankPendingLoad" or "bankLoadFiltered")
        end
        if not matches and not visible then return end
    elseif event ~= "MODIFIER_STATE_CHANGED" then
        self.viewsComplete, self.captureState = nil, nil
    end
    if event == "MODIFIER_STATE_CHANGED" then
        if self.hovered and self.hovered.bankItem then self:ShowTooltip(self.hovered) end
        return
    elseif event == "BANKFRAME_OPENED" then
        if Suite.db.bankColumns ~= 8 then
            -- Cover a late-loaded bank or the first visit after the free tab grant.
            self:WatchLayout()
            if Visible(BankFrame) then self:LayoutLive() end
            self:QueueLayout()
        end
        self.bankOpen, self.requested = true, {}
        if self.frame then self.frame:Hide() end
    elseif event == "BANK_TABS_CHANGED" and Suite.db.bankColumns ~= 8 then
        -- RefreshBagButtons recycles the anchors even if the item page is unchanged.
        self:QueueLayout()
    elseif event == "BANKFRAME_CLOSED" then
        -- The close event can arrive after the client has already cleared its bank containers.
        if self.widePanel then self:QueueLayout() end
        self.bankOpen = false; self:Cancel(); return
    elseif event == "PLAYER_LOGOUT" then self:Cancel(); self:Capture(); return
    elseif event == "PLAYER_ENTERING_WORLD" then
        self.bankOpen = Visible(BankFrame)
        Suite.AfterCombat("bankOwner", function()
            if Suite.db.offlineBank then Suite.Inventory:Character() end
        end)
        if self.frame then self.frame:Hide() end
    end
    if event ~= "ITEM_DATA_LOAD_RESULT" then self.captureRetries = 0 end
    if self.bankOpen or Visible(self.frame) then
        if Suite.CountActivity then Suite.CountActivity("bankTrigger_" .. event) end
        self:Schedule(nil, event == "ITEM_DATA_LOAD_RESULT", follow)
    end
end

function Bank:Apply()
    local wide = Suite.db.bankColumns ~= 8
    if wide and not self.gridRegistered and EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("BankPanelMixin.PageInfoChanged", self.QueueLayout, self)
        self.gridRegistered = true
    elseif not wide and self.gridRegistered then
        EventRegistry:UnregisterCallback("BankPanelMixin.PageInfoChanged", self)
        self.gridRegistered = nil
    end
    if self.gridColumns ~= Suite.db.bankColumns then
        self.gridColumns = Suite.db.bankColumns
        if wide or self.widePanel then self:QueueLayout() end
        if Visible(self.frame) then self:Refresh() end
    end
    local header = self.frame and self.frame.suiteDragHeader
    if header then
        Suite.AfterCombat("bankWindowHeader", function()
            header:SetShown(not Suite.db.windowTools)
        end)
    end
    -- This named, non-secure click target is required by Blizzard's CLICK keybinding dispatcher.
    Suite.AfterCombat("bankBinding", function()
        if not self.bindingButton then
            self.bindingButton = CreateFrame("Button", "WoWForeverSuiteBankToggleButton", UIParent)
            self.bindingButton:RegisterForClicks("LeftButtonUp")
            self.bindingButton:SetScript("OnClick", function() self:Toggle() end)
            self.bindingButton:Hide()
        end
    end)
    if not Suite.db.offlineBank then
        self:Cancel()
        Suite.pending.bankViewToggle, Suite.pending.bankViewEnable = nil, nil
        Suite.pending.bankOwner = nil
        if self.events then self.events:UnregisterAllEvents() end
        self:HideTooltip(); Suite.pending.bankViewRefresh = nil
        if self.frame then self.frame:Hide() end
        self.active, self.bankOpen, self.requested = nil, nil, {}
        self.captureState, self.retryOnly = nil, nil
        return
    end
    Suite.AfterCombat("bankViewEnable", function()
        if not Suite.db.offlineBank or self.active then return end
        if not self.events then
            self.events = CreateFrame("Frame")
            self.events:SetScript("OnEvent", function(_, event, id) self:OnEvent(event, id) end)
        end
        for _, event in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "BAG_UPDATE_DELAYED",
            "PLAYERBANKSLOTS_CHANGED", "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", "BANK_TABS_CHANGED",
            "BANK_TAB_SETTINGS_UPDATED", "ITEM_DATA_LOAD_RESULT", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT",
            "MODIFIER_STATE_CHANGED", "PLAYER_REGEN_ENABLED" }) do self.events:RegisterEvent(event) end
        self.active, self.bankOpen = true, Visible(BankFrame)
        -- Login records the owner even when that character has never visited a bank.
        Suite.Inventory:Character()
        self:WatchLayout()
        self.captureRetries = 0
        if self:Capture() then self:RetryCapture() end
    end)
end
