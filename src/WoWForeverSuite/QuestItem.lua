local _, Suite = ...
local QuestItem = {}
Suite.QuestItem = QuestItem
table.insert(Suite.modules, QuestItem)

-- Some quest tools come from a container and have no special-item log button.
-- A verified target supplies both the correct tool and the local objective.
local corpseItems = {
    [4512] = { [7086] = 11914, [7092] = 11948 },
}
-- Are We There, Yeti? uses the same item at three separate objectives.
local yetiQuest, yetiItem = 5163, 12928
local yetiFriends = {
    [7583] = { map = 1446, x = 0.5106, y = 0.2687 }, -- Sprinkle
    [10977] = { map = 1449, x = 0.4366, y = 0.0937 }, -- Quixxil
    [10978] = { map = 1452, x = 0.6154, y = 0.3861 }, -- Legacki
}
-- Aquementas is turned in at Marshal's Refuge. The book is used in Tanaris.
local aquementasQuest, aquorBook = 4005, 11169
local summoningCircle = { { map = 1446, x = 0.7042, y = 0.4990 } }

local function Number(value)
    return Suite.IsReadable(value) and type(value) == "number" and value == value and math.abs(value) < 1000000000000
end
local function ID(value, maximum)
    return Number(value) and value > 0 and value <= (maximum or 10000000) and value == math.floor(value)
end
local function Text(value, maximum)
    return Suite.IsReadable(value) and type(value) == "string" and #value > 0 and #value <= maximum and not value:find("%c")
end
local function Read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d = pcall(fn, ...)
    if not ok then return end
    if not Suite.IsReadable(a) then a = nil end
    if not Suite.IsReadable(b) then b = nil end
    if not Suite.IsReadable(c) then c = nil end
    if not Suite.IsReadable(d) then d = nil end
    return a, b, c, d
end
local function CursorEmpty()
    if type(GetCursorInfo) ~= "function" then return false end
    local ok, kind = pcall(GetCursorInfo)
    return ok and Suite.IsReadable(kind) and kind == nil
end
local function TargetCreature()
    local guid = Read(UnitGUID, "target")
    return Text(guid, 128) and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-[%x]+$"))
end
local function NearbyObjective(points)
    if not C_Map then return end
    local map = Read(C_Map.GetBestMapForUnit, "player")
    for _, point in pairs(points) do
        if map == point.map then
            local position = Read(C_Map.GetPlayerMapPosition, map, "player")
            local x, y
            if type(position) == "table" or type(position) == "userdata" then x, y = Read(position.GetXY, position) end
            local width, height = Read(C_Map.GetMapWorldSize, map)
            if Number(x) and x >= 0 and x <= 1 and Number(y) and y >= 0 and y <= 1
                and Number(width) and width > 0 and Number(height) and height > 0 then
                local dx, dy = (x - point.x) * width, (y - point.y) * height
                local distance = dx * dx + dy * dy
                if distance <= 10000 then return 2, distance end
            end
        end
    end
end
local function YetiObjective(npcID)
    if yetiFriends[npcID] then
        return 3, 0, Read(C_Item and C_Item.IsItemInRange, yetiItem, "target"), npcID
    end
    return NearbyObjective(yetiFriends)
end
function QuestItem:Enabled()
    return Suite.db and Suite.IsReadable(Suite.db.questItemButton) and Suite.db.questItemButton == true
end
function QuestItem:IndexDue(index)
    -- Target, movement and POI bursts must not consume the whole five-second
    -- index lifetime in a single frame. Keep rechecking live candidates.
    if index.created then
        local now = Read(GetTime)
        if Number(now) then
            local due = now < index.created or now - index.created >= 5
            if not due and index.ticks >= 9 and #index > 0 and Suite.CountActivity then Suite.CountActivity("questActiveBurstReuse") end
            return due
        end
    end
    return index.ticks >= 9
end

