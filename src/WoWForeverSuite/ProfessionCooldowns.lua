local _, Suite = ...
local Cooldowns = {}
Suite.ProfessionCooldowns = Cooldowns
table.insert(Suite.modules, Cooldowns)

local trackers = {
    mooncloth = { key = "mooncloth", title = "Mooncloth", book = "Tailoring", item = 14342,
        fallback = "INV_Fabric_MoonRag_01", x = 220, toggle = "moonclothIcon", position = "moonclothPosition", reminder = "moonclothReminder" },
    transmute = { key = "transmute", title = "Arcanite (shared transmute)", book = "Alchemy", item = 12360,
        fallback = "INV_Ingot_09", x = 332, toggle = "arcaniteIcon", position = "arcanitePosition", reminder = "arcaniteReminder" },
}
Cooldowns.trackers = trackers
local mooncloth = { key = "mooncloth", skill = 197, recipes = { 18560 }, message = "%s can craft Mooncloth again." }
local groups = {
    { key = "transmute", skill = 171, recipes = { 17187, 1317279, 17559, 17560, 17561, 17562, 17563, 17564, 17565, 17566, 25146 },
        message = "%s now has a transmute available." },
    { key = "ironToGold", skill = 171, recipes = { 11479 }, message = "%s can transmute Iron to Gold again." },
    { key = "mithrilToTruesilver", skill = 171, recipes = { 11480 }, message = "%s can transmute Mithril to Truesilver again." },
    mooncloth,
}

local tracked = {}
for _, group in ipairs(groups) do
    for _, id in ipairs(group.recipes) do tracked[id] = true end
end

local function Table(value)
    return Suite.IsReadable(value) and type(value) == "table"
end
local function Number(value, minimum, maximum)
    return Suite.IsReadable(value) and type(value) == "number" and value >= minimum and value <= maximum
end
local function Text(value)
    return Suite.IsReadable(value) and type(value) == "string" and #value > 0 and #value <= 128 and not value:find("[%c|]")
end
local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and Suite.IsReadable(value) then return value end
end
local function Cancel(owner, key)
    if owner[key] then owner[key]:Cancel(); owner[key] = nil end
end
local function AlertsEnabled()
    local value = Suite.db and Suite.db.altProfessionCooldowns
    return Suite.IsReadable(value) and value == true
end
function Cooldowns:Reminder(key)
    local value = Suite.db and Suite.db[key]
    return Number(value, 0, 60) and math.floor(value) or 0
end
function Cooldowns:ReminderLabel(key, minutes)
    minutes = minutes or self:Reminder(key)
    return minutes == 0 and "Once" or ("Every %d min"):format(minutes)
end
local function IconEnabled(tracker)
    local value = tracker and Suite.db and Suite.db[tracker.toggle]
    return Suite.IsReadable(value) and value == true
end
local function TrackingEnabled()
    return AlertsEnabled() or Suite.CharacterDashboard:Enabled() or IconEnabled(trackers.mooncloth) or IconEnabled(trackers.transmute)
end

function Cooldowns:Readiness(records, now)
    local result = {}
    if not Table(records) then return result end
    for _, group in ipairs(groups) do
        local record = records[group.key]
        if Table(record) and Number(record.readyAt, 0, 10000000000) then
            if record.readyAt == 0 then result[group.key] = 0
            elseif Number(now, 1, 10000000000) then result[group.key] = math.max(0, math.ceil(record.readyAt - now)) end
        end
    end
    return result
end
local function CurrentBook()
    local api = C_TradeSkillUI
    if not Table(api) then return end
    for _, key in ipairs({ "IsDataSourceChanging", "IsTradeSkillLinked", "IsTradeSkillGuild", "IsTradeSkillGuildMember", "IsNPCCrafting" }) do
        if type(api[key]) == "function" and Call(api[key]) ~= false then return end
    end
    local info = Call(api.GetBaseProfessionInfo)
    if Table(info) and Number(info.professionID, 1, 1000000) then return info.professionID end
