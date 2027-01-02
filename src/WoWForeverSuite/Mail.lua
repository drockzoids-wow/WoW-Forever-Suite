local _, Suite = ...
local Mail = { rows = {}, sort = "name", ascending = true }
Suite.Mail = Mail
table.insert(Suite.modules, Mail)

local CONTACT_ROWS, GROUP_ROWS = 8, 8
local BOOK_WIDTH, BOOK_HEIGHT = 740, 650 -- Groups workspace
local DIRECTORY_WIDTH, EDITOR_WIDTH = 506, 298
local SIDEBAR_WIDTH, LIST_X = 192, 224
local contactRulesets = { "PvE", "PvP", "Hardcore", "RP", "RP-PvE", "RP-PvP" }
local defaultSubjects = { alts = "Alt mail", guild = "Guild mail" }
local colors = {
    background = { 0.035, 0.05, 0.065 }, row = { 0.07, 0.095, 0.11 },
    accent = { 0.41, 0.84, 0.75 }, text = { 0.88, 0.91, 0.93 }, muted = Suite.Theme.secondary,
}

local function Number(value, minimum, maximum)
    return Suite.IsReadable(value) and type(value) == "number" and value == value
        and value >= minimum and value <= maximum and math.abs(value) < math.huge
end

local function Region()
    local value = GetCurrentRegion and GetCurrentRegion()
    if Number(value, 1, math.huge) and value == math.floor(value) then return value end
end

local function String(value, maximum)
    return Suite.IsReadable(value) and type(value) == "string" and #value > 0 and #value <= maximum
        and not value:find("[%z\1-\31\127|]")
end

-- Notes permit line breaks, but retain the plain-text/size restrictions used
-- throughout contact storage, migration and search.
local function Notes(value)
    if not Suite.IsReadable(value) or type(value) ~= "string" then return end
    value = value:gsub("\r\n", "\n"):gsub("\r", "\n")
    if String(value:gsub("\n", " "), 240) then return value end
end

local function RulesetFromServer(value)
    if not String(value, 64) then return end
    value = value:gsub("%s", ""):lower()
    -- These are server labels, not delivery addresses. Unknown labels stay unknown.
    value = value:match("^camwow[a-z]+%d+realm%d+(.+)$") or value
    value = value:match("^classicbeta(.+)$") or value:match("^classic(.+)$") or value:match("^forever(.+)$") or value
    return ({ pve = "PvE", pvp = "PvP", hardcore = "Hardcore", rp = "RP",
        rppvp = "RP-PvP", rppve = "RP-PvE", ["rp-pvp"] = "RP-PvP", ["rp-pve"] = "RP-PvE" })[value]
end

local function LiveRuleset()
    if C_GameRules and type(C_GameRules.IsHardcoreActive) == "function" then
        local active = C_GameRules.IsHardcoreActive()
        if Suite.IsReadable(active) and active == true then return "Hardcore" end
    end
    local normalized = GetNormalizedRealmName and GetNormalizedRealmName()
    local ruleset = RulesetFromServer(normalized)
    if ruleset then return ruleset end
    local realm = GetRealmName and GetRealmName()
    ruleset = RulesetFromServer(realm)
    if ruleset then return ruleset end
    if not Suite.IsReadable(normalized) or not Suite.IsReadable(realm) then return end
    -- Forever can leave both realm labels blank while the player unit still has a server.
    if type(UnitFullName) == "function" then
        local _, server = UnitFullName("player")
        ruleset = RulesetFromServer(server)
        if ruleset then return ruleset end
    end
    if type(SelectedRealmName) == "function" then
        ruleset = RulesetFromServer(SelectedRealmName())
        if ruleset then return ruleset end
    end
    return nil, (normalized == nil or normalized == "") and (realm == nil or realm == "")
end

local function Name(value, allowIncomplete)
    if not String(value, 77) then return end
    value = value:match("^%s*(.-)%s*$"):gsub(" +", " ")
    local first, surname = value:match("^(%S+) (%S+)$")
    if not first and allowIncomplete then first = value end
    if not first or not String(first, 48) or first:find("[%s%d%p]") then return end
    if surname and (not String(surname, 48) or surname:find("[%s%d%p]")) then return end
    return value, surname ~= nil
end

function Mail:CurrentRuleset()
    local ruleset = LiveRuleset()
    return ruleset
end

local function Parse(value)
    return Name(value)
end

local function ValidRuleset(value)
    return String(value, 64) and value or nil
end

local function Key(region, name, ruleset, guid)
    if guid then return tostring(region) .. ":guid:" .. guid end
    return tostring(region) .. ":name:" .. (ruleset or "?"):lower() .. ":" .. name:lower()
end

local function Record(value)
    return Suite.IsReadable(value) and type(value) == "table" and value or nil
end

local function SavedChoice(region, guid)
    if not region or not String(guid, 128) then return end
    local book = Suite.db and Record(Suite.db.mailContacts)
    local choices = book and Record(book.characterRulesets)
    return choices and RulesetFromServer(choices[Key(region, nil, nil, guid)])
end

local function ObservedRuleset(character)
    local profile = character and Record(character.profile)
    return character and (RulesetFromServer(character.realm) or RulesetFromServer(character.ruleset)
        or RulesetFromServer(profile and profile.ruleset))
end

local function ContactRuleset(region, guid)
    local book = Suite.db and Record(Suite.db.mailContacts)
    local entries = book and Record(book.entries)
    local entry = entries and Record(entries[Key(region, nil, nil, guid)])
    if entry and Suite.IsReadable(entry.region) and entry.region == region
        and String(entry.guid, 128) and entry.guid == guid then
        return RulesetFromServer(entry.ruleset)
    end
end

local function AutomaticRuleset()
    local ruleset, missing = LiveRuleset()
    if ruleset or not missing then return ruleset end

    -- Empty realm labels can occur with an otherwise readable player identity.
    -- Recover scope only from that exact character in the current region.
    local region, guid = Region(), UnitGUID and UnitGUID("player")
    local db = Suite.db
    if not region or not String(guid, 128) or not db then return nil, true end
    local inventory = Record(db.inventory)
    local characters = inventory and Record(inventory.characters)
    local character = characters and Record(characters[guid])
    if character and Suite.IsReadable(character.region) and character.region == region then
        ruleset = ObservedRuleset(character)
        if ruleset then return ruleset end
    end
    return ContactRuleset(region, guid), true
end

local function Ruleset()
    local ruleset, missing = AutomaticRuleset()
    if ruleset or not missing then return ruleset end
    return SavedChoice(Region(), UnitGUID and UnitGUID("player"))
end

function Mail:ResolvedRuleset()
    return Ruleset()
end

function Mail:RecordedCharacterRuleset(character, guid, region)
    if not Record(character) then return end
    local ruleset = ObservedRuleset(character)
    if ruleset then return ruleset end
    if Number(region, 1, math.huge) and Suite.IsReadable(character.region) and character.region == region
        and String(guid, 128) then
        return ContactRuleset(region, guid) or SavedChoice(region, guid)
    end
end

local function ContactReference(entry)
    return Key(Region(), entry.name, entry.ruleset)
end

local function Entry(name, ruleset, region, guid, class, level, faction, allowIncomplete)
    name = Name(name, allowIncomplete)
    if not name or not Number(region, 1, math.huge) or region ~= math.floor(region) then return end
    guid = String(guid, 128) and guid or nil
    local entry = { name = name, ruleset = ValidRuleset(ruleset), region = region, guid = guid,
        class = String(class, 32) and class or nil,
        level = Number(level, 1, 1000) and level == math.floor(level) and level or nil,
        faction = String(faction, 32) and faction or nil }
    return entry, Key(region, name, entry.ruleset, guid)
end

local function ClassFromID(id)
    if not Number(id, 1, 1000) or id ~= math.floor(id) or not C_CreatureInfo
        or type(C_CreatureInfo.GetClassInfo) ~= "function" then return end
    local ok, info = pcall(C_CreatureInfo.GetClassInfo, id)
    if ok and Suite.IsReadable(info) and type(info) == "table" and String(info.classFile, 32) then
        return info.classFile
    end
end

local function Accessible(frame)
    if not Suite.IsReadable(frame) or not frame then return false end
    if InCombatLockdown() and not frame.IsProtected then return false end
    if frame.IsForbidden then
        local value = frame:IsForbidden()
        if not Suite.IsReadable(value) or value ~= false then return false end
    end
    if frame.IsProtected then
        local value = frame:IsProtected()
        if not Suite.IsReadable(value) or value ~= false then return false end
    end
    return true
end

local function Shown(frame)
    if not Accessible(frame) or not frame.IsShown then return false end
    local value = frame:IsShown()
    return Suite.IsReadable(value) and value == true
end

local function Field()
    local field = SendMailNameEditBox
    if Accessible(field) and field.GetText and field.SetText then return field end
end

local function Text(parent, size, color)
    local text = parent:CreateFontString(nil, "OVERLAY")
    Suite.Theme:Font(text, size)
    text:SetHeight(size + 5)
    text:SetTextColor(unpack(color or colors.text))
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    return text
end

local function Fill(frame, color)
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    frame:SetBackdropColor(unpack(color or colors.row))
    Suite.Theme:Backdrop(frame, 1)
end

local function Button(parent, width, label, callback)
    return Suite.Theme:ActionButton(parent, label, width, 24, function() if not InCombatLockdown() then callback() end end)
end

function Mail:Database()
    local db = Suite.db.mailContacts
    if Suite.IsReadable(db) and type(db) == "table" and Suite.IsReadable(db.schema) and db.schema == 1 then
        local migrated = { schema = 2, entries = {}, removed = {}, preserved = db }
        if Suite.IsReadable(db.entries) and type(db.entries) == "table" then
            for _, old in pairs(db.entries) do
                if Suite.IsReadable(old) and type(old) == "table" then
                    local entry, key = Entry(old.name, RulesetFromServer(old.realm), old.region,
                        old.guid, old.class, old.level, old.faction, true)
                    if key then
                        entry.category = String(old.category, 32) and old.category or nil
                        entry.notes = Notes(old.notes)
                        migrated.entries[key] = entry
                    end
                end
            end
        end
        if Suite.IsReadable(db.removed) and type(db.removed) == "table" then
            for oldKey, removed in pairs(db.removed) do
                if String(oldKey, 200) and Suite.IsReadable(removed) and removed == true then
                    local region, name, server = oldKey:match("^(%d+):([^-]+)%-(.+)$")
                    local _, key = Entry(name, RulesetFromServer(server), tonumber(region), nil, nil, nil, nil, true)
                    if key then migrated.removed[key] = true end
                end
            end
        end
        db = migrated; Suite.db.mailContacts = db
    elseif not Suite.IsReadable(db) or type(db) ~= "table" or not Suite.IsReadable(db.schema) or db.schema ~= 2 then
        -- Keep an unfamiliar readable book intact rather than discarding saved names.
        local preserved = Suite.IsReadable(db) and type(db) == "table" and db or nil
        db = { schema = 2, entries = {}, removed = {}, preserved = preserved }; Suite.db.mailContacts = db
    end
    if not Suite.IsReadable(db.entries) or type(db.entries) ~= "table" then db.entries = {} end
    if not Suite.IsReadable(db.removed) or type(db.removed) ~= "table" then db.removed = {} end
    self.removed = db.removed
    return db.entries
end

function Mail:Store(name, ruleset, region, guid, class, level, faction, allowIncomplete)
    local entry, key = Entry(name, ruleset, region, guid, class, level, faction, allowIncomplete)
    if not key then return end
    if not entry.class then
        for _, member in pairs(self.guildEntries or {}) do
            if member.region == region and member.ruleset == entry.ruleset and member.name:lower() == entry.name:lower() then
                entry.class = String(member.class, 32) and member.class or nil
                break
            end
        end
    end
    local entries = self:Database()
    local manualKey = Key(region, entry.name, entry.ruleset)
    if not entry.guid then
        local matching
        for existingKey, existing in pairs(entries) do
            if String(existingKey, 240) and Suite.IsReadable(existing) and type(existing) == "table" then
                local candidate, candidateKey = Entry(existing.name, existing.ruleset, existing.region, existing.guid,
                    existing.class, existing.level, existing.faction, true)
                if candidate and existingKey == candidateKey and candidate.region == region
                    and candidate.name:lower() == entry.name:lower() and candidate.ruleset == entry.ruleset then
                    if matching then matching = nil; break end
                    matching = candidate
                end
            end
        end
        if matching then entry.guid = matching.guid; key = Key(region, entry.name, entry.ruleset, entry.guid) end
    end
    local old = entries[key]
    if entry.guid and not (Suite.IsReadable(old) and type(old) == "table") then old = entries[manualKey] end
    if Suite.IsReadable(old) and type(old) == "table" then
        -- A temporary unreadable surname must not replace a completed player identity.
        local oldName, complete = Name(old.name, true)
        local _, newComplete = Name(entry.name, true)
        if oldName and complete and not newComplete then entry.name = oldName end
        entry.class = entry.class or (String(old.class, 32) and old.class or nil)
        entry.level = entry.level or (Number(old.level, 1, 1000) and old.level == math.floor(old.level) and old.level or nil)
        entry.faction = entry.faction or (String(old.faction, 32) and old.faction or nil)
        entry.category = String(old.category, 32) and old.category or nil
        entry.groupCategory = String(old.groupCategory, 32) and old.groupCategory or nil
        entry.notes = Notes(old.notes)
        if entry.guid and String(old.guid, 128) and old.guid == entry.guid then
            entry.primarySkills = Record(old.primarySkills)
            if Number(old.skillsAt, 1, 1e12) then entry.skillsAt = old.skillsAt end
        end
    end
    entries[key] = entry
    if entry.guid then entries[manualKey] = nil end
    return key
end

function Mail:RecordSkills()
    if not Suite.db.mailHelper then return end
    Suite.AfterCombat("mailSkills", function()
        if not Suite.db.mailHelper then return end
        local guid, region = UnitGUID and UnitGUID("player"), Region()
        if not String(guid, 128) or not region then return end
        local entry = Record(self:Database()[Key(region, nil, nil, guid)])
        if not entry then return end
        local skills = Suite.CharacterDashboard:ReadProfessions(true)
        if skills then
            local now = GetServerTime and GetServerTime()
            entry.primarySkills, entry.skillsAt = skills, Number(now, 1, 1e12) and now or nil
        end
    end)
end

function Mail:RecordPlayer(level)
    if not Suite.db.mailHelper then return end
    local name, surname
    if UnitName then name, surname = UnitName("player") end
    if String(name, 77) and not Name(name) and String(surname, 48) then name = name .. " " .. surname end
    local guid = UnitGUID and UnitGUID("player")
    if not String(guid, 128) then return end
    local _, class
    if UnitClass then _, class = UnitClass("player") end
    self.currentGUID = guid
    self.currentName, self.currentRuleset = nil, nil
    if not Number(level, 1, 1000) or level ~= math.floor(level) then level = UnitLevel and UnitLevel("player") end
    local key = self:Store(name, AutomaticRuleset(), Region(), guid, class, level,
        UnitFactionGroup and UnitFactionGroup("player"), true)
    if key then
        self.removed[key] = nil
        local entry = self:Database()[key]
        self.currentName, self.currentRuleset = entry.name, Ruleset()
        self:RecordSkills()
    end
end

function Mail:IsCurrent(entry)
    if entry.guid then return String(self.currentGUID, 128) and entry.guid == self.currentGUID or false end
    return Name(self.currentName) and entry.name:lower() == self.currentName:lower()
        and (not entry.ruleset or not self.currentRuleset or entry.ruleset == self.currentRuleset) or false
end