function QuestItem:Find(movement)
    if InCombatLockdown() then return end
    local api = C_QuestLog or {}
    local count = Read(api.GetNumQuestLogEntries)
    if not Number(count) or count < 0 or count % 1 ~= 0 or count > 200 then return end
    local tracked = Read(C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID)
    if not ID(tracked, 1000000000) then tracked = nil end
    -- Only movement ticks may skip rows with no usable quest item. Refresh
    -- the index periodically for late special-item data without a log event.
    local cached = movement and self.movementIndex
    if cached and (cached.count ~= count or self:IndexDue(cached)) then
        if Suite.CountActivity then Suite.CountActivity(cached.count ~= count and "questCountChanged" or "questPeriodicBuild") end
        cached = nil
    end
    if Suite.CountActivity then
        if movement then Suite.CountActivity("questMovement") end
        Suite.CountActivity(cached and "questIndexReuse" or "questIndexBuild")
    end
    local eligible = cached or { count = count, ticks = 0 }
    if not cached then
        local now = Read(GetTime)
        if Number(now) then eligible.created = now end
        if Suite.CountActivity then Suite.CountActivity("questRows_" .. (count == 0 and "Empty" or count <= 10 and "Small" or "Large")) end
    end
    if cached then cached.ticks = cached.ticks + 1 end
    local best
    for position = 1, cached and #cached or count do
        local index = cached and cached[position].index or position
        local info, probed, specialLink, specialIcon
        if not cached and type(api.GetQuestIDForLogIndex) == "function" then
            local id = Read(api.GetQuestIDForLogIndex, index)
            if id == 0 then
                -- Public zero denotes a row without a quest identity. Never
                -- infer that from a missing or restricted ID.
                probed = true
                if Suite.CountActivity then Suite.CountActivity("questZeroRowSkip") end
            elseif ID(id, 1000000000) and not corpseItems[id] and id ~= yetiQuest and id ~= aquementasQuest then
                specialLink, specialIcon = Read(GetQuestLogSpecialItemInfo, index)
                probed = true
            end
        end
        if probed and not Text(specialLink, 2048) then
            if Suite.CountActivity then Suite.CountActivity("questEmptyInfoSkip") end
        elseif cached and type(api.GetQuestIDForLogIndex) == "function" then
            local current = Read(api.GetQuestIDForLogIndex, index)
            if Suite.CountActivity then Suite.CountActivity("questIdentityRead") end
            if not ID(current, 1000000000) or current ~= cached[position].id then return self:Find() end
            info = cached[position]
        else
            if Suite.CountActivity then Suite.CountActivity("questInfoRead") end
            info = Read(api.GetInfo, index)
        end
        if cached and (type(info) ~= "table" or not ID(info.questID, 1000000000)
            or info.questID ~= cached[position].id) then return self:Find() end
        if Suite.IsReadable(info) and type(info) == "table" and ID(info.questID, 1000000000)
            and Suite.IsReadable(info.isHeader) and info.isHeader ~= true
            and Suite.IsReadable(info.isHidden) and info.isHidden ~= true then
            local link, icon, item, range, rank, distance, friend
            local targets = corpseItems[info.questID]
            if targets then
                item = targets[TargetCreature()]
            end
            local corpse = item ~= nil
            local yeti = info.questID == yetiQuest
            local aquementas = info.questID == aquementasQuest
            if yeti then
                rank, distance, range, friend = YetiObjective(TargetCreature())
                if rank then item = yetiItem end
            elseif aquementas then
                rank, distance = NearbyObjective(summoningCircle)
                if rank then item = aquorBook end
            elseif corpse then
                rank, distance = 3, math.huge
                range = Read(C_Item and C_Item.IsItemInRange, item, "target")
            end
            if item then
                link = "item:" .. item
                icon = Read(C_Item and C_Item.GetItemIconByID, item)
            elseif not yeti and not aquementas then
                if probed then link, icon = specialLink, specialIcon
                else link, icon = Read(GetQuestLogSpecialItemInfo, index) end
                item = Text(link, 2048) and tonumber(link:match("item:(%d+)")) or nil
                if ID(item) then
                    local inside = Read(C_Minimap and C_Minimap.IsInsideQuestBlob, info.questID) == true
                    local sameContinent
                    distance, sameContinent = Read(api.GetDistanceSqToQuest, info.questID)
                    local nearby = sameContinent == true and Number(distance) and distance >= 0 and distance <= 62500
                    if inside or nearby then
                        range = Read(IsQuestLogSpecialItemInRange, index)
                        rank, distance = inside and 2 or 1, nearby and distance or math.huge
                    end
                end
            end
            if not cached and (targets or yeti or aquementas or ID(item)) then
                -- Store only public display data. Range, target, count and
                -- special-item identity are rechecked on every movement pass.
                eligible[#eligible + 1] = { index = index, id = info.questID, questID = info.questID,
                    title = Text(info.title, 256) and info.title or "Quest item", isHidden = false, isHeader = false }
            end
            if rank then
                local countCarried = Read(C_Item and C_Item.GetItemCount, item, false, false, false, false)
                if ID(countCarried, 1000000000) then
                    local candidate = { questID = info.questID, index = index, id = item, link = link,
                        icon = ID(icon, 2147483647) and icon or 134400,
                        title = Text(info.title, 256) and info.title or "Quest item", count = countCarried,
                        rank = rank, tracked = info.questID == tracked, corpse = corpse, yeti = yeti, friend = friend,
                        distance = distance, range = range == false or range == 0 }
                    if not best or candidate.rank > best.rank or candidate.rank == best.rank
                        and (candidate.tracked and not best.tracked or candidate.tracked == best.tracked
                            and (candidate.distance < best.distance or candidate.distance == best.distance and candidate.questID < best.questID)) then
                        best = candidate
                    end
                end
            end
        end
    end
    if movement and #eligible == 0 and Suite.CountActivity then Suite.CountActivity("questEmptyMovement") end
    self.movementIndex = eligible
    return best
