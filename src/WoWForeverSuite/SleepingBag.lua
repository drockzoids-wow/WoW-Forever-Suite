local _, Suite = ...
local Bag = {}
Suite.SleepingBag = Bag
table.insert(Suite.modules, Bag)

local WELL_RESTED = 429959
local NOTICE_DURATION = 5
local thresholds = { 1800, 900, 300, 0 }
local Number = Suite.CampingItems.Number

-- Follow Buff Reminders only until the player moves the sample.
function Bag:Place()
    if not self.anchor or self.dragging or InCombatLockdown() then return end
    local anchor, notice = self.anchor, self.notice
    notice:ClearAllPoints()
    local saved = Suite.db.sleepingBagPosition
    if Suite.IsReadable(saved) and type(saved) == "table" and Number(saved.x) and saved.x <= 1
        and Number(saved.y) and saved.y <= 1 then
        notice:SetPoint("CENTER", UIParent, "BOTTOMLEFT", saved.x * UIParent:GetWidth(), saved.y * UIParent:GetHeight())
        return
    end
    Suite.MissingBuffs:Place(anchor)
    local top = anchor:GetTop()
    if Number(top) and top * anchor:GetScale() > UIParent:GetHeight() - 76 then
        local _, height = Suite.MissingBuffs:BarLayout(8)
        local bar = Suite.MissingBuffs.bar
        if bar and bar:IsShown() then height = math.max(height, bar:GetHeight()) end
        notice:SetPoint("TOP", anchor, "TOP", 0, -height * anchor:GetScale() - 22)
    else
        notice:SetPoint("BOTTOM", anchor, "TOP", 0, 12)
    end
end

function Bag:Build()
    self.anchor = CreateFrame("Frame", nil, UIParent)
    self.anchor:SetSize(1, 1)
    self.anchor:SetScript("OnEvent", function(_, event, unit)
        if event == "UNIT_AURA" and (not Suite.IsReadable(unit) or unit ~= "player") then return end
        if event ~= "UNIT_AURA" then self:Place() end
        self:Refresh()
    end)
    local notice = CreateFrame("Frame", nil, UIParent)
    self.notice = notice
    notice:Hide()
    notice:SetSize(212, 50)
    notice:SetClampedToScreen(true)
    notice:SetMovable(true)
    notice:RegisterForDrag("LeftButton")
    notice:SetScript("OnDragStart", function()
        if not self.preview or self.dragging or InCombatLockdown() then return end
        self.dragging = true
        self:Pause()
        notice:SetAlpha(1)
        notice:StartMoving()
    end)
    notice:SetScript("OnDragStop", function()
        if not self.dragging then return end
        self:StopDrag()
        if InCombatLockdown() then self:Dismiss(); return end
        local x, y = notice:GetCenter()
        local w, h = UIParent:GetWidth(), UIParent:GetHeight()
        if Number(x) and Number(y) and Number(w) and w > 0 and Number(h) and h > 0 then
            Suite.db.sleepingBagPosition = { x = math.min(1, x / w), y = math.min(1, y / h) }
        end
        self:Place()
        self:Animate(1)
    end)
    notice:SetScript("OnMouseUp", function(_, button)
        if self.preview and not self.dragging and button == "RightButton" and IsControlKeyDown() and not InCombatLockdown() then
            Suite.db.sleepingBagPosition = {}
            self:Place()
        end
    end)
    notice:SetScript("OnEvent", function() self:Dismiss() end)
    notice:EnableMouse(false)
    local icon = notice:CreateTexture(nil, "ARTWORK")
    icon:SetSize(36, 36)
    icon:SetPoint("LEFT", notice, "LEFT", 7, 0)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    self.icon = icon
    Suite.ProcAlerts:BuildGlow(notice, icon)
    local title = notice:CreateFontString(nil, "OVERLAY")
    Suite.Theme:HUDText(title, 15)
    title:SetPoint("TOPLEFT", notice, "TOPLEFT", 51, -7)
    title:SetTextColor(1, 0.8, 0.36)
    title:SetText("Cozy Sleeping Bag")
    self.message = notice:CreateFontString(nil, "OVERLAY")
    Suite.Theme:HUDText(self.message, 13)
    self.message:SetPoint("BOTTOMLEFT", notice, "BOTTOMLEFT", 51, 8)
    self.message:SetTextColor(1, 1, 1)

    local pulse = notice:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local lift = pulse:CreateAnimation("Translation")
    lift:SetOffset(0, 4)
    lift:SetDuration(1.25)
    lift:SetSmoothing("IN_OUT")
    self.pulse = pulse
end

-- Fade once at each end, independently of the repeating vertical motion.
local function FadeNotice(frame, elapsed)
    frame.age = frame.age + elapsed
    local t = math.max(0, math.min(1, frame.age, NOTICE_DURATION - frame.age))
    frame:SetAlpha(t * t * (3 - 2 * t))