end
local function RecipeSeconds(id)
    local api = C_TradeSkillUI
    if type(api.GetRecipeCooldown) ~= "function" then return end
    local recipe = Call(api.GetRecipeInfo, id)
    if not Table(recipe) or not Suite.IsReadable(recipe.learned) or recipe.learned ~= true then return end
    local ok, seconds, _, charges = pcall(api.GetRecipeCooldown, id)
    if not ok or not Suite.IsReadable(seconds) or not Suite.IsReadable(charges) then return end
    if seconds == nil or Number(charges, 1, 100) then return 0 end
    if Number(seconds, 0, 7 * 86400) and (charges == nil or charges == 0) then return seconds end
end
local function SpellSeconds(id)
    if Call(C_SpellBook and C_SpellBook.IsSpellKnown, id) ~= true then return end
    if Call(C_Secrets and C_Secrets.ShouldSpellCooldownBeSecret, id) == true then return end
    local spell = C_Spell
    if not Table(spell) then return end
    local charges = Call(spell.GetSpellCharges, id)
    if Table(charges) and not Number(charges.currentCharges, 0, 100) then return end
    if Table(charges) and charges.currentCharges > 0 then return 0 end
    local info, time
    if Table(charges) then
        info, time = { startTime = charges.cooldownStartTime, duration = charges.cooldownDuration, modRate = charges.chargeModRate }, Call(GetTime)
    else
        info, time = Call(spell.GetSpellCooldown, id), Call(GetTime)
        if not Table(info) or not Suite.IsReadable(info.isEnabled) or info.isEnabled ~= true then return end
    end
    -- These recipes have minute- or hour-long cooldowns. Ignore start recovery and the GCD.
    if Number(info.duration, 30, 7 * 86400) and Number(info.startTime, 0, 10000000000)
        and Number(time, 0, 10000000000) and Suite.IsReadable(info.modRate) and info.modRate == 1 then
        return math.max(0, info.startTime + info.duration - time)
    end
end

function Cooldowns:Capture(recipe, checkSkills)
    if not TrackingEnabled() or InCombatLockdown() then return end
    local now = Call(GetServerTime)
    if not Number(now, 1, 10000000000) then return end
    local book = CurrentBook()
    local roster = checkSkills and Suite.CharacterDashboard:ReadProfessions()
    if not book and not recipe and not roster then return end
    local character = Suite.Inventory:Character()
    if not character then return end
    local records = character.professionCooldowns
    local learnedSkills
    if roster then
        learnedSkills = {}
        for _, skill in ipairs(roster) do
            if not skill.skillLine then learnedSkills = nil; break end
            learnedSkills[skill.skillLine] = true
        end
    end
    local changed
    local all = AlertsEnabled() or Suite.CharacterDashboard:Enabled()
    for _, group in ipairs(groups) do
        if all or IconEnabled(trackers[group.key]) then
            local longest
            for _, id in ipairs(group.recipes) do
                local seconds = book == group.skill and RecipeSeconds(id) or nil
                if seconds == nil and (id == recipe or book == group.skill) then seconds = SpellSeconds(id) end
                if Number(seconds, 0, 7 * 86400) then longest = math.max(longest or 0, seconds) end
            end
            if longest ~= nil then
                if not Table(records) then records = {}; character.professionCooldowns = records end
                local previous = records[group.key]
                local previousAt = Table(previous) and Number(previous.readyAt, 0, 10000000000) and previous.readyAt or nil
                local deadline
                if longest > 0 then
                    local at = math.ceil(now + longest)
                    -- Minor rounding differences across captures still represent the same cooldown.
                    if not previousAt or previousAt == 0 or math.abs(previousAt - at) > 2 then deadline = at end
                elseif not previousAt then deadline = 0
                elseif previousAt > now then deadline = now end
                -- Keep an existing elapsed deadline and its delivery state. A first ready observation has no expiry to announce.
                if deadline then
                    records[group.key] = { readyAt = deadline }
                    changed = true
                end
            elseif learnedSkills and not learnedSkills[group.skill] and Table(records) and Suite.IsReadable(records[group.key])
                and records[group.key] ~= nil then
                records[group.key] = nil
                changed = true
            end
        end
    end
    if changed then
        Suite.CharacterDashboard:RefreshView()
        self:RefreshIcons()
        if AlertsEnabled() and self.frame then self:CheckAlts() end
    end
end