end
function QuestItem:Place()
    Suite.AfterCombat("questItemPosition", function()
        if not self.button or self.moving then return end
        local position = Suite.BagSpace:InitializePosition(Suite.db.questItemPosition)
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        if not Number(width) or not Number(height) or width <= 0 or height <= 0 then return end
        self.button:ClearAllPoints()
        self.button:SetPoint("CENTER", UIParent, "CENTER", position.x and position.x * width or 58, position.y and position.y * height or 0)
    end)
end
function QuestItem:HideTooltip()
    if self.hovered and GameTooltip and Read(GameTooltip.GetOwner, GameTooltip) == self.button
        and Read(GameTooltip.IsForbidden, GameTooltip) == false
        and (not InCombatLockdown() or Read(GameTooltip.IsProtected, GameTooltip) == false) then GameTooltip:Hide() end
    self.hovered = nil
end
function QuestItem:Tooltip()
    local candidate, tip = self.candidate, GameTooltip
    if not candidate or self.moving or InCombatLockdown() or not tip or Read(tip.IsForbidden, tip) ~= false then return end
    tip:SetOwner(self.button, "ANCHOR_RIGHT"); self.hovered = true
    if type(tip.SetHyperlink) == "function" then tip:SetHyperlink(candidate.link)
    else tip:ClearLines(); tip:AddLine("Quest item") end
    tip:AddLine(" "); tip:AddLine(candidate.title, 0.41, 0.84, 0.75)
    tip:AddLine(candidate.count .. " carried", 0.88, 0.91, 0.93)
    tip:AddLine(candidate.yeti and "Target Umi's friend, then left-click to use" or "Left-click: use quest item", 0.41, 0.84, 0.75)
    tip:AddLine("Left-drag: move · Ctrl-right-click: reset position", 0.55, 0.65, 0.7)
    tip:Show()
end
function QuestItem:StopDrag(save)
    if not self.moving then return end
    if InCombatLockdown() then
        self.cancelMove = true
        Suite.pending.questItemMove = function() self:StopDrag(false) end
        return
    end
    self.button:StopMovingOrSizing(); self.moving = nil
    if save and not self.cancelMove and self:Enabled() then
        local x, y = self.button:GetCenter()
        local scale, parentScale = self.button:GetEffectiveScale(), UIParent:GetEffectiveScale()
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        if Number(x) and Number(y) and Number(scale) and scale > 0 and Number(parentScale) and parentScale > 0
            and Number(width) and width > 0 and Number(height) and height > 0 then
            local ratio = scale / parentScale
            Suite.db.questItemPosition = { x = math.max(-0.5, math.min(0.5, x * ratio / width - 0.5)),
                y = math.max(-0.5, math.min(0.5, y * ratio / height - 0.5)) }
        end
    end
    self.cancelMove = nil; Suite.pending.questItemMove = nil; self:Place(); self:Queue()