function Mail:SeedRecordedCharacters()
    local inventory = Suite.db.inventory
    local entries = Suite.IsReadable(inventory) and type(inventory) == "table" and inventory.characters
    local region = Region()
    if not region or not Suite.IsReadable(entries) or type(entries) ~= "table" then return end
    local contacts = self:Database()
    for guid, entry in pairs(entries) do
        if String(guid, 128) and Suite.IsReadable(entry) and type(entry) == "table"
            and Suite.IsReadable(entry.region) and entry.region == region then
            local name = Name(entry.fullName) or Name(entry.name, true)
            local ruleset = ObservedRuleset(entry)
            -- Seed once; removed contacts stay removed until that character is logged in again.
            local key = name and Key(region, name, ruleset, guid)
            local removed = key and self.removed[key]
            local oldRemoved = name and self.removed[Key(region, name, ruleset)]
            local existing = key and contacts[key]
            if key and Suite.IsReadable(existing) and Suite.IsReadable(removed) and removed ~= true
                and Suite.IsReadable(oldRemoved) and oldRemoved ~= true then
                if existing == nil then
                    self:Store(name, ruleset, region, guid, entry.class, nil, nil, true)
                elseif type(existing) == "table" and ruleset and not ValidRuleset(existing.ruleset) then
                    -- Repair previously unknown server labels without replacing edited contact names/metadata.
                    local restoredName = existing.name
                    local first = Name(existing.name, true)
                    if first and not Name(first) and Name(name) and name:match("^(%S+)"):lower() == first:lower() then
                        restoredName = name
                    end
                    self:Store(restoredName, ruleset, region, guid, existing.class, existing.level, existing.faction, true)
                end
            end
        end
    end
    return true
end

local AUTOCOMPLETE_LIMIT = 32

