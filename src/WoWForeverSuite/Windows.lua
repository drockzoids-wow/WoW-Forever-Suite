local _, Suite = ...
local Windows = { tracked = {}, watched = setmetatable({}, { __mode = "k" }), bagRecords = {}, positions = {} }
Suite.Windows = Windows
table.insert(Suite.modules, Windows)

Windows.names = {
    "CharacterFrame", "SpellBookFrame", "PlayerSpellsFrame", "TalentFrame", "QuestLogFrame",
    "WorldMapFrame", "FriendsFrame", "GuildFrame", "CommunitiesFrame", "InspectFrame",
    "AchievementFrame", "CollectionsJournal", "MerchantFrame", "GossipFrame", "QuestFrame",
    "MailFrame", "BankFrame", "TradeFrame", "AuctionFrame", "AuctionHouseFrame",
    "TradeSkillFrame", "ProfessionsFrame", "ClassTrainerFrame", "PetStableFrame",
    "LootFrame", "GameMenuFrame", "SettingsPanel", "LFGParentFrame", "PVPParentFrame", "CalendarFrame",
    "TimeManagerFrame", "StopwatchFrame",
    "ContainerFrameCombinedBags",
}

local bagNames = { "ContainerFrameCombinedBags" }
local isBagName = { ContainerFrameCombinedBags = true }
local isBankName = { BankFrame = true, WoWForeverSuiteBankView = true }
for index = 1, 13 do
    local name = "ContainerFrame" .. index
    Windows.names[#Windows.names + 1] = name
    bagNames[#bagNames + 1] = name
    isBagName[name] = true
end

local profileNames = { WoWForeverSuiteBankView = true }
for _, name in ipairs(Windows.names) do profileNames[name] = true end

local function CanTouch(frame)
    return not InCombatLockdown() and not (frame.IsForbidden and frame:IsForbidden())
end

local function ReadableNumber(value)
    return Suite.IsReadable(value) and type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function ReadableTable(value) return Suite.IsReadable(value) and type(value) == "table" end
function Windows:InitializeCharacter(saved, account, profile)
    local legacy
    if ReadableTable(account) then legacy = account.windowPositions end
    local absent = Suite.IsReadable(saved) and saved == nil
    -- Resolve the outgoing profile before Profiles removes window layouts from
    -- shared settings. Existing character records always take precedence.
    if absent and ReadableTable(profile) then
        local id = profile.id
        local store = ReadableTable(account) and account.settingsProfiles
        if Suite.IsReadable(id) and type(id) == "string" then
            if ReadableTable(store) and ReadableTable(store.entries) then
                for _, entry in ipairs(store.entries) do
                    if ReadableTable(entry) and Suite.IsReadable(entry.id) and entry.id == id
                        and ReadableTable(entry.values) and ReadableTable(entry.values.windowPositions) then
                        legacy = entry.values.windowPositions; break
                    end
                end
            end
            if Suite.IsReadable(profile.personal) and profile.personal == true and ReadableTable(profile.overrides)
                and ReadableTable(profile.overrides[id]) and ReadableTable(profile.overrides[id].windowPositions) then
                legacy = profile.overrides[id].windowPositions
            end
        end
    end
    local source = saved
    if absent then source = legacy end
    local positions, count = {}, 0
    if ReadableTable(source) then
        for name, point in pairs(source) do
            if count >= 512 then break end
            if Suite.IsReadable(name) and type(name) == "string" and #name > 0 and #name <= 128
                and not name:find("[%c|]") and ReadableTable(point)
                and ReadableNumber(point.x) and ReadableNumber(point.y)
                and ReadableNumber(point.scale) and point.scale > 0 then
                positions[name] = { x = point.x, y = point.y, scale = point.scale }
                count = count + 1
            end
        end
    end
    self.positions = positions
    if ReadableTable(account) then account.windowPositions = nil end
    return positions
end

local function CursorInside(frame)
    if not CanTouch(frame) or not frame:IsVisible() then return false end
    local x, y = GetCursorPosition()
    local left, bottom, width, height = frame:GetRect()
    local scale = frame:GetEffectiveScale()
    if not ReadableNumber(x) or not ReadableNumber(y) or not ReadableNumber(left)
        or not ReadableNumber(bottom) or not ReadableNumber(width) or not ReadableNumber(height)
        or not ReadableNumber(scale) or scale <= 0 then return false end
    x, y = x / scale, y / scale
    return x >= left and x <= left + width and y >= bottom and y <= bottom + height
end

local function AddRect(rects, left, bottom, right, top)
    if right - left >= 8 and top - bottom >= 6 then
        rects[#rects + 1] = { left = left, bottom = bottom, right = right, top = top }
    end
end

local function Subtract(rects, block, result)
    for i = #result, 1, -1 do result[i] = nil end
    for _, rect in ipairs(rects) do
        local left, right = math.max(rect.left, block.left), math.min(rect.right, block.right)
        local bottom, top = math.max(rect.bottom, block.bottom), math.min(rect.top, block.top)
        if left < right and bottom < top then
            AddRect(result, rect.left, rect.bottom, rect.right, bottom)
            AddRect(result, rect.left, top, rect.right, rect.top)
            AddRect(result, rect.left, bottom, left, top)
            AddRect(result, right, bottom, rect.right, top)
        else
            result[#result + 1] = rect
        end
    end
    return result
end

local function Overlaps(rects, left, bottom, right, top)
    for _, rect in ipairs(rects) do
        if left < rect.right and right > rect.left and bottom < rect.top and top > rect.bottom then return true end
    end
    return false
end

local controlTypes = { Button = true, CheckButton = true, DropdownButton = true, ItemButton = true, EditBox = true, Slider = true }
local inputScripts = { "OnMouseDown", "OnMouseUp", "OnDragStart" }
local function IsInputControl(child, height)
    local kind = child:GetObjectType()
    if not Suite.IsReadable(kind) then return false end
    if controlTypes[kind] then return true end
    -- Mouse-enabled decoration/layout frames are not clickable header controls.
    -- Large content frames (models, scroll containers) do not own the title bar.
    if height > 64 or not child.GetScript then return false end
    for _, script in ipairs(inputScripts) do
        if not child.HasScript or child:HasScript(script) then
            local callback = child:GetScript(script)
            if Suite.IsReadable(callback) and type(callback) == "function" then return true end
        end
    end
    return false
end

function Windows:HideHint(handle)
    if self.hintOwner and (not handle or self.hintOwner == handle) then
        if GameTooltip and GameTooltip:IsOwned(self.hintOwner) then GameTooltip:Hide() end
        self.hintOwner = nil
    end
end

function Windows:ShowHint(record, handle)
    self:HideHint()
    if not GameTooltip or not Suite.db.windowTools or not handle:IsVisible() or record.dragging then return end
    GameTooltip:SetOwner(handle, "ANCHOR_CURSOR")
    GameTooltip:AddLine("Window controls", 1, 0.82, 0)
    GameTooltip:AddLine("Click and drag to move", 1, 1, 1)
    GameTooltip:AddLine("Ctrl+scroll to resize", 1, 1, 1)
    GameTooltip:AddLine("Ctrl+right-click to reset", 1, 1, 1)
    if record.name:match("^ContainerFrame") then GameTooltip:AddLine("Click the title to open its menu", 0.7, 0.7, 0.7) end
    if InCombatLockdown() then GameTooltip:AddLine("Movement is available outside combat", 1, 0.82, 0) end
    self.hintOwner = handle
    GameTooltip:Show()
end

local bagControls = { "PortraitButton", "FilterIcon", "MoneyFrame", "CountContainer", "SearchBoxIcon",
    "SearchBox", "CloseButton", "TitleContainer", "BagItemAutoSortButton", "SortButton" }
local function BagControl(frame, child, kind)
    for _, key in ipairs(bagControls) do
        local value = frame[key]
        if Suite.IsReadable(value) and value == child then return key end
    end
    local route = child.routeToSibling
    if Suite.IsReadable(route) and route == "PortraitButton" then return "TitleRouter" end
    if type(child.GetBagID) == "function" then return "Slot" end
    return kind
end

function Windows:HeaderRects(record)
    local frame = record.frame
    local width = frame:GetWidth()
    if not ReadableNumber(width) then return {} end
    local rects = {}
    if record.name == "StopwatchFrame" then
        -- Its title tab is only sixteen units tall; the timer and playback controls
        -- occupy the rest of the compact window. Child exclusion keeps X clickable.
        AddRect(rects, 4, -15, width - 4, -2)
    elseif record.name == "CalendarFrame" then
        -- The calendar has a raised month title and a lower bar on either side.
        AddRect(rects, 8, -44, width - 36, -22)
        AddRect(rects, width / 2 - 73, -22, width / 2 + 67, -2)
    else
        local portrait = frame.PortraitContainer or frame.PortraitButton
        AddRect(rects, portrait and 54 or 4, record.name:match("^ContainerFrame") and -38 or -32, width - 36, -2)
    end
    local frameLeft, frameBottom, _, height = frame:GetRect()
    local frameScale = frame:GetEffectiveScale()
    if not ReadableNumber(frameLeft) or not ReadableNumber(frameBottom) or not ReadableNumber(height)
        or not ReadableNumber(frameScale) or frameScale <= 0 then return {} end
    local frameTop = frameBottom + height
    local originalRects = rects
    record.headerWatched = record.headerWatched or setmetatable({}, { __mode = "k" })
    record.headerLevel = frame:GetFrameLevel() + 1
    record.bagTitleRouters = record.bagTitleRouters or {}
    for i = #record.bagTitleRouters, 1, -1 do record.bagTitleRouters[i] = nil end
    local scratch, block = record.headerScratch or {}, record.headerBlock or {}
    record.headerBlock = block
    local visits = 0

    local map = record.name == "WorldMapFrame"
    local storage = isBagName[record.name] or isBankName[record.name]
    local trackGeometry = map or storage
    if trackGeometry then record.mapLayout = (record.mapLayout or 0) + 1 end
    local function WatchChild(child, x, y, scale, width, height, visible)
        local state = record.headerWatched[child]
        local combined = record.name == "ContainerFrameCombinedBags"
        if combined and state then
            state.width, state.height, state.visible = width, height, visible
        end
        if state then
            if trackGeometry then state.x, state.y, state.scale, state.layout = x, y, scale, record.mapLayout end
            return
        end
        state = trackGeometry and { x = x, y = y, scale = scale, layout = record.mapLayout,
            width = width, height = height, visible = visible } or true
        record.headerWatched[child] = state
        if Suite.CountActivity then Suite.CountActivity("windowWatchAdded_" .. (record.profileName or "Other")) end
        if trackGeometry then
            local kind = child:GetObjectType()
            kind = Suite.IsReadable(kind) and (kind == "Button" or kind == "Frame" or kind == "CheckButton") and kind or "Other"
            local function Notify(operation)
                if Suite.CountActivity then
                    Suite.CountActivity(map and "mapChild_" .. kind .. "_" .. operation or "storageChild_" .. operation)
                end
                local stable
                -- A combined bag update can hide and immediately restore
                -- the very same controls. Verify their original geometry
                -- before reusing the existing input exclusions briefly.
                local restored = combined and (operation == "Show" or operation == "Size") and state.visible
                if (operation == "Point" or restored) and state.layout == record.mapLayout and not record.queued
                    and record.wasVisible and not InCombatLockdown()
                    and not (child.IsForbidden and child:IsForbidden()) then
                    local left, bottom, width, height = child:GetRect()
                    local current = child:GetEffectiveScale()
                    stable = ReadableNumber(left) and left == state.x and ReadableNumber(bottom) and bottom == state.y
                        and ReadableNumber(current) and current == state.scale
                    if combined then
                        local visible = child:IsVisible()
                        stable = stable and Suite.IsReadable(visible) and visible == state.visible and ReadableNumber(width) and width == state.width
                            and ReadableNumber(height) and height == state.height
                    end
                end
                if combined and operation == "Point" and not record.queued then
                    -- Moving an already hidden control cannot obstruct the title.
                    -- Its next Show still schedules a full live inspection.
                    if state.layout == record.mapLayout and state.visible == false and record.wasVisible
                        and not record.cancelDrag and not InCombatLockdown() and not (child.IsForbidden and child:IsForbidden()) then
                        local visible = child:IsVisible()
                        if Suite.IsReadable(visible) and visible == false then
                            if Suite.CountActivity then Suite.CountActivity("combinedHiddenPointSkip") end
                            return
                        end
                    end
                    if Suite.CountActivity then
                        state.category = state.category or BagControl(frame, child, kind)
                        Suite.CountActivity("combinedPoint_" .. state.category)
                        record.pointCategory = state.category
                    end
                end
                self:Schedule(record, "Child", operation, stable)
            end
            child:HookScript("OnShow", function() Notify("Show") end)
            child:HookScript("OnHide", function() Notify("Hide") end)
            child:HookScript("OnSizeChanged", function() Notify("Size") end)
            hooksecurefunc(child, "SetPoint", function() Notify("Point") end)
            return
        end
        -- Non-geometric observers share one callback per window. Once
        -- queued, the pending layout already rechecks all descendants.
        local Refresh = record.childRefresh
        if not Refresh then
            Refresh = function()
                if record.queued then
                    if Suite.CountActivity then Suite.CountActivity("windowChildCoalesced") end
                    return
                end
                self:Schedule(record, "Child")
            end
            record.childRefresh = Refresh
        end
        child:HookScript("OnShow", Refresh)
        child:HookScript("OnHide", Refresh)
        child:HookScript("OnSizeChanged", Refresh)
        hooksecurefunc(child, "SetPoint", Refresh)
    end

    local ExcludeChildren
    local function VisitChildren(depth, ...)
        local count = select("#", ...)
        -- Avoid a temporary array for small sibling groups. Large groups
        -- still use indexed iteration to avoid repeated vararg copies.
        local children = count > 8 and { ... } or nil
        if Suite.CountWork then Suite.CountWork(children and "windowLargeGroups" or "windowSmallGroups") end
        for i = 1, count do
            local child
            if children then child = children[i] else child = select(i, ...) end
            visits = visits + 1
            if Suite.IsReadable(child) and child ~= frame.suiteDragHeader and not (record.owned and record.owned[child])
                and not (child.IsForbidden and child:IsForbidden()) then
                local visible = child:IsVisible()
                if not Suite.IsReadable(visible) then return false end
                local left, bottom, childWidth, childHeight = child:GetRect()
                local scale = child:GetEffectiveScale()
                local known = ReadableNumber(left) and ReadableNumber(bottom) and ReadableNumber(childWidth)
                    and ReadableNumber(childHeight) and ReadableNumber(scale)
                if known then
                    local ratio = scale / frameScale
                    if Overlaps(originalRects, left * ratio - frameLeft, bottom * ratio - frameTop,
                        (left + childWidth) * ratio - frameLeft, (bottom + childHeight) * ratio - frameTop) then
                        WatchChild(child, left, bottom, scale, childWidth, childHeight, visible)
                        if visible then
                            local level = child:GetFrameLevel()
                            if ReadableNumber(level) then record.headerLevel = math.max(record.headerLevel, level + 1) end
                            local name = child:GetName()
                            if Suite.IsReadable(name) and type(name) == "string" and (name:find("Blocker") or name:find("Modal")) then return false end
                        end
                    end
                end
                local eligible = known and IsInputControl(child, childHeight)
                if eligible then
                    local insetLeft, insetRight, insetTop, insetBottom = 0, 0, 0, 0
                    if child.GetHitRectInsets then insetLeft, insetRight, insetTop, insetBottom = child:GetHitRectInsets() end
                    if not ReadableNumber(insetLeft) or not ReadableNumber(insetRight)
                        or not ReadableNumber(insetTop) or not ReadableNumber(insetBottom) then return false end
                    local ratio = scale / frameScale
                    local x1, x2 = (left + insetLeft) * ratio - frameLeft - 2, (left + childWidth - insetRight) * ratio - frameLeft + 2
                    local y1, y2 = (bottom + insetBottom) * ratio - frameTop - 2, (bottom + childHeight - insetTop) * ratio - frameTop + 2
                    local overlaps = Overlaps(originalRects, x1, y1, x2, y2)
                    if overlaps then WatchChild(child, left, bottom, scale, childWidth, childHeight, visible) end
                    -- Blizzard routes the entire bag title to its portrait menu.
                    -- Share that surface by distinguishing a click from a drag.
                    local route = child.routeToSibling
                    local bagTitle = record.name:match("^ContainerFrame") and Suite.IsReadable(route) and route == "PortraitButton"
                    if visible and bagTitle then
                        record.bagTitleRouters[#record.bagTitleRouters + 1] = child
                    elseif visible and overlaps then
                        block.left, block.right, block.bottom, block.top = x1, x2, y1, y2
                        local prior = rects
                        rects = Subtract(prior, block, scratch)
                        scratch = prior ~= originalRects and prior or {}
                    end
                elseif visible and (not Suite.IsReadable(left) or not Suite.IsReadable(bottom)
                    or not Suite.IsReadable(childWidth) or not Suite.IsReadable(childHeight) or not Suite.IsReadable(scale)) then
                    -- Restricted input controls are uncertain; unrelated decorations need not disable a header.
                    local kind = child:GetObjectType()
                    if Suite.IsReadable(kind) and controlTypes[kind] then return false end
                end
                -- Map pins and tiles are clipped to the scrolling viewport.
                -- Its own controls still participate when it reaches the title.
                local canvas = map and known and Suite.IsReadable(frame.ScrollContainer)
                    and child == frame.ScrollContainer and scale > 0
                    and (bottom + childHeight) * scale / frameScale <= frameTop - 34
                -- Only a clipping parent guarantees that a child button
                -- cannot extend back into the draggable header.
                local clipped
                if storage and visible and known and scale > 0 and child.DoesClipChildren
                    and (bottom + childHeight) * scale / frameScale < frameTop - 40 then
                    local clips = child:DoesClipChildren()
                    clipped = Suite.IsReadable(clips) and clips == true
                end
                if clipped then
                    WatchChild(child, left, bottom, scale, childWidth, childHeight, visible)
                    if Suite.CountWork then Suite.CountWork("storageClipped_" .. record.profileName) end
                elseif canvas then
                    WatchChild(child, left, bottom, scale, childWidth, childHeight, visible)
                    if Suite.CountWork then Suite.CountWork("mapCanvasSkipped") end
                elseif visible then
                    if depth < 12 and not ExcludeChildren(child, depth + 1) then return false end
                end
            end
        end
        return true
    end
    ExcludeChildren = function(parent, depth)
        if not parent.GetChildren then return true end
        if parent.GetNumChildren then
            local n = parent:GetNumChildren()
            if ReadableNumber(n) and n == 0 then return true end
        end
        return VisitChildren(depth, parent:GetChildren())
    end
    -- Leave an uncertain or restricted header alone rather than covering an unknown control.
    local known = ExcludeChildren(frame, 0)
    record.headerScratch = scratch
    if Suite.CountWork then Suite.CountWork("windowChildren_" .. record.profileName, visits) end
    if not known then return {} end
    table.sort(rects, function(a, b)
        return (a.right - a.left) * (a.top - a.bottom) > (b.right - b.left) * (b.top - b.bottom)
    end)
    return rects
end

function Windows:LayoutHeader(record)
    if Suite.CountActivity then Suite.CountActivity("windowGeometry_" .. record.profileName) end
    if Suite.CountActivity and record.name == "ContainerFrameCombinedBags" then
        Suite.CountActivity("combinedInspect_" .. (record.inspectReason or "Direct"))
        if record.inspectReason == "ChildPoint" and record.pointCategory then
            Suite.CountActivity("combinedWalk_" .. record.pointCategory)
        end
    end
    record.inspectReason, record.pointCategory = nil, nil
    local rects = self:HeaderRects(record)
    -- Keep discovering native controls, even when the outer size is unchanged.
    local previous = record.headerRects
    if previous and #previous == #rects then
        local same = true
        for i, rect in ipairs(rects) do
            local old = previous[i]
            if old.left ~= rect.left or old.right ~= rect.right or old.top ~= rect.top or old.bottom ~= rect.bottom then
                same = false
                break
            end
        end
        if same then
            if Suite.CountWork then Suite.CountWork("headerCacheHits") end
            return
        end
    end
    if Suite.CountWork then Suite.CountWork("headerLayouts") end
    record.owned = record.owned or {}
    for index, rect in ipairs(rects) do
        local handle = record.handles[index]
        if not handle then
            handle = CreateFrame("Frame", nil, record.frame)
            record.handles[index] = handle
            record.owned[handle] = true
            handle:EnableMouse(true)
            handle:EnableMouseWheel(true)
            handle:RegisterForDrag("LeftButton")
            handle:SetScript("OnDragStart", record.dragStart)
            handle:SetScript("OnDragStop", record.dragStop)
            handle:SetScript("OnEnter", function() self:ShowHint(record, handle) end)
            handle:SetScript("OnLeave", function() self:HideHint(handle) end)
            handle:SetScript("OnHide", function() self:HideHint(handle) end)
            handle:SetScript("OnMouseDown", function(_, button)
                self:HideHint(handle)
                record.mouseDown(handle, button)
            end)
            handle:SetScript("OnMouseUp", record.mouseUp)
            handle:SetScript("OnMouseWheel", function(_, delta)
                self:HideHint(handle)
                record.titleClick = nil
                self:Resize(record, delta)
            end)
        end
        handle:ClearAllPoints()
        handle:SetSize(rect.right - rect.left, rect.top - rect.bottom)
        handle:SetPoint("TOPLEFT", record.frame, "TOPLEFT", rect.left, rect.top)
    end
    record.headerRects = rects
    record.handle = record.handles[1]
    for index, handle in ipairs(record.handles) do handle:SetShown(index <= #rects) end
end

function Windows:CapturePosition(frame)
    local x, y = frame:GetCenter()
    local scale, parentScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local width, height, ownScale = UIParent:GetWidth(), UIParent:GetHeight(), frame:GetScale()
    if not ReadableNumber(x) or not ReadableNumber(y) or not ReadableNumber(scale) or scale <= 0
        or not ReadableNumber(parentScale) or parentScale <= 0 or not ReadableNumber(ownScale) or ownScale <= 0
        or not ReadableNumber(width) or width <= 0 or not ReadableNumber(height) or height <= 0 then return end
    local ratio = scale / parentScale
    return {
        x = (x * ratio - width / 2) / width,
        y = (y * ratio - height / 2) / height,
        scale = ownScale,
    }
end

function Windows:Save(record)
    local position = self:CapturePosition(record.frame)
    if position then
        Suite.Windows.positions[record.name] = position
        if Suite.InventorySearch then Suite.InventorySearch:WindowChanged(record.frame) end
    end
end

function Windows:Restore(record)
    if not CanTouch(record.frame) then return end
    record.applying = true
    record.frame:SetScale(record.originalScale)
    record.frame:ClearAllPoints()
    for _, point in ipairs(record.originalPoints) do record.frame:SetPoint(unpack(point)) end
    record.applying = false
end

-- The general mover defers combat layout. Only known native bags whose runtime
-- protection predicate is readably false can restore their existing geometry.
function Windows:ApplySavedPosition(record, saved)
    local frame = record.frame
    if frame.IsForbidden then
        local forbidden = frame:IsForbidden()
        if not Suite.IsReadable(forbidden) or forbidden ~= false then return false end
    end
    if InCombatLockdown() then
        if not isBagName[record.name] or not frame.IsProtected then return false end
        local protected = frame:IsProtected()
        if not Suite.IsReadable(protected) or protected ~= false then return false end
    end
    if record.dragging and not record.cancelDrag then return false end
    if not Suite.IsReadable(saved) or type(saved) ~= "table" or not ReadableNumber(saved.x)
        or not ReadableNumber(saved.y) or not ReadableNumber(saved.scale) then return false end
    local scale = math.max(0.55, math.min(1.8, saved.scale))
    local currentScale, effectiveScale, parentScale = frame:GetScale(), frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local width, height, frameWidth, frameHeight = UIParent:GetWidth(), UIParent:GetHeight(), frame:GetWidth(), frame:GetHeight()
    if not ReadableNumber(currentScale) or currentScale <= 0 or not ReadableNumber(effectiveScale) or effectiveScale <= 0
        or not ReadableNumber(parentScale) or parentScale <= 0 or not ReadableNumber(width) or width <= 0
        or not ReadableNumber(height) or height <= 0 or not ReadableNumber(frameWidth) or not ReadableNumber(frameHeight) then return false end
    record.applying = true
    if currentScale ~= scale then frame:SetScale(scale) end
    effectiveScale = frame:GetEffectiveScale()
    if not ReadableNumber(effectiveScale) or effectiveScale <= 0 then record.applying = false; return false end
    local ratio = effectiveScale / parentScale
    if not ReadableNumber(ratio) or ratio <= 0 then record.applying = false; return false end
    local limitX = math.max(0, (width - frameWidth * ratio) / 2)
    local limitY = math.max(0, (height - frameHeight * ratio) / 2)
    local x = math.max(-limitX, math.min(limitX, saved.x * width)) / ratio
    local y = math.max(-limitY, math.min(limitY, saved.y * height)) / ratio
    local count = frame.GetPoint and frame.GetNumPoints and frame:GetNumPoints()
    local same = false
    if ReadableNumber(count) and count == 1 then
        local point, parent, relative, dx, dy = frame:GetPoint(1)
        same = Suite.IsReadable(point) and Suite.IsReadable(parent) and Suite.IsReadable(relative)
            and point == "CENTER" and parent == UIParent and relative == "CENTER"
            and ReadableNumber(dx) and ReadableNumber(dy) and math.abs(dx - x) < 0.001 and math.abs(dy - y) < 0.001
    end
    if same then
        if Suite.CountWork then Suite.CountWork("windowAnchorHits") end
    else
        if Suite.CountWork then Suite.CountWork("windowPlacements") end
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", x, y)
    end
    record.applying = false
    record.wasApplied = true
    if isBagName[record.name] then self.bagsHeld = true end
    if Suite.InventorySearch then Suite.InventorySearch:WindowChanged(frame) end
    return true
end

-- Settle saved windows within their opening call. Bags need their own completed
-- container pass; native panels must finish calculating sibling sizes first.
function Windows:PlaceWindow(name, frame)
    if not Suite.IsReadable(name) or type(name) ~= "string" or isBagName[name]
        or not Suite.db.windowTools or InCombatLockdown() then return end
    if name == "BankFrame" and not Suite.LiveBankReady() then return end
    if FramePositionDelegate then
        local updating = FramePositionDelegate.updatingPanels
        if not Suite.IsReadable(updating) or updating then return end
    end
    if not Suite.IsReadable(frame) or not frame or not frame.IsShown then return end
    if frame.IsForbidden then
        local forbidden = frame:IsForbidden()
        if not Suite.IsReadable(forbidden) or forbidden ~= false then return end
    end
    local shown = frame:IsShown()
    if not Suite.IsReadable(shown) or shown ~= true then return end
    local supported = self.tracked[name] or self.watched[frame] or isBankName[name]
        or (UIPanelWindows and UIPanelWindows[name])
    if not supported then
        for _, known in ipairs(self.names) do if known == name and _G[name] == frame then supported = true; break end end
    end
    if not supported then return end
    local saved = Suite.Windows.positions[name]
    if not Suite.IsReadable(saved) or type(saved) ~= "table" or not ReadableNumber(saved.x)
        or not ReadableNumber(saved.y) or not ReadableNumber(saved.scale) then return end
    local record = self.tracked[name]
    if not record then
        -- Capture Blizzard's initial anchors before applying the saved placement.
        self:Track(name, frame)
        return
    end
    if record.frame ~= frame or record.applying or record.dragging or record.cancelDrag then return end
    self:ApplySavedPosition(record, saved)
end

function Windows:HoldWindowPositions()
    if not Suite.db.windowTools or InCombatLockdown() then return end
    for name, record in pairs(self.tracked) do self:PlaceWindow(name, record.frame) end
    for _, name in ipairs(self.names) do
        if not self.tracked[name] then self:PlaceWindow(name, _G[name]) end
    end
    for name in pairs(UIPanelWindows or {}) do
        if Suite.IsReadable(name) and type(name) == "string" and not self.tracked[name] then self:PlaceWindow(name, _G[name]) end
    end
end

function Windows:HoldBagPositions()
    if not Suite.db.windowTools or self.holdingBags then return end
    self.holdingBags = true
    for _, name in ipairs(bagNames) do
        local frame, saved = _G[name], Suite.Windows.positions[name]
        if Suite.IsReadable(frame) and frame and Suite.IsReadable(saved) and type(saved) == "table" then
            local forbidden = false
            if frame.IsForbidden then forbidden = frame:IsForbidden() end
            if Suite.IsReadable(forbidden) and forbidden == false then
                local shown = frame:IsShown()
                if Suite.IsReadable(shown) and shown == true then
                    local record = self.tracked[name] or self.bagRecords[name]
                    if not record or record.frame ~= frame then
                        if InCombatLockdown() then
                            -- A bag first opened in combat needs no header/frame creation.
                            record = { name = name, frame = frame }
                            self.bagRecords[name] = record
                        else
                            -- Capture the completed native layout before the first saved restore,
                            -- so disabling/resetting never treats our saved anchor as the default.
                            self:Track(name, frame)
                            record = self.tracked[name]
                        end
                    end
                    if record and record.frame == frame then self:ApplySavedPosition(record, saved) end
                end
            end
        end
    end
    self.holdingBags = nil
end

function Windows:ApplyRecord(record)
    local frame = record.frame
    record.profileName = record.profileName or (profileNames[record.name] and record.name or "Other")
    if Suite.CountActivity then Suite.CountActivity("windowApply_" .. record.profileName) end
    if frame.IsForbidden and frame:IsForbidden() then return end
    if InCombatLockdown() then
        record.queued = true
        self:QueueWork()
        return
    end
    if record.dragging then return end
    local saved = Suite.db.windowTools and Suite.Windows.positions[record.name]
    if Suite.IsReadable(saved) and type(saved) == "table" and ReadableNumber(saved.x)
        and ReadableNumber(saved.y) and ReadableNumber(saved.scale) then
        if not self:ApplySavedPosition(record, saved) then return end
    elseif record.wasApplied then
        self:Restore(record)
        record.wasApplied = false
    end
    local visible = Suite.db.windowTools and frame:IsShown()
    if not Suite.IsReadable(visible) then return end
    if record.name == "WorldMapFrame" and Suite.CountActivity then
        Suite.CountActivity(visible and "mapApplyVisible" or "mapApplyHidden")
    end
    if not visible then
        for _, handle in ipairs(record.handles) do self:HideHint(handle) end
    end
    record.headerTime = nil
    if visible and not record.dragging then
        self:LayoutHeader(record)
        if frame.GetNumChildren and GetTime then
            local now, n, scale = GetTime(), frame:GetNumChildren(), frame:GetEffectiveScale()
            local left, bottom, width, height = frame:GetRect()
            local level, strata = frame:GetFrameLevel(), frame:GetFrameStrata()
            if ReadableNumber(now) and ReadableNumber(n) and ReadableNumber(scale) and ReadableNumber(level)
                and ReadableNumber(left) and ReadableNumber(bottom) and ReadableNumber(width) and ReadableNumber(height)
                and Suite.IsReadable(strata) and type(strata) == "string" then
                record.headerTime, record.children, record.headerScale = now, n, scale
                record.left, record.bottom, record.width, record.height = left, bottom, width, height
                record.level, record.strata = level, strata
            end
        end
    end
    record.wasVisible = visible
    for index, handle in ipairs(record.handles) do
        handle:SetShown(visible and index <= #(record.headerRects or {}))
        if visible then
            handle:SetFrameStrata(frame:GetFrameStrata())
            handle:SetFrameLevel(record.headerLevel or frame:GetFrameLevel() + 1)
        end
    end
    if Suite.InventorySearch then Suite.InventorySearch:WindowChanged(frame) end
end

function Windows:Resize(record, delta)
    if not Suite.db.windowTools or not IsControlKeyDown() or not ReadableNumber(delta) or delta == 0
        or record.dragging or not CanTouch(record.frame) then return end
    local scale = record.frame:GetScale()
    if not ReadableNumber(scale) then return end
    self:Save(record)
    local position = Suite.Windows.positions[record.name]
    if not position then return end
    position.scale = math.max(0.55, math.min(1.8, scale + delta * 0.05))
    self:ApplyRecord(record)
end

function Windows:Status()
    Suite.Print("Window tools: " .. (Suite.db.windowTools and "enabled" or "disabled") .. "; combat: " .. (InCombatLockdown() and "yes" or "no"))
    local names = {}
    for name, record in pairs(self.tracked) do if record.frame:IsShown() then names[#names + 1] = name end end
    table.sort(names)
    for _, name in ipairs(names) do
        local record = self.tracked[name]
        Suite.Print(name .. ": " .. #(record.headerRects or {}) .. " header regions; input layer " .. tostring(record.headerLevel))
    end
    if #names == 0 then Suite.Print("No tracked windows are open.") end
end

function Windows:CancelTimer()
    if self.timer then self.timer:Cancel(); self.timer = nil end
end

-- All native layout hooks share one cancellable next-frame pass. Combat keeps
-- only dirty flags and one deferred callback, without timers or header scans.
function Windows:QueueWork()
    if self.flushing or self.timer then return end
    if InCombatLockdown() then
        if not Suite.pending.windowWork then Suite.AfterCombat("windowWork", self.flush) end
    else
        self.timer = C_Timer.NewTimer(0, self.flush)
    end
end

function Windows:Flush()
    self:CancelTimer()
    if InCombatLockdown() then self:QueueWork(); return end
    Suite.pending.windowWork = nil
    self.flushing = true
    if self.discoverPending then
        self.discoverPending = nil
        self:Discover()
    end
    for _, record in pairs(self.tracked) do
        if record.queued then
            record.queued = nil
            if record.cancelDrag then self:StopDrag(record, true)
            else self:ApplyRecord(record) end
        end
    end
    self.flushing = nil
    if not Suite.db.windowTools and self.bagsHeld then
        self.bagsHeld = nil
        if UpdateContainerFrameAnchors then UpdateContainerFrameAnchors() end
    end
    for _, record in pairs(self.tracked) do
        if record.queued then self:QueueWork(); break end
    end
end
Windows.flush = function() Windows:Flush() end

-- Coalesce parent anchor/scale hooks and bursts of map child anchors. Recheck once after a quiet burst
-- so a native descendant added without a hook cannot stay undiscovered.
local function HeaderInterval(record)
    return record.name == "ContainerFrameCombinedBags" and 0.35 or 0.2
end
local function SameHeader(record, verifiedChild)
    local frame = record.frame
    if not record.headerTime or not GetTime or not frame.GetNumChildren then return false end
    local now = GetTime()
    if not ReadableNumber(now) or now < record.headerTime or (not verifiedChild and now - record.headerTime > HeaderInterval(record)) then return false end
    local left, bottom, width, height = frame:GetRect()
    local n, scale = frame:GetNumChildren(), frame:GetEffectiveScale()
    local level, strata = frame:GetFrameLevel(), frame:GetFrameStrata()
    return ReadableNumber(left) and left == record.left and ReadableNumber(bottom) and bottom == record.bottom
        and ReadableNumber(width) and width == record.width and ReadableNumber(height) and height == record.height
        and ReadableNumber(n) and n == record.children and ReadableNumber(scale) and scale == record.headerScale
        and ReadableNumber(level) and level == record.level and Suite.IsReadable(strata) and strata == record.strata
end

function Windows:Schedule(record, reason, operation, stable)
    local frame = record.frame
    if not Suite.db.windowTools or record.applying or record.dragging
        or (frame.IsForbidden and frame:IsForbidden()) then return end
    if Suite.CountActivity then
        Suite.CountActivity("windowHook" .. (reason or "Discovery") .. "_" .. record.profileName)
        if record.queued then Suite.CountActivity("windowMerged_" .. record.profileName) end
    end
    if record.queued then return end
    -- Hiding a child only frees input space. A combined-bag refresh often
    -- shows the controls again next frame. Let that show do one live walk.
    -- New controls, size changes and drag cancellation still run immediately.
    if record.hideTimer then
        if reason == "Child" and operation == "Hide" and not record.cancelDrag then
            if Suite.CountActivity then Suite.CountActivity("combinedChildMerge") end
            return
        end
        record.hideTimer:Cancel()
        record.hideTimer = nil
        if Suite.CountActivity then Suite.CountActivity("combinedChildMerge") end
    end
    if record.name == "ContainerFrameCombinedBags" and reason == "Child" and operation == "Hide"
        and record.wasVisible and not record.cancelDrag and not InCombatLockdown() and C_Timer and C_Timer.NewTimer then
        record.hideTimer = C_Timer.NewTimer(0.05, function()
            record.hideTimer = nil
            self:Schedule(record, "Verify")
        end)
        return
    end
    local mapChild = record.name == "WorldMapFrame" and reason == "Child"
    local storageChild = reason == "Child" and (isBagName[record.name] or isBankName[record.name])
    if storageChild and record.wasVisible == false and not record.cancelDrag then
        if Suite.CountActivity then Suite.CountActivity("storageHiddenChildSkip") end
        return
    end
    if mapChild and record.wasVisible == false and not record.cancelDrag then
        if Suite.CountActivity then Suite.CountActivity("mapHiddenChildSkip") end
        return
    end
    -- Repeated combined-bag discovery and native placement can be caused
    -- by the same slot refresh. Reuse only the short-lived geometry proof.
    -- Show, hide, size, changed children and the trailing verification bypass it.
    -- A native bag rebuild repeatedly places the same header controls. A
    -- live child and parent match can share a short trailing walk even if
    -- the last full inspection was long ago. Changed controls bypass this.
    local verifiedChild = record.name == "ContainerFrameCombinedBags" and storageChild and stable
    local combined = record.name == "ContainerFrameCombinedBags" and record.wasVisible
        and (reason == nil or reason == "Point" or reason == "Scale")
    if (combined or reason == "Point" or reason == "Scale" or (mapChild or storageChild) and stable)
        and not InCombatLockdown() and not record.cancelDrag then
        local shown = frame:IsShown()
        if Suite.IsReadable(shown) and shown == false and record.wasVisible == false
            and (record.name == "WorldMapFrame" or not record.wasApplied and not self.positions[record.name]) then
            if Suite.CountActivity then Suite.CountActivity("windowHiddenSkip_" .. record.profileName) end
            return
        end
        if Suite.IsReadable(shown) and shown == true and (combined or not isBagName[record.name] or storageChild and stable)
            and SameHeader(record, verifiedChild) and C_Timer and C_Timer.NewTimer then
            if Suite.CountActivity then Suite.CountActivity("windowEarlySkip_" .. record.profileName) end
            if verifiedChild and Suite.CountActivity then Suite.CountActivity("combinedChildVerified") end
            if combined and Suite.CountWork then Suite.CountWork("combinedHeaderReuse") end
            if storageChild and Suite.CountActivity then
                Suite.CountActivity(operation == "Show" and "combinedRestoredHeader" or "storageStablePoint_" .. record.profileName)
            end
            if not record.headerTimer then
                local pause = (verifiedChild or combined) and Suite.BagSort:Remaining()
                if pause and Suite.CountActivity then Suite.CountActivity("sortHeaderWait") end
                record.headerTimer = C_Timer.NewTimer(pause and math.max(HeaderInterval(record), pause + 0.05) or HeaderInterval(record), function()
                    record.headerTimer = nil
                    if storageChild and Suite.CountActivity then Suite.CountActivity("storageHeaderVerify") end
                    self:Schedule(record, "Verify")
                end)
            end
            return
        end
    end
    if record.name == "WorldMapFrame" and Suite.CountActivity and record.headerTime then
        Suite.CountActivity("mapInvalidate_" .. (operation or reason or "Discovery"))
        local now = GetTime()
        if ReadableNumber(now) then
            local age = now - record.headerTime
            Suite.CountActivity(age < 0.2 and "mapCacheShort" or age < 1 and "mapCacheMedium" or "mapCacheLong")
        end
    end
    if record.headerTimer then record.headerTimer:Cancel(); record.headerTimer = nil end
    if record.name == "ContainerFrameCombinedBags" and Suite.CountActivity then
        record.inspectReason = reason == "Child" and ("Child" .. (operation or "")) or reason or "Discovery"
    end
    record.queued = true
    self:QueueWork()
end

function Windows:QueueDiscovery()
    if not Suite.db.windowTools then return end
    self.discoverPending = true
    self:QueueWork()
end

function Windows:StopDrag(record, cancel)
    if not record.dragging then return end
    record.titleClick = nil
    if cancel or InCombatLockdown() or not Suite.db.windowTools then record.cancelDrag = true end
    if record.frame.IsForbidden and record.frame:IsForbidden() then
        record.dragging, record.cancelDrag, record.queued, record.moveStopped = nil, nil, nil, nil
        return
    end
    if not CanTouch(record.frame) then
        -- An ordinary window can stop following the cursor immediately. Leave
        -- protected/unknown movement and all layout restoration for combat exit.
        if not record.moveStopped and record.frame.IsProtected then
            local protected = record.frame:IsProtected()
            if Suite.IsReadable(protected) and protected == false then
                record.frame:StopMovingOrSizing()
                record.moveStopped = true
            end
        end
        record.queued = true
        if InCombatLockdown() then self:QueueWork() end
        return
    end
    if not record.moveStopped then record.frame:StopMovingOrSizing() end
    record.moveStopped = nil
    record.frame:SetMovable(record.originalMovable)
    record.dragging = nil
    if not record.cancelDrag then self:Save(record) end
    record.cancelDrag = nil
    self:ApplyRecord(record)
end

function Windows:Pause()
    self:CancelTimer()
    self:HideHint()
    for _, record in pairs(self.tracked) do
        record.titleClick = nil
        if record.dragging then self:StopDrag(record, true) end
        if record.queued then self:QueueWork() end
    end
    if self.discoverPending then self:QueueWork() end
end

function Windows:Reset(record)
    Suite.AfterCombat("windowReset:" .. record.name, function()
        Suite.Windows.positions[record.name] = nil
        self:Restore(record)
        record.wasApplied = false
        if record.name == "WoWForeverSuiteBankView" and Suite.OfflineBank then Suite.OfflineBank:PlaceView(true) end
        if record.name:match("^ContainerFrame") and UpdateContainerFrameAnchors then UpdateContainerFrameAnchors() end
        self:ApplyRecord(record)
    end)
end

function Windows:Track(name, frame)
    if name == "BankFrame" and not Suite.LiveBankReady() then return end
    if frame and frame.foreverMeter then return end
    if self.tracked[name] then self:Schedule(self.tracked[name]); return end
    if not CanTouch(frame) or not frame.GetNumPoints or not frame.SetScale then return end
    local scale, count = frame:GetScale(), frame:GetNumPoints()
    if not ReadableNumber(scale) or scale <= 0 or not ReadableNumber(count) or count < 1 then return end
    local record = { name = name, frame = frame, handles = {}, originalPoints = {}, originalScale = scale }
    for i = 1, count do
        local point = { frame:GetPoint(i) }
        for _, value in pairs(point) do if not Suite.IsReadable(value) then return end end
        record.originalPoints[i] = point
    end
    if #record.originalPoints == 0 then return end
    self.tracked[name] = record
    record.profileName = profileNames[name] and name or "Other"
    record.dragStart = function()
        self:HideHint()
        record.titleClick = nil
        if record.dragging or not Suite.db.windowTools or not CanTouch(frame) then return end
        local movable = frame:IsMovable()
        if not Suite.IsReadable(movable) or type(movable) ~= "boolean" then return end
        record.dragging = true
        record.wasApplied = true
        record.originalMovable = movable
        frame:SetMovable(true)
        frame:StartMoving()
    end
    record.dragStop = function()
        self:StopDrag(record)
    end
    if name == "StopwatchFrame" then
        -- The native stopwatch can also drag from its body. Observe its existing
        -- gesture so saved placement does not fight it and native releases save too.
        frame:HookScript("OnDragStart", function()
            if record.dragging or not Suite.db.windowTools or not CanTouch(frame) then return end
            local movable = frame:IsMovable()
            if not Suite.IsReadable(movable) or type(movable) ~= "boolean" then return end
            self:HideHint()
            record.originalMovable, record.dragging, record.wasApplied = movable, true, true
        end)
        frame:HookScript("OnDragStop", record.dragStop)
    end
    local function ResetClick(_, button)
        if Suite.db.windowTools and button == "RightButton" and IsControlKeyDown() then self:Reset(record) end
    end
    record.mouseDown = function(_, button)
        record.titleClick = nil
        if not Suite.db.windowTools or button ~= "LeftButton" or IsControlKeyDown() or not CanTouch(frame) then return end
        for _, router in ipairs(record.bagTitleRouters or {}) do
            if CursorInside(router) then record.titleClick = router; break end
        end
    end
    record.mouseUp = function(_, button)
        local router = record.titleClick
        record.titleClick = nil
        ResetClick(nil, button)
        if router and Suite.db.windowTools and button == "LeftButton" and not IsControlKeyDown()
            and not record.dragging and CursorInside(router) then
            local callback = router:GetScript("OnMouseDown")
            if Suite.IsReadable(callback) and type(callback) == "function" then callback(router, button) end
        end
    end

    frame:HookScript("OnShow", function() self:PlaceWindow(name, frame); self:Schedule(record, "Show") end)
    frame:HookScript("OnHide", function()
        record.titleClick = nil
        self:StopDrag(record, true)
        self:Schedule(record, "Hide")
    end)
    frame:HookScript("OnSizeChanged", function() self:PlaceWindow(name, frame); self:Schedule(record, "Size") end)
    frame:HookScript("OnMouseUp", ResetClick)
    hooksecurefunc(frame, "SetPoint", function() self:PlaceWindow(name, frame); self:Schedule(record, "Point") end)
    hooksecurefunc(frame, "SetScale", function() self:PlaceWindow(name, frame); self:Schedule(record, "Scale") end)
    self:ApplyRecord(record)
end

function Windows:WatchWindow(name, frame)
    if not Suite.db.windowTools or InCombatLockdown() then return end
    if name == "BankFrame" and not Suite.LiveBankReady() then return end
    if not frame or frame.foreverMeter or (frame.IsForbidden and frame:IsForbidden()) then return end
    if not self.watched[frame] then
        self.watched[frame] = true
        frame:HookScript("OnShow", function()
            self:PlaceWindow(name, frame)
            if not self.tracked[name] then self:QueueDiscovery() end
        end)
    end
    if frame:IsShown() then self:Track(name, frame) end
end

function Windows:Discover()
    if not Suite.db.windowTools or InCombatLockdown() then return end
    for _, name in ipairs(self.names) do
        self:WatchWindow(name, _G[name])
    end
    self:WatchWindow("WoWForeverSuiteBankView", Suite.OfflineBank and Suite.OfflineBank.frame)
    for name in pairs(UIPanelWindows or {}) do
        self:WatchWindow(name, _G[name])
    end
end

function Windows:ResetAll()
    Suite.AfterCombat("windowReset", function()
        -- Keep the character SavedVariables table bound during a global reset.
        for name in pairs(self.positions) do self.positions[name] = nil end
        for _, record in pairs(self.tracked) do self:Restore(record); record.wasApplied = false end
        if Suite.OfflineBank then Suite.OfflineBank:PlaceView(true) end
        if UpdateContainerFrameAnchors then UpdateContainerFrameAnchors() end
        Suite.Print("This character's saved window positions and sizes reset.")
    end)
end

function Windows:Apply()
    if not self.events and Suite.db.windowTools then
        self.events = CreateFrame("Frame")
        self.events:SetScript("OnEvent", function(_, event, addon)
            if event == "PLAYER_REGEN_DISABLED" then self:Pause(); return end
            if event == "ADDON_LOADED" and Suite.IsReadable(addon) and addon == "Blizzard_TimeManager" then
                -- Native toggles can show these immediately after LoadAddOn returns.
                -- Watch their hidden frames now so the first show restores saved placement.
                self:WatchWindow("TimeManagerFrame", TimeManagerFrame)
                self:WatchWindow("StopwatchFrame", StopwatchFrame)
            end
            if event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
                for _, record in pairs(self.tracked) do self:Schedule(record) end
            end
            self:QueueDiscovery()
        end)
        if type(ShowUIPanel) == "function" then
            hooksecurefunc("ShowUIPanel", function(frame)
                if Suite.IsReadable(frame) and frame and frame.GetName then self:PlaceWindow(frame:GetName(), frame) end
                self:QueueDiscovery()
            end)
        end
        if FramePositionDelegate and type(FramePositionDelegate.UpdateUIPanelPositions) == "function" then
            hooksecurefunc(FramePositionDelegate, "UpdateUIPanelPositions", function() self:HoldWindowPositions() end)
        elseif type(UpdateUIPanelPositions) == "function" then
            hooksecurefunc("UpdateUIPanelPositions", function() self:HoldWindowPositions() end)
        end
        for _, functionName in ipairs({ "ToggleAllBags", "OpenAllBags", "ToggleBag", "OpenBag" }) do
            if type(_G[functionName]) == "function" then hooksecurefunc(functionName, function()
                self:QueueDiscovery()
            end) end
        end
        if type(UpdateContainerFrameAnchors) == "function" then
            hooksecurefunc("UpdateContainerFrameAnchors", function()
                if not Suite.db.windowTools then return end
                -- Settle after the complete native pass, before the opening call can render.
                -- Later header/discovery work still shares the next-frame worker.
                self:HoldBagPositions()
                self:QueueDiscovery()
            end)
        end
    end
    if self.events then
        self.events:UnregisterAllEvents()
        if Suite.db.windowTools then
            self.events:RegisterEvent("ADDON_LOADED")
            self.events:RegisterEvent("BANKFRAME_OPENED")
            self.events:RegisterEvent("BANK_TABS_CHANGED")
            self.events:RegisterEvent("PLAYER_REGEN_DISABLED")
            self.events:RegisterEvent("PLAYER_ENTERING_WORLD")
            self.events:RegisterEvent("DISPLAY_SIZE_CHANGED")
            self.events:RegisterEvent("UI_SCALE_CHANGED")
        end
    end
    self:CancelTimer()
    self.discoverPending = Suite.db.windowTools or nil
    for _, record in pairs(self.tracked) do
        if record.hideTimer then record.hideTimer:Cancel(); record.hideTimer = nil end
        if record.headerTimer then record.headerTimer:Cancel(); record.headerTimer = nil end
        self:StopDrag(record, true)
        record.queued = true
    end
    -- Preference changes apply immediately outside combat, including disable.
    Suite.AfterCombat("windowWork", self.flush)
end