end
function QuestItem:Build()
    if self.button then return true end
    if InCombatLockdown() then return false end
    local controller = CreateFrame("Frame", nil, UIParent)
    self.controller = controller
    -- The named action target is declared solely for the native CLICK binding.
    local button = CreateFrame("Button", "WoWForeverSuiteQuestItemButton", controller, "SecureActionButtonTemplate,BackdropTemplate")
    self.button = button
    button:Hide(); button:SetSize(48, 48); button:SetFrameStrata("LOW"); button:SetFrameLevel(1)
    button:SetClampedToScreen(true); button:SetMovable(true); button:RegisterForDrag("LeftButton")
    button:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    button:SetBackdropColor(0.035, 0.05, 0.065, 0.96); Suite.Theme:Backdrop(button, 0.7)
    button.icon = button:CreateTexture(nil, "ARTWORK"); button.icon:SetSize(44, 44); button.icon:SetPoint("CENTER")
    button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    button.cooldown:SetSize(44, 44); button.cooldown:SetPoint("CENTER")
    button:RegisterForClicks("AnyUp", "AnyDown"); button:SetAttribute("useOnKeyDown", false)
    -- The prepared secure action remains usable in combat. Ordinary callbacks
    -- must not change its item, attributes or layout until combat ends.
    button:SetScript("OnMouseDown", function() if not self.moving then self.suppressClick = nil end end)
    button:SetScript("OnDragStart", function()
        if InCombatLockdown() or not self:Enabled() or not CursorEmpty() then return end
        self.moving, self.suppressClick = true, true
        button:SetAttribute("type1", nil); self:HideTooltip(); button:StartMoving()
    end)
    button:SetScript("OnDragStop", function() self:StopDrag(true) end)
    button:SetScript("PreClick", function(_, mouse, down)
        if InCombatLockdown() or down then return end
        if mouse == "RightButton" then
            if Read(IsControlKeyDown) == true then Suite.db.questItemPosition = {}; self:Place() end
            return
        end
        local fresh = self:Enabled() and not self.moving and not self.suppressClick and CursorEmpty() and self:Find()
        local old = self.candidate
        if mouse ~= "LeftButton" or not fresh or not old or fresh.id ~= old.id
            or fresh.questID ~= old.questID or fresh.corpse ~= old.corpse or fresh.yeti and not fresh.friend then
            button:SetAttribute("type1", nil)
        else
            -- A new deliberate click may precede the queued post-drag refresh.
            -- Re-arm only the same prepared item; never substitute an action here.
            button:SetAttribute("type1", "macro")
        end
    end)
    button:SetScript("PostClick", function(_, _, down) if not down then self:Queue() end end)
    button:SetScript("OnEnter", function() Suite.Theme:Backdrop(button, 1); self:Tooltip() end)
    button:SetScript("OnLeave", function() Suite.Theme:Backdrop(button, 0.7); self:HideTooltip() end)
    button:SetScript("OnHide", function() self:HideTooltip(); self:StopDrag(false) end)
    self:Place(); return true
end
function QuestItem:UpdateCooldown()
    local candidate = self.candidate
    local cooldown = self.button and self.button.cooldown
    if not self.active or not self:Enabled() or not candidate or not cooldown
        or cooldown.IsForbidden and Read(cooldown.IsForbidden, cooldown) ~= false then return end
    -- Presentation only, including combat: retain the prepared item's identity.
    -- Never change secure attributes, visibility or geometry from cooldown events.
    local start, duration, enabled = Read(C_Item and C_Item.GetItemCooldown, candidate.id)
    if Number(start) and start >= 0 and Number(duration) and duration >= 0 and enabled == true then
        cooldown:SetCooldown(start, duration)
    else cooldown:Clear() end
end
local function DeferRefresh(self)
    if Suite.pending.questItemRefresh then return end
    Suite.pending.questItemRefresh = function()
        if not self.active or self.shuttingDown then return end
        self:StopDrag(false)
        self:Refresh()
        self.recovered = true
    end
end

