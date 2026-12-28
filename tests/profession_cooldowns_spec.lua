local Suite, equal, Frame, SetCombat = ...
local cooldowns = Suite.ProfessionCooldowns
local globals = { "C_Timer", "C_TradeSkillUI", "C_SpellBook", "C_Spell", "C_Secrets", "CreateFrame", "GetTime",
    "GetServerTime", "GetCurrentRegion", "UnitGUID", "UnitName", "UnitClass", "GetProfessions", "GetProfessionInfo",
    "PlaySound", "SOUNDKIT", "GameTooltip" }
local saved = {}; for _, key in ipairs(globals) do saved[key] = _G[key] end
local previousDB, previousPending, previousPrint, previousGuid = Suite.db, Suite.pending, Suite.Print, Suite.Inventory.guid
Suite.db, Suite.pending = Suite.InitializeDB(nil), {}
local now, active, book, linked = 1000, "Player-Main", nil, false
local timers, messages, sounds, frames = {}, {}, 0, 0
local learned, seconds, charges = {}, {}, {}
CreateFrame = function()
    assert(not InCombatLockdown(), "create warning geometry outside combat")
    frames = frames + 1
    local frame = Frame()
    frame.SetClampRectInsets = function() end
    return frame
end
C_Timer = { NewTimer = function(delay, callback)
    local timer = { delay = delay, callback = callback, Cancel = function(self) self.cancelled = true end }
    timers[#timers + 1] = timer
    return timer
end }
local function Fire(timer, at)
    assert(timer and not timer.cancelled)
    now = at or now
    timer.callback()
end
GetServerTime = function() return now end
GetTime = function() return 100 end
GetCurrentRegion = function() return 110 end
UnitGUID = function() return active end
UnitName = function() return active == "Player-Main" and "Main" or "Mira", "Oak" end
UnitClass = function() return "Mage", "MAGE" end
local rosterSkill = 164
GetProfessions = function() return 1 end
GetProfessionInfo = function() return "Blacksmithing", 1, 275, 300, 0, 0, rosterSkill end
C_SpellBook = { IsSpellKnown = function(id) return learned[id] == true end }
local spells = { [17040] = "Master Hammersmith" }
C_Spell = { GetSpellName = function(id) return spells[id] end }
C_Secrets = nil
C_TradeSkillUI = {
    GetBaseProfessionInfo = function() return book and { professionID = book } end,
    IsTradeSkillLinked = function() return linked end,
    GetRecipeInfo = function(id) return { learned = learned[id] == true } end,
    GetRecipeCooldown = function(id) return seconds[id], false, charges[id] end,
}
Suite.Print = function(message) messages[#messages + 1] = message end
PlaySound = function() sounds = sounds + 1 end
SOUNDKIT = { RAID_WARNING = 8959 }

equal(Suite.db.altProfessionCooldowns, false, "alt cooldown alerts are independently optional")
cooldowns:Apply()
equal(frames, 0, "disabled cooldown feature creates nothing")
equal(#timers, 0, "disabled cooldown feature schedules nothing")
Suite.db.altProfessionCooldowns = true
SetCombat(true); cooldowns:Apply()
equal(frames, 0, "enabling during combat defers warning creation")
SetCombat(false); Suite.pending.professionCooldownEnable()
equal(frames, 2, "enabled cooldown alerts create a banner and event listener")
equal(Suite.db.characterDashboard, false, "cooldown alerts need no dashboard recording opt-in")
Fire(cooldowns.captureTimer)
equal(cooldowns.deadlineTimer, nil, "no known cooldown leaves no deadline timer")

active, book = "Player-Alt", 171
learned[17187], learned[1317279], learned[11479], learned[11480] = true, true, true, true
seconds[17187], seconds[1317279], seconds[11479], seconds[11480] = 120, 120, 90, 600
charges[11480] = 1
linked = true
cooldowns:OnEvent("TRADE_SKILL_LIST_UPDATE"); Fire(cooldowns.captureTimer)
local characters = Suite.db.inventory.characters
equal(characters[active], nil, "a linked book cannot produce cooldown records")
linked = false
cooldowns.events.OnEvent(cooldowns.events, "TRADE_SKILL_DATA_SOURCE_CHANGED")
local capture = cooldowns.captureTimer
cooldowns:OnEvent("TRADE_SKILL_LIST_UPDATE")
equal(cooldowns.captureTimer, capture, "trade skill events coalesce")
Fire(capture)
local alt = characters[active]
local records = alt.professionCooldowns
equal(records.transmute.readyAt, 1120, "shared transmutes have one server-time expiration")
equal(records.ironToGold.readyAt, 1090, "the independent metal conversion keeps its own expiration")
equal(records.mithrilToTruesilver.readyAt, 0, "an available charge is recorded as ready without an expiry")
equal(cooldowns:Readiness(records, now).mithrilToTruesilver, 0, "the roster reads an observed ready charge")
equal(#messages, 0, "recording a current character never announces an alt cooldown")
book, learned[18560], seconds[18560] = 197, true, 120
cooldowns:OnEvent("TRADE_SKILL_ITEM_CRAFTED_RESULT")
equal(records.mooncloth.readyAt, 1120, "craft result records Mooncloth before its book can close")
Fire(cooldowns.captureTimer)
seconds[18560] = { secret = true }; cooldowns:Capture()
equal(records.mooncloth.readyAt, 1120, "a restricted cooldown preserves the last good observation")
C_Spell.GetSpellCooldown = function() return { startTime = 90, duration = 310, modRate = 1, isEnabled = true } end
book = nil
cooldowns:OnEvent("UNIT_SPELLCAST_SUCCEEDED", "party1", "Cast-NPC", 18560)
equal(cooldowns.captureTimer, nil, "a different unit cannot update cooldown records")
cooldowns:OnEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 18560)
Fire(cooldowns.captureTimer)
equal(records.mooncloth.readyAt, 1300, "a known successful cast uses a guarded spell fallback after the book closes")
records.mooncloth.readyAt = 1120

characters["Player-OtherRegion"] = { name = "Other", region = 1, professionCooldowns = { mooncloth = { readyAt = 900 } } }
active = "Player-Main"
cooldowns:OnEvent("PLAYER_ENTERING_WORLD")
equal(math.floor(cooldowns.deadlineTimer.delay), 90, "only the earliest eligible deadline has a timer")
Fire(cooldowns.deadlineTimer, 1090)
equal(messages[1], "Mira Oak can transmute Iron to Gold again.", "independent conversion prints the alt and recipe")
equal(cooldowns.text.text, messages[1], "the same message appears in the warning")
equal(sounds, 1, "the warning plays the raid warning sound")
Fire(cooldowns.displayTimer)
equal(cooldowns.frame.shown, false, "the banner dismisses without polling")
SetCombat(true); Fire(cooldowns.deadlineTimer, 1120); SetCombat(false)
equal(messages[2], "Mira Oak now has a transmute available.", "one local chat alert covers both shared recipes")
equal(messages[3], "Mira Oak can craft Mooncloth again.", "simultaneous Mooncloth expiry has its own alert")
equal(cooldowns.text.text, messages[2], "simultaneous on-screen warnings are queued")
Fire(cooldowns.displayTimer)
equal(cooldowns.text.text, messages[3], "the second warning gets its own display time")
Fire(cooldowns.displayTimer)
equal(cooldowns.deadlineTimer, nil, "expired timers leave no idle deadline checks")
cooldowns:CheckAlts()
equal(#messages, 3, "an expired cooldown is announced only once across scans")
Suite.db = Suite.Copy(Suite.db)
cooldowns:OnEvent("PLAYER_ENTERING_WORLD")
equal(#messages, 3, "the delivered bit survives a saved-data reload")

active, book, seconds[17187], seconds[1317279] = "Player-Alt", 171, 60, 60
Fire(cooldowns.captureTimer)
records = Suite.db.inventory.characters[active].professionCooldowns
equal(records.transmute.alerted, nil, "a new cooldown rearms the alert")
active, book = "Player-Main", nil
cooldowns:OnEvent("PLAYER_ENTERING_WORLD")
local deadline = cooldowns.deadlineTimer
Suite.db.altProfessionCooldowns = false; cooldowns:Apply()
equal(deadline.cancelled, true, "opt-out cancels the queued deadline")
equal(records.transmute.readyAt, 1180, "opt-out preserves pending saved cooldowns")
now = 1180
Suite.db.altProfessionCooldowns = true; cooldowns:Apply()
equal(#messages, 4, "enabling catches a recorded expiry that was not yet announced")

local dashboard = Suite.CharacterDashboard
active = "Player-Alt"
Suite.db.characterDashboard = true
learned[9787], learned[17040] = true, true
equal(dashboard:ReadProfessions()[1].specialization, "Master Hammersmith", "the smith sub-specialization takes precedence")
dashboard:Capture()
local previousSpellBook = C_SpellBook
C_SpellBook = nil
dashboard:Capture()
active = "Player-Main"
local smiths = dashboard:Rows("hammersmith", "name")
equal(#smiths, 1, "saved alt specialization is searchable")
equal(smiths[1].professions[1].specialization, "Master Hammersmith", "unavailable live data preserves saved specialization")
equal(smiths[1].current, false, "the specialization belongs to the recorded alt")
C_SpellBook = previousSpellBook
learned[17040], learned[9787], learned[9788] = false, false, true
equal(dashboard:ReadProfessions()[1].specialization, "Armorsmith", "detects Armorsmith by learned spell")
rosterSkill, learned[20222] = 202, true
equal(dashboard:ReadProfessions()[1].specialization, "Goblin Engineering", "detects Goblin Engineering")
rosterSkill, learned[10660] = 165, true
equal(dashboard:ReadProfessions()[1].specialization, "Tribal Leatherworking", "detects Tribal Leatherworking")
learned[10660] = false
equal(dashboard:ReadProfessions()[1].specialization, false, "a readable empty specialization is distinct from missing data")
C_SpellBook = nil
equal(dashboard:ReadProfessions()[1].specialization, nil, "unavailable spell data is never labeled unspecialized")

Suite.db.altProfessionCooldowns = false; cooldowns:Apply()
active, book, seconds[18560] = "Player-Alt", 197, nil
cooldowns:OnEvent("TRADE_SKILL_LIST_UPDATE"); Fire(cooldowns.captureTimer)
equal(cooldowns:Readiness(records, now).mooncloth, 0, "dashboard recording reads ready state with warnings off")
equal(records.mooncloth.alerted, true, "observing an elapsed timer preserves delivery state")
equal(cooldowns.deadlineTimer, nil, "dashboard-only recording schedules no warnings")
equal(#messages, 4, "dashboard-only recording does not print to chat")
equal(cooldowns:Reminder("moonclothReminder"), 0, "older profiles default to once")
Suite.db.characterDashboard, Suite.db.moonclothIcon = false, true
Suite.db.inventory.characters = {}
local roster = Suite.db.inventory.characters
roster["Player-Main"] = { name = "Main", region = 110, professionCooldowns = { mooncloth = { readyAt = now + 120 } } }
roster["Player-Other"] = { name = "Other", region = 1, professionCooldowns = { mooncloth = { readyAt = now + 1 } } }
local lines, owner = {}
GameTooltip = {
    IsForbidden = function() return false end,
    SetOwner = function(_, value) owner = value end,
    IsOwned = function(_, value) return owner == value end,
    ClearLines = function() lines = {} end,
    AddLine = function() end, Show = function() end, Hide = function() owner = nil end,
    AddDoubleLine = function(_, name, left) lines[#lines + 1] = name .. " " .. left end,
}
cooldowns:Apply()
seconds[18560] = 61
cooldowns:Capture()
local icon = cooldowns.trackers.mooncloth.icon
icon:OnEnter()
equal(lines[1], "Mira Oak 2m", "icon-only tracking includes current tailor")
equal(lines[2], "Main 2m", "tooltip includes other timers sorted by deadline")
equal(#lines, 2, "other regions are excluded")
Fire(cooldowns.trackers.mooncloth.iconTimer, now + 1)
equal(icon.time.text, "1m", "icon tracks the earliest deadline")
icon:OnDragStart(); icon:OnDragStop()
equal(Suite.db.moonclothPosition.x, 0.5, "drag saves relative position")
local row = Frame()
row.value = Frame()
Suite.GUI:ShowCooldownSlider(row, "moonclothReminder")
equal(row.reminder.high, 60, "repeat slider stops at one hour")
row.reminder:SetValue(5)
equal(row.value.text, "Every 5 min", "drag previews the new interval")
equal(cooldowns:Reminder("moonclothReminder"), 0, "dragging through shorter intervals does not send reminders")
row.reminder:OnMouseUp()
equal(cooldowns:Reminder("moonclothReminder"), 5, "release commits whole minutes")
Suite.db.altProfessionCooldowns = true
cooldowns:Apply()
equal(#messages, 4, "no reminders before expiry")
Fire(cooldowns.deadlineTimer, now + 60)
equal(messages[5], "Mira Oak can craft Mooncloth again.", "repeat mode includes the logged-in character")
Fire(cooldowns.deadlineTimer, now + 59)
equal(messages[6], "Main can craft Mooncloth again.", "second timer expires independently")
Suite.db = Suite.InitializeDB(Suite.Copy(Suite.db))
cooldowns:Apply()
equal(math.floor(cooldowns.deadlineTimer.delay), 241, "reload preserves the remaining repeat interval")
Fire(cooldowns.deadlineTimer, now + 241)
equal(messages[7], messages[5], "repeat uses the original message")
seconds[18560] = 3600
cooldowns:Capture()
Fire(cooldowns.deadlineTimer, now + 59)
equal(messages[8], messages[6], "recrafting leaves other repeats intact")
equal(math.floor(cooldowns.deadlineTimer.delay), 300, "recrafted character no longer repeats")
Suite.db.moonclothReminder = 0
cooldowns:CheckAlts()
equal(cooldowns.deadlineTimer, nil, "once stops repeats and restores alt-only delivery")
equal(Suite.db.arcaniteIcon, false, "existing profiles do not enable the second icon")
equal(cooldowns:Reminder("arcaniteReminder"), 0, "Arcanite starts at Once")
Suite.db.arcaniteIcon, Suite.db.altProfessionCooldowns = true, false
book, seconds[17187], seconds[1317279] = 171, 90, 90
local main = Suite.db.inventory.characters["Player-Main"].professionCooldowns
main.transmute = { readyAt = now + 180 }
main.ironToGold = { readyAt = now + 5, alerted = true }
cooldowns:Apply()
cooldowns:Capture()
local arc = cooldowns.trackers.transmute
arc.icon:OnEnter()
equal(arc.icon.time.text, "2m", "Arcanite ignores shorter independent metal cooldowns")
equal(lines[1], "Mira Oak 2m", "Alchemy capture works with only icons enabled")
equal(lines[2], "Main 3m", "shared cooldown tooltip lists the other alchemist")
equal(#lines, 2, "multiple shared recipes count once per character")
arc.icon.centerX = 700
arc.icon:OnDragStart(); arc.icon:OnDragStop()
equal(Suite.db.arcanitePosition.x, 0.7, "Arcanite has a separate saved position")
equal(Suite.db.moonclothPosition.x, 0.5, "moving Arcanite leaves Mooncloth alone")
Suite.GUI:ShowCooldownSlider(row, "arcaniteReminder")
row.reminder:OnMouseWheel(1)
equal(Suite.db.arcaniteReminder, 1, "Arcanite slider commits its own interval")
equal(Suite.db.moonclothReminder, 0, "Arcanite does not change Mooncloth repeats")
Suite.db.altProfessionCooldowns = true
cooldowns:Apply()
Fire(cooldowns.deadlineTimer, now + 90)
equal(messages[9], "Mira Oak now has a shared transmute available (Arcanite).", "shared expiry sends one Arcanite alert")
Suite.db = Suite.InitializeDB(Suite.Copy(Suite.db))
cooldowns:Apply()
Fire(cooldowns.deadlineTimer, now + 60)
equal(messages[10], messages[9], "Arcanite repeat survives reload")
seconds[17187], seconds[1317279] = nil, 3600
cooldowns:Capture()
equal(math.floor(cooldowns.deadlineTimer.delay), 30, "another shared craft leaves the other alchemist scheduled")
Fire(cooldowns.deadlineTimer, now + 30)
equal(messages[11], "Main now has a shared transmute available (Arcanite).", "other alchemist alerts independently")
equal(math.floor(cooldowns.deadlineTimer.delay), 60, "the first alchemist no longer repeats")
Suite.db.arcaniteIcon = false
cooldowns:Apply()
equal(arc.iconTimer, nil, "Arcanite opt-out stops only its refresh timer")
equal(icon:IsShown(), true, "Mooncloth stays visible")
arc.icon = nil
Suite.db.moonclothIcon, Suite.db.altProfessionCooldowns, Suite.db.characterDashboard = false, false, true
cooldowns:Apply()
equal(cooldowns.trackers.mooncloth.iconTimer, nil, "hiding the icon stops refreshes")
cooldowns.trackers.mooncloth.icon = nil
cooldowns:OnEvent("PLAYER_LOGOUT")
cooldowns:OnEvent("TRADE_SKILL_LIST_UPDATE")
equal(cooldowns.captureTimer, nil, "teardown ignores late profession data events")
Suite.db.characterDashboard = false; cooldowns:Apply()
cooldowns.frame, cooldowns.events, cooldowns.text, cooldowns.shuttingDown = nil, nil, nil, nil
Suite.db, Suite.pending, Suite.Print, Suite.Inventory.guid = previousDB, previousPending, previousPrint, previousGuid
for _, key in ipairs(globals) do _G[key] = saved[key] end
