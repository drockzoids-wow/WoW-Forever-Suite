local Suite, equal, Frame, SetCombat = ...
local savedMenus = Suite.Menus
local buffs, oldDB, oldPending = Suite.MissingBuffs, Suite.db, Suite.pending
do
    local original, combat = buffs.normalOrder, Suite.db.missingBuffCombat
    local function Reminder(key, id, kind, remaining)
        return { family = { key = "PRIEST:" .. key, catalog = {} }, spell = { id = id },
            kind = kind or "self", remaining = remaining }
    end
    for _, enabled in ipairs({false, true}) do
        Suite.db.missingBuffCombat, buffs.normalOrder = enabled, nil
        local inner = Reminder("inner", 588, "self", 10)
        local fort = Reminder("fortitude", 1243)
        local spirit = Reminder("spirit", 14752)
        local offsets = buffs:LayoutEntries({inner}, 34)
        equal(offsets[inner].x, -17, "first normal warning is centered")
        inner = Reminder("inner", 588)
        offsets = buffs:LayoutEntries({fort, inner}, 34)
        equal(offsets[inner].x, -38.5, "expired warning stays oldest across scans")
        equal(offsets[fort].x, 4.5, "new reminder joins on the right despite earlier catalog order")
        fort = Reminder("fortitude", 1243, "group")
        offsets = buffs:LayoutEntries({fort, spirit, inner}, 34)
        equal(offsets[fort].x, -17, "recipient changes retain the middle position")
        equal(offsets[spirit].x, 26, "third reminder appears on the right")
        offsets = buffs:LayoutEntries({spirit, inner}, 34)
        equal(offsets[inner].x, -38.5, "clearing the middle closes the gap")
        equal(offsets[spirit].x, 4.5, "survivors recenter together")
        offsets = buffs:LayoutEntries({fort, spirit, inner}, 34)
        equal(offsets[fort].x, 26, "a returning reminder is newest")
        buffs:LayoutEntries({}, 34)
        offsets = buffs:LayoutEntries({fort, spirit, inner}, 34)
        equal(offsets[fort].x, -60, "simultaneous arrivals use scan order after an empty bar")
        local imbue = {family={key="SHAMAN:imbue",catalog={weapon=true}}}
        local shield = {family={key="SHAMAN:shield",catalog={}}}
        local list = {imbue, shield}
        offsets = buffs:LayoutEntries(list, 34)
        equal(offsets[imbue].x, -38.5, "shaman imbue is left of center")
        equal(offsets[shield].x, 4.5, "shaman shield is right of center")
        equal(offsets[imbue].y, offsets[shield].y, "shaman reminders share a baseline")
        for i = 3, 10 do list[i] = Reminder("extra" .. i, i) end
        offsets = buffs:LayoutEntries(list, 34)
        for i, entry in ipairs(list) do
            equal(offsets[entry].y, -25, "long lists never wrap")
            equal(offsets[entry].x, (i - 5.5) * 43 - 17, "long lists stay evenly spaced")
        end
    end
    buffs.normalOrder, Suite.db.missingBuffCombat = original, combat
end
local names = { "CreateFrame", "RegisterStateDriver", "C_Timer", "C_Spell", "C_SpellBook", "C_UnitAuras", "C_Secrets", "C_Item", "C_EventUtils", "C_ChatInfo", "C_Minimap", "Enum",
    "UnitExists", "UnitIsConnected", "UnitIsVisible", "UnitIsDeadOrGhost", "UnitCanAssist", "UnitGUID", "UnitName", "UnitClass", "UnitLevel",
    "UnitInParty", "UnitInRange", "IsInRaid", "IsInGroup", "LE_PARTY_CATEGORY_HOME", "LE_PARTY_CATEGORY_INSTANCE", "GetTime",
    "GetNumGroupMembers", "GetNumSubgroupMembers", "IsResting", "GetInventoryItemID", "C_PaperDollInfo", "UnitIsUnit", "GetProfessions", "GetProfessionInfo" }