end

function Bag:Pause()
    if self.hideTimer then self.hideTimer:Cancel(); self.hideTimer = nil end
    self.notice:SetScript("OnUpdate", nil)
    self.pulse:Stop()
end

function Bag:StopDrag()
    if not self.dragging then return end
    self.dragging = nil
    self.notice:StopMovingOrSizing()
end

function Bag:Dismiss()
    self:StopDrag()
    self:Pause()
    self.preview = nil
    Suite.ProcAlerts:SetGlow(self.notice, false)
    self.notice:UnregisterAllEvents()
    self.notice:EnableMouse(false)
    self.notice:Hide()
end

function Bag:Test()
    if InCombatLockdown() then Suite.Print("Test sleeping bag warnings outside combat."); return end
    if not self.anchor then self:Build() end
    self:Warn(300, true)
end

function Bag:Warn(seconds, preview)
    self:Dismiss()
    self.preview = preview
    if preview then
        self.notice:RegisterEvent("PLAYER_REGEN_DISABLED")
        self.notice:EnableMouse(true)
    end
    self.notice:SetFrameStrata(preview and "FULLSCREEN_DIALOG" or "HIGH")
    self:Place()
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(Suite.CampingItems.sleepingBagID)
    self.icon:SetTexture(Number(icon) and icon or self.auraIcon or 134400)
    self.message:SetText(seconds == 0 and "Well-Rested expired" or
        string.format("Well-Rested: %d min left", seconds / 60))
    self:Animate(0)
end

function Bag:Animate(age)
    self.notice.age = age
    self.notice:SetAlpha(age)
    self.notice:SetScript("OnUpdate", FadeNotice)
    self.notice:Show()
    Suite.ProcAlerts:SetGlow(self.notice, true)
    self.pulse:Play()
    self.hideTimer = C_Timer.NewTimer(NOTICE_DURATION - age, function()
        self.hideTimer = nil
        self:Dismiss()
    end)
end

-- A restricted or failed read is not evidence that the buff expired.
local function ReadAura()
    if not C_UnitAuras or type(C_UnitAuras.GetPlayerAuraBySpellID) ~= "function" then return end
    local predicate = C_Secrets and (C_Secrets.ShouldSpellAuraBeSecret or C_Secrets.HasSecretRestrictions)
    if predicate then
        local ok, hidden
        if C_Secrets.ShouldSpellAuraBeSecret then ok, hidden = pcall(predicate, WELL_RESTED)
        else ok, hidden = pcall(predicate) end
        if not ok or not Suite.IsReadable(hidden) or hidden ~= false then return end
    end
    local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, WELL_RESTED)
    if not ok or not Suite.IsReadable(aura) then return end
    if aura == nil then return 0 end
    if type(aura) == "table" and Number(aura.expirationTime) and aura.expirationTime > 0 then
        return aura.expirationTime, aura.icon
    end
end

function Bag:Cancel()
    if self.timer then self.timer:Cancel(); self.timer = nil end
    self.expires, self.nextSeconds = nil, nil
end

function Bag:Refresh()
    local expires, icon = ReadAura()
    if not expires then return end
    local now = GetTime()
    if not Number(now) then return end
    if expires <= now then
        if self.expires and now >= self.expires - 0.5 and now < self.expires + 10 then self:Warn(0) end
        self:Cancel()
        return
    end
    if Number(icon) then self.auraIcon = icon end
    local left = expires - now
    if self.expires == expires and self.timer and left > self.nextSeconds then return end
    -- Start at the next crossing on login or refresh. Never replay missed warnings.
    local pending = self.expires == expires and self.nextSeconds
    if self.expires and expires > self.expires + 1 then self:Dismiss() end
    self:Cancel()
    self.expires = expires
    if pending and pending > 0 and left <= pending and pending - left < 10 then self:Warn(pending) end
    for _, seconds in ipairs(thresholds) do
        if left > seconds then
            self.nextSeconds = seconds
            self.timer = C_Timer.NewTimer(left - seconds, function()
                self.timer = nil
                self:Refresh()
            end)
            break
        end
    end
end

function Bag:Apply()
    if not Suite.db.sleepingBagWarnings then
        if self.enabled then
            self.enabled = nil
            self.anchor:UnregisterAllEvents()
            self:Cancel()
            self:Dismiss()
        end
        return
    end
    if not self.anchor then
        if InCombatLockdown() then Suite.AfterCombat("sleepingBag", function() self:Apply() end); return end
        self:Build()
    end
    if not self.enabled then
        self.enabled = true
        for _, event in ipairs({ "UNIT_AURA", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
            self.anchor:RegisterEvent(event)
        end
    end
    self:Place()
    self:Refresh()
end
