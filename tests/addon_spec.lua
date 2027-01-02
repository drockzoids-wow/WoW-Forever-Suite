-- Behavioral tests with explicit WoW API substitutes. The actual client remains the UI authority.
unpack = table.unpack or unpack
local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local combat = false
local controlDown = false
local cursorX, cursorY = 0, 0
function GetCursorPosition() return cursorX, cursorY end
local queued = {}
local frames = {}
local function Frame(name)
    local frame = {
        name = name, width = 0, height = 0, scale = 1, lines = {}, children = {},
        RegisterEvent = function() end, UnregisterEvent = function() end, UnregisterAllEvents = function() end,
        SetScript = function(self, event, callback) self[event] = callback end,
        HookScript = function(self, event, callback)
            local original = self[event]
            self[event] = function(...)
                if original then original(...) end
                callback(...)
            end
        end,
        SetShown = function(self, shown) self.shown = shown end,
        IsShown = function(self) return self.shown == true end,
        IsVisible = function(self) return self.shown == true end,
        Show = function(self) self.shown = true end, Hide = function(self) self.shown = false end,
        GetName = function(self) return self.name end,
        GetObjectType = function(self) return self.objectType or "Frame" end,
        GetScript = function(self, event) return self[event] end,
        HasScript = function() return true end,
        SetWidth = function(self, width) self.width = width end,
        SetHeight = function(self, height) self.height = height end,
        SetSize = function(self, width, height) self.width, self.height = width, height end,
        SetPoint = function(self, ...) self.point = { ... } end,
        ClearAllPoints = function(self) self.point = nil end,
        GetPoint = function(self) return unpack(self.point) end,
        GetNumPoints = function(self) return self.point and 1 or 0 end,
        GetWidth = function(self) return self.width end, GetHeight = function(self) return self.height end,
        GetScale = function(self) return self.scale end,
        GetEffectiveScale = function(self) return self.scale * (self.parent and self.parent:GetEffectiveScale() or 1) end,
        SetScale = function(self, scale) self.scale = scale end,
        GetCenter = function(self) return self.centerX or 500, self.centerY or 400 end,
        GetRect = function(self)
            if self.rect then return unpack(self.rect) end
            return (self.centerX or 500) - self.width / 2, (self.centerY or 400) - self.height / 2, self.width, self.height
        end,
        GetChildren = function(self) return unpack(self.children) end,
        GetHitRectInsets = function(self) return unpack(self.insets or { 0, 0, 0, 0 }) end,
        SetHitRectInsets = function(self, ...) self.insets = { ... } end,
        IsMouseClickEnabled = function(self) return self.mouseEnabled == true end,
        GetFrameStrata = function() return "MEDIUM" end, GetFrameLevel = function(self) return self.frameLevel or 5 end,
        GetParent = function(self) return self.parent end,
        IsMovable = function(self) return self.movable == true end,
        StartMoving = function(self) self.moving = true end,
        StopMovingOrSizing = function(self) self.moving = false end,
        AddDoubleLine = function(self, label, value) self.lines[#self.lines + 1] = { label, value } end,
        AddLine = function(self, text) self.lines[#self.lines + 1] = { text } end,
        SetText = function(self, text) self.text = text; if self.fontString then self.fontString:SetText(text) end end,
        SetFontString = function(self, font) self.fontString = font end,
        GetFontString = function(self) return self.fontString end,
        SetCheckedTexture = function(self, texture) self.checkedTexture = texture end,
        SetAlpha = function(self, alpha) self.alpha = alpha end,
        GetText = function(self) return self.text or "" end,
        SetEnabled = function(self, enabled)
            local previous = self.enabled ~= false
            self.enabled = enabled
            local handler = enabled and self.OnEnable or self.OnDisable
            if previous ~= (enabled == true) and handler then handler(self) end
        end,
        IsEnabled = function(self) return self.enabled ~= false end,
        SetChecked = function(self, checked) self.checked = checked end,
        GetChecked = function(self) return self.checked end,
        SetMultiLine = function() end, SetAutoFocus = function() end, ClearFocus = function() end,
        SetTextInsets = function(self, ...) self.textInsets = { ... } end,
        SetVerticalScroll = function(self, value)
            self.verticalScroll = value
            if self.OnVerticalScroll then self.OnVerticalScroll(self, value) end
        end,
        SetParent = function(self, parent) self.parent = parent end,
        SetNumeric = function(self, numeric) self.numeric = numeric end,
        SetMaxLetters = function(self, count) self.maxLetters = count end,
        SetScrollChild = function(self, child) self.scrollChild = child end,
        SetTextColor = function(self, ...) self.textColor = { ... } end,
        SetDrawLayer = function(self, layer, sublevel) self.drawLayer, self.drawSublevel = layer, sublevel end,
        SetFont = function(self, font, size, flags)
            -- Unlike FontString, this client's EditBox requires the flags argument.
            if self.objectType == "EditBox" then assert(type(flags) == "string", "EditBox:SetFont requires font flags") end
            self.fontPath, self.fontSize, self.fontFlags = font, size, flags
            return true
        end,
        SetJustifyH = function(self, justify) self.justifyH = justify end, SetJustifyV = function() end,
        SetWordWrap = function(self, wrap) self.wordWrap = wrap end,
        SetNonSpaceWrap = function() end,
        GetUnboundedStringWidth = function(self) return #(self.text or "") * (self.fontSize or 10) * 0.5 end,
        GetStringHeight = function(self)
            local lines = self.wordWrap and math.max(1, math.ceil(self:GetUnboundedStringWidth() / math.max(1, self.width))) or 1
            return lines * ((self.fontSize or 10) + 2)
        end,
        SetBackdrop = function(self, backdrop) self.backdrop = backdrop end,
        SetBackdropColor = function(self, r, g, b, a) self.backdropAlpha = a end,
        SetBackdropBorderColor = function(self, ...) self.borderColor = { ... } end, SetColorTexture = function() end,
        SetTexture = function(self, texture) self.texture = texture end,
        SetBlendMode = function(self, mode) self.blendMode = mode end,
        SetVertexColor = function(self, ...) self.vertexColor = { ... } end,
        SetHighlightTexture = function(self, texture) self.highlightTexture = texture end,
        SetPushedTexture = function(self, texture) self.pushedTexture = texture end,
        SetThickness = function(self, thickness) self.thickness = thickness end,
        SetStartPoint = function(self, ...) self.startPoint = { ... } end,
        SetEndPoint = function(self, ...) self.endPoint = { ... } end,
        SetAllPoints = function(self, target) self.allPoints = target or true end,
        AddMaskTexture = function(self, mask) self.maskTexture = mask end,
        SetToplevel = function(self, enabled) assert(not InCombatLockdown(), "top-level setup defers in combat"); self.topLevel = enabled end,
        Raise = function(self) assert(not InCombatLockdown(), "window raising defers in combat"); self.raises = (self.raises or 0) + 1 end,
        SetFrameStrata = function(self, strata) self.strata = strata end,
        SetFrameLevel = function(self, level) self.frameLevel = level end,
        SetClampedToScreen = function(self, clamped) self.clamped = clamped end,
        IsClampedToScreen = function(self) return self.clamped == true end,
        SetMovable = function(self, movable) self.movable = movable end,
        EnableMouse = function(self, enabled) self.mouseEnabled = enabled end,
        EnableMouseWheel = function(self, enabled) self.wheelEnabled = enabled end,
        RegisterForDrag = function() end, RegisterForClicks = function(self, ...) self.clicks = { ... } end,
        SetAttribute = function(self, key, value)
            self.attributes = self.attributes or {}
            self.attributes[key] = value
        end,
    }
    frame.CreateFontString = function(_, _, layer)
        local text = Frame()
        text.drawLayer = layer
        return text
    end
    frame.CreateTexture = function()
        local texture = Frame()
        texture.SetTexCoord = function(self, ...) self.texCoords = { ... } end
        texture.SetRotation = function(self, radians) self.rotation = radians end
        return texture
    end
    frame.CreateLine = function() return Frame() end
    frame.CreateMaskTexture = function() return Frame() end
    frame.SetOrientation = function(self, orientation) self.orientation = orientation end
    frame.SetMinMaxValues = function(self, low, high) self.low, self.high = low, high end
    frame.SetValueStep = function(self, step) self.step = step end
    frame.SetObeyStepOnDrag = function(self, obey) self.obeyStep = obey end
    frame.SetThumbTexture = function(self, texture) self.thumb = type(texture) == "table" and texture or Frame() end
    frame.GetThumbTexture = function(self) return self.thumb end
    frame.SetValue = function(self, value) self.value = value; if self.OnValueChanged then self.OnValueChanged(self, value) end end
    frame.SetShadowColor = function(self, ...) self.shadowColor = { ... } end
    frame.SetShadowOffset = function(self, ...) self.shadowOffset = { ... } end
    return frame
end
function CreateFrame(kind, name, parent)
    local frame = Frame(name)
    frame.objectType = kind
    frame.parent = parent
    if parent and parent.children then parent.children[#parent.children + 1] = frame end
    if parent and parent.GetFrameLevel then frame.frameLevel = parent:GetFrameLevel() + 1 end
    frames[#frames + 1] = frame
    return frame
end
function InCombatLockdown() return combat end
function issecretvalue(value) return type(value) == "table" and value.secret == true end
function canaccessvalue(value) return not issecretvalue(value) end
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
SlashCmdList = {}
C_Timer = { After = function(_, callback) queued[#queued + 1] = callback end }
C_Timer.NewTimer = function(_, callback)
    local timer = { Cancel = function(self) self.cancelled = true end }
    queued[#queued + 1] = function() if not timer.cancelled then callback() end end
    return timer
end
function hooksecurefunc(target, method, callback)
    if type(target) == "string" then callback, method, target = method, target, _G end
    local original = target[method]
    local function Pack(...) return { n = select("#", ...), ... } end
    target[method] = function(...)
        local result = original and Pack(original(...))
        callback(...)
        if result then return unpack(result, 1, result.n) end
    end
end
function IsControlKeyDown() return controlDown end
function GetTime() return 20 end
function UnitLevel() return 30 end
function UnitIsUnit(unit, other) return unit == other end
function UnitIsPlayer() return true end
function UnitGUID(unit) return "guid:" .. unit end
function CanInspect() return true end
local inspectRequests = 0
function NotifyInspect() inspectRequests = inspectRequests + 1 end
C_PaperDollInfo = { GetInspectItemLevel = function() return 0 end }
local equipment = {}
function GetInventoryItemLink(_, slot) return equipment[slot] end

local items = {
    old = { level = 12, equip = "INVTYPE_HEAD", stats = { ITEM_MOD_INTELLECT_SHORT = 3 }, usable = true },
    better = { level = 20, equip = "INVTYPE_HEAD", stats = { ITEM_MOD_INTELLECT_SHORT = 8 }, usable = true },
    worse = { level = 25, equip = "INVTYPE_HEAD", stats = { ITEM_MOD_INTELLECT_SHORT = 2 }, usable = true },
    future = { level = 30, required = 40, equip = "INVTYPE_HEAD", stats = { ITEM_MOD_INTELLECT_SHORT = 20 }, usable = true },
    ring = { level = 20, equip = "INVTYPE_FINGER", stats = { ITEM_MOD_INTELLECT_SHORT = 6 }, usable = true },
    ring1 = { level = 25, equip = "INVTYPE_FINGER", stats = { ITEM_MOD_INTELLECT_SHORT = 9 }, usable = true },
    ring2 = { level = 12, equip = "INVTYPE_FINGER", stats = { ITEM_MOD_INTELLECT_SHORT = 3 }, usable = true },
    weapon = { level = 25, equip = "INVTYPE_2HWEAPON", stats = { ITEM_MOD_INTELLECT_SHORT = 12 }, usable = true },
    forbidden = { level = 25, equip = "INVTYPE_HEAD", stats = { ITEM_MOD_INTELLECT_SHORT = 12 }, usable = false },
}
C_Item = {
    GetItemInfo = function(item)
        local data = items[item]
        if not data then return nil end
        return item, item, 2, data.level, data.required or 1, "Armor", "Cloth", 1, data.equip, 1, 0, 4, 1
    end,
    GetDetailedItemLevelInfo = function(item) return items[item] and items[item].level end,
    GetItemInfoInstant = function() return 999 end,
    RequestLoadItemDataByID = function() end,
    GetItemStats = function(item) return items[item] and items[item].stats end,
    IsUsableItem = function(item) return items[item] and items[item].usable end,
}

local Suite = {}
for _, file in ipairs(WFS_TEST_FILES) do
    assert(loadfile("src/WoWForeverSuite/" .. file))("WoWForeverSuite", Suite)
end
Suite.db = Suite.InitializeDB(nil)
Suite.Macros:Initialize(nil)
equal(Suite.db.squareMinimap, false, "features start off")
equal(Suite.db.windowTools, false, "window tools start off")
local saved = { scorePreset = "invalid", itemLevels = true, windowPositions = "corrupt" }
Suite.InitializeDB(saved)
equal(saved.itemLevels, true, "preserve valid saved preference")
equal(saved.scorePreset, nil, "retire removed comparison preset")
equal(next(Suite.Windows:InitializeCharacter(saved.windowPositions)), nil, "repair invalid character window data")
local retired = Suite.InitializeDB({questLocations=true,questNameplates=true,questRecordLocations=true,
    questLocationHidden={[7]=true},questKnowledge={schema=1,entries={[7]={mapID=101,x=0.2,y=0.3,title="Old giver"}}},
    autoQuestPickup=true,autoQuestTurnIn=true,autoVendor=true,questItemButton=true,questTrackerSkin=true})
for _,key in ipairs({"questLocations","questNameplates","questRecordLocations","questLocationHidden","questKnowledge"}) do
    equal(retired[key],nil,"removed quest guidance data is retired: "..key)
    equal(Suite.defaults[key],nil,"removed quest guidance has no default: "..key)
    equal(Suite.Profiles:Settings({[key]=true})[key],nil,"removed quest guidance is absent from profile settings: "..key)
end
for _,key in ipairs({"autoQuestPickup","autoQuestTurnIn","autoVendor","questItemButton","questTrackerSkin"}) do
    equal(retired[key],true,"removing quest guidance preserves existing preference: "..key)
end

equal(Suite.IsReadable({ secret = true }), false, "secret values rejected")
assert(loadfile("tests/core_spec.lua"))(Suite, equal)
assert(loadfile("tests/auto_thanks_spec.lua"))(Suite, equal)
assert(loadfile("tests/test_diagnostics_spec.lua"))(Suite, equal)
equal(SLASH_WFSLEGACY1, "/wfslegacy", "Legacy Points command registered in all builds")
assert(loadfile("tests/legacy_guide_spec.lua"))(Suite, equal)

local calls = 0
combat = true
Suite.AfterCombat("same", function() calls = calls + 10 end)
Suite.AfterCombat("same", function() calls = calls + 1 end)
equal(calls, 0, "defer combat changes")
combat = false
frames[1].OnEvent(frames[1], "PLAYER_REGEN_ENABLED")
equal(calls, 1, "coalesce stale combat changes")
do
    local oldTimer, nextFrame, ran = C_Timer, nil, 0
    C_Timer = { After = function(_, callback) nextFrame = callback end }
    combat = true
    Suite.AfterCombat("trainingLevelUp", function() ran = ran + 1 end)
    Suite.AfterCombat("worldMap", function() ran = ran + 10 end)
    Suite.AfterCombat("trainingIcons", function() error("cancelled") end)
    combat = false
    frames[1].OnEvent(frames[1], "PLAYER_REGEN_ENABLED")
    equal(ran, 0, "cosmetic updates leave the exit frame")
    Suite.pending.trainingIcons = nil
    nextFrame()
    equal(ran, 1, "one deferred operation per timer")
    combat = true
    nextFrame()
    equal(ran, 1, "reentry preserves pending work")
    Suite.AfterCombat("worldMap", function() ran = ran + 2 end)
    combat = false
    frames[1].OnEvent(frames[1], "PLAYER_REGEN_ENABLED")
    nextFrame()
    equal(ran, 3, "replacement wins after combat")
    combat = true
    Suite.AfterCombat("borderTheme", function() ran = ran + 10 end)
    combat = false
    frames[1].OnEvent(frames[1], "PLAYER_REGEN_ENABLED")
    local oldFrame = nextFrame
    combat = true
    Suite.AfterCombat("borderTheme", function() ran = ran + 1 end)
    combat = false
    frames[1].OnEvent(frames[1], "PLAYER_REGEN_ENABLED")
    oldFrame()
    equal(ran, 3, "stale timer cannot run another combat exit's queue")
    nextFrame()
    equal(ran, 4, "fresh exit releases the latest visual update once")
    local items, savedButtons, savedUpdate, enabled = Suite.Items, Suite.Items.buttons, Suite.Items.Update, Suite.db.itemLevels
    Suite.db.itemLevels, items.buttons, combat = true, {}, true
    for i = 1, 26 do
        local button, record = Frame(), {}
        items.buttons[button] = record
        items:Update(button, record)
        items:Update(button, record)
        equal(Suite.pending[button], nil, "item decisions share a single job")
    end
    local labels = 0
    items.Update = function() labels = labels + 1 end
    combat = false
    frames[1].OnEvent(frames[1], "PLAYER_REGEN_ENABLED")
    equal(labels, 0, "cosmetic labels leave the exit frame")
    nextFrame()
    equal(labels, 12, "first batch is bounded")
    nextFrame(); nextFrame()
    equal(labels, 26, "each button runs once")
    equal(items.pendingLabels, nil, "completed queue releases buttons")
    items.buttons, items.Update, Suite.db.itemLevels = savedButtons, savedUpdate, enabled
    C_Timer = oldTimer
end
do
    local modules, handler, previous = Suite.modules, geterrorhandler, Suite.lastFailedOperation
    local reported, applied, attempted = {}, 0, 0
    geterrorhandler = function() return function(message) reported[#reported+1] = message end end
    Suite.FailingTestModule = { Apply = function() error("test apply error") end }
    Suite.modules = { Suite.FailingTestModule, { Apply = function() applied = applied + 1 end } }
    Suite.Apply()
    equal(applied, 1, "module failure does not block later modules")
    equal(Suite.lastFailedOperation, "FailingTestModule", "diagnostics identify failed module")
    equal(reported[1]:find("test apply error", 1, true) ~= nil, true, "original Lua error reaches the client")
    combat = true
    for i = 1, 3 do
        local key = i == 3 and {} or "test" .. i
        Suite.AfterCombat(key, function()
            attempted = attempted + 1
            if attempted == 1 or type(key) == "table" then error("test deferred error") end
        end)
    end
    combat = false
    frames[1].OnEvent(frames[1], "PLAYER_REGEN_ENABLED")
    equal(attempted, 3, "all queued callbacks run once even if the first fails")
    equal(#reported >= 2, true, "deferred error reaches the client")
    equal(next(Suite.pending), nil, "failed callbacks are not silently retried")
    Suite.modules, geterrorhandler, Suite.lastFailedOperation = modules, handler, previous
    Suite.FailingTestModule = nil
end

equal(Suite.Items:GetInfo({ secret = true }), nil, "secret item identifiers not passed to APIs")
equipment[1] = "old"
equipment[11], equipment[12] = nil, nil
equipment[4], equipment[19] = "future", "future"
local average, count = Suite.Tooltips:EquippedLevel()
equal(average, 12, "average excludes shirt and tabard")
equal(count, 1, "equipped average reports contributing count")

local tooltip = Frame()
tooltip.shown = true
local record = {}
Suite.Tooltips.records[tooltip] = record
Suite.db.playerItemLevel = true
combat = true
Suite.Tooltips:RequestInspect(tooltip, record, "target", "guid:target")
equal(#queued, 0, "no inspect scheduled in combat")
combat = false
Suite.Tooltips:RequestInspect(tooltip, record, "target", "guid:target")
Suite.Tooltips.records[tooltip] = {}
for _, callback in ipairs(queued) do callback() end
equal(inspectRequests, 0, "hover change cancels delayed inspect")

UIParent = { GetEffectiveScale = function() return 1 end, GetWidth = function() return 1000 end, GetHeight = function() return 800 end }
local window = {
    GetCenter = function() return 300, 200 end, GetEffectiveScale = function() return 2 end,
    GetScale = function() return 2 end,
}
local position = Suite.Windows:CapturePosition(window)
equal(position.x, 0.1, "save horizontal position independently of scale")
equal(position.y, 0, "save vertical position independently of scale")
equal(position.scale, 2, "save original window scale")
window.GetWidth = function() return 300 end
window.GetHeight = function() return 200 end
window.SetScale = function() end
window.ClearAllPoints = function() end
window.SetPoint = function(self, ...) self.appliedPoint = { ... } end
window.IsShown = function() return true end
window.GetFrameStrata = function() return "MEDIUM" end
window.GetFrameLevel = function() return 5 end
window.GetRect = function() return 100, 100, 300, 200 end
local windowRecord = { name = "Sample", frame = window, handles = {} }
Suite.db.windowTools = true
Suite.Windows.positions.Sample = { x = 0.49, y = 0.49, scale = 1 }
Suite.Windows:ApplyRecord(windowRecord)
equal(window.appliedPoint[4], 100, "clamp window horizontally to the screen")
equal(window.appliedPoint[5], 100, "clamp window vertically to the screen")
equal(windowRecord.handle:IsShown(), true, "movement is available without unlocking")
equal(windowRecord.handle.wheelEnabled, true, "header wheel resizing is available without unlocking")
equal(windowRecord.handle.strata, "MEDIUM", "controls follow the window's render layer")
do
    local anchors, rects = window.appliedPoint, windowRecord.headerRects
    window.GetNumPoints = function() return 1 end
    window.GetPoint = function() return unpack(anchors) end
    Suite.Windows:ApplyRecord(windowRecord)
    equal(window.appliedPoint, anchors, "unchanged native anchor is not reapplied")
    equal(windowRecord.headerRects, rects, "unchanged header geometry retains its rectangles")
    anchors[4] = 0
    Suite.Windows:ApplyRecord(windowRecord)
    equal(window.appliedPoint[4], 100, "native anchor changes still restore saved placement")
    window.GetNumPoints, window.GetPoint = nil, nil
end
combat = true
window.appliedPoint = nil
Suite.Windows:ApplyRecord(windowRecord)
equal(window.appliedPoint, nil, "never reanchor a window during combat")
Suite.pending = {}
combat = false

queued = {}
ContainerFrameCombinedBags = Frame("ContainerFrameCombinedBags")
ContainerFrameCombinedBags:SetSize(300, 200)
ContainerFrameCombinedBags:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -30, 30)
ContainerFrameCombinedBags:Show()
ContainerFrame2 = Frame("ContainerFrame2")
ContainerFrame2:SetSize(180, 200)
ContainerFrame2:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -330, 30)
Suite.Windows:Discover()
local bag = Suite.Windows.tracked.ContainerFrameCombinedBags
equal(bag.handle:IsShown(), true, "combined bag is immediately movable")
equal(Suite.Windows.tracked.ContainerFrame2, nil, "hidden bag waits for its first show")
ContainerFrame2:Show()
ContainerFrame2.OnShow(ContainerFrame2)
local callbacks = queued; queued = {}
for _, callback in ipairs(callbacks) do callback() end
equal(Suite.Windows.tracked.ContainerFrame2.handle:IsShown(), true, "individual bag is movable on first open")
bag.frame.centerX, bag.frame.centerY = 650, 450
bag.handle.OnDragStart(bag.handle, "LeftButton")
equal(bag.frame.moving, true, "bag drag starts without an edit mode")
bag.handle.OnDragStop(bag.handle)
equal(Suite.Windows.positions[bag.name].x, 0.15, "bag drag saves its position")
equal(bag.frame:IsMovable(), false, "drag restores the prior native movable flag")
bag.handle.OnMouseUp(bag.handle, "RightButton")
equal(Suite.Windows.positions[bag.name] ~= nil, true, "ordinary right-click keeps saved layout")
controlDown = true
bag.handle.OnMouseUp(bag.handle, "LeftButton")
equal(Suite.Windows.positions[bag.name] ~= nil, true, "Ctrl-left-click keeps saved layout")
bag.frame:SetScale(1.3)
bag.handle.OnMouseUp(bag.handle, "RightButton")
equal(Suite.Windows.positions[bag.name], nil, "Ctrl-right-click resets saved layout")
equal(bag.frame:GetScale(), 1, "Ctrl-right-click restores default size")
equal(bag.frame.point[1], "BOTTOMRIGHT", "Ctrl-right-click restores default anchor")
Suite.Windows.positions[bag.name] = { x = 0.1, y = 0.1, scale = 1.2 }
bag.frame.OnMouseUp(bag.frame, "RightButton")
equal(Suite.Windows.positions[bag.name], nil, "window background supports Ctrl-right-click reset")
Suite.Windows.positions[bag.name] = { x = 0.15, y = 0.05, scale = 1.2 }
Suite.Windows:ApplyRecord(bag)
bag.frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -30, 30)
callbacks = queued; queued = {}
for _, callback in ipairs(callbacks) do callback() end
equal(bag.frame.point[1], "CENTER", "bag manager reflow preserves saved position")
equal(bag.frame:GetScale(), 1.2, "bag manager reflow preserves saved size")
combat = true
bag.handle.OnMouseUp(bag.handle, "RightButton")
equal(Suite.Windows.positions[bag.name] ~= nil, true, "reset waits for combat to finish")
combat = false
frames[1].OnEvent(frames[1], "PLAYER_REGEN_ENABLED")
equal(Suite.Windows.positions[bag.name], nil, "deferred Ctrl-right-click reset applies after combat")
controlDown = false
ContainerFrameCombinedBags, ContainerFrame2 = nil, nil

-- Model the real header controls as separate frames, including an anonymous bag menu router.
local function HeaderPoint(record, x, y)
    for _, rect in ipairs(record.headerRects) do
        if x >= rect.left and x <= rect.right and y >= rect.bottom and y <= rect.top then return true end
    end
    return false
end
local function HeaderWindow(name, width, height)
    local frame = CreateFrame("Frame", name, UIParent)
    frame:SetSize(width, height)
    frame.rect = { 100, 100, width, height }
    frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
    frame:Show()
    return frame
end
local function HeaderChild(parent, root, x, y, width, height, clickable)
    local child = CreateFrame(clickable and "Button" or "Frame", nil, parent)
    child.rect = { root.rect[1] + x, root.rect[2] + root.height + y, width, height }
    child:EnableMouse(clickable)
    child:Show()
    return child
end
local function FlushTimers()
    local callbacks = queued; queued = {}
    for _, callback in ipairs(callbacks) do callback() end
end
queued = {}
do
    local map = HeaderWindow("MapHeaderFixture", 400, 200)
    map.ScrollContainer = HeaderChild(map, map, 0, -200, 400, 155, false)
    local pin = HeaderChild(map.ScrollContainer, map, 50, -24, 30, 20, true)
    local control = HeaderChild(map, map, 120, -24, 30, 20, true)
    local record = { name = "WorldMapFrame", frame = map }
    Suite.Windows:HeaderRects(record)
    equal(record.headerWatched[pin], nil, "off-header map canvas pins do not install hooks")
    equal(record.headerWatched[control] ~= nil, true, "map title controls remain watched")
    map.ScrollContainer.rect[4] = 200
    Suite.Windows:HeaderRects(record)
    equal(record.headerWatched[pin] ~= nil, true, "overlapping map canvas resumes full exclusion")
end
local standard = HeaderWindow("HeaderTest", 400, 200)
standard.CloseButton = HeaderChild(standard, standard, 355, -31, 30, 30, true)
local title = HeaderChild(standard, standard, 0, -32, 400, 32, false)
title:EnableMouse(true) -- Native layout frames can capture input without being controls.
title:SetFrameLevel(510) -- Matches Blizzard's portrait/title templates.
local titleControl = HeaderChild(title, standard, 130, -24, 30, 20, true)
titleControl.insets = { -4, -4, -3, -3 }
local closeClicks = 0
standard.CloseButton:SetScript("OnClick", function() closeClicks = closeClicks + 1; standard:Hide() end)
Suite.Windows:Track("HeaderTest", standard)
local nativeHeader = Suite.Windows.tracked.HeaderTest
do
    local clock, count = GetTime, standard.GetNumChildren
    GetTime = function() return 50 end
    standard.GetNumChildren = function() return 3 end
    Suite.Windows:ApplyRecord(nativeHeader)
    Suite.Windows:Schedule(nativeHeader, "Point")
    local verification = nativeHeader.headerTimer
    equal(type(verification), "table", "an unchanged parent gets one trailing header check")
    for i = 1, 20 do Suite.Windows:Schedule(nativeHeader, "Scale") end
    equal(nativeHeader.headerTimer, verification, "parent hook bursts reuse the trailing check")
    equal(nativeHeader.queued, nil, "stable parent hooks avoid next-frame scans")
    local oldName = nativeHeader.name
    nativeHeader.name = "ContainerFrameCombinedBags"
    Suite.Windows:Schedule(nativeHeader, "Point")
    Suite.Windows:Schedule(nativeHeader)
    equal(nativeHeader.queued, nil, "combined bag can reuse unchanged header on rediscovery")
    equal(nativeHeader.headerTimer, verification, "combined bag keeps a trailing check")
    GetTime = function() return 60 end
    Suite.Windows:Schedule(nativeHeader, "Child", "Point", true)
    equal(nativeHeader.queued, nil, "verified child geometry coalesces even after an idle interval")
    equal(nativeHeader.headerTimer, verification, "repeated placements cannot postpone a pending verification")
    Suite.Windows:Schedule(nativeHeader, "Child", "Hide")
    local hide = nativeHeader.hideTimer
    equal(type(hide), "table", "a combined child hide briefly defers free header space")
    Suite.Windows:Schedule(nativeHeader, "Child", "Hide")
    equal(nativeHeader.hideTimer, hide, "child hides share one delayed walk")
    Suite.Windows:Schedule(nativeHeader, "Child", "Show")
    equal(hide.cancelled, true, "returning controls cancel the hide walk")
    equal(nativeHeader.queued, true, "newly visible controls force an immediate layout")
    nativeHeader.name = oldName
    Suite.Windows:Schedule(nativeHeader, "Child")
    equal(nativeHeader.queued, true, "a changed child bypasses the parent cache")
    equal(verification.cancelled, true, "a live header refresh supersedes the trailing check")
    GetTime, standard.GetNumChildren = clock, count
    FlushTimers()
end
equal(HeaderPoint(nativeHeader, 30, -15), true, "blank native title space is draggable")
equal(HeaderPoint(nativeHeader, 370, -15), false, "close button is excluded from dragging")
equal(HeaderPoint(nativeHeader, 140, -15), false, "nested header controls are excluded")
equal(HeaderPoint(nativeHeader, 125, -15), false, "expanded native hit rectangles remain clickable")
equal(HeaderPoint(nativeHeader, 30, 5), false, "no separate drag bar above the window")
equal(nativeHeader.handle.backdrop, nil, "header drag area has no visible panel decoration")
equal(nativeHeader.resize, nil, "no separate resize grip is created")
equal(nativeHeader.handle:GetParent(), standard, "header input is parented to the moved window")
equal(nativeHeader.handle:GetFrameLevel() > title:GetFrameLevel(), true, "header input is above the native title frame")
local unlaidOut = HeaderChild(standard, standard, 0, 0, 0, 0, true)
unlaidOut.GetRect = function() return nil end
local decoration = HeaderChild(standard, standard, 0, -200, 400, 200, false)
decoration:EnableMouse(true)
decoration:SetFrameLevel(500)
local forbiddenContent = HeaderChild(standard, standard, 0, -200, 400, 120, false)
forbiddenContent.IsForbidden = function() return true end
Suite.Windows:ApplyRecord(nativeHeader)
equal(HeaderPoint(nativeHeader, 30, -15), true, "unlaid-out controls and passive backgrounds do not remove the title drag area")
equal(nativeHeader.handle:GetFrameLevel() > decoration:GetFrameLevel(), true, "header input clears decorative frame layers")
-- Resolve a header event through the same layer competition as the native title frame.
local function HeaderReceiver(record, x, y)
    local receiver, level = nil, -1
    for index, rect in ipairs(record.headerRects) do
        local handle = record.handles[index]
        if handle:IsShown() and x >= rect.left and x <= rect.right and y >= rect.bottom and y <= rect.top
            and handle:GetFrameLevel() > level then receiver, level = handle, handle:GetFrameLevel() end
    end
    if title.mouseEnabled and title:GetFrameLevel() > level then receiver = title end
    return receiver
end
local receiver = HeaderReceiver(nativeHeader, 30, -15)
receiver.OnDragStart(receiver, "LeftButton")
equal(standard.moving, true, "a drag routed above the native title layer moves the actual window")
receiver.OnDragStop(receiver)
equal(standard.moving, false, "routed header drag stops cleanly")
equal(Suite.Windows.positions.HeaderTest ~= nil, true, "routed header drag persists its layout")
nativeHeader.handle.OnMouseWheel(nativeHeader.handle, 1)
equal(standard:GetScale(), 1, "plain header scrolling does not resize")
controlDown = true
nativeHeader.handle.OnMouseWheel(nativeHeader.handle, 1)
equal(math.floor(standard:GetScale() * 100 + 0.5), 105, "Ctrl-scroll up enlarges the window")
equal(Suite.Windows.positions.HeaderTest.scale, standard:GetScale(), "wheel scale is saved immediately")
nativeHeader.handle.OnMouseWheel(nativeHeader.handle, -1)
equal(math.floor(standard:GetScale() * 100 + 0.5), 100, "Ctrl-scroll down reduces the window")
nativeHeader.handle.OnMouseWheel(nativeHeader.handle, 100)
equal(standard:GetScale(), 1.8, "wheel resizing respects the upper scale limit")
nativeHeader.handle.OnMouseWheel(nativeHeader.handle, -100)
equal(standard:GetScale(), 0.55, "wheel resizing respects the lower scale limit")
combat = true
nativeHeader.handle.OnMouseWheel(nativeHeader.handle, 1)
equal(standard:GetScale(), 0.55, "wheel resizing never changes protected geometry during combat")
combat = false
nativeHeader.handle.OnMouseUp(nativeHeader.handle, "RightButton")
equal(standard:GetScale(), 1, "Ctrl-right-click resets wheel sizing to its original scale")
equal(Suite.Windows.positions.HeaderTest, nil, "Ctrl-right-click clears saved wheel layout")
controlDown = false
local modal = HeaderChild(standard, standard, 0, -200, 400, 200, false)
modal.name = "HeaderTestModalBlocker"
modal:EnableMouse(true)
modal:Hide()
Suite.Windows:ApplyRecord(nativeHeader)
modal:Show()
modal.OnShow(modal)
FlushTimers()
equal(#nativeHeader.headerRects, 0, "a newly shown modal blocker disables header input")
modal:Hide()
modal.OnHide(modal)
FlushTimers()
equal(HeaderPoint(nativeHeader, 30, -15), true, "closing a modal blocker restores header input")
standard.CloseButton.OnClick(standard.CloseButton, "LeftButton")
equal(closeClicks, 1, "native close handler remains intact")
equal(standard:IsShown(), false, "native close button still hides its window")
standard:Show()
standard.OnShow(standard)
FlushTimers()
local laterControl = HeaderChild(standard, standard, 225, -24, 30, 20, true)
laterControl:Hide()
Suite.Windows:ApplyRecord(nativeHeader)
equal(HeaderPoint(nativeHeader, 240, -15), true, "hidden header control does not block dragging")
laterControl:Show()
laterControl.OnShow(laterControl)
FlushTimers()
equal(HeaderPoint(nativeHeader, 240, -15), false, "newly shown control regains its clickable space")
laterControl.rect[1] = 385 -- Root-relative x = 285.
laterControl:SetPoint("TOPLEFT", standard, "TOPLEFT", 285, -4)
FlushTimers()
equal(HeaderPoint(nativeHeader, 240, -15), true, "moving a control frees its old header space")
equal(HeaderPoint(nativeHeader, 300, -15), false, "moving a control preserves its new clickable space")
laterControl:Hide()
laterControl.OnHide(laterControl)
FlushTimers()
equal(HeaderPoint(nativeHeader, 300, -15), true, "hiding a control restores its header space")
local scaledControl = HeaderChild(standard, standard, 0, 0, 20, 8, true)
scaledControl.scale = 2
scaledControl.rect = { 140, 138, 20, 8 } -- At x = 180..220 and y = -24..-8 in the root's units.
Suite.Windows:ApplyRecord(nativeHeader)
equal(HeaderPoint(nativeHeader, 200, -15), false, "child control scales are normalized before exclusion")

local calendar = HeaderWindow("CalendarFrame", 659, 624)
HeaderChild(calendar, calendar, 224.5, -36, 32, 32, true)
HeaderChild(calendar, calendar, 396.5, -36, 32, 32, true)
calendar.FilterButton = HeaderChild(calendar, calendar, 526, -44, 106, 24, true)
HeaderChild(calendar, calendar, 628, -49, 32, 32, true)
Suite.Windows:Track("CalendarFrame", calendar)
local calendarHeader = Suite.Windows.tracked.CalendarFrame
equal(HeaderPoint(calendarHeader, 329, -12), true, "calendar month title remains draggable")
equal(HeaderPoint(calendarHeader, 100, -30), true, "calendar side header remains draggable")
equal(HeaderPoint(calendarHeader, 100, -6), false, "calendar drag area follows the raised header shape")
equal(HeaderPoint(calendarHeader, 240, -18), false, "previous month arrow is excluded")
equal(HeaderPoint(calendarHeader, 411, -25), false, "next month arrow is excluded")
equal(HeaderPoint(calendarHeader, 580, -30), false, "calendar filter menu is excluded")
equal(HeaderPoint(calendarHeader, 642, -30), false, "calendar close button is excluded")
calendar:SetScale(1.4)
FlushTimers()
equal(calendarHeader.handle:GetEffectiveScale(), calendar:GetEffectiveScale(), "header drag regions follow the window's scale")
equal(HeaderPoint(calendarHeader, 411, -25), false, "calendar controls stay excluded after resizing")
controlDown = true
calendarHeader.handle.OnMouseWheel(calendarHeader.handle, 1)
equal(math.floor(calendar:GetScale() * 100 + 0.5), 145, "calendar supports header wheel resizing")
controlDown = false
equal(HeaderPoint(calendarHeader, 580, -30), false, "calendar filter remains clear after wheel resizing")

local menuBag = HeaderWindow("MenuBagTest", 520, 500)
menuBag.PortraitButton = HeaderChild(menuBag, menuBag, -5, -47, 50, 52, true)
local menuRouter = HeaderChild(menuBag, menuBag, 35, -21, 461, 20, true)
menuRouter.routeToSibling = "PortraitButton"
local menuClicks = 0
menuRouter:SetScript("OnMouseDown", function() menuClicks = menuClicks + 1 end)
menuBag.CloseButton = HeaderChild(menuBag, menuBag, 490, -31, 30, 30, true)
Suite.Windows:Track("ContainerFrameMenuTest", menuBag)
local menuHeader = Suite.Windows.tracked.ContainerFrameMenuTest
equal(HeaderPoint(menuHeader, 260, -12), true, "bag title supports drag input across its menu router")
equal(HeaderPoint(menuHeader, 260, -30), true, "empty bag header below its menu remains draggable")
equal(HeaderPoint(menuHeader, 20, -12), false, "bag portrait settings remain clickable")
equal(HeaderPoint(menuHeader, 505, -12), false, "bag close button remains clickable")
menuRouter.OnMouseDown(menuRouter, "LeftButton")
equal(menuClicks, 1, "bag title menu keeps its original mouse handler")
cursorX, cursorY = 360, 588
menuHeader.handle.OnMouseDown(menuHeader.handle, "LeftButton")
equal(menuClicks, 1, "bag menu waits for release to distinguish a drag")
menuHeader.handle.OnMouseUp(menuHeader.handle, "LeftButton")
equal(menuClicks, 2, "ordinary bag title click invokes the native menu")
menuHeader.handle.OnMouseUp(menuHeader.handle, "LeftButton")
equal(menuClicks, 2, "a title click is consumed only once")
menuHeader.handle.OnMouseDown(menuHeader.handle, "LeftButton")
menuHeader.handle.OnDragStart(menuHeader.handle, "LeftButton")
equal(menuBag.moving, true, "native bag header starts movement")
menuHeader.handle.OnDragStop(menuHeader.handle)
menuHeader.handle.OnMouseUp(menuHeader.handle, "LeftButton")
equal(menuClicks, 2, "ending a bag drag does not open its menu")
equal(Suite.Windows.positions.ContainerFrameMenuTest ~= nil, true, "native header drag still saves bag placement")
menuHeader.handle.OnMouseDown(menuHeader.handle, "LeftButton")
cursorX = 700
menuHeader.handle.OnMouseUp(menuHeader.handle, "LeftButton")
equal(menuClicks, 2, "releasing outside the title cancels a menu click")
cursorX = 360
menuHeader.handle.OnMouseDown(menuHeader.handle, "LeftButton")
controlDown = true
menuHeader.handle.OnMouseWheel(menuHeader.handle, 1)
equal(math.floor(menuBag:GetScale() * 100 + 0.5), 105, "bag supports header wheel resizing")
controlDown = false
menuHeader.handle.OnMouseUp(menuHeader.handle, "LeftButton")
equal(menuClicks, 2, "wheel resizing cancels a pending menu click")
equal(HeaderPoint(menuHeader, 260, -12), true, "bag title remains draggable after wheel resizing")
cursorX, cursorY = 360 * 1.05, 588 * 1.05
menuHeader.handle.OnMouseDown(menuHeader.handle, "LeftButton")
menuHeader.handle.OnMouseUp(menuHeader.handle, "LeftButton")
equal(menuClicks, 3, "resized bag title menu uses effective cursor coordinates")
controlDown = true
menuHeader.handle.OnMouseDown(menuHeader.handle, "RightButton")
menuHeader.handle.OnMouseUp(menuHeader.handle, "RightButton")
controlDown = false
equal(Suite.Windows.positions.ContainerFrameMenuTest, nil, "Ctrl-right-click resets through the shared bag title")
equal(menuClicks, 3, "bag title reset does not open its menu")
cursorX, cursorY = 360, 588
menuHeader.handle.OnMouseDown(menuHeader.handle, "LeftButton")
menuBag.OnHide(menuBag)
menuHeader.handle.OnMouseUp(menuHeader.handle, "LeftButton")
equal(menuClicks, 3, "closing a bag cancels pending title clicks")
menuHeader.handle.OnMouseDown(menuHeader.handle, "LeftButton")
combat = true
menuHeader.handle.OnMouseUp(menuHeader.handle, "LeftButton")
combat = false
equal(menuClicks, 3, "combat cancels pending bag menu forwarding")
local restricted = HeaderChild(standard, standard, 230, -24, 30, 20, true)
restricted.rect[1] = { secret = true }
Suite.Windows:ApplyRecord(nativeHeader)
equal(#nativeHeader.headerRects, 0, "restricted control geometry leaves the native header untouched")
local anyHeaderShown = false
for _, handle in ipairs(nativeHeader.handles) do if handle:IsShown() then anyHeaderShown = true end end
equal(anyHeaderShown, false, "uncertain header controls cannot be covered by stale drag regions")
queued = {}

-- Start the addon with every feature disabled: there must be no game-window work.
Suite.db = Suite.InitializeDB(nil)
WoWForeverSuiteDB = nil
frames[1].OnEvent(frames[1], "ADDON_LOADED", "WoWForeverSuite")
equal(Suite.loadedSavedVariables, false, "identify first launch or missing saved data")
equal(WoWForeverSuiteDB.schema, 1, "initialize own database")
Suite.Apply()
equal(Suite.Items.initialized, true, "default icon levels install their hooks")
equal(Suite.db.itemTooltipLevels, true, "first launch enables equipment levels in tooltips")
equal(Suite.Minimap.initialized, nil, "disabled minimap creates no UI")

UISpecialFrames = {}
do
    local savedApply = Suite.Apply
    Suite.Apply = function() end
    Suite.db.setupGuide.seen = true
    frames[1].OnEvent(frames[1], "PLAYER_LOGIN")
    equal(Suite.Macros.loginChecked, true, "native login invokes the once-per-load item macro recheck")
    equal(Suite.GUI.frame, nil, "returning login does not allocate the Suite settings panel")
    Suite.Apply = savedApply
    combat = true
    local beforeOpen = #frames
    Suite.GUI:Initialize()
    Suite.GUI:Toggle()
    Suite.GUI:OpenMeters(2)
    Suite.GUI:OpenPage("overview")
    equal(Suite.GUI.frame, nil, "first settings request waits through combat")
    equal(#frames, beforeOpen, "combat settings requests allocate no frames")
    equal(type(Suite.pending.guiOpen), "function", "combat settings requests coalesce")
    combat = false
    frames[1].OnEvent(frames[1], "PLAYER_REGEN_ENABLED")
    equal(Suite.GUI.page, "overview", "latest settings request opens after combat")
    equal(Suite.GUI.frame:IsShown(), true, "deferred first open shows settings")
    local existing, beforeReuse = Suite.GUI.frame, #frames
    Suite.GUI:OpenPage("overview")
    equal(Suite.GUI.frame, existing, "settings retain their original frame on reopening")
    equal(#frames, beforeReuse, "reopening a built page allocates no more frames")
    combat = true; Suite.GUI:Toggle()
    equal(Suite.GUI.frame:IsShown(), false, "an already open panel can still close in combat")
    equal(Suite.pending.guiOpen, nil, "combat close does not queue a delayed reopen")
    combat = false
    Suite.GUI:Select("overview"); Suite.GUI.frame:Hide()
end
Suite.GUI:Initialize()
equal(Suite.GUI.frame.height, 760, "rectangular workspace adds room for content and its footer")
equal(#Suite.GUI.homeCards, 6, "home exposes six navigation shortcuts without duplicate switches")
equal(Suite.GUI.homeToolButtons[1].page, "characters", "home provides direct recorded inventory access")
equal(Suite.GUI.homeCards[6].page, "browse_tools", "home lists the complete tools directory")
Suite.GUI:Select("items")
local frameCount = #frames
frameCount = #frames
Suite.GUI:Select("overview")
equal(#frames, frameCount, "navigation reuses its controls")
Suite.GUI:Toggle()
equal(Suite.GUI.frame:IsShown(), true, "open the custom control panel")
do
    local savedPosition = Suite.db.guiPosition
    assert(loadfile("tests/window_drag_fixture.lua"))(Suite.GUI.frame, equal, "settings")
    Suite.db.guiPosition = savedPosition
end
Suite.GUI:Toggle()
equal(Suite.GUI.frame:IsShown(), false, "close the custom control panel")
local closeButton = Suite.GUI.closeButton
equal(closeButton:GetParent():GetParent(), Suite.GUI.frame, "close button belongs to the drag header")
equal(closeButton:GetFrameLevel() > closeButton:GetParent():GetFrameLevel(), true, "close button receives clicks above the drag header")
equal(closeButton.mouseEnabled, true, "close button accepts mouse input")
equal(closeButton.clicks[1], "LeftButtonUp", "close button accepts a released left click")
Suite.GUI:Toggle()
closeButton.OnClick(closeButton, "LeftButton")
equal(Suite.GUI.frame:IsShown(), false, "clicking X hides the control panel")
Suite.GUI:Toggle()
equal(Suite.GUI.frame:IsShown(), true, "panel can reopen after clicking X")
closeButton.OnClick(closeButton, "LeftButton")

local settingsDB, selectedPage = Suite.db, Suite.GUI.page
Suite.db = nil
Suite.GUI:OpenPage("chat")
equal(Suite.GUI.frame:IsShown(), false, "opening a page before settings load leaves the panel closed")
Suite.db = settingsDB
Suite.GUI:OpenPage("missing")
equal(Suite.GUI.page, selectedPage, "unknown settings page preserves the selected page")
equal(Suite.GUI.frame:IsShown(), false, "unknown settings page cannot open an empty panel")
local openPage, openMeters = Suite.GUI.OpenPage, Suite.GUI.OpenMeters
local openedPage
Suite.GUI.OpenPage = function(_, key) openedPage = key end
Suite.GUI.OpenMeters = function() openedPage = "meters" end
for command, page in pairs({ bags = "bags", macros = "macros", camping = "camping", campfire = "camping",
    actionbars = "actionbars", unitframes = "unitframes", vendor = "vendor", quests = "quests",
    gossip = "quests", loot = "quests", mail = "mail", chat = "chat", meters = "meters", damage = "meters" }) do
    openedPage = nil
    SlashCmdList.WOWFOREVERSUITE("  " .. command:upper() .. "  ")
    equal(openedPage, page, "settings command routes " .. command .. " to its page")
end
Suite.GUI.OpenPage, Suite.GUI.OpenMeters = openPage, openMeters
Suite.GUI:OpenPage("windows")
equal(Suite.GUI.page, "windows", "shared page opener selects the requested settings")
equal(Suite.GUI.frame:IsShown(), true, "shared page opener displays the settings panel")
Suite.GUI:OpenPage("overview")
closeButton.OnClick(closeButton, "LeftButton")

local tooltipCallbacks = {}
local tooltipPreCallbacks = {}
Enum = { TooltipDataType = { Item = 0, Unit = 2 }, TooltipDataLineType = { None = 0, ItemName = 22, ItemLevel = 31 } }
NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
TooltipDataProcessor = {
    AddTooltipPostCall = function(kind, callback) tooltipCallbacks[kind] = callback end,
    AddTooltipPreCall = function(kind, callback) tooltipPreCallbacks[kind] = callback end,
}
Suite.db.itemTooltipLevels = true
Suite.Tooltips:Initialize()
local shopping = Frame("ShoppingTooltip1") -- Deliberately no GetItem method, matching the client.
tooltipCallbacks[0](shopping, { hyperlink = "better" })
equal(shopping.lines[1][1], "Item Level 20", "comparison tooltip reads the callback's hyperlink")
tooltipCallbacks[0](shopping, { hyperlink = "better" })
equal(#shopping.lines, 1, "repeated item callbacks add one annotation")
shopping.OnTooltipCleared(shopping)
shopping.lines = {}
tooltipCallbacks[0](shopping, { hyperlink = "old" })
equal(shopping.lines[1][1], "Item Level 12", "tooltip clearing allows a new item annotation")
C_Item.GetItemLinkByGUID = function(guid) if guid == "item:instance" then return "better" end end
local byGUID = Frame()
tooltipCallbacks[0](byGUID, { guid = "item:instance", hyperlink = "old" })
equal(byGUID.lines[1][1], "Item Level 20", "item instance GUID takes precedence over a generic link")
items[123] = items.better
local byID = Frame()
tooltipCallbacks[0](byID, { id = 123 })
equal(byID.lines[1][1], "Item Level 20", "comparison tooltip can fall back to a readable item ID")
local unavailable = Frame()
tooltipCallbacks[0](unavailable, {})
tooltipCallbacks[0](unavailable, { hyperlink = { secret = true }, id = { secret = true } })
tooltipCallbacks[0](unavailable, { secret = true })
equal(#unavailable.lines, 0, "missing or secret tooltip item data is ignored safely")
tooltipCallbacks[0](unavailable, { hyperlink = "uncached" })
equal(Suite.Tooltips.records[unavailable].itemDone, nil, "uncached item remains eligible for a later refresh")
local ordinary = Frame()
ordinary.GetItem = function() return "item", "old" end
tooltipCallbacks[0](ordinary, {})
equal(ordinary.lines[1][1], "Item Level 12", "ordinary tooltip item method remains a supported fallback")
local retailTooltip = Frame()
local retailData = { hyperlink = "better", lines = {
    { type = 22, leftText = "Better Helm" },
    { type = 0, leftText = "Binds when picked up" },
    { type = 0, leftText = "Armor", rightText = "Head" },
} }
tooltipPreCallbacks[0](retailTooltip, retailData)
equal(retailData.lines[1].leftText, "Better Helm", "item name remains the first tooltip line")
equal(retailData.lines[2].leftText, "Item Level 20", "gold item level is inserted directly below the name")
equal(retailData.lines[2].leftColor, NORMAL_FONT_COLOR, "item level uses native gold tooltip color")
equal(retailData.lines[2].rightText, nil, "item level is a single left-aligned line")
equal(retailData.lines[3].leftText, "Binds when picked up", "native binding line retains its order")
equal(retailData.lines[4].rightText, "Head", "native right-column equipment text is preserved")
tooltipPreCallbacks[0](retailTooltip, retailData)
equal(#retailData.lines, 4, "reprocessing does not duplicate the inserted item-level line")
do
    local lookup = Suite.Items.GetInfo
    Suite.Items.GetInfo = function() error("prepared equipment must not request metadata twice") end
    tooltipCallbacks[0](retailTooltip, retailData)
    Suite.Items.GetInfo = lookup
end
equal(#retailTooltip.lines, 0, "post-call does not add a second item-level footer")
local nativeLevelData = { hyperlink = "weapon", lines = {
    { type = 22, leftText = "A Weapon" }, { type = 0, leftText = "Two-Hand" },
    { type = 31, leftText = "Item Level 1" },
} }
tooltipPreCallbacks[0](Frame(), nativeLevelData)
equal(#nativeLevelData.lines, 3, "existing native item level is replaced without duplication")
equal(nativeLevelData.lines[2].leftText, "Item Level 25", "existing item level moves below the weapon name")
local restrictedLines = { hyperlink = "better", lines = { { type = { secret = true } } } }
tooltipPreCallbacks[0](Frame(), restrictedLines)
equal(#restrictedLines.lines, 1, "restricted tooltip line classification is left untouched")
for _, equip in ipairs({ "", "INVTYPE_NON_EQUIP", "INVTYPE_BAG", "INVTYPE_QUIVER" }) do
    items.misc = { level = 30, equip = equip, stats = {} }
    local miscTooltip = Frame()
    tooltipCallbacks[0](miscTooltip, { hyperlink = "misc" })
    equal(#miscTooltip.lines, 0, "tooltip excludes non-gear slot " .. equip)
end
for _, equip in ipairs({ "INVTYPE_FINGER", "INVTYPE_TRINKET", "INVTYPE_CLOAK", "INVTYPE_HEAD", "INVTYPE_WEAPON", "INVTYPE_WEAPONMAINHAND", "INVTYPE_WEAPONOFFHAND", "INVTYPE_2HWEAPON", "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN", "INVTYPE_SHIELD", "INVTYPE_HOLDABLE", "INVTYPE_RELIC" }) do
    items.gear = { level = 30, equip = equip, stats = {} }
    local gearTooltip = Frame()
    tooltipCallbacks[0](gearTooltip, { hyperlink = "gear" })
    equal(gearTooltip.lines[1][1], "Item Level 30", "tooltip includes equipment slot " .. equip)
end
items.misc.equip = { secret = true }
local secretEquip = Frame()
tooltipCallbacks[0](secretEquip, { hyperlink = "misc" })
equal(#secretEquip.lines, 0, "restricted equipment classification is skipped safely")

local originalIconClass = UnitClass
UnitClass = function() return "Warlock", "WARLOCK", 9 end
-- Icon hooks also run for profession results/reagents and recycled item buttons.
do
    Suite.db.itemLevels = true
    ITEM_QUALITY_COLORS = { [2] = { r = 0.1, g = 1, b = 0 } }
    items.cookedFish = { level = 10, equip = "", stats = {} }
    items.rawFish = { level = 5, equip = "", stats = {} }
    SetItemButtonQuality = function() end
    ItemButtonMixin = { SetItemButtonQuality = function() end }
    Suite.Items:Initialize()
    local result, reagent = Frame(), Frame()
    SetItemButtonQuality(result, 2, "cookedFish")
    ItemButtonMixin.SetItemButtonQuality(reagent, 2, "rawFish")
    equal(Suite.Items.buttons[result].level, nil, "cooking result has no icon item level")
    equal(Suite.Items.buttons[reagent].level, nil, "cooking reagent has no icon item level")

    do
        combat = true
        Suite.Items:Update(reagent, Suite.Items.buttons[reagent])
        local job = Suite.pending.itemLabels
        for i = 1, 50 do Suite.Items:Update(reagent, Suite.Items.buttons[reagent]) end
        equal(type(job), "function", "combat queues one label decision")
        equal(Suite.pending.itemLabels, job, "combat label requests reuse the pending callback")
        combat = false
        Suite.pending.itemLabels = nil
        job()
        equal(Suite.Items.buttons[reagent].level, nil, "rechecking a reagent creates no label")
    end
    local currentItem = "better"
    local linked = Frame()
    linked.GetItemLink = function() return currentItem end
    Suite.Items:Track(linked)
    equal(Suite.Items.buttons[linked].level.text, 20, "window buttons resolve their current equipment link")
    currentItem = "cookedFish"
    Suite.Items:Update(linked, Suite.Items.buttons[linked])
    equal(Suite.Items.buttons[linked].level.text, "", "current non-gear link clears a window button level")
    local originalContainer = C_Container
    C_Container = { GetContainerItemLink = function() return currentItem end }
    local bagSlot = Frame()
    bagSlot.GetBagID, bagSlot.GetID = function() return 0 end, function() return 1 end
    currentItem = "better"
    Suite.Items:Track(bagSlot)
    equal(Suite.Items.buttons[bagSlot].level.text, 20, "bag slots resolve equipment from their current location")
    local oldInfo, reads = C_Item.GetItemInfo, 0
    C_Item.GetItemInfo = function(...) reads = reads + 1; return oldInfo(...) end
    for i = 1, 100 do Suite.Items:Update(bagSlot, Suite.Items.buttons[bagSlot]) end
    equal(reads, 0, "duplicate container hooks avoid repeated item metadata")
    local secondSlot = Frame()
    secondSlot.GetBagID, secondSlot.GetID = bagSlot.GetBagID, bagSlot.GetID
    Suite.Items:Track(secondSlot)
    equal(reads, 0, "recycled widgets reuse confirmed same-frame bag metadata")
    equal(Suite.Items.buttons[secondSlot].level.text, 20, "a new widget still paints its own level")
    for _, event in ipairs({"BAG_CLOSED", "MERCHANT_CLOSED", "BANKFRAME_CLOSED"}) do
        Suite.Items.frameLinks = { link = true }
        Suite.Items.events:OnEvent(event)
        equal(Suite.Items.frameLinks, nil, "closing a window retires transient links")
        equal(Suite.Items.buttons[secondSlot].level.text, 20, "clearing scratch links preserves visible levels")
    end
    Suite.Items.events:OnEvent("PLAYER_ENTERING_WORLD")
    Suite.Items:Update(secondSlot, Suite.Items.buttons[secondSlot])
    equal(reads, 1, "world entry invalidates both layers of item metadata")
    C_Item.GetItemInfo = oldInfo
    currentItem = "rawFish"
    Suite.Items:Update(bagSlot, Suite.Items.buttons[bagSlot])
    equal(Suite.Items.buttons[bagSlot].level.text, "", "bag slots exclude reagents after changing items")
    C_Container = originalContainer

    local recycled = Frame()
    recycled:Show()
    recycled.SetItemButtonQuality = function() end -- A mixin copied before hooks were installed.
    SetItemButtonQuality(recycled, 2, "better")
    local record = Suite.Items.buttons[recycled]
    equal(record.qualityPending, true, "world entry defers nonessential quality callbacks")
    FlushTimers()
    Suite.Items.worldUntil = nil
    equal(record.level.text, 20, "equippable gear retains its icon level")
    recycled:SetItemButtonQuality(2, "rawFish")
    equal(record.level.text, "", "reusing a gear button for a reagent clears its old level")
    for _, equip in ipairs({ "", "INVTYPE_NON_EQUIP", "INVTYPE_BAG", "INVTYPE_QUIVER", "INVTYPE_AMMO" }) do
        items.iconMisc = { level = 30, equip = equip, stats = {} }
        recycled:SetItemButtonQuality(2, "iconMisc")
        equal(record.level.text, "", "icon excludes non-gear slot " .. equip)
    end
    for _, equip in ipairs({ "INVTYPE_HEAD", "INVTYPE_NECK", "INVTYPE_SHOULDER", "INVTYPE_BODY", "INVTYPE_CHEST",
        "INVTYPE_ROBE", "INVTYPE_WAIST", "INVTYPE_LEGS", "INVTYPE_FEET", "INVTYPE_WRIST", "INVTYPE_HAND",
        "INVTYPE_FINGER", "INVTYPE_TRINKET", "INVTYPE_CLOAK", "INVTYPE_TABARD", "INVTYPE_WEAPON",
        "INVTYPE_2HWEAPON", "INVTYPE_WEAPONMAINHAND", "INVTYPE_WEAPONOFFHAND", "INVTYPE_SHIELD",
        "INVTYPE_HOLDABLE", "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN", "INVTYPE_RELIC" }) do
        items.iconGear = { level = 30, equip = equip, required = 40, usable = false, stats = {} }
        recycled:SetItemButtonQuality(2, "iconGear")
        equal(record.level.text, 30, "icon includes equipment even when unusable: " .. equip)
    end
    items.iconGear.equip = { secret = true }
    recycled:SetItemButtonQuality(2, "iconGear")
    equal(record.level.text, "", "restricted equipment classification clears icon levels")
    items.iconGear.equip = nil
    recycled:SetItemButtonQuality(2, "iconGear")
    equal(record.level.text, "", "missing equipment classification clears icon levels")
    items.iconGear.equip, items.iconGear.level = "INVTYPE_HEAD", { secret = true }
    recycled:SetItemButtonQuality(2, "iconGear")
    equal(record.level.text, "", "restricted item levels are not displayed")

    recycled:SetItemButtonQuality(2, "better")
    recycled:SetItemButtonQuality(2, { secret = true })
    equal(record.level.text, "", "restricted supplied identifiers clear a recycled level")
    recycled:SetItemButtonQuality(2, "better")
    recycled:SetItemButtonQuality(2, nil)
    equal(record.level.text, "", "empty recycled button clears its item level")

    local originalInfo = C_Item.GetItemInfo
    C_Item.GetItemInfo = function(item)
        if item == "secretQuality" then return item, "better", { secret = true }, 20, 1, "Armor", "Cloth", 1, "INVTYPE_HEAD" end
        return originalInfo(item)
    end
    recycled:SetItemButtonQuality(2, "secretQuality")
    equal(record.level.text, 20, "readable gear level does not require indexing a restricted quality")
    C_Item.GetItemInfo = originalInfo
    local originalInstant, originalRequest, originalQueue = C_Item.GetItemInfoInstant, C_Item.RequestLoadItemDataByID, queued
    queued = {}
    local loads = {}
    C_Item.GetItemInfoInstant = function(item) return item == "lateGear" and 1001 or 1002 end
    C_Item.RequestLoadItemDataByID = function(id) loads[id] = (loads[id] or 0) + 1 end
    recycled:Show()
    recycled:SetItemButtonQuality(2, "lateGear")
    recycled:SetItemButtonQuality(2, "lateGear")
    equal(record.level.text, "", "uncached gear does not retain an old level")
    equal(loads[1001], 1, "missing gear data is requested once")
    Suite.Items.events.OnEvent(Suite.Items.events, "GET_ITEM_INFO_RECEIVED", 987654)
    equal(#queued, 0, "unrelated cached items skip the level-label pass")
    items.lateGear = { level = 22, equip = "INVTYPE_HEAD", stats = {} }
    local ready = Frame()
    ready:Show()
    Suite.Items:Track(ready, "better", true)
    local oldUpdate, unrelated = Suite.Items.Update, 0
    Suite.Items.Update = function(self, button, ...)
        if button == ready then unrelated = unrelated + 1 end
        return oldUpdate(self, button, ...)
    end
    Suite.Items.events.OnEvent(Suite.Items.events, "GET_ITEM_INFO_RECEIVED", 1001)
    local refreshes = queued; queued = {}
    for _, callback in ipairs(refreshes) do callback() end
    equal(record.level.text, 22, "gear level appears after its data arrives")
    equal(unrelated, 0, "an item result leaves unrelated resolved labels alone")
    Suite.Items.Update = oldUpdate
    ready:Hide()
    recycled:SetItemButtonQuality(2, "lateFood")
    equal(record.level.text, "", "uncached food clears a recycled gear level")
    items.lateFood = { level = 10, equip = "", stats = {} }
    Suite.Items.events.OnEvent(Suite.Items.events, "GET_ITEM_INFO_RECEIVED", 1002)
    refreshes = queued; queued = {}
    for _, callback in ipairs(refreshes) do callback() end
    equal(record.level.text, "", "food stays unlabeled after its data arrives")
    recycled:SetItemButtonQuality(2, "better")
    recycled.OnHide(recycled)
    equal(record.level.text, "", "hiding a pooled button clears its level")
    recycled.OnShow(recycled)
    equal(record.level.text, 20, "showing a gear button recalculates its level")
    Suite.db.itemLevels = false
    Suite.Items:Apply()
    equal(record.level.text, "", "disabling icon levels clears visible labels")
    recycled:Hide()
    C_Item.GetItemInfoInstant, C_Item.RequestLoadItemDataByID, queued = originalInstant, originalRequest, originalQueue
end

-- Match native bags: GetItemLink exists but UpdateItems only supplies the link
-- to SetItemButtonQuality, without storing it on the button.
do
    local oldContainer, oldLocation, oldEnumerate = C_Container, ItemLocation, EnumerateFrames
    local oldCombined, oldContainers, oldBank = ContainerFrameCombinedBags, ContainerFrameContainer, BankFrame
    local oldLink, oldExists, oldCurrent, oldInfo = C_Item.GetItemLink, C_Item.DoesItemExist, C_Item.GetCurrentItemLevel, C_Item.GetItemInfo
    local oldQueue, oldPending = queued, Suite.pending
    queued, Suite.pending = {}, {}
    Suite.db.itemLevels = true
    local link, currentLevel, bagReads = "better", 24, 0
    ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot) return { bagID = bag, slotIndex = slot } end }
    C_Container = { GetContainerItemLink = function(bag, slot)
        assert(type(bag) == "number" and type(slot) == "number", "slot API must receive readable numbers")
        bagReads = bagReads + 1
        return link
    end }
    C_Item.GetCurrentItemLevel = function(location)
        assert(location.bagID == 0 or location.bagID == 6 or location.equipmentSlotIndex == 16, "current level uses the actual slot")
        return currentLevel
    end
    C_Item.GetItemInfo = function(item)
        if item == "blueGear" then return item, "better", 3, 20, 1, "Armor", "Cloth", 1, "INVTYPE_HEAD" end
        if item == "unknownQuality" then return item, "better", nil, 20, 1, "Armor", "Cloth", 1, "INVTYPE_HEAD" end
        return oldInfo(item)
    end
    ITEM_QUALITY_COLORS[3] = { r = 0, g = 0.44, b = 0.87 }
    local bagButton = Frame()
    bagButton.GetItemLink = function() return nil end
    bagButton.GetBagID, bagButton.GetID = function() return 0 end, function() return 1 end
    bagButton.SetItemButtonQuality = function() end -- Copied before Suite hooks.
    bagButton:Show()
    ContainerFrameCombinedBags = Frame()
    ContainerFrameCombinedBags.EnumerateValidItems = function() return ipairs({ bagButton }) end
    ContainerFrameCombinedBags.UpdateItems = function() end
    ContainerFrameContainer, BankFrame = nil, nil
    EnumerateFrames = function() end
    Suite.Items:Apply() -- Hooks hidden containers so opening them can discover buttons.
    equal(Suite.Items.buttons[bagButton], nil, "hidden bag contents wait for opening")
    ContainerFrameCombinedBags:Show()
    ContainerFrameCombinedBags.OnShow(ContainerFrameCombinedBags)
    local record = Suite.Items.buttons[bagButton]
    equal(record.level.text, 24, "native inherited nil GetItemLink does not hide a bag level")
    equal(record.level.point[1], "TOPRIGHT", "level is anchored in the top-right corner")
    equal(record.level.point[2], bagButton, "level anchor belongs to the item button")
    equal(record.level.point[4], -2, "level stays inside the right icon edge")
    equal(record.level.justifyH, "RIGHT", "level text aligns to the right edge")
    equal(record.level.drawSublevel, 7, "level draws above native overlay artwork")
    equal(record.level.textColor[2], 1, "uncommon gear retains its quality color")
    bagButton.GetItemLink = function() return "old" end
    currentLevel = 28
    ContainerFrameCombinedBags:UpdateItems()
    equal(record.level.text, 28, "slot data takes priority over an inherited stale link")
    do
        local priorTime, priorInfo, priorCached = GetTime, C_Container.GetContainerItemInfo, C_Item.IsItemDataCachedByID
        GetTime = function() return 250 end
        C_Container.GetContainerItemInfo = function() return nil end
        local checks = 0
        C_Item.IsItemDataCachedByID = function() checks = checks + 1; return true end
        Suite.Items:ConfirmLoad(101, Suite.AutoOpen)
        Suite.Items:ConfirmLoad(101, Suite.MacroItems)
        equal(checks, 1, "two item-load consumers share a successful public read")
        Suite.Items:ConfirmLoad(101, Suite.AutoOpen)
        equal(checks, 2, "confirmation cannot persist across another notification pair")
        C_Item.IsItemDataCachedByID = priorCached
        link = nil
        bagButton:SetItemButtonQuality(2, nil)
        local first = bagReads
        for i = 1, 60 do bagButton:SetItemButtonQuality(2, nil) end
        equal(bagReads, first, "empty quality burst skips redundant slot reads")
        link, currentLevel = "better", 32
        FlushTimers()
        equal(record.level.text, 32, "empty slot filled in the same frame receives its current level")
        Suite.Items:BeginBagSort()
        first = bagReads
        for i = 1, 40 do
            Suite.Items.events:OnEvent("BAG_UPDATE", 0)
            bagButton:SetItemButtonQuality(2, "rawFish")
        end
        equal(bagReads, first, "sort callbacks wait for settlement")
        equal(record.level.text, "", "old equipment label cleared while moving")
        Suite.Items.events:OnEvent("BAG_UPDATE_DELAYED")
        currentLevel = 28
        FlushTimers()
        equal(record.level.text, 28, "merged bag pass reads current instance data")
        Suite.Items.sortAt = nil
        local kind = record.windowKind
        record.windowKind, record.qualityTime = nil, nil
        bagButton:SetItemButtonQuality(2, "better")
        bagButton:SetItemButtonQuality(2, "better")
        equal(record.qualityPending, true, "resolved bag slot folds repeat quality callbacks before discovery")
        FlushTimers()
        record.windowKind = kind
        Suite.Inventory:QueueRead(function() end)
        for i = 1, 32 do Suite.Items.events:OnEvent("BAG_UPDATE", 0) end
        Suite.Items.events:OnEvent("BAG_UPDATE_DELAYED")
        currentLevel = 29
        FlushTimers()
        equal(record.level.text, 28, "large pass sharing an inventory frame yields once")
        FlushTimers()
        equal(record.level.text, 29, "staggered label reads the live item")
        Suite.Items.events:OnEvent("MERCHANT_SHOW")
        first = bagReads
        ContainerFrameCombinedBags:UpdateItems()
        for i = 1, 20 do bagButton:SetItemButtonQuality(2, "better") end
        equal(bagReads, first, "merchant opening coalesces quality hooks")
        Suite.Items.events:OnEvent("BAG_UPDATE", 0)
        Suite.Items.events:OnEvent("BAG_UPDATE", 0)
        FlushTimers()
        equal(bagReads, first, "an unsettled burst waits one bounded tick")
        currentLevel = 31
        FlushTimers()
        equal(record.level.text, 31, "missing delayed notification still recovers the live slot")
        Suite.Items.events:OnEvent("MERCHANT_CLOSED")
        currentLevel = 28
        C_Container.GetContainerItemInfo, GetTime = priorInfo, priorTime
    end
    link = "rawFish"
    ContainerFrameCombinedBags:UpdateItems()
    equal(record.level.text, "", "native bag refresh removes numbers on non-equipment")
    do
        local originalUpdate, updates = Suite.Items.Update, 0
        Suite.Items.Update = function(self, button, ...)
            if button == bagButton then updates = updates + 1 end
            return originalUpdate(self, button, ...)
        end
        local function BagEvent(id)
            Suite.Items.events.OnEvent(Suite.Items.events, "BAG_UPDATE", id)
            Suite.Items.events.OnEvent(Suite.Items.events, "BAG_UPDATE_DELAYED")
            local callbacks = queued; queued = {}
            for _, callback in ipairs(callbacks) do callback() end
        end
        local savedClock = GetTime
        GetTime = function() return record.checked end
        ContainerFrameCombinedBags:UpdateItems()
        GetTime = savedClock
        equal(updates, 0, "duplicate same-frame container notification skips validated non-gear")
        BagEvent(0)
        equal(updates, 0, "a delayed bag refresh skips unchanged non-gear")
        link = "better"
        BagEvent(1)
        equal(updates, 0, "a different bag does not refresh this slot")
        BagEvent(0)
        equal(record.level.text, 28, "the changed slot resolves its current equipment")
        currentLevel = 29
        BagEvent(0)
        equal(record.level.text, 29, "same-link equipment still gets its instance level")
        Suite.Items.Update = originalUpdate
    end
    link = nil
    bagButton:SetItemButtonQuality(2, "better")
    equal(record.level.text, "", "an empty bag slot cannot reuse a supplied old item")
    link, currentLevel = "better", nil
    ContainerFrameCombinedBags:UpdateItems()
    equal(record.level.text, 20, "missing current level falls back to the readable link level")
    currentLevel = { secret = true }
    ContainerFrameCombinedBags:UpdateItems()
    equal(record.level.text, "", "restricted current levels do not use a fallback to reveal a number")
    currentLevel = 24
    local beforeReads = bagReads
    bagButton.GetBagID = function() return { secret = true } end
    ContainerFrameCombinedBags:UpdateItems()
    equal(record.level.text, "", "restricted bag identity clears the label")
    equal(bagReads, beforeReads, "restricted bag identity is not passed to the container API")
    bagButton.GetBagID = function() return 0 end
    link = "blueGear"
    ContainerFrameCombinedBags:UpdateItems()
    equal(record.level.textColor[3], 0.87, "rarity changes refresh the number's color")
    link = "unknownQuality"
    ContainerFrameCombinedBags:UpdateItems()
    equal(record.level.textColor[1], 1, "missing quality restores a neutral color")
    equal(record.level.textColor[3], 1, "missing quality cannot retain the previous blue color")

    local oldInstant, oldRequest = C_Item.GetItemInfoInstant, C_Item.RequestLoadItemDataByID
    local loads, loaded, slotID = 0, false, 1004
    C_Container.GetContainerItemInfo = function() if slotID then return { itemID = slotID } end end
    C_Item.GetItemInfoInstant = function(item) if item == 1004 then return item end; return oldInstant(item) end
    C_Item.RequestLoadItemDataByID = function(id) if id == 1004 then loads = loads + 1 end end
    C_Item.GetItemInfo = function(item)
        if item == 1004 then
            if loaded then return "Loaded gear", "better", 2, 20, 1, "Armor", "Cloth", 1, "INVTYPE_HEAD" end
            return nil
        end
        return oldInfo(item)
    end
    link = nil
    ContainerFrameCombinedBags:UpdateItems()
    ContainerFrameCombinedBags:UpdateItems()
    equal(record.level.text, "", "uncached slot without a hyperlink clears the previous label")
    equal(loads, 1, "current slot ID requests uncached data once even without a hyperlink")
    loaded = true
    Suite.Items.events.OnEvent(Suite.Items.events, "GET_ITEM_INFO_RECEIVED", 1004)
    local loadedCallbacks = queued; queued = {}
    for _, callback in ipairs(loadedCallbacks) do callback() end
    equal(record.level.text, 24, "current slot ID displays its level when asynchronous data arrives")
    slotID = { secret = true }
    ContainerFrameCombinedBags:UpdateItems()
    equal(record.level.text, "", "restricted fallback slot IDs cannot display an old item")
    slotID = nil
    ContainerFrameCombinedBags:UpdateItems()
    equal(record.level.text, "", "confirmed empty metadata does not reuse a supplied item")
    C_Item.GetItemInfoInstant, C_Item.RequestLoadItemDataByID, C_Item.GetItemInfo = oldInstant, oldRequest, oldInfo
    C_Container.GetContainerItemInfo = nil

    local bankButton = Frame()
    bankButton.GetBankTabID, bankButton.GetContainerSlotID = function() return 6 end, function() return 2 end
    bankButton.GetItemLink, bankButton.SetItemButtonQuality = function() return nil end, function() end
    bankButton:Show()
    BankFrame = { BankPanel = Frame() }
    BankFrame.BankPanel:Show()
    BankFrame.BankPanel.EnumerateValidItems = function() return pairs({ [bankButton] = true }) end
    BankFrame.BankPanel.RefreshAllItemsForSelectedTab = function() end
    link = "better"
    Suite.Items:ScanContainers()
    equal(Suite.Items.buttons[bankButton].level.text, 24, "native bank pool and tab/slot getters are supported")
    link = nil
    BankFrame.BankPanel:RefreshAllItemsForSelectedTab()
    equal(Suite.Items.buttons[bankButton].level.text, "", "bank tab refresh clears emptied slots")

    link, currentLevel = "better", { secret = true }
    local equipped = Frame()
    equipped.GetBagID, equipped.GetID = function() return nil end, function() return 16 end
    equipped.GetItemLink = function() return nil end
    local location = { equipmentSlotIndex = 16 }
    equipped.GetItemLocation = function() return location end
    equipped.SetItemButtonQuality = function() end
    equipped:Show()
    C_Item.DoesItemExist = function() return link ~= nil end
    C_Item.GetItemLink = function() return link end
    link, currentLevel = "weapon", 31
    EnumerateFrames = function(previous) if not previous then return equipped end end
    Suite.Items:ScanVisible()
    equal(Suite.Items.buttons[equipped].level.text, 31, "equipment slots resolve their actual item instance")
    currentLevel = 32
    Suite.Items.events:OnEvent("PLAYER_EQUIPMENT_CHANGED", 17)
    FlushTimers()
    equal(Suite.Items.buttons[equipped].level.text, 31, "off-hand change skips unchanged main hand")
    Suite.Items.events:OnEvent("PLAYER_EQUIPMENT_CHANGED", 16)
    Suite.Items.events:OnEvent("BAG_UPDATE", 0)
    Suite.Items.events:OnEvent("BAG_UPDATE_DELAYED")
    FlushTimers()
    equal(Suite.Items.buttons[equipped].level.text, 32, "bag work still refreshes the changed equipped instance")
    currentLevel = 33
    Suite.Items.events:OnEvent("PLAYER_EQUIPMENT_CHANGED", { secret = true })
    FlushTimers()
    equal(Suite.Items.buttons[equipped].level.text, 33, "unknown equipment events retain full refresh fallback")
    link = nil
    Suite.Items:Refresh()
    equal(Suite.Items.buttons[equipped].level.text, "", "unequipping clears the instance level")
    location = { equipmentSlotIndex = { secret = true } }
    C_Item.DoesItemExist = function() error("restricted locations must not be probed") end
    Suite.Items:Refresh()
    equal(Suite.Items.buttons[equipped].level.text, "", "restricted location fields are skipped")

    local generic = Frame()
    local genericLink = "better"
    generic.GetItemLink = function() return genericLink end
    generic.SetItemButtonQuality = function() end
    generic.Reset = function(self) self:SetItemButtonQuality(); genericLink = nil end
    Suite.Items:Track(generic, "better", true)
    generic:Reset()
    equal(Suite.Items.buttons[generic].level.text, "", "native reset clears a link after the quality hook fires")
    genericLink = nil
    generic:SetItemButtonQuality(2, "better")
    equal(Suite.Items.buttons[generic].level.text, 20, "nil generic getter falls back to the supplied current item")

    do
        local module, oldTime = Suite.Items, GetTime
        local original, list, reads = module.buttons, {}, 0
        module.buttons = {}
        GetTime = function() return 1001 end
        for index = 1, 60 do
            local button = Frame()
            button:Show()
            button.GetItemLink = function() reads = reads + 1; return "better" end
            button.SetItemButtonQuality = function() end
            module:Track(button, nil, false, true)
            list[index] = button
        end
        module:Refresh()
        equal(reads, 24, "the first large label pass respects its button budget")
        FlushTimers()
        equal(reads, 48, "the continuation has the same budget")
        FlushTimers()
        equal(reads, 60, "every visible label is eventually resolved")
        equal(module.batchTimer, nil, "batch timers stop when the queue empties")
        reads = 0
        for index = 1, 500 do list[1]:SetItemButtonQuality(2, "better") end
        equal(reads, 64, "generic quality floods have a per-frame limit")
        list[1].GetItemLink = function() return "rawFish" end
        FlushTimers()
        equal(module.buttons[list[1]].level.text, "", "settlement uses the current item on a recycled button")
        module:Refresh()
        equal(module.batchTimer ~= nil, true, "a large refresh schedules follow-up work")
        Suite.db.itemLevels = false; module:Apply()
        equal(module.batchTimer, nil, "disabling item levels cancels outstanding batches")
        FlushTimers()
        module.buttons, GetTime, Suite.db.itemLevels = original, oldTime, true
        module.wasEnabled = true
        module:Apply()
    end
    -- The first queued event must not swallow a later ADDON_LOADED discovery.
    local discovered = Frame()
    discovered.GetItemLink, discovered.SetItemButtonQuality = function() return "better" end, function() end
    discovered:Show()
    EnumerateFrames = function(previous) if not previous then return discovered end end
    Suite.Items.events.OnEvent(Suite.Items.events, "BAG_UPDATE_DELAYED")
    Suite.Items.events.OnEvent(Suite.Items.events, "ADDON_LOADED")
    equal(#queued, 1, "event bursts share one refresh timer")
    local callbacks = queued; queued = {}
    for _, callback in ipairs(callbacks) do callback() end
    equal(Suite.Items.buttons[discovered].level.text, 20, "coalesced addon load still discovers newly loaded buttons")

    local combatButton = Frame()
    combatButton.GetBagID, combatButton.GetID = function() return 0 end, function() return 3 end
    combatButton.GetItemLink = function() return nil end
    link, combat = "better", true
    Suite.Items:Track(combatButton)
    equal(Suite.Items.buttons[combatButton].level, nil, "new icon regions wait until combat ends")
    equal(Suite.Items.pendingLabels[combatButton], Suite.Items.buttons[combatButton], "combat queues the current button")
    Suite.Items.events.OnEvent(Suite.Items.events, "BAG_UPDATE_DELAYED")
    local pendingTimer = Suite.Items.refreshTimer
    Suite.db.itemLevels = false
    Suite.Items:Apply()
    equal(pendingTimer.cancelled, true, "disabling cancels the queued icon refresh")
    equal(Suite.pending.itemLabels, nil, "disabling cancels deferred region creation")
    equal(Suite.Items.pendingLabels, nil, "disabled labels release the queued widgets")
    equal(record.level.text, "", "disabling clears visible bag labels")
    combat = false
    combatButton.OnShow(combatButton)
    equal(Suite.Items.buttons[combatButton].level, nil, "disabled show hooks cannot create deferred regions")
    link = "rawFish"
    ContainerFrameCombinedBags:UpdateItems()
    equal(record.level.text, "", "installed container hooks remain inert while disabled")
    C_Container, ItemLocation, EnumerateFrames = oldContainer, oldLocation, oldEnumerate
    ContainerFrameCombinedBags, ContainerFrameContainer, BankFrame = oldCombined, oldContainers, oldBank
    C_Item.GetItemLink, C_Item.DoesItemExist, C_Item.GetCurrentItemLevel, C_Item.GetItemInfo = oldLink, oldExists, oldCurrent, oldInfo
    queued, Suite.pending = oldQueue, oldPending
    bagButton:Hide(); bankButton:Hide(); equipped:Hide(); discovered:Hide()
end

UnitClass = originalIconClass
Suite.db.playerItemLevel = true
local noUnit = Frame()
tooltipCallbacks[2](noUnit, {})
equal(Suite.Tooltips.records[noUnit], nil, "unit callbacks without GetUnit or readable GUID are harmless")

do
    local oldLevel, oldEffective, oldColor, oldPlayer = UnitLevel, UnitEffectiveLevel, GetRelativeDifficultyColor, UnitIsPlayer
    local level, playerLevel = 33, 38
    UnitLevel = function() return level end
    UnitEffectiveLevel = function() return playerLevel end
    GetRelativeDifficultyColor = function(player, target)
        equal(player, 38, "difficulty uses readable player level")
        equal(target, 33, "difficulty uses hovered level")
        return { r = 0.25, g = 0.75, b = 0.25 }
    end
    UnitIsPlayer = function() return false end
    Enum.TooltipDataLineType.UnitLevel = 47
    local tip, line = Frame("DifficultyTooltip"), { text = "Level 33 Beast" }
    function line:GetText() return self.text end
    function line:SetText(text) self.text = text end
    _G.DifficultyTooltipTextLeft2 = line
    local data = { guid = UnitGUID("mouseover"), lines = { { type = 0 }, { type = 0 }, { type = 47, lineIndex = 2 } } }
    equal(Suite.db.unitLevelColors, false, "level difficulty colors default off")
    do
        local savedTarget, savedFocus = TargetFrame, FocusFrame
        local number = { font = { "native.ttf", 14, "MONOCHROME" } }
        function number:GetFont() return unpack(self.font) end
        function number:SetFont(...) self.font = { ... } end
        TargetFrame = { TargetFrameContent = { TargetFrameContentMain = { LevelText = number } } }
        FocusFrame = nil
        Suite.Tooltips:ApplyLevelOutlines()
        equal(number.font[3], "MONOCHROME", "disabled level option preserves native font")
        Suite.db.unitLevelColors = true
        Suite.Tooltips:ApplyLevelOutlines()
        equal(number.font[3], "MONOCHROME,OUTLINE", "target level outline retains native flags")
        equal(number.font[1], "native.ttf", "target outline retains native font")
        equal(number.font[2], 14, "target outline retains native size")
        Suite.Tooltips:ApplyLevelOutlines()
        equal(number.font[3], "MONOCHROME,OUTLINE", "reapply does not duplicate outline")
        Suite.db.unitLevelColors = false
        Suite.Tooltips:ApplyLevelOutlines()
        equal(number.font[3], "MONOCHROME", "disable restores target level font")
        TargetFrame, FocusFrame = savedTarget, savedFocus
    end
    Suite.db.unitLevelColors = true
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level |cff40bf4033|r Beast", "NPC tooltip colors only the matching level number")
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level |cff40bf4033|r Beast", "repeated unit callbacks do not nest colors")
    Suite.db.unitLevelColors = false
    Suite.Tooltips:Apply()
    equal(line.text, "Level 33 Beast", "disabling restores existing native level text")
    Suite.db.unitLevelColors = true
    for _, hidden in ipairs({ { secret = true }, -1, 0, math.huge }) do
        level = hidden
        tooltipCallbacks[2](tip, data)
        equal(line.text, "Level 33 Beast", "unknown or restricted levels stay native")
    end
    level, playerLevel = 33, { secret = true }
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level 33 Beast", "restricted player level stays native")
    playerLevel = 38
    data.lines[3].type = 0
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level 33 Beast", "unclassified rows without a localized level label stay native")
    local oldTemplate = UNIT_LEVEL_TEMPLATE
    UNIT_LEVEL_TEMPLATE = "Level %d"
    tip.NumLines = function() return 3 end
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level |cff40bf4033|r Beast", "generic NPC level row is colored using localized native label")
    line.text = "Level 33 Beast"
    data.lines[3].type, data.lines[3].lineIndex = 47, nil
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level |cff40bf4033|r Beast", "missing native rendered index uses level-label fallback")
    line.text = "Quest 33 Beast"
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Quest 33 Beast", "fallback never colors unrelated numbers")
    UNIT_LEVEL_TEMPLATE = "Niveau %d"
    line.text = "Niveau 33 Bête"
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Niveau |cff40bf4033|r Bête", "fallback uses localized level label")
    UNIT_LEVEL_TEMPLATE = oldTemplate
    data.lines[3].lineIndex = 2
    data.lines[3].type = 47
    line.text = "Level 133 Beast"
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level 133 Beast", "level matching does not replace substrings")
    local oldPalette = QuestDifficultyColors
    QuestDifficultyColors = { impossible = { r = 1, g = 0.1, b = 0.1 } }
    level, line.text = -1, "Level ?? Beast"
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level |cffff1a1a??|r Beast", "unknown level question marks use native impossible red")
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level |cffff1a1a??|r Beast", "unknown level color remains idempotent")
    Suite.db.unitLevelColors = false
    Suite.Tooltips:Apply()
    equal(line.text, "Level ?? Beast", "disabling restores question marks")
    Suite.db.unitLevelColors = true
    level = { secret = true }
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level ?? Beast", "secret level is not treated as the public unknown sentinel")
    GetRelativeDifficultyColor = function(player, target)
        equal(player, 38, "all difficulty colors use player level")
        equal(target, level, "all difficulty colors use target level")
        return QuestDifficultyColors.test
    end
    for _, case in ipairs({
        { 10, 0.5, 0.5, 0.5, "808080" },
        { 33, 0.25, 0.75, 0.25, "40bf40" },
        { 38, 1, 1, 0, "ffff00" },
        { 41, 1, 0.5, 0.25, "ff8040" },
        { 43, 1, 0.1, 0.1, "ff1a1a" },
    }) do
        level, line.text = case[1], "Level " .. case[1] .. " Beast"
        QuestDifficultyColors.test = { r = case[2], g = case[3], b = case[4] }
        tooltipCallbacks[2](tip, data)
        equal(line.text, "Level |cff" .. case[5] .. case[1] .. "|r Beast", "native difficulty palette passes through for level " .. case[1])
    end
    local oldPlayerInfo, oldDifficultyColor = C_PlayerInfo, GetDifficultyColor
    local difficulty, nativeColors = 1, {
        [0] = { r = 0.5, g = 0.5, b = 0.5 },
        [1] = { r = 0.25, g = 0.75, b = 0.25 },
        [2] = { r = 1, g = 1, b = 0 },
        [3] = { r = 1, g = 0.5, b = 0.25 },
        [4] = { r = 1, g = 0.1, b = 0.1 },
    }
    C_PlayerInfo = { GetContentDifficultyCreatureForPlayer = function(unit)
        equal(unit, "mouseover", "content difficulty uses the hovered unit")
        return difficulty
    end }
    GetDifficultyColor = function(value) return nativeColors[value] end
    GetRelativeDifficultyColor = function() error("native content difficulty must take precedence") end
    level, playerLevel, line.text = 39, 43, "Level 39 Elemental"
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level |cff40bf4039|r Elemental", "level 39 uses native easy green despite generic minus-four yellow threshold")
    playerLevel = { secret = true }
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level |cff40bf4039|r Elemental", "native difficulty does not require reading the player level")
    for index, hex in ipairs({ "808080", "40bf40", "ffff00", "ff8040", "ff1a1a" }) do
        difficulty, line.text = index - 1, "Level 39 Elemental"
        tooltipCallbacks[2](tip, data)
        equal(line.text, "Level |cff" .. hex .. "39|r Elemental", "native content difficulty palette " .. index)
    end
    for _, invalid in ipairs({ { secret = true }, false, -1, 5, 1.5, math.huge, 0/0 }) do
        difficulty, line.text = invalid, "Level 39 Elemental"
        tooltipCallbacks[2](tip, data)
        equal(line.text, "Level 39 Elemental", "restricted or invalid native difficulty stays untouched without fallback")
    end
    difficulty, line.text = nil, "Level 39 Elemental"
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level 39 Elemental", "missing native difficulty stays untouched")
    C_PlayerInfo.GetContentDifficultyCreatureForPlayer = function() error("unavailable") end
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level 39 Elemental", "native difficulty failure stays untouched")
    C_PlayerInfo.GetContentDifficultyCreatureForPlayer = function() return 1 end
    GetDifficultyColor = function() error("unavailable") end
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level 39 Elemental", "native palette failure stays untouched")
    GetDifficultyColor = function() return { r = { secret = true }, g = 1, b = 0 } end
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level 39 Elemental", "restricted native palette stays untouched")
    level, line.text = -1, "Level ?? Elemental"
    tooltipCallbacks[2](tip, data)
    equal(line.text, "Level |cffff1a1a??|r Elemental", "unknown level retains red with native content API present")
    C_PlayerInfo, GetDifficultyColor = oldPlayerInfo, oldDifficultyColor
    QuestDifficultyColors = oldPalette
    line.text = { secret = true }
    tooltipCallbacks[2](tip, data)
    equal(issecretvalue(line.text), true, "restricted native text stays untouched")
    Suite.db.unitLevelColors = false
    Suite.Tooltips:Apply()
    UnitLevel, UnitEffectiveLevel, GetRelativeDifficultyColor, UnitIsPlayer = oldLevel, oldEffective, oldColor, oldPlayer
    _G.DifficultyTooltipTextLeft2 = nil
end

-- Native minimap ownership, coordinate clearance, restoration and ticker lifetime.
MinimapCluster = CreateFrame("Frame", "MinimapCluster")
MinimapCluster:SetScale(1.25)
MinimapCluster:Show()
MinimapCluster:SetClampedToScreen(true)
Minimap = CreateFrame("Frame", "Minimap", MinimapCluster)
Minimap:SetSize(240, 240)
Minimap:Show()
Minimap.SetMaskTexture = function(self, texture) self.mask = texture end
Minimap.questRingScalar = 1
Minimap.SetQuestBlobRingScalar = function(self, scalar)
    assert(not InCombatLockdown(), "quest ring changes must defer through combat")
    self.questRingScalar = scalar
end
MinimapCluster.MinimapContainer = {}
local coords = CreateFrame("Frame", nil, MinimapCluster)
coords:SetSize(90, 10)
coords:SetPoint("BOTTOM", Minimap, "BOTTOM", 0, -18)
coords.showPlayerCoords = true
coords.GetAlpha = function(self) return self.alpha or 0.8 end
coords.SetAlpha = function(self, alpha) self.alpha = alpha end
coords:Show()
MinimapCluster.MinimapContainer.PlayerCoords = coords
local originalCoordsPoint = coords.point
local function NativeWidget(name, width, height)
    local widget = CreateFrame("Button", name, MinimapCluster)
    widget:SetSize(width, height)
    widget:SetPoint("TOPRIGHT", MinimapCluster, "TOPRIGHT", -4, -4)
    widget:Show()
    return widget
end
MinimapCluster.BorderTop = NativeWidget(nil, 175, 16)
MinimapCluster.Tracking = NativeWidget(nil, 17, 17)
MinimapCluster.ZoneTextButton = NativeWidget(nil, 135, 12)
MinimapZoneText = NativeWidget(nil, 130, 12)
TimeManagerClockButton = NativeWidget("TimeManagerClockButton", 40, 16)
TimeManagerClockTicker = NativeWidget("TimeManagerClockTicker", 40, 14)
TimeManagerClockTicker:SetFont("Fonts\\ARIALN.TTF", 11, "")
TimeManagerClockTicker.GetFont = function(self) return self.fontPath, self.fontSize, self.fontFlags end
GameTimeFrame = NativeWidget("GameTimeFrame", 18, 18)
MinimapCluster.InstanceDifficulty = NativeWidget(nil, 20, 20)
MinimapCluster.IndicatorFrame = NativeWidget(nil, 20, 15)
local zoneClicks = 0
MinimapCluster.ZoneTextButton:SetScript("OnClick", function() zoneClicks = zoneClicks + 1 end)
local originalZonePoint = MinimapCluster.ZoneTextButton.point
local originalClockPoint = TimeManagerClockButton.point
local tickerStarts, tickerCancels = 0, 0
C_Timer.NewTicker = function(_, callback)
    tickerStarts = tickerStarts + 1
    return { callback = callback, Cancel = function() tickerCancels = tickerCancels + 1 end }
end
function GetFramerate() return 182.9 end
function GetNetStats() return 0, 0, 42, 19 end
function date() return "17:39" end
local areaName, subzoneName = "Loch Modan", "Stoutlager Inn"
function GetRealZoneText() return areaName end
function GetZoneText() return areaName end
function GetSubZoneText() return subzoneName end
function GetMinimapZoneText() return "Thelsamar" end
C_Map = {
    GetBestMapForUnit = function() return 1 end,
    GetPlayerMapPosition = function() return { GetXY = function() return 0.355, 0.486 end } end,
}
Suite.db.squareMinimap, Suite.db.minimapStats = true, true
Suite.Minimap:Apply()
local map = Suite.Minimap
equal(MinimapCluster:IsClampedToScreen(), false, "square minimap can move beyond Edit Mode screen bounds")
MinimapCluster:SetClampedToScreen(true)
equal(MinimapCluster:IsClampedToScreen(), false, "native reclamping is released while square mode is enabled")
equal(map.header.height, 36, "custom minimap header fits two compact label lines")
equal(map.header.area.text, "Loch Modan", "header labels the full area")
equal(map.header.subzone.text, "Stoutlager Inn", "header labels the subzone separately")
equal(map.header.area.fontSize, 12, "area uses the larger label")
equal(map.header.subzone.fontSize, 10, "subzone uses a smaller font")
equal(map.header.area.justifyH, "CENTER", "area text is centered")
equal(map.header.subzone.justifyH, "CENTER", "subzone text is centered")
equal(map.header.area.point[2], 0, "area is centered on the whole header")
equal(map.header.subzone.point[2], 0, "subzone is centered on the whole header")
equal(MinimapZoneText:IsShown(), false, "old native one-line location text is hidden")
equal(MinimapCluster.Tracking.height, 20, "tracking fits the header thickness")
equal(GameTimeFrame.height, 20, "calendar fits the header thickness")
equal(TimeManagerClockButton.height, 24, "clock has a comfortable bottom inset size")
equal(TimeManagerClockButton.point[1], "BOTTOM", "clock moves to bottom center")
equal(TimeManagerClockButton.point[2], Minimap, "clock anchors directly inside the map")
equal(TimeManagerClockButton.point[5], 8, "clock stays above the map's bottom edge")
equal(TimeManagerClockTicker.fontSize, 14, "native clock font is enlarged")
equal(map.header.area.width, 180, "moving the clock gives labels more room")
equal(map.header.backdropAlpha, 0.65, "header background is translucent")
equal(map.header.borderColor[2], map.border.borderColor[2], "header border matches the minimap accent")
equal(map.header.backdrop.edgeSize, 1, "header has a thin complete border")
areaName, subzoneName = "A Very Long Area Name That Needs More Room", "A Very Long Subzone Name That Needs More Room"
map.events.OnEvent(map.events, "ZONE_CHANGED_NEW_AREA")
equal(map.header.area.text, areaName, "long area names are retained in full")
equal(map.header.subzone.text, subzoneName, "long subzone names are retained in full")
equal(map.header.area.fontSize, 10, "long area labels fit down to a readable minimum")
equal(map.header.area.wordWrap, true, "extra-long names wrap instead of shortening")
equal(map.header.height > 36, true, "header grows to accommodate full wrapped labels")
areaName, subzoneName = "Loch Modan", "Stoutlager Inn"
map.events.OnEvent(map.events, "ZONE_CHANGED_NEW_AREA")
equal(map.header.height, 36, "normal names return to the compact header height")
equal(map.header.area.fontSize, 12, "normal area labels restore their preferred font size")
subzoneName = "Thelsamar"
map.events.OnEvent(map.events, "ZONE_CHANGED_INDOORS")
equal(map.header.subzone.text, "Thelsamar", "zone events refresh both labels")
subzoneName = { secret = true }
map.events.OnEvent(map.events, "ZONE_CHANGED")
equal(map.header.subzone.text, "Thelsamar", "restricted subzone text uses a readable native fallback")
equal(map.header.point[2], map.border, "header follows the map's outer border width")
equal(map.header.point[5], 2, "header has a two-pixel gap")
equal(map.panel.height, 20, "stats use one compact row")
equal(map.panel.point[2], map.coordinates, "stats anchor below the matching coordinate band")
equal(map.panel.point[5], -4, "stats leave four pixels below coordinates")
equal(coords:GetAlpha(), 0, "native coordinate text is suppressed without changing its CVar")
equal(map.coordinates.text.text, "35.5, 48.6", "coordinates have their own matching row")
equal(map.coordinates.width, map.panel.width, "coordinate and stats rows share width")
equal(map.coordinates.backdropAlpha, map.panel.backdropAlpha, "coordinate and stats rows share opacity")
equal(coords.point, originalCoordsPoint, "Blizzard coordinate anchors remain unchanged")
equal(map.panel.text.text:find("35.5", 1, true), nil, "native coordinates are not duplicated")
equal(map.panel.text.text:find("17:39", 1, true), nil, "native clock is not duplicated")
equal(map.panel.text.text:find("\n", 1, true), nil, "stats are a single line")
equal(map.panel.text.wordWrap, false, "stats cannot wrap into the coordinate band")
equal(map.panel.width, 240, "stats align to map width")
do
    local label = map.panel.text
    local oldWidth, oldMeasured = label.GetWidth, label.GetUnboundedStringWidth
    label.GetWidth = function() return 135 end
    label.GetUnboundedStringWidth = function() return 195 end
    map:UpdateStats()
    equal(label.text:find("H|r42", 1, true) ~= nil, true, "narrow stats keep home latency")
    equal(label.text:find("W|r19ms", 1, true) ~= nil, true, "narrow stats keep world latency and units")
    local parts, latency = map.statsCache.parts, map.statsCache.compactLatency
    Suite.db.showFPS = false; map:UpdateStats()
    equal(map.statsCache.parts, parts, "stats reuse the component buffer")
    equal(map.statsCache.compactLatency, latency, "FPS changes reuse compact latency")
    equal(label.text, latency, "hiding FPS leaves no stale compact component")
    Suite.db.showFPS = true; map:UpdateStats()
    local write = label.SetText
    label.SetText = function() error("unchanged minimap stats rewritten") end
    map:UpdateStats()
    label.SetText = write
    label.GetWidth, label.GetUnboundedStringWidth = oldWidth, oldMeasured
    map:UpdateStats()
end
equal(MinimapCluster.BorderTop:IsShown(), false, "native header art is hidden")
equal(MinimapCluster.ZoneTextButton:GetParent(), MinimapCluster, "zone button retains native ownership")
MinimapCluster.ZoneTextButton.OnClick()
equal(zoneClicks, 1, "native zone button keeps its click behavior")
equal(MinimapCluster.ZoneTextButton:GetFrameLevel() > map.header:GetFrameLevel(), true, "native controls stay above custom header")
equal(tickerStarts, 1, "one ticker updates the stats")
map:Apply()
equal(tickerStarts, 1, "reapplying does not duplicate tickers")
coords.showPlayerCoords = false
TimeManagerClockButton:Hide()
map:UpdateStats()
equal(map.coordinates.text.text, "35.5, 48.6", "Suite coordinates remain available with the native CVar off")
equal(map.panel.text.text:find("17:39", 1, true) ~= nil, true, "fallback clock displays when native clock is hidden")
coords.showPlayerCoords = true
TimeManagerClockButton:Show()
map:UpdateStats()
equal(map.panel.text.text:find("35.5", 1, true), nil, "restoring native coordinates removes duplicates")
Suite.db.showFPS, Suite.db.showLatency, Suite.db.showCoordinates, Suite.db.showClock = false, false, false, false
map:UpdateStats()
equal(map.panel:IsShown(), false, "empty stats row is hidden")
Suite.db.showFPS = true
map:UpdateStats()
equal(map.panel:IsShown(), true, "stats row reappears when it has content")
Suite.db.squareMinimap = false
map:Apply()
equal(map.header:IsShown(), false, "disabling square mode restores native header")
equal(Minimap.questRingScalar, 1, "minimap stats alone preserve the normal quest ring")
equal(MinimapCluster:IsClampedToScreen(), true, "disabling square mode restores original screen clamping")
equal(Minimap:IsClampedToScreen(), false, "originally unclamped map stays unclamped after restore")
equal(MinimapCluster.BorderTop:IsShown(), true, "native header art restores")
equal(MinimapCluster.ZoneTextButton.point[2], originalZonePoint[2], "native zone anchor target restores")
equal(MinimapCluster.ZoneTextButton.point[1], originalZonePoint[1], "native zone anchor restores")
equal(MinimapCluster.ZoneTextButton.width, 135, "native zone dimensions restore")
equal(TimeManagerClockButton.point[2], originalClockPoint[2], "native clock anchor restores")
equal(TimeManagerClockButton.height, 16, "native clock size restores")
equal(TimeManagerClockTicker.fontSize, 11, "native clock font size restores")
equal(TimeManagerClockTicker.fontFlags, "", "native clock font flags restore")
equal(GameTimeFrame.height, 18, "native calendar size restores")
equal(MinimapCluster.Tracking.height, 17, "native tracking size restores")
equal(MinimapZoneText:IsShown(), true, "native zone text restores")
equal(coords.point, originalCoordsPoint, "coordinate anchors survive header restoration")
Suite.db.minimapStats = false
map:Apply()
equal(tickerCancels, 1, "disabled stats cancel the ticker")
equal(map.panel:IsShown(), false, "disabled stats hide the row")
equal(map.coordinates:IsShown(), false, "disabled stats hide the coordinate row")
equal(coords:GetAlpha(), 0.8, "native coordinate opacity restores on opt-out")
assert(loadfile("tests/minimap_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/minimap_coordinates_spec.lua"))(Suite, equal, function(value) combat = value end)
combat = true
Suite.db.squareMinimap = true
map:Apply()
equal(map.header:IsShown(), false, "header changes defer in combat")
equal(MinimapCluster:IsClampedToScreen(), true, "screen clamp changes defer in combat")
combat = false
frames[1].OnEvent(frames[1], "PLAYER_REGEN_ENABLED")
equal(map.header:IsShown(), true, "deferred header update applies after combat")
equal(MinimapCluster:IsClampedToScreen(), false, "deferred screen unclamping applies after combat")

-- Header guidance uses the native tooltip immediately and respects ownership.
Suite.db.windowTools = true
queued = {}
GameTooltip = Frame()
GameTooltip.SetOwner = function(self, owner, anchor) self.owner, self.anchor, self.lines = owner, anchor, {} end
GameTooltip.IsOwned = function(self, owner) return self.owner == owner end
menuHeader.handle:Show()
menuHeader.handle.OnEnter(menuHeader.handle)
equal(GameTooltip:IsShown(), true, "header help appears immediately")
equal(#queued, 0, "header help does not install a delay timer")
equal(GameTooltip.anchor, "ANCHOR_CURSOR", "header uses native cursor tooltip positioning")
menuHeader.handle.OnLeave(menuHeader.handle)
equal(GameTooltip:IsShown(), false, "leaving a header dismisses the native tooltip")
menuHeader.handle.OnEnter(menuHeader.handle)
equal(GameTooltip.lines[4][1]:find("Ctrl+right-click", 1, true) ~= nil, true, "header hint explains reset")
equal(GameTooltip.lines[5][1]:find("open its menu", 1, true) ~= nil, true, "bag header hint explains ordinary clicking")
GameTooltip.owner = Minimap
menuHeader.handle.OnLeave(menuHeader.handle)
equal(GameTooltip:IsShown(), true, "header leave does not hide another owner's tooltip")
menuHeader.handle.OnEnter(menuHeader.handle)
menuHeader.handle.OnMouseDown(menuHeader.handle, "LeftButton")
equal(GameTooltip:IsShown(), false, "mouse down dismisses header guidance")
menuHeader.handle.OnEnter(menuHeader.handle)
Suite.db.windowTools = false
Suite.Windows:ApplyRecord(menuHeader)
equal(GameTooltip:IsShown(), false, "disabled movement hides owned header guidance")

-- Launcher geometry follows both shapes; drag updates exist only during a gesture.
local launcher = Suite.MinimapButton
Suite.db.minimapButton, Suite.db.squareMinimap = true, false
Suite.db.minimapButtonAngle = 45
launcher:Apply()
equal(launcher.button:IsShown(), true, "minimap launcher is enabled initially")
local innerX = launcher.button.point[4] - launcher.button:GetWidth() / 2
local innerY = launcher.button.point[5] - launcher.button:GetHeight() / 2
equal(math.abs(math.sqrt(innerX * innerX + innerY * innerY) - 121) < 0.001, true, "round launcher's nearest corner sits outside the map")
equal(math.abs(launcher.button.point[4] - launcher.button.point[5]) < 0.001, true, "round launcher has matching outward diagonal offsets")
Suite.db.squareMinimap = true
launcher:Apply()
equal(math.abs(launcher.button.point[4] - launcher.button:GetWidth() / 2 - 121) < 0.001, true, "square launcher inner edge aligns outside the right minimap border")
equal(math.abs(launcher.button.point[5] - launcher.button:GetHeight() / 2 - 121) < 0.001, true, "square launcher inner edge aligns outside the top minimap border")
local scale = Minimap:GetEffectiveScale()
cursorX, cursorY = (500 + 134) * scale, 400 * scale
launcher.button.OnMouseDown()
launcher.button.OnDragStart()
equal(launcher.dragging, true, "launcher drag begins outside combat")
equal(Suite.db.minimapButtonAngle, 0, "drag cursor is converted through minimap scale")
equal(type(launcher.button.OnUpdate), "function", "drag installs a temporary update")
cursorX, cursorY = 500 * scale, (400 - 134) * scale
launcher.button.OnUpdate()
equal(math.abs(Suite.db.minimapButtonAngle - 270) < 0.001, true, "drag continues around the bottom edge")
launcher.button.OnDragStop()
equal(launcher.button.OnUpdate, nil, "ending drag removes the update")
local guiWasShown = Suite.GUI.frame:IsShown()
launcher.button.OnClick()
equal(Suite.GUI.frame:IsShown(), guiWasShown, "drag release does not accidentally open settings")
launcher.button.OnMouseDown()
launcher.button.OnClick()
equal(Suite.GUI.frame:IsShown(), not guiWasShown, "ordinary launcher click toggles settings")
Suite.db.guiPosition = { x = 2, y = 2 }
launcher.button.OnClick(launcher.button, "RightButton")
equal(next(Suite.db.guiPosition), nil, "right-click launcher clears saved GUI position")
equal(Suite.GUI.frame.point[1], "CENTER", "right-click centers GUI anchor")
equal(Suite.GUI.frame.point[4], 0, "right-click resets horizontal GUI offset")
equal(Suite.GUI.frame.point[5], 0, "right-click resets vertical GUI offset")
equal(Suite.GUI.frame:IsShown(), true, "right-click opens settings instead of toggling them closed")
equal(Suite.GUI.frame.clamped, false, "Suite settings may slide beyond screen edges")
combat = true
Suite.db.guiPosition = { x = 2, y = 2 }
launcher.button.OnClick(launcher.button, "RightButton")
equal(Suite.db.guiPosition.x, 2, "combat reset waits without changing saved placement")
equal(type(Suite.pending.guiResetPosition), "function", "combat reset queues until safe")
combat = false
Suite.pending.guiResetPosition(); Suite.pending.guiResetPosition = nil
equal(next(Suite.db.guiPosition), nil, "queued reset clears placement after combat")
combat = true
local savedAngle = Suite.db.minimapButtonAngle
launcher.button.OnMouseDown()
launcher.button.OnDragStart()
equal(launcher.button.OnUpdate, nil, "launcher cannot start repositioning in combat")
equal(Suite.db.minimapButtonAngle, savedAngle, "combat drag preserves the saved angle")
combat = false
launcher.button.OnDragStart()
equal(type(launcher.button.OnUpdate), "function", "launcher starts its gesture updater before combat")
combat = true
launcher.events.OnEvent(launcher.events, "PLAYER_REGEN_DISABLED")
equal(launcher.dragging, false, "combat entry immediately cancels an existing launcher drag")
equal(launcher.button.OnUpdate, nil, "combat entry removes the launcher updater without waiting for another frame")
equal(Suite.db.minimapButtonAngle, savedAngle, "combat interruption retains the last launcher angle")
combat = false
Suite.db.minimapButton = false
launcher:Apply()
equal(launcher.button:IsShown(), false, "launcher can be hidden independently")
Suite.db.minimapButton = true
launcher:Apply()
equal(launcher.button:IsShown(), true, "launcher can be shown again")
equal(Suite.db.minimapButtonAngle, savedAngle, "hiding the launcher preserves its position")
GameTooltip = Frame()
GameTooltip.SetOwner = function(self, owner) self.owner, self.lines = owner, {} end
GameTooltip.IsOwned = function(self, owner) return self.owner == owner end
launcher.button.OnEnter()
equal(GameTooltip:IsShown(), true, "launcher hover explains its controls")
equal(GameTooltip.lines[2][1]:find("Drag", 1, true) ~= nil, true, "launcher help teaches dragging")
launcher.button.OnLeave()
equal(GameTooltip:IsShown(), false, "launcher help hides on leave")
GameTooltip.owner = Minimap
GameTooltip:Show()
launcher:HideTooltip()
equal(GameTooltip:IsShown(), true, "launcher does not hide another tooltip owner's content")
Suite.GUI:Select("minimap")
equal(#Suite.GUI.rows, 8, "minimap page includes launcher and drawer toggles")
equal(Suite.GUI.rows[1].label.text, "Minimap button", "launcher visibility setting is easy to find")
equal(-Suite.GUI.rows[8].point[3] + Suite.GUI.rows[8].height < Suite.GUI.content.height - 28, true, "eight minimap settings fit above the footer")
equal(Suite.GUI.rows[2].label.text, "Addon button drawer", "drawer has its independent minimap setting")

-- Model elapsed time and server responses: mouseover must work without targeting/clicking.
do
    local now, timers, sent = 100, {}, {}
    local units = { player = "self" }
    local levels, inspectable = {}, true
    GetTime = function() return now end
    UnitGUID = function(unit) return units[unit] end
    UnitTokenFromGUID = function(guid)
        if units.target == guid then return "target" end -- Deliberately misses mouseover.
        if units.player == guid then return "player" end
    end
    CanInspect = function() return inspectable end
    C_PaperDollInfo.GetInspectItemLevel = function(unit) return levels[units[unit]] end
    C_Timer.NewTimer = function(delay, callback)
        local timer = { at = now + delay, callback = callback, Cancel = function(self) self.cancelled = true end }
        timers[#timers + 1] = timer
        return timer
    end
    hooksecurefunc("NotifyInspect", function(unit) sent[#sent + 1] = { unit = unit, guid = units[unit], at = now } end)
    local function Advance(seconds)
        local finish, steps = now + seconds, 0
        while true do
            local nextIndex
            for index, timer in ipairs(timers) do
                if not timer.cancelled and timer.at <= finish and (not nextIndex or timer.at < timers[nextIndex].at) then nextIndex = index end
            end
            if not nextIndex then break end
            local timer = table.remove(timers, nextIndex)
            now = timer.at
            timer.callback()
            steps = steps + 1
            assert(steps < 1000, "inspect timers must remain bounded")
        end
        now = finish
    end
    local function TimerCount()
        local count = 0
        for _, timer in ipairs(timers) do if not timer.cancelled then count = count + 1 end end
        return count
    end
    local tips = Suite.Tooltips
    tips:CancelInspect()
    tips.cache, tips.lastInspect = {}, -10
    Suite.db.playerItemLevel, Suite.db.classNames = true, false
    InspectFrame = nil
    local playerTip = Frame("InspectTestTooltip")
    playerTip.GetPrimaryTooltipData = function(self) return self.data end
    playerTip.GetUnit = function() return nil end -- Native shim cannot resolve an untargeted player.
    playerTip.NumLines = function(self) return #self.lines end
    playerTip.AddDoubleLine = function(self, label, value)
        local left, right = Frame(), Frame()
        left:SetText(label); right:SetText(value)
        self.lines[#self.lines + 1] = { label, value, left = left, right = right }
        _G[self.name .. "TextLeft" .. #self.lines] = left
        _G[self.name .. "TextRight" .. #self.lines] = right
    end
    local function Hover(guid)
        if playerTip.OnTooltipCleared then playerTip.OnTooltipCleared(playerTip) end
        playerTip.lines, playerTip.data = {}, { guid = guid }
        units.mouseover = guid
        playerTip:Show()
        tooltipCallbacks[2](playerTip, playerTip.data)
    end
    local function Ready(guid) tips.events.OnEvent(tips.events, "INSPECT_READY", guid) end
    Hover("mageA")
    equal(TimerCount(), 1, "untargeted mouseover queues an inspect even when the native shim returns nil")
    tooltipCallbacks[2](playerTip, playerTip.data)
    equal(TimerCount(), 1, "repeated unit callbacks coalesce the pending inspect")
    Advance(0.11)
    equal(#sent, 1, "cold mouseover starts inspection within a tenth of a second")
    equal(sent[1].unit, "mouseover", "inspection uses mouseover without selecting a target")
    equal(units.target, nil, "player remains untargeted")
    Ready("unrelated")
    equal(#playerTip.lines, 0, "unrelated inspect responses cannot fill the hovered player's tooltip")
    levels.mageA = 0
    Ready("mageA")
    equal(tips.cache.mageA, nil, "zero inspect data is not cached as an equipment level")
    levels.mageA = 18.6
    Advance(0.21)
    equal(playerTip.lines[1].left.text, "Item Level", "fresh inspect data keeps the left-column label")
    equal(playerTip.lines[1].right.text, "19", "late item data fills the rounded right-column value")
    equal(#sent, 1, "briefly delayed item data does not require another server request")
    equal(TimerCount(), 0, "successful inspection cancels its timeout and retry timers")
    Hover("mageA")
    tooltipCallbacks[2](playerTip, playerTip.data)
    equal(#playerTip.lines, 1, "cached player levels update one row without duplicate annotations")
    equal(#sent, 1, "cached hover requires no new inspect")

    Hover("mageB")
    Advance(0.11)
    equal(#sent, 1, "cold player waits for the shared inspect cooldown")
    equal(TimerCount(), 1, "cooldown retains a scheduled request instead of dropping the hover")
    Advance(2.7)
    equal(sent[#sent].guid, "mageB", "cold player automatically inspects after cooldown without another hover or click")
    levels.mageB = 20
    Ready("mageB")
    equal(playerTip.lines[1].right.text, "20", "queued inspect fills the current player's tooltip")

    Hover("mageC")
    Advance(3.01)
    equal(sent[#sent].guid, "mageC", "third player begins an inspect")
    Hover("mageD")
    levels.mageC = 30
    Ready("mageC")
    equal(#playerTip.lines, 0, "leaving a player prevents its late response from appearing on the next tooltip")
    Advance(3.01)
    equal(sent[#sent].guid, "mageD", "new hover is not blocked by the abandoned player's eight-second timeout")
    levels.mageD = 22
    Ready("mageD")

    Hover("timeout")
    Advance(3.01)
    local beforeRetry = #sent
    Advance(8.01)
    equal(#sent, beforeRetry + 1, "missing server response automatically retries while still hovering")
    levels.timeout = 24
    Ready("timeout")
    equal(playerTip.lines[1].right.text, "24", "a retry response fills the tooltip without clicking")

    Hover("hidden")
    Advance(3.01)
    playerTip:Hide(); playerTip.OnHide(playerTip)
    local beforeHidden = #sent
    Advance(9)
    Ready("hidden")
    equal(#sent, beforeHidden, "hiding the tooltip cancels all inspect retries")
    equal(tips.inspectRequest, nil, "hidden tooltip retains no pending inspect")

    Hover("busy")
    Advance(0.11)
    local beforeExternal = #sent
    NotifyInspect("mouseover") -- Even an external request for the same GUID owns the inspect context.
    Advance(9)
    equal(#sent, beforeExternal + 1, "external inspect takes ownership without automatic addon reinspection")
    equal(tips.inspectRequest, nil, "external inspect cancels our bookkeeping and timeout")

    combat = true
    Hover("combat")
    equal(TimerCount(), 0, "combat hover creates no inspect timer")
    combat = false
    tips.events.OnEvent(tips.events, "PLAYER_REGEN_ENABLED")
    Advance(0.11)
    equal(sent[#sent].guid, "combat", "visible hover resumes inspection on leaving combat")
    combat = true
    tips.events.OnEvent(tips.events, "PLAYER_REGEN_DISABLED")
    equal(TimerCount(), 0, "entering combat cancels an active inspect timeout")
    combat = false

    inspectable = { secret = true }
    Hover("restricted")
    local beforeRestricted = #sent
    Advance(1.11)
    equal(#sent, beforeRestricted, "secret CanInspect result is never treated as permission to inspect")
    Suite.db.playerItemLevel = false
    tips:Apply()
    equal(TimerCount(), 0, "disabling player item levels cancels the pending retry")

    Suite.db.playerItemLevel, inspectable = true, true
    Hover("noResponse")
    local beforeBounded = #sent
    Advance(26)
    equal(#sent - beforeBounded, 3, "unresponsive player receives at most three inspect requests per hover")
    equal(TimerCount(), 0, "unresponsive hover does not leave an endless polling timer")
    equal(tips.cache.noResponse, nil, "unresponsive inspection does not invent or cache an item level")
    Hover({ secret = true })
    equal(TimerCount(), 0, "secret tooltip identity cannot schedule an inspect")
end

assert(loadfile("tests/character_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/macros_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/camping_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/meters_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/windows_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/actionbars_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/actionbar_skin_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/keybinds_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/quest_tracker_skin_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/quest_tracker_state_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/hud_skin_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/buff_borders_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/unitframes_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/targetthreat_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/vendor_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/merchant_known_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/inventory_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/offlinebank_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/minimapdrawer_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/mail_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/chat_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/chat_copy_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/items_spec.lua"))(Suite, equal)
assert(loadfile("tests/quests_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/loot_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/bagsort_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/bankdeposit_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/profession_leveling_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/bagsortdirection_spec.lua"))(Suite, equal, function(value) combat = value end)
assert(loadfile("tests/combinedbags_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/bagspace_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/questitem_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/worldmap_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/settings_spec.lua"))(Suite, equal, Frame, function(value) combat = value end, frames[1])
assert(loadfile("tests/setup_spec.lua"))(Suite, equal, Frame, function(value) combat = value end, frames[1])
assert(loadfile("tests/missing_buffs_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/combat_buffs_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/inventorysearch_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/dashboard_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/profession_cooldowns_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/bag_money_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/inventory_browser_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/scrollbars_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/gui_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/workspace_layout_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/qol_trio_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/boat_timer_spec.lua"))(Suite, equal)
assert(loadfile("tests/flight_timer_spec.lua"))(Suite, equal)
assert(loadfile("tests/audio_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/autoopen_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/leveling_spec.lua"))(Suite, equal, Frame, function(value) combat = value end, frames[1])
assert(loadfile("tests/training_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/training_spellbook_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/window_layers_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/settings_profiles_spec.lua"))(Suite, equal, Frame, function(value) combat = value end, frames[1])
assert(loadfile("tests/nameplates_spec.lua"))(Suite,equal,function(value) combat=value end)
assert(loadfile("tests/chat_history_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/theme_spec.lua"))(Suite, equal, Frame, function(value) combat = value end, frames[1])
assert(loadfile("tests/journey_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/training_catalog_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/combat_indicator_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/proc_alerts_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/equipment_sets_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/equipment_icon_search_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/talent_planner_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/shortcuts_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/release_tools_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/supply_input_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/window_placement_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/diagnostics_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/version_check_spec.lua"))(Suite, equal, function(value) combat = value end)
assert(loadfile("tests/menus_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/shopping_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/itemrules_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/gear_removed_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/feature_review_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/inventory_filters_spec.lua"))(Suite, equal)
assert(loadfile("tests/list_icons_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/item_link_click_spec.lua"))(Suite, equal, function(value) combat = value end)
assert(loadfile("tests/merchant_restock_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
assert(loadfile("tests/profession_routes_spec.lua"))(Suite, equal, Frame, function(value) combat = value end)
equal(Suite.lastFailedOperation, nil, "no unexpected isolated runtime errors during addon checks")
print("Behavior checks passed: " .. checks)