local function TimeLeft(seconds)
    if seconds < 60 then return seconds .. "s" end
    local minutes = math.ceil(seconds / 60)
    if minutes < 60 then return minutes .. "m" end
    local days = math.floor(minutes / 1440)
    return (days > 0 and days .. "d " or "") .. ("%dh %dm"):format(math.floor(minutes / 60) % 24, minutes % 60)
end

local function OwnsTooltip(icon)
    return GameTooltip and Call(GameTooltip.IsForbidden, GameTooltip) == false
        and Call(GameTooltip.IsOwned, GameTooltip, icon) == true
end

function Cooldowns:RefreshIcons()
    for _, tracker in pairs(trackers) do self:RefreshIcon(tracker) end
end

function Cooldowns:RefreshIcon(tracker)
    Cancel(tracker, "iconTimer")
    local icon = tracker.icon
    if not icon or not IconEnabled(tracker) or self.shuttingDown then return end
    local now, region = Call(GetServerTime), Call(GetCurrentRegion)
    local rows, recorded, delay = {}, false
    if Number(now, 1, 10000000000) and Number(region, 1, 1000000) then
        for guid, character in pairs(Suite.Inventory:Database().characters) do
            if Text(guid) and Table(character) and Number(character.region, region, region) and Text(character.name)
                and Table(character.professionCooldowns) then
                local record = character.professionCooldowns[tracker.key]
                if Table(record) and Number(record.readyAt, 0, 10000000000) then
                    recorded = true
                    local left = math.ceil(record.readyAt - now)
                    if left > 0 then
                        local name = Text(character.fullName) and character.fullName or character.name
                        rows[#rows + 1] = { name = name, left = left }
                        local tick = left <= 60 and 1 or (left - 1) % 60 + 1
                        delay = math.min(delay or tick, tick)
                    end
                end
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.left == b.left then return a.name < b.name end
        return a.left < b.left
    end)
    icon.time:SetText(rows[1] and TimeLeft(rows[1].left) or recorded and "Ready" or "Not recorded")
    if OwnsTooltip(icon) then
        GameTooltip:ClearLines()
        GameTooltip:AddLine(tracker.title)
        for _, row in ipairs(rows) do
            GameTooltip:AddDoubleLine(row.name, TimeLeft(row.left), 1, 1, 1, 1, 0.73, 0.35)
        end
        if not rows[1] then
            GameTooltip:AddLine(recorded and "No active cooldowns" or "Open " .. tracker.book .. " to record a cooldown.")
        end
        GameTooltip:AddLine("Drag to move", 0.5, 0.8, 0.8)
        GameTooltip:Show()
    end
    if delay then
        tracker.iconTimer = C_Timer.NewTimer(delay + 0.05, function()
            tracker.iconTimer = nil
            self:RefreshIcon(tracker)
        end)
    end
end

function Cooldowns:PlaceIcon(tracker)
    local icon = tracker.icon
    if not icon then
        icon = CreateFrame("Frame", nil, UIParent)
        tracker.icon = icon
        icon:SetSize(44, 44)
        icon:SetMovable(true); icon:SetClampedToScreen(true)
        icon:SetClampRectInsets(-30, 30, 0, -22)
        icon:EnableMouse(true); icon:RegisterForDrag("LeftButton")
        local texture = icon:CreateTexture(nil, "ARTWORK")
        texture:SetAllPoints(icon)
        local file = Call(C_Item and C_Item.GetItemIconByID, tracker.item)
        texture:SetTexture(Number(file, 1, 100000000) and file or "Interface\\Icons\\" .. tracker.fallback)
        icon.time = icon:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        Suite.Theme:HUDText(icon.time, 13)
        icon.time:SetPoint("TOP", icon, "BOTTOM", 0, -3)
        icon:SetScript("OnEnter", function()
            if GameTooltip and Call(GameTooltip.IsForbidden, GameTooltip) == false then
                GameTooltip:SetOwner(icon, "ANCHOR_RIGHT")
                self:RefreshIcon(tracker)
            end
        end)
        local function Leave()
            if OwnsTooltip(icon) then GameTooltip:Hide() end
        end
        icon:SetScript("OnLeave", Leave)
        icon:SetScript("OnDragStart", function()
            if InCombatLockdown() then return end
            Leave()
            icon.dragging = true
            icon:StartMoving()
        end)
        local function Stop()
            if not icon.dragging then return end
            icon.dragging = nil
            icon:StopMovingOrSizing()
            local x, y = icon:GetCenter()
            local w, h = UIParent:GetWidth(), UIParent:GetHeight()
            if Number(w, 1, 100000) and Number(h, 1, 100000) and Number(x, 0, w) and Number(y, 0, h) then
                Suite.db[tracker.position] = { x = x / w, y = y / h }
            end
        end
        icon:SetScript("OnDragStop", Stop)
        icon:SetScript("OnHide", function() Leave(); Stop() end)
    end
    if icon.dragging then return end
    local saved = Suite.db[tracker.position]
    icon:ClearAllPoints()
    if Table(saved) and Number(saved.x, 0, 1) and Number(saved.y, 0, 1) then
        icon:SetPoint("CENTER", UIParent, "BOTTOMLEFT", saved.x * UIParent:GetWidth(), saved.y * UIParent:GetHeight())
    else
        icon:SetPoint("CENTER", UIParent, "CENTER", tracker.x, 120)
    end
    icon:Show()
