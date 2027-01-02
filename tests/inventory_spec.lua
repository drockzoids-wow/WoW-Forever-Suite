local Suite, equal, Frame, SetCombat = ...
local inventory, tips = Suite.Inventory, Suite.Tooltips
local old = { CreateFrame = CreateFrame, C_Timer = C_Timer, C_Container = C_Container, C_Bank = C_Bank,
    UnitGUID = UnitGUID, UnitName = UnitName, UnitClass = UnitClass, GetNormalizedRealmName = GetNormalizedRealmName,
    GetRealmName = GetRealmName, GetCurrentRegion = GetCurrentRegion, GetServerTime = GetServerTime,
    NUM_TOTAL_EQUIPPED_BAG_SLOTS = NUM_TOTAL_EQUIPPED_BAG_SLOTS, NUM_BAG_SLOTS = NUM_BAG_SLOTS,
    BankFrame = BankFrame, Enum = Enum, RAID_CLASS_COLORS = RAID_CLASS_COLORS, CLASS_ICON_TCOORDS = CLASS_ICON_TCOORDS,
    GetInventoryItemID = GetInventoryItemID }
local oldDB, oldPending = Suite.db, Suite.pending
local bags, timers, calls, frames = {}, {}, 0, 0
local identity = { guid = "Player-1-1", name = "First", realm = "RealmA", class = "MAGE", region = 110 }
local viewable, tabIDs, purchased = {}, { [0] = { 6, 7 }, [2] = { 13 } }, { [0] = 2, [2] = 1 }
local now = 100
local function Item(id, count) return { itemID = id, stackCount = count } end
local function Flush()
    local queued = timers; timers = {}
    for _, timer in ipairs(queued) do if not timer.cancelled then timer.callback() end end
end
local function TimerCount()
    local count = 0
    for _, timer in ipairs(timers) do if not timer.cancelled then count = count + 1 end end
    return count
end
local function Fire(event, ...) inventory.events.OnEvent(inventory.events, event, ...) end
local function Hover(data, tooltip)
    tooltip = tooltip or Frame()
    tips:Item(tooltip, data)
    return tooltip
end
local function HasLine(tooltip, label)
    for _, line in ipairs(tooltip.lines) do
        if line[1]:gsub("|T.-|t%s*", "") == label then return line end
    end
end
Suite.db, Suite.pending = Suite.InitializeDB(nil), {}
inventory.active, inventory.events, inventory.timer, inventory.guid, inventory.bankOpen = nil, nil, nil, nil, nil
CreateFrame = function(...)
    assert(not InCombatLockdown(), "inventory frame creation must defer during combat")
    frames = frames + 1
    local frame = old.CreateFrame(...)
    frame.registered = {}
    frame.RegisterEvent = function(self, event) self.registered[event] = true end
    frame.UnregisterAllEvents = function(self) self.registered = {} end
    return frame
