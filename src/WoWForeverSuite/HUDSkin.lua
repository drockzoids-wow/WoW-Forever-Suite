local _, Suite = ...
local Skin = { properties = {}, panels = {}, watched = {} }
Suite.HUDSkin = Skin
table.insert(Suite.modules, Skin)

local function Read(value, kind) return Suite.IsReadable(value) and type(value) == kind end
local function Channel(value) return Read(value, "number") and value == value and value >= 0 and value <= 1 end
local function Positive(value) return Read(value, "number") and value == value and value > 0 and value < math.huge end
local function ButtonPixel(parent)
    if type(GetPhysicalScreenSize) ~= "function" or type(parent.GetEffectiveScale) ~= "function" then return end
    local _, height = GetPhysicalScreenSize()
    local scale = parent:GetEffectiveScale()
    if not Positive(height) or not Positive(scale) then return end
    local pixel = 768 / height / scale
    if Positive(pixel) then return pixel end
end
local function Enabled(key) return Suite.db and Read(Suite.db[key], "boolean") and Suite.db[key] end
local function AnyEnabled()
    return Enabled("statusBarSkin") or Enabled("maxLevelHonorBar") or Enabled("bagBarSkin") or Enabled("microBarSkin")
end
local function PublicCall(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and Suite.IsReadable(value) then return value end
end
function Skin:SegmentPercent(db)
    db = db or Suite.db
    return Read(db, "table") and Read(db.progressBarSegmentPercent, "number") and db.progressBarSegmentPercent == 5 and 5 or 10
end
local function Usable(object)
    if not Suite.IsReadable(object) or (type(object) ~= "table" and type(object) ~= "userdata") then return false end
    if type(object.IsForbidden) == "function" then
        local forbidden = object:IsForbidden()
        if not Read(forbidden, "boolean") or forbidden then return false end
    end
    return true
end
local function Anchorable(object)
    if not Usable(object) then return false end
    if type(object.IsAnchoringRestricted) == "function" then
        local restricted = object:IsAnchoringRestricted()
        if not Read(restricted, "boolean") or restricted then return false end
    end
    return true
end
local function Unprotected(object)
    if not Usable(object) or type(object.IsProtected) ~= "function" then return false end
    local protected = object:IsProtected()
    return Read(protected, "boolean") and not protected
end
local function TextPreference(value)
    return Read(value, "string") and (value == "0" or value == "1") and value or nil
end
local function NativeTextPreference()
    if not Read(C_CVar, "table") or type(C_CVar.GetCVarInfo) ~= "function"
        or type(C_CVar.SetCVar) ~= "function" then return end
    local value, _, _, _, locked, secure, readOnly = C_CVar.GetCVarInfo("xpBarText")
    -- SetCVar requires a public, writable, nonsecure setting. Never infer permission from its name.
    if not TextPreference(value) or not Read(locked, "boolean") or locked
        or not Read(secure, "boolean") or secure or not Read(readOnly, "boolean") or readOnly then return end
    return value
end
function Skin:ValuesSetting()
    if not Suite.db or self.writingValues then return end
    local enabled = not self.loggingOut and Enabled("statusBarSkin") and Enabled("progressBarValues")
    local saved = TextPreference(Suite.db.progressBarTextRestore)
    if not enabled and not saved then return end
    local current = NativeTextPreference()
    if not current then return end
    if self.valuesCVar ~= C_CVar then
        if InCombatLockdown() or type(hooksecurefunc) ~= "function" then return end
        self.valuesCVar = C_CVar
        local function Observe(name, value)
            if self.loggingOut or self.writingValues or not Read(name, "string") or name:lower() ~= "xpbartext"
                or not Suite.db or (not (Enabled("statusBarSkin") and Enabled("progressBarValues"))
                    and not TextPreference(Suite.db.progressBarTextRestore)) then return end
            -- Keep the caller's request, rather than our correction from a nested native setter.
            local requested = TextPreference(value)
            if Read(value, "boolean") then requested = value and "1" or "0"
            elseif Read(value, "number") and (value == 0 or value == 1) then requested = tostring(value) end
            Suite.db.progressBarTextRestore = NativeTextPreference() and requested or nil
            if AnyEnabled() then self:Queue() else self:Apply() end
        end
        hooksecurefunc(C_CVar, "SetCVar", Observe)
        -- The legacy alias is still used by native settings helpers and other addons.
        if type(SetCVar) == "function" then hooksecurefunc("SetCVar", Observe) end
    end
    if enabled then
        if not saved then Suite.db.progressBarTextRestore = current end
    elseif current ~= "1" or current == saved then
        -- Already restored, or another owner changed the native preference while we were inactive.
        Suite.db.progressBarTextRestore = nil
        return
    end
    local desired = enabled and "1" or saved
    if current ~= desired then
        self.writingValues = true
        local success = C_CVar.SetCVar("xpBarText", desired)
        self.writingValues = nil
        if not Read(success, "boolean") or not success or NativeTextPreference() ~= desired then return end
    end
    if not enabled then Suite.db.progressBarTextRestore = nil end
end
function Skin:Options(db)
    db = db or Suite.db or {}
    local function Dimension(value, minimum, maximum, fallback)
        if not Positive(value) then return fallback end
        return math.max(minimum, math.min(maximum, math.floor(value + 0.5)))
    end
    return Dimension(db.progressBarWidth, 120, 1600, 600), Dimension(db.progressBarHeight, 6, 40, 14)
end
local function Snapshot(object, kind)
    local get = kind == "Shown" and "IsShown" or "Get" .. kind
    if not Usable(object) or type(object[get]) ~= "function"
        or type(object["Set" .. kind]) ~= "function" then return end
    local values = { object[get](object) }
    if #values ~= (kind == "VertexColor" and 4 or kind == "Size" and 2 or 1) then return end
    for _, value in ipairs(values) do
        if kind == "Shown" then
            if not Read(value, "boolean") then return end
        elseif kind == "Size" or kind == "Height" then
            if not Positive(value) then return end
        elseif not Channel(value) then return end
    end
    return values
end
local function Same(left, right)
    for index, value in ipairs(left) do if value ~= right[index] then return false end end
    return true
end
local function Remember(record, current)
    if not current then record.saved = nil; return end
    if record.saved and record.applied and (record.kind == "Size" or record.kind == "Height") then
        -- Native layout can reuse an overridden axis. Preserve its original size until that axis actually changes.
        for index, value in ipairs(current) do if value ~= record.applied[index] then record.saved[index] = value end end
    else record.saved = current end
end
local function Write(record, values)
    record.writing = true
    record.object["Set" .. record.kind](record.object, unpack(values))
    record.writing = nil
end
local function Restore(record)
    if not record.active then return end
    record.active = nil
    if record.saved and Usable(record.object) and type(record.object["Set" .. record.kind]) == "function"
        and ((record.kind ~= "Size" and record.kind ~= "Height") or Anchorable(record.object)) then
        Write(record, record.saved)
        if record.kind == "Size" then Skin:Resize(record.object) end
    end
    record.saved, record.applied = nil, nil
end
function Skin:Property(object, kind, key, pass, desired)
    local current = Snapshot(object, kind)
    local record = Usable(object) and self.properties[object]
    if not current then
        if record then record.saved = nil end
        return false
    end
    if type(hooksecurefunc) ~= "function" then return false end
    if not record then
        record = { object = object, kind = kind }
        self.properties[object] = record
        local function Observe()
            if record.writing then return end
            -- An unreadable native update invalidates the snapshot instead of replaying an older value.
            if record.active then Remember(record, Snapshot(object, kind)) end
            if Enabled(key) then self:Queue() end
        end
        if kind == "Shown" then
            local function ObserveShown(value)
                if record.writing then return end
                -- Capture the native request explicitly: nested Hide/SetShown hooks can otherwise
                -- mistake our immediate combat Show for the owner's intended visibility.
                if record.active then
                    Remember(record, Read(value, "boolean") and Snapshot(object, kind) and { value } or nil)
                end
                if Enabled(key) then self:Queue() end
            end
            hooksecurefunc(object, "SetShown", function(_, value) ObserveShown(value) end)
            if type(object.Show) == "function" then hooksecurefunc(object, "Show", function() ObserveShown(true) end) end
            if type(object.Hide) == "function" then hooksecurefunc(object, "Hide", function() ObserveShown(false) end) end
        else hooksecurefunc(object, "Set" .. kind, Observe) end
        for _, method in ipairs(kind == "Size" and { "SetWidth", "SetHeight" } or {}) do
            if type(object[method]) == "function" then
                hooksecurefunc(object, method, Observe)
            end
        end
    end
    if not record.active then record.saved = current
    elseif not Same(current, record.applied) then Remember(record, current) end
    if not record.saved then return false end
    record.active, record.seen = true, pass
    local changed = not Same(current, desired)
    if changed then Write(record, desired) end
    record.applied = desired
    return true, changed
end
function Skin:CombatValues()
    -- Only visibility of previously prepared, readable, unprotected native labels is allowed here.
    -- Never discover/create widgets, install hooks, resize, or invoke native formatters in combat.
    for object, record in pairs(self.properties) do
        local bar = record.progressBar
        if record.kind == "Shown" and Unprotected(bar) and Unprotected(bar.OverlayFrame)
            and Unprotected(object) and Suite.IsReadable(bar.OverlayFrame.Text) and bar.OverlayFrame.Text == object then
            local current = Snapshot(object, "Shown")
            if not current then record.saved = nil
            elseif Enabled("statusBarSkin") and Enabled("progressBarValues") then
                if not record.active then record.saved = current; record.active = true end
                if record.saved then
                    local desired = { true }
                    if not Same(current, desired) then Write(record, desired) end
                    record.applied = desired
                end
            else Restore(record) end
        end
    end
end
function Skin:Suppress(object, kind, key, pass)
    return self:Property(object, kind, key, pass, kind == "Alpha" and { 0 } or { 1, 1, 1, 0 })
end
function Skin:Watch(object, key, methods)
    if not Usable(object) or self.watched[object] or type(hooksecurefunc) ~= "function" then return end
    self.watched[object] = true
    local function Queue()
        if not self.sizing and (Enabled(key) or key == "statusBarSkin" and Enabled("maxLevelHonorBar")) then self:Queue() end
    end
    if type(object.HookScript) == "function" then
        object:HookScript("OnShow", Queue)
        object:HookScript("OnHide", Queue)
    end
    for _, method in ipairs(methods or {}) do
        if type(object[method]) == "function" then hooksecurefunc(object, method, Queue) end
    end
end
function Skin:Resize(container, checkOnly)
    local adjustment = STATUS_BAR_SIZE_ADJUSTMENT
    if not Anchorable(container) or not Read(container.bars, "table") or type(container.ResizeContainerBars) ~= "function"
        or type(container.GetWidth) ~= "function" or type(container.GetHeight) ~= "function"
        or not Positive(adjustment) or adjustment > 16 then return false end
    local width, height = container:GetWidth(), container:GetHeight()
    if not Positive(width) or not Positive(height) or width <= adjustment or height <= adjustment then return false end
    local bars = {}
    for index = 1, 33 do
        local bar = container.bars[index]
        if not Suite.IsReadable(bar) then return false end
        if bar == nil then break end
        if index > 32 or not Anchorable(bar) or not Anchorable(bar.StatusBar)
            or type(bar.SetSize) ~= "function" or type(bar.StatusBar.SetSize) ~= "function" then return false end
        bars[#bars + 1] = bar
    end
    if checkOnly then return true end
    self.sizing = true
    container:ResizeContainerBars()
    for _, bar in ipairs(bars) do
        if Usable(bar.ExhaustionTick) and type(bar.UpdateTick) == "function" and type(bar.IsShown) == "function" then
            local shown = bar:IsShown()
            if Read(shown, "boolean") and shown then bar:UpdateTick() end
        end
    end
    self.sizing = nil
    return true
end
function Skin:Dimensions(container, pass)
    local adjustment = STATUS_BAR_SIZE_ADJUSTMENT
    if not Enabled("progressBarCustomSize") or not self:Resize(container, true) then return false end
    local width, height = self:Options()
    local success, changed = self:Property(container, "Size", "statusBarSkin", pass, { width + adjustment, height + adjustment })
    if success and changed then self:Resize(container) end
    return success
end
function Skin:Progress(bar, pass, customSize)
    if Enabled("progressBarValues") and Usable(bar.OverlayFrame) then
        local success, changed = self:Property(bar.OverlayFrame.Text, "Shown", "statusBarSkin", pass, { true })
        if success then self.properties[bar.OverlayFrame.Text].progressBar = bar end
        -- Honor initially fills its label on hover; use its existing formatter without reading/formatting values here.
        if success and changed and type(bar.UpdateOverlayFrameText) == "function" and type(bar.IsShown) == "function" then
            local shown = bar:IsShown()
            if Read(shown, "boolean") and shown then bar:UpdateOverlayFrameText() end
        end
    end
    if customSize and Anchorable(bar.ExhaustionLevelFillBar) then
        local _, height = self:Options()
        self:Property(bar.ExhaustionLevelFillBar, "Height", "statusBarSkin", pass, { height })
    end
    self:ProgressSegments(bar.StatusBar)
end
function Skin:ProgressSegments(status)
    local panel = self.panels[status]
    if not panel then return end
    local width = type(status.GetWidth) == "function" and status:GetWidth()
    if Enabled("progressBarSegments") and Positive(width) then
        local percent = self:SegmentPercent()
        local sections = 100 / percent
        panel.segments = panel.segments or {}
        for index = #panel.segments + 1, sections - 1 do
            local line = status:CreateTexture(nil, "OVERLAY", nil, 6)
            line:SetWidth(1); Suite.Theme:Texture(line, 0.35)
            panel.segments[index] = line
        end
        if panel.segmentWidth ~= width or panel.segmentPercent ~= percent then
            panel.segmentWidth, panel.segmentPercent = width, percent
            for index, line in ipairs(panel.segments) do
                if index < sections then
                    line:ClearAllPoints()
                    line:SetPoint("TOPLEFT", status, "TOPLEFT", width * index / sections, -1)
                    line:SetPoint("BOTTOMLEFT", status, "BOTTOMLEFT", width * index / sections, 1)
                end
            end
        end
        for index, line in ipairs(panel.segments) do if index < sections then line:Show() else line:Hide() end end
    elseif panel.segments then
        for _, line in ipairs(panel.segments) do line:Hide() end
    end
end
function Skin:Paint(record)
    if InCombatLockdown() or not record.active or not Enabled(record.key) or not Usable(record.parent) then return end
    local pressed = record.pressed
    if type(record.parent.GetButtonState) == "function" then
        local state = record.parent:GetButtonState()
        pressed = Read(state, "string") and state == "PUSHED"
    end
    local highlighted = record.hovered or pressed
    record.background:SetColorTexture(pressed and 0.10 or highlighted and 0.07 or 0.035,
        pressed and 0.23 or highlighted and 0.15 or 0.05,
        pressed and 0.21 or highlighted and 0.15 or 0.065, 0.95)
    for _, edge in ipairs(record.edges) do Suite.Theme:Texture(edge, highlighted and 1 or 0.55) end
end
function Skin:Panel(parent, key, pass, button, backgroundParent, bounds)
    if not Anchorable(parent) or type(parent.CreateTexture) ~= "function" then return end
    local record = self.panels[parent]
    bounds = bounds or parent
    local inset = key == "microBarSkin" and 3 or 0
    if not record then
        record = { parent = parent, key = key, edges = {}, textures = {} }
        self.panels[parent] = record
        local function Texture(layer, level, owner)
            local texture = (owner or parent):CreateTexture(nil, layer, nil, level)
            if button then
                -- Round only Suite artwork; native bars keep their Edit Mode geometry and rendering preferences.
                if type(texture.SetRoundLayoutToNearestPixel) == "function" then texture:SetRoundLayoutToNearestPixel(true) end
                if type(texture.SetSnapToPixelGrid) == "function" then texture:SetSnapToPixelGrid(false) end
                if type(texture.SetTexelSnappingBias) == "function" then texture:SetTexelSnappingBias(0) end
            end
            record.textures[#record.textures + 1] = texture
            return texture
        end
        -- XP prediction belongs to the bar wrapper. A backdrop on its higher-level
        -- StatusBar child covers that native texture even on the BACKGROUND layer.
        record.background = Texture("BACKGROUND", -7, backgroundParent)
        record.background:SetColorTexture(0.035, 0.05, 0.065, 0.95)
        for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
            local edge = Texture("OVERLAY", 7)
            if side == "TOP" or side == "BOTTOM" then edge:SetHeight(1) else edge:SetWidth(1) end
            Suite.Theme:Texture(edge, 0.55)
            record.edges[#record.edges + 1] = edge
        end
        if button then
            local function Paint() self:Paint(record) end
            parent:HookScript("OnEnter", function() record.hovered = true; Paint() end)
            parent:HookScript("OnLeave", function() record.hovered, record.pressed = nil, nil; Paint() end)
            parent:HookScript("OnMouseDown", function(_, mouseButton)
                if Read(mouseButton, "string") and mouseButton == "LeftButton" then record.pressed = true; Paint() end
            end)
            parent:HookScript("OnMouseUp", function() record.pressed = nil; Paint() end)
            parent:HookScript("OnHide", function() record.hovered, record.pressed = nil, nil end)
            if type(parent.SetButtonState) == "function" then hooksecurefunc(parent, "SetButtonState", Paint) end
        end
    end
    if record.bounds ~= bounds then
        -- Bag artwork follows the inset native icon, while the button keeps its full hit area.
        record.background:ClearAllPoints()
        record.background:SetPoint("TOPLEFT", bounds, "TOPLEFT", inset, -inset)
        record.background:SetPoint("BOTTOMRIGHT", bounds, "BOTTOMRIGHT", -inset, inset)
        for index, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
            local edge = record.edges[index]
            edge:ClearAllPoints()
            if side == "TOP" or side == "BOTTOM" then
                local y = side == "TOP" and -inset or inset
                edge:SetPoint(side .. "LEFT", bounds, side .. "LEFT", inset, y)
                edge:SetPoint(side .. "RIGHT", bounds, side .. "RIGHT", -inset, y)
            else
                local x = side == "LEFT" and inset or -inset
                edge:SetPoint("TOP" .. side, bounds, "TOP" .. side, x, -inset)
                edge:SetPoint("BOTTOM" .. side, bounds, "BOTTOM" .. side, x, inset)
            end
        end
        record.bounds = bounds
    end
    if button then
        local pixel = ButtonPixel(parent)
        if pixel and record.pixel ~= pixel then
            record.pixel = pixel
            for index, edge in ipairs(record.edges) do
                if index <= 2 then edge:SetHeight(pixel) else edge:SetWidth(pixel) end
            end
        end
    end
    record.active, record.seen = true, pass
    for _, texture in ipairs(record.textures) do texture:Show() end
    if button then
        if type(parent.IsMouseOver) == "function" then
            local hovered = parent:IsMouseOver()
            record.hovered = Read(hovered, "boolean") and hovered or nil
        end
        self:Paint(record)
    end
end
function Skin:Dividers(owner, key, pass, status)
    for _, name in ipairs(status and { "HorizontalDividersPool" } or { "HorizontalDividersPool", "VerticalDividersPool" }) do
        local pool = owner[name]
        if Read(pool, "table") and type(pool.EnumerateActive) == "function" then
            local count = 0
            for divider in pool:EnumerateActive() do
                count = count + 1
                if count > 64 then break end
                if Usable(divider) then
                    self:Suppress(status and divider.BarDividerTexture or divider,
                        status and "VertexColor" or "Alpha", key, pass)
                end
            end
        end
    end
end
function Skin:ReputationTexture(status)
    if InCombatLockdown() or not Usable(status) or type(status.ApplyPendingTextures) ~= "function"
        or type(status.IsDirty) ~= "function" or type(status.IsAnimating) ~= "function" then return end
    local atlas = status.pendingBarTexture
    if not Read(atlas, "string") or not atlas:match("^UI%-HUD%-ExperienceBar%-Fill%-Reputation%-Faction%-[A-Za-z]+$") then return end
    local flare, rollover = status.pendingGainFlareAnimationTexture, status.pendingLevelUpTexture
    if not Suite.IsReadable(flare) or not Suite.IsReadable(rollover)
        or not (flare == nil and rollover == nil or type(flare) == "string" and type(rollover) == "string") then return end
    local dirtyOK, dirty = pcall(status.IsDirty, status)
    local animatingOK, animating = pcall(status.IsAnimating, status)
    if not dirtyOK or not animatingOK or not Suite.IsReadable(dirty) or not Suite.IsReadable(animating)
        or dirty or animating then return end
    local animation = status.LevelUpRolloverAnimation
    if not Suite.IsReadable(animation) then return end
    if animation then
        if not Usable(animation) or type(animation.IsPlaying) ~= "function" then return end
        local playing = animation:IsPlaying()
        if not Read(playing, "boolean") or playing then return end
    end
    -- Native faction updates can leave a texture queued with no rollover to
    -- consume it. Apply that queued art through the native texture-only path.
    status:ApplyPendingTextures()
end

local progressManagerMethods = { "UpdateBarsShown", "CheckForLayoutChange", "UpdateBarVisuals" }
local progressContainerMethods = { "UpdateDividers", "SetShownBar", "ApplyPendingBarToShow", "ResizeContainerBars" }

local function RemainingAmount(amount)
    local number = PublicCall(BreakUpLargeNumbers, amount) or tostring(amount)
    return "|cffffb347" .. number .. "|r"
end

local function ReputationDetail(bar, text)
    local api = C_Reputation
    local data = Read(api, "table") and PublicCall(api.GetWatchedFactionData)
    if not Read(data, "table") or not Positive(data.factionID) or not Read(bar.factionID, "number")
        or data.factionID ~= bar.factionID or not Read(bar.friendshipID, "number") or bar.friendshipID ~= 0 then return end
    local rank, low, high, standing = data.reaction, data.currentReactionThreshold, data.nextReactionThreshold, data.currentStanding
    if not Positive(rank) or rank >= 8 or rank % 1 ~= 0 or not Read(low, "number") or not Read(high, "number")
        or not Read(standing, "number") or not (low <= standing and standing < high and high - low <= 2147483647) then return end
    -- SetBarText runs before Blizzard stores the new value/max. Match the native
    -- range so special tracks and a changing watched faction keep their own text.
    local value, maximum = standing - low, high - low
    local range = (" %d / %d"):format(value, maximum)
    if text:sub(-#range) ~= range then return end
    local nextRank = _G["FACTION_STANDING_LABEL" .. (rank + 1)]
    if not Read(nextRank, "string") or nextRank == "" then return end
    local left = RemainingAmount(high - standing)
    local percent = math.floor(value * 100 / maximum)
    return (" (%s to %s) - %d%% Complete"):format(left, nextRank, percent), (" (%d%%)"):format(percent)
end

local function ExperienceDetail()
    local value, maximum = PublicCall(UnitXP, "player"), PublicCall(UnitXPMax, "player")
    if not Positive(maximum) then return end
    local rested = Suite.CharacterDashboard:LiveRestedLabel(maximum)
    local suffix = rested and " - " .. rested:gsub(" rested", " Rested")
    if not Read(value, "number") or not (value >= 0 and value <= maximum) then return suffix end
    local left = RemainingAmount(maximum - value)
    return (" (%s remaining)"):format(left) .. (suffix or ""), suffix
end

local function SeasonRank()
    -- Camelot's PvPRankFrame tracks Rank Points separately from spendable Honor.
    if not Read(C_MajorFactions, "table") then return end
    local info = PublicCall(C_MajorFactions.GetMajorFactionProgressionInfo, 2800)
    local rank = Read(info, "table") and info.renownLevel
    if not Read(rank, "number") or not (rank >= 0 and rank <= 14 and rank % 1 == 0) then return end
    local title = PVP_RANK_0_NAME
    if rank > 0 then
        local first = Read(Enum, "table") and Read(Enum.PvPRanks, "table") and Enum.PvPRanks.Rank_1
        local faction, sex = PublicCall(UnitFactionGroup, "player"), PublicCall(UnitSex, "player")
        if not Positive(first) or (faction ~= "Alliance" and faction ~= "Horde") or not Positive(sex) then return end
        local key = ("PVP_RANK_%d_%d"):format(first + rank - 1, faction == "Alliance" and 1 or 0)
        title = PublicCall(GetText, key, sex)
        if title == key then return end
    end
    if Read(title, "string") and title ~= "" then return (" - Rank %d (%s)"):format(rank, title) end
end

local function HonorDetail(value, maximum)
    if not Positive(maximum) or not Read(value, "number") or not (value >= 0 and value < math.huge) then return end
    local remaining = math.max(0, maximum - value)
    local left = RemainingAmount(remaining)
    local percent = math.floor(math.min(value, maximum) * 100 / maximum)
    return (" (%s to cap) - %d%% Complete"):format(left, percent), (" (%s left) - %d%%"):format(left, percent), SeasonRank()
end

local function FitProgressLabel(bar, label, current, base, detail, compact, rank)
    if detail then
        local width = PublicCall(bar.GetWidth, bar)
        local function Fit(suffix, requireMeasurement)
            local result = base .. suffix
            if result ~= current then label:SetText(result); current = result end
            local used = requireMeasurement and PublicCall(label.GetUnboundedStringWidth, label)
                or PublicCall(label.GetStringWidth, label)
            if requireMeasurement and not (Positive(width) and Positive(used)) then return end
            if Positive(width) and Positive(used) and used > width - 4 then return end
            return result
        end
        local fitted = (rank and Fit(detail .. rank, true)) or Fit(detail) or (compact and Fit(compact))
        if fitted then return fitted end
    end
    if current ~= base then label:SetText(base) end
end

local function UpdateProgressLabel(panel)
    local bar = panel.labelBar
    if not Usable(bar) or not Usable(bar.OverlayFrame) then return end
    local label = bar.OverlayFrame.Text
    if not Usable(label) or type(label.SetText) ~= "function" then return end
    if InCombatLockdown() and not (Unprotected(bar) and Unprotected(bar.OverlayFrame) and Unprotected(label)) then
        Skin:Queue()
        return
    end
    local current = PublicCall(label.GetText, label)
    if not Read(current, "string") or current == "" then return end
    local base = current == panel.decorated and panel.original or current
    panel.original, panel.decorated = nil, nil
    local detail, compact, rank
    if panel.active and Enabled("statusBarSkin") and PublicCall(bar.IsShown, bar) == true then
        if panel.labelKind == "Experience" then
            detail, compact = ExperienceDetail()
        elseif panel.labelKind == "Honor" then
            detail, compact, rank = HonorDetail(PublicCall(UnitHonor, "player"), PublicCall(UnitHonorMax, "player"))
        else
            detail, compact = ReputationDetail(bar, base)
        end
    end
    panel.decorated = FitProgressLabel(bar, label, current, base, detail, compact, rank)
    if panel.decorated then panel.original = base end
end

local progressOwner
local function HideProgressTip(bar)
    if progressOwner ~= bar then return end
    progressOwner = nil
    if Usable(GameTooltip) and PublicCall(GameTooltip.IsOwned, GameTooltip, bar) then GameTooltip:Hide() end
end

local function ProgressTip(bar, kind, value, maximum)
    local tip = GameTooltip
    if not Usable(tip) or not Positive(maximum) or not Read(value, "number")
        or not (value >= 0 and value <= maximum) then return end
    -- Blizzard anchors the XP tooltip to UIParent. Keep its rest bonus and banked XP lines.
    local existing = PublicCall(tip.IsShown, tip)
    if existing == false then
        tip:SetOwner(bar, "ANCHOR_TOP")
        progressOwner = bar
        tip:SetText(kind)
    elseif not existing or (kind ~= "Experience" and not PublicCall(tip.IsOwned, tip, bar)) then
        return
    end
    local left = maximum - value
    local remaining = PublicCall(BreakUpLargeNumbers, left) or tostring(left)
    local target = kind == "Experience" and "to level" or kind == "Honor" and "to cap" or "to next standing"
    local progress = left == 0 and "100% (max)" or ("%s %s"):format(remaining, target)
    if left > 0 and (kind ~= "Experience" or not existing) then
        progress = ("%d%% · %s"):format(math.floor(value * 100 / maximum), progress)
    end
    tip:AddLine(progress, 1, 1, 1)
    if kind == "Experience" then
        local rested = Suite.CharacterDashboard:LiveRestedLabel(maximum)
        if rested then tip:AddLine(rested, 0.41, 0.84, 0.75) end
    end
    tip:Show()
end

local function WatchProgressTip(bar, kind, panel)
    if type(bar.HookScript) ~= "function" then return end
    bar:HookScript("OnEnter", function()
        if not Enabled("statusBarSkin") or not panel.active or not Usable(bar) then return end
        if kind == "Experience" then
            ProgressTip(bar, kind, PublicCall(UnitXP, "player"), PublicCall(UnitXPMax, "player"))
        elseif kind == "Reputation" then
            ProgressTip(bar, kind, bar.value, bar.max)
        else
            ProgressTip(bar, kind, PublicCall(UnitHonor, "player"), PublicCall(UnitHonorMax, "player"))
        end
    end)
    bar:HookScript("OnLeave", HideProgressTip)
    bar:HookScript("OnHide", HideProgressTip)
end

function Skin:StatusBars(pass, honorSlot)
    local manager, info = StatusTrackingBarManager, StatusTrackingBarInfo
    if not Usable(manager) or not Read(manager.barContainers, "table")
        or not Read(info, "table") or not Read(info.BarsEnum, "table") then return end
    self:Watch(manager, "statusBarSkin", progressManagerMethods)
    for index = 1, 4 do
        local container = manager.barContainers[index]
        if Usable(container) and Read(container.bars, "table") then
            self:Watch(container, "statusBarSkin", progressContainerMethods)
            local shown = type(container.GetShownBar) == "function" and container:GetShownBar()
            local skinnedShown, styled = false, {}
            for _, name in ipairs({ "Experience", "Honor", "Reputation" }) do
                local barIndex = info.BarsEnum[name]
                if Read(barIndex, "number") and barIndex >= 1 and barIndex <= 32 and barIndex % 1 == 0 then
                    local bar = container.bars[barIndex]
                    if Anchorable(bar) and type(bar.CreateTexture) == "function"
                        and Anchorable(bar.StatusBar) and type(bar.StatusBar.CreateTexture) == "function" then
                        if name == "Reputation" then
                            self:Watch(bar, "statusBarSkin", { "UpdateBarTextures" })
                            self:Watch(bar.StatusBar, "statusBarSkin", { "ClearDirty", "OnFinishedAnimating" })
                            if Suite.IsReadable(shown) and bar == shown then self:ReputationTexture(bar.StatusBar) end
                        else self:Watch(bar, "statusBarSkin") end
                        if self:Suppress(bar.StatusBar.Background, "VertexColor", "statusBarSkin", pass) then
                            -- Native fill atlases, values, rested prediction, text and gain animations remain native.
                            self:Panel(bar.StatusBar, "statusBarSkin", pass, false, bar)
                            local panel = self.panels[bar.StatusBar]
                            if panel and not panel.tipHooked then
                                panel.tipHooked = true
                                WatchProgressTip(bar, name, panel)
                                if type(bar.SetBarText) == "function" and type(hooksecurefunc) == "function" then
                                    panel.labelBar, panel.labelKind = bar, name
                                    hooksecurefunc(bar, "SetBarText", function()
                                        if panel.active and Enabled("statusBarSkin") then UpdateProgressLabel(panel) end
                                    end)
                                end
                                if name == "Experience" and Usable(bar.ExhaustionTick) then
                                    WatchProgressTip(bar.ExhaustionTick, name, panel)
                                end
                            end
                            styled[#styled + 1] = bar
                            if Suite.IsReadable(shown) and bar == shown then skinnedShown = true end
                        end
                    end
                end
            end
            local customSize = (skinnedShown or container == honorSlot) and self:Dimensions(container, pass)
            -- Restore native size before placing dividers, including when this slot switches to another bar type.
            if not customSize and self.properties[container] then Restore(self.properties[container]) end
            for _, bar in ipairs(styled) do
                self:Progress(bar, pass, customSize)
                local panel = self.panels[bar.StatusBar]
                if panel and panel.labelBar then UpdateProgressLabel(panel) end
            end
            if skinnedShown then
                self:Suppress(container.BarFrameTexture, "VertexColor", "statusBarSkin", pass)
                self:Dividers(container, "statusBarSkin", pass, true)
            end
        end
    end
end

function Skin:HonorAnchor()
    local level = Enabled("maxLevelHonorBar") and PublicCall(UnitLevel, "player")
    if not Positive(level) or level < 60 then return end
    local manager = StatusTrackingBarManager
    if not Usable(manager) or not Read(manager.barContainers, "table") then return end
    local editor = EditModeManagerFrame
    if Usable(editor) and type(editor.IsInitialized) == "function"
        and PublicCall(editor.IsInitialized, editor) ~= true then return end
    self:Watch(manager, "statusBarSkin", progressManagerMethods)
    local assignments = manager.shownBarIndices
    local vacant, highest, highestY
    for index = 1, 4 do
        local container = manager.barContainers[index]
        if Anchorable(container) then
            self:Watch(container, "statusBarSkin", progressContainerMethods)
            -- Edit Mode displays empty containers as placeholders. Check the
            -- bar assignment itself, including transitions that are still fading.
            local current = PublicCall(container.GetShownBar, container)
            local shown = PublicCall(container.IsShown, container)
            local preview = Read(container.isInEditMode, "boolean") and container.isInEditMode
            local pending = container.pendingBarToShowIndex
            local assigned = Read(assignments, "table") and assignments[index]
            local reserved = Read(container.bars, "table") and (Positive(pending) and Usable(container.bars[pending])
                or Positive(assigned) and Usable(container.bars[assigned]))
            if Usable(current) or (shown == true and not preview) or reserved then
                local top = PublicCall(container.GetTop, container)
                if Read(top, "number") and top == top and math.abs(top) < math.huge and (not highestY or top > highestY) then
                    highest, highestY = container, top
                end
            elseif shown == false or preview then
                vacant = vacant or container
            end
        end
    end
    if vacant and PublicCall(vacant.IsInDefaultPosition, vacant) ~= true then return vacant, false, vacant end
    -- The default native stack skips hidden slots. Their anchors can still
    -- point to the login position or the last Edit Mode preview.
    if highest then return highest, true, vacant end
    if vacant and Anchorable(MainActionBar) and PublicCall(MainActionBar.IsShown, MainActionBar) == true then
        return MainActionBar, true, vacant
    end
    return vacant, false, vacant
end

function Skin:UpdateHonorValue()
    local bar = self.honorBar
    if not bar then return end
    if not Enabled("maxLevelHonorBar") then bar:Hide(); return end
    local constants = Constants and Constants.CurrencyConsts
    local id = Read(constants, "table") and constants.HONOR_CURRENCY_ID
    if not Positive(id) then id = 1792 end -- Forever Honor Points.
    local currency = PublicCall(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, id)
    local level = PublicCall(UnitLevel, "player")
    if not Positive(level) or level < 60 or not Read(currency, "table")
        or not Positive(currency.maxQuantity) or not Read(currency.quantity, "number")
        or not (currency.quantity >= 0 and currency.quantity < math.huge) then
        bar:Hide()
        return
    end
    bar:SetMinMaxValues(0, currency.maxQuantity)
    bar:SetValue(math.min(currency.quantity, currency.maxQuantity))
    bar.balance, bar.cap = currency.quantity, currency.maxQuantity
    local name = Read(currency.name, "string") and currency.name ~= "" and currency.name or "Honor"
    local values = Enabled("progressBarValues") or bar.honorHovered
    if values then
        local base = ("%s %d / %d"):format(name, bar.balance, bar.cap)
        FitProgressLabel(bar, bar.text, nil, base, HonorDetail(bar.balance, bar.cap))
    else
        bar.text:SetText(name)
    end
    if bar.honorAnchor then bar:Show() end
end

function Skin:Honor(pass, anchor, above, slot)
    local bar = self.honorBar
    if not anchor then
        if bar then bar.honorAnchor = nil; bar:Hide() end
        return
    end
    if not bar then
        bar = CreateFrame("StatusBar", nil, UIParent)
        self.honorBar = bar
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        bar:SetStatusBarColor(0.80, 0.48, 0.15)
        bar:SetFrameStrata("MEDIUM")
        bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall", 7)
        Suite.Theme:HUDText(bar.text, 11)
        bar.text:SetPoint("CENTER")
        bar:EnableMouse(true)
        if bar.SetMouseClickEnabled then bar:SetMouseClickEnabled(false) end
        bar:SetScript("OnEnter", function()
            bar.honorHovered = true
            self:UpdateHonorValue()
            if bar:IsShown() then ProgressTip(bar, "Honor", bar.balance, bar.cap) end
        end)
        bar:SetScript("OnLeave", function() HideProgressTip(bar); bar.honorHovered = nil; self:UpdateHonorValue() end)
        bar:SetScript("OnHide", function() HideProgressTip(bar); bar.honorHovered = nil end)
    end
    local width, height = self:Options()
    local sizeAnchor = anchor == MainActionBar and slot or anchor
    local nativeWidth, nativeHeight = PublicCall(sizeAnchor.GetWidth, sizeAnchor), PublicCall(sizeAnchor.GetHeight, sizeAnchor)
    local inset = Positive(STATUS_BAR_SIZE_ADJUSTMENT) and STATUS_BAR_SIZE_ADJUSTMENT or 0
    if not Enabled("progressBarCustomSize") and Positive(nativeWidth) and Positive(nativeHeight)
        and nativeWidth > inset and nativeHeight > inset then width, height = nativeWidth - inset, nativeHeight - inset end
    bar:SetSize(width, height)
    bar:ClearAllPoints()
    if above then bar:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", anchor == MainActionBar and 0 or 1, 3)
    else bar:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT", 1, math.max(0, inset - 1)) end
    bar.honorAnchor = anchor
    self:Panel(bar, "maxLevelHonorBar", pass)
    self:ProgressSegments(bar)
    self:UpdateHonorValue()
end
function Skin:Button(button, key, pass)
    if not Anchorable(button) or type(button.CreateTexture) ~= "function" or type(button.HookScript) ~= "function" then return end
    self:Watch(button, key, { "UpdateTextures", "SetScale" })
    local artwork, bounds = {}
    if key == "microBarSkin" then
        artwork = { button.Background, button.PushedBackground }
        if #artwork ~= 2 then return end
    else
        local icon = button.icon
        if not Anchorable(icon) or type(icon.GetWidth) ~= "function" or type(icon.GetHeight) ~= "function"
            or not Positive(icon:GetWidth()) or not Positive(icon:GetHeight()) then return end
        bounds = icon
        for _, kind in ipairs({ "Normal", "Pushed", "Highlight" }) do
            local get = button["Get" .. kind .. "Texture"]
            if type(get) ~= "function" then return end
            local texture = get(button)
            if not Usable(texture) then return end
            artwork[#artwork + 1] = texture
        end
    end
    -- Preflight the entire button so partial/restricted templates keep their original artwork.
    for _, texture in ipairs(artwork) do
        local record = self.properties[texture]
        if not Snapshot(texture, "VertexColor") then
            if record then record.saved = nil end
            return
        end
        if record and record.active and not record.saved then return end
    end
    for _, texture in ipairs(artwork) do
        if not self:Suppress(texture, "VertexColor", key, pass) then
            for _, state in ipairs(artwork) do
                local record = self.properties[state]
                if record then record.seen = nil; Restore(record) end
            end
            return
        end
    end
    self:Panel(button, key, pass, true, nil, bounds)
end
function Skin:BagBar(pass)
    if not Anchorable(BagsBar) then return end
    self:Watch(BagsBar, "bagBarSkin", { "Layout", "UpdateDividers", "SetScale" })
    self:Suppress(BagsBar.BorderArt, "VertexColor", "bagBarSkin", pass)
    self:Dividers(BagsBar, "bagBarSkin", pass)
    for _, name in ipairs({ "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot",
        "CharacterBag3Slot", "CharacterReagentBag0Slot", "KeyRingButton" }) do
        self:Button(_G[name], "bagBarSkin", pass)
    end
end
function Skin:MicroBar(pass)
    if not Anchorable(MicroMenu) or type(MicroMenu.GetChildren) ~= "function" then return end
    self:Watch(MicroMenu, "microBarSkin", { "AddButton", "Layout", "SetScale" })
    self:Suppress(MicroMenu.BorderArt, "VertexColor", "microBarSkin", pass)
    self:Suppress(MicroMenu.BackgroundArt, "VertexColor", "microBarSkin", pass)
    local children = { MicroMenu:GetChildren() }
    for index = 1, math.min(#children, 32) do
        local button = children[index]
        if Usable(button) and Usable(button.Background) and Usable(button.PushedBackground) then
            self:Button(button, "microBarSkin", pass)
        end
    end
end
function Skin:Finish(pass)
    for _, record in pairs(self.panels) do
        if record.seen ~= pass then
            record.active, record.hovered, record.pressed = nil, nil, nil
            if record.decorated then UpdateProgressLabel(record) end
            for _, texture in ipairs(record.textures) do if Usable(texture) then texture:Hide() end end
            for _, texture in ipairs(record.segments or {}) do if Usable(texture) then texture:Hide() end end
        end
    end
    for _, record in pairs(self.properties) do if record.seen ~= pass then Restore(record) end end
end
function Skin:Cancel()
    self.work = nil
    if self.timer then self.timer:Cancel(); self.timer = nil end
end
function Skin:Refresh()
    self:Cancel()
    -- Blizzard's native rule continues to show and update text even when addon frame writes must wait.
    self:ValuesSetting()
    if InCombatLockdown() then
        self:CombatValues()
        if Suite.pending.hudSkin then
            if Suite.CountActivity then Suite.CountActivity("skinMerge_hudSkin") end
            return
        end
        Suite.AfterCombat("hudSkin", function() self:Apply() end)
        return
    end
    local pass = {}
    local honorAnchor, honorAbove, honorSlot = self:HonorAnchor()
    if Enabled("statusBarSkin") then self:StatusBars(pass, honorSlot) end
    self:Honor(pass, honorAnchor, honorAbove, honorSlot)
    if Enabled("bagBarSkin") then self:BagBar(pass) end
    if Enabled("microBarSkin") then self:MicroBar(pass) end
    self:Finish(pass)
end
function Skin:Queue()
    if self.loggingOut or not AnyEnabled() then return end
    if InCombatLockdown() then self:Refresh(); return end
    if self.timer then return end
    if not C_Timer or type(C_Timer.NewTimer) ~= "function" then self:Refresh(); return end
    local work = {}; self.work = work
    self.timer = C_Timer.NewTimer(0.05, function()
        if self.work ~= work then return end
        self.timer, self.work = nil, nil
        self:Refresh()
    end)
end
function Skin:Apply()
    self:Cancel()
    self:ValuesSetting()
    Suite.pending.hudSkin = nil
    if self.events then self.events:UnregisterAllEvents() end
    if self.honorBar and not Enabled("maxLevelHonorBar") then
        self.honorBar.honorAnchor = nil
        self.honorBar:Hide()
    end
    if InCombatLockdown() then self:CombatValues() end
    if not AnyEnabled() and not next(self.properties) and not TextPreference(Suite.db.progressBarTextRestore) then return end
    Suite.AfterCombat("hudSkin", function()
        if AnyEnabled() or TextPreference(Suite.db.progressBarTextRestore) then
            if not self.events then
                self.events = CreateFrame("Frame")
                self.events:SetScript("OnEvent", function(_, event)
                    if event == "PLAYER_LOGOUT" then
                        self.loggingOut = true
                        self:Cancel()
                        self:ValuesSetting()
                    elseif event == "UPDATE_EXHAUSTION" or event == "TRAIT_CONFIG_UPDATED" then
                        for _, panel in pairs(self.panels) do
                            if panel.active and panel.labelKind == "Experience" then UpdateProgressLabel(panel) end
                        end
                    elseif event == "UPDATE_FACTION" or event == "MAJOR_FACTION_RENOWN_LEVEL_CHANGED" then
                        for _, panel in pairs(self.panels) do
                            if panel.active and panel.labelKind == "Honor" then UpdateProgressLabel(panel) end
                        end
                        if self.honorBar and Enabled("maxLevelHonorBar") then self:UpdateHonorValue() end
                    elseif event == "CURRENCY_DISPLAY_UPDATE" or event == "HONOR_XP_UPDATE" then
                        if self.honorBar then self:UpdateHonorValue() else self:Queue() end
                    else self:Queue() end
                end)
            end
            self.events:RegisterEvent("PLAYER_LOGOUT")
            if Enabled("statusBarSkin") or Enabled("maxLevelHonorBar") then
                self.events:RegisterEvent("UPDATE_FACTION")
                self.events:RegisterEvent("MAJOR_FACTION_RENOWN_LEVEL_CHANGED")
            end
            if Enabled("statusBarSkin") then
                self.events:RegisterEvent("UPDATE_EXHAUSTION")
                self.events:RegisterEvent("TRAIT_CONFIG_UPDATED")
            end
            if AnyEnabled() then
                for _, event in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED" }) do self.events:RegisterEvent(event) end
            end
            if Enabled("maxLevelHonorBar") then
                for _, event in ipairs({ "PLAYER_LEVEL_UP", "UNIT_LEVEL", "CURRENCY_DISPLAY_UPDATE", "HONOR_XP_UPDATE",
                    "EDIT_MODE_LAYOUTS_UPDATED" }) do
                    self.events:RegisterEvent(event)
                end
            end
            if Enabled("bagBarSkin") or Enabled("microBarSkin") or Enabled("maxLevelHonorBar") then
                self.events:RegisterEvent("UI_SCALE_CHANGED")
                self.events:RegisterEvent("DISPLAY_SIZE_CHANGED")
            end
        end
        self:Refresh()
    end)
end