local previous = {}; for _, name in ipairs(names) do previous[name] = _G[name] end
local oldScan = Suite.MacroItems.Scan
local oldPrint, feedback = Suite.Print, {}
Suite.Print = function(message) feedback[#feedback + 1] = message end
local secret, resting, raid, secure, made, reads, bookReads, itemReads = { secret = true }, false, false, false, 0, 0, 0, 0
local timers, units, auras, spells, learned, weapons, enchants = {}, {}, {}, {}, {}, {}, {}
local unavailableEvent
local messages, clock, homeGroup, instanceGroup, chatLock = {}, 100, true, false, false
LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE = 1, 2
IsInGroup = function(category) return category == LE_PARTY_CATEGORY_INSTANCE and instanceGroup or category == LE_PARTY_CATEGORY_HOME and homeGroup end
GetTime = function() return clock end
C_ChatInfo = {
    InChatMessagingLockdown = function() return chatLock end,
    SendChatMessage = function(message, channel, ...)
        equal(select("#", ...), 0, "buff requests have no recipient or language override")
        messages[#messages + 1] = { message = message, channel = channel }
    end,
}
C_EventUtils = { IsEventValid = function(event) return event ~= "LEARNED_SPELL_IN_TAB" and event ~= unavailableEvent end }
Suite.pending = {}; Suite.db = Suite.InitializeDB(nil); SetCombat(false)
equal(Suite.db.missingBuffs, false, "missing buff bar defaults off")
equal(Suite.db.missingBuffIncoming, true, "teammate class suggestions are part of the enabled bar")
buffs:Apply()
equal(buffs.events, nil, "disabled buff bar registers no initial events")
equal(buffs.bar, nil, "disabled buff bar creates no protected UI")
Enum = { SpellBookSpellBank = { Player = 0 }, SpellBookItemType = { Spell = 1 }, WeaponSlot = { MainHand = 0, OffHand = 1 }, ItemEnchantType = { Temporary = 2, Imbue = 3 } }
local function Mutate(frame) assert(not InCombatLockdown() or not frame.protected or secure, "no addon mutation of protected buff UI in combat") end
CreateFrame = function(kind, name, parent, templates)
    assert(not InCombatLockdown(), "buff UI construction waits for combat")
    made = made + 1
    local frame = Frame(name)
    if kind == "Cooldown" then
        frame.SetCooldown = function(self, start, duration, rate)
            Mutate(self); self.timing = { start, duration, rate }
        end
    end
    frame.objectType=kind
    if parent and parent.children and kind~="Texture" and kind~="FontString" then parent.children[#parent.children+1]=frame end
    frame.parent = parent; frame.protected = parent and parent.protected or templates and templates:find("Secure", 1, true) ~= nil or false
    frame.attributes, frame.refs, frame.registered = {}, {}, {}
    frame.SetTexCoord = function(self, ...) self.texCoords = { ... } end
    frame.SetVertexColor = function(self, ...) self.vertex = { ... } end
    frame.SetAttribute = function(self, key, value) Mutate(self); self.attributes[key] = value end
    frame.SetFrameRef = function(self, key, value) Mutate(self); self.refs[key] = value end
    frame.RegisterEvent = function(self, event)
        if event == "LEARNED_SPELL_IN_TAB" or event == unavailableEvent then error('Attempt to register unknown event "' .. event .. '"') end
        self.registered[event] = true
    end
    frame.UnregisterAllEvents = function(self) self.registered = {} end
    frame.StopMovingOrSizing = function(self) Mutate(self); self.moving = nil end
    for _, method in ipairs({ "SetPoint", "ClearAllPoints", "SetSize", "Show", "Hide", "SetShown", "StartMoving" }) do
        local original = frame[method]
        frame[method] = function(self, ...) Mutate(self); return original(self, ...) end
    end
    frame.CreateTexture = function(self) return CreateFrame("Texture", nil, self) end
    frame.CreateFontString = function(self) return CreateFrame("FontString", nil, self) end
    return frame
end
RegisterStateDriver = function(frame, state, condition)
    equal(frame.protected, true, "buff state controller is explicitly secure")
    equal(frame.refs.bar.protected, true, "buff bar has a valid protected reference")
    frame.condition = condition
    local compile = loadstring or load
    local snippet = assert(compile("return function(self, newstate) " .. frame.attributes["_onstate-" .. state] .. " end"))()
    frame.GetFrameRef = function(self, key) return self.refs[key] end
    frame.RunState = function(self, value)
        secure = true; local ok, errorMessage = pcall(snippet, self, value); secure = false; assert(ok, errorMessage)
    end
    frame:RunState("peaceful")
end
C_Timer = { NewTimer = function(delay, callback)
    local timer = { delay = delay, callback = callback, Cancel = function(self) self.cancelled = true end }
    timers[#timers + 1] = timer; return timer
end }
local function Flush()
    local pending = timers; timers = {}
    for _, timer in ipairs(pending) do if not timer.cancelled then timer.callback() end end
end
local function LeaveCombat()
    SetCombat(false)
    if buffs.controller then buffs.controller:RunState("peaceful") end
    local pending = Suite.pending; Suite.pending = {}
    for _, callback in pairs(pending) do callback() end
end
local function Unit(token, class, level)
    units[token] = { guid = "guid:" .. token, name = "Name " .. token, class = class, level = level or 40, connected = true, visible = true, dead = false, party = true, range = true }
    auras[token] = {}
end
Unit("player", "MAGE"); Unit("party1", "PRIEST"); Unit("party2", "DRUID"); Unit("party3", "WARRIOR")
UnitExists = function(unit) return units[unit] ~= nil end
UnitIsConnected = function(unit) return units[unit] and units[unit].connected end
UnitIsVisible = function(unit) return units[unit] and units[unit].visible end
UnitIsDeadOrGhost = function(unit) return units[unit] and units[unit].dead end
UnitCanAssist = function(_, unit) return units[unit] ~= nil end
UnitGUID = function(unit) return units[unit] and units[unit].guid end
UnitName = function(unit) return units[unit] and units[unit].name end
UnitClass = function(unit) return "Localized class", units[unit] and units[unit].class end
UnitLevel = function(unit) return units[unit] and units[unit].level end
UnitInParty = function(unit) return units[unit] and units[unit].party end
UnitInRange = function(unit) return units[unit] and units[unit].range, true end
IsInRaid = function() return raid end
GetNumSubgroupMembers = function() return 3 end
GetNumGroupMembers = function() return 4 end
IsResting = function() return resting end
C_Secrets = { ShouldUnitIdentityBeSecret = function() return false end, ShouldUnitAuraIndexBeSecret = function() return false end }
C_UnitAuras = { GetAuraDataByIndex = function(unit, index, filter)
    assert(not InCombatLockdown(), "buff model never reads combat auras")
    equal(filter, "HELPFUL", "buff model only reads helpful auras")
    reads = reads + 1; return auras[unit] and auras[unit][index]
end }
local function Spell(id, name, level) spells[id] = { name = name, iconID = id + 100, level = level or 1 } end
Spell(1459, "Arkane Intelligenz"); Spell(1461, "Arkane Intelligenz", 14); Spell(23028, "Arcane Brilliance", 56)
Spell(6117, "Mage Armor", 34); Spell(7302, "Ice Armor", 30); Spell(168, "Frost Armor")
Spell(1243, "Fortitude"); Spell(976, "Shadow Protection", 30); Spell(14752, "Divine Spirit", 30)
Spell(1126, "Mark of the Wild"); Spell(467, "Thorns", 6); Spell(6673, "Battle Shout")
Spell(13165, "Aspect of the Hawk", 10); Spell(13163, "Aspect of the Monkey", 4)
Spell(8232, "Windfury Weapon", 30)
Spell(8075, "Strength of Earth Totem", 10); Spell(8076, "Strength of Earth", 10)
Spell(5675, "Mana Spring Totem", 26); Spell(8512, "Windfury Totem", 32)
Spell(465, "Devotion Aura")
Spell(8679, "Sofort wirkendes Gift")
learned = { 1459, 1461, 6117, 7302 }
C_Spell = {
    GetSpellInfo = function(id) return spells[id] end,
    GetSpellLink = function(id) return spells[id] and "|cff71d5ff|Hspell:" .. id .. "|h[" .. spells[id].name .. "]|h|r" end,
    GetSpellLevelLearned = function(id) return spells[id] and spells[id].level end,
    IsSpellInRange = function(_, unit) return units[unit].range end,
}
C_SpellBook = {
    GetNumSpellBookSkillLines = function() bookReads = bookReads + 1; return 1 end,
    GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #learned } end,
    GetSpellBookItemInfo = function(slot) return { itemType = 1, isPassive = false, isOffSpec = false, spellID = learned[slot] } end,
    GetSpellBookItemLevelLearned = function(slot) return spells[learned[slot]].level end,
    IsSpellKnown = function(id) if id == 2842 then return units.player.class == "ROGUE" end; for _, known in ipairs(learned) do if known == id then return true end end; return false end,
}
GetInventoryItemID = function(_, slot) return weapons[slot] end
C_Item = { GetWeaponEnchantInfo = function(slot) return enchants[slot] end,
    GetItemSpell = function(id) return id == 9001 and "Sofort wirkendes Gift" end,
    GetItemIconByID = function() return 777 end,
    GetItemInfoInstant = function(id) return id, nil, nil, id == 99 and "INVTYPE_SHIELD" or "INVTYPE_WEAPON", nil,
        id == 99 and 4 or 2, id == 6256 and 20 or 4 end }
local carried = { { id = 9001, name = "Instant Poison", icon = 132273, class = 0, subclass = 6 }, { id = 9002, name = "Occult Poison", icon = 132274, class = 0, subclass = 6 } }
Suite.MacroItems.Scan = function() itemReads = itemReads + 1; return { list = carried } end
local function Find(kind, key)
    for _, entry in ipairs(buffs.entries or {}) do
        if entry.kind == kind and (entry.family and entry.family.catalog.key == key or entry.hand == key) then
            for _, button in ipairs(buffs.buttons) do if button.entry == entry then return entry, button end end
            return entry
        end
    end
end
equal(Suite.db.missingBuffRested,true,"enabled reminders work in rested areas by default")
Suite.db.missingBuffRested=false
Suite.db.missingBuffs = true; resting = true; buffs:Apply()
equal(reads, 0, "rested areas perform no missing-buff aura scans")
equal(buffs.bar, nil, "rested areas create no action bar")
resting = false; SetCombat(true); buffs:Apply()
equal(buffs.bar, nil, "first combat activation defers protected bar creation")
Suite.db.missingBuffs = false; buffs:Apply(); LeaveCombat()
equal(buffs.bar, nil, "cancelled combat activation cannot reveal stale actions")
Suite.db.missingBuffs = true; buffs:Apply()
equal(buffs.events.registered.LEARNED_SPELL_IN_TAB, nil, "activation never registers the obsolete spell-learning event")
equal(buffs.events.registered.SPELLS_CHANGED, true, "modern spellbook changes remain subscribed")
equal(buffs.events.registered.PLAYER_REGEN_ENABLED, true, "registration completes through the final combat event")
unavailableEvent = "WEAPON_SLOT_CHANGED"; buffs:Apply()
equal(buffs.events.registered.WEAPON_SLOT_CHANGED, nil, "native capability check skips unavailable optional events")
equal(buffs.events.registered.PLAYER_REGEN_ENABLED, true, "an unavailable event cannot interrupt later subscriptions")
local eventAPI = C_EventUtils; C_EventUtils = nil; buffs:Apply()
equal(buffs.events.registered.WEAPON_SLOT_CHANGED, nil, "clients without event validation tolerate rejected optional registration")
equal(buffs.events.registered.PLAYER_REGEN_ENABLED, true, "fallback event rejection does not abort activation")
C_EventUtils = { IsEventValid = function(event) return event == unavailableEvent and secret or true end }; buffs:Apply()
equal(buffs.events.registered.WEAPON_SLOT_CHANGED, nil, "unreadable event-validity results are not used as true")
C_EventUtils = { IsEventValid = function(event) if event == unavailableEvent then error("Unavailable event validation") end; return true end }; buffs:Apply()
equal(buffs.events.registered.WEAPON_SLOT_CHANGED, nil, "event validation failures keep registration unknown")
C_EventUtils, unavailableEvent = eventAPI, nil; buffs:Apply()
equal(buffs.events.registered.WEAPON_SLOT_CHANGED, true, "later activation registers a now-supported event")
do
    local previous, dirty = buffs.items, buffs.itemsDirty
    buffs.items, buffs.itemsDirty = { carriedByID = { [108] = {} }, pendingByID = { [109] = true } }, false
    buffs.events:OnEvent("ITEM_DATA_LOAD_RESULT", 108)
    equal(buffs.itemsDirty, false, "already resolved carried item loads skip buff preparation")
    buffs.events:OnEvent("ITEM_DATA_LOAD_RESULT", 109)
    equal(buffs.itemsDirty, true, "pending coating data still refreshes")
    buffs.items, buffs.itemsDirty = previous, dirty
    buffs:Cancel()
end
do
    local weaponsEnabled, before = Suite.db.missingBuffWeapons, buffs.timer
    Suite.db.missingBuffWeapons = false
    buffs.events:OnEvent("BAG_UPDATE_DELAYED")
    equal(buffs.timer, before, "non-rogue bag changes without coatings leave aura timers alone")
    Suite.db.missingBuffWeapons = weaponsEnabled
end
do
    local previousNotices, previousTimes = buffs.notices, buffs.noticeTimes
    local group, subgroup = GetNumGroupMembers, GetNumSubgroupMembers
    GetNumGroupMembers, GetNumSubgroupMembers = function() return 0 end, function() return 0 end
    buffs:Refresh()
    local beforeFlags = reads
    buffs.events:OnEvent("UNIT_FLAGS", "player")
    equal(buffs.work, nil, "stable solo flags leave the current refresh deadline intact")
    equal(reads, beforeFlags, "stable solo flags avoid another aura collection")
    units.player.dead = true
    buffs.events:OnEvent("UNIT_FLAGS", "player")
    equal(type(buffs.work), "table", "loss of eligibility still schedules refresh")
    Flush()
    equal(buffs.bar:IsShown(), false, "death hides the solo bar")
    units.player.dead = false
    buffs:Refresh()
    SetCombat(true); buffs.events:OnEvent("PLAYER_REGEN_DISABLED")
    buffs.events:OnEvent("UNIT_FLAGS", "player")
    SetCombat(false); buffs.events:OnEvent("PLAYER_REGEN_ENABLED")
    local exit = buffs.work
    equal(type(exit), "table", "combat flags join the exit recovery")
    buffs.events:OnEvent("UNIT_AURA", "player")
    equal(buffs.work, exit, "an aura notification shares the exit worker")
    Flush()
    GetNumGroupMembers, GetNumSubgroupMembers = group, subgroup
    buffs.notices, buffs.noticeTimes = previousNotices, previousTimes
    buffs:Refresh()
end
do
    local before = bookReads
    buffs.events:OnEvent("SPELL_DATA_LOAD_RESULT", 888888, true); Flush()
    equal(bookReads, before, "unrelated spell loads leave a complete book alone")
    local visit, info, key, action = Suite.ActionBars.VisitButtons, GetActionInfo, GetBindingKey, GetBindingAction
    local reads, removed = 0, false
    local buttons = {}
    for i = 1, 2 do
        buttons[i] = { action=i, bindingAction="ACTIONBUTTON"..i, IsVisible=function() return true end }
    end
    Suite.ActionBars.VisitButtons = function(_, visitButton)
        for _, button in ipairs(buttons) do visitButton(button) end
    end
    GetBindingKey = function(command) return command:match("(%d+)$") end
    GetBindingAction = function(k) return "ACTIONBUTTON"..k end
    GetActionInfo = function(slot)
        reads = reads + 1
        if slot ~= 1 or not removed then return "spell", 1461 end
    end
    SetCombat(true); buffs.events:OnEvent("PLAYER_REGEN_DISABLED")
    equal(buffs:ActionBinding(1461), "1", "first visible shortcut wins")
    reads, removed = 0, true
    for i=1,50 do buffs.events:OnEvent("ACTIONBAR_SLOT_CHANGED", 1) end
    buffs.bindingTimer.callback()
    equal(reads, 1, "repeated combat slot changes only reread that slot")
    equal(buffs:ActionBinding(1461), "2", "removing the winner reveals its duplicate")
    local labels = buffs.bindingLabels
    buffs.events:OnEvent("ACTIONBAR_SLOT_CHANGED", 2); buffs.bindingTimer.callback()
    equal(buffs.bindingLabels, labels, "an unchanged slot preserves the label index")
    reads = 0
    buffs.events:OnEvent("ACTIONBAR_SLOT_CHANGED", 99); buffs.bindingTimer.callback()
    equal(reads, 0, "an untracked slot on unchanged bars needs no action reads")
    buffs.events:OnEvent("ACTIONBAR_SLOT_CHANGED", 98)
    buffs.events:OnEvent("ACTIONBAR_SLOT_CHANGED", 99)
    buffs.events:OnEvent("ACTIONBAR_SLOT_CHANGED", 2)
    buffs.bindingTimer.callback()
    equal(reads, 1, "a stable mixed batch reads only the tracked action")
    reads = 0
    buttons[2].action = 99
    buffs.events:OnEvent("ACTIONBAR_SLOT_CHANGED", 99); buffs.bindingTimer.callback()
    equal(reads, 2, "a remapped button forces fresh binding reads")
    buttons[1].action = 99
    reads = 0
    local duplicate = buffs:BuildBindingLabels()
    equal(reads, 1, "two buttons sharing a slot resolve its action once")
    equal(duplicate.records[1].label, "1", "first button retains its effective key")
    equal(duplicate.records[2].label, "2", "duplicate button still checks its own key")
    Suite.ActionBars.VisitButtons, GetActionInfo, GetBindingKey, GetBindingAction = visit, info, key, action
    SetCombat(false); buffs.events:OnEvent("PLAYER_REGEN_ENABLED")
end
do
    local aura = {name="Intellect", spellId=1461, duration=1800, expirationTime=2500}
    local owner = Suite.BuffReminders
    local before = owner:AuraRecord(aura)
    equal(owner:AuraRecord(aura,before),before,"unchanged public aura timing can be reused")
    aura.expirationTime=2600
    equal(owner:AuraRecord(aura,before).expiry,2600,"renewal refreshes timing even for the same spell")
    equal(before.expiry,2500,"renewal does not mutate a prior record")
    local queue, queued = buffs.Queue, 0
    buffs.Queue=function() queued=queued+1 end
    buffs.events:OnEvent("UNIT_AURA","player",{isFullUpdate=false,addedAuras={{isHelpful=false,isHarmful=true}}})
    equal(queued,0,"harmful-only additions leave helpful reminders alone")
    buffs.events:OnEvent("UNIT_AURA","player",{isFullUpdate=false,addedAuras={{isHelpful=true}}})
    equal(queued,1,"helpful additions still refresh reminders")
    buffs.Queue=queue
end
local initialBookReads = bookReads
do
    local build, scans = buffs.BuildBindingLabels, 0
    buffs.BuildBindingLabels = function(self) scans = scans + 1; return build(self) end
    for i = 1, 100 do buffs.events:OnEvent("ACTIONBAR_SLOT_CHANGED", i) end
    Flush()
    equal(scans, 1, "a burst of slot changes needs one binding scan")
    local bindings = buffs.bindingLabels
    SetCombat(true); buffs.events:OnEvent("PLAYER_REGEN_DISABLED")
    SetCombat(false); buffs.events:OnEvent("PLAYER_REGEN_ENABLED")
    equal(buffs.bindingLabels, bindings, "unchanged bindings survive a combat cycle")
    SetCombat(true); buffs.events:OnEvent("PLAYER_REGEN_DISABLED")
    buffs.events:OnEvent("UPDATE_BINDINGS")
    SetCombat(false); buffs.events:OnEvent("PLAYER_REGEN_ENABLED")
    equal(buffs.bindingLabels == bindings, false, "combat binding changes invalidate the peaceful index")
    buffs.BuildBindingLabels = build
end
buffs.events:OnEvent("SPELLS_CHANGED"); Flush()
equal(bookReads, initialBookReads + 1, "modern spellbook event invalidates and rediscovers learned buffs")
equal(buffs.bar:IsShown(), true, "missing readable buffs reveal the optional bar")
equal(buffs.controller.condition, "[combat] combat; peaceful", "native secure driver owns combat hiding")
local intellect, intellectButton = Find("group", "intellect")
equal(Find("self", "intellect"),nil,"self and party recipients share one spell icon")
equal(intellectButton.caption,nil,"live personal reminders omit the Self caption")
equal(intellect.spell.id, 1461, "highest learned rank is selected through native learned levels")
equal(intellectButton.attributes.spell1, 1461, "self action uses the actual learned spell ID")
equal(intellectButton.attributes.unit, "player", "self buff does not change the player's target")
local outgoing, outgoingButton = Find("group", "intellect")
equal(#outgoing.names, 3, "outgoing intellect aggregates the player and missing mana-using party members")
equal(outgoing.names[1],units.player.name,"combined tooltip includes the player first")
equal(outgoingButton,intellectButton,"combined recipients have exactly one button")
equal(outgoingButton.attributes.unit, "player", "outgoing action targets the first missing member including self")
local incoming, incomingButton = Find("incoming", "fortitude")
local function NoticeCount(text)
    local count = 0
    for _, message in ipairs(feedback) do
        if message:find("Missing buffs:", 1, true) and (not text or message:find(text, 1, true)) then count = count + 1 end
    end
    return count
end
equal(incoming.names[1], units.party1.name, "incoming suggestion retains its eligible provider")
equal(incomingButton.attributes.type1,nil,"teammate buff icon never receives a cast action")
equal(incomingButton.caption,nil,"incoming icons have no scope caption")
equal(NoticeCount("Fortitude"), 1, "unavailable own buff is reported in local chat")
equal(#messages, 0, "local reminders never broadcast to party or raid")
equal(Find("incoming", "spirit") ~= nil,true,"Forever Divine Spirit is baseline at level thirty")
local unchangedNotices = NoticeCount()
buffs:Refresh(); clock = clock + 61; buffs:Refresh()
equal(NoticeCount(), unchangedNotices, "unchanged missing buffs do not repeat after cooldown or aura refreshes")
auras.player = { { name = "Fortitude", spellId = 1243 } }; buffs:Refresh()
auras.player = {}; buffs:Refresh()
equal(NoticeCount("Fortitude"), 2, "a newly missing buff can notify again after it was supplied")
auras.player = { { name = "Fortitude", spellId = 1243 } }; buffs:Refresh()
auras.player = {}; clock = clock + 1; buffs:Refresh()
equal(NoticeCount("Fortitude"), 2, "rapid loss and recovery respects the local notice cooldown")
clock = clock + 60; buffs:Refresh()
equal(NoticeCount("Fortitude"), 3, "a suppressed new loss can notify on a later normal update")
intellectButton:PostClick("LeftButton", false); Flush()
equal(#messages, 0, "casting an available spell never sends chat")
auras.player={{name="Arkane Intelligenz",spellId=1461}};buffs:Refresh()
local combined,combinedButton=Find("group","intellect")
equal(#combined.names,2,"covering the player removes only their name from the combined tooltip")
equal(combinedButton.attributes.unit,"party1","combined icon advances its cast target when the player is covered")
equal(combinedButton.caption,nil,"combined icon has no number beneath it")
do
    local original, scans = buffs.Auras, {}
    buffs.Auras = function(self, unit)
        scans[unit] = (scans[unit] or 0) + 1
        return original(self, unit)
    end
    buffs.events:OnEvent("UNIT_AURA", "party1")
    assert(buffs.groupAuras and buffs.groupAuras.party2, "group snapshot missing")
    assert(buffs.work.dirtyUnits.party1, "targeted work missing")
    buffs.timer.callback()
    equal(scans.party1, 1, "the changed group member receives a live aura read")
    equal(scans.party2, nil, "a recent complete unaffected member avoids a repeated read")
    clock = clock + 1
    buffs.events:OnEvent("UNIT_AURA", "party1")
    assert(buffs.groupAuras and buffs.groupAuras.party2, "group snapshot missing")
    assert(buffs.work.dirtyUnits.party1, "targeted work missing")
    buffs.timer.callback()
    equal(scans.party2, 1, "an expired member cache forces a fresh read")
    local previousCount, families = scans.party2, buffs.familyCache
    local priorActivity, counts = Suite.CountActivity, {}
    Suite.CountActivity = function(key) counts[key] = (counts[key] or 0) + 1 end
    clock = clock + 1
    Suite.BuffReminders.deadline.callback()
    equal(counts.buffRangeOnly, 1, "stable group range uses only the range probe")
    equal(scans.party2, previousCount, "a range probe avoids group aura reads")
    buffs.events:OnEvent("UNIT_FLAGS", "party2"); buffs.timer.callback()
    equal(counts.buffGroupFlagsSkip, 1, "stable group flags need no full collection")
    buffs.events:OnEvent("UNIT_FLAGS", "party2")
    buffs.events:OnEvent("UNIT_AURA", "party1")
    buffs.timer.callback()
    equal(scans.party2, previousCount + 1, "merged flags and aura work rescans both affected units")
    equal(buffs.familyCache, families, "unchanged party descriptors survive the aura burst")
    equal(counts.buffPresentationSkip, 1, "unchanged actions keep their secure presentation")
    local current = buffs.rangeState
    current.warning = clock + 0.2
    equal(buffs:StableRanges(), false, "imminent expiry cannot be deferred by a range hit")
    current.warning = nil
    clock = clock + 5
    Suite.BuffReminders.deadline.callback()
    equal(counts.buffDeadlineFull, 1, "periodic live validation bounds range reuse")
    equal(buffs.familyCache == families, false, "descriptor refresh horizon does not slide on hits")
    Suite.CountActivity = priorActivity
    buffs.Auras = original
end
do
    local incomingEnabled = Suite.db.missingBuffIncoming
    Suite.db.missingBuffIncoming = false
    units.party1.range, units.party2.range = false, false
    buffs:Refresh()
    equal(Find("group", "intellect"), nil, "out-of-range missing recipients do not show a buff icon")
    equal(Suite.BuffReminders.deadline.delay, 1, "hidden out-of-range recipients schedule a movement recheck")
    units.party2.range = true
    Flush()
    local entry, button = Find("group", "intellect")
    equal(entry.unit, "party2", "entering spell range reveals the reminder without an aura event")
    equal(#entry.names, 1, "out-of-range recipients are excluded from the tooltip")
    equal(button.attributes.unit, "party2", "the actionable target is in spell range")
    units.party2.range = false
    button:PreClick("LeftButton")
    equal(button.attributes.type1, nil, "leaving range before the next refresh cancels the stale cast")
    Flush()
    equal(Find("group", "intellect"), nil, "leaving spell range hides the reminder without an aura event")
    units.party1.visible, units.party2.visible = false, false
    buffs:Refresh()
    equal(Find("group", "intellect"), nil, "unseen recipients do not appear on the clickable bar")
    equal(Suite.BuffReminders.deadline.delay, 1, "unseen roster members retain a movement recheck")
    local descriptor = Suite.CombatBuffs:Descriptors()[1]
    local preparedHidden = false
    for _, member in ipairs(descriptor and descriptor.members or {}) do
        if member.unit == "party2" then preparedHidden = true end
    end
    equal(preparedHidden, true, "combat preparation includes known but currently unseen roster members")
    units.party2.visible, units.party2.range = true, true
    Flush()
    equal(Find("group", "intellect").unit, "party2", "returning from beyond visibility restores the reminder without aura events")
    units.party1.visible, units.party2.range = true, false
    local rangeAPI = C_Spell.IsSpellInRange
    for _, result in ipairs({ secret, 0, 1, "true" }) do
        C_Spell.IsSpellInRange = function() return result end
        buffs:Refresh()
        equal(Find("group", "intellect"), nil, "unreadable or non-boolean range never authorizes a group reminder")
    end
    C_Spell.IsSpellInRange = function() return nil end; buffs:Refresh()
    equal(Find("group", "intellect"), nil, "unknown spell range hides the group reminder")
    C_Spell.IsSpellInRange = function() error("unavailable range") end; buffs:Refresh()
    equal(Find("group", "intellect"), nil, "failed spell range hides the group reminder")
    C_Spell.IsSpellInRange = nil; buffs:Refresh()
    equal(Find("group", "intellect"), nil, "missing spell range API hides the group reminder")
    auras.party1 = { { name = "Arkane Intelligenz", spellId = 1461 } }
    auras.party2 = { { name = "Arkane Intelligenz", spellId = 1461 } }
    buffs:Refresh()
    equal(Suite.BuffReminders.deadline, nil, "covered group members stop movement rechecks")
    auras.party1, auras.party2 = {}, {}
    auras.player = {}; buffs:Refresh()
    equal(Find("self", "intellect") ~= nil, true, "self reminders do not require a group range result")
    C_Spell.IsSpellInRange = rangeAPI
    units.party1.range, units.party2.range = true, true
    Suite.db.missingBuffIncoming = incomingEnabled
end
auras.player={};buffs:Refresh()
local intellectIcons=0
for _,button in ipairs(buffs.buttons) do
    if button.entry and button.entry.spell.id==1461 and button:IsShown() then intellectIcons=intellectIcons+1 end
end
equal(intellectIcons,1,"losing the player buff again retains a single icon for all recipients")
units.party2.class = "MAGE"; Suite.db.missingBuffSelf = false; buffs:Refresh()
equal(Find("incoming", "intellect"), nil, "turning off own buff icons never turns a learned spell into a chat reminder")
units.player.class, learned, Suite.db.missingBuffSelf = "PRIEST", {}, true; buffs.bookDirty = true; buffs:Refresh()
local beforeLearning = NoticeCount("Fortitude")
learned = { 1243 }; Suite.db.missingBuffSelf = false; buffs.bookDirty = true; buffs:Refresh()
equal(Find("incoming", "fortitude"), nil, "newly learned own spell stops incoming reminders")
equal(NoticeCount("Fortitude"), beforeLearning, "a compatible learned buff suppresses local fallback even with self icons off")
units.player.class, units.party2.class, learned, Suite.db.missingBuffSelf = "MAGE", "DRUID", { 1459, 1461, 6117, 7302 }, true
buffs.bookDirty = true; buffs:Refresh()
incoming = Find("incoming", "fortitude")
buffs:Cycle(incoming); Flush()
equal(Find("incoming", "fortitude"), nil, "existing hidden family choices also suppress local notices")
buffs:ResetChoices(); Flush()
equal(Find("incoming", "fortitude") ~= nil, true, "restoring family choices restores the watched local reminder")
local nativeSkillCount = C_SpellBook.GetNumSpellBookSkillLines
local beforeUnknownBook = NoticeCount()
C_SpellBook.GetNumSpellBookSkillLines = function() return secret end
buffs.bookDirty = true; buffs:Refresh()
equal(NoticeCount(), beforeUnknownBook, "unknown learned spells never authorize a cannot-apply chat fallback")
C_SpellBook.GetNumSpellBookSkillLines = nativeSkillCount; buffs.bookDirty = true; buffs:Refresh()
local countBeforeRightClick = 0
units.party1.level = 10; buffs:Refresh()
equal(Find("incoming", "shadow"), nil, "provider level gates baseline class suggestions")
units.party1.level = 40
units.party2.visible = false; units.party3.connected = false; buffs:Refresh()
equal(#Find("group", "intellect").names, 2, "invisible and disconnected units are excluded while the player remains included")
equal(Find("incoming", "mark"), nil, "invisible providers do not establish available buffs")
units.party2.visible, units.party3.connected = true, true
auras.player = { { name = "Arkane Intelligenz", spellId = 1460 }, { name = "Frost Armor", spellId = 168 } }
auras.party1 = { { name = "Arkane Intelligenz", spellId = 1461 } }; buffs:Refresh()
equal(Find("self", "intellect"), nil, "the player's lower rank still supplies self coverage")
equal(Find("self", "armor"), nil, "an alternative armor satisfies the whole family")
equal(#Find("group", "intellect").names, 1, "already buffed and non-mana members leave the outgoing queue")
outgoing, outgoingButton = Find("group", "intellect")
local originalGUID = units.party2.guid; units.party2.guid = "replacement"
outgoingButton:PreClick("LeftButton")
equal(outgoingButton.attributes.type1, nil, "roster token replacement cancels a stale cast")
units.party2.guid = originalGUID; Flush()
outgoing, outgoingButton = Find("group", "intellect")
auras.party2 = { { name = "Arkane Intelligenz", spellId = 1461 } }
outgoingButton:PreClick("LeftButton")
equal(outgoingButton.attributes.type1, nil, "a newly present buff cancels a stale cast on release")
Flush()
do
    auras.party1 = { { name = "Alternate aura label", spellId = 10156 } }
    buffs:Refresh()
    equal(Find("group", "intellect"), nil, "a higher active rank counts by ID when the aura name differs")
    auras.party1 = { { name = "Arkane Intelligenz", spellId = 999901 } }
    buffs:Refresh()
    equal(Find("group", "intellect"), nil, "a matching aura with unknown strength counts as coverage")

    auras.party1 = { { name = "Alternate aura label", spellId = 1460 } }
    auras.party2 = {}
    buffs:Refresh()
    local entry, button = Find("group", "intellect")
    equal(entry.reasons.upgrade[1], units.party1.name, "a proven lower rank offers a rank upgrade")
    equal(entry.reasons.missing[1], units.party2.name, "only the unbuffed teammate is listed as missing")
    equal(button.attributes.unit, "party2", "the unbuffed teammate is served before a rank upgrade")
    local tooltip, lines = GameTooltip, {}
    GameTooltip = { SetOwner = function() end, AddLine = function(_, line) lines[#lines + 1] = line end, Show = function() end }
    buffs:Tooltip(button)
    equal(lines[4]:find(units.party2.name, 1, true) ~= nil, true, "tooltip names the actual click recipient")
    entry.reasons.expiring[1], entry.names[1] = units.party1.name, units.party1.name
    entry.reasons.upgrade, entry.unit = {}, "party1"
    local originalLines = lines
    lines = {}
    buffs:Tooltip(button)
    equal(lines[3], "Expiring: " .. units.party1.name, "expiry reasons follow missing players")
    equal(lines[4]:find(units.party1.name, 1, true) ~= nil, true, "an expiring recipient can precede the missing player in cast order")
    lines = originalLines
    GameTooltip = tooltip
    equal(lines[2], "Missing: " .. units.party2.name, "the tooltip labels the missing teammate accurately")
    equal(lines[3], "Higher rank available: " .. units.party1.name, "the tooltip distinguishes an upgrade from absence")

    auras.party2 = { { name = "Arcane Brilliance", spellId = 23028 } }
    buffs:Refresh()
    entry, button = Find("group", "intellect")
    equal(entry.unit, "party1", "the confirmed upgrade remains actionable on its own")
    button:PreClick("LeftButton")
    equal(button.attributes.type1, "spell", "the click recheck permits the confirmed rank upgrade")
    auras.party1[2] = { name = "Arcane Brilliance", spellId = 23028 }
    button:PreClick("LeftButton")
    equal(button.attributes.type1, nil, "an equivalent group buff cancels the stale upgrade")

    auras.party1[2] = nil
    local level = units.party1.level
    units.party1.level = 20
    buffs:Refresh()
    equal(Find("group", "intellect"), nil, "skip the upgrade when recipient level eligibility is uncertain")
    units.party1.level = level
    auras.player[#auras.player + 1] = { name = "Alternate aura label", spellId = 21564 }
    buffs:Refresh()
    equal(Find("incoming", "fortitude"), nil, "a known Prayer rank satisfies the incoming Fortitude reminder by ID")
end
auras.player, auras.party1, auras.party2 = {}, {}, {}
local beforeBook = bookReads
buffs:Refresh(); buffs:Refresh()
equal(bookReads, beforeBook, "ordinary aura refreshes reuse learned spellbook discovery")
for _ = 1, 200 do buffs.events:OnEvent("UNIT_AURA", "party1") end
local activeTimers = 0
for _, timer in ipairs(timers) do if not timer.cancelled then activeTimers = activeTimers + 1 end end
equal(activeTimers, 2, "raid aura bursts share one queued refresh alongside the range deadline")
local stale
for _, timer in ipairs(timers) do
    if not timer.cancelled and timer.delay == 0.15 then stale = timer end
end
SetCombat(true); buffs.controller:RunState("combat"); buffs.events:OnEvent("PLAYER_REGEN_DISABLED")
equal(buffs.bar:IsShown(), false, "secure combat entry hides the protected bar")
equal(buffs.timer, nil, "combat entry cancels pending scans")
equal(Suite.BuffReminders.deadline, nil, "combat entry cancels group range rechecks")
local beforeCombatReads, beforeMade = reads, made
local beforeCombatMessages = #messages
buffs.buttons[1]:PostClick("LeftButton", false)
equal(#messages, beforeCombatMessages, "combat clicks never send buff requests")
stale.callback(); buffs:Refresh(); buffs:Collect()
equal(reads, beforeCombatReads, "combat performs no aura scans")
equal(made, beforeMade, "combat creates no protected action controls")
LeaveCombat(); buffs.events:OnEvent("PLAYER_REGEN_ENABLED")
equal(buffs.bar:IsShown(), true, "combat exit rebuilds from current readable data")
local nativeAura = C_UnitAuras.GetAuraDataByIndex
C_UnitAuras.GetAuraDataByIndex = function() return secret end; buffs:Refresh()
equal(#buffs.entries, 0, "secret aura results cannot become missing buffs")
C_UnitAuras.GetAuraDataByIndex = function() return { name = secret, spellId = 1459 } end; buffs:Refresh()
equal(#buffs.entries, 0, "secret individual aura fields keep absence unknown")
C_UnitAuras.GetAuraDataByIndex = function() error("Aura access unavailable") end; buffs:Refresh()
equal(#buffs.entries, 0, "API access failure is not an empty aura list")
C_UnitAuras.GetAuraDataByIndex = function() return { name = "Other buff", spellId = 123 } end; buffs:Refresh()
equal(#buffs.entries, 0, "bounded incomplete aura lists cannot prove absence")
C_UnitAuras.GetAuraDataByIndex = nativeAura
C_Secrets.ShouldUnitAuraIndexBeSecret = function() return secret end; buffs:Refresh()
equal(#buffs.entries, 0, "unreadable aura predicate rejects scanning")
C_Secrets.ShouldUnitAuraIndexBeSecret = function() return false end
resting = secret; buffs:Refresh(); equal(#buffs.entries, 0, "unknown resting state hides the bar")
resting = false
units.player.class, learned = "HUNTER", { 13165 }; buffs.bookDirty = true
auras.player = { { name = "Aspect of the Monkey", spellId = 13163 } }; buffs:Refresh()
equal(Find("self", "aspect"), nil, "any active hunter aspect satisfies upkeep without asking for every aspect")
auras.player = {}; buffs:Refresh()
local aspect, aspectButton = Find("self", "aspect")
equal(aspectButton.attributes.spell1, 13165, "missing aspect is a learned self-cast action")
buffs:Cycle(aspect); Flush(); equal(Find("self", "aspect"), nil, "cycling after the last learned alternative hides its family")
buffs:ResetChoices(); Flush(); equal(Find("self", "aspect").spell.id, 13165, "restoring choices brings hidden families back")
raid = true; units.raid1 = units.player; auras.raid1 = auras.player
Unit("raid2", "MAGE"); Unit("raid3", "DRUID"); Unit("raid4", "PRIEST")
units.raid3.party = false
equal(#buffs:Roster(), 4, "raid roster removes the duplicate player GUID")
units.raid4.class = "PALADIN"; buffs:Refresh()
equal(Find("incoming", "aura") ~= nil, true, "a party paladin can supply a missing native aura")
units.raid4.party = false; buffs:Refresh()
equal(Find("incoming", "aura"), nil, "incoming party auras do not infer coverage from another raid subgroup")
units.raid4.class, units.raid4.party = "PRIEST", true
units.raid2.class,units.raid4.class="HUNTER","ROGUE"
units.player.class, learned = "WARRIOR", { 6673 }; buffs.bookDirty = true; buffs:Refresh()
equal(Find("group", "shout"), nil, "missing party shouts stay hidden outside combat")
equal(Find("self", "shout"), nil, "missing personal shout stays hidden outside combat")
auras.player = { { name = "Battle Shout", spellId = 6673 } }; buffs:Refresh()
equal(Find("group", "shout"), nil, "missing party coverage cannot reveal an out-of-combat shout")
units.player.class, learned = "ROGUE", {}; buffs.bookDirty = true; auras.player = {}; buffs:Refresh()
units.raid2.class = "WARRIOR"; buffs:Refresh()
equal(Find("incoming", "shout"), nil, "incoming shout suggestions stay hidden outside combat")
units.raid2.class = "HUNTER"; Flush()
raid = false; auras.player = {}; units.player.class, learned = "ROGUE", {}; buffs.bookDirty, buffs.itemsDirty = true, true
weapons[16], weapons[17], enchants[0], enchants[1] = 1, 99, { { hasEnchant = true, enchantType = 2 } }, {}
buffs:Refresh()
do
    local main, off = enchants[0], weapons[17]
    enchants[0], weapons[17] = {}, nil
    buffs:Refresh()
    buffs.events:OnEvent("UNIT_INVENTORY_CHANGED", "player")
    equal(buffs.work, nil, "unchanged plain weapons skip a general inventory update")
    enchants[0] = main
    buffs.events:OnEvent("UNIT_INVENTORY_CHANGED", "player")
    equal(type(buffs.work), "table", "a newly enchanted weapon still refreshes reminders")
    weapons[17] = off
    buffs:Refresh()
end
local poison, poisonButton = Find("poison", "MH")
equal(poisonButton.attributes.type1, nil, "poison application requires an explicit carried-item choice")
equal(poison.spell.icon, 777, "carried poison choices use the actual item icon before selection")
equal(Find("poison", "OH"), nil, "shield off hands never request poison")
buffs:Cycle(poison); Flush(); poison, poisonButton = Find("poison", "MH")
equal(poisonButton.attributes.macrotext1, "/use item:9001\n/use 16", "chosen carried poison targets its exact equipped hand")
equal(poison.spell.icon, 777, "carried-item icons are read through the modern item API")
local nativeIcon = C_Item.GetItemIconByID; C_Item.GetItemIconByID = function() return secret end
buffs:Refresh(); equal(Find("poison", "MH").spell.icon, 132273, "unavailable poison icons keep a readable fallback")
C_Item.GetItemIconByID = nativeIcon
carried[1].name = "Sofort wirkendes Gift"; buffs.itemsDirty = true
equal(#buffs:PoisonChoices(), 2, "native localized poison spell names recognize carried items")
carried[1].name = "Instant Poison"
local poisonScans = itemReads; buffs:Refresh(); equal(itemReads, poisonScans, "aura changes reuse carried poison metadata")
carried = {}; poisonButton:PreClick("LeftButton")
equal(poisonButton.attributes.type1, nil, "removed poison cancels a stale item action")
Flush()
local noPoison, noPoisonButton = Find("poison", "MH")
equal(noPoison ~= nil, true, "missing poison remains in the reminder model")
equal(noPoisonButton, nil, "missing poison supplies never leave an MH placeholder on the bar")
equal(NoticeCount("Main-hand"), 1, "missing poison supplies produce a local hand reminder")
local noPoisonNotices = NoticeCount("Main-hand"); buffs:Refresh()
equal(NoticeCount("Main-hand"), noPoisonNotices, "unchanged missing poison supplies do not spam chat")
carried = { { id = 9001, name = "Instant Poison", icon = 132273, class = 0, subclass = 6 } }
enchants[0] = { { hasEnchant = true, enchantType = 3 } }; buffs.itemsDirty = true; buffs:Refresh()
equal(Find("poison", "MH"), nil, "native active imbue satisfies rogue poison upkeep independently of oils")
enchants[0] = {}; buffs.events:OnEvent("WEAPON_ENCHANT_CHANGED"); Flush()
equal(Find("poison", "MH") ~= nil, true, "native enchant expiry event restores the missing poison reminder")
weapons[16]=6256
buffs:Refresh()
equal(Find("poison", "MH"),nil,"a fishing pole suppresses rogue poison reminders")
weapons[16]=1
buffs:Refresh()
equal(Find("poison", "MH")~=nil,true,"restoring a weapon brings back its poison reminder")
enchants[0] = secret; buffs:Refresh(); equal(Find("poison", "MH"), nil, "restricted enchant records cannot establish missing poison")
units.player.class, learned = "SHAMAN", { 8232 }; buffs.bookDirty = true
enchants[0] = { { hasEnchant = true, enchantType = 2 } }; buffs:Refresh()
local imbue, imbueButton = Find("self", "imbue")
equal(imbue.spell.id, 8232, "temporary oils do not satisfy shaman weapon imbues")
weapons[16]=6256
imbueButton:PreClick("LeftButton")
equal(imbueButton.attributes.type1,nil,"equipping a fishing pole cancels a stale weapon buff button")
buffs:Refresh()
equal(Find("self", "imbue"),nil,"a fishing pole suppresses shaman imbue reminders")
weapons[16]=1; buffs:Refresh(); imbue,imbueButton=Find("self", "imbue")
enchants[0] = { { hasEnchant = true, enchantType = 3 } }
imbueButton:PreClick("LeftButton")
equal(imbueButton.attributes.type1, nil, "already applied weapon imbue cancels stale recasting")
do
    local oldMenu, oldCreate=Suite.Menus, CreateFrame
    local incomingEnabled=Suite.db.missingBuffIncoming
    Suite.db.missingBuffIncoming=false
    local function RunHideScript(frame)
        local hide=frame.Hide
        frame.Hide=function(self)
            local shown=self:IsShown()
            hide(self)
            if shown and self.OnHide then self:OnHide() end
        end
    end
    CreateFrame=function(...)
        local frame=oldCreate(...)
        frame.EnableKeyboard=function() end
        frame.SetPropagateKeyboardInput=function() end
        RunHideScript(frame)
        return frame
    end
    assert(loadfile("src/WoWForeverSuite/Menus.lua"))("WoWForeverSuite",Suite)
    local menu=Suite.Menus
    local function Option(label)
        for _,row in ipairs(menu.rows) do if row.entry and row.entry.label==label then return row end end
    end
    Spell(8024,"Flametongue Weapon"); Spell(8017,"Rockbiter Weapon"); Spell(8018,"Rockbiter Weapon")
    Spell(324,"Lightning Shield")
    learned={324,8024,8017}; buffs.bookDirty=true; enchants[0]={}; buffs:Refresh()
    local _, button=Find("self","imbue")
    local _, shieldButton=Find("self","shield")
    local oldHide=button.Hide
    RunHideScript(button)
    button:PreClick("RightButton")
    equal(button.attributes.type2,nil,"right-click does not register an imbue cast")
    button:PostClick("RightButton",false)
    equal(menu.owner.allPoints,button,"imbue menu follows the original icon")
    equal(Option("Automatic").entry.selected(),true,"no choice stays automatic until a menu item is picked")
    equal(Option("Flametongue Weapon")~=nil,true,"learned Flametongue is offered")
    equal(Option("Windfury Weapon"),nil,"unlearned Windfury is omitted")
    auras.player={{spellId=324,name="Lightning Shield",duration=600,expirationTime=clock+600}}
    buffs.events:OnEvent("UNIT_AURA","player"); Flush()
    local _, movedButton=Find("self","imbue")
    equal(movedButton,shieldButton,"casting Lightning Shield moves the imbue to the freed icon slot")
    equal(button:IsShown(),false,"the original imbue button is retired by the refresh")
    equal(menu.frame:IsShown(),true,"the open menu survives the icon moving")
    equal(menu.owner.allPoints,movedButton,"the open menu follows the imbue's new icon")
    SetCombat(true); Option("Rockbiter Weapon").entry.callback(); SetCombat(false)
    equal(Suite.db.missingBuffChoices["SHAMAN:imbue"],nil,"an open menu cannot change the choice in combat")
    Option("Rockbiter Weapon"):OnClick()
    equal(Find("self","imbue").spell.id,8017,"selecting Rockbiter replaces the visible reminder")
    equal(Suite.db.missingBuffChoices["SHAMAN:imbue"],8017,"selected imbue is saved by spell family")
    learned={8024,8018}; buffs.bookDirty=true; buffs:Refresh()
    equal(Find("self","imbue").spell.id,8018,"learning a higher rank keeps the selected imbue")
    equal(buffs:InitializeChoices(Suite.db.missingBuffChoices)["SHAMAN:imbue"],8017,"saved preference survives normalization")
    movedButton:PostClick("RightButton",false)
    Option("Automatic"):OnClick()
    equal(Find("self","imbue").spell.id,8024,"Automatic restores the default learned imbue")
    movedButton:PostClick("RightButton",false)
    enchants[0]={{hasEnchant=true,enchantType=3}}; buffs:Refresh()
    equal(menu.frame:IsShown(),false,"an applied imbue dismisses its now-irrelevant picker")
    button.Hide=oldHide; enchants[0]={}; auras.player={}
    Suite.db.missingBuffIncoming=incomingEnabled
    Suite.Menus, CreateFrame=oldMenu, oldCreate
end
learned = { 8232, 8075, 5675, 8512 }; buffs.bookDirty = true; buffs:Refresh()
for _, key in ipairs({ "earth", "water", "meleetotem" }) do
    equal(Find("self", key), nil, "totems never produce personal upkeep reminders")
    equal(Find("group", key), nil, "totems never produce outgoing group reminders")
end
local oldProvider = units.party1.class
units.party1.class = "SHAMAN"
for _, class in ipairs({ "WARRIOR", "ROGUE", "HUNTER", "PALADIN", "SHAMAN", "DRUID", "MAGE", "PRIEST", "WARLOCK" }) do
    units.player.class, learned = class, {}; buffs.bookDirty = true; buffs:Refresh()
    for _, key in ipairs({ "earth", "water", "meleetotem" }) do
        equal(Find("incoming", key), nil, "no class receives incoming totem requests")
    end
end
units.party1.class = oldProvider
local migrated = buffs:InitializeChoices({ ["SHAMAN:earth"] = 8075, ["SHAMAN:water"] = 5675,
    ["SHAMAN:meleetotem"] = 8512, ["SHAMAN:shield"] = 324 })
equal(migrated["SHAMAN:earth"], nil, "obsolete earth totem choice is discarded")
equal(migrated["SHAMAN:water"], nil, "obsolete water totem choice is discarded")
equal(migrated["SHAMAN:meleetotem"], nil, "obsolete melee totem choice is discarded")
equal(migrated["SHAMAN:shield"], 324, "shaman shield choices are preserved")
Suite.db.missingBuffClass = false; auras.player = {}
units.player.class, learned = "PALADIN", { 465 }; buffs.bookDirty = true
auras.player = { { name = "Devotion Aura", spellId = 465 } }; buffs:Refresh()
local coverage, coverageButton = Find("group", "aura")
equal(coverage.passive, true, "already active toggle auras show group coverage reminders")
equal(coverageButton.attributes.type1, nil, "group reminders never toggle a currently active aura off")
auras.player = {}; buffs:Refresh(); coverage, coverageButton = Find("group", "aura")
equal(coverageButton.attributes.type1, "spell", "an inactive party aura can be activated for the group")
auras.player = { { name = "Devotion Aura", spellId = 465 } }; coverageButton:PreClick("LeftButton")
equal(coverageButton.attributes.type1, nil, "a newly active aura cancels a stale group toggle on release")
units.player.class, learned, auras.player = "MAGE", { 1461 }, {}; buffs.bookDirty = true
local delayed, requests = spells[1461], {}; spells[1461] = nil
C_Spell.RequestLoadSpellData = function(id) requests[id] = (requests[id] or 0) + 1 end
buffs:Refresh(); buffs:Refresh()
equal(Find("self", "intellect"), nil, "unavailable learned spell data does not fabricate a usable action")
equal(requests[1461], 1, "unavailable public spell data is requested once without polling")
spells[1461] = delayed; buffs.events:OnEvent("SPELL_DATA_LOAD_RESULT", 1461, true); Flush()
equal(Find("group", "intellect").spell.id, 1461, "asynchronous spell data completion rebuilds learned actions")
equal(buffs:InitializeChoices(secret)["MAGE:armor"], nil, "secret choice tables are discarded")
equal(buffs:InitializeChoices({ ["MAGE:armor"] = secret, bad = 42 })["MAGE:armor"], nil, "secret choices and unrecognized keys are discarded")
equal(buffs:InitializeChoices({ ["MAGE:armor"] = 0 })["MAGE:armor"], 0, "hidden family choice survives normalization")
-- Expiry, custom spells, coating choices and passive combat presentation.
do
    local extra = Suite.BuffReminders
    local originalUnits, originalAuras, originalLearned, originalClock = units, auras, learned, clock
    local originalMacroDB = Suite.macroDB
    local originalNotices, originalNoticeTimes = buffs.notices, buffs.noticeTimes
    buffs.notices, buffs.noticeTimes = {}, {}
    local settings = { Suite.db.missingBuffSelf, Suite.db.missingBuffOutgoing, Suite.db.missingBuffIncoming, Suite.db.missingBuffClass }
    units, auras = {}, {}; Unit("player", "MAGE", 60); Unit("party1", "MAGE", 60)
    Suite.db.missingBuffIncoming, Suite.db.missingBuffOutgoing = false, false
    Suite.db.missingBuffSelf, Suite.db.missingBuffClass, Suite.db.missingBuffExpiry = true, true, true
    Suite.db.missingBuffWarning = 60; clock = 100; learned = { 1461 }; buffs.bookDirty = true
    auras.player = { { name = "Arkane Intelligenz", spellId = 1461, duration = 3600, expirationTime = clock + 61 } }
    buffs:Refresh()
    equal(Find("self", "intellect"), nil, "long buff remains covered before its warning")
    equal(extra.deadline ~= nil, true, "next expiry warning schedules a cancellable deadline")
    equal(extra.deadline.delay > 1 and extra.deadline.delay < 2, true, "deadline targets the warning boundary")
    clock = 102; local deadline = extra.deadline; deadline.callback()
    local entry, button = Find("self", "intellect")
    equal(entry.remaining, 59, "long buff warns without waiting for another aura event")
    equal(button.countdown.text, "59", "refresh reminder shows the remaining aura duration")
    local originalCooldown = C_Spell.GetSpellCooldown
    C_Spell.GetSpellCooldown = function(id)
        if id == 61304 then return { duration = 1.5, startTime = clock } end
        if id == 1461 then return { duration = 8, startTime = clock, isOnGCD = false } end
    end
    buffs.events:OnEvent("SPELL_UPDATE_COOLDOWN")
    equal(button.cooldownSwipe:IsShown(), true, "the spell cooldown swipes below the aura number")
    equal(button.cooldownSwipe.timing[2], 8, "the swipe uses the spell cooldown independently")
    clock = 103; buffs.expiryTimer.callback()
    equal(button.countdown.text, "58", "aura countdown ticks without another aura event")
    C_Spell.GetSpellCooldown = function() return { duration = 1.5, startTime = clock, isOnGCD = true } end
    buffs.events:OnEvent("SPELL_UPDATE_COOLDOWN")
    equal(button.cooldownSwipe:IsShown(), true, "the clickable spell shows the global cooldown swipe")
    equal(button.cooldownSwipe.timing[2], 1.5, "the swipe follows the reported global cooldown duration")
    equal(button.countdown.text, "58", "the GCD leaves the aura countdown independent")
    local nativeDuration, applied, excluded = {}, nil, nil
    local previousDuration = C_Spell.GetSpellCooldownDuration
    button.cooldownSwipe.SetCooldownFromDurationObject = function(_, duration) applied = duration end
    C_Spell.GetSpellCooldownDuration = function(id, ignoreGCD)
        if id ~= 1461 then return end
        excluded = ignoreGCD
        return nativeDuration
    end
    buffs.events:OnEvent("SPELL_UPDATE_COOLDOWN")
    equal(excluded, false, "native clickable spells request cooldowns including the GCD")
    equal(applied, nativeDuration, "the swipe animates the native duration object")
    button.cooldownSwipe.SetCooldownFromDurationObject = nil
    C_Spell.GetSpellCooldownDuration = previousDuration
    C_Spell.GetSpellCooldown = function() return { duration = 0, startTime = 0 } end
    buffs.events:OnEvent("SPELL_UPDATE_COOLDOWN")
    equal(button.cooldownSwipe:IsShown(), false, "the swipe clears when the spell is ready")
    C_Spell.GetSpellCooldown = originalCooldown
    equal(button.attributes.type1, "spell", "expiring outside-combat reminder retains native click action")
    auras.player[1].expirationTime = clock + 3600; button:PreClick("LeftButton")
    equal(button.attributes.type1, nil, "freshly refreshed aura cancels stale expiry click")
    auras.player[1].duration, auras.player[1].expirationTime = 1799, clock + 16; buffs:Refresh()
    equal(Find("self", "intellect"), nil, "short buff does not use the long-buff interval")
    auras.player[1].expirationTime = clock + 15; buffs:Refresh()
    equal(Find("self", "intellect") ~= nil, true, "short buff warns at fifteen seconds")
    auras.player[1].duration, auras.player[1].expirationTime = 1800, clock + 60; buffs:Refresh()
    equal(Find("self", "intellect") ~= nil, true, "thirty-minute full duration uses long interval")
    auras.player[1].expirationTime = secret; buffs:Refresh()
    equal(Find("self", "intellect"), nil, "restricted expiry cannot imply imminent expiration")
    auras.player[1].duration, auras.player[1].expirationTime = secret, clock + 16; buffs:Refresh()
    equal(Find("self", "intellect"), nil, "unknown full duration uses the later short warning")
    auras.player[1].expirationTime = 0; buffs:Refresh()
    equal(Find("self", "intellect"), nil, "permanent aura never expires")
    auras.player = { { name = "Arkane Intelligenz", spellId = 1461, duration = 3600, expirationTime = clock + 20 },
        { name = "Arcane Brilliance", spellId = 23028, duration = 3600, expirationTime = clock + 200 } }
    buffs:Refresh(); equal(Find("self", "intellect"), nil, "another covering equivalent suppresses an expiring rank")
    equal(extra.deadline.delay > 140, true, "equivalent coverage schedules the last covering aura")
    auras.player = { { name = "Arkane Intelligenz", spellId = 1461 } }
    auras.party1 = { { name = "Arkane Intelligenz", spellId = 1461, duration = 3600, expirationTime = clock + 10 } }
    Suite.db.missingBuffOutgoing = true; buffs:Refresh()
    equal(Find("group", "intellect").names[1], "Name party1", "expiring group member becomes the next click target")
    Suite.db.missingBuffExpiry = false; buffs:Refresh()
    equal(Find("group", "intellect"), nil, "expiry toggle leaves missing-only behavior intact")
    equal(extra:Custom(secret)[1], nil, "restricted custom tables are rejected")
    equal(#extra:Custom({ { id = secret }, { id = 9005 }, { id = 9005 } }), 1, "custom validation rejects secrets and duplicates")
    Spell(9005, "Custom Guard"); learned = { 1461, 9005 }; buffs.bookDirty = true
    equal(extra:AddCustom("9005", false), true, "custom spell IDs can be saved without casting")
    equal(extra:AddCustom("9005", true), false, "custom duplicates are rejected")
    equal(extra:AddCustom("not a spell", false), false, "invalid custom input is rejected")
    extra:OpenOptions()
    local manager=Suite.BuffSettings
    equal(manager.panel:IsShown(), true, "custom learned-name controls open from settings")
    equal(manager.saved[1].label.text:find("Custom Guard", 1, true) ~= nil, true, "custom editor shows the saved spell")
    manager.saved[1].scope:OnClick()
    equal(Suite.db.missingBuffCustom[1].group, true, "scope control enables group watching")
    manager.saved[1].scope:OnClick()
    equal(Suite.db.missingBuffCustom[1].group, false, "scope control restores self watching")
    manager.search:OnEscapePressed()
    equal(manager.panel:IsShown(), true, "Escape leaves the single buff page open")
    buffs:Refresh(); local custom, customButton = Find("self", "CUSTOM:9005")
    equal(custom.spell.id, 9005, "learned custom spell gets its own reminder")
    equal(customButton.attributes.spell1, 9005, "custom click binds the learned spell")
    customButton:PostClick("RightButton", false); buffs:Refresh()
    equal(Find("self", "CUSTOM:9005"), nil, "custom reminder can be hidden by right-click")
    equal(buffs:InitializeChoices(Suite.db.missingBuffChoices, Suite.db.missingBuffCustom)["CUSTOM:9005"], 0, "hidden custom choice survives saved-data normalization")
    Suite.db.missingBuffChoices["CUSTOM:9005"] = nil
    Suite.db.missingBuffCustom[1].group = true; buffs:Refresh()
    equal(Find("group", "CUSTOM:9005").unit, "player", "custom group opt-in includes the player as the first missing recipient")
    equal(#Find("group", "CUSTOM:9005").names,2,"custom buff combines player and party names")
    learned = { 1461 }; buffs.bookDirty = true; buffs:Refresh()
    equal(Find("self", "CUSTOM:9005"), nil, "unlearned custom spells never become actions")
    equal(Find("group", "CUSTOM:9005"), nil, "unlearned custom group spells never become actions")
    Suite.db.missingBuffCustom = {}
    -- Prepared standard coating choices use no macro creation or automatic item use.
    local savedCarried = carried
    carried = { { id = 9001, name = "Selected Oil", icon = 777, class = 0, subclass = 6 } }
    local supplyIncomplete = false
    Suite.MacroItems.Scan = function()
        itemReads = itemReads + 1
        local byID = {}; for _, item in ipairs(carried) do byID[item.id] = item end
        return { list = carried, byID = byID, incomplete = supplyIncomplete }
    end
    Suite.macroDB = { entries = { { recipe = "mainhand", item = 9001 } } }
    weapons[16] = 50; buffs.itemsDirty = true
    local enchantInfo
    C_PaperDollInfo = { GetTemporaryEnchantmentInfo = function(slot) equal(slot, 16, "coating reader uses inventory slot sixteen"); return enchantInfo end }
    Suite.db.missingBuffWeapons = true; buffs:Refresh()
    do
        local reads = itemReads
        buffs.itemsDirty = true
        buffs.events:OnEvent("PLAYER_REGEN_ENABLED")
        equal(buffs.work and buffs.work.shared, true, "dirty coatings join the inventory queue on combat exit")
        buffs.events:OnEvent("BAG_UPDATE_DELAYED")
        equal(itemReads, reads, "loot and combat exit wait for the same pass")
        Flush()
        equal(itemReads, reads + 1, "one supply scan covers the exit and bag notification")
        equal(buffs.bar:IsShown(), true, "updated coating actions become visible after the shared pass")
        Suite.Inventory:QueueRead(function() end)
        buffs.events:OnEvent("PLAYER_REGEN_ENABLED")
        equal(buffs.work and buffs.work.shared, true, "clean exit joins an already pending supply pass")
        buffs.events:OnEvent("BAG_UPDATE_DELAYED")
        Flush()
        equal(itemReads, reads + 2, "following loot and exit refresh use one supply read")
        equal(buffs.bar:IsShown(), true, "joined exit restores the coating action")
    end
    local coating
    for _, item in ipairs(buffs.entries) do if item.kind == "coating" then coating = item end end
    equal(coating.item.id, 9001, "selected carried oil supplies a coating reminder")
    equal(extra:CoatingClick(coating), true, "coating click revalidates current inventory")
    equal(coating.spell.icon, 777, "coatings resolve the native item icon instead of relying on scanner-only metadata")
    do
        local globals = { "ActionButton1", "ActionButton2", "ActionButton3", "GetActionInfo", "GetBindingKey",
            "GetBindingAction", "GetMacroInfo", "C_ActionBar", "C_PaperDollInfo" }
        local saved = {}; for _, key in ipairs(globals) do saved[key] = _G[key] end
        local oldSlot, oldLabels = weapons[17], buffs.bindingLabels
        local oldItemCooldown, oldItemSpell = C_Item.GetItemCooldown, C_Item.GetItemSpell
        local oldSpellCooldown = C_Spell.GetSpellCooldown
        C_PaperDollInfo = { GetTemporaryEnchantmentInfo = function() return nil end }
        weapons[17] = 50
        Suite.macroDB.entries[2] = { recipe = "offhand", item = 9001 }
        for index = 1, 3 do
            _G["ActionButton" .. index] = { action = index, bindingAction = "ACTIONBUTTON" .. index, IsVisible = function() return true end }
        end
        GetActionInfo = function(slot)
            if slot == 1 then return "item", 9001 end
            if slot == 2 or slot == 3 then return "macro", slot end
        end
        GetBindingKey = function(command) return command:match("^ACTIONBUTTON([123])$") end
        GetBindingAction = function(key) return "ACTIONBUTTON" .. key end
        GetMacroInfo = function(index)
            return "Coating", nil, "#showtooltip\n/use [nocombat] item:9001\n/use [nocombat] " .. (index + 14)
        end
        local itemDuration, spellDuration, actionDuration = 1.5, 1.25, {}
        C_Item.GetItemCooldown = function(id)
            equal(id, 9001, "item cooldown queries use the coating's item ID")
            return clock, itemDuration, true
        end
        C_Item.GetItemSpell = function() return "Coating", 9876 end
        C_Spell.GetSpellCooldown = function(id)
            if id == 61304 or id == 9876 then
                return { startTime = clock, duration = id == 61304 and 1.5 or spellDuration, isOnGCD = true }
            end
        end
        buffs.events:OnEvent("ACTIONBAR_SLOT_CHANGED"); buffs:Refresh()
        local _, main = Find("coating", "MH")
        local _, off = Find("coating", "OH")
        equal(main.bindingLabel.text, "2", "main hand shows its own coating macro shortcut")
        equal(off.bindingLabel.text, "3", "off hand shows its own coating macro shortcut even when the item is shared")
        equal(main.cooldownSwipe.timing[2], 1.5, "main-hand coating gets a cooldown swipe")
        equal(off.cooldownSwipe.timing[2], 1.5, "off-hand coating gets a cooldown swipe")
        local expectedSlot = 1
        C_ActionBar = { GetActionCooldownDuration = function(slot, ignoreGCD)
            equal(slot, expectedSlot, "the matching visible item or hand macro supplies cooldown timing")
            equal(ignoreGCD, false, "a bound coating uses native timing including the GCD")
            return actionDuration
        end }
        main.cooldownSwipe.SetCooldownFromDurationObject = function(self, value) self.native = value end
        buffs.events:OnEvent("ACTIONBAR_UPDATE_COOLDOWN")
        equal(main.cooldownSwipe.native, actionDuration, "native item timing animates the swipe")
        ActionButton1.IsVisible = function() return false end
        expectedSlot, actionDuration = 2, {}
        buffs.events:OnEvent("ACTIONBAR_PAGE_CHANGED")
        equal(main.cooldownSwipe.native, actionDuration, "a hand macro alone supplies native cooldown timing")
        ActionButton1.IsVisible = function() return true end
        main.cooldownSwipe.SetCooldownFromDurationObject = nil
        itemDuration = 0
        buffs.events:OnEvent("BAG_UPDATE_COOLDOWN")
        equal(off.cooldownSwipe.timing[2], 1.25, "an item use spell supplies the swipe when the item timer is idle")
        spellDuration = 0
        buffs.events:OnEvent("SPELL_UPDATE_COOLDOWN")
        equal(main.cooldownSwipe:IsShown(), false, "an unrelated GCD does not shade the main hand")
        equal(off.cooldownSwipe:IsShown(), false, "an unrelated GCD does not shade the off hand")
        ActionButton2.IsVisible = function() return false end
        buffs.events:OnEvent("ACTIONBAR_PAGE_CHANGED")
        equal(main.bindingLabel.text, "1", "the direct item binding is used when the hand-specific macro is hidden")
        equal(off.bindingLabel.text, "3", "paging leaves the other hand's matching key intact")
        local previousCombat, previousExpiry, previousOutgoing =
            Suite.db.missingBuffCombat, Suite.db.missingBuffExpiry, Suite.db.missingBuffOutgoing
        local sampledAt = clock
        C_PaperDollInfo.GetTemporaryEnchantmentInfo = function(slot)
            local initial = slot == 16 and 1750 or 5250
            return { hasExpirationTime = true, remainingTimeMs = math.max(0, initial - (clock - sampledAt) * 1000) }
        end
        Suite.db.missingBuffCombat, Suite.db.missingBuffExpiry, Suite.db.missingBuffOutgoing = true, true, false
        buffs:Refresh()
        _, main = Find("coating", "MH"); _, off = Find("coating", "OH")
        equal(main.countdown.text, "1", "main-hand countdown truncates fractional seconds like the native buff frame")
        equal(off.countdown.text, "5", "off-hand countdown truncates its own fractional seconds")
        equal(buffs.expiryTimer.delay, 0.25, "the next redraw is scheduled at the next whole-second boundary")
        SetCombat(true); extra:RefreshCombat()
        for index, normal in ipairs({ main, off }) do
            local passive = extra.combatButtons[index]
            equal(passive.entry.hand, normal.entry.hand, "weapon reminders keep the same left-to-right order")
            equal(passive.point[4], normal.point[4], "both weapon hands keep their horizontal position in combat")
            equal(passive.point[5], normal.point[5], "both weapon hands stay immediately under the title")
            equal(passive.bindingLabel.text, normal.bindingLabel.text, "shared layout preserves the hand shortcut")
            equal(passive.countdown.text, normal.countdown.text, "weapon expiry countdowns agree in and out of combat")
        end
        SetCombat(false); extra:RefreshCombat()
        clock = sampledAt + 0.3; buffs.expiryTimer.callback()
        equal(off.countdown.text, "4", "the off-hand label changes as soon as its next whole-second boundary passes")
        clock = sampledAt + 1; buffs.expiryTimer.callback()
        equal(main.countdown.text, "0", "a still-active coating can show zero whole seconds")
        clock = sampledAt + 1.75; buffs.expiryTimer.callback()
        equal(main.countdown.text, "", "the countdown clears at actual expiration")
        local refresh = buffs.timer
        equal(refresh ~= nil, true, "expiry schedules a fresh weapon check without an enchant event")
        refresh:Cancel(); refresh.callback()
        local missing, mainMissing = Find("coating", "MH")
        equal(mainMissing:IsShown(), true, "a zero-duration coating remains visible as a missing reminder")
        equal(missing.remaining, nil, "the missing reminder carries no stale expiry timer")
        equal(mainMissing.attributes.type1, "macro", "the missing reminder can still apply the coating")
        SetCombat(true); extra:RefreshCombat()
        equal(extra.combatButtons[1].entry.hand, "MH", "the passive combat bar shows the expired weapon coating")
        equal(extra.combatButtons[1].countdown.text, "", "the combat missing reminder has no expiry number")
        SetCombat(false); extra:RefreshCombat()
        Suite.db.missingBuffExpiry = false; buffs:Refresh()
        equal(Find("coating", "MH") ~= nil, true, "a completed enchant is missing even with expiry warnings off")
        equal(Find("coating", "OH"), nil, "the other hand stays covered with its expiry warning off")
        clock = sampledAt
        Suite.db.missingBuffCombat, Suite.db.missingBuffExpiry, Suite.db.missingBuffOutgoing =
            previousCombat, previousExpiry, previousOutgoing
        for _, key in ipairs(globals) do _G[key] = saved[key] end
        C_Item.GetItemCooldown, C_Item.GetItemSpell = oldItemCooldown, oldItemSpell
        C_Spell.GetSpellCooldown = oldSpellCooldown
        Suite.macroDB.entries[2], weapons[17], buffs.bindingLabels = nil, oldSlot, oldLabels
        buffs:Refresh()
        coating = Find("coating", "MH")
    end
    local availableOil = carried
    local oldNotices,oldNoticeTimes=buffs.notices,buffs.noticeTimes
    buffs.notices,buffs.noticeTimes={},{}
    carried = { { id = 9003, name = "Heavy Armor Kit", icon = 135346, class = 0, subclass = 6 } }
    buffs.itemsDirty = true;buffs:Refresh()
    local armorPrompt, armorButton = Find("coating", "MH")
    equal(#armorPrompt.choices,0,"armor kits cannot become alternative weapon coatings")
    equal(armorButton,nil,"armor kit alone never creates the reported Choose weapon coating icon")
    Suite.macroDB.entries[1].item=9003;buffs:Refresh()
    equal(Find("coating","MH"),nil,"previously selected armor kit is excluded from reminders and local notices")
    equal(extra:CoatingItem(buffs.items,{item=9003},16),nil,"armor kit cannot pass coating click revalidation")
    carried=availableOil;Suite.macroDB.entries[1].item=9001;buffs.itemsDirty=true;buffs:Refresh()
    buffs.notices,buffs.noticeTimes=oldNotices,oldNoticeTimes
    carried = { { id = 9002, name = "Alternative Oil", class = 0, subclass = 6 } }
    buffs.itemsDirty = true; buffs:Refresh()
    local alternativeCoating, alternativeButton = Find("coating", "MH")
    equal(alternativeCoating.item, nil, "alternative coating is not applied without an explicit choice")
    equal(#alternativeCoating.choices, 1, "compatible carried alternative is retained as a choice")
    equal(alternativeButton ~= nil, true, "compatible carried alternative stays on the missing-buff window")
    equal(alternativeButton.attributes.type1, nil, "choosing an alternative does not invent a secure item action")
    equal(alternativeCoating.spell.icon, 777, "alternative selection displays the real carried item icon")
    local oldOpenPage, oldSelected, openedCoating = Suite.GUI.OpenPage, Suite.GUI.macroSelected
    Suite.GUI.OpenPage = function(_, page) openedCoating = page end
    alternativeButton:PostClick("LeftButton", false)
    equal(openedCoating, "macros", "available coating choice opens its normal item selection page")
    equal(Suite.GUI.macroSelected, Suite.macroDB.entries[1], "coating choice selects the matching hand settings")
    Suite.GUI.OpenPage, Suite.GUI.macroSelected = oldOpenPage, oldSelected
    local beforeUnknownSupplies = NoticeCount("Main-hand")
    supplyIncomplete = true; carried = {}; buffs.itemsDirty = true; buffs:Refresh()
    equal(NoticeCount("Main-hand"), beforeUnknownSupplies, "unknown inventory never emits a no-supplies reminder")
    supplyIncomplete = false
    local beforeAbsentCoating = NoticeCount("Main-hand")
    carried = {}; buffs.itemsDirty = true; buffs:Refresh()
    equal(NoticeCount("Main-hand"), beforeAbsentCoating + 1, "known missing coating supplies produce one local notice")
    local absentCoating, absentButton = Find("coating", "MH")
    equal(absentCoating.item, nil, "missing selected coating is represented without an invented item")
    equal(absentButton, nil, "missing selected coating never creates the reported question-mark icon")
    local showSelf, showClass = Suite.db.missingBuffSelf, Suite.db.missingBuffClass
    Suite.db.missingBuffSelf, Suite.db.missingBuffClass = false, false; buffs:Refresh()
    equal(buffs.bar:IsShown(), false, "the reported single MH question-mark window is hidden when no action is available")
    for _, button in ipairs(buffs.buttons) do equal(button.attributes.type1, nil, "chat-only state releases stale secure actions") end
    Suite.db.missingBuffSelf, Suite.db.missingBuffClass = showSelf, showClass; buffs:Refresh()
    local absentNotices = NoticeCount("Main-hand"); buffs:Refresh()
    equal(NoticeCount("Main-hand"), absentNotices, "missing selected coating remains quiet while unchanged")
    units.player.class, learned, enchants[0] = "SHAMAN", { 8232 }, {}
    buffs.bookDirty = true; buffs:Refresh()
    equal(Find("self", "imbue") ~= nil, true, "learned weapon buff is offered when selected item is unavailable")
    local _, chatEntries = buffs:Route(buffs.entries)
    equal(#chatEntries, 0, "available learned weapon buff prevents an unavailable-item chat fallback")
    carried = availableOil; buffs.itemsDirty = true; buffs:Refresh()
    coating = Find("coating", "MH")
    equal(coating.item.id, 9001, "restocking restores the selected item action")
    local nativeWeaponInfo = C_Item.GetItemInfoInstant
    C_Item.GetItemInfoInstant = function(id) return id, nil, nil, "INVTYPE_WEAPON", nil, 2, 4 end
    carried = { { id = 9001, name = "Sharpening Stone", class = 0, subclass = 6, family = "sharp", tier = 1 } }
    buffs.itemsDirty = true; buffs:Refresh()
    local incompatibleStone, incompatibleButton = Find("coating", "MH")
    equal(incompatibleStone.item, nil, "a sharp stone cannot become an action for a blunt weapon")
    equal(#incompatibleStone.choices, 0, "incompatible stones are excluded from carried alternatives")
    equal(incompatibleButton, nil, "an incompatible carried stone does not create a placeholder")
    C_Item.GetItemInfoInstant = nativeWeaponInfo; carried = availableOil
    buffs.itemsDirty = true; buffs:Refresh(); coating = Find("coating", "MH")
    Suite.macroDB.entries[1].item = 9002
    equal(extra:CoatingClick(coating), false, "changed macro choice cancels a stale coating action")
    Suite.macroDB.entries[1].item = 9001
    enchantInfo = { hasExpirationTime = true, remainingTimeMs = 10000 }; buffs:Refresh()
    equal(extra:CoatingState(coating), false, "any active temporary coating provides coverage with expiry off")
    units.player.class, learned = "SHAMAN", { 8232 }; buffs.bookDirty = true; buffs:Refresh()
    equal(Find("self", "imbue"), nil, "selected standard coating avoids demanding a conflicting class imbue")
    Suite.db.missingBuffExpiry = true; buffs:Refresh()
    local needed, remaining = extra:CoatingState(coating)
    equal(needed, true, "selected coating warns before expiry")
    equal(remaining, 10, "native enchant milliseconds convert to seconds")
    weapons[16]=6256; buffs:Refresh()
    equal(Find("coating", "MH"),nil,"a fishing pole suppresses coating warnings")
    weapons[16]=50; buffs:Refresh()
    enchantInfo.remainingTimeMs = secret
    equal(extra:CoatingState(coating), false, "unknown remaining time never implies expiration")
    enchantInfo = secret; equal(extra:CoatingState(coating), nil, "restricted enchant records do not imply missing coating")
    enchantInfo = nil; weapons[16] = 51
    equal(extra:CoatingClick(coating), false, "weapon swap invalidates a stale coating action")
    weapons[16] = 50
    Suite.db.missingBuffCombat = true; units.player.class = "WARRIOR"; learned = { 6673 }; buffs.bookDirty = true
    auras.player, auras.party1 = {}, {}; buffs:Refresh()
    local carriedCoatingSlots = extra.combatSlots
    carried = {}; buffs.itemsDirty = true; buffs:Refresh()
    equal(extra.combatSlots, carriedCoatingSlots - 1, "unavailable coating cannot reserve an invisible combat slot")
    carried = { { id = 9002, name = "Alternative Oil", class = 0, subclass = 6 } }
    buffs.itemsDirty = true; buffs:Refresh()
    equal(extra.combatSlots, carriedCoatingSlots - 1, "outside-combat coating selection prompt cannot displace combat aura icons")
    carried = availableOil; buffs.itemsDirty = true; buffs:Refresh()
    equal(extra.combatSlots, carriedCoatingSlots, "restocking selected coating restores its usable combat slot")
    equal(extra.combatFrame.parent, UIParent, "passive combat panel has an independent ordinary parent")
    equal(extra.combatFrame.protected, false, "combat panel is explicitly independent of protected buttons")
    equal(#extra.combatButtons >= extra.combatSlots, true, "combat icons are prepared outside combat")
    local slots, first = extra.combatSlots, extra.combatButtons[1]
    extra.combatSlots = 10
    extra:BuildCombat()
    equal(#extra.combatButtons, 10, "fallback capacity grows past eight before combat")
    equal(extra.combatButtons[1], first, "growing the row reuses prepared buttons")
    extra.combatSlots = slots
    for _, button in ipairs(extra.combatButtons) do
        equal(button.backdrop.edgeFile, nil, "combat weapon borders do not use sliced corner textures")
        equal(#button.buffIconEdges, 4, "combat weapon icons have four flat border strips")
        for _, edge in ipairs(button.buffIconEdges) do
            equal(Suite.Theme.borders[edge].method, "SetColorTexture", "weapon border colors use solid textures without UV sampling")
        end
    end
    equal(extra.combatFrame.backdrop,nil,"combat weapon reminders have no separate background or border")
    equal(extra.combatFrame.mouseEnabled,false,"empty weapon host passes input through")
    equal(extra.combatTitle.text,"Missing Buffs","weapon reminders share the compact floating title")
    equal(extra.combatTitle.point[4],0,"weapon title has no horizontal offset from the shared row center")
    equal(extra.combatTitle.point[5],-11.5,"combat title matches the normal header center")
    local combatReads, forbidden = 0, false
    C_Secrets.ShouldSpellAuraBeSecret = function() return forbidden end
    local combatAura
    C_UnitAuras.GetAuraDataBySpellName = function(unit, name, filter)
        assert(InCombatLockdown(), "targeted combat getter is used only in combat")
        combatReads = combatReads + 1; return combatAura
    end
    do
        local native = Suite.CombatBuffs
        local oldCount = native.count
        native.count = 1
        extra:PlaceCombat()
        local _, _, size = buffs:BarLayout(1)
        local _, normalCoating = Find("coating", "MH")
        SetCombat(true); extra:RefreshCombat()
        equal(extra.combatButtons[1].entry.kind, "coating", "the weapon row is first even with fallback spells")
        equal(extra.combatButtons[2].point[4] - extra.combatButtons[1].point[4], size + 9, "fallback spell follows weapon")
        equal(extra.combatButtons[2].point[5], -25, "fallback spell stays on the weapon line")
        equal(extra.combatButtons[1].point[5], normalCoating.point[5],
            "the weapon reminder stays immediately under the title despite prepared native spell slots")
        combatAura = { name = "Battle Shout", spellId = 6673, duration = 120, expirationTime = clock + 16 }
        extra:RefreshCombat()
        equal(extra.combatButtons[1].entry.kind, "coating", "the weapon reminder remains visible after the spell is covered")
        equal(extra.combatButtons[1].point[4], -size / 2, "a lone weapon reminder centers under the title")
        equal(extra.combatButtons[1].point[5], -25, "changes to spell reminders do not move the weapon row")
        local oldCooldown = C_Item.GetItemCooldown
        C_Item.GetItemCooldown = function() return clock, 1.5, true end
        buffs.events:OnEvent("BAG_UPDATE_COOLDOWN")
        equal(extra.combatButtons[1].cooldownSwipe.timing[2], 1.5, "passive combat coatings respond to item cooldown events")
        local update, passes, onlyItems, mixed = extra.UpdateCombatCooldowns, 0
        extra.UpdateCombatCooldowns = function(_, _, _, itemsOnly, _, both) passes, onlyItems, mixed = passes + 1, itemsOnly, both end
        buffs.events:OnEvent("BAG_UPDATE_COOLDOWN")
        equal(extra.cooldownBagOnly, true, "a bag-only trailing pass can omit spell reminders")
        for i=1,20 do buffs.events:OnEvent("SPELL_UPDATE_COOLDOWN") end
        equal(passes, 0, "repeated combat cooldowns wait after the immediate item update")
        extra.cooldownTimer.callback()
        equal(passes, 1, "the trailing check sees the final cooldown state")
        equal(onlyItems, false, "spell events promote a pending bag update to a full GCD check")
        equal(mixed, false, "a real spell notification prevents mixed-only filtering")
        buffs.events:OnEvent("BAG_UPDATE_COOLDOWN")
        buffs.events:OnEvent("ACTIONBAR_UPDATE_COOLDOWN")
        extra.cooldownTimer.callback()
        equal(mixed, true, "a mixed bag and bar burst can skip unchanged spell-only sources")
        extra.UpdateCombatCooldowns = update
        C_Item.GetItemCooldown = oldCooldown
        SetCombat(false); native.count = oldCount; combatAura = nil; extra:PlaceCombat()
    end
    local framesBefore, bagReadsBefore, spellReadsBefore = made, itemReads, bookReads
    local nativeEvent, dispatches = extra.OnEvent, 0
    extra.OnEvent = function(self, event) dispatches = dispatches + 1; return nativeEvent(self, event) end
    SetCombat(true); buffs.controller:RunState("combat"); buffs.events:OnEvent("PLAYER_REGEN_DISABLED"); Flush()
    extra.OnEvent = nativeEvent
    equal(dispatches, 1, "combat reminder dispatch runs once after preview cleanup")
    equal(extra.combatFrame:IsShown(), true, "native combat entry reveals passive missing-buff reminders")
    resting=true;Suite.db.missingBuffRested=false;Suite.db.missingBuffCampfire=true
    extra:RefreshCombat()
    equal(extra.combatFrame:IsShown(),true,"secondary combat reminders remain visible in rested areas with both hiding preferences")
    equal(extra.combatButtons[2].entry.spell.id,6673,"resting does not remove missing combat buff information")
    resting=secret;extra:RefreshCombat()
    equal(extra.combatFrame:IsShown(),true,"unknown resting state cannot hide secondary combat reminders")
    resting=false;Suite.db.missingBuffCampfire=false
    equal(extra.combatButtons[2].entry.spell.id, 6673, "selected Battle Shout is combat useful")
    do
        local own, upkeep = Suite.db.missingBuffSelf, Suite.db.missingBuffClass
        local oldClass, outgoing = units.party1.class, Suite.db.missingBuffOutgoing
        Suite.db.missingBuffSelf, Suite.db.missingBuffClass = false, false
        units.party1.class, Suite.db.missingBuffOutgoing = "WARRIOR", true
        units.party1.range = false
        extra:RefreshCombat()
        local function Shout()
            for _, button in ipairs(extra.combatButtons) do
                if button.entry and button.entry.spell.id == 6673 then return button.entry end
            end
        end
        equal(Shout(), nil, "fallback combat reminders exclude out-of-range group members")
        units.party1.range = true; extra:RefreshCombat()
        equal(#Shout().names, 1, "fallback combat tooltip lists only the in-range missing member")
        equal(Shout().names[1], units.party1.name, "fallback combat reminder uses the in-range recipient")
        units.party1.range = nil; extra:RefreshCombat()
        equal(Shout(), nil, "fallback combat reminders suppress unknown group range")
        units.party1.range = true
        units.party1.class, Suite.db.missingBuffOutgoing = oldClass, outgoing
        Suite.db.missingBuffSelf, Suite.db.missingBuffClass = own, upkeep
        extra:RefreshCombat()
    end
    buffs.itemsDirty = true; extra:RefreshCombat()
    local dirtyCoating = false
    for _, button in ipairs(extra.combatButtons) do
        if button.entry and button.entry.kind == "coating" then dirtyCoating = true end
    end
    equal(dirtyCoating, false, "combat inventory changes suppress stale coating availability without a bag scan")
    buffs.itemsDirty = false; extra:RefreshCombat()
    equal(extra.combatButtons[1].attributes.type1, nil, "combat icon has no secure action")
    equal(extra.combatButtons[1].caption,nil,"combat fallback icons omit Missing and Soon captions")
    equal(extra.combatButtons[1].OnClick, nil, "combat icon cannot cast or use items")
    equal(made, framesBefore, "combat reminder updates create no frames")
    equal(itemReads, bagReadsBefore, "combat refresh performs no bag scans")
    equal(bookReads, spellReadsBefore, "combat refresh performs no spellbook discovery")
    equal(buffs.bar:IsShown(), false, "native secure driver keeps click-action bar hidden")
    combatAura = { name = "Battle Shout", spellId = 6673, duration = 120, expirationTime = clock + 16 }
    extra:RefreshCombat(); equal(extra.combatButtons[1].entry.kind, "coating", "covered shout is suppressed while coating can remain missing")
    local _, _, weaponSize = buffs:BarLayout(extra.combatSlots)
    equal(extra.combatButtons[1].point[4], -weaponSize / 2,
        "a lone ordinary reminder centers even when another ordinary slot is healthy")
    equal(extra.combatButtons[1].caption,nil,"combat weapon coating omits its old MH label")
    clock = clock + 2; extra:RefreshCombat()
    equal(extra.combatButtons[2].entry.spell.id, 6673, "short shout warns at its fifteen-second boundary in combat")
    forbidden = true; local priorReads = combatReads; extra:RefreshCombat()
    equal(combatReads, priorReads, "per-spell secrecy blocks targeted aura reads")
    equal(extra.combatButtons[1].entry.kind, "coating", "restricted aura is omitted instead of invented missing")
    forbidden = secret; priorReads = combatReads; extra:RefreshCombat()
    equal(combatReads, priorReads, "secret predicate result fails closed")
    local predicate = C_Secrets.ShouldSpellAuraBeSecret
    C_Secrets.ShouldSpellAuraBeSecret = nil
    C_Secrets.HasSecretRestrictions = function() return true end
    C_Secrets.ShouldAurasBeSecret = function() return false end
    extra:RefreshCombat()
    equal(combatReads, priorReads, "general aura policy cannot substitute for a missing per-spell predicate")
    C_Secrets.ShouldSpellAuraBeSecret = predicate
    forbidden = false; combatAura = secret; extra:RefreshCombat()
    equal(extra.combatButtons[1].entry.kind, "coating", "restricted aura result is omitted")
    combatAura = { name = "Different aura", spellId = 9005 }; extra:RefreshCombat()
    equal(extra.combatButtons[1].entry.kind, "coating", "mismatched targeted aura data is rejected")
    Suite.db.missingBuffWeapons = false; extra:RefreshCombat()
    equal(extra.combatFrame:IsShown(), false, "coating opt-out immediately suppresses cached combat coatings")
    Suite.db.missingBuffWeapons = true
    weapons[16] = 51; extra:RefreshCombat()
    equal(extra.combatFrame:IsShown(), false, "combat weapon swaps suppress old coating matches")
    combatAura = nil; Suite.db.missingBuffCombat = false; extra:Apply()
    equal(extra.combatFrame:IsShown(), false, "combat reminder opt-out hides passive widgets immediately")
    Suite.db.missingBuffCombat = true; extra:OnEvent("UNIT_AURA"); local cancelled = extra.combatTimer
    Suite.db.missingBuffs = false; buffs:Apply(); extra:Apply()
    if cancelled then cancelled.callback() end
    equal(extra.combatFrame:IsShown(), false, "cancelled late combat work cannot revive a disabled panel")
    equal(extra.deadline, nil, "disable cancels expiry deadlines")
    LeaveCombat()
    Suite.db.missingBuffs = true
    Suite.db.missingBuffExpiry, Suite.db.missingBuffCombat, Suite.db.missingBuffWeapons = false, false, false
    units, auras, learned, clock, carried = originalUnits, originalAuras, originalLearned, originalClock, savedCarried
    Suite.macroDB = originalMacroDB
    buffs.notices, buffs.noticeTimes = originalNotices, originalNoticeTimes
    Suite.MacroItems.Scan = function() itemReads = itemReads + 1; return { list = carried } end
    Suite.db.missingBuffSelf, Suite.db.missingBuffOutgoing, Suite.db.missingBuffIncoming, Suite.db.missingBuffClass = unpack(settings)
    buffs.bookDirty, buffs.itemsDirty = true, true; buffs:Apply(); extra:Apply()
end

-- Recipient relevance, visible incoming buffs and the name-based manager.
do
    local saved={db=Suite.db,units=units,auras=auras,learned=learned,raid=raid,resting=resting,
        secrets=C_Secrets,level=C_Spell.GetSpellLevelLearned,skill=C_SpellBook.GetNumSpellBookSkillLines,
        power=UnitPowerType}
    Suite.db=Suite.InitializeDB(nil);Suite.db.missingBuffs=true
    units,auras,learned,raid,resting={},{},{},false,false
    C_Secrets={ShouldUnitIdentityBeSecret=function() return false end,ShouldUnitAuraIndexBeSecret=function() return false end}
    Unit("player","HUNTER");Unit("party1","MAGE")
    spells[1459].level=0
    local powerReads=0;UnitPowerType=function() powerReads=powerReads+1;return 3,"ENERGY" end
    for _,class in ipairs({"HUNTER","MAGE","PRIEST","WARLOCK","PALADIN","SHAMAN","DRUID"}) do
        units.player.class=class;buffs.bookDirty=true;buffs:Refresh()
        local entry,button=Find("incoming","intellect")
        equal(entry~=nil,true,class.." receives a mana-based Intellect suggestion")
        equal(button~=nil,true,class.." incoming Intellect remains visible on the bar")
        equal(button.attributes.type1,nil,"incoming icon cannot cast a teammate's spell")
        equal(button.caption,nil,"incoming icon has no scope label")
    end
    equal(powerReads,0,"temporary power/form never masks a class's Mana capability")
    for _,class in ipairs({"WARRIOR","ROGUE"}) do
        units.player.class=class;buffs.bookDirty=true;buffs:Refresh()
        equal(Find("incoming","intellect"),nil,"non-mana class does not get default Intellect requests")
    end
    units.player.class="HUNTER";buffs.bookDirty=true
    C_SpellBook.GetNumSpellBookSkillLines=function() return secret end
    buffs:Refresh();local entry,button=Find("incoming","intellect")
    equal(button~=nil,true,"Hunter's incomplete own spellbook cannot suppress a Mage's incoming icon")
    equal(button.attributes.spell1,nil,"unavailable own book never binds a foreign spell")
    C_SpellBook.GetNumSpellBookSkillLines=saved.skill;buffs.bookDirty=true
    resting=true;buffs:Refresh()
    equal(Find("incoming","intellect")~=nil,true,"default reminders include rested areas")
    Suite.db.missingBuffRested=false;buffs:Refresh()
    equal(#buffs.entries,0,"rested-area suppression remains an optional preference")
    Suite.db.missingBuffRested=true;resting=false
    equal(Suite.db.missingBuffCampfire,false,"campfire hiding is opt-in")
    auras.player={{name="Campfire Nearby",spellId=1283391,duration=60}}
    buffs:Refresh()
    equal(Find("incoming","intellect")~=nil,true,"campfire does not hide normal reminders until selected")
    Suite.db.missingBuffCampfire=true;buffs.events:OnEvent("UNIT_AURA","player");Flush()
    equal(#buffs.entries,0,"campfire aura event hides out-of-combat reminders")
    equal(buffs.bar:IsShown(),false,"campfire hiding removes the normal bar")
    local original, scans = buffs.Auras, 0
    buffs.Auras = function(self, unit, ...)
        if unit == "player" then scans = scans + 1 end
        return original(self, unit, ...)
    end
    auras.player={};buffs.events:OnEvent("UNIT_AURA","player");Flush()
    buffs.Auras = original
    equal(scans,1,"campfire check shares the refresh's complete player scan")
    equal(Find("incoming","intellect")~=nil,true,"campfire aura removal restores normal reminders")
    auras.player={{name="Localized campfire",spellId=1283391}}
    equal(buffs:Context(),false,"campfire hiding recognizes the ID in other languages")
    auras.player={{name="Campfire Nearby",spellId=999999}}
    equal(buffs:Context(),false,"campfire hiding also recognizes the established English aura name")
    auras.player={secret}
    equal(buffs:CampfireNearby(),false,"unreadable aura never establishes campfire proximity")
    local oldPredicate=C_Secrets and C_Secrets.ShouldUnitAuraIndexBeSecret
    C_Secrets=C_Secrets or {};C_Secrets.ShouldUnitAuraIndexBeSecret=function() return true end
    local before=reads
    equal(buffs:CampfireNearby(),false,"restricted aura access does not establish campfire proximity")
    equal(reads,before,"campfire scan honors the per-index restriction before reading")
    C_Secrets.ShouldUnitAuraIndexBeSecret=oldPredicate
    SetCombat(true);before=reads
    equal(buffs:CampfireNearby(),false,"campfire detection is unavailable in combat")
    equal(reads,before,"campfire preference never scans combat auras")
    SetCombat(false);Suite.db.missingBuffCampfire=false;auras.player={}
    auras.player={{name="Arkane Intelligenz",spellId=1460}};buffs:Refresh()
    equal(Find("incoming","intellect"),nil,"localized lower-rank Intellect satisfies incoming family")
    auras.player={{name="Arcane Brilliance",spellId=23028}};buffs:Refresh()
    equal(Find("incoming","intellect"),nil,"group variant satisfies incoming family")
    auras.player={};units.party1.connected=false;buffs:Refresh()
    equal(Find("incoming","intellect"),nil,"disconnected Mage is not a provider")
    units.party1.connected=true;units.party1.visible=false;buffs:Refresh()
    equal(Find("incoming","intellect"),nil,"unseen Mage is not a provider")
    units.party1.visible=true;auras.player={secret};buffs:Refresh()
    equal(Find("incoming","intellect"),nil,"restricted aura data cannot prove a buff is missing")
    auras.player={};C_Spell.GetSpellLevelLearned=function() return secret end;buffs:Refresh()
    equal(Find("incoming","intellect"),nil,"restricted level metadata is never compared")
    C_Spell.GetSpellLevelLearned=saved.level
    units.party1.class="PRIEST";units.party1.level=29
    Spell(6346,"Fear Ward",20);buffs:Refresh()
    equal(Find("incoming","spirit"),nil,"Divine Spirit requires a level-thirty provider")
    units.party1.level=30;buffs:Refresh()
    equal(Find("incoming","spirit")~=nil,true,"baseline Divine Spirit is suggested without talent inference")
    equal(Find("incoming","fortitude")~=nil,true,"Fortitude is included")
    equal(Find("incoming","shadow")~=nil,true,"Shadow Protection is included")
    equal(Find("incoming","ward")~=nil,true,"baseline Fear Ward is included at the correct level")
    units.player.class="WARRIOR";buffs.bookDirty=true;buffs:Refresh()
    equal(Find("incoming","spirit")~=nil,true,"Spirit's health recovery remains useful to non-mana classes")
    Spell(19888,"Frost Resistance Aura",32)
    raid=true;units.raid1=units.player;auras.raid1=auras.player
    Unit("raid2","PALADIN",40);units.raid2.party=false
    buffs:Refresh()
    equal(Find("incoming","aura").spell.id,19888,"Forever resistance aura can be supplied across raid subgroups")
    equal(buffs:PartyOnly({party=true,partyRoots={[465]=true}},465),true,"ordinary Paladin aura remains party-only")
    raid=false;units.raid1,units.raid2=nil,nil
    -- Paladin alternatives are relevant per recipient, without demanding every blessing.
    Spell(19740,"Blessing of Might",4);Spell(19742,"Blessing of Wisdom",14);Spell(20217,"Blessing of Kings",20)
    units.party1.class,units.party1.level="PALADIN",40
    units.player.class="MAGE";auras.player={{name="Blessing of Might",spellId=19740}};buffs.bookDirty=true;buffs:Refresh()
    entry=Find("incoming","blessing")
    equal(entry.spell.id,19742,"caster receives Wisdom rather than physical Might")
    units.player.class="ROGUE";auras.player={{name="Blessing of Wisdom",spellId=19742}};buffs.bookDirty=true;buffs:Refresh()
    equal(Find("incoming","blessing").spell.id,19740,"Rogue does not accept Mana recovery as physical upkeep")
    auras.player={{name="Blessing of Kings",spellId=20217}};buffs:Refresh()
    equal(Find("incoming","blessing"),nil,"a relevant alternative satisfies the blessing family")
    units.player.class="PALADIN";units.party1.class="MAGE";Unit("party2","ROGUE")
    learned={19740,19742};auras.player={};auras.party1={};buffs.bookDirty=true;buffs:Refresh()
    local might,wisdom
    for _,item in ipairs(buffs.entries) do if item.kind=="group" and item.family.catalog.key=="blessing" then
        if item.spell.id==19740 then might=item elseif item.spell.id==19742 then wisdom=item end
    end end
    equal(wisdom.names[1],units.party1.name,"automatic outgoing blessing chooses learned Wisdom for a Mage")
    equal(might.names[1],units.player.name,"automatic outgoing Might includes the missing caster")
    equal(might.names[2],units.party2.name,"automatic outgoing blessing chooses learned Might for a Rogue")
    Suite.db.missingBuffChoices["PALADIN:blessing"]=19740;buffs:Refresh()
    local wrong=false;for _,item in ipairs(buffs.entries) do if item.kind=="group" and item.spell.id==19742 then wrong=true end end
    equal(wrong,false,"explicit alternative is respected rather than silently changed")
    -- Outgoing Intellect uses the same recipient model as incoming reminders.
    Suite.db.missingBuffChoices={};units.player.class="MAGE";units.party1.class="ROGUE";units.party2.class="HUNTER"
    Unit("party3","DRUID");learned={1459};buffs.bookDirty=true;buffs:Refresh()
    equal(#Find("group","intellect").names,3,"outgoing Intellect includes self, Hunter and Druid, excluding Rogue")
    Suite.db.missingBuffSmart=false;buffs:Refresh()
    equal(#Find("group","intellect").names,4,"class-aware defaults can be disabled deliberately")
    Suite.db.missingBuffSmart=true
    -- The single page exposes a hidden Warrior shout without any manager navigation.
    local manager=Suite.BuffSettings
    Spell(6673,"Battle Shout");units.player.class="WARRIOR";learned={6673};buffs.bookDirty=true
    Suite.db.missingBuffChoices={["WARRIOR:shout"]=0,["MAGE:intellect"]=0}
    manager:Dismiss();manager.filter="mine";manager.choiceQuery="";manager.page=1;manager.cachedLearned=nil
    manager.appearanceOpen=false;manager.advancedOpen=false;manager.spellsOpen=false
    Suite.GUI:Select("buffs")
    equal(Suite.SettingsCatalog.pages.buffs.views,nil,"buff reminders have no secondary navigation tabs")
    equal(manager.choices:IsShown(),true,"tracked buffs are present on the first page")
    equal(manager.choiceRows[1].record.key,"WARRIOR:shout","default class list exposes Battle Shout immediately")
    equal(manager.choiceRows[1].visible.checked,false,"saved hidden Battle Shout is visibly unchecked")
    equal(manager.choiceRows[1].detail.text:find("Hidden",1,true)~=nil,true,"hidden shout has an explicit inline reason")
    equal(manager.display:IsShown(),false,"appearance starts collapsed")
    equal(manager.visibility:IsShown(),false,"uncommon options start collapsed")
    equal(manager.spells:IsShown(),false,"custom editor starts collapsed")
    equal(Suite.db.missingBuffChoices["WARRIOR:shout"],0,"opening the simplified page preserves Off")
    equal(Suite.GUI.contentHeight,Suite.GUI.viewportHeight,"basic Warrior controls fit without scrolling")
    manager.choiceRows[1].visible:OnClick();Flush()
    equal(Suite.db.missingBuffChoices["WARRIOR:shout"],nil,"one checkbox click restores Battle Shout")
    equal(Suite.db.missingBuffChoices["MAGE:intellect"],0,"restoring shout preserves unrelated hidden buffs")
    Suite.db.missingBuffCombat=false;manager:Refresh()
    equal(manager.choiceRows[1].detail.text:find("Combat reminders off",1,true)~=nil,true,"shout explains a disabled combat switch beside the buff")
    manager.settings.missingBuffCombat:OnClick();Flush()
    equal(Suite.db.missingBuffCombat,true,"combat reminders can be enabled directly on the same page")
    equal(Suite.db.missingBuffChoices["MAGE:intellect"],0,"main switches do not reset family choices")
    local selfScope,outgoingScope=Suite.db.missingBuffSelf,Suite.db.missingBuffOutgoing
    Suite.db.missingBuffSelf=false;Suite.db.missingBuffOutgoing=false;manager:Refresh()
    equal(manager.choiceRows[1].detail.text:find("My buffs and party / raid are off",1,true)~=nil,true,"shout explains when all recipient scopes are off")
    Suite.db.missingBuffOutgoing=true;manager:Refresh()
    equal(manager.choiceRows[1].detail.text:find("Party / raid only",1,true)~=nil,true,"shout explains when personal reminders are off")
    Suite.db.missingBuffSelf,Suite.db.missingBuffOutgoing=selfScope,outgoingScope;manager:Refresh()
    manager.appearanceToggle:OnClick()
    equal(manager.display:IsShown(),true,"appearance expands in place")
    Suite.GUI:ScrollTo(0)
    local selectedPage=manager.page
    manager.choiceRows[1].visible:OnMouseWheel(-1)
    equal(Suite.GUI.scrollOffset,40,"wheel over a buff checkbox scrolls down the full page")
    equal(manager.page,selectedPage,"wheel over tracked buffs does not turn list pages")
    manager.choiceSearch:OnMouseWheel(-1)
    equal(Suite.GUI.scrollOffset,80,"wheel over buff search scrolls the full page")
    manager.scale:OnMouseWheel(1)
    equal(Suite.GUI.scrollOffset,40,"wheel over buff appearance scrolls upward")
    equal(Suite.db.missingBuffScale,1,"buff page scrolling does not alter appearance values")
    manager.appearanceToggle:OnClick()
    equal(manager.display:IsShown(),false,"appearance collapses in place")
    manager.advancedToggle:OnClick();manager.warningChoices[3]:OnClick()
    equal(Suite.db.missingBuffWarning,120,"warning interval selects an explicit value without cycling")
    manager.warningChoices[2]:OnClick();manager.advancedToggle:OnClick()
    local oldMenu,options=Suite.Menus,{}
    Spell(469,"Commanding Shout");learned={6673,469};manager.cachedLearned=nil;manager:Refresh()
    equal(manager.choiceRows[1].alternative:IsShown(),true,"learned shout alternatives have a direct selector")
    Suite.Menus={CreateContextMenu=function(_,generate)
        generate(nil,{CreateRadio=function(_,label,selected,callback) options[#options+1]={label=label,selected=selected,callback=callback} end})
    end}
    manager.choiceRows[1].alternative:OnClick()
    equal(#options,3,"selector offers Automatic and both learned shouts together")
    local commanding
    for _,option in ipairs(options) do if option.label=="Commanding Shout" then commanding=option end end
    commanding.callback();Flush()
    equal(Suite.db.missingBuffChoices["WARRIOR:shout"],469,"explicit alternative selection stores that spell")
    SetCombat(true);options[1].callback()
    equal(Suite.db.missingBuffChoices["WARRIOR:shout"],469,"open alternative menu cannot write in combat")
    SetCombat(false);options[1].callback();Flush()
    -- A refresh retires this menu's row binding; use a fresh menu to select Automatic.
    options={};manager.choiceRows[1].alternative:OnClick();options[1].callback();Flush()
    equal(Suite.db.missingBuffChoices["WARRIOR:shout"],nil,"Automatic can be selected directly")
    Suite.Menus=oldMenu
    manager.filters.all:OnClick()
    equal(manager.filter,"all","all-class list has a direct button")
    do
        local height=manager.panel:GetHeight()
        manager.choiceSearch:OnEditFocusGained()
        manager.choiceQuery="no matching family";manager:Refresh()
        equal(manager.panel:GetHeight(),height,"filtering keeps the active buff search in place")
        manager.choiceSearch:OnEditFocusLost()
        equal(manager.panel:GetHeight()<height,true,"leaving buff search releases extra scroll space")
        manager.choiceQuery="";manager:Refresh()
    end
    equal(manager.choiceCount:IsShown(),true,"switching from a short class list restores the multi-page count")
    manager.filters.hidden:OnClick()
    equal(manager.choiceCount:IsShown(),false,"short filtered lists hide pagination counts")
    equal(manager.choiceRows[1].record.key,"MAGE:intellect","hidden filter directly exposes another class's hidden buff")
    SetCombat(true);manager.choiceRows[1].visible:OnClick();manager.settings.missingBuffCombat:OnClick()
    equal(Suite.db.missingBuffChoices["MAGE:intellect"],0,"combat ignores buff checkbox writes")
    equal(Suite.db.missingBuffCombat,true,"combat ignores main settings writes")
    SetCombat(false)
    -- A visible hidden-family list restores exactly one family and retains unrelated choices.
    units.player.class="HUNTER";units.party1.class="MAGE";units.party2=nil;units.party3=nil;learned={};buffs.bookDirty=true
    Suite.db.missingBuffChoices={ ["MAGE:intellect"]=0,["PRIEST:shadow"]=0 };buffs:Refresh()
    equal(Find("incoming","intellect"),nil,"a deliberately hidden family stays hidden")
    manager:Open("choices");manager.filter="all"
    manager.choiceQuery="intellect";manager.page=1;manager:Refresh()
    equal(manager.choiceRows[1].record.key,"MAGE:intellect","English family search finds a localized Intellect spell")
    equal(manager.choiceRows[1].visible.checked,false,"hidden state has an unchecked tracking box")
    manager.choiceRows[1].visible:OnClick();Flush()
    equal(Suite.db.missingBuffChoices["MAGE:intellect"],nil,"individual restore removes the hidden flag")
    equal(Suite.db.missingBuffChoices["PRIEST:shadow"],0,"individual restore preserves unrelated hidden choices")
    equal(Find("incoming","intellect")~=nil,true,"restored Intellect appears on Hunter without manual spell edits")
    manager.choiceQuery="";manager:Refresh();manager.choiceNext:OnClick()
    equal(manager.page,2,"buff family list is paged")
    manager.filter="hidden";manager:Refresh()
    equal(manager.choiceRows[1].record.key,"PRIEST:shadow","hidden filter exposes saved hidden families")
    -- Real learned-name picker: choose icon/name, scope and removal; built-ins link to management.
    Spell(9015,"Hunter Ward");learned={9015,1459};buffs.bookDirty=true
    manager:Open("spells");manager.query="";manager.spellPage=1;manager:Refresh()
    do
        local height=manager.panel:GetHeight()
        manager.search:OnEditFocusGained()
        manager.query="hunter ward";manager:Refresh()
        equal(manager.panel:GetHeight(),height,"learned spell filtering keeps the search in place")
        equal(manager.spellCount.text,"1 learned spell / Page 1","one learned spell uses singular wording")
        manager.search:OnEditFocusLost()
        equal(manager.panel:GetHeight()<height,true,"leaving learned spell search releases extra scroll space")
    end
    equal(manager.results[1].spell.id,9015,"name search selects actual learned spell ID")
    equal(manager.results[1].icon.texture,9115,"learned choice shows the native spell icon")
    local beforeAdd=#Suite.db.missingBuffCustom;manager.results[1].add:OnClick();Flush()
    equal(#Suite.db.missingBuffCustom,beforeAdd+1,"clicking learned result adds a self reminder without casting")
    equal(Suite.db.missingBuffCustom[1].group,false,"new custom reminders default to Self")
    manager.saved[1].scope:OnClick()
    equal(Suite.db.missingBuffCustom[1].group,true,"custom scope can be changed without IDs")
    manager.saved[1].remove:OnClick();Flush()
    equal(#Suite.db.missingBuffCustom,0,"custom reminder can be removed without touching built-ins")
    units.player.class="MAGE";learned={1459};manager.cachedLearned=nil;manager.query="arkane";manager:Refresh()
    equal(manager.results[1].add.label.text,"Manage built-in","built-in learned buffs link to their existing family")
    manager.results[1].add:OnClick()
    equal(manager.mode,"choices","built-in selection opens family management")
    equal(#Suite.db.missingBuffCustom,0,"built-in selection cannot waste a custom slot")
    manager:Open("spells");learned={9015};manager.cachedLearned=nil;manager.query="hunter ward";manager:Refresh()
    manager.results[1].add:OnClick()
    Spell(9016,"Hunter Ward",50);learned={9016};manager.cachedLearned=nil;manager:Refresh()
    equal(manager.results[1].add.enabled,false,"learning a higher rank does not offer a duplicate custom family")
    equal(Suite.BuffReminders:AddCustom("9016",false),false,"custom API also rejects duplicate localized spell families")
    Suite.db.missingBuffCustom={};manager.cachedLearned=nil
    -- Display choices update only owned UI outside combat and keep useful defaults.
    units.player.class="HUNTER";learned={};manager:Open("display");buffs.bookDirty=true;buffs:Refresh()
    manager.rested:OnClick();Flush()
    equal(Suite.db.missingBuffRested,false,"rested hiding control saves the inverted existing preference")
    equal(manager.rested.checked,true,"rested checkbox clearly reflects inverted hiding preference")
    manager.rested:OnClick();manager.campfire:OnClick();Flush()
    equal(Suite.db.missingBuffCampfire,true,"campfire control saves its independent preference")
    equal(Suite.InitializeDB({missingBuffCampfire=true}).missingBuffCampfire,true,"campfire preference survives settings normalization")
    equal(manager.campfire.checked,true,"campfire checkbox reflects its state")
    manager.campfire:OnClick();Flush()
    equal(Suite.db.missingBuffScale,1,"bar starts at normal scale")
    equal(Suite.db.missingBuffIconSize,34,"bar preserves readable original icon size")
    manager.scale:SetValue(120);manager.size:SetValue(40);Flush()
    equal(buffs.bar:GetScale(),1.2,"scale control applies to the owned bar")
    entry,button=Find("incoming","intellect")
    equal(button:GetWidth(),40,"icon-size control updates actual buttons")
    equal(manager.size.low,24,"icon slider exposes its lower size limit")
    equal(manager.size.high,64,"icon slider supports larger reminders")
    manager.size:SetValue(64);Flush()
    entry,button=Find("incoming","intellect")
    equal(button:GetWidth(),64,"slider applies the enlarged size to the normal bar")
    manager.size:OnValueChanged(secret)
    equal(Suite.db.missingBuffIconSize,64,"unreadable slider values cannot change icon size")
    manager.scale:OnMouseDown();equal(manager.sliding,true,"slider drag postpones native reconstruction")
    manager.scale:OnHide();equal(manager.sliding,nil,"hiding a dragged slider releases native reconstruction")
    equal(Suite.InitializeDB({missingBuffIconSize=64}).missingBuffIconSize,64,"larger icon size survives settings validation")
    manager.normalPreview:OnClick();Flush()
    equal(buffs.preview:IsShown(),true,"appearance controls can preview normal icons")
    equal(buffs.preview.samples[1]:GetWidth(),64,"normal preview uses the actual icon-size setting")
    equal(buffs.preview.samples[1].attributes.type1,nil,"normal preview contains no casting action")
    equal(buffs.preview.samples[1].caption,nil,"normal preview has no caption")
    local normalWidth,normalHeight=buffs.preview:GetWidth(),buffs.preview:GetHeight()
    Suite.GUI.previewReturn.button:OnClick();Flush()
    manager.combatPreview:OnClick();Flush()
    local combatView=Suite.CombatBuffs
    equal(buffs.preview:IsShown(),false,"combat preview replaces the normal preview")
    equal(combatView.previewRoot:IsShown(),true,"combat appearance can be previewed outside combat")
    equal(combatView.previewRoot:GetWidth(),normalWidth,"combat preview shares normal preview width")
    equal(combatView.previewRoot:GetHeight(),normalHeight,"combat preview shares normal preview height")
    equal(combatView.previewSamples[1].plate:GetWidth(),64,"combat preview uses the normal icon dimensions")
    equal(combatView.previewSamples[1].icon:GetWidth(),60,"combat preview preserves the normal artwork inset")
    equal(combatView.previewSamples[1].caption,nil,"combat preview has no caption")
    manager.scale:SetValue(135);Flush()
    equal(combatView.previewRoot:GetScale(),1.35,"scale slider updates the active combat preview live")
    equal(buffs.bar:IsShown(),false,"preview does not leave the real clickable bar underneath")
    Suite.GUI.previewReturn.button:OnClick();Flush()
    equal(combatView.previewRoot:IsShown(),false,"combat preview can be stopped explicitly")
    equal(buffs.bar:IsShown(),true,"stopping preview restores the actual missing-buff bar")
    manager.scale:SetValue(120);manager.size:SetValue(40);Flush()
    equal(manager.lock,nil,"appearance controls no longer expose a movement lock")
    equal(buffs.bar:IsMovable(),false,"live buff bar stays fixed")
    equal(buffs.header.OnDragStart,nil,"live header has no drag handler")
    equal(buffs.header.OnMouseUp,nil,"live header cannot reset position")
    equal(buffs.header.lock,nil,"live title has no distracting lock artwork")
    equal(buffs.header.caption.text,"Missing Buffs","live title retains its compact wording")
    equal(buffs.header.caption.point[4],0,"title remains centered over the row")
    equal(buffs.header.mouseEnabled,false,"live header is click-through")
    equal(buffs.header:IsShown(),true,"live title remains visible")
    equal(buffs.bar.backdrop,nil,"live bar has no surrounding panel backdrop")
    equal(buffs.buttons[1].backdrop.edgeFile, nil, "live buff icons omit sliced corner textures")
    local firstEdge = buffs.buttons[1].buffIconEdges[1]
    buffs:Refresh()
    equal(buffs.buttons[1].buffIconEdges[1], firstEdge, "refresh reuses the existing flat buff border")
    equal(buffs.bar.mouseEnabled,false,"empty live bar remains click-through")
    -- Old saved lock values cannot prevent the settings preview from moving.
    Suite.db.missingBuffLocked=true
    manager.normalPreview:OnClick();Flush()
    equal(buffs.preview.buffHeader:IsShown(),true,"settings preview retains its movement header")
    equal(buffs.preview.buffHeader.lock,nil,"preview also omits lock artwork")
    equal(buffs.preview:IsMovable(),true,"preview movement ignores the retired saved lock")
    buffs.preview.buffHeader:OnDragStart()
    equal(buffs.preview.moving,true,"settings preview can start a drag")
    local ratio=buffs.preview:GetEffectiveScale()/UIParent:GetEffectiveScale()
    buffs.preview.centerX=(UIParent:GetWidth()/2-90)/ratio
    buffs.preview.centerY=(UIParent:GetHeight()/2+110)/ratio
    buffs.preview.buffHeader:OnDragStop()
    equal(math.abs(Suite.db.missingBuffPosition.x*UIParent:GetWidth()+90)<0.001,true,"preview saves horizontal movement at non-unit scale")
    equal(math.abs(Suite.db.missingBuffPosition.y*UIParent:GetHeight()-110)<0.001,true,"preview saves vertical movement at non-unit scale")
    equal(buffs.preview.mouseEnabled,false,"preview empty space remains click-through")
    equal(buffs.preview.buffHeader.mouseEnabled,true,"preview title accepts movement input")
    Suite.GUI.previewReturn.button:OnClick();Flush()
    equal(math.abs(buffs.bar.point[4]*ratio+90)<0.001,true,"live bar adopts the preview horizontal position")
    local _, oneRowHeight=buffs:BarLayout(1)
    equal(math.abs((buffs.bar.point[5]-oneRowHeight/2)*ratio-110)<0.001,true,"live bar adopts the preview vertical position")
    local taller=Frame()
    taller:SetHeight(oneRowHeight+50)
    buffs:Place(taller)
    equal(taller.point[1],"TOP","a taller combat host grows down from the shared title")
    equal(taller.point[5],buffs.bar.point[5],"different row counts keep the same top edge")
    buffs.preview.buffHeader:OnDragStart()
    equal(buffs.preview.moving,nil,"hidden preview cannot start movement")
    Suite.db.missingBuffLocked=nil
    buffs.preview.centerX,buffs.preview.centerY=nil,nil
    manager.combatPreview:OnClick();Flush()
    SetCombat(true);buffs.controller:RunState("combat")
    Suite.GUI.frame.OnEvent(Suite.GUI.frame, "PLAYER_REGEN_DISABLED")
    manager.panel:OnEvent("PLAYER_REGEN_DISABLED")
    equal(Suite.GUI.frame:IsShown(),false,"settings remain hidden during a combat interruption")
    equal(Suite.CombatBuffs.previewRoot:IsShown(),false,"combat entry always stops the visual preview")
    manager:Display("missingBuffScale",1.4)
    equal(Suite.db.missingBuffScale,1.2,"combat cannot change protected scale")
    equal(buffs.bar:IsShown(),false,"secure controller hides actionable and incoming icons in combat")
    SetCombat(false);buffs.controller:RunState("peaceful");manager.panel:OnEvent("PLAYER_REGEN_ENABLED")
    local restore = Suite.pending.guiPreviewReturn
    Suite.pending.guiPreviewReturn = nil
    restore()
    equal(manager.scale.enabled,true,"controls recover without an automatic action after combat")
    for i,control in ipairs(manager.controls) do
        local parent=control.parent
        if parent and parent.GetWidth then equal(control.point[2]>=0 and control.point[2]+control:GetWidth()<=parent:GetWidth(),true,"manager control stays inside its panel") end
    end
    for _,row in ipairs(manager.saved) do
        equal(row.point[2]+row:GetWidth()<=780,true,"two-column custom cards fit horizontally")
        equal(-row.point[3]+row:GetHeight()<=650,true,"all eight custom cards fit their form")
    end
    manager:Open("spells");manager.query="not an available spell";manager:Refresh()
    equal(manager.spellEmpty:IsShown(),true,"empty learned search gives a visible explanation")
    equal(manager.savedEmpty:IsShown(),true,"empty custom list explains that built-ins need no configuration")
    equal(manager.spells:GetHeight()<500,true,"empty custom search compacts its inline section")
    manager:Open("choices");manager.choiceQuery="no matching family";manager:Refresh()
    equal(manager.choiceEmpty:IsShown(),true,"empty family search has explicit feedback")
    equal(manager.choices:GetHeight()<200,true,"short family view avoids unnecessary empty scrolling")
    manager.panel:OnEvent("SPELLS_CHANGED")
    local queued=manager.timer
    manager.panel:OnEvent("SPELL_DATA_LOAD_RESULT")
    equal(manager.timer,queued,"spellbook and metadata events coalesce into one visible refresh")
    manager:Dismiss()
    equal(queued.cancelled,true,"closing manager cancels metadata work")
    equal(manager.timer,nil,"closed manager retains no worker")
    manager:Dismiss();equal(Suite.pending.buffManager,nil,"dismissal cancels deferred manager work")
    equal(#messages,0,"new class reminders and management never broadcast group messages")
    if WFS_WORKSPACE_PREVIEW then
        for _,mode in ipairs({"display","choices","spells"}) do
            manager:Open(mode)
            local model={page="buff"..mode,width=780,height=manager.panel:GetHeight(),mode=mode,controls={},labels={}}
            local parent=mode=="display" and manager.display or mode=="choices" and manager.choices or manager.spells
            local function Record(control,x,y)
                model.controls[#model.controls+1]={x=x,y=y,width=control:GetWidth(),height=control:GetHeight(),label=control.label and control.label.text or control.text or "",enabled=control.enabled}
            end
            for _,control in ipairs(manager.controls) do if control.parent==parent then Record(control,control.point[2],80-control.point[3]) end end
            if mode=="spells" then
                Record(manager.search,0,140)
                for _,row in ipairs(manager.results) do if row:IsShown() then
                    local x,y=row.point[2],80-row.point[3];Record(row.add,x+row.add.point[2],y-row.add.point[3])
                    model.labels[#model.labels+1]={x=x+36,y=y+7,text=row.label.text}
                end end
            elseif mode=="choices" then
                Record(manager.choiceSearch,0,114)
                for _,row in ipairs(manager.choiceRows) do if row:IsShown() then
                    local x,y=row.point[2],80-row.point[3];Record(row.visible,x+row.visible.point[2],y-row.visible.point[3]);Record(row.alternative,x+row.alternative.point[2],y-row.alternative.point[3])
                    model.labels[#model.labels+1]={x=x+36,y=y+2,text=row.label.text}
                end end
            end
            WFS_WORKSPACE_PREVIEW(model)
        end
        manager:Dismiss()
    end
    UnitPowerType=saved.power;C_Secrets=saved.secrets;C_Spell.GetSpellLevelLearned=saved.level
    C_SpellBook.GetNumSpellBookSkillLines=saved.skill;spells[1459].level=1
    Suite.db,units,auras,learned,raid,resting=saved.db,saved.units,saved.auras,saved.learned,saved.raid,saved.resting
    buffs.bookDirty=true;buffs:Refresh()
end

-- Incoming providers must be nearby even when the player cannot cast their spells.
do
    local saved = { db = Suite.db, units = units, auras = auras, learned = learned, range = UnitInRange }
    Suite.db = Suite.InitializeDB(nil); Suite.db.missingBuffs = true
    Suite.db.missingBuffOutgoing, Suite.db.missingBuffSelf, Suite.db.missingBuffClass = false, false, false
    units, auras, learned = {}, {}, {}
    Unit("player", "HUNTER"); Unit("party1", "PRIEST")
    units.party1.range = false; buffs.bookDirty = true; buffs:Refresh()
    equal(Find("incoming", "fortitude"), nil, "visible but distant provider cannot offer incoming buffs")
    equal(buffs.bar:IsShown(), false, "all distant providers leave the outside-combat bar hidden")
    equal(Suite.BuffReminders.deadline.delay, 1, "hidden incoming bar keeps a proximity recheck without outgoing watches")
    units.party1.range = true; Suite.BuffReminders.deadline.callback()
    local entry, button = Find("incoming", "fortitude")
    equal(entry ~= nil, true, "approaching provider restores incoming reminder without aura events")
    units.party1.range = false
    equal(buffs:Request(entry), false, "departing provider cancels a stale incoming request")
    Suite.BuffReminders.deadline.callback()
    equal(Find("incoming", "fortitude"), nil, "departing visible provider hides incoming reminder on deadline")
    units.party1.visible = false; buffs:Refresh()
    equal(Suite.BuffReminders.deadline.delay, 1, "provider beyond client visibility retains a recovery deadline")
    units.party1.visible, units.party1.range = true, true; Suite.BuffReminders.deadline.callback()
    equal(Find("incoming", "fortitude") ~= nil, true, "provider returning from beyond visibility recovers without roster events")
    for _, results in ipairs({ { false, true }, { true, false }, { true }, { secret, true }, { true, secret }, { 1, true } }) do
        UnitInRange = function() return results[1], results[2] end; buffs:Refresh()
        equal(Find("incoming", "fortitude"), nil, "both provider proximity returns must be readable true booleans")
    end
    UnitInRange = function() error("restricted range") end; buffs:Refresh()
    equal(Find("incoming", "fortitude"), nil, "failed provider range cannot show an incoming reminder")
    UnitInRange = nil; buffs:Refresh()
    equal(Find("incoming", "fortitude"), nil, "unavailable provider range cannot show an incoming reminder")
    UnitInRange = saved.range
    Unit("party2", "PRIEST"); units.party1.range = false; buffs:Refresh()
    equal(Find("incoming", "fortitude").names[1], units.party2.name, "distant first provider cannot suppress a nearby alternative")
    units.party2.range = false; buffs:Refresh()
    equal(Find("incoming", "fortitude"), nil, "all distant alternatives suppress incoming family")
    auras.player = { { name = spells[1243].name, spellId = 1243 }, { name = spells[976].name, spellId = 976 },
        { name = spells[14752].name, spellId = 14752 } }
    -- Cover every family offered by this substitute priest.
    for _, catalog in ipairs(Suite.BuffCatalog) do
        if catalog.class == "PRIEST" and catalog.incoming then
            local spell = buffs:Spell(catalog.roots[1])
            if spell then auras.player[#auras.player + 1] = { name = spell.name, spellId = spell.id } end
        end
    end
    buffs:Refresh()
    equal(Suite.BuffReminders.deadline, nil, "covered incoming families stop proximity rechecks")
    Suite.db, units, auras, learned = saved.db, saved.units, saved.auras, saved.learned
    buffs.bookDirty = true; buffs:Refresh()
end

-- Explicit incoming-icon click requests; all senders below are substitutes, never live chat.
do
    local saved={db=Suite.db,units=units,auras=auras,learned=learned,messages=messages,clock=clock,raid=raid,
        resting=resting,home=homeGroup,instance=instanceGroup,lock=chatLock,sender=C_ChatInfo.SendChatMessage,
        group=IsInGroup,isRaid=IsInRaid,requestTimes=buffs.requestTimes,last=buffs.lastRequestAt,name=spells[1459].name}
    Suite.db=Suite.InitializeDB(nil);Suite.db.missingBuffs=true
    units,auras,learned,messages,clock,raid,resting,homeGroup,instanceGroup,chatLock={},{},{},{},1000,false,false,true,false,false
    buffs.requestTimes,buffs.lastRequestAt={},nil;spells[1459].name="Arcane Intellect"
    Unit("player","HUNTER");Unit("party1","MAGE");buffs.bookDirty=true;buffs:Refresh()
    local incoming,button=Find("incoming","intellect")
    buffs:Refresh();Flush()
    equal(#messages,0,"refreshing and timers cannot announce a buff request")
    incoming,button=Find("incoming","intellect")
    button:PostClick("LeftButton",true)
    equal(#messages,0,"mouse press cannot duplicate release request")
    button:PostClick("LeftButton",false)
    equal(#messages,1,"deliberate incoming-icon release announces exactly once")
    equal(messages[1].message,"Could I get Arcane Intellect, please?","request uses the native localized buff name")
    equal(messages[1].channel,"PARTY","ordinary group request uses party chat")
    equal(button.attributes.type1,nil,"chat request never binds a spell or macro action")
    button:PostClick("LeftButton",false)
    equal(#messages,1,"repeated click respects per-family cooldown")
    Unit("party2","PRIEST");buffs:Refresh()
    local _,fort=Find("incoming","fortitude")
    fort:PostClick("LeftButton",false)
    equal(#messages,1,"different buffs respect global click cooldown")
    clock=clock+3;fort:PostClick("LeftButton",false)
    equal(#messages,2,"another buff may be requested after global cooldown")
    clock=clock+27;incoming,button=Find("incoming","intellect");button:PostClick("LeftButton",false)
    equal(#messages,3,"same family may be requested again after thirty seconds")
    clock=clock+31
    auras.player={{name="Arcane Intellect",spellId=1459}}
    button:PostClick("LeftButton",false)
    equal(#messages,3,"a newly applied buff cancels a stale visible request")
    auras.player={};buffs:Refresh();incoming,button=Find("incoming","intellect")
    units.party1.connected=false;button:PostClick("LeftButton",false)
    equal(#messages,3,"departed provider cancels a stale request")
    units.party1.connected=true;buffs:Refresh();incoming,button=Find("incoming","intellect")
    chatLock=true;button:PostClick("LeftButton",false)
    equal(#messages,3,"native chat lockdown prevents sending")
    equal(feedback[#feedback]:find("restricted",1,true)~=nil,true,"blocked chat gives local actionable feedback")
    chatLock=secret;button:PostClick("LeftButton",false)
    equal(#messages,3,"unknown chat restriction is not treated as permission")
    chatLock=false;homeGroup=false;button:PostClick("LeftButton",false)
    equal(#messages,3,"no group cannot fall back to public chat")
    homeGroup=true;IsInGroup=function() return secret end;button:PostClick("LeftButton",false)
    equal(#messages,3,"restricted group state is never branched on")
    IsInGroup=saved.group
    C_ChatInfo.SendChatMessage=nil;button:PostClick("LeftButton",false)
    equal(#messages,3,"missing sender fails safely without alternate API")
    C_ChatInfo.SendChatMessage=function() error("native restriction") end
    button:PostClick("LeftButton",false)
    equal(#messages,3,"native rejection is contained without another channel attempt")
    equal(buffs.requestTimes["MAGE:intellect"],clock,"failed attempt still receives a spam cooldown")
    C_ChatInfo.SendChatMessage=saved.sender;clock=clock+31
    instanceGroup=true;homeGroup=false;button:PostClick("LeftButton",false)
    equal(messages[#messages].channel,"INSTANCE_CHAT","instance grouping takes the native instance channel")
    instanceGroup=false;homeGroup=true;raid=true;units.raid1=units.player;auras.raid1=auras.player
    Unit("raid2","MAGE");clock=clock+31;buffs:Refresh();incoming,button=Find("incoming","intellect")
    button:PostClick("LeftButton",false)
    equal(messages[#messages].channel,"RAID","home raid request uses raid chat")
    instanceGroup=true;clock=clock+31;button:PostClick("LeftButton",false)
    equal(messages[#messages].channel,"INSTANCE_CHAT","instance channel wins when home raid also exists")
    local count=#messages
    instanceGroup=false;clock=clock+31
    SetCombat(true);buffs.controller:RunState("combat");button:PostClick("LeftButton",false)
    equal(#messages,count,"combat input cannot send or queue a request")
    SetCombat(false);buffs.controller:RunState("peaceful")
    Suite.db.missingBuffIncoming=false;button:PostClick("LeftButton",false)
    equal(#messages,count,"disabled incoming reminders cannot request from stale icons")
    Suite.db.missingBuffIncoming=true;auras.player={secret};button:PostClick("LeftButton",false)
    equal(#messages,count,"unknown aura coverage cannot authorize a missing-buff message")
    auras.player={};buffs:Refresh();incoming,button=Find("incoming","intellect")
    local beforeHide=#messages;button:PostClick("RightButton",false)
    equal(#messages,beforeHide,"right click still hides without sending")
    equal(Suite.db.missingBuffChoices["MAGE:intellect"],0,"right-click family preference is preserved")
    Suite.db.missingBuffChoices["MAGE:intellect"]=nil;Suite.db.missingBuffExpiry=true
    auras.player={{name="Arcane Intellect",spellId=1459,duration=3600,expirationTime=clock+10}}
    buffs:Refresh();incoming,button=Find("incoming","intellect");button:PostClick("LeftButton",false)
    equal(messages[#messages].message,"Could I get Arcane Intellect refreshed, please?","expiring buff requests accurately ask for refresh")
    local beforeTimer=#messages;Flush()
    equal(#messages,beforeTimer,"request never retries automatically")
    equal(buffs:Request({kind=secret,family={},spell={}}),false,"restricted entry kind rejected before comparison")
    equal(buffs:Request({kind="self",family={},spell={}}),false,"own-spell actions cannot become requests")
    Suite.db,units,auras,learned,messages,clock,raid,resting=saved.db,saved.units,saved.auras,saved.learned,saved.messages,saved.clock,saved.raid,saved.resting
    homeGroup,instanceGroup,chatLock=saved.home,saved.instance,saved.lock
    C_ChatInfo.SendChatMessage,IsInGroup,IsInRaid=saved.sender,saved.group,saved.isRaid
    buffs.requestTimes,buffs.lastRequestAt=saved.requestTimes,saved.last;spells[1459].name=saved.name
    buffs.bookDirty=true;buffs:Refresh()
end

-- Class weapon buffs keep guarded enchant reads instead of using aura filters.
do
    local prior = { class = units.player.class, learned = learned, main = weapons[16], off = weapons[17],
        mainEnchant = enchants[0], offEnchant = enchants[1], combat = Suite.db.missingBuffCombat,
        classEnabled = Suite.db.missingBuffClass, coatings = Suite.db.missingBuffWeapons }
    local extra = Suite.BuffReminders
    Suite.db.missingBuffCombat, Suite.db.missingBuffClass, Suite.db.missingBuffWeapons = true, true, false
    units.player.class, learned = "ROGUE", {}
    weapons[16], weapons[17], enchants[0], enchants[1] = 1, 99, {}, {}
    buffs.bookDirty, buffs.itemsDirty = true, true; extra:Prepare()
    SetCombat(true)
    local reminders = {}; extra:AddCombatPoisons(reminders)
    equal(#reminders, 1, "rogue combat poison reminder excludes a shield off hand")
    equal(reminders[1].hand, "MH", "poison reminder identifies the equipped hand")
    enchants[0] = { { hasEnchant = true, enchantType = 3 } }
    reminders = {}; extra:AddCombatPoisons(reminders)
    equal(#reminders, 0, "covered poison stays hidden")
    enchants[0] = secret
    reminders = {}; extra:AddCombatPoisons(reminders)
    equal(#reminders, 0, "unreadable enchant state cannot authorize a poison reminder")
    weapons[16] = 2; enchants[0] = {}
    reminders = {}; extra:AddCombatPoisons(reminders)
    equal(#reminders, 0, "weapon swap invalidates prepared poison metadata")
    SetCombat(false)
    units.player.class, learned, weapons[16] = "SHAMAN", {8232}, 1
    buffs.bookDirty = true; extra:Prepare()
    SetCombat(true); extra:RefreshCombat()
    equal(extra.combatButtons[1].entry.spell.id, 8232, "learned shaman imbue can remind in combat")
    weapons[16]=6256; extra:RefreshCombat()
    equal(extra.combatFrame:IsShown(),false,"switching to a fishing pole in combat clears the imbue")
    weapons[16]=1; extra:RefreshCombat()
    equal(extra.combatButtons[1].entry.spell.id,8232,"swapping back restores the prepared weapon reminder")
    enchants[0] = { { hasEnchant = true, enchantType = 3 } }; extra:RefreshCombat()
    equal(extra.combatFrame:IsShown(), false, "covered shaman imbue stays hidden")
    SetCombat(false)
    weapons[16], enchants[0] = 6256, {}
    buffs.bookDirty = true; extra:Prepare()
    local prepared = made
    SetCombat(true); extra:RefreshCombat()
    equal(extra.combatFrame:IsShown(), false, "the reserved shaman reminder stays hidden while fishing in combat")
    weapons[16] = 2
    extra:OnEvent("PLAYER_EQUIPMENT_CHANGED"); Flush()
    equal(extra.combatFrame:IsShown(), true, "a combat weapon swap from an equipped fishing pole shows the imbue")
    equal(extra.combatButtons[1].entry.spell.id, 8232, "the swap shows the prepared learned shaman imbue")
    equal(made, prepared, "the fishing to weapon swap creates no combat widgets")
    weapons[16] = 6256
    extra:OnEvent("PLAYER_EQUIPMENT_CHANGED"); Flush()
    equal(extra.combatFrame:IsShown(), false, "swapping back to the pole suppresses the imbue again")
    SetCombat(false)
    units.player.class, learned, weapons[16], weapons[17] = prior.class, prior.learned, prior.main, prior.off
    enchants[0], enchants[1] = prior.mainEnchant, prior.offEnchant
    Suite.db.missingBuffCombat, Suite.db.missingBuffClass, Suite.db.missingBuffWeapons = prior.combat, prior.classEnabled, prior.coatings
    buffs.bookDirty, buffs.itemsDirty = true, true; buffs:Refresh()
end

do
    local priorLearned, priorClass = learned, units.player.class
    local priorUpkeep, priorCombat = Suite.db.missingBuffClass, Suite.db.missingBuffCombat
    local priorTracking = C_Minimap
    Spell(2580, "Find Minerals"); Spell(2383, "Find Herbs"); Spell(2481, "Find Treasure")
    learned, units.player.class = {2580,2383,2481}, "WARRIOR"
    Suite.db.missingBuffClass, Suite.db.missingBuffCombat = true, true
    local tracking = {
        {spellID=2580,name="Find Minerals",active=false},
        {spellID=2383,name="Find Herbs",active=true},
        {spellID=2481,name="Find Treasure",active=false},
        {name="Repair",active=false},
        {spellID=9999,name="Unlearned tracking",active=false},
    }
    C_Minimap = {
        GetNumTrackingTypes=function() assert(not InCombatLockdown(),"tracking metadata is never read in combat");return #tracking end,
        GetTrackingInfo=function(index) return tracking[index] end,
    }
    buffs.bookDirty=true;buffs:Refresh()
    equal(buffs.events.registered.MINIMAP_UPDATE_TRACKING,true,"native tracking changes refresh normal reminders")
    local entry,button=Find("self","TRACKING:2580")
    equal(entry~=nil,true,"inactive learned permanent tracking is missing")
    equal(button.attributes.spell1,2580,"tracking reminder casts its learned spell on click")
    equal(Find("self","TRACKING:2383"),nil,"active tracking needs no aura to suppress its reminder")
    equal(Find("self","TRACKING:2481")~=nil,true,"racial tracking works on any class")
    equal(#buffs:TrackingFamilies(buffs.learned),3,"service filters and unlearned tracking are excluded")
    local oldProfessions, oldProfessionInfo = GetProfessions, GetProfessionInfo
    local oldBookInfo, oldBookLevel, oldKnown = C_SpellBook.GetSpellBookItemInfo, C_SpellBook.GetSpellBookItemLevelLearned, C_SpellBook.IsSpellKnown
    learned = {2383,2481}
    local professionOffset, professionPassive = 20, false
    GetProfessions = function() return nil, 9, nil, nil, nil end
    GetProfessionInfo = function(id)
        equal(id,9,"profession discovery preserves roster holes")
        return "Mining", 136248, 100, 150, 1, professionOffset
    end
    C_SpellBook.GetSpellBookItemInfo = function(slot, bank)
        if slot == 21 then return {itemType=1,isPassive=professionPassive,isOffSpec=false,spellID=2580} end
        return oldBookInfo(slot, bank)
    end
    C_SpellBook.GetSpellBookItemLevelLearned = function(slot, bank) if slot == 21 then return 1 end; return oldBookLevel(slot, bank) end
    C_SpellBook.IsSpellKnown = function(id, bank) if id == 2580 then return true end; return oldKnown(id, bank) end
    buffs.events:OnEvent("SKILL_LINES_CHANGED");Flush()
    equal(buffs.events.registered.SKILL_LINES_CHANGED,true,"profession learning invalidates the learned-spell cache")
    equal(Find("self","TRACKING:2580")~=nil,true,"Find Minerals outside general tabs produces a reminder")
    professionPassive=true;buffs.bookDirty=true;buffs:Refresh()
    equal(Find("self","TRACKING:2580"),nil,"passive profession abilities cannot produce cast reminders")
    professionPassive=false;professionOffset=secret;buffs.bookDirty=true;buffs:Refresh()
    equal(Find("self","TRACKING:2580"),nil,"unreadable profession ranges authorize no reminder")
    equal(buffs.learnedComplete,false,"unreadable profession ranges disclose incomplete discovery")
    professionOffset=-1;buffs.bookDirty=true;buffs:Refresh()
    equal(Find("self","TRACKING:2580"),nil,"invalid profession ranges authorize no reminder")
    GetProfessions=function() error("profession data unavailable") end
    buffs.bookDirty=true;buffs:Refresh()
    equal(Find("self","TRACKING:2580"),nil,"failed profession discovery authorizes no reminder")
    GetProfessions,GetProfessionInfo=oldProfessions,oldProfessionInfo
    C_SpellBook.GetSpellBookItemInfo,C_SpellBook.GetSpellBookItemLevelLearned,C_SpellBook.IsSpellKnown=oldBookInfo,oldBookLevel,oldKnown
    learned={2580,2383,2481};buffs.bookDirty=true;buffs:Refresh()
    local priorFilter,priorQuery=Suite.BuffSettings.filter,Suite.BuffSettings.choiceQuery
    Suite.BuffSettings.filter,Suite.BuffSettings.choiceQuery="mine",""
    local rows=Suite.BuffSettings:FamilyRows(buffs.learned)
    Suite.BuffSettings.filter,Suite.BuffSettings.choiceQuery=priorFilter,priorQuery
    local row
    for _,record in ipairs(rows) do if record.key=="TRACKING:2580" then row=record end end
    equal(row and row.mine,true,"tracking is available in the My class buff choices")
    Suite.db.missingBuffChoices["TRACKING:2481"]=0
    equal(buffs:InitializeChoices(Suite.db.missingBuffChoices)["TRACKING:2481"],0,"tracking opt-outs survive initialization before native discovery")
    buffs:Refresh();equal(Find("self","TRACKING:2481"),nil,"individual tracking opt-out hides reminder")
    tracking[1].active=true
    buffs.events:OnEvent("MINIMAP_UPDATE_TRACKING");Flush()
    equal(Find("self","TRACKING:2580"),nil,"native tracking activation removes reminder")
    units.player.dead=true;tracking[1].active=false;buffs:Refresh()
    equal(Find("self","TRACKING:2580"),nil,"dead characters have no tracking reminder")
    units.player.dead=false;buffs.events:OnEvent("PLAYER_ALIVE");Flush()
    equal(Find("self","TRACKING:2580")~=nil,true,"reviving restores the reminder for lost permanent tracking")
    tracking[1].active=secret;buffs:Refresh()
    equal(Find("self","TRACKING:2580"),nil,"unreadable tracking state never authorizes a reminder")
    tracking[1].active=false
    Suite.db.missingBuffClass=false;buffs:Refresh()
    equal(Find("self","TRACKING:2580"),nil,"tracking respects the self upkeep switch")
    Suite.db.missingBuffClass=true;buffs:Refresh()
    for _,descriptor in ipairs(Suite.CombatBuffs:Descriptors()) do
        equal(descriptor.family.catalog.tracking,nil,"tracking never occupies native combat reminder slots")
    end
    Suite.BuffReminders:Prepare()
    for _,family in ipairs(Suite.BuffReminders.watches or {}) do
        equal(family.catalog.tracking,nil,"tracking never enters combat watches")
    end
    SetCombat(true)
    equal(#buffs:Collect(),0,"tracking is absent during combat even with combat reminders enabled")
    equal(#buffs:TrackingFamilies(buffs.learned),0,"combat performs no native tracking reads")
    SetCombat(false)
    C_Minimap=nil;buffs:Refresh()
    equal(Find("self","TRACKING:2580"),nil,"missing tracking API cannot produce a false missing reminder")
    C_Minimap=priorTracking
    Suite.db.missingBuffChoices["TRACKING:2481"]=nil
    Suite.db.missingBuffClass,Suite.db.missingBuffCombat=priorUpkeep,priorCombat
    learned,units.player.class=priorLearned,priorClass
    buffs.bookDirty=true;buffs:Refresh()
end

SlashCmdList.WOWFOREVERSUITE("buffs")
equal(Suite.GUI.page, "buffs", "buff bar has its own slash-accessible settings page")
for index = 1, 8 do
    if Suite.GUI.rows[index]:IsShown() then
    equal(-Suite.GUI.rows[index].point[3] + Suite.GUI.rows[index].height <= Suite.GUI.content.height - 36, true,
        "buff settings remain within the scrollable content instead of overflowing the footer")
    end
end
buffs:SetPreview(true); equal(buffs.preview:IsShown(), true, "settings can preview placement without actions")
Suite.GUI:Select("overview"); equal(buffs.preview:IsShown(), false, "navigation cancels the non-actionable preview")
buffs:ResetPosition(); equal(next(Suite.db.missingBuffPosition), nil, "bar position reset leaves other saved layouts alone")
equal(buffs.bar.point[1], "TOP", "default missing-buff window uses the top of the screen")
equal(buffs.bar.point[3], "TOP", "default placement stays horizontally centered")
equal(buffs.bar.point[5], -140, "default window clears the top edge near breath and fatigue bars")
Suite.db.missingBuffPosition = { x = 0.1, y = -0.2 }; buffs:Place(buffs.bar)
equal(buffs.bar.point[1], "TOP", "an existing dragged position anchors the top of both bars")
equal(buffs.bar.point[3], "CENTER", "saved coordinates still use the center of the screen")
equal(Suite.db.missingBuffPosition.x, 0.1, "new default does not rewrite customized placement")
buffs:ResetPosition()
Suite.db.missingBuffs = false; buffs:Apply()
equal(next(buffs.events.registered), nil, "disable removes buff feature event subscriptions")
equal(buffs.timer, nil, "disable leaves no timer")
equal(Suite.BuffReminders.deadline, nil, "disable cancels group range rechecks")
equal(buffs.bar:IsShown(), false, "disable hides the bar")
equal(#messages, countBeforeRightClick, "later aura, spell data, enchant, preview and disable events send no automatic requests")
Suite.db, Suite.pending = oldDB, oldPending
Suite.MacroItems.Scan = oldScan
Suite.Print = oldPrint
for _, name in ipairs(names) do _G[name] = previous[name] end
SetCombat(false)

Suite.Menus = savedMenus
