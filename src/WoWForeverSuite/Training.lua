local _, Suite = ...
local Training = { page = 1, offset = 0 }
Suite.Training = Training
table.insert(Suite.modules, Training)
local function Read(v, kind) return Suite.IsReadable(v) and type(v) == kind end
local function Number(v) return Read(v, "number") and v == v and v >= 0 and v < math.huge end
local function Integer(v, maximum) return Number(v) and v % 1 == 0 and v <= maximum end
local function Text(v) return Read(v, "string") and #v > 0 and #v <= 240 and not v:find("[%c|]") end
local function Texture(value)
    if Integer(value, 2147483647) and value > 0 then return value end
    if Text(value) and value:lower():match("^interface[\\/]icons[\\/][%w_%-%.]+$")
        and not value:find("..", 1, true) then return value end
end
local function FactionTag(value)
    if Read(value, "string") and (value == "Alliance" or value == "Horde") then return value end
end
local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and Suite.IsReadable(value) then return value end
end
local function Money(v)
    if not Number(v) then return "--" end
    return string.format("%dg %ds %dc", math.floor(v / 10000), math.floor(v / 100) % 100, math.floor(v) % 100)
end
local function Label(parent, size, x, y, width)
    local font = parent:CreateFontString(nil, "OVERLAY")
    Suite.Theme:Font(font, size, size >= 13); font:SetTextColor(0.88, 0.91, 0.93)
    font:SetPoint("TOPLEFT", x, y); font:SetSize(width, size + 4); font:SetJustifyH("LEFT"); font:SetJustifyV("TOP")
    return font
end
local function Button(parent, text, x, y, width, callback)
    local button = Suite.Theme:ActionButton(parent, text, width, 26, callback)
    button:SetPoint("TOPLEFT", x, y)

    return button