end
C_Timer = { NewTimer = function(_, callback)
    local timer = { callback = callback, Cancel = function(self) self.cancelled = true end }
    timers[#timers + 1] = timer
    return timer
end }
UnitGUID = function() return identity.guid end
UnitName = function() return identity.name end
UnitClass = function() return identity.class, identity.class end
GetNormalizedRealmName = function() return identity.realm end
GetCurrentRegion = function() return identity.region end
GetServerTime = function() return now end
NUM_TOTAL_EQUIPPED_BAG_SLOTS, NUM_BAG_SLOTS = 5, 4
Enum = { BankType = { Character = 0, Account = 2 }, TooltipDataType = old.Enum.TooltipDataType }
RAID_CLASS_COLORS = { MAGE = { r = 0.4, g = 0.8, b = 1 } }
CLASS_ICON_TCOORDS = { MAGE = { 0.25, 0.49609375, 0, 0.25 } }
BankFrame = Frame(); BankFrame:Hide()
local equipped = {}
local function EquippedBag(_, slot) return equipped[slot - 20] end
GetInventoryItemID = EquippedBag
C_Container = {
    ContainerIDToInventoryID = function(bag) return 20 + bag end,
    GetContainerNumSlots = function(bag) calls = calls + 1; return bags[bag] and bags[bag].slots or 0 end,
    GetContainerItemInfo = function(bag, slot) return bags[bag] and bags[bag][slot] end,
    GetContainerItemID = function(bag, slot) return bags[bag] and bags[bag].pending and bags[bag].pending[slot] end,
}
C_Bank = {
    CanViewBank = function(kind) return viewable[kind] or false end,
    FetchPurchasedBankTabIDs = function(kind) return tabIDs[kind] end,
    FetchNumPurchasedBankTabs = function(kind) return purchased[kind] end,
}
bags[0] = { slots = 3, Item(6948, 1), Item(100, 7), Item(100, 5) }
bags[5] = { slots = 1, Item(100, 3) }
bags[6] = { slots = 2, Item(100, 10), Item(6948, 1) }
bags[7] = { slots = 1, Item(100, 20) }
bags[13] = { slots = 1, Item(100, 50) }
equal(Suite.db.itemInventory, true, "recorded inventory starts on")
Suite.db.itemInventory, Suite.db.inventorySearch = false, false
inventory:Apply()
equal(frames, 0, "disabled inventory constructs no frames")
equal(calls, 0, "disabled inventory does not scan bags")
equal(Hover({ id = 100 }).lines[1], nil, "disabled inventory adds no tooltip lines")

Suite.db.itemInventory = true
for _, region in ipairs({ 0, -1, 110.5, math.huge, { secret = true } }) do
    identity.region = region; inventory:Refresh()
    equal(next(Suite.db.inventory.characters), nil, "invalid or restricted region cannot become a saved inventory scope")
end
identity.region = nil; inventory:Refresh()
equal(next(Suite.db.inventory.characters), nil, "missing region remains unavailable without inventing a scope")
identity.region = 110
SetCombat(true); inventory:Apply()
equal(frames, 0, "first enable defers construction during combat")
equal(type(Suite.pending.inventory), "function", "first combat enable queues one initializer")
Suite.db.itemInventory = false; inventory:Apply()
equal(Suite.pending.inventory, nil, "disable cancels deferred enable")
Suite.db.itemInventory = true
SetCombat(false); inventory:Apply()
local first = Suite.db.inventory.characters[identity.guid]
equal(type(first), "table", "live beta region 110 must not prevent recording the current character")
equal(first.region, 110, "preserve the actual beta region rather than mapping it to a guessed region")
equal(first.bags.items[100], 15, "duplicate stacks and reagent bag combine actual item quantities")
equal(first.bags.items[6948], 1, "all item types including hearthstones are tracked")
equal(first.bank, nil, "unvisited banks remain unknown")
equal(first.bags.at, now, "snapshots record a readable server timestamp")
equal(inventory.events.registered.PLAYER_LOGOUT, true, "logout flushes the current character")
local initial = Hover({ id = 100 })
do
    local detail, shift = Suite.db.inventoryDetail, IsShiftKeyDown
    Suite.db.inventoryDetail = "total"
    local short = Hover({ id = 100 })
    equal(HasLine(short, "Inventory")[2], "|cff80bfffKnown total:|r 15", "totals mode preserves incomplete status")
    equal(HasLine(short, "First"), nil, "totals mode omits owners")
    Suite.db.inventoryDetail = "shift"
    for _, state in ipairs({ false, { secret = true } }) do
        IsShiftKeyDown = function() return state end
        local compact = Hover({ id = 100 })
        equal(HasLine(compact, "First"), nil, "released or unreadable Shift hides owners")
        equal(HasLine(compact, "Inventory")[2], "|cff80bfffKnown total:|r 15", "Shift mode retains known totals")
    end
    IsShiftKeyDown = function() return true end
    equal(HasLine(Hover({ id = 100 }), "First") ~= nil, true, "Shift reveals owner rows on hover")
    IsShiftKeyDown = function() return false end
    equal(HasLine(Hover({ id = 100 }), "First"), nil, "next hover after releasing Shift hides owners")
    Suite.db.inventoryDetail, IsShiftKeyDown = detail, shift
end
equal(HasLine(initial, "Inventory")[2], "|cff80bfffKnown total:|r 15", "unknown bank gives a known subtotal with blue label and white value")
equal(HasLine(initial, "First")[2], "|cff80bfffBags:|r 15", "unvisited bank is hidden without a question mark or trailing comma")
equal(HasLine(initial, "First")[1]:find("UI-CharacterCreate-Classes:16:16:0:0:256:256:64:127:0:64", 1, true) ~= nil,
    true, "character icon uses the native class texture and coordinates")
equal(#initial.lines, 3, "single-character inventory stays compact without explanatory footer lines")
local recordedBags = first.bags
first.bags, first.bank = nil, { items = { [100] = 12 } }
local bankOnly = Hover({ id = 100 })
equal(HasLine(bankOnly, "First")[2], "|cff80bfffBank:|r 12", "recorded bank remains visible when bags have not been recorded")
equal(HasLine(bankOnly, "Inventory")[2], "|cff80bfffKnown total:|r 12", "hidden unknown bags still keep the total incomplete")
first.bags = recordedBags
for _, invalidBank in ipairs({ { secret = true }, {}, { items = { [100] = { secret = true } } } }) do
    first.bank = invalidBank
    equal(HasLine(Hover({ id = 100 }), "First")[2], "|cff80bfffBags:|r 15", "unreadable or incomplete bank data stays hidden")
end
first.bank = nil
local lineCount = #initial.lines
Hover({ id = 100 }, initial)
equal(#initial.lines, lineCount, "repeated tooltip post-calls add inventory only once")
initial.OnTooltipCleared(initial); initial.lines = {}
Hover({ hyperlink = "|Hitem:6948:0|h[Hearthstone]|h" }, initial)
equal(HasLine(initial, "First")[2], "|cff80bfffBags:|r 1", "tooltip reuse resolves hyperlink IDs and keeps an unvisited bank hidden")
local shopping = Frame(); shopping.GetItem = nil
Hover({ id = 100 }, shopping)
equal(HasLine(shopping, "Inventory") ~= nil, true, "comparison tooltip needs no GetItem method")
equal(#Hover({ id = 9999 }).lines, 0, "unowned items do not add an empty inventory section")
equal(#Hover({ id = { secret = true } }).lines, 0, "restricted tooltip IDs are ignored")
equal(#Hover({ secret = true }).lines, 0, "restricted tooltip records are ignored")
equal(#Hover(123).lines, 0, "malformed tooltip data is ignored")
equal(#Hover({ hyperlink = "spell:100" }).lines, 0, "non-item links do not masquerade as an inventory item")
local colored = Frame()
colored.AddDoubleLine = function(self, left, right, r, g, b, rr, rg, rb)
    self.lines[#self.lines + 1] = { left, right, r, g, b, rr, rg, rb }
end
Hover({ id = 100 }, colored)
equal(HasLine(colored, "First")[3], 0.4, "character row uses native class color")
equal(HasLine(colored, "First")[6], 1, "quantity text uses a white base color")
equal(HasLine(colored, "Inventory")[3], 1, "inventory heading uses gold red component")
equal(HasLine(colored, "Inventory")[4], 0.82, "inventory heading uses gold green component")
local coords = CLASS_ICON_TCOORDS.MAGE
for _, invalid in ipairs({ { secret = true }, { 0, { secret = true }, 0, 1 }, { 0, math.huge, 0, 1 }, { -1, 1, 0, 1 } }) do
    CLASS_ICON_TCOORDS.MAGE = invalid
    equal(HasLine(Hover({ id = 100 }), "First")[1], "First", "unavailable or restricted icon coordinates fall back to a readable name")
end
CLASS_ICON_TCOORDS.MAGE = coords
local classColor = RAID_CLASS_COLORS.MAGE
RAID_CLASS_COLORS.MAGE = { r = { secret = true }, g = 0.8, b = 1 }
colored.OnTooltipCleared(colored); colored.lines = {}; Hover({ id = 100 }, colored)
equal(HasLine(colored, "First")[3], 1, "restricted class color falls back to native gold")
RAID_CLASS_COLORS.MAGE = classColor
local getInfo = Suite.Items.GetInfo
Suite.Items.GetInfo = function() return { equipLoc = "INVTYPE_HEAD", level = 20, classID = 4, subclassID = 1 } end
Suite.db.itemTooltipLevels = true
local gear = Hover({ id = 100 })
equal(gear.lines[1][1], "Item Level 20", "equipment annotations precede inventory footer")
local inventoryIndex
for index, line in ipairs(gear.lines) do if line[1] == "Inventory" then inventoryIndex = index end end
equal(inventoryIndex ~= nil and inventoryIndex > 1, true, "inventory footer follows item-level details")
Suite.Items.GetInfo = getInfo
Suite.db.itemTooltipLevels = false
local initialized = tips.initialized
tips.initialized = nil
SetCombat(true); tips:Apply()
equal(type(Suite.pending.tooltipInitialize), "function", "first tooltip hooks defer during combat")
local beforeTooltipFrames = frames
Suite.db.itemInventory = false; tips:Apply()
equal(Suite.pending.tooltipInitialize, nil, "disable cancels deferred inventory tooltip hooks")
equal(frames, beforeTooltipFrames, "combat initialization creates no tooltip event frame")
tips.initialized, Suite.db.itemInventory = initialized, true
SetCombat(false)

viewable[0], viewable[2] = true, true
local bankIDs = tabIDs[0]
tabIDs[0], purchased[0] = {}, 0
Fire("BANKFRAME_OPENED"); Flush()
equal(first.bank, nil, "zero character bank tabs keep a first visit unrecorded")
tabIDs[0], purchased[0] = bankIDs, 2
Fire("BANK_TABS_CHANGED"); Flush()
equal(first.bank.items[100], 30, "all purchased character bank tabs combine")
equal(Suite.db.inventory.accountBanks[110].items[100], 50, "shared bank is stored once per region")
equal(inventory:Summary(100).total, 95, "bags character bank and account bank sum once")
equal(HasLine(Hover({ id = 100 }), "First")[2], "|cff80bfffBags:|r 15, |cff80bfffBank:|r 30", "visiting the bank reveals its recorded positive count")
equal(HasLine(Hover({ id = 100 }), "Warband")[2], "|cff80bfffBank:|r 50", "shared bank has a separate ZoidsTools-style row")
equal(HasLine(Hover({ id = 100 }), "Inventory")[2], "|cff80bfffTotal:|r 95", "complete sampled character data gets a total")
local recordedAccount = Suite.db.inventory.accountBanks[110]
local initialBank, accountIDs = first.bank, tabIDs[2]
tabIDs[0], purchased[0], tabIDs[2], purchased[2] = {}, 0, {}, 0
Fire("BANK_TABS_CHANGED"); Flush()
equal(first.bank, initialBank, "zero character bank tabs preserve recorded inventory counts")
equal(next(Suite.db.inventory.accountBanks[110].items), nil, "a viewable zero-tab shared bank can be recorded as empty")
tabIDs[0], purchased[0], tabIDs[2], purchased[2] = bankIDs, 2, accountIDs, 1
Fire("BANK_TABS_CHANGED"); Flush()
local equippedBankBag = nil
C_Bank.ShouldUsePlayerBagsInBank = function() return true end
C_Bank.BankBagTypeAndIDToInvSlot = function(kind, index)
    equal(kind, 0, "aggregate empty bank bag uses personal type")
    equal(index, 2, "aggregate empty bank bag uses purchased index")
    return 67
end
GetInventoryItemID = function(_, slot)
    equal(slot, 68, "aggregate empty bank bag uses native inventory mapping")
    return equippedBankBag
end
bags[7].slots = 0
equal(inventory:ScanBank(0).items[100], 10, "aggregate captures bank with purchased unequipped bag")
equippedBankBag = 123
equal(inventory:ScanBank(0), nil, "aggregate preserves old counts while equipped bag loads")
equippedBankBag = { secret = true }
equal(inventory:ScanBank(0), nil, "aggregate rejects restricted bank bag equipment")
bags[7].slots = 1
C_Bank.ShouldUsePlayerBagsInBank, C_Bank.BankBagTypeAndIDToInvSlot = nil, nil
GetInventoryItemID = EquippedBag
Suite.db.inventory.accountBanks[110] = nil
equal(inventory:Summary(100).incomplete, true, "unrecorded shared bank keeps the inventory total incomplete")
equal(HasLine(Hover({ id = 100 }), "Inventory")[2], "|cff80bfffKnown total:|r 45", "unknown shared bank is disclosed beside the known inventory count")
equal(HasLine(Hover({ id = 100 }), "Warband"), nil, "unrecorded shared bank has no placeholder row")
Suite.db.inventory.accountBanks[110] = { items = {} }
equal(inventory:Summary(100).incomplete, false, "recorded empty shared bank is distinct from an unknown bank")
equal(HasLine(Hover({ id = 100 }), "Inventory")[2], "|cff80bfffTotal:|r 45", "recorded empty shared bank allows a complete total")
Suite.db.inventory.accountBanks[110] = recordedAccount
local lastBank, lastAccount = first.bank, Suite.db.inventory.accountBanks[110]
Fire("BANKFRAME_CLOSED")
bags[6], bags[7], bags[13] = nil, nil, nil
Flush()
equal(first.bank, lastBank, "closing bank cannot erase its last snapshot")
equal(Suite.db.inventory.accountBanks[110], lastAccount, "closing bank retains the shared snapshot")
do
    local runs, start = 0, #timers
    inventory:QueueRead(function() runs = runs + 1 end)
    inventory:MarkExit()
    Fire("BAG_UPDATE_DELAYED")
    equal(#timers - start, 2, "loot extends the pending exit pass once")
    timers[start + 1].callback()
    equal(runs, 0, "superseded exit timer cannot refresh early")
    Flush()
    equal(runs, 1, "loot and exit share a single reader")
end
do
    local runs = 0
    inventory:QueueRead(function() runs = runs + 1 end, true)
    inventory:MarkWorldEntry()
    Flush()
    equal(runs, 1, "bank capture does not wait for a second entry timer")
end
do
    local calls, prior = 0, Suite.BagSort.Remaining
    Suite.BagSort.Remaining = function() return 0.15 end
    inventory:QueueRead(function() calls = calls + 1 end)
    Flush()
    equal(calls, 0, "a pending inventory read waits for sort settlement")
    inventory:QueueRead(function() calls = calls + 1 end)
    Flush()
    equal(calls, 2, "late readers join the bounded sort pass without another delay")
    inventory:QueueRead(function() calls = calls + 1 end, true)
    Flush()
    equal(calls, 3, "bank capture bypasses the sorting delay")
    Suite.BagSort.Remaining = prior
end
local beforeBurst = #timers
for _ = 1, 500 do Fire("BAG_UPDATE_DELAYED") end
equal(#timers - beforeBurst, 2, "a loot burst gets at most one extension")
timers[beforeBurst+1].callback()
equal(TimerCount(), 1, "a late original callback leaves the extended pass pending")
equal(TimerCount(), 1, "inventory event bursts share one cancellable timer")
bags[0][2].stackCount = 2; bags[0][3] = nil
Flush()
equal(first.bags.items[100], 5, "consuming and removing stacks replaces rather than accumulates counts")
equal(TimerCount(), 0, "inventory has no idle rescan timer")
SetCombat(true)
local beforeCombatFrames = frames
Fire("BAG_UPDATE_DELAYED"); Flush()
equal(first.bags.items[100], 5, "readable inventory refreshes during combat")
equal(frames, beforeCombatFrames, "combat inventory refresh creates no frames")
SetCombat(false)
local lastBags = first.bags
local backpackSize = bags[0].slots
bags[0].slots = 0
Fire("BAG_UPDATE_DELAYED"); Flush()
equal(first.bags, lastBags, "unloaded backpack preserves the last complete aggregate snapshot")
equal(inventory:ScanContainers({ 0, 5 }), nil, "zero backpack capacity is incomplete even when another bag is readable")
Suite.db.supplyChecklist = true
equal(Suite.SupplyChecklist:Counts(), nil, "unloaded backpack cannot create false checklist shortages")
bags[0].slots = backpackSize
equal(Suite.SupplyChecklist:Counts()[100], 5, "readable backpack restores complete checklist quantities")
Suite.db.supplyChecklist = false
equal(inventory:ScanContainers({ 1 }).items[100], nil, "unequipped optional bag remains a valid empty container")
Fire("BAG_UPDATE_DELAYED"); Flush()
equal(first.bags.items[100], 5, "readable backpack resumes aggregate capture")
lastBags = first.bags
bags[0].pending = { [3] = 888 }
Fire("BAG_UPDATE_DELAYED"); Flush()
equal(first.bags, lastBags, "occupied slot with loading data preserves complete previous bags")
for i = 1, 100 do Fire("ITEM_DATA_LOAD_RESULT", 900 + i) end
equal(TimerCount(), 0, "unrelated metadata bursts leave the known blocking slot pending")
Fire("ITEM_DATA_LOAD_RESULT", 888)
equal(TimerCount(), 1, "matching load retries the blocked inventory read")
Flush()
bags[0].pending = nil
bags[0][3] = Item(888, 4)
Fire("ITEM_DATA_LOAD_RESULT"); Flush()
equal(first.bags.items[888], 4, "later item data refresh completes the snapshot")
for _, invalid in ipairs({ { secret = true }, Item({ secret = true }, 1), Item(100, { secret = true }),
    Item(100, 0), Item(100, 1.5), Item(100, math.huge), Item(0, 1), "invalid" }) do
    lastBags = first.bags; bags[0][1] = invalid
    Fire("BAG_UPDATE_DELAYED"); Flush()
    equal(first.bags, lastBags, "invalid or restricted container data never saves partial counts")
end
bags[0][1] = Item(6948, 1)
local slotFunction = C_Container.GetContainerNumSlots
C_Container.GetContainerNumSlots = function() return { secret = true } end
Fire("BAG_UPDATE_DELAYED"); Flush()
equal(first.bags, lastBags, "restricted slot count retains the complete snapshot")
C_Container.GetContainerNumSlots = slotFunction

bags[6] = { slots = 1, Item(100, 9) }; bags[7] = { slots = 1 }; bags[13] = { slots = 1, Item(100, 50) }
Fire("BANKFRAME_OPENED"); Flush()
do
    for _, bag in ipairs({ bags[0], bags[5] }) do
        for _, item in ipairs(bag) do
            item.hyperlink, item.iconFileID = "item:" .. item.itemID, 101
        end
    end
    bags[7].pending = { [1] = 12345 }
    Fire("PLAYERBANKSLOTS_CHANGED"); Flush()
    local saved = first.bags
    for i = 1, 279 do Fire("ITEM_DATA_LOAD_RESULT", i) end
    equal(TimerCount(), 0, "unrelated metadata skips bank totals")
    bags[7].pending = nil
    Fire("ITEM_DATA_LOAD_RESULT", 12345)
    equal(TimerCount(), 1, "matching metadata wakes blocked totals")
    Flush()
    equal(first.bags, saved, "bank metadata skips completed carried bags")
end
lastBank = first.bank
for _, invalidIDs in ipairs({ { 6 }, { 6, 6 }, { 0, 7 }, { { secret = true }, 7 }, { secret = true } }) do
    tabIDs[0] = invalidIDs; Fire("BANK_TABS_CHANGED"); Flush()
    equal(first.bank, lastBank, "incomplete duplicate invalid or restricted bank tab list retains snapshot")
end
tabIDs[0] = { 6, 7 }
bags[7].slots = 0; Fire("BANK_TABS_CHANGED"); Flush()
equal(first.bank, lastBank, "unloaded purchased bank tab cannot erase bank contents")
bags[7].slots = 1
viewable[0] = { secret = true }; Fire("BANK_TABS_CHANGED"); Flush()
equal(first.bank, lastBank, "restricted bank view permission prevents scanning")
viewable[0] = true
bags[6][1] = nil; Fire("PLAYERBANKSLOTS_CHANGED"); Flush()
equal(first.bank.items[100], nil, "confirmed empty bank clears previous item counts")
equal(HasLine(Hover({ id = 100 }), "First")[2], "|cff80bfffBags:|r 5", "confirmed zero bank quantity is omitted from the compact row")
equal(HasLine(Hover({ id = 100 }), "Warband")[1]:find("Spell_Fire_Fire:16:16", 1, true) ~= nil,
    true, "shared bank retains the reference's native fire icon")
Fire("BANKFRAME_CLOSED"); Flush()

identity = { guid = "Player-2-2", name = "First", realm = "RealmB", class = "MAGE", region = 110 }
bags[0] = { slots = 1, Item(100, 2) }; bags[5] = nil
Fire("PLAYER_ENTERING_WORLD"); Flush()
equal(inventory:Summary(100).total, 57, "alt bags add to saved first-character bags and one shared bank")
local altTip = Hover({ id = 100 })
equal(altTip.lines[3], HasLine(altTip, "First-RealmB"), "current character appears first")
equal(HasLine(altTip, "First-RealmA") ~= nil, true, "same character names on different realms remain distinct")
local records = Suite.db.inventory.characters
records["Player-blank-realm"] = { name = "First", region = 110, bags = { at = now, items = { [100] = 3 } } }
equal(inventory:Summary(100).total, 60, "same-name alts with known and blank realms both contribute to the total")
records["Player-blank-realm"] = nil
identity.name = "Renamed"; inventory:Refresh()
equal(Suite.db.inventory.characters[identity.guid].name, "Renamed", "stable GUID updates metadata after rename")
equal(HasLine(Hover({ id = 100 }), "First") ~= nil, true, "realm suffix disappears when character names are unique")
equal(HasLine(Hover({ id = 100 }), "Renamed") ~= nil, true, "unique current character also uses a short name")
local snapshot = Suite.Copy(Suite.db.inventory)
Suite.db = Suite.InitializeDB({ itemInventory = true, inventory = snapshot })
equal(inventory:Summary(100).total, 57, "plain saved snapshots survive database initialization")
identity.region = 2; inventory:Refresh()
equal(inventory:Summary(100).total, 2, "other-region characters and shared banks do not enter this region's total")
identity.guid = { secret = true }
local charactersBefore = Suite.db.inventory.characters
Fire("PLAYER_ENTERING_WORLD"); Flush()
equal(Suite.db.inventory.characters, charactersBefore, "restricted identity does not become a saved key")
equal(TimerCount(), 0, "inaccessible identity does not leave a retry loop")
identity.guid = "Player-2-2"
bags[0][1].hyperlink, bags[0][1].iconFileID = "item:100:321", 1100
inventory:Refresh()
local lastOwner = Suite.db.inventory.characters[identity.guid]
do
    equipped[1] = 999
    bags[1] = { slots = 1, { itemID = 101, stackCount = 20, hyperlink = "item:101", iconFileID = 101 } }
    Fire("BAG_UPDATE_DELAYED"); Flush()
    local counts, view = lastOwner.bags, lastOwner.bagView
    equal(counts.items[101], 20, "equipped bag supplies are recorded")
    equal(view.tabs[2].slots[1].count, 20, "equipped bag slots are recorded")
    bags[1].slots = 0
    Fire("BAG_UPDATE_DELAYED"); Flush()
    equal(lastOwner.bags, counts, "loading bag cannot replace saved counts")
    equal(lastOwner.bagView, view, "loading bag cannot replace saved slots")
    equipped[1] = { secret = true }
    equal(inventory:ScanContainers({0, 1}), nil, "restricted equipment cannot prove an empty bag slot")
    GetInventoryItemID = nil
    equal(inventory:ScanBagView({0, 1}), nil, "missing equipment API preserves saved slots")
    GetInventoryItemID = EquippedBag
    equipped[1], bags[1] = nil, nil
    Fire("BAG_UPDATE_DELAYED"); Flush()
    equal(lastOwner.bags.items[101], nil, "removing the bag updates counts")
    equal(#lastOwner.bagView.tabs, 1, "removing the bag updates slots")
end
local lastBags, lastSlots = lastOwner.bags, lastOwner.bagView
Fire("BAG_UPDATE_DELAYED")
local lastItem = bags[0][1]
bags[0][1] = nil
Fire("PLAYER_LOGOUT")
equal(lastOwner.bags, lastBags, "logout preserves in-world counts when readable bags become empty")
equal(lastOwner.bagView, lastSlots, "logout preserves in-world slots when readable bags become empty")
equal(lastSlots.tabs[1].slots[1].count, 2, "the previous in-world slot remains populated")
equal(TimerCount(), 0, "logout cancels the queued worker")
Fire("BAG_UPDATE_DELAYED"); Flush()
equal(lastOwner.bagView, lastSlots, "late bag updates after logout cannot overwrite the snapshot")
bags[0][1] = lastItem
Fire("PLAYER_ENTERING_WORLD")
Suite.db.itemInventory, Suite.db.inventorySearch = false, false
inventory:Apply()
equal(TimerCount(), 0, "tearing down inventory consumers cancels pending work")
equal(next(inventory.events.registered), nil, "disable removes every feature event")
local callsBefore = calls
Fire("BAG_UPDATE_DELAYED"); Flush()
equal(calls, callsBefore, "disabled retained callbacks do not query inventory")
equal(Suite.db.inventory.characters[identity.guid].bags.items[100], 2, "disable retains saved inventories for reenable")

Suite.db.itemInventory = true
bags[0][1].hyperlink, bags[0][1].iconFileID = "item:100:321", 1100
inventory:Apply()
local bagOwner = Suite.db.inventory.characters[identity.guid]
local bagView = bagOwner.bagView
local originalInfo, reads = C_Container.GetContainerItemInfo, 0
C_Container.GetContainerItemInfo = function(bag, slot)
    if bag == 0 and slot == 1 then reads = reads + 1 end
    return originalInfo(bag, slot)
end
for i = 1, 324 do Fire("ITEM_DATA_LOAD_RESULT") end
equal(TimerCount(), 0, "complete bags ignore unrelated item metadata bursts")
Fire("BAG_UPDATE_DELAYED"); Flush()
equal(reads, 1, "counts and slot view share a single native read")
do
    local macro, camp
    Fire("BAG_UPDATE_DELAYED")
    inventory:QueueRead(function(reader) macro = Suite.MacroItems:Scan(reader) end)
    inventory:QueueRead(function(reader)
        assert(macro, "camping waits for the supply reader")
        camp = Suite.CampingItems:Scan(reader)
    end, false, nil, true)
    local tailRead
    inventory:JoinPending(function(pass)
        assert(macro and camp, "the Auto Open subscriber runs after all readers")
        tailRead = pass.read(0, 1)
    end)
    local cancelled = inventory:QueueRead(function() error("cancelled subscriber ran") end)
    cancelled:Cancel()
    equal(TimerCount(), 1, "overlapping consumers use one timer")
    Flush()
    equal(tailRead.itemID, 100, "the final subscriber shares the occupied slot")
    equal(reads, 2, "four consumers share the same occupied slot read")
    equal(inventory:JoinPending(function() end), nil, "joining never creates a new timer")
    equal(camp.carried[100], true, "camping sees the shared item")
    equal(type(macro), "table", "macro scanner completes independently")
    Fire("BAG_UPDATE_DELAYED"); Flush()
    equal(reads, 3, "later refreshes use fresh native data")
end
do
    local oldSearch, oldDashboard = Suite.InventorySearch.InventoryChanged, Suite.CharacterDashboard.RefreshView
    local searches, dashboards = 0, 0
    Suite.InventorySearch.InventoryChanged = function() searches = searches + 1 end
    Suite.CharacterDashboard.RefreshView = function() dashboards = dashboards + 1 end
    Fire("BAG_UPDATE_DELAYED")
    inventory:QueueRead(function(pass) inventory:NotifyViews(pass) end, true)
    inventory:JoinPending(function()
        equal(searches, 1, "search sees one combined update before item use")
        equal(dashboards, 1, "dashboard sees one combined update before item use")
    end)
    Flush()
    equal(searches, 1, "both producers share a publication")
    Fire("BAG_UPDATE_DELAYED")
    inventory:QueueRead(function(pass) inventory:NotifyViews(pass); inventory:Cancel() end, true)
    Flush()
    equal(searches, 2, "cancelled inventory still publishes the completed bank update")
    Suite.InventorySearch.InventoryChanged, Suite.CharacterDashboard.RefreshView = oldSearch, oldDashboard
end
C_Container.GetContainerItemInfo = originalInfo
bagView = bagOwner.bagView
equal(bagView.tabs[1].slots[1].link, "item:100:321", "normal inventory refresh persists slot snapshot")
Fire("BAG_UPDATE_DELAYED"); Flush()
equal(bagOwner.bagView.tabs[1].slots[1], bagView.tabs[1].slots[1], "unchanged slot reuses the exact validated row")
bagView = bagOwner.bagView
do
    local info = { itemID=100, stackCount=1, hyperlink="item:100:321", iconFileID=1100, quality=1, isBound=false }
    local row = inventory:SlotRecord(info, nil, false, "Test")
    equal(row.isBound, false, "unbound remains distinct from unknown")
    info.isBound = true
    local bound = inventory:SlotRecord(info, row, false, "Test")
    equal(bound.isBound, true, "binding changes invalidate otherwise identical rows")
    equal(row.isBound, false, "previous view is immutable")
    info.hyperlink = "item:100:444"
    local enchanted = inventory:SlotRecord(info, bound, false, "Test")
    equal(enchanted.link, info.hyperlink, "same ID with changed instance link replaces the record")
    enchanted.unexpected = true
    equal(inventory:SlotRecord(info, enchanted, false, "Test").unexpected, nil, "never carry extra saved fields forward")
    enchanted.unexpected, enchanted.quality = nil, { secret=true }
    equal(inventory:SlotRecord(info, enchanted, false, "Test").quality, 1, "restricted prior data is replaced")
end
bags[0][1].stackCount, bags[0][1].iconFileID = 4, nil
Fire("BAG_UPDATE_DELAYED"); Flush()
equal(bagOwner.bagView, bagView, "incomplete artwork preserves last complete bag slot view")
equal(bagOwner.bags.items[100], 4, "incomplete artwork does not prevent independent count capture")
bags[0][1].iconFileID = 1100
Fire("ITEM_DATA_LOAD_RESULT"); Flush()
equal(bagOwner.bagView.tabs[1].slots[1].count, 4, "item data event completes saved bag slots")
equal(bagOwner.bagView.tabs[1].slots[1] == bagView.tabs[1].slots[1], false, "changed count gets an independent record")
local persistedBags = Suite.Copy(Suite.db.inventory)
Suite.db = Suite.InitializeDB({ itemInventory = true, inventory = persistedBags })
equal(Suite.db.inventory.characters[identity.guid].bagView.tabs[1].slots[1].count, 4,
    "saved bag slots survive database initialization")
Suite.db.itemInventory = false; inventory:Apply()
Suite.db.itemInventory = true
C_Container.GetContainerItemInfo = nil
inventory:Apply()
equal(TimerCount(), 0, "missing container capabilities do not start a retry loop")
Suite.db.itemInventory = false; inventory:Apply()
for key, value in pairs(old) do _G[key] = value end
-- Restore globals that were nil before the test as well.
for _, key in ipairs({ "C_Bank", "GetInventoryItemID", "UnitName", "GetNormalizedRealmName", "GetRealmName", "GetCurrentRegion",
    "GetServerTime", "NUM_TOTAL_EQUIPPED_BAG_SLOTS", "NUM_BAG_SLOTS", "BankFrame", "RAID_CLASS_COLORS", "CLASS_ICON_TCOORDS" }) do _G[key] = old[key] end
Suite.db, Suite.pending = oldDB, oldPending
inventory.active, inventory.events, inventory.timer, inventory.guid, inventory.bankOpen, inventory.loggingOut = nil, nil, nil, nil, nil, nil
SetCombat(false)