function QuestItem:Refresh(movement)
    if InCombatLockdown() then DeferRefresh(self); return end
    if not self:Enabled() or not self.active then
        self.candidate = nil
        if self.button then self.button:SetAttribute("type1", nil); self.button:SetAttribute("macrotext1", nil); self.button:Hide() end
        return
    end
    if not self:Build() or self.moving then return end
    local old = self.candidate
    local candidate = self:Find(movement); self.candidate = candidate
    if movement and not self.suppressClick and not self.hovered
        and (not old and not candidate or old and candidate and old.questID == candidate.questID
            and old.id == candidate.id and old.icon == candidate.icon and old.range == candidate.range
            and old.friend == candidate.friend and old.corpse == candidate.corpse and old.yeti == candidate.yeti
            and Read(self.button.GetAttribute, self.button, "type1") == "macro") then
        if Suite.CountActivity then Suite.CountActivity("questUnchanged") end
        if candidate then self:UpdateCooldown() end
        return
    end
    -- Native targeting and item restrictions apply to mouse and binding clicks.
    -- Yeti clicks verify the NPC outside combat. The secure condition prevents
    -- a cached action from being used on a changed target during combat.
    self.button:SetAttribute("type1", candidate and (not candidate.yeti or candidate.friend) and "macro" or nil)
    self.button:SetAttribute("macrotext1", candidate and (candidate.corpse and "/use [@target,dead] item:"
        or candidate.yeti and "/use [@target,exists,nodead,nocombat] item:"
        or "/use [nodead] item:") .. candidate.id or nil)
    if candidate then
        self.button.icon:SetTexture(candidate.icon)
        self.button.icon:SetVertexColor(1, candidate.range and 0.25 or 1, candidate.range and 0.25 or 1)
        self:UpdateCooldown()
        self.button:Show(); if self.hovered then self:Tooltip() end
    else self.button:Hide() end
end
function QuestItem:Cancel()
    if self.timer then self.timer:Cancel(); self.timer = nil end
    if self.moveTimer then self.moveTimer:Cancel(); self.moveTimer = nil end
end
function QuestItem:Queue(movement)
    if not movement then self.movementIndex = nil end
    if not self.active or not self:Enabled() or self.shuttingDown then return end
    if InCombatLockdown() then DeferRefresh(self); return end
    if not self.timer and C_Timer and type(C_Timer.NewTimer) == "function" then
        self.timer = C_Timer.NewTimer(0.12, function()
            self.timer = nil
            if not self.moving then self.suppressClick = nil end
            self:Refresh(movement)
        end)
    end
end
function QuestItem:MovingScan()
    if not self.traveling or self.moveTimer or not self.active or InCombatLockdown() then return end
    if C_Timer and type(C_Timer.NewTimer) == "function" then
        self.moveTimer = C_Timer.NewTimer(0.5, function()
            self.moveTimer = nil
            local speed = Read(GetUnitSpeed, "player")
            self.traveling = Number(speed) and speed > 0 or nil
            local index = self.movementIndex
            -- Keep the periodic rediscovery bound for late item data. Empty
            -- indexes need no button refresh between log changes and that check.
            if index and #index == 0 and not self:IndexDue(index) and not self.candidate and not self.suppressClick
                and Read(C_QuestLog and C_QuestLog.GetNumQuestLogEntries) == index.count then
                index.ticks = index.ticks + 1
                if Suite.CountActivity then Suite.CountActivity("questEmptyTickSkip") end
            else self:Queue(true) end
            self:MovingScan()
        end)
    end
end
local movementEvents = { "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING" }

function QuestItem:SetMovementEvents(enabled)
    local frame = self.events
    if not frame or not self.active or self.shuttingDown then return end
    if not enabled and not frame.UnregisterEvent then return end
    for _, event in ipairs(movementEvents) do
        if not enabled then
            pcall(frame.UnregisterEvent, frame, event)
        elseif not C_EventUtils or type(C_EventUtils.IsEventValid) ~= "function" or Read(C_EventUtils.IsEventValid, event) == true then
            pcall(frame.RegisterEvent, frame, event)
        end
    end
    if Suite.CountActivity then Suite.CountActivity(enabled and "questMovementResume" or "questMovementPause") end
end