end

function Cooldowns:ShowNext()
    if self.displayTimer or not self.frame or not self.messages or #self.messages == 0 then return end
    self.text:SetText(table.remove(self.messages, 1))
    self.frame:Show()
    local sound = Table(SOUNDKIT) and SOUNDKIT.RAID_WARNING
    if Number(sound, 1, 1000000) then Call(PlaySound, sound) end
    self.displayTimer = C_Timer.NewTimer(4, function()
        self.displayTimer = nil
        self.frame:Hide()
        if AlertsEnabled() then self:ShowNext() end
    end)
end
function Cooldowns:Notify(message)
    Suite.Print(message)
    self.messages[#self.messages + 1] = message
    self:ShowNext()
end

function Cooldowns:CheckAlts()
    Cancel(self, "deadlineTimer")
    if not AlertsEnabled() or not self.frame or self.shuttingDown then return end
    local now, region, player = Call(GetServerTime), Call(GetCurrentRegion), Call(UnitGUID, "player")
    if not Number(now, 1, 10000000000) or not Number(region, 1, 1000000) or not Text(player) then return end
    local intervals = {}
    for key, tracker in pairs(trackers) do intervals[key] = self:Reminder(tracker.reminder) * 60 end
    local due, nextAt = {}
    local function Schedule(at)
        if not nextAt or at < nextAt then nextAt = at end
    end
    for guid, character in pairs(Suite.Inventory:Database().characters) do
        if Text(guid) and Table(character) and Number(character.region, region, region)
            and Text(character.name) and Table(character.professionCooldowns) then
            local name = Text(character.fullName) and character.fullName or character.name
            for index, group in ipairs(groups) do
                local record = character.professionCooldowns[group.key]
                local interval = intervals[group.key] or 0
                local repeatable = interval > 0
                if (guid ~= player or repeatable) and Table(record) and Number(record.readyAt, 1, 10000000000)
                    and Suite.IsReadable(record.alerted) and (record.alerted ~= true or repeatable) then
                    local at = record.readyAt
                    if record.alerted == true then
                        -- Older saves only have the delivery flag.
                        local last = Number(record.lastAlert, at, now) and record.lastAlert or at
                        at = last + interval
                    end
                    if at <= now then
                        due[#due + 1] = { record = record, name = name, index = index, guid = guid }
                        if repeatable then Schedule(now + interval) end
                    else Schedule(at) end
                end
            end
        end
    end
    table.sort(due, function(a, b)
        if a.record.readyAt ~= b.record.readyAt then return a.record.readyAt < b.record.readyAt end
        if a.name ~= b.name then return a.name < b.name end
        if a.index ~= b.index then return a.index < b.index end
        return a.guid < b.guid
    end)
    for _, alert in ipairs(due) do
        alert.record.alerted = true
        local group = groups[alert.index]
        if trackers[group.key] then alert.record.lastAlert = now end
        local message = group.key == "transmute" and intervals.transmute > 0
            and "%s now has a shared transmute available (Arcanite)." or group.message
        self:Notify(message:format(alert.name))
    end
    if nextAt then
        self.deadlineTimer = C_Timer.NewTimer(nextAt - now + 0.1, function()
            self.deadlineTimer = nil
            self:CheckAlts()
        end)
    end
end

function Cooldowns:QueueCapture(recipe, checkSkills)
    self.recipe = recipe or self.recipe
    self.checkSkills = checkSkills or self.checkSkills
    if self.captureTimer or Suite.pending.professionCooldownCapture then return end
    self.captureTimer = C_Timer.NewTimer(0.5, function()
        self.captureTimer = nil
        Suite.AfterCombat("professionCooldownCapture", function()
            local pendingRecipe, pendingSkills = self.recipe, self.checkSkills
            self.recipe, self.checkSkills = nil, nil
            self:Capture(pendingRecipe, pendingSkills)
        end)
    end)
end
function Cooldowns:OnEvent(event, unit, _, recipe)
    if not TrackingEnabled() or self.shuttingDown then return end
    if event == "PLAYER_LOGOUT" then
        self.shuttingDown = true
        for _, tracker in pairs(trackers) do Cancel(tracker, "iconTimer") end
        Cancel(self, "captureTimer"); Cancel(self, "deadlineTimer"); Cancel(self, "displayTimer")
        Suite.pending.professionCooldownCapture = nil
    elseif event == "PLAYER_ENTERING_WORLD" then
        self:CheckAlts()
        self:RefreshIcons()
        self:QueueCapture()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if Text(unit) and unit == "player" and Number(recipe, 1, 100000000) and tracked[recipe] then self:QueueCapture(recipe) end
    elseif event == "TRADE_SKILL_ITEM_CRAFTED_RESULT" then
        -- Check before the player can close the book and again after the cooldown updates.
        self:Capture()
        self:QueueCapture()
    else
        self:QueueCapture(nil, event == "SKILL_LINES_CHANGED")
    end
end
function Cooldowns:Apply()
    for _, tracker in pairs(trackers) do
        if not IconEnabled(tracker) then
            Cancel(tracker, "iconTimer")
            if tracker.icon then tracker.icon:Hide() end
        end
    end
    if not AlertsEnabled() then
        Cancel(self, "deadlineTimer"); Cancel(self, "displayTimer")
        if self.frame then self.frame:Hide() end
        self.messages = {}
    end
    if not TrackingEnabled() then
        if self.events then self.events:UnregisterAllEvents() end
        Cancel(self, "captureTimer")
        Suite.pending.professionCooldownEnable, Suite.pending.professionCooldownCapture = nil, nil
        self.active, self.recipe, self.checkSkills = nil, nil, nil
        return
    end
    if not C_Timer or type(C_Timer.NewTimer) ~= "function" then return end
    Suite.AfterCombat("professionCooldownEnable", function()
        if not TrackingEnabled() then return end
        if AlertsEnabled() and not self.frame then
            self.frame = CreateFrame("Frame", nil, UIParent)
            self.frame:SetSize(640, 48)
            self.frame:SetPoint("TOP", 0, -170)
            self.frame:SetFrameStrata("HIGH")
            self.text = self.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
            Suite.Theme:HUDText(self.text, 17); self.text:SetHeight(46)
            self.text:SetPoint("LEFT", 8, 0); self.text:SetPoint("RIGHT", -8, 0)
            self.text:SetTextColor(1, 0.73, 0.35)
            self.frame:Hide()
        end
        for _, tracker in pairs(trackers) do
            if IconEnabled(tracker) then self:PlaceIcon(tracker); self:RefreshIcon(tracker) end
        end
        self.messages = self.messages or {}
        self:CheckAlts()
        if self.active then return end
        if not self.events then
            self.events = CreateFrame("Frame")
            self.events:SetScript("OnEvent", function(_, event, ...) self:OnEvent(event, ...) end)
        end
        self.active, self.shuttingDown = true, nil
        for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT", "TRADE_SKILL_SHOW",
            "TRADE_SKILL_DATA_SOURCE_CHANGED", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_ITEM_CRAFTED_RESULT", "SKILL_LINES_CHANGED" }) do
            pcall(self.events.RegisterEvent, self.events, event)
        end
        local registered = type(self.events.RegisterUnitEvent) == "function"
            and pcall(self.events.RegisterUnitEvent, self.events, "UNIT_SPELLCAST_SUCCEEDED", "player")
        if not registered then pcall(self.events.RegisterEvent, self.events, "UNIT_SPELLCAST_SUCCEEDED") end
        self:QueueCapture()
    end)
end