local function AccountName(first, accountFlag, bnetFlag, sameRealmPriority)
    local ok, results = pcall(C_AutoComplete.GetAutoCompleteResults,
        first, AUTOCOMPLETE_LIMIT, #first, true, accountFlag, bnetFlag)
    if not ok or not Suite.IsReadable(results) or type(results) ~= "table" then return end
    local count, candidate = 0, nil
    for index, result in pairs(results) do
        if not Number(index, 1, AUTOCOMPLETE_LIMIT) or index ~= math.floor(index)
            or not Suite.IsReadable(result) or type(result) ~= "table"
            or not String(result.name, 77) or not Number(result.priority, 0, 1000)
            or not Number(result.bnetID, 0, math.huge) then return end
        count = count + 1
        local name = Name(result.name)
        if result.priority == sameRealmPriority and result.bnetID == 0 then
            if not name then return end
            if name:match("^(%S+)"):lower() == first:lower() then
                if candidate and candidate:lower() ~= name:lower() then return end
                candidate = name
            end
        end
    end
    -- A full response may be truncated; holes or restricted records also cannot prove uniqueness.
    if count >= AUTOCOMPLETE_LIMIT then return end
    for index = 1, count do
        if not Suite.IsReadable(results[index]) or type(results[index]) ~= "table" then return end
    end
    return candidate
end

function Mail:ResolveRecordedNames()
    if InCombatLockdown() or not self.active or not Suite.db.mailHelper
        or not C_AutoComplete or type(C_AutoComplete.GetAutoCompleteResults) ~= "function" then return end
    local flags = Enum and Enum.AutoCompleteEntryFlag
    local priorities = Enum and Enum.AutoCompletePriority
    if not Suite.IsReadable(flags) or type(flags) ~= "table" or not Suite.IsReadable(priorities) or type(priorities) ~= "table" then return end
    local accountFlag, bnetFlag, sameRealmPriority = flags.AccountCharacter, flags.Bnet, priorities.AccountCharacterSameRealm
    if not Number(accountFlag, 1, 65536) or accountFlag ~= math.floor(accountFlag)
        or not Number(bnetFlag, 1, 65536) or bnetFlag ~= math.floor(bnetFlag)
        or not Number(sameRealmPriority, 0, 1000) or sameRealmPriority ~= math.floor(sameRealmPriority) then return end
    local region, ruleset = Region(), Ruleset()
    if not region or not ruleset then return end
    local entries, recorded, incomplete = self:Database(), {}, {}
    for key, saved in pairs(entries) do
        if String(key, 240) and Suite.IsReadable(saved) and type(saved) == "table" then
            local entry, expectedKey = Entry(saved.name, saved.ruleset, saved.region, saved.guid,
                saved.class, saved.level, saved.faction, true)
            if entry and key == expectedKey and entry.region == region then
                recorded[#recorded + 1] = entry
                if entry.guid and entry.guid ~= self.currentGUID and entry.ruleset == ruleset and not Name(entry.name) then
                    incomplete[#incomplete + 1] = { key = key, entry = entry }
                end
            end
        end
    end
    self.nameAttempts = self.nameAttempts or {}
    for _, contact in ipairs(incomplete) do
        local entry, unique = contact.entry, true
        for _, other in ipairs(recorded) do
            if other.guid ~= entry.guid and other.ruleset == ruleset and other.name:lower() == entry.name:lower() then unique = false; break end
        end
        if unique and not self.nameAttempts[contact.key] then
            self.nameAttempts[contact.key] = true
            if Suite.CountActivity then Suite.CountActivity("mailAccountLookup") end
            local name = AccountName(entry.name, accountFlag, bnetFlag, sameRealmPriority)
            if name then
                for _, other in ipairs(recorded) do
                    if other.guid ~= entry.guid and other.ruleset == ruleset and other.name:lower() == name:lower() then name = nil; break end
                end
            end
            if name then self:Store(name, entry.ruleset, region, entry.guid, entry.class, entry.level, entry.faction) end
        end
    end
end

function Mail:List(includeCurrent, search, category, unassigned)
    local result, region, ruleset = {}, Region(), Ruleset()
    if not region or not ruleset then return result end
    local query = search
    if Suite.IsReadable(query) and query == nil then query = self.query end
    query = Suite.IsReadable(query) and type(query) == "string" and query:lower() or ""
    for key, entry in pairs(self:Database()) do
        if Suite.IsReadable(key) and type(key) == "string" and Suite.IsReadable(entry) and type(entry) == "table"
            and Suite.IsReadable(entry.region) and entry.region == region then
            local normalized, expectedKey = Entry(entry.name, entry.ruleset, entry.region, entry.guid,
                entry.class, entry.level, entry.faction, true)
            local address, complete
            if normalized then
                address, complete = Name(normalized.name, true)
                normalized.ruleset = normalized.ruleset or SavedChoice(region, normalized.guid)
            end
            local current = normalized and self:IsCurrent(normalized)
            local inScope = normalized and (unassigned and normalized.ruleset == nil
                or not unassigned and normalized.ruleset == ruleset)
            if inScope and key == expectedKey and (includeCurrent or not current)
                and (not category or String(entry.category, 32) and entry.category == category)
                and (normalized.name .. " " .. (normalized.ruleset or "Unknown") .. " "
                    .. (String(entry.category, 32) and entry.category or "") .. " "
                    .. (Notes(entry.notes) or "")):lower():find(query, 1, true) then
                result[#result + 1] = { key = key, name = normalized.name, ruleset = normalized.ruleset,
                    address = complete and address or nil, incomplete = not complete,
                    class = normalized.class, faction = normalized.faction, level = normalized.level,
                    current = current, category = String(entry.category, 32) and entry.category or nil,
                    notes = Notes(entry.notes) }
            end
        end
    end
    table.sort(result, function(a, b)
        local left, right
        if self.sort == "level" then left, right = a.level or 0, b.level or 0
        elseif self.sort == "ruleset" then left, right = (a.ruleset or "Unknown"):lower(), (b.ruleset or "Unknown"):lower()
        else left, right = a.name:lower(), b.name:lower() end
        if left == right then
            if a.name:lower() ~= b.name:lower() then return a.name:lower() < b.name:lower() end
            return a.key < b.key
        end
        if self.ascending then return left < right else return left > right end
    end)
    return result
end

-- Keep guild observations separate from editable contacts and group references.
-- Guild ranks have no trained cap. Keep the two native slots separate so a
-- missing first slot cannot move the second profession into its place.
local function GuildSkill(name, rank)
    if not String(name, 128) then return end
    return { name = name, rank = Number(rank, 1, 1000000) and rank == math.floor(rank) and rank or nil }
end

local function GuildSkills(first, second)
    if first or second then return { [1] = first, [2] = second } end
end

local function SavedGuildSkills(member)
    local saved = Record(member.guildSkills)
    if not saved then return end
    local a, b = Record(saved[1]), Record(saved[2])
    return GuildSkills(a and GuildSkill(a.name, a.rank), b and GuildSkill(b.name, b.rank))
end

local function MergeGuildSkills(live, saved)
    if not live or not saved then return live or saved end
    for slot = 1, 2 do
        local skill, old = live[slot], saved[slot]
        local other = live[3 - slot]
        if skill and not skill.rank then
            for _, known in pairs(saved) do
                if known.name == skill.name then skill.rank = known.rank end
            end
        elseif not skill and old and (not other or other.name ~= old.name) then
            live[slot] = old
        end
    end
    return live
end

local function ObserveGuild(region, ruleset)
    if not C_Club or type(C_Club.GetGuildClubId) ~= "function" or type(C_Club.GetClubMembers) ~= "function"
        or type(C_Club.GetMemberInfo) ~= "function" then return end
    local ok, club = pcall(C_Club.GetGuildClubId)
    if not ok or not Number(club, 1, math.huge) then return end
    local name, expected
    if type(C_Club.GetClubInfo) == "function" then
        local loaded, info = pcall(C_Club.GetClubInfo, club)
        if loaded and Record(info) then
            if String(info.name, 128) then name = info.name end
            if Number(info.memberCount, 1, 10000) then expected = info.memberCount end
        end
    end
    if not name and type(GetGuildInfo) == "function" then
        local loaded, guild = pcall(GetGuildInfo, "player")
        if loaded and String(guild, 128) then name = guild end
    end
    local success, members = pcall(C_Club.GetClubMembers, club)
    if not success or not Record(members) then return end
    local roster, complete, count = {}, true, 0
    for index, id in pairs(members) do
        local readable = false
        if Number(index, 1, 10000) and index == math.floor(index)
            and (Number(id, 1, 10000) and id == math.floor(id) or String(id, 128)) then
            if Suite.CountActivity then Suite.CountActivity("mailGuildMember") end
            local loaded, info = pcall(C_Club.GetMemberInfo, club, id)
            if loaded and Record(info) and Suite.IsReadable(info.isSelf) then
                if info.isSelf == true then
                    readable = true
                elseif info.isSelf == false then
                    local entry, key = Entry(info.name, ruleset, region, info.guid, ClassFromID(info.classID), info.level, nil, true)
                    if entry then
                        entry.guildSkills = GuildSkills(GuildSkill(info.profession1Name, info.profession1Rank),
                            GuildSkill(info.profession2Name, info.profession2Rank))
                        roster[key] = entry; readable = true
                    end
                end
            end
        end
        count, complete = count + 1, complete and readable
    end
    return tostring(club), name, roster, count > 0 and complete and (not expected or count >= expected)
end

function Mail:ReadGuild()
    self.guildEntries, self.guilds = {}, {}
    if InCombatLockdown() or not (Suite.db.mailHelper or self.book and Shown(self.book.frame)) then return end
    local region, ruleset = Region(), Ruleset()
    if not region or not ruleset then return end
    self:Database()
    local db, scope = Suite.db.mailContacts, region .. ":" .. ruleset
    db.guilds = Record(db.guilds) or {}
    local snapshots = Record(db.guilds[scope]) or {}
    db.guilds[scope] = snapshots
    local club, name, live, complete = ObserveGuild(region, ruleset)
    local now = GetServerTime and GetServerTime()
    now = Number(now, 1, 10000000000) and now or nil
    local previous = club and Record(snapshots[club])
    local savedMembers = previous and Record(previous.members)
    if savedMembers then
        for key, member in pairs(live) do
            local saved = Record(savedMembers[key])
            if saved then
                member.guildSkills = MergeGuildSkills(member.guildSkills, SavedGuildSkills(saved))
                -- Partial rosters can refresh known members without replacing the roster.
                if not complete then saved.guildSkills = member.guildSkills end
            end
        end
    end
    if previous and not name and String(previous.name, 128) then name = previous.name end
    local guid = UnitGUID and UnitGUID("player")
    local left = false
    if not club and type(IsInGuild) == "function" then
        local ok, joined = pcall(IsInGuild)
        left = ok and Suite.IsReadable(joined) and joined == false
    end
    -- A character changing guilds must not remove another alt's roster.
    if String(guid, 128) and (left or complete and name) then
        for id, snapshot in pairs(snapshots) do
            if String(id, 64) and id ~= club and Record(snapshot) and Record(snapshot.observers)
                and Suite.IsReadable(snapshot.observers[guid]) and snapshot.observers[guid] == true then
                snapshot.observers[guid] = nil
                if not next(snapshot.observers) then snapshots[id] = nil end
            end
        end
    end
    if complete and name then
        local observers = previous and Record(previous.observers) or {}
        if String(guid, 128) then observers[guid] = true end
        snapshots[club] = { name = name, members = live, updated = now, observers = observers }
    end

    local function AddGuild(id, title, members, updated, current)
        local guild = { id = id, name = title, updated = updated, current = current, names = {} }
        self.guilds[#self.guilds + 1] = guild
        for _, member in pairs(members) do
            if Record(member) then
                local entry, key = Entry(member.name, ruleset, region, member.guid, member.class, member.level, nil, true)
                if entry and not self:IsCurrent(entry) then
                    entry.guildSkills = SavedGuildSkills(member)
                    guild.names[entry.name:lower()] = entry
                    if not self.guildEntries[key] then self.guildEntries[key] = entry end
                end
            end
        end
    end
    if club and (complete or not previous and next(live)) then
        AddGuild(club, name or "Current guild", live, now, true)
    end
    for id, snapshot in pairs(snapshots) do
        if String(id, 64) and (id ~= club or not complete) and Record(snapshot)
            and String(snapshot.name, 128) and Record(snapshot.members) then
            AddGuild(id, snapshot.name, snapshot.members, Number(snapshot.updated, 1, 10000000000) and snapshot.updated or nil)
        end
    end
    table.sort(self.guilds, function(a, b)
        if a.current ~= b.current then return a.current == true end
        if a.name == b.name then return a.id < b.id end
        return a.name:lower() < b.name:lower()
    end)
    if #self.guilds > 1 then
        local recipients = self:ContactList("guild", "")
        for _, guild in ipairs(self.guilds) do
            guild.count = 0
            for _, recipient in ipairs(recipients) do
                if guild.names[recipient.name:lower()] then guild.count = guild.count + 1 end
            end
        end
    end
    -- Retain observed classes for saved recipients, including after guild departure.
    local classes = {}
    for _, member in pairs(self.guildEntries) do
        if member.class then classes[member.name:lower()] = member.class end
    end
    local entries = self:Database()
    for _, saved in ipairs(self:List(true, "")) do
        local class = classes[saved.name:lower()]
        if class then entries[saved.key].class = class end
    end
end

-- Group definitions contain references, never copies of contacts or guild rosters.
function Mail:GroupSettings()
    self:Database()
    local db = Suite.db.mailContacts
    if not Suite.IsReadable(db.groups) or type(db.groups) ~= "table" then db.groups = {} end
    local settings = db.groups
    for _, key in ipairs({ "custom", "order", "hidden", "categoryAliases" }) do
        if not Suite.IsReadable(settings[key]) or type(settings[key]) ~= "table" then settings[key] = {} end
    end
    if not InCombatLockdown() then
        if not Number(settings.nextID, 1, 1000000000) then
            settings.nextID = 1
            for id in pairs(settings.custom) do
                local number = String(id, 80) and tonumber(id:match("^custom:(%d+)$"))
                if Number(number, 1, 999999999) then settings.nextID = math.max(settings.nextID, number + 1) end
            end
        end
        -- Adopt old category assignments across every scope, once per recorded
        -- assignment. Keep legacy metadata for recovery and old saved references.
        local byName, ids = {}, {}
        for id, group in pairs(settings.custom) do
            if String(id, 80) and id:match("^custom:%d+$") and Suite.IsReadable(group) and type(group) == "table"
                and String(group.name, 32) then ids[#ids + 1] = id end
        end
        table.sort(ids)
        local redirects = {}
        for _, id in ipairs(ids) do
            local name = settings.custom[id].name:match("^%s*(.-)%s*$"):lower()
            local target = byName[name]
            if not target then byName[name] = id
            else
                local kept, duplicate = settings.custom[target], settings.custom[id]
                for _, field in ipairs({ "contacts", "sources" }) do
                    if not Suite.IsReadable(kept[field]) or type(kept[field]) ~= "table" then kept[field] = {} end
                    if Suite.IsReadable(duplicate[field]) and type(duplicate[field]) == "table" then
                        for reference, selected in pairs(duplicate[field]) do
                            if String(reference, 240) and Suite.IsReadable(selected) and selected == true then kept[field][reference] = true end
                        end
                    end
                end
                if Suite.IsReadable(settings.hidden[id]) and settings.hidden[id] == false then settings.hidden[target] = false end
                redirects[id], settings.custom[id] = target, nil
            end
        end
        if next(redirects) then
            for index, id in ipairs(settings.order) do if String(id, 80) and redirects[id] then settings.order[index] = redirects[id] end end
            for name, id in pairs(settings.categoryAliases) do if String(name, 32) and String(id, 80) and redirects[id] then settings.categoryAliases[name] = redirects[id] end end
            for id, group in pairs(settings.custom) do
                if String(id, 80) and Suite.IsReadable(group) and type(group) == "table" and Suite.IsReadable(group.sources) and type(group.sources) == "table" then
                    for old, target in pairs(redirects) do
                        if Suite.IsReadable(group.sources[old]) and group.sources[old] == true then group.sources[target] = true end
                        group.sources[old] = nil
                    end
                    group.sources[id] = nil
                end
            end
        end
        for key, entry in pairs(db.entries) do
            if String(key, 240) and Suite.IsReadable(entry) and type(entry) == "table" and String(entry.category, 32)
                and (not Suite.IsReadable(entry.groupCategory) or entry.groupCategory ~= entry.category) then
                local normalized, expected = Entry(entry.name, entry.ruleset, entry.region, entry.guid, entry.class, entry.level, entry.faction, true)
                local name = entry.category:match("^%s*(.-)%s*$")
                if normalized and key == expected and name ~= "" then
                    local id = byName[name:lower()]
                    if not id then
                        local number = math.floor(settings.nextID)
                        while not Suite.IsReadable(settings.custom["custom:" .. number]) or settings.custom["custom:" .. number] ~= nil do number = number + 1 end
                        id = "custom:" .. number
                        settings.nextID = number + 1
                        settings.custom[id] = { name = name, contacts = {}, sources = {} }
                        settings.hidden[id] = not (Suite.IsReadable(settings.hidden["category:" .. entry.category]) and settings.hidden["category:" .. entry.category] == false)
                        byName[name:lower()] = id
                    end
                    local group = settings.custom[id]
                    if Suite.IsReadable(settings.hidden["category:" .. entry.category]) and settings.hidden["category:" .. entry.category] == false then settings.hidden[id] = false end
                    if not Suite.IsReadable(group.contacts) or type(group.contacts) ~= "table" then group.contacts = {} end
                    group.contacts[Key(normalized.region, normalized.name, normalized.ruleset)] = true
                    settings.categoryAliases[entry.category] = id
                    entry.groupCategory = entry.category
                end
            end
        end
    end
    return settings
end

function Mail:GroupDefinitions()
    local settings = self:GroupSettings()
    local definitions = { alts = { name = "Alts" }, guild = { name = "Guild" }, other = { name = "Other" }, all = { name = "All" } }
    for id, group in pairs(settings.custom) do
        if String(id, 80) and id:match("^custom:%d+$") and Suite.IsReadable(group) and type(group) == "table"
            and String(group.name, 32) then definitions[id] = group end
    end
    for category, id in pairs(settings.categoryAliases) do
        if String(category, 32) and String(id, 80) and definitions[id] then definitions["category:" .. category] = definitions[id] end
    end
    local order, seen = {}, {}
    local function Add(id)
        if String(id, 80) and id:sub(1, 9) == "category:" then id = settings.categoryAliases[id:sub(10)] end
        if String(id, 80) and definitions[id] and not seen[id] then order[#order + 1] = id; seen[id] = true end
    end
    for _, id in ipairs(settings.order) do Add(id) end
    for _, id in ipairs({ "alts", "guild", "other", "all" }) do Add(id) end
    local extra = {}; for id in pairs(definitions) do if not seen[id] and id:sub(1, 9) ~= "category:" then extra[#extra + 1] = id end end
    table.sort(extra, function(a, b) return definitions[a].name == definitions[b].name and a < b or definitions[a].name < definitions[b].name end)
    for _, id in ipairs(extra) do Add(id) end
    return definitions, order
end

function Mail:GroupVisible(id)
    local hidden = self:GroupSettings().hidden[id]
    if Suite.IsReadable(hidden) and type(hidden) == "boolean" then return not hidden end
    return id == "alts" or id == "guild" or id == "other"
end

function Mail:GroupMatches(id, entry, bucket, definitions, visiting)
    if id == "all" or id == bucket then return true end
    local group = definitions[id]
    if not group or visiting[id] then return false end
    if id:sub(1, 9) == "category:" then
        local alias = self:GroupSettings().categoryAliases[id:sub(10)]
        return String(alias, 80) and self:GroupMatches(alias, entry, bucket, definitions, visiting) or false
    end
    if Suite.IsReadable(group.contacts) and type(group.contacts) == "table"
        and Suite.IsReadable(group.contacts[ContactReference(entry)]) and group.contacts[ContactReference(entry)] == true then return true end
    visiting[id] = true
    if Suite.IsReadable(group.sources) and type(group.sources) == "table" then
        for source, enabled in pairs(group.sources) do
            if String(source, 80) and Suite.IsReadable(enabled) and enabled == true
                and self:GroupMatches(source, entry, bucket, definitions, visiting) then visiting[id] = nil; return true end
        end
    end
    visiting[id] = nil
    return false
end

function Mail:SaveGroup(id, name)
    if InCombatLockdown() or not String(name, 32) then return nil end
    if not Suite.IsReadable(id) or id ~= nil and not String(id, 80) then return nil end
    name = name:match("^%s*(.-)%s*$"); if name == "" then return nil end
    local settings = self:GroupSettings()
    for existingID, group in pairs(settings.custom) do
        if String(existingID, 80) and Suite.IsReadable(group) and type(group) == "table" and String(group.name, 32)
            and group.name:match("^%s*(.-)%s*$"):lower() == name:lower() and existingID ~= id then
            if not id then settings.hidden[existingID] = false; self:Refresh(); return existingID end
            return nil
        end
    end
    if id and not self:GroupDefinitions()[id] then return nil end
    if id and not id:match("^custom:%d+$") then return nil end
    if not id then
        local number = math.floor(settings.nextID)
        while not Suite.IsReadable(settings.custom["custom:" .. number]) or settings.custom["custom:" .. number] ~= nil do number = number + 1 end
        id = "custom:" .. number
        settings.nextID = number + 1
        settings.custom[id] = { sources = {}, contacts = {} }; settings.hidden[id] = false
    end
    settings.custom[id].name = name
    self:Refresh()
    return id
end

function Mail:ToggleGroupMember(id, kind, member)
    if InCombatLockdown() or not String(id, 80) or (kind ~= "sources" and kind ~= "contacts") or not String(member, 240) then return false end
    local definitions = self:GroupDefinitions()
    if kind == "sources" and member:sub(1, 9) == "category:" then
        member = self:GroupSettings().categoryAliases[member:sub(10)]
        if not String(member, 80) then return false end
    end
    local group = definitions[id]
    if not group or not id:match("^custom:%d+$") then return false end
    if not Suite.IsReadable(group[kind]) or type(group[kind]) ~= "table" then group[kind] = {} end
    if kind == "contacts" then
        local reference
        for _, entry in ipairs(self:ContactList("all", "", nil, true)) do
            if entry.key == member then reference = ContactReference(entry); break end
        end
        if not reference then return false end
        member = reference
    end
    local enabled = Suite.IsReadable(group[kind][member]) and group[kind][member] == true
    if kind == "sources" and not enabled then
        if not definitions[member] or member == id then return false end
        local function Reaches(source, visited)
            if source == id then return true end
            if visited[source] then return false end
            visited[source] = true
            local value = definitions[source]
            if value and Suite.IsReadable(value.sources) and type(value.sources) == "table" then
                for child, active in pairs(value.sources) do
                    if String(child, 80) and Suite.IsReadable(active) and active == true and Reaches(child, visited) then return true end
                end
            end
            return false
        end
        if Reaches(member, {}) then return false end
    end
    group[kind][member] = not enabled or nil
    self:Refresh()
    return true
end

function Mail:ContactList(tab, search, category, includeCurrent, guild)
    local saved, result, alts, guildNames = self:List(includeCurrent, ""), {}, {}, {}
    local region, ruleset = Region(), Ruleset()
    local group, query = tab or self.contactTab or "alts", search
    if Suite.IsReadable(query) and query == nil then query = self.query end
    query = Suite.IsReadable(query) and type(query) == "string" and query:lower() or ""
    for _, entry in ipairs(saved) do
        local old = self:Database()[entry.key]
        if String(old.guid, 128) then alts[old.guid] = true; alts[entry.name:lower()] = true end
    end
    for _, entry in pairs(self.guildEntries or {}) do
        if entry.region == region and entry.ruleset == ruleset then guildNames[entry.name:lower()] = entry end
    end
    local seen, definitions = {}, self:GroupDefinitions()
    local function Add(entry, bucket)
        local name = entry.name:lower()
        if guild and not guild.names[name] then return end
        if not self:GroupMatches(group, entry, bucket, definitions, {}) or seen[name] then return end
        if category and entry.category ~= category then return end
        if not (entry.name .. " " .. (entry.category or "") .. " " .. (entry.notes or "")):lower():find(query, 1, true) then return end
        entry.group = bucket
        local member = guild and guild.names[name] or guildNames[name]
        if member and bucket == "guild" then entry.guildSkills = member.guildSkills end
        seen[name] = true; result[#result + 1] = entry
    end
    for _, entry in ipairs(saved) do
        local old = self:Database()[entry.key]
        Add(entry, String(old.guid, 128) and "alts" or guildNames[entry.name:lower()] and "guild" or "other")
    end
    for key, entry in pairs(self.guildEntries or {}) do
        if entry.region == region and entry.ruleset == ruleset
            and not (entry.guid and alts[entry.guid]) and not alts[entry.name:lower()] then
            local address, complete = Name(entry.name, true)
            Add({ key = "guild:" .. key, name = entry.name, level = entry.level, class = entry.class,
                address = complete and address or nil, incomplete = not complete, ruleset = entry.ruleset,
                roster = true }, "guild")
        end
    end
    table.sort(result, function(a, b)
        local left, right = a.name:lower(), b.name:lower()
        if self.sort == "level" then left, right = a.level or 0, b.level or 0 end
        if left == right then return a.name:lower() < b.name:lower() end
        if self.ascending then return left < right else return left > right end
    end)
    return result
end

function Mail:SelectContactTab(tab, guild)
    if InCombatLockdown() or not self:GroupDefinitions()[tab] then return end
    self.contactTab, self.selected = tab, nil
    if self.book then
        self.book.guildID = guild and guild.id or nil
        self.book.tab, self.book.groupFilter, self.book.filter = tab:match("^custom:%d+$") and "all" or tab, tab:match("^custom:%d+$") and tab or nil, nil
        self.book.unassigned, self.book.offset, self.book.confirm = false, 0, nil
        self.book.remove.label:SetText("Remove")
    end
    self:Refresh()
end

function Mail:Choose(key)
    if not String(key, 200) or InCombatLockdown() or not Suite.db.mailHelper or not self.visit or self.sendPending
        or not Shown(MailFrame) or not Shown(SendMailFrame) or not Field() or type(MailFrameTab_OnClick) ~= "function" then return end
    if Shown(SendMailFrameLockSendMail) then return end
    if MailFrameTab2 and not Shown(MailFrameTab2) then return end
    local enabled = Field().IsEnabled and Field():IsEnabled()
    if not Suite.IsReadable(enabled) or enabled == false then return end
    local chosen
    for _, entry in ipairs(self:ContactList("all", "")) do if entry.key == key then chosen = entry; break end end
    if not chosen or chosen.current then return end
    local tab = self.contactTab
    local defaultSubject = not chosen.incomplete and (tab == "all" or defaultSubjects[tab]) and defaultSubjects[chosen.group]
    self.choosingRecipient = true
    MailFrameTab_OnClick(nil, 2)
    self.choosingRecipient = nil
    local field = Field()
    if not field or not Shown(SendMailFrame) then return end
    field:SetText(chosen.address or (chosen.name .. " "))
    local subject = SendMailSubjectEditBox
    local subjectEnabled
    if Accessible(subject) then
        local enabled = subject.IsEnabled and subject:IsEnabled()
        subjectEnabled = Suite.IsReadable(enabled) and enabled ~= false
    end
    if subjectEnabled and subject == self.boundSubject and subject.GetText and subject.SetText then
        local text = subject:GetText()
        local replacement = defaultSubject or ""
        if Suite.IsReadable(text) and type(text) == "string" and (text == "" or text == self.autoSubject) and text ~= replacement then
            subject:SetText(replacement)
            self.autoSubject = defaultSubject or nil
        end
    end
    if chosen.incomplete then
        if field.SetFocus then field:SetFocus() end
    else
        if field.ClearFocus then field:ClearFocus() end
        if subjectEnabled and subject.SetFocus then subject:SetFocus() end
    end
    self.selected = key
    self:Refresh()
    if chosen.incomplete then
        self:SetNotice("Choose a full name, then save.")
    elseif self.book and not self.book.confirm then
        local hint = self.book.dirty and "Your unsaved edits are still here."
            or chosen.roster and "Save to keep this guild member in your contacts."
        self:SetNotice("Filled To with " .. chosen.name .. "." .. (hint and "\n" .. hint or ""))
    end
end

function Mail:SaveRecipient()
    if InCombatLockdown() or not Suite.db.mailHelper or not self.visit or not Shown(MailFrame)
        or not Shown(SendMailFrame) or not self.search then return end
    local field = Field()
    local name = Parse(field and field:GetText())
    if not name then self:SetNotice("Enter first and last name in To."); return end
    local ruleset, region = Ruleset(), Region()
    if not ruleset then self:SetNotice("Server type is not available yet."); return end
    local guid, class, level, faction
    for _, entry in ipairs(self:List()) do
        if entry.key == self.selected and (entry.name:lower() == name:lower()
            or entry.incomplete and name:match("^(%S+)"):lower() == entry.name:lower()) then
            local old = self:Database()[entry.key]
            guid = String(old.guid, 128) and old.guid or nil
            class, level, faction = entry.class, entry.level, entry.faction
            ruleset = entry.ruleset or ruleset
            if entry.incomplete and not guid then self:Database()[entry.key] = nil end
            break
        end
    end
    local key = self:Store(name, ruleset, region, guid, class, level, faction)
    if not key then self:SetNotice("Character details are not available yet."); return end
    self.removed[key] = nil
    self.selected = key
    self.query = ""
    local saved = self:Database()[key]
    self.contactTab = String(saved.guid, 128) and "alts" or "other"
    if self.contactTab == "other" then
        for _, member in pairs(self.guildEntries or {}) do
            if member.name:lower() == name:lower() then self.contactTab = "guild"; break end
        end
    end
    self:SelectContactTab(self.contactTab)
    self.search:SetText("")
    if self.book then
        for _, entry in ipairs(self:ContactList("all", "", nil, true)) do
            if entry.key == key then self:EditContact(entry); break end
        end
    end
    self:Refresh()
    self:SetNotice("Recipient saved.")
end

function Mail:SetNotice(message)
    if self.notice and not InCombatLockdown() then
        self.notice:SetText(message)
        if self.book and not self.book.editing then self.book.subtitle:SetText(message) end
    end
end

-- Mailbox and standalone entry points share the same UIParent window.
function Mail:Place()
    if not self.book or InCombatLockdown() then return end
    self:PlaceBook(Shown(MailFrame) and MailFrame or nil)
end

function Mail:Create()
    if InCombatLockdown() or not Accessible(MailFrame) then return end
    self:OpenBook(MailFrame, nil, true)
end

function Mail:Refresh()
    if InCombatLockdown() or not self.book then return end
    self:RefreshBook()
    if self.groupEditor and Shown(self.groupEditor.frame) then self:RefreshGroups() end
end

local function LayoutBook(book, tab)
    local editing = tab == "contacts" and book.editing == true
    book.drawer:SetShown(editing)
    local width = tab == "groups" and BOOK_WIDTH or DIRECTORY_WIDTH + (editing and EDITOR_WIDTH or 0)
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    if Number(w, 100, 100000) and Number(h, 100, 100000) then
        book.frame:SetScale(math.min(1, (w - 24) / width, (h - 24) / BOOK_HEIGHT))
    end
    book.frame:SetSize(width, BOOK_HEIGHT)
end

function Mail:SelectEditorTab(tab, deferContacts)
    if InCombatLockdown() or not self.book or (tab ~= "contacts" and tab ~= "groups" and tab ~= "preferences") then return end
    if tab == "groups" and not self.groupEditor then self:OpenGroups(); return end
    local book = self.book
    self.editorTab = tab
    LayoutBook(book, tab)
    for _, field in ipairs({ "search", "name", "notes" }) do book[field]:ClearFocus() end
    book.confirm = nil; book.remove.label:SetText("Remove")
    if self.groupEditor then
        self.groupEditor.name:ClearFocus(); self.groupEditor.search:ClearFocus(); self.groupEditor.confirm = nil
        self.groupEditor.remove.label:SetText("Delete group")
        self.groupEditor.frame:SetShown(tab == "groups")
    end
    book.content:SetShown(tab == "contacts")
    for id, button in pairs(book.editorTabs) do
        Suite.Theme:StyleAction(button, nil, id == tab)
    end
    if book.preferences then book.preferences:SetShown(tab == "preferences") end
    if tab == "contacts" and not deferContacts then self:RefreshBook() elseif tab == "groups" then self:RefreshGroups() end
end

local function PagedList(parent, x, y, width, count, callback)
    local list = { rows = {}, page = 1 }
    for index = 1, count do
        local row = Button(parent, width, "", function() end)
        row:SetSize(width, 36); row:SetPoint("TOPLEFT", x, y - (index - 1) * 40)
        row.label:SetWidth(width - 16)
        row:SetScript("OnClick", function()
            if not InCombatLockdown() and Shown(parent) and Shown(parent:GetParent()) and row.entry then callback(row.entry, row) end
        end)
        list.rows[index] = row
    end
    list.previous = Button(parent, 30, "<", function() if not InCombatLockdown() and Shown(parent) and Shown(parent:GetParent()) then list.page = list.page - 1; list.refresh() end end)
    list.previous:SetPoint("TOPLEFT", x, y - count * 40 - 4)
    list.next = Button(parent, 30, ">", function() if not InCombatLockdown() and Shown(parent) and Shown(parent:GetParent()) then list.page = list.page + 1; list.refresh() end end)
    list.next:SetPoint("TOPLEFT", x + width - 30, y - count * 40 - 4)
    list.count = Text(parent, 10, colors.muted); list.count:SetPoint("TOPLEFT", x + 38, y - count * 40 - 11)
    Suite.Theme:PageWheel(parent, list.rows, list.previous, list.next, list.next)
    return list
end

local function RenderList(list, entries, render)
    local pages = math.max(1, math.ceil(#entries / #list.rows))
    list.page = math.max(1, math.min(list.page, pages))
    for index, row in ipairs(list.rows) do
        row.entry = entries[(list.page - 1) * #list.rows + index]
        row:SetShown(row.entry ~= nil)
        if row.entry then render(row, row.entry) end
    end
    list.previous:SetEnabled(list.page > 1); list.next:SetEnabled(list.page < pages)
    list.count:SetText(list.page .. " / " .. pages)
end

function Mail:RefreshDirectoryGroups()
    local book = self.book
    if not book or not book.navigation then return end
    local definitions, order = self:GroupDefinitions()
    local entries = { { id = "all", name = "All contacts" } }
    for _, id in ipairs(order) do
        if id ~= "all" and self:GroupVisible(id) then
            local expandable = id == "guild" and self.guildEntries and #(self.guilds or {}) > 1
            entries[#entries + 1] = { id = id, name = definitions[id].name, expandable = expandable }
            if expandable and book.guildOpen then
                for _, guild in ipairs(self.guilds) do
                    entries[#entries + 1] = { id = id, name = guild.name, guild = guild }
                end
            end
        end
    end
    RenderList(book.navigation, entries, function(row, entry)
        local child = entry.guild
        row.toggle:SetShown(entry.expandable == true)
        row.toggle.label:SetText(book.guildOpen and "v" or ">")
        row.total:SetText(child and tostring(child.count or 0) or "")
        row.label:ClearAllPoints()
        row.label:SetPoint("LEFT", entry.expandable and 30 or child and 14 or 8, 0)
        row.label:SetWidth(SIDEBAR_WIDTH - (child and 52 or entry.expandable and 36 or 16))
        row.label:SetJustifyH("LEFT")
        row.label:SetText(entry.name)
        local selected = entry.id == (book.groupFilter or book.tab or "all")
            and (entry.id ~= "guild" or (child and child.id or nil) == book.guildID)
        Fill(row, selected and Suite.Theme.active or colors.row)
    end)
end

-- GroupDefinitions returns a fresh list. Mirror the fixed Contacts shortcut
-- here without changing saved ordering just by opening the editor.
local function EditorGroups(mail)
    local definitions, order = mail:GroupDefinitions()
    for i, id in ipairs(order) do
        if id == "all" then table.remove(order, i); break end
    end
    table.insert(order, 1, "all")
    return definitions, order
end

function Mail:OpenGroups(anchor)
    if InCombatLockdown() then return end
    self:OpenBook(anchor, "groups")
    if not self.groupEditor then
        local frame = CreateFrame("Frame", nil, self.book.frame)
        frame:SetSize(BOOK_WIDTH, 546); frame:SetPoint("TOPLEFT", 0, -104)
        local editor = { frame = frame }; self.groupEditor = editor
        local function Add(label, x, y, width, callback)
            local button = Button(frame, width, label, callback); button:SetPoint("TOPLEFT", x, y); return button
        end
        local function Active() return not InCombatLockdown() and Shown(frame) and Shown(self.book.frame) end
        local caption = Text(frame, 12, colors.muted); caption:SetPoint("TOPLEFT", 18, -12); caption:SetText("Groups")
        editor.navigation = PagedList(frame, 18, -40, 128, 10, function(entry)
            if Active() then editor.id = entry.id; editor.memberList.page, editor.sourceList.page = 1, 1; self:RefreshGroups() end
        end)
        editor.navigation.refresh = function() self:RefreshGroups() end
        editor.name = CreateFrame("EditBox", nil, frame, "BackdropTemplate")
        editor.name:SetSize(212, 30); editor.name:SetPoint("TOPLEFT", 164, -10); Suite.Theme:Field(editor.name)
        editor.name:SetAutoFocus(false); Suite.Theme:Font(editor.name, 12)
        editor.name:SetTextInsets(8, 8, 0, 0); editor.name:SetMaxLetters(32)
        editor.name:SetScript("OnTextChanged", function() editor.confirm = nil; if editor.remove then editor.remove.label:SetText("Delete group") end end)
        editor.name:SetScript("OnEscapePressed", function() editor.name:ClearFocus(); self.dismissed = self.visit; self.book.frame:Hide() end)
        editor.rename = Add("Rename", 384, -10, 90, function()
            if not Active() then return end
            if self:SaveGroup(editor.id, editor.name:GetText()) then editor.loadedID = nil; self:RefreshGroups()
            else editor.status:SetText("Use a unique group name, up to 32 characters.") end
        end)
        editor.create = Add("Create group", 482, -10, 112, function()
            if not Active() then return end
            local id = self:SaveGroup(nil, editor.name:GetText())
            if id then editor.id, editor.loadedID = id, nil; self:RefreshGroups()
            else editor.status:SetText("Enter a group name, up to 32 characters.") end
        end)
        editor.remove = Add("Delete group", 602, -10, 120, function()
            if not Active() or not editor.id or not editor.id:match("^custom:%d+$") then return end
            if editor.confirm ~= editor.id then editor.confirm = editor.id; editor.remove.label:SetText("Confirm delete"); return end
            local settings, id = self:GroupSettings(), editor.id
            settings.custom[id], settings.hidden[id] = nil, nil
            for _, group in pairs(self:GroupDefinitions()) do
                if Suite.IsReadable(group.sources) and type(group.sources) == "table" then group.sources[id] = nil end
            end
            editor.id, editor.loadedID = "all", nil; self:Refresh()
        end)
        Suite.Theme:StyleAction(editor.create, "primary")
        Suite.Theme:StyleAction(editor.remove, "danger")
        editor.summary = Text(frame, 12, colors.accent); editor.summary:SetPoint("TOPLEFT", 164, -54); editor.summary:SetWidth(558)
        editor.visible = Add("", 164, -82, 270, function()
            if not Active() or editor.id == "all" then return end
            self:GroupSettings().hidden[editor.id] = self:GroupVisible(editor.id); self:Refresh()
        end)
        local function Move(delta)
            if not Active() or editor.id == "all" then return end
            local _, order = EditorGroups(self)
            for i, id in ipairs(order) do
                if id == editor.id and i + delta > 1 and order[i + delta] then
                    order[i], order[i + delta] = order[i + delta], id
                    self:GroupSettings().order = order; self:Refresh()
                    return
                end
            end
        end
        editor.up = Add("Move up", 452, -82, 130, function() Move(-1) end)
        editor.down = Add("Move down", 590, -82, 132, function() Move(1) end)
        editor.membersTitle = Text(frame, 12, colors.muted)
        editor.membersTitle:SetPoint("TOPLEFT", 164, -126); editor.membersTitle:SetWidth(270)
        editor.sourcesTitle = Text(frame, 12, colors.muted)
        editor.sourcesTitle:SetPoint("TOPLEFT", 452, -126); editor.sourcesTitle:SetWidth(270)
        editor.search = CreateFrame("EditBox", nil, frame, "BackdropTemplate")
        editor.search:SetSize(270, 28); editor.search:SetPoint("TOPLEFT", 164, -148); Suite.Theme:Field(editor.search)
        editor.search:SetAutoFocus(false); Suite.Theme:Font(editor.search, 11)
        editor.search:SetTextInsets(8, 8, 0, 0); editor.search:SetMaxLetters(240)
        editor.search:SetScript("OnTextChanged", function() editor.memberList.page = 1; self:RefreshGroups() end)
        editor.search:SetScript("OnEscapePressed", function() editor.search:ClearFocus(); self.dismissed = self.visit; self.book.frame:Hide() end)
        local function Toggle(kind, entry)
            if not Active() or entry.owner ~= editor.id or entry.region ~= Region() or entry.ruleset ~= Ruleset() then return end
            if not self:ToggleGroupMember(editor.id, kind, entry.key or entry.id) then
                editor.status:SetText("A group cannot include itself or one of its parents.")
            end
        end
        editor.memberList = PagedList(frame, 164, -188, 270, GROUP_ROWS - 2, function(entry) Toggle("contacts", entry) end)
        editor.sourceList = PagedList(frame, 452, -188, 270, GROUP_ROWS - 2, function(entry) Toggle("sources", entry) end)
        editor.memberList.refresh = function() self:RefreshGroups() end
        editor.sourceList.refresh = function() self:RefreshGroups() end
        editor.status = Text(frame, 11, colors.muted); editor.status:SetPoint("TOPLEFT", 164, -482)
        editor.status:SetSize(558, 48); editor.status:SetWordWrap(true)
        frame:SetScript("OnHide", function() editor.name:ClearFocus(); editor.search:ClearFocus(); editor.confirm = nil end)
        self:RefreshGroups()
    end
    self:SelectEditorTab("groups")
end

function Mail:RefreshGroups()
    if InCombatLockdown() or not self.groupEditor then return end
    local editor, definitions, order = self.groupEditor, EditorGroups(self)
    editor.id = definitions[editor.id] and editor.id or "all"
    local group, custom = definitions[editor.id], editor.id:match("^custom:%d+$") ~= nil
    if editor.loadedID ~= editor.id then editor.name:SetText(group.name); editor.loadedID = editor.id end
    editor.rename:SetEnabled(custom); editor.remove:SetEnabled(custom)
    editor.confirm = nil; editor.remove.label:SetText("Delete group")
    local fixed = editor.id == "all"
    editor.visible:SetEnabled(not fixed)
    editor.visible.label:SetText(fixed and "Always first in Contacts" or self:GroupVisible(editor.id) and "Hide in Contacts sidebar" or "Show in Contacts sidebar")
    editor.up:SetEnabled(not fixed and editor.id ~= order[2])
    editor.down:SetEnabled(not fixed and editor.id ~= order[#order])
    local groups = {}
    for _, id in ipairs(order) do groups[#groups + 1] = { id = id, name = definitions[id].name } end
    RenderList(editor.navigation, groups, function(row, entry)
        row.label:SetText(entry.name); Fill(row, entry.id == editor.id and Suite.Theme.active or colors.row)
    end)
    local members, sources, directCount, inheritedCount = {}, {}, 0, 0
    editor.membersTitle:SetText(custom and "Search contacts · direct / inherited" or "Search automatic members")
    editor.sourcesTitle:SetText(custom and "Included groups · click to toggle" or "Automatic membership is read-only.")
    local query = editor.search:GetText()
    query = Suite.IsReadable(query) and type(query) == "string" and query:lower() or ""
    local region, ruleset = Region(), Ruleset()
    for _, entry in ipairs(self:ContactList("all", "", nil, true)) do
        local direct = custom and Suite.IsReadable(group.contacts) and type(group.contacts) == "table"
            and Suite.IsReadable(group.contacts[ContactReference(entry)]) and group.contacts[ContactReference(entry)] == true
        local inherited = false
        local via = {}
        if custom and Suite.IsReadable(group.sources) and type(group.sources) == "table" then
            for _, id in ipairs(order) do
                if Suite.IsReadable(group.sources[id]) and group.sources[id] == true and self:GroupMatches(id, entry, entry.group, definitions, {}) then
                    inherited = true; via[#via + 1] = definitions[id].name
                end
            end
        end
        local member = self:GroupMatches(editor.id, entry, entry.group, definitions, {})
        if member then
            if direct then directCount = directCount + 1 else inheritedCount = inheritedCount + 1 end
        end
        if (custom or member) and entry.name:lower():find(query, 1, true) then
            members[#members + 1] = { key = entry.key, name = entry.name, direct = direct, inherited = inherited,
                via = table.concat(via, ", "), member = member,
                owner = editor.id, region = region, ruleset = ruleset }
        end
    end
    -- Members precede candidates; all candidates remain available for direct assignment.
    table.sort(members, function(a, b) if a.member ~= b.member then return a.member end return a.name:lower() < b.name:lower() end)
    for _, id in ipairs(order) do
        if custom and id ~= editor.id then sources[#sources + 1] = { id = id, name = definitions[id].name, owner = editor.id, region = region, ruleset = ruleset } end
    end
    RenderList(editor.memberList, members, function(row, entry)
        row.label:SetText((not custom and "" or entry.direct and "[x] " or entry.inherited and "[via] " or "[ ] ") .. entry.name)
        row:SetEnabled(custom)
        row:SetScript("OnEnter", function()
            if not Shown(editor.frame) then return end
            editor.status:SetText(entry.direct and (entry.inherited and "Direct member and included through " .. entry.via .. ". Removing direct membership keeps inherited membership." or "Click to remove from this group. The saved contact is kept.")
                or entry.inherited and "Included through " .. entry.via .. ". Edit those groups to remove inherited membership, or click to also add directly."
                or custom and "Click to add this contact directly to the group." or "Automatic membership follows the current character or guild roster.")
        end)
    end)
    RenderList(editor.sourceList, sources, function(row, entry)
        local checked = Suite.IsReadable(group.sources) and type(group.sources) == "table" and Suite.IsReadable(group.sources[entry.id]) and group.sources[entry.id] == true
        row.label:SetText((checked and "[x] " or "[ ] ") .. entry.name); row:SetEnabled(custom)
    end)
    editor.sourceList.previous:SetShown(custom); editor.sourceList.next:SetShown(custom); editor.sourceList.count:SetShown(custom)
    editor.summary:SetText(custom and ((directCount + inheritedCount) .. " contacts · " .. directCount .. " direct · " .. inheritedCount .. " included automatically")
        or (inheritedCount .. " included automatically"))
    if #members == 0 then
        editor.membersTitle:SetText(query ~= "" and "No matches · try another name" or "No contacts in this group")
    end
    editor.status:SetText(custom and "Changes apply immediately. [x] = direct member; [via] = included through another group. Deleting a group keeps its contacts."
        or "Automatic groups are read-only. Create a named group to combine groups and individual contacts.")
end

function Mail:EndVisit()
    self.recipientsReady = nil
    self.visit, self.sendPending, self.pendingRecipient, self.lastRecipient = nil, nil, nil, nil
    self.selected, self.autoSubject = nil, nil
    self.nameAttempts, self.guildEntries, self.guilds, self.guildLoaded, self.guildRequested = nil, nil, nil, nil, nil
    self:Cancel()
    Suite.pending.mailRecipient = nil
    if self.book and self.book.mailbox then
        self.book.mailbox = nil
        if self.frame and Accessible(self.frame) then self.frame:Hide() end
    elseif self.book and Shown(self.book.frame) then self:Refresh(); self:RefreshBookRoster() end
end

function Mail:BeginVisit()
    if not self.active or not Shown(MailFrame) then return end
    local newVisit = not self.visit
    self.visit = true
    if newVisit then self.dismissed = nil end
    if InCombatLockdown() then self:Schedule(); return end
    if not Suite.db.mailHelper or not Shown(SendMailFrame) then
        if self.book and self.book.mailbox and self.frame and Accessible(self.frame) then self.frame:Hide()
        elseif self.book and Shown(self.book.frame) then self:Refresh() end
        return
    end
    if (newVisit or not self.guildRequested) and C_GuildInfo and type(C_GuildInfo.GuildRoster) == "function" then
        self.guildRequested = true
        pcall(C_GuildInfo.GuildRoster)
    end
    if newVisit or not self.recipientsReady then
        self.recipientsReady = self:SeedRecordedCharacters()
        self:ResolveRecordedNames()
    elseif not self.nameAttempts then self:ResolveRecordedNames()
    elseif Suite.CountActivity then Suite.CountActivity("mailSeedReuse") end
    if not self.guildLoaded then self:ReadGuild(); self.guildLoaded = true end
    if not self.frame or not Shown(self.frame) and not self.dismissed then self:Create() end
    if not self.frame or self.dismissed then return end
    self:Refresh(); self.frame:Show()
end

function Mail:Sent()
    if not self.active or not self.visit or not Shown(MailFrame) then return end
    local recipient = self.pendingRecipient
    self.sendPending, self.pendingRecipient = nil, nil
    if Suite.db.mailRememberRecipient and recipient then
        self.lastRecipient = recipient
        -- Called after Blizzard's MAIL_SEND_SUCCESS handler resets the compose fields.
        Suite.AfterCombat("mailRecipient", function()
            if not self.active or not self.visit or not Suite.db.mailRememberRecipient
                or self.lastRecipient ~= recipient or not Shown(MailFrame) then return end
            local field = Field()
            if field then
                local text = field:GetText()
                if Suite.IsReadable(text) and text == "" then field:SetText(recipient) end
            end
        end)
    end
    self:Refresh()
end

function Mail:Bind()
    if InCombatLockdown() or not self.active or not Accessible(MailFrame) then return end
    local subject = SendMailSubjectEditBox
    if Suite.db.mailHelper and Accessible(subject) and subject.HookScript and self.boundSubject ~= subject then
        self.boundSubject, self.autoSubject = subject, nil
        subject:HookScript("OnTextChanged", function(box, userInput)
            if self.boundSubject ~= box or not self.autoSubject then return end
            if Suite.IsReadable(userInput) and userInput == true then
                self.autoSubject = nil
            elseif Accessible(box) and box.GetText then
                -- A programmatic notification can arrive with the default still in place.
                local text = box:GetText()
                if Suite.IsReadable(text) and text ~= self.autoSubject then self.autoSubject = nil end
            end
        end)
    end
    if self.bound ~= MailFrame then
        self.bound = MailFrame
        MailFrame:HookScript("OnShow", function() if self.active then self:BeginVisit() end end)
        MailFrame:HookScript("OnHide", function() if self.active then self:EndVisit() end end)
        MailFrame:HookScript("OnEvent", function(_, event)
            if not self.active or not self.visit then return end
            if event == "MAIL_SEND_SUCCESS" then self:Sent()
            elseif event == "MAIL_FAILED" then
                self.sendPending, self.pendingRecipient = nil, nil; self:Refresh()
            end
        end)
        if hooksecurefunc then
            for _, method in ipairs({ "SetPoint", "SetScale" }) do
                if MailFrame[method] then hooksecurefunc(MailFrame, method, function() if self.active and self.visit then self:Schedule() end end) end
            end
        end
    end
    if Accessible(SendMailFrame) and self.boundSend ~= SendMailFrame then
        self.boundSend = SendMailFrame
        SendMailFrame:HookScript("OnShow", function() if self.active then self:BeginVisit() end end)
        SendMailFrame:HookScript("OnHide", function()
            if self.active and not self.choosingRecipient then
                if self.book and self.book.mailbox and self.frame and Accessible(self.frame) then self.frame:Hide()
                elseif self.book and Shown(self.book.frame) then self:Refresh() end
            end
        end)
    end
    if not self.sendHook and type(SendMailFrame_SendMail) == "function" and hooksecurefunc then
        self.sendHook = true
        hooksecurefunc("SendMailFrame_SendMail", function()
            if not self.active or not self.visit or not Shown(MailFrame) then return end
            local field = Field()
            local recipient = Parse(field and field:GetText())
            self.pendingRecipient, self.sendPending = recipient, true
            self:Refresh()
        end)
    end
end

function Mail:Cancel()
    if self.timer then self.timer:Cancel(); self.timer = nil end
    Suite.pending.mailRefresh = nil
end

function Mail:Schedule()
    if not self.active then return end
    if InCombatLockdown() then
        Suite.AfterCombat("mailRefresh", function() if self.active then self:Bind(); self:BeginVisit() end end)
        return
    end
    if self.timer or not C_Timer or not C_Timer.NewTimer then return end
    self.timer = C_Timer.NewTimer(0, function()
        self.timer = nil
        if not self.active then return end
        if InCombatLockdown() then self:Schedule(); return end
        self:Bind(); self:BeginVisit()
    end)
end

-- Contacts and saved bank views share this per-character choice, even with mail automation off.
function Mail:PromptContactRuleset()
    if self.serverDeferred then return end
    Suite.AfterCombat("mailRuleset", function()
        local region, guid = Region(), UnitGUID and UnitGUID("player")
        local detected, missing = AutomaticRuleset()
        local panel = self.serverPrompt
        if detected or not missing or not region or not String(guid, 128) or SavedChoice(region, guid) then
            if panel then panel:Hide() end
            return
        end
        if not panel then
            panel = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
            self.serverPrompt = panel
            panel:SetSize(464, 270)
            panel:SetPoint("CENTER")
            panel:SetFrameStrata("FULLSCREEN_DIALOG")
            panel:SetToplevel(true)
            panel:EnableMouse(true)
            Suite.Theme:Panel(panel)
            local title = Text(panel, 16, colors.accent)
            title:SetPoint("TOPLEFT", 22, -20)
            title:SetText("Choose your server type")
            local body = Text(panel, 13)
            body:SetPoint("TOPLEFT", 22, -52)
            body:SetSize(420, 72)
            body:SetWordWrap(true)
            body:SetJustifyV("TOP")
            body:SetText("WoW didn’t report a server type for this character. Choose the type shown at character selection so Contacts can show the right alts and guild members.")
            panel.choices = {}
            for index, label in ipairs(contactRulesets) do
                local button = Button(panel, 132, label, function()
                    if not Shown(panel) then return end
                    local current = UnitGUID and UnitGUID("player")
                    if String(current, 128) and current == panel.guid and Region() == panel.region
                        and not Ruleset() and self:SetContactRuleset(label) then
                        self:Refresh()
                    end
                    self:PromptContactRuleset()
                end)
                button:SetPoint("TOPLEFT", 22 + ((index - 1) % 3) * 144, -128 - math.floor((index - 1) / 3) * 34)
                panel.choices[label] = button
            end
            local hint = Text(panel, 11, colors.muted)
            hint:SetPoint("BOTTOMLEFT", 22, 18)
            hint:SetSize(276, 40)
            hint:SetWordWrap(true)
            hint:SetText("Saved for this character. You can change your choice in Contacts → Preferences.")
            panel.later = Button(panel, 132, "Decide later", function()
                self.serverDeferred = true
                panel:Hide()
            end)
            panel.later:SetPoint("BOTTOMRIGHT", -22, 26)
        end
        panel.guid, panel.region = guid, region
        panel:Show()
    end)
end

function Mail:Apply()
    if not Suite.db.mailHelper then
        self.guildEntries, self.guilds, self.guildLoaded, self.guildRequested = nil, nil, nil, nil
    end
    if not Suite.db.mailHelper and not Suite.db.mailRememberRecipient then
        self.active = nil; self:EndVisit(); Suite.pending.mail = nil
        if self.events then self.events:UnregisterAllEvents() end
        return
    end
    if not Suite.db.mailRememberRecipient then self.lastRecipient = nil; Suite.pending.mailRecipient = nil end
    if not Suite.db.mailHelper and self.book and self.book.mailbox and self.frame and Accessible(self.frame) then self.frame:Hide() end
    Suite.AfterCombat("mail", function()
        if not Suite.db.mailHelper and not Suite.db.mailRememberRecipient then return end
        self:Database()
        if not self.active then
            self.active = true
            if not self.events then
                self.events = CreateFrame("Frame")
                self.events:SetScript("OnEvent", function(_, event, level)
                    if not self.active then return end
                    if Suite.CountActivity then Suite.CountActivity("mailEvent_" .. event) end
                    if event == "SKILL_LINES_CHANGED" then self:RecordSkills()
                    elseif event == "MAIL_CLOSED" then self:EndVisit()
                    elseif event == "PLAYER_REGEN_DISABLED" then
                        self:Cancel()
                        if self.frame and Accessible(self.frame) then self.frame:Hide() end
                        self:Schedule()
                    else
                        if event == "GUILD_ROSTER_UPDATE" or event == "GUILD_TRADESKILL_UPDATE" or event == "PLAYER_GUILD_UPDATE"
                            or event:find("^CLUB_") or event == "PLAYER_ENTERING_WORLD"
                            or event == "GAME_RULES_CHANGED" or event == "ADDON_LOADED" then self.guildLoaded = nil end
                        if event == "UNIT_NAME_UPDATE" and (not Suite.IsReadable(level) or level ~= "player") then return end
                        if event == "ADDON_LOADED" or event == "PLAYER_ENTERING_WORLD" or event == "MAIL_SHOW"
                            or event == "UNIT_NAME_UPDATE" or event == "GAME_RULES_CHANGED" then self.nameAttempts, self.recipientsReady = nil, nil end
                        if event == "PLAYER_ENTERING_WORLD" or event == "MAIL_SHOW" or event == "UNIT_NAME_UPDATE"
                            or event == "GAME_RULES_CHANGED" then self:RecordPlayer()
                        elseif event == "PLAYER_LEVEL_UP" then self:RecordPlayer(level) end
                        if self.serverPrompt and (event == "UNIT_NAME_UPDATE" or event == "GAME_RULES_CHANGED") then
                            self:PromptContactRuleset()
                        end
                        self:Schedule()
                    end
                end)
            end
            for _, event in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "UNIT_NAME_UPDATE", "GAME_RULES_CHANGED",
                "MAIL_SHOW", "MAIL_CLOSED", "PLAYER_REGEN_DISABLED", "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "SKILL_LINES_CHANGED",
                "CLUB_ADDED", "CLUB_REMOVED", "CLUB_STREAMS_LOADED", "CLUB_MEMBERS_UPDATED", "CLUB_MEMBER_ADDED", "CLUB_MEMBER_REMOVED", "CLUB_MEMBER_UPDATED" }) do
                self.events:RegisterEvent(event)
            end
            pcall(self.events.RegisterEvent, self.events, "GUILD_TRADESKILL_UPDATE")
        end
        self:RecordPlayer(); self:Bind(); self:BeginVisit()
    end)
end

-- The book shares contact storage with Send Mail, but never requires or opens native mail UI.
local function OptionalText(value, maximum, multiline)
    if not Suite.IsReadable(value) or type(value) ~= "string" then return nil, false end
    value = value:match("^%s*(.-)%s*$")
    if value == "" then return nil, true end
    if multiline then
        local notes = Notes(value)
        return notes, notes ~= nil
    end
    if String(value, maximum) then return value, true end
    return nil, false
end

function Mail:SaveContact(key, name, category, notes, groupChanges)
    if InCombatLockdown() then return nil, "Contacts cannot be changed in combat." end
    if not Suite.IsReadable(key) or key ~= nil and not String(key, 240) then return nil, "Invalid contact." end
    name = Name(name)
    local ruleset = Ruleset()
    if not ruleset then return nil, "Server type is not available yet." end
    local validCategory, validNotes
    category, validCategory = OptionalText(category, 32)
    notes, validNotes = OptionalText(notes, 240, true)
    if not name then return nil, "Enter a first and last name." end
    if not validCategory or not validNotes then return nil, "Use plain text within the field limits." end
    if not Suite.IsReadable(groupChanges) then return nil, "Invalid group choices." end
    if groupChanges ~= nil then
        if type(groupChanges) ~= "table" then return nil, "Invalid group choices." end
        for id, selected in pairs(groupChanges) do
            if not String(id, 80) or not id:match("^custom:%d+$") or not Suite.IsReadable(selected)
                or type(selected) ~= "boolean" then return nil, "Invalid group choices." end
        end
    end
    self:GroupSettings()
    local entries, old = self:Database(), nil
    if key then
        for _, entry in ipairs(self:List(true, "", nil, self.book and self.book.unassigned)) do
            if entry.key == key then old = entry; break end
        end
        if not old then return nil, "This contact is no longer available." end
    end
    local region = Region()
    if not region then return nil, "Character region is not available yet." end
    for _, entry in ipairs(self:List(true, "")) do
        if entry.key ~= key and entry.name:lower() == name:lower() and entry.ruleset == ruleset then
            return nil, "That name is already in your contacts."
        end
    end
    local saved = key and entries[key]
    local guid = saved and String(saved.guid, 128) and saved.guid or nil
    local newKey = self:Store(name, ruleset, region, guid, old and old.class, old and old.level, old and old.faction)
    if not newKey then return nil, "Contact could not be saved." end
    if entries[newKey].category ~= category then entries[newKey].groupCategory = nil end
    entries[newKey].category, entries[newKey].notes = category, notes
    if old then
        local oldReference, newReference = ContactReference(old), Key(region, name, ruleset)
        for _, group in pairs(self:GroupDefinitions()) do
            if Suite.IsReadable(group.contacts) and type(group.contacts) == "table"
                and Suite.IsReadable(group.contacts[oldReference]) and group.contacts[oldReference] == true then
                group.contacts[oldReference] = nil
                group.contacts[newReference] = true
            end
        end
    end
    local definitions, reference = self:GroupDefinitions(), Key(region, name, ruleset)
    for id, selected in pairs(groupChanges or {}) do
        local group = definitions[id]
        if group then
            if not Suite.IsReadable(group.contacts) or type(group.contacts) ~= "table" then group.contacts = {} end
            group.contacts[reference] = selected or nil
        end
    end
    if key and key ~= newKey then entries[key], self.removed[key] = nil, true end
    self.removed[newKey] = nil
    if old then self.removed[Key(region, old.name, old.ruleset)] = true end
    self.removed[Key(region, name, ruleset)] = nil
    self:Refresh()
    return newKey, "Contact saved."
end

function Mail:DeleteContact(key)
    if InCombatLockdown() then return false end
    for _, entry in ipairs(self:List(true, "", nil, self.book and self.book.unassigned)) do
        if entry.key == key then
            if entry.current then return false end
            for _, group in pairs(self:GroupDefinitions()) do
                if Suite.IsReadable(group.contacts) and type(group.contacts) == "table" then group.contacts[ContactReference(entry)] = nil end
            end
            self:Database()[key] = nil
            self.removed[key], self.removed[Key(Region(), entry.name, entry.ruleset)] = true, true
            self:Refresh()
            return true
        end
    end
    return false
end

function Mail:ChooseBookFilter()
    local book = self.book
    if InCombatLockdown() or not book or not Shown(book.frame) or not Shown(book.content) then return end
    local region, ruleset, unassigned = Region(), Ruleset(), book.unassigned
    local options = {}
    local definitions, order = self:GroupDefinitions()
    for _, id in ipairs(order) do
        if id:match("^custom:%d+$") then options[#options + 1] = { name = definitions[id].name, group = id } end
    end
    local function Select(option)
        if InCombatLockdown() or not Shown(book.frame) or not Shown(book.content)
            or Region() ~= region or Ruleset() ~= ruleset or book.unassigned ~= unassigned then return end
        if option then
            local available = false
            available = self:GroupDefinitions()[option.group] ~= nil
            if not available then return end
        end
        book.groupFilter, book.filter, book.tab, book.offset, book.confirm = option and option.group, nil, "all", 0, nil
        self:RefreshBook()
    end
    Suite.Menus.CreateContextMenu(book.filterButton, function(_, root)
        root:CreateButton("Clear custom filter", function() Select(nil) end)
        for _, option in ipairs(options) do
            local choice = option
            root:CreateButton(choice.name, function() Select(choice) end)
        end
    end)
end

function Mail:RefreshBookGroups()
    local book = self.book
    if not book or not book.groupsChoose then return end
    local definitions, order = self:GroupDefinitions()
    book.groupChoices = {}
    local names = {}
    for _, id in ipairs(order) do
        if id:match("^custom:%d+$") then
            local group = definitions[id]
            local selected = book.groupReference and Suite.IsReadable(group.contacts) and type(group.contacts) == "table"
                and Suite.IsReadable(group.contacts[book.groupReference]) and group.contacts[book.groupReference] == true or false
            if book.groupChanges[id] ~= nil then selected = book.groupChanges[id] end
            book.groupChoices[id] = selected
            if selected then names[#names + 1] = group.name end
        end
    end
    book.groupsChoose.label:SetText(#names == 0 and "Groups: Choose..."
        or "Groups: " .. names[1] .. (#names > 1 and " + " .. (#names - 1) or ""))
end

function Mail:ChooseContactGroups()
    local book = self.book
    if InCombatLockdown() or not book or not Shown(book.frame) or not Shown(book.content) then return end
    if not Suite.Menus or type(Suite.Menus.CreateContextMenu) ~= "function" then book.status:SetText("Group selection is unavailable."); return end
    self:RefreshBookGroups()
    local version, region, ruleset = book.editVersion, Region(), Ruleset()
    local function Current()
        return not InCombatLockdown() and Shown(book.frame) and Shown(book.content)
            and book.editVersion == version and Region() == region and Ruleset() == ruleset
    end
    local definitions, order = self:GroupDefinitions()
    Suite.Menus.CreateContextMenu(book.groupsChoose, function(_, root)
        for _, id in ipairs(order) do
            if id:match("^custom:%d+$") then
                local groupID = id
                root:CreateCheckbox(definitions[id].name, function() return book.groupChoices[groupID] == true end, function()
                    if not Current() or not self:GroupDefinitions()[groupID] then return end
                    book.groupChanges[groupID] = not book.groupChoices[groupID]
                    self:RefreshBookGroups()
                    self:UpdateBookDirty()
                    self:RefreshBook()
                    book.confirm = nil; book.remove.label:SetText("Remove")
                    book.status:SetText("Group choices apply when you Save. Parent groups can also include this contact automatically.")
                end)
            end
        end
        root:CreateButton("Create / edit groups...", function() if Current() then self:SelectEditorTab("groups") end end)
    end)
end

-- Native EditBoxes can report programmatic/late text notifications. A callback
-- alone is not an edit: compare current fields and staged groups to the baseline.
function Mail:UpdateBookDirty()
    local book = self.book
    if not book or book.loading then return end
    local original = book.original or { name = "", notes = "", groups = {} }
    local dirty = false
    for _, field in ipairs({ "name", "notes" }) do
        local value = book[field]:GetText()
        if not Suite.IsReadable(value) or type(value) ~= "string" or value ~= original[field] then dirty = true end
    end
    for id, selected in pairs(book.groupChanges or {}) do
        if selected ~= (original.groups[id] == true) then dirty = true end
    end
    book.dirty = dirty or nil
end

function Mail:EditContact(entry)
    if InCombatLockdown() then return end
    local book = self.book
    book.loading = true
    if book.notesScroll and not InCombatLockdown() then book.notesScroll.offset = 0; book.notesScroll:SetVerticalScroll(0) end
    book.original = { name = entry and entry.name or "", notes = entry and entry.notes or "", groups = {} }
    book.entry, book.editRegion, book.editRuleset = entry, Region(), Ruleset()
    book.key, book.confirm = entry and not entry.roster and entry.key or nil, nil
    book.editVersion = (book.editVersion or 0) + 1
    book.groupReference, book.groupChanges = entry and ContactReference(entry), {}
    for _, field in ipairs({ "name", "notes" }) do
        local value = entry and entry[field]
        book[field]:SetText(value or "")
    end
    book.status:SetText(entry and (entry.roster and "Save to keep this guild member in your contacts."
        or not entry.ruleset and "Save assigns this contact to " .. (Ruleset() or "your current server type") .. "."
        or entry.incomplete and "Add this character's last name, then Save to use as a recipient."
        or entry.current and "This is your current character. Choose another contact to address mail."
        or "Edit this contact, then Save.") or "New contact. Enter a first and last name.")
    book.remove.label:SetText("Remove")
    book.remove:SetEnabled(entry ~= nil and not entry.current and not entry.roster)
    book.loading, book.dirty = nil, nil
    self:RefreshBookGroups()
    book.original.groups = Suite.Copy(book.groupChoices)
end

function Mail:SetContactRuleset(choice)
    local automatic, missing = AutomaticRuleset()
    local region, guid = Region(), UnitGUID and UnitGUID("player")
    if InCombatLockdown() or automatic or not missing or not region or not String(guid, 128) then return false end
    local chosen = RulesetFromServer(choice)
    if not chosen then return false end
    self:Database()
    local db = Suite.db.mailContacts
    db.characterRulesets = Record(db.characterRulesets) or {}
    db.characterRulesets[Key(region, nil, nil, guid)] = chosen
    self:RecordPlayer()
    self:ReadGuild()
    return true
end

local function AltSummary(contacts, region, guid)
    local counts, labels = {}, {}
    for key, entry in pairs(contacts) do
        if String(key, 200) and Record(entry) and String(entry.guid, 128) and entry.guid ~= guid
            and Suite.IsReadable(entry.region) and entry.region == region
            and key == Key(region, nil, nil, entry.guid) and Name(entry.name, true) then
            local label = RulesetFromServer(entry.ruleset) or SavedChoice(region, entry.guid)
            if label then counts[label] = (counts[label] or 0) + 1 end
        end
    end
    for _, label in ipairs(contactRulesets) do
        if counts[label] then labels[#labels + 1] = label .. " (" .. counts[label] .. ")" end
    end
    return #labels > 0 and "Saved alts in this region\n" .. table.concat(labels, " · ") .. "\n\n" or ""
end

function Mail:ChooseContactRuleset(inline)
    local book = self.book
    if InCombatLockdown() or not book then return end
    local pane = inline and book.content or book.preferences
    local button = inline and book.chooseServer or book.rulesetButton
    if not Shown(pane) or not Shown(button)
        or not Suite.Menus or type(Suite.Menus.CreateContextMenu) ~= "function" then return end
    if book.dirty then
        book.rulesetHint:SetText("Save or cancel the contact draft before changing server type.")
        return
    end
    local region, guid = Region(), UnitGUID and UnitGUID("player")
    if not region or not String(guid, 128) then return end
    local function Select(choice)
        if not Shown(pane) or not Shown(button) or book.dirty or Region() ~= region or (inline and Ruleset()) then return end
        local currentGUID = UnitGUID and UnitGUID("player")
        if not String(currentGUID, 128) or currentGUID ~= guid or not self:SetContactRuleset(choice) then return end
        book.offset, book.confirm = 0, nil
        self:EditContact()
        self:Refresh()
    end
    Suite.Menus.CreateContextMenu(button, function(_, root)
        for _, label in ipairs(contactRulesets) do
            root:CreateButton(label, function() Select(label) end)
        end
    end)
end

local function GuildStatus(guild)
    if guild.current then return "Current guild" end
    if not guild.updated or not date then return "Saved roster" end
    return "Last updated " .. date("%b %d, %H:%M", guild.updated)
end

local function ContactSkills(entry)
    local dashboard = Suite.CharacterDashboard
    local skills = dashboard:SavedPrimarySkills(entry.primarySkills, true)
    local inventory = Record(Suite.db.inventory)
    local characters = inventory and Record(inventory.characters)
    local character = characters and Record(characters[entry.guid])
    local profile = character and Number(character.region, 1, 1e6) and character.region == Region() and Record(character.profile)
    if profile and (not skills or Number(profile.professionsAt, 1, 1e12)
        and Number(entry.skillsAt, 1, 1e12) and profile.professionsAt > entry.skillsAt) then
        return dashboard:SavedPrimarySkills(profile.professions) or skills
    end
    return skills
end

local function HideContactTip(row)
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(row) then GameTooltip:Hide() end
end

local function ShowContactTip(row)
    local tip = GameTooltip
    if not row.entry or not tip or not tip.SetOwner or not tip.SetText or not tip.AddLine or not tip.Show then return end
    local entry = Record(Mail:Database()[row.entry.key])
    local alt = entry and String(entry.guid, 128)
    local skills = alt and ContactSkills(entry)
    if not alt and row.entry.guildSkills then
        local first, second = row.entry.guildSkills[1], row.entry.guildSkills[2]
        skills = { first or second }
        if first and second and first.name ~= second.name then skills[2] = second end
    end
    tip:SetOwner(row, "ANCHOR_RIGHT")
    tip:SetText(row.entry.name)
    tip:AddLine("Primary professions · Last recorded", unpack(colors.accent))
    if not skills then
        tip:AddLine(alt and "Not recorded" or "Unavailable for this player", unpack(colors.muted))
    elseif #skills == 0 then
        tip:AddLine("No primary professions", unpack(colors.muted))
    else
        for _, skill in ipairs(skills) do
            local rank = skill.rank and tostring(skill.rank) or "Rank unknown"
            if skill.maxRank then rank = rank .. " / " .. skill.maxRank end
            if tip.AddDoubleLine then tip:AddDoubleLine(skill.name, rank, 1, 1, 1, unpack(colors.accent))
            else tip:AddLine(skill.name .. "  " .. rank) end
        end
    end
    tip:Show()
end

function Mail:RefreshBook()
    if InCombatLockdown() or not self.book then return end
    local book = self.book
    local definitions = self:GroupDefinitions()
    local preferences = self:GroupSettings()
    local hideDetails = Suite.IsReadable(preferences.hideDetails) and preferences.hideDetails == true
    local ruleset = Ruleset()
    local automatic, missing = AutomaticRuleset()
    local canChoose = missing and not automatic and Region() ~= nil and String(UnitGUID and UnitGUID("player"), 128)
    book.subtitle:SetText("Your contacts and groups · " .. (ruleset or "Waiting for server type"))
    book.rulesetButton:SetEnabled(canChoose == true)
    book.rulesetButton.label:SetText(ruleset and "Server type: " .. ruleset
        or canChoose and "Choose server type" or "Waiting for server type")
    local needsType = not ruleset and canChoose
    local summary = needsType and AltSummary(self:Database(), Region(), UnitGUID("player")) or ""
    book.rulesetHint:SetText(automatic and "Contacts uses this character's server type for alts and guild members."
        or canChoose and (summary .. "Choose the server type shown at character selection. Your choice is saved for this character.")
        or "Waiting for WoW to identify this character and server.")
    book.details.label:SetText(hideDetails and "Contact row details: hidden" or "Contact row details: shown")
    for key, button in pairs(self.sortButtons) do
        button.label:SetText((key == "name" and "Name" or "Level") .. (self.sort == key and (self.ascending and " ^" or " v") or ""))
    end
    if book.filter then book.groupFilter, book.filter = self:GroupSettings().categoryAliases[book.filter], nil end
    if book.groupFilter and not definitions[book.groupFilter] then book.groupFilter = nil end
    local search = book.search:GetText()
    if not Suite.IsReadable(search) or type(search) ~= "string" then search = "" end
    local selectedGuild
    if ruleset and self.guildEntries and self.guilds and book.tab == "guild" and not book.unassigned and not book.groupFilter then
        for _, guild in ipairs(self.guilds) do
            if #self.guilds == 1 or guild.id == book.guildID then selectedGuild = guild; break end
        end
        if selectedGuild and (not selectedGuild.current or #self.guilds > 1) then
            book.subtitle:SetText(GuildStatus(selectedGuild) .. " · " .. ruleset)
        end
    end
    if not selectedGuild or #self.guilds == 1 then book.guildID = nil end
    local entries = book.unassigned and self:List(true, search, nil, true)
        or self:ContactList(book.groupFilter or book.tab or "all", search, nil, not (Suite.db.mailHelper and self.visit and Shown(SendMailFrame)), selectedGuild)
    if book.unassigned and book.groupFilter then
        local filtered = {}
        for _, entry in ipairs(entries) do if self:GroupMatches(book.groupFilter, entry, nil, definitions, {}) then filtered[#filtered + 1] = entry end end
        entries = filtered
    end
    book.limit = math.max(0, #entries - CONTACT_ROWS)
    book.offset = math.max(0, math.min(book.offset or 0, book.limit))
    local bar = book.scrollBar
    book.syncing = true
    bar:SetMinMaxValues(0, math.max(1, book.limit))
    bar:GetThumbTexture():SetSize(8, math.max(26, 341 * CONTACT_ROWS / math.max(#entries, CONTACT_ROWS)))
    bar:SetValue(book.offset)
    bar:SetShown(book.limit > 0)
    book.syncing = nil
    book.filterButton.label:SetText("All groups...")
    self.contactTab = book.groupFilter or book.tab or "all"
    local filterName = book.groupFilter and definitions[book.groupFilter].name or book.filter
    book.filterButton:SetBackdropBorderColor(unpack(filterName and colors.accent or colors.row))
    book.filterSummary:SetText(selectedGuild and selectedGuild.name or filterName or (book.unassigned and "Unassigned contacts" or ({ all = "All contacts", alts = "Account alts", guild = "Guild members" })[book.tab or "all"] or "All contacts"))
    self:RefreshBookGroups()
    book.recovery.label:SetText(book.unassigned and "Show current server contacts" or "Recover unassigned contacts")
    -- Dragging rebinds only the visible rows, without rebuilding or sorting the roster.
    local selected
    book.renderRows = function()
        local selectionVisible = false
        for index, row in ipairs(book.rows) do
            row.entry = entries[book.offset + index]
            if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(row) then
                if row.entry then ShowContactTip(row) else HideContactTip(row) end
            end
            row.region, row.ruleset = Region(), Ruleset()
            row:SetShown(row.entry ~= nil)
            if row.entry then
                local inset = Suite.Theme:ClassMark(row, row.entry.class, 9, -5, 16)
                row.label:ClearAllPoints(); row.label:SetPoint("TOPLEFT", 9 + inset, -5); row.label:SetWidth(228 - inset)
                row.label:SetText(row.entry.name)
                local classColor = RAID_CLASS_COLORS and row.entry.class and RAID_CLASS_COLORS[row.entry.class]
                if Suite.IsReadable(classColor) and type(classColor) == "table"
                    and Number(classColor.r, 0, 1) and Number(classColor.g, 0, 1) and Number(classColor.b, 0, 1) then
                    row.label:SetTextColor(classColor.r, classColor.g, classColor.b)
                else row.label:SetTextColor(unpack(colors.text)) end
                local detail = book.unassigned and "Server type unassigned"
                    or ({ alts = "Alt", guild = "Guild member", other = "Contact" })[row.entry.group] or "Contact"
                local memberships, reference = {}, ContactReference(row.entry)
                for id, group in pairs(definitions) do
                    if id:match("^custom:%d+$") and Suite.IsReadable(group.contacts) and type(group.contacts) == "table"
                        and Suite.IsReadable(group.contacts[reference]) and group.contacts[reference] == true then memberships[#memberships + 1] = group.name end
                end
                table.sort(memberships)
                if row.entry.level then detail = detail .. " · Level " .. row.entry.level end
                row.detail:SetShown(not hideDetails)
                row.detail:SetText(detail .. (#memberships > 0 and " · " .. table.concat(memberships, ", ") or ""))
                local active = book.entry and row.entry.key == book.entry.key
                if active then selectionVisible = true end
                Fill(row, active and Suite.Theme.active or colors.row)
            end
        end
        local range = book.limit > 0 and ("  ·  " .. (book.offset + 1) .. "–" .. (book.offset + CONTACT_ROWS) .. " shown") or ""
        book.count:SetText(#entries .. (#entries == 1 and " contact" or " contacts") .. range)
        local editState = "New contact"
        if book.dirty then editState = "Unsaved changes"
        elseif book.entry and not selected then editState = "Contact unavailable"
        elseif selected and not selectionVisible then editState = selected.roster and "Guild member · Outside this view" or "Saved contact · Outside this view"
        elseif selected then editState = selected.roster and "Guild roster · Save to keep this contact" or "Saved contact" end
        book.editState:SetText(editState)
    end
    self:RefreshDirectoryGroups()
    -- Selection must survive filters. The visible list is authoritative
    -- only when it already contains every eligible contact in this refresh.
    local selectable
    if not book.entry then
        selectable = {}
        if Suite.CountActivity then Suite.CountActivity("contactsNoSelection") end
    elseif search == "" and not book.groupFilter and (book.unassigned or
        (book.tab or "all") == "all" and not (Suite.db.mailHelper and self.visit and Shown(SendMailFrame))) then
        selectable = entries
        if Suite.CountActivity then Suite.CountActivity("contactsListHit") end
    else
        if Suite.CountActivity then Suite.CountActivity(search ~= "" and "contactsSearch" or
            book.groupFilter and "contactsGroup" or "contactsScope") end
        selectable = book.unassigned and self:List(true, "", nil, true) or self:ContactList("all", "", nil, true)
    end
    for _, entry in ipairs(selectable) do
        if book.entry and entry.key == book.entry.key then selected = entry; break end
    end
    local ready = selected and not selected.current and not selected.incomplete and not book.unassigned
        and not book.dirty and book.editRegion == Region() and book.editRuleset == Ruleset()
        and Suite.db.mailHelper and self.visit and Shown(MailFrame) and Shown(SendMailFrame) and not self.sendPending
    book.use:SetEnabled(ready == true)
    book.use.label:SetText(self.sendPending and "Sending..." or book.dirty and "Save changes to use recipient"
        or not selected and "Select a contact to address"
        or selected.current and "Current character cannot receive"
        or selected.incomplete and "Add last name before use"
        or book.unassigned and "Save to assign server type"
        or not Suite.db.mailHelper and "Enable Contacts with Send Mail"
        or (not self.visit or not Shown(SendMailFrame)) and "Open Send Mail to address" or "Use as recipient")
    book.renderRows()
    book.cancel:SetEnabled(book.editing == true or book.dirty == true)
    book.edit:SetShown(not book.editing and Suite.db.mailHelper and self.visit and Shown(SendMailFrame) or false)
    book.edit:SetEnabled(selected ~= nil and not book.dirty)
    book.saveRecipient:SetShown(Suite.db.mailHelper and self.visit and Shown(SendMailFrame) or false)
    book.saveRecipient:SetEnabled(Suite.db.mailHelper and self.visit and Shown(SendMailFrame) and not self.sendPending and not book.dirty or false)
    book.chooseServer:SetShown(needsType == true)
    book.chooseServer:SetEnabled(not book.dirty)
    book.empty:SetText(needsType and summary .. (book.dirty and "Cancel your draft to choose a server type."
            or "Choose this character's server type to see matching contacts.")
        or not ruleset and "Waiting for WoW to provide your server type."
        or search ~= "" and "No matching contacts. Try another name or note, or clear the search."
        or book.unassigned and "No unassigned contacts in this view."
        or book.groupFilter and "No contacts in this group. Choose another group or edit membership in Groups."
        or book.tab == "guild" and "No guild members to show. This list updates when WoW provides the guild roster."
        or book.tab == "alts" and "No alts to show. Log in to another character on this server to record it."
        or book.tab == "other" and "No other contacts to show. Choose All contacts or add a contact."
        or "No contacts to show. Enter a first and last name to add a contact.")
    book.empty:SetShown(#entries == 0)
end

-- The standalone book listens only while visible, independently of mailbox options.
function Mail:RefreshBookRoster()
    local book = self.book
    if not book or not Shown(book.frame) then return end
    if InCombatLockdown() then
        Suite.AfterCombat("mailBook", function() self:RefreshBookRoster() end)
        return
    end
    if book.timer or not C_Timer or not C_Timer.NewTimer then return end
    book.timer = C_Timer.NewTimer(0, function()
        book.timer = nil
        if not Shown(book.frame) then return end
        if InCombatLockdown() then self:RefreshBookRoster(); return end
        self:ReadGuild(); self:Refresh()
    end)
end

function Mail:PlaceBook(anchor)
    if InCombatLockdown() or not self.book then return end
    if anchor == self.book.frame or self.book.frame.suiteManualPosition or self.book.frame.suiteDragging then return end
    if not Suite.PlaceWindow(self.book.frame, anchor) then
        self.book.frame:ClearAllPoints(); self.book.frame:SetPoint("CENTER")
    end
end

function Mail:ToggleBook(anchor)
    if not InCombatLockdown() and self.book and Shown(self.book.frame) then
        self.book.frame:Hide()
        return
    end
    return self:OpenBook(anchor)
end

function Mail:OpenBook(anchor, tab, prepared)
    if InCombatLockdown() then Suite.Print("Open Contacts after combat."); return end
    local wasShown = self.book and Shown(self.book.frame)
    if not self.book then
        if Suite.CountActivity then Suite.CountActivity("mailCreateUI") end
        local window = CreateFrame("Frame", "WoWForeverSuiteContactBook", UIParent, "BackdropTemplate")
        local frame = CreateFrame("Frame", nil, window)
        local book = { frame = window, content = frame, rows = {}, offset = 0, tab = "all" }; self.book = book
        window:SetSize(DIRECTORY_WIDTH, BOOK_HEIGHT); window:SetPoint("CENTER"); window:SetFrameStrata("DIALOG")
        window:SetToplevel(true); window:SetClampedToScreen(true); window:EnableMouse(true); Suite.Theme:Panel(window)
        local header = Suite.WindowDragHeader(window, 64, 48)
        Suite.BindWindowDrag(window, header)
        frame:SetSize(DIRECTORY_WIDTH, 546); frame:SetPoint("TOPLEFT", 0, -104)
        local drawer = CreateFrame("Frame", nil, window)
        book.drawer = drawer
        drawer:SetSize(EDITOR_WIDTH + 9, 546); drawer:SetPoint("TOPLEFT", DIRECTORY_WIDTH - 9, -104); drawer:Hide()
        local divider = drawer:CreateTexture(nil, "ARTWORK")
        divider:SetColorTexture(0.41, 0.84, 0.75, 0.32)
        divider:SetSize(1, 504); divider:SetPoint("TOPLEFT", 0, -10)
        if UISpecialFrames then table.insert(UISpecialFrames, "WoWForeverSuiteContactBook") end
        local title = Text(header, 18, Suite.Theme.heading); title:SetPoint("TOPLEFT", 18, -18); title:SetText("Contacts")
        local subtitle = Text(header, 11, colors.muted); book.subtitle = subtitle; subtitle:SetWidth(DIRECTORY_WIDTH - 60); subtitle:SetPoint("TOPLEFT", 18, -44)
        subtitle:SetText("Your contacts and groups · " .. (Ruleset() or "Waiting for server type"))
        book.close = Suite.Theme:IconButton(window, "Close contacts", function()
            if InCombatLockdown() then return end
            self.dismissed = self.visit; window:Hide()
        end)
        book.close:SetSize(26, 24); book.close:SetPoint("TOPRIGHT", -12, -12)
        book.editorTabs = {}
        for index, id in ipairs({ "contacts", "groups", "preferences" }) do
            local button = Button(window, 128, ({ contacts = "Contacts", groups = "Groups", preferences = "Preferences" })[id], function() self:SelectEditorTab(id) end)
            button:SetPoint("TOPLEFT", 18 + (index - 1) * 138, -72); book.editorTabs[id] = button
        end
        local function Add(parent, label, x, y, width, callback)
            local button = Button(parent, width, label, callback); button:SetPoint("TOPLEFT", x, y); return button
        end
        local function Input(parent, label, x, y, width, limit)
            local caption = Text(parent, 11, colors.muted); caption:SetPoint("TOPLEFT", x, y); caption:SetText(label)
            local box = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
            box:SetSize(width, 30); box:SetPoint("TOPLEFT", x, y - 18); Suite.Theme:Field(box)
            box:SetAutoFocus(false); Suite.Theme:Font(box, 11)
            box:SetTextInsets(8, 8, 0, 0); box:SetMaxLetters(limit)
            box:SetScript("OnEscapePressed", function() box:ClearFocus(); self.dismissed = self.visit; window:Hide() end)
            box:SetScript("OnEnterPressed", function() box:ClearFocus() end)
            box:SetText(""); return box
        end
        local function Active() return not InCombatLockdown() and Shown(window) and Shown(frame) end
        local function ShowEditor(open)
            if not open then book.name:ClearFocus(); book.notes:ClearFocus() end
            book.editing = open
            LayoutBook(book, "contacts")
        end
        local function Select(entry)
            if not Active() then return end
            self:UpdateBookDirty()
            local addressing = Suite.db.mailHelper and self.visit and Shown(MailFrame) and Shown(SendMailFrame) and not book.unassigned
            if book.dirty then
                -- Address saved recipients without replacing an unrelated editor draft.
                if addressing then self:Choose(entry.key)
                else book.status:SetText("Save or Cancel your changes before selecting another contact.") end
                return
            end
            if not addressing then ShowEditor(true) end
            self:EditContact(entry); self:RefreshBook()
            if addressing then self:Choose(entry.key) end
        end
        book.navigation = PagedList(frame, 18, -76, SIDEBAR_WIDTH, 9, function(entry)
            if not Active() then return end
            if entry.expandable then book.guildOpen = true end
            self:SelectContactTab(entry.id, entry.guild)
        end)
        for _, row in ipairs(book.navigation.rows) do
            row.total = Text(row, 10, colors.muted)
            row.total:SetPoint("RIGHT", -6, 0); row.total:SetWidth(32); row.total:SetJustifyH("RIGHT")
            row.toggle = Button(row, 22, ">", function()
                if not Active() or not row.entry or not row.entry.expandable then return end
                book.guildOpen = not book.guildOpen
                if not book.guildOpen and book.guildID then self:SelectContactTab("guild")
                else self:RefreshDirectoryGroups() end
            end)
            row.toggle:SetPoint("LEFT", 4, 0)
            row:HookScript("OnEnter", function()
                local guild = row.entry and row.entry.guild
                if guild and GameTooltip and GameTooltip.SetOwner and GameTooltip.SetText and GameTooltip.Show then
                    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
                    GameTooltip:SetText(guild.name .. "\n" .. GuildStatus(guild))
                    GameTooltip:Show()
                end
            end)
            row:HookScript("OnLeave", function()
                if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(row) then GameTooltip:Hide() end
            end)
        end
        book.navigation.refresh = function() self:RefreshDirectoryGroups() end
        local groupsLabel = Text(frame, 12, colors.muted); groupsLabel:SetPoint("TOPLEFT", 18, -49); groupsLabel:SetText("Browse groups")
        book.filterButton = Add(frame, "All groups...", 18, -484, SIDEBAR_WIDTH, function() self:ChooseBookFilter() end)
        book.search = Input(frame, "Search names or notes", LIST_X, -10, 264, 240)
        book.search.placeholder = Text(book.search, 11, colors.muted); book.search.placeholder:SetPoint("LEFT", 8, 0); book.search.placeholder:SetText("Search contacts")
        book.search:SetScript("OnTextChanged", function()
            local text = book.search:GetText()
            self.query = Suite.IsReadable(text) and type(text) == "string" and text or ""
            book.offset = 0; self:RefreshBook()
        end)
        Suite.Theme:SearchHint(book.search, book.search.placeholder)
        book.filterSummary = Text(frame, 11, colors.accent); book.filterSummary:SetPoint("TOPLEFT", LIST_X, -68); book.filterSummary:SetWidth(264)
        book.sortButtons = {}; self.sortButtons = book.sortButtons
        for index, key in ipairs({ "name", "level" }) do
            self.sortButtons[key] = Add(frame, key == "name" and "Name" or "Level", LIST_X + (index - 1) * 192, -90, index == 1 and 184 or 72, function()
                if not Active() then return end
                if self.sort == key then self.ascending = not self.ascending else self.sort, self.ascending = key, key ~= "level" end
                local settings = self:GroupSettings(); settings.sort, settings.ascending = self.sort, self.ascending
                book.offset = 0; self:RefreshBook()
            end)
        end
        for index = 1, CONTACT_ROWS do
            local row = Button(frame, 264, "", function() end); book.rows[index] = row
            row:SetSize(248, 40); row:SetPoint("TOPLEFT", LIST_X, -126 - (index - 1) * 43)
            row.label:ClearAllPoints(); row.label:SetPoint("TOPLEFT", 9, -6); row.label:SetWidth(244); row.label:SetJustifyH("LEFT")
            row.name = row.label
            row.detail = Text(row, 11, colors.muted); row.detail:SetPoint("TOPLEFT", 9, -22); row.detail:SetSize(228, 16); row.detail:SetWordWrap(false)
            row:SetScript("OnClick", function() if row.entry and row.region == Region() and row.ruleset == Ruleset() then Select(row.entry) end end)
            row:HookScript("OnEnter", ShowContactTip)
            row:HookScript("OnLeave", HideContactTip)
            row:HookScript("OnHide", HideContactTip)
        end
        book.count = Text(frame, 11, colors.muted); book.count:SetPoint("TOPLEFT", LIST_X, -475)
        local bar = CreateFrame("Slider", nil, frame, "BackdropTemplate")
        book.scrollBar = bar
        bar:SetSize(12, 341); bar:SetPoint("TOPLEFT", LIST_X + 252, -126)
        bar:SetOrientation("VERTICAL"); bar:SetValueStep(1); bar:SetObeyStepOnDrag(true)
        Fill(bar, colors.row)
        bar:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
        bar:GetThumbTexture():SetVertexColor(unpack(colors.accent))
        bar:SetScript("OnValueChanged", function(_, value)
            if book.syncing or not Active() or not book.renderRows or not Number(value, 0, book.limit) then return end
            local offset = math.floor(value + 0.5)
            if offset ~= book.offset then book.offset = offset; book.renderRows() end
        end)
        local function Wheel(_, delta)
            if not Active() or not book.limit or not Number(delta, -1000, 1000) or delta == 0 then return end
            bar:SetValue(math.max(0, math.min(book.limit, book.offset + (delta > 0 and -1 or 1))))
        end
        book.wheelArea = CreateFrame("Frame", nil, frame)
        book.wheelArea:SetPoint("TOPLEFT", LIST_X, -126); book.wheelArea:SetSize(264, 341)
        book.wheelArea:EnableMouseWheel(true); book.wheelArea:SetScript("OnMouseWheel", Wheel)
        bar:EnableMouseWheel(true); bar:SetScript("OnMouseWheel", Wheel)
        for _, row in ipairs(book.rows) do
            row:EnableMouseWheel(true); row:SetScript("OnMouseWheel", Wheel)
        end
        book.empty = Text(frame, 11, colors.muted); book.empty:SetPoint("TOPLEFT", LIST_X + 12, -148); book.empty:SetSize(240, 90); book.empty:SetWordWrap(true)
        book.chooseServer = Add(frame, "Choose server type", LIST_X + 12, -246, 240, function() self:ChooseContactRuleset(true) end)
        book.editState = Text(drawer, 12, colors.accent); book.editState:SetPoint("TOPLEFT", 9, -12); book.editState:SetWidth(278)
        book.name = Input(drawer, "First and last name", 9, -46, 278, 77)
        book.groupsChoose = Add(drawer, "Groups: Choose...", 9, -118, 278, function() self:ChooseContactGroups() end)
        local notesLabel = Text(drawer, 11, colors.muted); notesLabel:SetPoint("TOPLEFT", 9, -166); notesLabel:SetText("Notes")
        -- Keep the backdrop separate: multiline EditBoxes auto-size to their text.
        book.notesPanel = CreateFrame("Frame", nil, drawer, "BackdropTemplate")
        book.notesPanel:SetPoint("TOPLEFT", 9, -184); book.notesPanel:SetSize(278, 100); Suite.Theme:Field(book.notesPanel)
        book.notesScroll = CreateFrame("ScrollFrame", nil, book.notesPanel)
        book.notesScroll:SetPoint("TOPLEFT", 8, -8); book.notesScroll:SetSize(262, 84)
        book.notes = CreateFrame("EditBox", nil, book.notesScroll)
        book.notes:SetMultiLine(true); book.notes:SetSize(262, 84)
        Suite.Theme:Font(book.notes, 12); book.notes:SetJustifyH("LEFT"); book.notes:SetJustifyV("TOP")
        book.notes:SetAutoFocus(false); book.notes:SetMaxLetters(240); book.notes:SetTextInsets(0, 0, 0, 0)
        book.notesScroll:SetScrollChild(book.notes)
        local function ScrollNotes(offset)
            if InCombatLockdown() or not Number(offset, -100000, 100000) then return end
            local range = math.max(0, book.notes:GetHeight() - book.notesScroll:GetHeight())
            book.notesScroll.offset = math.max(0, math.min(range, offset))
            book.notesScroll:SetVerticalScroll(book.notesScroll.offset)
        end
        local function WheelNotes(_, delta)
            if Number(delta, -100, 100) then ScrollNotes((book.notesScroll.offset or 0) - delta * 24) end
        end
        for _, surface in ipairs({ book.notesPanel, book.notesScroll, book.notes }) do
            surface:EnableMouseWheel(true); surface:SetScript("OnMouseWheel", WheelNotes)
        end
        book.notesPanel:EnableMouse(true); book.notesScroll:EnableMouse(true)
        book.notesPanel:SetScript("OnMouseDown", function() book.notes:SetFocus() end)
        book.notesScroll:SetScript("OnMouseDown", function() book.notes:SetFocus() end)
        book.notes:SetScript("OnCursorChanged", function(_, _, y, _, height)
            if not Number(y, -100000, 100000) or not Number(height, 0, 1000) then return end
            local top, offset = -y, book.notesScroll.offset or 0
            if top < offset then ScrollNotes(top)
            elseif top + height > offset + 84 then ScrollNotes(top + height - 84) end
        end)
        book.notes:SetScript("OnSizeChanged", function() ScrollNotes(book.notesScroll.offset or 0) end)
        book.notes:SetScript("OnEscapePressed", function() book.notes:ClearFocus(); self.dismissed = self.visit; window:Hide() end)
        -- No OnEnterPressed override: Enter inserts a newline in this field.
        book.use = Add(drawer, "Use as recipient", 9, -298, 278, function()
            if not Active() or book.dirty or book.unassigned or book.editRegion ~= Region() or book.editRuleset ~= Ruleset() or not book.entry then return end
            local entry = book.entry
            if entry.incomplete or entry.current then return end
            self:Choose(entry.key)
        end)
        book.status = Text(drawer, 11, colors.muted); book.status:SetPoint("TOPLEFT", 9, -340); book.status:SetSize(278, 68); book.status:SetWordWrap(true)
        book.save = Add(drawer, "Save", 9, -424, 86, function()
            if not Active() then return end
            if book.editRegion ~= Region() or book.editRuleset ~= Ruleset() then book.status:SetText("Character context changed. Cancel and select the contact again."); return end
            local key, message = self:SaveContact(book.key, book.name:GetText(), "", book.notes:GetText(), book.groupChanges)
            if key then
                local entry
                for _, value in ipairs(self:ContactList("all", "", nil, true)) do if value.key == key then entry = value; break end end
                book.unassigned = false
                self:EditContact(entry); ShowEditor(false); self:RefreshBook()
            end
            self:SetNotice(message)
        end)
        book.cancel = Add(drawer, "Cancel", 103, -424, 86, function()
            if not Active() then return end
            local entry
            local selectable = book.unassigned and self:List(true, "", nil, true) or self:ContactList("all", "", nil, true)
            for _, value in ipairs(selectable) do if book.entry and value.key == book.entry.key then entry = value; break end end
            self:EditContact(entry); ShowEditor(false); self:RefreshBook()
        end)
        book.remove = Add(drawer, "Remove", 197, -424, 90, function()
            if not Active() or not book.key or book.editRegion ~= Region() or book.editRuleset ~= Ruleset() then return end
            if book.confirm ~= book.key then book.confirm = book.key; book.remove.label:SetText("Confirm"); book.status:SetText("Delete this saved contact? Group memberships will also be removed.")
            elseif self:DeleteContact(book.key) then self:EditContact(); ShowEditor(false); self:RefreshBook(); self:SetNotice("Contact removed.") end
        end)
        Suite.Theme:StyleAction(book.save, "primary")
        Suite.Theme:StyleAction(book.remove, "danger")
        book.new = Add(frame, "New contact", 18, -10, SIDEBAR_WIDTH, function()
            if not Active() then return end
            if book.dirty then book.status:SetText("Save or Cancel your changes first."); return end
            ShowEditor(true)
            self:EditContact()
            book.name:SetFocus()
            if book.groupFilter and book.groupFilter:match("^custom:%d+$") then book.groupChanges[book.groupFilter] = true end
            self:UpdateBookDirty()
            self:RefreshBook()
        end)
        Suite.Theme:StyleAction(book.new, "primary")
        book.edit = Add(frame, "Edit contact", LIST_X, -502, 120, function()
            if not Active() or not book.entry or book.dirty then return end
            ShowEditor(true); self:RefreshBook()
        end)
        book.saveRecipient = Add(frame, "Save current To", LIST_X + 128, -502, 136, function()
            if not Active() then return end
            if book.dirty then book.status:SetText("Save or Cancel your changes first."); return end
            self:SaveRecipient()
        end)
        -- A multiline input may grow beyond its viewport; footer actions keep
        -- their own input above the edit child's full extent.
        for _, button in ipairs({ book.use, book.save, book.cancel, book.remove, book.new, book.saveRecipient }) do
            button:SetFrameLevel(book.notes:GetFrameLevel() + 1)
        end
        for _, field in ipairs({ "name", "notes" }) do
            book[field]:SetScript("OnTextChanged", function()
                if book.loading then return end
                self:UpdateBookDirty(); book.confirm = nil; book.remove.label:SetText("Remove"); self:RefreshBook()
            end)
        end
        local preferences = CreateFrame("Frame", nil, window); book.preferences = preferences
        preferences:SetSize(DIRECTORY_WIDTH, 546); preferences:SetPoint("TOPLEFT", 0, -104); preferences:Hide()
        local hint = Text(preferences, 12, colors.muted); hint:SetPoint("TOPLEFT", 18, -18); hint:SetSize(DIRECTORY_WIDTH - 36, 60); hint:SetWordWrap(true)
        hint:SetText("Choose what appears in contact rows. Sorting is remembered. Show, hide and reorder sidebar groups on the Groups tab; All contacts always remains available.")
        book.details = Add(preferences, "", 18, -96, 300, function()
            if InCombatLockdown() or not Shown(preferences) then return end
            local settings = self:GroupSettings(); settings.hideDetails = not (Suite.IsReadable(settings.hideDetails) and settings.hideDetails == true); self:RefreshBook()
        end)
        book.recovery = Add(preferences, "Recover unassigned contacts", 18, -152, 300, function()
            if InCombatLockdown() then return end
            if book.dirty then book.status:SetText("Save or Cancel your changes before recovering contacts."); return end
            book.unassigned = not book.unassigned; book.filter, book.groupFilter, book.offset = nil, nil, 0
            book.search:SetText(""); self:EditContact(); self:SelectEditorTab("contacts")
        end)
        local recoveryHint = Text(preferences, 11, colors.muted); recoveryHint:SetPoint("TOPLEFT", 18, -198); recoveryHint:SetSize(DIRECTORY_WIDTH - 36, 64); recoveryHint:SetWordWrap(true)
        recoveryHint:SetText("Older contacts with no server type stay separate. Review and Save each one to assign it to the current server type. Contacts on other known server types remain separate automatically.")
        book.rulesetButton = Add(preferences, "", 18, -268, 300, function() self:ChooseContactRuleset() end)
        book.rulesetHint = Text(preferences, 11, colors.muted)
        book.rulesetHint:SetPoint("TOPLEFT", 18, -306); book.rulesetHint:SetSize(DIRECTORY_WIDTH - 36, 60); book.rulesetHint:SetWordWrap(true)
        book.events = CreateFrame("Frame"); book.events:SetScript("OnEvent", function()
            -- The active Send Mail listener handles these same events.
            if self.active and Suite.db.mailHelper and Shown(MailFrame) and Shown(SendMailFrame)
                and book.mailbox and not self.dismissed then
                if Suite.CountActivity then Suite.CountActivity("mailRosterMerged") end
                return
            end
            self:RefreshBookRoster()
        end)
        window:SetScript("OnHide", function()
            if book.mailbox and Suite.db.mailHelper and self.visit and Shown(MailFrame) and Shown(SendMailFrame)
                and not InCombatLockdown() and not self.choosingRecipient then self.dismissed = true end
            book.events:UnregisterAllEvents()
            if book.timer then book.timer:Cancel(); book.timer = nil end
            Suite.pending.mailBook = nil
            book.renderRows = nil
            if not self.visit then self.guildEntries, self.guilds = nil, nil end
            for _, field in ipairs({ "search", "name", "notes" }) do book[field]:ClearFocus() end
            book.confirm = nil; book.remove.label:SetText("Remove")
            if self.groupEditor then self.groupEditor.name:ClearFocus(); self.groupEditor.search:ClearFocus(); self.groupEditor.confirm = nil; self.groupEditor.frame:Hide() end
        end)
        self.frame, self.search, self.rows = window, book.search, book.rows
        self.count, self.empty, self.notice = book.count, book.empty, book.status
        local settings = self:GroupSettings()
        self.sort = String(settings.sort, 16) and settings.sort == "level" and "level" or "name"
        self.ascending = not (Suite.IsReadable(settings.ascending) and settings.ascending == false)
        self:EditContact()
    end
    local book = self.book
    self.frame, self.search, self.rows, self.sortButtons = book.frame, book.search, book.rows, book.sortButtons
    self.count, self.empty, self.notice = book.count, book.empty, book.status
    if not wasShown then
        book.editing = book.dirty == true
        LayoutBook(book, tab or "contacts")
        book.mailbox = anchor == MailFrame and Shown(MailFrame) or nil
        self:PlaceBook(anchor)
    end
    self.dismissed = nil
    book.frame:Show(); book.frame:Raise()
    if tab ~= "groups" or self.groupEditor then self:SelectEditorTab(tab or "contacts", true) else book.content:Hide() end
    for _, event in ipairs({ "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "CLUB_ADDED", "CLUB_REMOVED",
        "CLUB_STREAMS_LOADED", "CLUB_MEMBERS_UPDATED", "CLUB_MEMBER_ADDED", "CLUB_MEMBER_REMOVED",
        "CLUB_MEMBER_UPDATED", "PLAYER_ENTERING_WORLD", "GAME_RULES_CHANGED" }) do book.events:RegisterEvent(event) end
    pcall(book.events.RegisterEvent, book.events, "GUILD_TRADESKILL_UPDATE")
    if not self.visit and C_GuildInfo and type(C_GuildInfo.GuildRoster) == "function" then pcall(C_GuildInfo.GuildRoster) end
    -- BeginVisit already discovered recipients and will refresh once the book is shown.
    if not prepared then self:SeedRecordedCharacters(); self:ReadGuild(); self:RefreshBook() end
end