function QuestItem:OnEvent(event)
    if Suite.CountActivity then
        Suite.CountActivity("dispatchQuest")
        Suite.CountActivity("questEvent_" .. event)
    end
    if event == "PLAYER_LOGOUT" then self.shuttingDown = true; self:Cancel(); self:HideTooltip(); return end
    if event == "PLAYER_REGEN_DISABLED" then self:SetMovementEvents(false) end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_DEAD" then self.recovered = nil; self:Cancel(); self:HideTooltip(); return end
    if event == "BAG_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_COOLDOWN" then self:UpdateCooldown(); return end
    if (event == "PLAYER_STARTED_MOVING" or event == "PLAYER_STOPPED_MOVING") and InCombatLockdown() then
        if Suite.CountActivity then Suite.CountActivity("questCombatMovementSkip") end
        return
    end
    if event == "PLAYER_STARTED_MOVING" then self.traveling = true; self:MovingScan()
    elseif event == "PLAYER_STOPPED_MOVING" then
        self.traveling = nil; if self.moveTimer then self.moveTimer:Cancel(); self.moveTimer = nil end
    elseif event == "PLAYER_REGEN_ENABLED" then
        self:SetMovementEvents(true)
        local speed = Read(GetUnitSpeed, "player")
        self.traveling = Number(speed) and speed > 0 or nil
        self:StopDrag(false); self:MovingScan()
        -- The core pending-work listener and this frame see the same event
        -- in either order. Only one of them needs to rebuild the action.
        if self.recovered or Suite.pending.questItemRefresh then self.recovered = nil; return end
    elseif event == "PLAYER_ENTERING_WORLD" then
        local speed = Read(GetUnitSpeed, "player")
        self.traveling = Number(speed) and speed > 0 or nil; self:MovingScan()
    elseif event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then self:StopDrag(false); self:Place() end
    -- The candidate index includes uncarried special items. A bag event
    -- still rechecks quantity, range, link and the current quest identity.
    -- Stationary players have no periodic discovery timer to catch new items.
    local bagReuse = event == "BAG_UPDATE_DELAYED" and self.moveTimer and self.movementIndex and #self.movementIndex > 0
        and C_QuestLog and type(C_QuestLog.GetQuestIDForLogIndex) == "function"
    if bagReuse and Suite.CountActivity then Suite.CountActivity("questBagRecheck") end
    local reuse = bagReuse or event == "PLAYER_STARTED_MOVING" or event == "PLAYER_STOPPED_MOVING"
        or event == "SUPER_TRACKING_CHANGED" or event == "QUEST_POI_UPDATE" or event == "PLAYER_TARGET_CHANGED"
        or event == "PLAYER_INSIDE_QUEST_BLOB_STATE_CHANGED"
    if not reuse and Suite.CountActivity then Suite.CountActivity("questInvalidate_" .. event) end
    self:Queue(reuse)
end
function QuestItem:Apply()
    Suite.pending.questItemApply = nil
    if not self:Enabled() then
        self.active, self.traveling, self.movementIndex = nil, nil, nil; self:Cancel(); self:HideTooltip()
        Suite.pending.questItemRefresh = nil
        if self.events then self.events:UnregisterAllEvents() end
        Suite.AfterCombat("questItemDisable", function() self:StopDrag(false); self:Refresh() end)
        return
    end
    Suite.pending.questItemDisable = nil
    Suite.AfterCombat("questItemApply", function()
        if not self:Enabled() or self.active then return end
        if not self:Build() then return end
        self.active, self.shuttingDown = true, nil
        local speed = Read(GetUnitSpeed, "player")
        self.traveling = Number(speed) and speed > 0 or nil
        self:MovingScan()
        self.events = self.events or CreateFrame("Frame")
        self.events:SetScript("OnEvent", function(_, event) self:OnEvent(event) end)
        for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_POI_UPDATE", "SUPER_TRACKING_CHANGED", "PLAYER_INSIDE_QUEST_BLOB_STATE_CHANGED",
            "PLAYER_TARGET_CHANGED", "QUEST_ITEM_UPDATE", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN", "SPELL_UPDATE_COOLDOWN", "PLAYER_ENTERING_WORLD",
            "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ALIVE", "PLAYER_UNGHOST",
            "PLAYER_DEAD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_LOGOUT" }) do
            local valid = not C_EventUtils or type(C_EventUtils.IsEventValid) ~= "function" or Read(C_EventUtils.IsEventValid, event) == true
            if valid then pcall(self.events.RegisterEvent, self.events, event) end
        end
        self:SetMovementEvents(true)
        self:Refresh()
    end)
end