end
function Training:Enabled() return Suite.db and Suite.db.trainingPlanner == true end
function Training:InitializeCharacter(value)
    local db = { position = {}, weapons = {}, allLevels = true, wishlist = {} }
    if Read(value, "table") then
        if Read(value.wishlist, "table") then
            local count = 0
            for id, pinned in pairs(value.wishlist) do
                if count < 200 and Integer(id, 2147483647) and id > 0 and Read(pinned, "boolean") and pinned then
                    db.wishlist[id] = true; count = count + 1
                end
            end
        end
        if Read(value.allLevels, "boolean") then db.allLevels = value.allLevels end
        if Read(value.position, "table") and Read(value.position.x, "number") and Read(value.position.y, "number")
            and math.abs(value.position.x) <= 0.5 and math.abs(value.position.y) <= 0.5 then
            db.position = { x = value.position.x, y = value.position.y }
        end
        local snapshot = self:Validate(value.snapshot)
        if snapshot and snapshot.kind == "class" then db.snapshot = snapshot
        elseif snapshot and snapshot.kind == "weapons" then db.weapons[1] = snapshot
        else db.legacy = snapshot end
        db.legacy = db.legacy or self:Validate(value.legacy)
        if Read(value.weapons, "table") and Integer(#value.weapons, 32) then
            for _, saved in ipairs(value.weapons) do
                local weapon = self:Validate(saved)
                if weapon and weapon.kind == "weapons" and #db.weapons < 32 then db.weapons[#db.weapons + 1] = weapon end
            end
        end
    end
    self.db = db
    self.allLevels = db.allLevels
    return db
end
function Training:TogglePin(row)
    if InCombatLockdown() or not self.db or not row or not Integer(row.spellID, 2147483647) or row.spellID == 0 then return end
    self.db.wishlist = self.db.wishlist or {}
    if not self.db.wishlist[row.spellID] then
        local count = 0; for _ in pairs(self.db.wishlist) do count = count + 1 end
        if count >= 200 then Suite.Print("Your training wishlist holds up to 200 ranks."); return end
    end
    self.db.wishlist[row.spellID] = not self.db.wishlist[row.spellID] or nil
    self:Refresh()
end
function Training:Wishlist(snapshot)
    local rows, total, unknown, learned = {}, 0, 0, 0
    for _, row in ipairs(snapshot and snapshot.rows or {}) do
        if row.spellID and self.db and self.db.wishlist and self.db.wishlist[row.spellID] then
            rows[#rows + 1] = row
            if row.state == "used" then learned = learned + 1
            elseif Number(row.cost) then total = total + row.cost
            else unknown = unknown + 1 end
        end
    end
    return rows, total, unknown, learned
end
function Training:Validate(value)
    if not Read(value, "table") or not Read(value.rows, "table") then return end
    local count = #value.rows
    if not Integer(count, 200) then return end
    local result = { rows = {}, partial = Read(value.partial, "boolean") and value.partial or false }
    if Read(value.kind, "string") and (value.kind == "class" or value.kind == "weapons") then result.kind = value.kind end
    if Text(value.trainer) then result.trainer = value.trainer end
    if Text(value.place) then result.place = value.place end
    result.faction = FactionTag(value.faction)
    if Number(value.at) then result.at = value.at end
    if Integer(value.level, 1000) and value.level > 0 then result.level = value.level end
    for index = 1, count do
        local row = value.rows[index]
        if not Read(row, "table") or not Text(row.name) or not Read(row.state, "string")
            or row.state ~= "available" and row.state ~= "unavailable" and not (result.kind == "weapons" and row.state == "used") then return end
        local entry = { name = row.name, state = row.state }
        entry.icon = Texture(row.icon)
        if Text(row.rank) then entry.rank = row.rank end
        if Integer(row.level, 1000) then entry.level = row.level end
        if Read(row.otherReady, "boolean") then entry.otherReady = row.otherReady end
        if Number(row.cost) then entry.cost = row.cost elseif row.state ~= "used" then result.partial = true end
        result.rows[#result.rows + 1] = entry
    end
    return result
end
-- These native getters describe non-level prerequisites, not purchase affordability.
-- Unknown data stays unknown; only explicit readable failures suppress a level projection.
function Training:OtherRequirements(index)
    if type(GetTrainerServiceSkillReq) ~= "function" or type(GetTrainerServiceNumAbilityReq) ~= "function"
        or type(GetTrainerServiceAbilityReq) ~= "function" then return end
    local ok, skill, _, ready = pcall(GetTrainerServiceSkillReq, index)
    if not ok or not Suite.IsReadable(skill) then return end
    if skill ~= nil then
        if not Read(skill, "string") or not Read(ready, "boolean") then return end
        if not ready then return false end
    end
    local count = Call(GetTrainerServiceNumAbilityReq, index)
    if not Integer(count, 32) then return end
    for requirement = 1, count do
        local success, ability, met = pcall(GetTrainerServiceAbilityReq, index, requirement)
        if not success or not Text(ability) or not Read(met, "boolean") then return end
        if not met then return false end
    end
    return true
end
function Training:CurrentLevel()
    local current = Call(UnitLevel, "player")
    if not Integer(current, 1000) or current == 0 then current = nil end
    if self.level and (not current or self.level > current) then return self.level end
    return current
end
function Training:WeaponNames()
    local names, complete = {}, true
    for _, skill in ipairs(Suite.WeaponTraining.skills) do
        local name = Call(C_Spell and C_Spell.GetSpellName, skill[1])
        if Text(name) then names[name] = skill[1] else complete = false end
    end
    return names, complete
end
function Training:PlayerFaction()
    return FactionTag(Call(UnitFactionGroup, "player"))
end
function Training:WeaponFaction(snapshot)
    local faction = FactionTag(snapshot.faction)
    if faction then return faction end
    -- Older visit records may predate the faction field; only known master names establish it.
    if Text(snapshot.trainer) then
        for _, trainer in ipairs(Suite.WeaponTraining.trainers) do
            if trainer.name == snapshot.trainer then return trainer.faction end
        end
    end
end
function Training:WeaponLocation(snapshot)
    if not Read(snapshot, "table") then return end
    if Text(snapshot.trainer) then
        local faction = self:WeaponFaction(snapshot)
        for _, trainer in ipairs(Suite.WeaponTraining.trainers) do
            if trainer.name == snapshot.trainer and trainer.faction == faction then return trainer.place end
        end
    end
    if Text(snapshot.place) then return snapshot.place end
end
function Training:ReadOffers(allowEmpty)
    if InCombatLockdown() then self.pending = true; return nil, "Paused in combat; showing saved offerings." end
    if type(GetNumTrainerServices) ~= "function" or type(GetTrainerServiceInfo) ~= "function"
        or type(GetTrainerServiceCost) ~= "function" then return nil, "Trainer information is unavailable." end
    local types = Enum and Enum.TrainerType
    local trainerType = Call(C_Trainer and C_Trainer.GetTrainerType)
    if not Read(types, "table") or not Number(trainerType) or not Number(types.General) or not Number(types.Pet) then
        return nil, "Trainer type is unavailable; saved offerings retained."
    end
    if trainerType == types.Pet then return nil, "Pet training uses points; class training retained." end
    if trainerType ~= types.General then return nil, "This is not a class or weapon trainer; class training retained." end
    local count = Call(GetNumTrainerServices)
    if not Integer(count, 1000) then return nil, "Trainer offerings are unavailable; saved list retained." end
    if count == 0 and not allowEmpty then return nil, "Waiting for trainer offerings." end
    local weaponNames, namesReady = self:WeaponNames()
    local snapshot = { rows = {}, trainer = Call(UnitName, "npc"), at = Call(GetServerTime), level = self:CurrentLevel() }
    local weapon, other, uncertain = false, false, false
    for index = 1, count do
        if #snapshot.rows == 200 then snapshot.partial = true; uncertain = true; break end
        local ok, name, state, texture, level, rank = pcall(GetTrainerServiceInfo, index)
        if ok and Read(state, "string") and state == "header" then
            -- Headers do not establish trainer identity.
        elseif not ok or not Text(name) or not Read(state, "string") then snapshot.partial = true; uncertain = true
        elseif state == "available" or state == "unavailable" or state == "used" then
            if weaponNames[name] then weapon = true else other = true end
            local cost = Call(GetTrainerServiceCost, index)
            local otherReady
            if state ~= "used" then otherReady = self:OtherRequirements(index) end
            snapshot.rows[#snapshot.rows + 1] = { name = name, state = state, icon = Texture(texture),
                rank = Text(rank) and rank or nil, level = Integer(level, 1000) and level or nil,
                cost = Number(cost) and cost or nil, otherReady = otherReady }
            if not Number(cost) and state ~= "used" then snapshot.partial = true end
        else snapshot.partial = true; uncertain = true end
    end
    if uncertain or weapon and other then return nil, "Trainer skills could not be separated; saved class training retained." end
    if weapon and not other then snapshot.kind = "weapons"
    elseif other and namesReady then snapshot.kind = "class"
    elseif count == 0 and self.fresh then snapshot.kind = self.visitKind end
    if not snapshot.kind then return nil, "Waiting for readable trainer skills; saved class training retained." end
    if snapshot.kind == "class" then
        local rows = {}; for _, row in ipairs(snapshot.rows) do if row.state ~= "used" then rows[#rows + 1] = row end end
        snapshot.rows = rows
    else
        if not Text(snapshot.trainer) then return nil, "Weapon trainer name unavailable; saved locations retained." end
        snapshot.faction = self:WeaponFaction(snapshot) or self:PlayerFaction()
        local zone, subzone = Call(GetRealZoneText), Call(GetSubZoneText)
        if Text(zone) then snapshot.place = zone end
        if Text(subzone) and subzone ~= zone then snapshot.place = snapshot.place and snapshot.place .. " · " .. subzone or subzone end
        if not Text(snapshot.place) then snapshot.place = nil end
    end
    return self:Validate(snapshot)
end
function Training:SaveWeapons(snapshot)
    local records = self.db.weapons
    for index, saved in ipairs(records) do
        if saved.trainer == snapshot.trainer and saved.place == snapshot.place
            and self:WeaponFaction(saved) == self:WeaponFaction(snapshot) then records[index] = snapshot; return index end
    end
    if #records == 32 then table.remove(records, 1) end
    records[#records + 1] = snapshot
    return #records
end
function Training:WeaponGroups()
    return Suite.TrainingCatalog:WeaponGroups(self, self.recordedCosts)
end
function Training:SearchQuery()
    local query = self.frame and self.frame.search:GetText()
    return Read(query, "string") and query:match("^%s*(.-)%s*$"):lower() or ""
end
function Training:UpdateSearchHint()
    local frame = self.frame
    if not frame or not frame.searchHint then return end
    local text = frame.search:GetText()
    -- Cosmetic input feedback must run even when combat pauses list navigation.
    frame.searchHint:SetShown(Suite.IsReadable(text) and (text == nil or text == "") and not frame.searchFocused)
end
function Training:Search()
    -- Weapons navigate trainer pages; Class narrows ranks while retaining page references.
    self:UpdateSearchHint()
    if InCombatLockdown() then return end
    local frame = self.frame
    if not frame or not frame:IsShown() then return end
    local query = self:SearchQuery()
    frame.search:SetTextColor(0.88, 0.91, 0.93)
    if self.view ~= "weapons" then
        self.page, self.offset, self.groupTitle = 1, 0, nil
        self:Refresh()
        return
    end
    if query == "" then return end
    local best
    for page, group in ipairs(self:WeaponGroups()) do
        for index, row in ipairs(group.rows) do
            if Text(row.name) then
                local name = row.name:lower()
                local position = name:find(query, 1, true)
                local score
                if position then
                    score = name == query and 0 or 2
                    -- Prefer a word prefix (bow -> Bows) over an embedded match (Crossbows).
                    while position do
                        if position == 1 or name:sub(position - 1, position - 1):match("[%s%p]") then
                            score = math.min(score, 1); break
                        end
                        position = name:find(query, position + 1, true)
                    end
                end
                if score and (not best or score < best.score) then
                    best = { score = score, page = page, group = group, index = index }
                end
            end
        end
    end
    if best then
        self.page, self.groupTitle = best.page, best.group.title
        self.offset = math.min(best.index - 1, math.max(0, #best.group.rows - 6))
        self:Refresh()
        return
    end
    frame.search:SetTextColor(1, 0.65, 0.4)
end
function Training:SelectView(view)
    if not Read(view, "string") or view ~= "class" and view ~= "weapons" then return end
    self.levelWork, Suite.pending.trainingLevelUp = nil, nil
    local work = {}; self.viewWork = work
    Suite.AfterCombat("trainingView", function()
        if self.viewWork ~= work then return end
        self.viewWork = nil
        self.view, self.page, self.offset, self.groupTitle = view, 1, 0, nil
        self.levelNotice = nil
        if self.frame then self.frame.search:ClearFocus(); self.frame.search:SetText("") end
        self:Refresh()
    end)
end
function Training:Groups(snapshot, level, project)
    if snapshot and snapshot.catalog then return Suite.TrainingCatalog:Groups(snapshot, level, self.allLevels ~= false) end
    local groups, byLevel, levels = { { title = "Available now", rows = {} } }, {}, {}
    local other = { title = "Other requirements", rows = {} }
    for _, row in ipairs(snapshot and snapshot.rows or {}) do
        local group
        local unlocked = project and Number(level) and row.level and row.level <= level and row.otherReady ~= false
            and ((snapshot.level and row.level > snapshot.level) or (not snapshot.level and row.level == self.levelNotice))
        if row.state == "available" or unlocked then
            group = groups[1]
            if row.state ~= "available" then
                row = Suite.Copy(row); row.projected = true
            end
        elseif Number(level) and row.level and row.level > level then
            group = byLevel[row.level]
            if not group then
                group = { title = "Level " .. row.level, rows = {} }; byLevel[row.level] = group; levels[#levels + 1] = row.level
            end
        else group = other end
        group.rows[#group.rows + 1] = row
    end
    table.sort(levels)
    for _, required in ipairs(levels) do groups[#groups + 1] = byLevel[required] end
    if #other.rows > 0 then groups[#groups + 1] = other end
    return groups
end
function Training:FilterClassGroups(groups, snapshot)
    local query = self:SearchQuery()
    if query == "" then self.frame.search:SetTextColor(0.88, 0.91, 0.93); return groups end
    local filtered = {}
    for page, group in ipairs(groups) do
        local result = { title = group.title, rows = {} }
        for index, row in ipairs(group.rows) do
            if Text(row.name) and row.name:lower():find(query, 1, true) then
                local match = Suite.Copy(row)
                match.searchPage = snapshot and snapshot.catalog and self.allLevels ~= false and math.ceil(index / 6) or page
                result.rows[#result.rows + 1] = match
            end
        end
        if #result.rows > 0 then filtered[#filtered + 1] = result end
    end
    if #filtered == 0 then
        self.frame.search:SetTextColor(1, 0.65, 0.4)
        return { { title = "Search results", rows = {} } }
    end
    self.frame.search:SetTextColor(0.88, 0.91, 0.93)
    return filtered
end
function Training:Budget(rows, money, partial)
    local total, covered, offers = 0, 0, 0
    for _, row in ipairs(rows) do
        if row.state ~= "used" then
            offers = offers + 1
            if Number(row.cost) then
                total = total + row.cost
                if Number(money) and row.cost <= money then covered = covered + 1 end
            else partial = true end
        end
    end
    return total, covered, partial == true, offers
end
function Training:CancelWork()
    self.work = nil
    if self.timer then self.timer:Cancel(); self.timer = nil end
end
function Training:Queue(allowEmpty)
    if not self:Enabled() or not self.live then return end
    if InCombatLockdown() then self.pending = true; return end
    if self.work then
        self.work.allowEmpty = self.work.allowEmpty or allowEmpty
        if Suite.CountActivity then Suite.CountActivity("trainingCaptureMerged") end
        return
    end
    if not C_Timer or type(C_Timer.NewTimer) ~= "function" then self:Capture(allowEmpty); return end
    local work = { allowEmpty = allowEmpty }; self.work = work
    self.timer = C_Timer.NewTimer(self.fresh and 0.2 or 0.1, function()
        if self.work ~= work then return end
        self.work, self.timer = nil, nil
        if self:Enabled() and self.live then self:Capture(work.allowEmpty) end
    end)
end
function Training:Capture(allowEmpty)
    if not self:Enabled() or not self.live then return end
    local snapshot, message = self:ReadOffers(allowEmpty)
    self.message = message
    if snapshot then
        self.visitKind, self.fresh, self.pending = snapshot.kind, true, nil
        local weaponPage
        if snapshot.kind == "class" then self.db.snapshot = snapshot else weaponPage = self:SaveWeapons(snapshot) end
        if self.autoPending and Suite.db.trainingAuto and #snapshot.rows > 0 then
            if snapshot.kind == "weapons" then
                weaponPage = nil
                for index, group in ipairs(self:WeaponGroups()) do
                    if group.snapshot.trainer == snapshot.trainer and group.snapshot.faction == snapshot.faction then weaponPage = index; break end
                end
            end
            if snapshot.kind == "class" or weaponPage then
                self.autoPending = nil; self.view, self.page = snapshot.kind, weaponPage or 1
                if Suite.CountActivity then Suite.CountActivity("trainingAutoMerged") end
                return self:Open()
            end
        end
    end
    self:Refresh()
end
function Training:CancelIcons()
    Suite.pending.trainingIcons, self.iconWork, self.classIconNames = nil, nil, nil
    if self.iconTimer then self.iconTimer:Cancel(); self.iconTimer = nil end
end
function Training:QueueIcons()
    if not C_Timer or type(C_Timer.NewTimer) ~= "function" then return end
    Suite.AfterCombat("trainingIcons", function()
        if not self.frame or not self.frame:IsShown() or self.iconTimer then return end
        local work = {}; self.iconWork = work
        self.iconTimer = C_Timer.NewTimer(0.08, function()
            if self.iconWork ~= work then return end
            self.iconWork, self.iconTimer = nil, nil
            if self.frame:IsShown() then
                if InCombatLockdown() then self:QueueIcons()
                elseif self.live and self.work then
                    if Suite.CountActivity then Suite.CountActivity("trainingIconFold") end
                else self:Refresh() end
            end
        end)
    end)
end
function Training:ClassIcon(row)
    local icon = Texture(row.icon)
    if icon then return icon end
    if row.spellID then return self:WeaponIcon(row.spellID) end
    -- Older snapshots have no captured texture; public name lookup is cosmetic only.
    if Text(row.name) then
        icon = Texture(Call(C_Spell and C_Spell.GetSpellTexture, row.name))
        if not icon and self.classIconNames then self.classIconNames[row.name] = true end
    end
    return icon or 134400
end
function Training:WeaponIcon(id)
    if not Integer(id, 2147483647) or id == 0 then return end
    local icon = Call(C_Spell and C_Spell.GetSpellTexture, id)
    if Integer(icon, 2147483647) and icon > 0 then return icon end
    -- Only visible catalog rows request icons; retain one request per public spell ID.
    self.iconLoads = self.iconLoads or {}
    if not self.iconLoads[id] and C_Spell and type(C_Spell.RequestLoadSpellData) == "function"
        and C_Timer and type(C_Timer.NewTimer) == "function" then
        self.iconLoads[id] = true -- Mark before the native call, which can complete synchronously.
        pcall(C_Spell.RequestLoadSpellData, id)
    end
    return 134400
end
function Training:LayoutHeader(compact)
    local frame = self.frame
    local shift = compact and 36 or 0
    local function Anchor(widget, x, y)
        widget:ClearAllPoints(); widget:SetPoint("TOPLEFT", x, y)
    end
    frame.compactHeader = compact
    frame.context:SetShown(not compact)
    Anchor(frame.group, 14, compact and -80 or -140)
    frame.group:SetWidth(compact and 472 or 330)
    Anchor(frame.status, 14, compact and -103 or -101)
    frame.status:SetHeight(compact and 18 or 34)
    frame.status:SetTextColor(unpack(Suite.Theme.secondary))
    for index, row in ipairs(frame.rows) do Anchor(row, 14, -166 + shift - (index - 1) * 38) end
    -- The outer window and footer stay fixed across Class and Weapons views.
    Anchor(frame.empty, 14, -181 + shift)
end
local function HideOffering(row)
    if GameTooltip and Call(GameTooltip.IsOwned, GameTooltip, row) == true then
        Call(GameTooltip.Hide, GameTooltip)
    end
end
local function ShowOffering(row)
    local data = row.data
    if not data or InCombatLockdown() or not GameTooltip or type(GameTooltip.SetOwner) ~= "function"
        or type(GameTooltip.AddLine) ~= "function" or type(GameTooltip.Show) ~= "function" then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(data.name .. (data.rank and " · " .. data.rank or ""), 0.42, 0.94, 0.85, true)
    if row.stateText then
        if data.weaponID or data.state == "used" then
            GameTooltip:AddLine(row.stateText, 0.8, 0.87, 0.92, true)
        elseif data.state == "available" and not data.projected then
            GameTooltip:AddLine(row.stateText, 0.65, 0.91, 0.75, true)
        else
            GameTooltip:AddLine(row.stateText, 1, 0.69, 0.43, true)
        end
    end
    if Number(data.cost) then
        GameTooltip:AddLine((data.priceLabel or "Trainer price") .. ": " .. Money(data.cost), 1, 0.83, 0.48, true)
    else
        GameTooltip:AddLine("Price unknown", 1, 0.69, 0.43)
    end
    if data.baseCost and (data.cost ~= data.baseCost or data.priceLabel ~= "Base price") then
        GameTooltip:AddLine("Base cost: " .. Money(data.baseCost), 1, 0.89, 0.68)
    end
    if data.level then GameTooltip:AddLine("Required level: " .. data.level, 0.53, 0.81, 1) end
    for _, text in ipairs(Suite.TrainingCatalog:Details(data)) do GameTooltip:AddLine(text, 0.84, 0.74, 1, true) end
    GameTooltip:AddLine("Catalog prices exclude discounts. Confirm current availability at the trainer.", 0.76, 0.81, 0.86, true)
    GameTooltip:Show()
end
function Training:Refresh()
    local frame = self.frame
    if not frame or not frame:IsShown() then return end
    self.view = self.view == "weapons" and "weapons" or "class"
    if self.iconTimer and not InCombatLockdown() then
        self.iconTimer:Cancel()
        self.iconTimer, self.iconWork = nil, nil
        if Suite.CountActivity then Suite.CountActivity("trainingIconFold") end
    end
    if Suite.CountActivity then Suite.CountActivity("trainingVisibleRefresh") end
    local level = self:CurrentLevel()
    local snapshot = Suite.TrainingCatalog:Snapshot(self.db and self.db.snapshot, level, self.recordedCosts)
    local currentVisit = self.live and self.fresh and self.visitKind == "class"
    local groups = self.view == "weapons" and self:WeaponGroups() or self:Groups(snapshot, level, not currentVisit)
    local wishes, wishCost, wishUnknown, wishLearned = self:Wishlist(snapshot)
    if self.wishlistOnly and self.view ~= "weapons" then groups = { { title = "Pinned training", rows = wishes } } end
    if self.view ~= "weapons" then groups = self:FilterClassGroups(groups, snapshot) end
    self.page = math.max(1, math.min(self.page, #groups))
    local group = groups[self.page]
    if self.view == "weapons" then
        snapshot = group.snapshot
        currentVisit = self.live and self.fresh and self.visitKind == "weapons" and not snapshot.reference
            and snapshot.trainer == Call(UnitName, "npc")
    end
    local reference = snapshot and snapshot.reference == true or false
    local weapons = self.view == "weapons"
    local allLevels = not weapons and ((snapshot and snapshot.catalog and self.allLevels ~= false) or self.wishlistOnly)
    self.catalogPaging = allLevels
    frame.levels:SetShown(not weapons and not self.wishlistOnly)
    frame.wishlist:SetShown(not weapons)
    frame.wishlist.label:SetText(self.wishlistOnly and "Show all training" or "Wishlist (" .. #wishes .. ")")
    frame.search:Show()
    frame.searchHint:SetText(weapons and "Search weapons" or "Search spells")
    self:UpdateSearchHint()
    frame.levels.label:SetText(allLevels and "By level" or "All levels")
    frame.prices.label:SetText(self.recordedCosts and "Costs: Recorded" or "Costs: Base")
    local compact = weapons and not (snapshot and snapshot.unavailable == true)
    if frame.compactHeader ~= compact then
        if InCombatLockdown() then
            Suite.AfterCombat("trainingHeader", function() if frame:IsShown() then self:Refresh() end end)
            return
        end
        Suite.pending.trainingHeader = nil
        self:LayoutHeader(compact)
    end
    if not InCombatLockdown() then
        for view, tab in pairs({ class = frame.classTab, weapons = frame.weaponsTab }) do
            Suite.Theme:StyleAction(tab, nil, view == self.view)
        end
    end
    Suite.Theme:StyleAction(frame.prices, "filter", self.recordedCosts)
    Suite.Theme:StyleAction(frame.wishlist, "primary", self.wishlistOnly)
    if self.groupTitle ~= group.title then self.offset = 0; self.groupTitle = group.title end
    self.offset = math.max(0, math.min(self.offset, math.max(0, allLevels and math.floor(math.max(0, #group.rows - 1) / 6) * 6 or #group.rows - 6)))
    local stamp = snapshot and snapshot.at and Call(date, "%m/%d %H:%M", snapshot.at)
    frame.context:SetText(snapshot and snapshot.catalog and "Built-in catalog · Levels 1–60" or compact and "" or (self.levelNotice and "Level " .. self.levelNotice .. " · " or "") .. (snapshot and snapshot.unavailable and "Faction unavailable" or currentVisit and "Current visit" or "Saved offerings") .. " · " .. (snapshot and snapshot.trainer or "No trainer recorded") .. (Text(stamp) and " · " .. stamp or ""))
    local message = not self.levelNotice and (not self.visitKind or self.visitKind == self.view) and self.message
    local place = compact and self:WeaponLocation(snapshot)
    local city, location
    if place then
        city, location = place:match("^(.-) · (.+)$")
        if not city then city = place end
    end
    frame.status:SetText(snapshot and snapshot.unavailable and "Your faction is unavailable. Weapon trainers appear once it is known."
        or compact and (location and location:gsub(", ", " - ") or "Location unavailable")
        or snapshot and snapshot.catalog and "Base costs exclude discounts. Trainer visits add recorded prices and offerings."
        or message or (snapshot and (currentVisit and "Only visible class trainer offerings are included."
        or "Saved class training: confirm skills, requirements and prices at a trainer.") or "Visit your class trainer with recording enabled to refresh this list."))
    frame.group:SetText(compact and ("|cff68d5bf" .. group.title .. "|r"
        .. (city and " |cff8ca6b3-|r |cffe6b866" .. city .. "|r" or "")) or group.title)
    if weapons then frame.group:SetTextColor(0.88, 0.91, 0.93)
    else frame.group:SetTextColor(0.41, 0.84, 0.75) end
    frame.pageText:SetText(self.page .. " / " .. #groups)
    frame.empty:SetText(#group.rows == 0 and (not weapons and self.wishlistOnly and #wishes == 0
        and "No pins yet. Choose Show all training, then Pin a spell."
        or not weapons and self:SearchQuery() ~= "" and "No matching spells."
        or not weapons and self.page == 1 and groups[2] and ("Nothing ready to review. Choose Next for " .. groups[2].title .. ".")
        or "No offerings in this group.") or "")
    local weaponNames = weapons and not reference and self:WeaponNames()
    if not InCombatLockdown() then self.classIconNames = not weapons and {} or nil end
    for index, widget in ipairs(frame.rows) do
        local row = group.rows[index + self.offset]
        widget.pin:SetShown(not weapons and row ~= nil and row.spellID ~= nil)
        widget.pin:SetEnabled(not InCombatLockdown())
        local pinned = row and row.spellID and self.db.wishlist and self.db.wishlist[row.spellID]
        Suite.Theme:StyleAction(widget.pin, "primary", pinned)
        widget.pin.label:SetText(pinned and "Unpin" or "Pin")
        widget:SetShown(row ~= nil)
        if not InCombatLockdown() then
            local icon
            if row then
                if weapons then icon = self:WeaponIcon(row.weaponID or (weaponNames and weaponNames[row.name]))
                else icon = self:ClassIcon(row) end
            end
            widget.icon:SetTexture(icon); widget.icon:SetShown(icon ~= nil)
        end
        widget.data, widget.stateText = row, nil
        if row then
            local state
            widget.name:SetText(row.name .. (row.rank and " · " .. row.rank or ""))
            if weapons then
                widget.name:SetTextColor(0.88, 0.91, 0.93); widget.state:SetTextColor(unpack(Suite.Theme.secondary))
                state = row.state == "used" and "Already trained" or row.state == "reference" and "Level " .. row.level .. " · Base price" or row.state == "available" and "Available" or "Requirements apply"
            else
                widget.name:SetTextColor(0.96, 0.98, 1)
                local level = row.level and row.level > 0 and "|cff68d5bfLevel " .. row.level .. "|r"
                state = row.projected and "Level met · confirm at trainer" or row.state == "available" and "Available" or "Requirements apply"
                if row.projected and level then state = level .. " met · confirm at trainer"
                elseif level then state = level .. " · " .. state end
                if row.state == "available" and not row.projected then widget.state:SetTextColor(0.65, 0.91, 0.75)
                else widget.state:SetTextColor(0.9, 0.72, 0.4) end
            end
            if row.catalog then
                state = row.state == "used" and "Trained" or row.requirement or row.state == "available" and "Level met" or row.level and snapshot.level and row.level > snapshot.level and "Upcoming" or "Confirm requirements"
                state = (row.level and "L" .. row.level .. " · " or "") .. state
                -- Keep the source page visible beside longer requirements. The tooltip always labels the price.
                if not row.searchPage then state = state .. " · " .. (row.priceLabel or "Base price") end
            elseif weapons and row.weaponID then
                state = "L" .. row.level .. " · " .. Suite.TrainingCatalog:WeaponState(row.weaponID)
            end
            if row.searchPage then state = state .. " · From page " .. row.searchPage end
            widget.stateText = state
            widget.state:SetText(state)
            widget.cost:SetText(Money(row.cost))
            widget.cost:SetTextColor(1, 0.83, 0.48)
            -- Scrolling can replace an offering without firing another OnEnter.
            if GameTooltip and Call(GameTooltip.IsOwned, GameTooltip, widget) == true then
                if InCombatLockdown() then HideOffering(widget) else ShowOffering(widget) end
            end
        end
    end
    local money = Call(GetMoney)
    local total, covered, partial, offerCount = self:Budget(group.rows, money, snapshot and snapshot.partial)
    local totalLabel = partial and "Known total: " or "Group total: "
    if snapshot and snapshot.catalog then totalLabel = partial and "Known group cost: " or "Group cost: " end
    if weapons and not currentVisit then totalLabel = partial and "Known saved total: " or "Saved total: " end
    frame.total:SetText(reference and (self.recordedCosts and "Recorded prices where available; otherwise base" or "Reference base prices") or totalLabel .. Money(total))
    local sufficient = Number(money) and not partial and money >= total
    frame.total:SetTextColor(sufficient and 0.41 or 1, sufficient and 0.84 or 0.65, sufficient and 0.75 or 0.4)
    local budget
    if not Number(money) then budget = "Gold unavailable"
    elseif partial and total > money then budget = "Short by at least " .. Money(total - money)
    elseif partial then budget = "Some prices unknown"
    elseif offerCount == 0 then budget = "No purchases needed"
    elseif sufficient then budget = "Affordable at listed prices"
    else budget = "Savings gap: " .. Money(total - money) end
    frame.funds:SetText(reference and "Your class and known skills determine what can be trained."
        or Number(money) and "Your gold: " .. Money(money) .. " · " .. budget or budget)
    frame.covered:SetText(snapshot and snapshot.catalog and "Reference catalog; talents, skills and trainer availability apply." or reference and "Wands, Unarmed and Defense are automatic. Dual Wield is class training." or Number(money) and string.format("Gold covers %d/%d offers individually", covered, offerCount) or "Gold coverage unavailable")
    if not weapons and #wishes > 0 then
        frame.covered:SetText("Wishlist estimate: " .. Money(wishCost) .. " · " .. wishLearned .. " trained"
            .. (wishUnknown > 0 and " · " .. wishUnknown .. " prices unknown" or " · excludes trained skills"))
    end
    frame.range:SetText(#group.rows > 6 and string.format("%d–%d of %d · Scroll", self.offset + 1, math.min(self.offset + 6, #group.rows), #group.rows) or "")
    if allLevels then
        frame.pageText:SetText(math.floor(self.offset / 6) + 1 .. " / " .. math.max(1, math.ceil(#group.rows / 6)))
        frame.previous:SetEnabled(self.offset > 0); frame.next:SetEnabled(self.offset + 6 < #group.rows)
    else frame.previous:SetEnabled(self.page > 1); frame.next:SetEnabled(self.page < #groups) end
end
function Training:StopDrag(save)
    if not self.moving then return end
    if InCombatLockdown() then self.cancelMove = true; return end
    self.frame:StopMovingOrSizing(); self.moving = nil
    if save and not self.cancelMove then
        self.contextPlaced = nil
        local x, y = self.frame:GetCenter(); local ux, uy = UIParent:GetCenter()
        local w, h = UIParent:GetWidth(), UIParent:GetHeight()
        if Number(x) and Number(y) and Number(ux) and Number(uy) and Number(w) and Number(h) and w > 0 and h > 0 then
            self.db.position = { x = math.max(-0.5, math.min(0.5, (x - ux) / w)), y = math.max(-0.5, math.min(0.5, (y - uy) / h)) }
        end
    end
    self.cancelMove = nil; self:Place()
end
function Training:TrainerFrame()
    local trainer = ClassTrainerFrame
    if not Suite.IsReadable(trainer) or not trainer then return end
    if trainer.IsForbidden and Call(trainer.IsForbidden, trainer) ~= false then return end
    local visible = trainer.IsVisible or trainer.IsShown
    if Call(visible, trainer) == true then return trainer end
end
-- The modern spellbook announces its own visibility, including tab switches.
-- Observe that public callback without replacing native scripts or loading the panel.
local SPELLBOOK_SHOW = "PlayerSpellsFrame.SpellBookFrame.Show"
local SPELLBOOK_HIDE = "PlayerSpellsFrame.SpellBookFrame.Hide"
function Training:SpellbookFrame()
    local parent = _G.PlayerSpellsFrame
    if not Read(parent, "table") then return end
    if parent.IsForbidden and Call(parent.IsForbidden, parent) ~= false then return end
    local book = parent.SpellBookFrame
    if not Read(book, "table") then return end
    if book.IsForbidden and Call(book.IsForbidden, book) ~= false then return end
    if Call(book.IsVisible, book) == true then return parent end
end
function Training:EndSpellbook()
    self.spellbookVisit, Suite.pending.trainingSpellbook = nil, nil
    local owned = self.spellbookOwner
    self.spellbookOwner = nil
    if owned and self.frame then self.frame:Hide(); self:Place() end
end
function Training:SpellbookShown()
    if not self:Enabled() or not Suite.db.trainingSpellbook then return end
    local parent = self:SpellbookFrame()
    if not parent or self.spellbookVisit then return end
    local visit = {}; self.spellbookVisit = visit
    Suite.AfterCombat("trainingSpellbook", function()
        if self.spellbookVisit ~= visit or not self:Enabled() or not Suite.db.trainingSpellbook
            or self:SpellbookFrame() ~= parent then return end
        -- A manually opened planner keeps its selected view and independent lifetime.
        if self.frame and self.frame:IsShown() then return end
        self:Open(nil, visit)
    end)
end
function Training:SyncSpellbook()
    local registry = EventRegistry
    local wanted = self:Enabled() and Suite.db.trainingSpellbook and Read(registry, "table")
        and type(registry.RegisterCallback) == "function" and type(registry.UnregisterCallback) == "function"
    if wanted and self.spellbookRegistry == registry then return end
    if self.spellbookRegistry then
        self.spellbookRegistry:UnregisterCallback(SPELLBOOK_SHOW, self)
        self.spellbookRegistry:UnregisterCallback(SPELLBOOK_HIDE, self)
        self.spellbookRegistry = nil
    end
    self:EndSpellbook()
    if not wanted then return end
    self.spellbookRegistry = registry
    registry:RegisterCallback(SPELLBOOK_SHOW, self.SpellbookShown, self)
    registry:RegisterCallback(SPELLBOOK_HIDE, self.EndSpellbook, self)
    self:SpellbookShown()
end
function Training:CompanionFrame()
    return self:TrainerFrame() or (self.spellbookOwner and self:SpellbookFrame())
end
function Training:Place()
    if not self.frame or self.moving then return end
    if InCombatLockdown() then
        Suite.AfterCombat("trainingPlace", function() self:Place() end)
        return
    end
    Suite.pending.trainingPlace = nil
    local trainer = self:CompanionFrame()
    if trainer then
        local side = "RIGHT"
        local right, left = Call(trainer.GetRight, trainer), Call(trainer.GetLeft, trainer)
        local trainerScale, uiScale = Call(trainer.GetEffectiveScale, trainer), Call(UIParent.GetEffectiveScale, UIParent)
        local width, screen = Call(self.frame.GetWidth, self.frame), Call(UIParent.GetWidth, UIParent)
        if Number(right) and Number(left) and Number(trainerScale) and trainerScale > 0
            and Number(uiScale) and uiScale > 0 and Number(width) and Number(screen) then
            local ratio = trainerScale / uiScale
            if right * ratio + 8 + width > screen and left * ratio - 8 - width >= 0 then side = "LEFT" end
        end
        self.frame:ClearAllPoints()
        if side == "LEFT" then self.frame:SetPoint("TOPRIGHT", trainer, "TOPLEFT", -8, 0)
        else self.frame:SetPoint("TOPLEFT", trainer, "TOPRIGHT", 8, 0) end
        return
    end
    if self.contextPlaced then return end
    local p = self.db.position
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    if not Number(width) or not Number(height) or width <= 0 or height <= 0 then return end
    self.frame:ClearAllPoints(); self.frame:SetPoint("CENTER", UIParent, "CENTER", (p.x or 0.18) * width, (p.y or 0) * height)
end
function Training:Build(staged)
    if self.frame then return true end
    if InCombatLockdown() then return end
    if not self.building then
        self:BuildHeader()
        if staged then return end
    end
    local frame = self.building
    if not frame.rows then
        self:BuildRows(frame)
        if staged then return end
    end
    self:BuildFooter(frame)
    self.frame, self.building = frame, nil
    self:Place()
    return true
end

function Training:BuildHeader()
    local frame = CreateFrame("Frame", "WoWForeverSuiteTraining", UIParent, "BackdropTemplate")
    self.building = frame
    frame:Hide()
    frame:SetSize(500, 528); frame:SetFrameStrata("DIALOG"); frame:SetClampedToScreen(true); frame:SetMovable(true); frame:EnableMouse(true); Suite.Theme:Panel(frame)
    -- Keep the window family together on native focus, with an opaque content plate.
    frame:SetToplevel(true)
    if UISpecialFrames then table.insert(UISpecialFrames, "WoWForeverSuiteTraining") end
    local header = CreateFrame("Frame", nil, frame); header:SetPoint("TOPLEFT"); header:SetPoint("TOPRIGHT", -42, 0); header:SetHeight(36)
    header:EnableMouse(true); header:RegisterForDrag("LeftButton")
    local title = Label(header, 17, 14, -10, 390)
    title:SetTextColor(unpack(Suite.Theme.heading)); title:SetText("Training Planner")
    header:SetScript("OnDragStart", function()
        if not InCombatLockdown() and not self:CompanionFrame() then self.moving = true; frame:StartMoving() end
    end)
    header:SetScript("OnDragStop", function() self:StopDrag(true) end)
    frame.header = header
    frame.close = Suite.Theme:IconButton(frame, "Close Training Planner", function() self.autoPending = nil; frame:Hide() end)
    frame.close:SetSize(28, 26); frame.close:SetPoint("TOPLEFT", 460, -6)
    frame:SetScript("OnShow", function() frame:RegisterEvent("SPELL_DATA_LOAD_RESULT"); frame:RegisterEvent("SPELLS_CHANGED") end)
    frame:SetScript("OnEvent", function(_, event, id, success)
        if event == "SPELLS_CHANGED" then self:QueueIcons(); return end
        if event ~= "SPELL_DATA_LOAD_RESULT" or not Integer(id, 2147483647) or id == 0
            or not Read(success, "boolean") or not success then return end
        if self.iconLoads and self.iconLoads[id] == true then
            self.iconLoads[id] = "done"
            self:QueueIcons()
        elseif self.classIconNames then
            local name = Call(C_Spell and C_Spell.GetSpellName, id)
            if Text(name) and self.classIconNames[name] then self:QueueIcons() end
        end
    end)
    frame:SetScript("OnHide", function()
        frame:UnregisterAllEvents(); self:CancelIcons(); Suite.pending.trainingHeader = nil
        -- The planner can hide briefly during spellbook setup. Only EndSpellbook
        -- or a new Open call changes which window owns this visit.
        self.autoPending = nil; self:StopDrag(false)
    end)
    frame.classTab = Button(frame, "Class", 14, -42, 58, function() self:SelectView("class") end)
    frame.weaponsTab = Button(frame, "Weapons", 78, -42, 80, function() self:SelectView("weapons") end)
    frame.compactHeader = false
    frame.context = Label(frame, 14, 14, -80, 472); frame.context:SetWordWrap(false)
    frame.context:SetTextColor(unpack(Suite.Theme.heading))
    frame.status = Label(frame, 12, 14, -101, 472); frame.status:SetHeight(34); frame.status:SetWordWrap(true)
    frame.group = Label(frame, 15, 14, -140, 330)
    frame.wishlist = Button(frame, "Wishlist (0)", 350, -136, 136, function()
        if InCombatLockdown() then return end
        self.wishlistOnly = not self.wishlistOnly
        self.page, self.offset, self.groupTitle = 1, 0, nil; self:Refresh()
    end)
    frame.prices = Button(frame, "Costs: Base", 164, -42, 126, function()
        self.recordedCosts = not self.recordedCosts; self:Refresh()
    end)
    frame.search = CreateFrame("EditBox", nil, frame, "BackdropTemplate"); Suite.Theme:Field(frame.search)
    frame.search:SetSize(190, 26); frame.search:SetPoint("TOPLEFT", 296, -42)
    Suite.Theme:Font(frame.search, 12)
    frame.search:SetTextInsets(8, 28, 0, 0); frame.search:SetAutoFocus(false); frame.search:SetMaxLetters(80)
    frame.search:SetJustifyV("MIDDLE")
    frame.searchHint = Label(frame.search, 11, 8, 0, 154); frame.searchHint:SetText("Search weapons")
    frame.searchHint:SetHeight(26); frame.searchHint:SetJustifyV("MIDDLE")
    frame.searchHint:SetTextColor(unpack(Suite.Theme.secondary))
    frame.searchClear = Suite.Theme:IconButton(frame.search, "Clear search", function()
        if InCombatLockdown() then return end
        frame.search:SetText("")
    end)
    frame.searchClear:SetSize(20, 20); frame.searchClear:ClearAllPoints(); frame.searchClear:SetPoint("RIGHT", -3, 0)
    frame.search:SetScript("OnTextChanged", function() self:Search() end)
    frame.search:SetScript("OnEditFocusGained", function() frame.searchFocused = true; self:UpdateSearchHint() end)
    frame.search:SetScript("OnEditFocusLost", function() frame.searchFocused = nil; self:UpdateSearchHint() end)
    frame.search:SetScript("OnEnterPressed", function(box) self:Search(); box:ClearFocus() end)
    frame.search:SetScript("OnEscapePressed", function(box) box:ClearFocus() end)
    frame.search:SetScript("OnHide", function(box) box:ClearFocus(); frame.searchFocused = nil; self:UpdateSearchHint() end)
    frame.search:SetText("")
end

function Training:BuildRows(frame)
    frame.rows = {}
    for index = 1, 6 do
        local row = CreateFrame("Frame", nil, frame); row:SetSize(472, 37); row:SetPoint("TOPLEFT", 14, -166 - (index - 1) * 38)
        row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(30, 30); row.icon:SetPoint("TOPLEFT", 0, -2); row.icon:Hide()
        row.name = Label(row, 13, 36, 0, 270); row.name:SetWordWrap(false)
        row.state = Label(row, 11, 36, -17, 270); row.state:SetWordWrap(false); row.state:SetTextColor(unpack(Suite.Theme.secondary))
        row.cost = Label(row, 13, 376, 0, 94); row.cost:SetJustifyH("RIGHT"); row.cost:SetWordWrap(false)
        row.pin = Button(row, "Pin", 312, -1, 58, function() self:TogglePin(row.data) end)
        row:EnableMouse(true)
        row:SetScript("OnEnter", ShowOffering)
        row:SetScript("OnLeave", HideOffering)
        row:SetScript("OnHide", HideOffering)
        frame.rows[index] = row
    end
end

function Training:BuildFooter(frame)
    frame.empty = Label(frame, 12, 14, -181, 470)
    local divider = frame:CreateTexture(nil, "BACKGROUND")
    divider:SetPoint("TOPLEFT", 14, -394); divider:SetSize(472, 1); divider:SetColorTexture(0.28, 0.43, 0.51, 1)
    frame.total = Label(frame, 15, 14, -399, 472)
    frame.funds = Label(frame, 13, 14, -422, 472)
    frame.covered = Label(frame, 12, 14, -442, 472)
    frame.covered:SetTextColor(unpack(Suite.Theme.secondary))
    frame.range = Label(frame, 11, 14, -461, 260)
    frame.previous = Button(frame, "Previous", 14, -487, 92, function() if self.catalogPaging then self.offset = math.max(0, self.offset - 6) else self.page = self.page - 1 end; self:Refresh() end)
    frame.next = Button(frame, "Next", 114, -487, 92, function() if self.catalogPaging then self.offset = self.offset + 6 else self.page = self.page + 1 end; self:Refresh() end)
    frame.pageText = Label(frame, 12, 225, -494, 75)
    frame.levels = Button(frame, "By level", 300, -487, 80, function()
        self.allLevels = self.allLevels == false
        self.db.allLevels = self.allLevels
        self.page, self.offset, self.groupTitle = 1, 0, nil; self:Refresh()
    end)
    Suite.Theme:StyleAction(frame.levels, "filter")
    frame.settings = Button(frame, "Settings", 388, -487, 98, function() Suite.GUI:TogglePage("training", self.frame) end)
    frame.wheelArea = Suite.Theme:PageWheel(frame, frame.rows, frame.previous, frame.next, frame.next)
    frame:SetScript("OnMouseWheel", frame.wheelArea:GetScript("OnMouseWheel"))
    Suite.Theme:RouteWheel(frame, frame:GetScript("OnMouseWheel"))
end

function Training:CancelLevelBuild()
    if self.levelTimer then self.levelTimer:Cancel(); self.levelTimer = nil end
    self.levelWork, Suite.pending.trainingLevelUp = nil, nil
end

function Training:Open(levelNotice, spellbookVisit, owner)
    if not spellbookVisit then
        self.spellbookVisit, self.spellbookOwner, Suite.pending.trainingSpellbook = nil, nil, nil
    end
    if not Integer(levelNotice, 1000) or levelNotice == 0 then
        levelNotice = nil
        self:CancelLevelBuild()
    end
    Suite.AfterCombat("trainingOpen", function()
        if not self.db then self:InitializeCharacter(nil) end
        if not self:Build() then return end
        self.spellbookOwner = spellbookVisit
        self.levelNotice = levelNotice
        if levelNotice or spellbookVisit then self.view, self.page, self.offset, self.groupTitle = "class", 1, 0, nil end
        self.contextPlaced = Suite.PlaceWindow(self.frame, owner) or nil
        if not self.contextPlaced then self:Place() end
        self.frame:Show(); self.frame:Raise(); self:Refresh()
    end)
end
function Training:LevelUp(level)
    if not Integer(level, 1000) or level == 0 then return end
    self.level = level -- PLAYER_LEVEL_UP can precede UnitLevel reflecting the new level.
    if not Suite.db.trainingLevelUp then return end
    self.viewWork, self.autoPending, Suite.pending.trainingView = nil, nil, nil
    Suite.pending.trainingOpen = nil -- The latest level notice replaces an older queued manual view.
    self:CancelLevelBuild()
    local notice = {}; self.levelWork = notice
    local function Continue()
        if self.levelWork ~= notice or not self:Enabled() or not Suite.db.trainingLevelUp then return end
        -- A direct open can finish the hidden frame at any point. Each
        -- automatic stage checks the current notice and combat state again.
        if not self.frame and C_Timer and type(C_Timer.NewTimer) == "function" then
            if not self:Build(true) then
                if Suite.CountActivity then Suite.CountActivity("trainingBuildYield") end
                self.levelTimer = C_Timer.NewTimer(0.01, function()
                    if self.levelWork ~= notice then return end
                    self.levelTimer = nil
                    Suite.AfterCombat("trainingLevelUp", Continue)
                end)
                return
            end
        end
        self.levelWork = nil
        self:Open(level)
        if self.live then self:Queue(false) end
    end
    Suite.AfterCombat("trainingLevelUp", Continue)
end
function Training:OnEvent(event, value)
    if not self:Enabled() then return end
    if event == "ADDON_LOADED" then self:SyncSpellbook()
    elseif event == "PLAYER_LEVEL_UP" then self:LevelUp(value)
    elseif event == "TRAINER_SHOW" then
        self:EndSpellbook()
        self:CancelWork()
        self.live, self.fresh, self.autoPending, self.pending = true, false, true, nil
        self.message, self.levelNotice, self.visitKind = nil, nil, nil
        self.page, self.offset = 1, 0
        if self.moving then self.cancelMove = true; self:StopDrag(false) end
        self:Place(); self:Queue(false)
    elseif event == "TRAINER_CLOSED" or event == "PLAYER_ENTERING_WORLD" then
        self:CancelWork()
        self.live, self.fresh, self.autoPending, self.pending = nil, nil, nil, nil
        self.message, self.levelNotice, self.visitKind = nil, nil, nil
        if event == "PLAYER_ENTERING_WORLD" then
            self:EndSpellbook()
            -- Resolve static spell text before the first level notification.
            if Suite.db.trainingLevelUp and C_Timer and type(C_Timer.NewTimer) == "function" and not self.warmTimer then
                self.warmTimer = C_Timer.NewTimer(3, function()
                    self.warmTimer = nil
                    if InCombatLockdown() or not self:Enabled() or not Suite.db.trainingLevelUp then return end
                    local catalog = Suite.TrainingCatalog
                    local token = catalog:Class()
                    if token then catalog:Descriptors(token) end
                end)
            end
            self:CancelLevelBuild()
            self.level, self.levelWork, self.viewWork = nil, nil, nil
            Suite.pending.trainingLevelUp, Suite.pending.trainingView = nil, nil
        end
        if self.frame then self.frame:Hide(); self:Place() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        self:CancelWork()
        if self.moving then self.cancelMove = true end
        if self.live then self.pending = true end
    elseif event == "PLAYER_REGEN_ENABLED" then
        self:StopDrag(false); self:Place()
        if self.pending and self.live then self:Queue(false) end
    elseif event == "PLAYER_MONEY" then
        if self.work and self.live or self.iconTimer then
            if Suite.CountActivity then Suite.CountActivity("trainingMoneyMerged") end
        else self:Refresh() end
    elseif self.live and (event == "TRAINER_UPDATE" or event == "TRAINER_SERVICE_INFO_NAME_UPDATE") then
        self:Queue(event == "TRAINER_UPDATE" and self.fresh == true)
    end
end
function Training:Apply()
    if not self:Enabled() or not Suite.db.trainingLevelUp then self:CancelLevelBuild() end
    if not self.db then self:InitializeCharacter(nil) end
    self:SyncSpellbook()
    if self.events then self.events:UnregisterAllEvents() end
    if not self:Enabled() then
        self:CancelWork()
        if self.warmTimer then self.warmTimer:Cancel(); self.warmTimer = nil end
        Suite.pending.trainingOpen, Suite.pending.trainingApply, Suite.pending.trainingLevelUp = nil, nil, nil
        self.levelWork, self.levelNotice, self.visitKind, self.viewWork = nil, nil, nil, nil
        Suite.pending.trainingView = nil
        self.live, self.autoPending, self.pending, self.fresh = nil, nil, nil, nil
        if self.frame then self.frame:Hide() end
        if self.moving then Suite.AfterCombat("trainingMove", function() self:StopDrag(false) end) end
        return
    end
    if InCombatLockdown() then Suite.AfterCombat("trainingApply", function() self:Apply() end); return end
    Suite.pending.trainingApply = nil
    if not Suite.db.trainingLevelUp then self.levelWork = nil; Suite.pending.trainingLevelUp = nil end
    if not self.events then
        self.events = CreateFrame("Frame")
        self.events:SetScript("OnEvent", function(_, event, ...) self:OnEvent(event, ...) end)
    end
    for _, event in ipairs({ "ADDON_LOADED", "TRAINER_SHOW", "TRAINER_CLOSED", "TRAINER_UPDATE", "TRAINER_SERVICE_INFO_NAME_UPDATE", "PLAYER_MONEY", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP" }) do
        pcall(self.events.RegisterEvent, self.events, event)
    end
end
