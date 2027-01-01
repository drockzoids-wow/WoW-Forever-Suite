local _, Suite = ...
local Timers = {}
Suite.ReminderTimers = Timers

local GLOBAL_COOLDOWN = 61304
local function Number(value)
    return Suite.IsReadable(value) and type(value) == "number" and value == value and value >= 0 and value < math.huge
end

local function CooldownInfo(id)
    if not C_Spell or type(C_Spell.GetSpellCooldown) ~= "function" then return end
    if Suite.CountActivity then Suite.CountActivity("cooldownSpellRead") end
    local ok, info = pcall(C_Spell.GetSpellCooldown, id)
    if ok and Suite.IsReadable(info) and type(info) == "table" then return info end
end

local function CooldownDuration(id, actionSlot, ignoreGCD)
    if actionSlot and C_ActionBar and type(C_ActionBar.GetActionCooldownDuration) == "function" then
        if Suite.CountActivity then Suite.CountActivity("cooldownActionRead") end
        local ok, duration = pcall(C_ActionBar.GetActionCooldownDuration, actionSlot, ignoreGCD)
        if ok and Suite.IsReadable(duration) and duration then return duration end
    end
    if not id or not C_Spell or type(C_Spell.GetSpellCooldownDuration) ~= "function" then return end
    if Suite.CountActivity then Suite.CountActivity("cooldownSpellRead") end
    local ok, duration = pcall(C_Spell.GetSpellCooldownDuration, id, ignoreGCD)
    if ok and Suite.IsReadable(duration) then return duration end
end

local function TimeLeft(start, duration, rate)
    local now = GetTime()
    return Number(now) and start + duration / rate > now
end

local function ItemCooldown(itemID)
    if not C_Item or type(C_Item.GetItemCooldown) ~= "function" then return end
    if Suite.CountActivity then Suite.CountActivity("cooldownItemRead") end
    local ok, start, duration, enabled = pcall(C_Item.GetItemCooldown, itemID)
    if ok and Suite.IsReadable(enabled) and (enabled == true or enabled == 1)
        and Number(start) and Number(duration) and duration > 0 and TimeLeft(start, duration, 1) then
        return start, duration, 1
    end
end

local function ItemSpell(itemID)
    if not C_Item or type(C_Item.GetItemSpell) ~= "function" then return end
    local ok, _, id = pcall(C_Item.GetItemSpell, itemID)
    if ok and Number(id) and id > 0 and id ~= GLOBAL_COOLDOWN then return id end
end

function Timers:SpellCooldown(id, onGCD, cooldownEvent, includeGCD)
    if not Number(id) or id == 0 or id == GLOBAL_COOLDOWN then return end
    local info = CooldownInfo(id)
    if not info then return end
    if cooldownEvent and Suite.IsReadable(info.isOnGCD) and type(info.isOnGCD) == "boolean" then onGCD = info.isOnGCD end
    if not includeGCD and onGCD == true or Suite.IsReadable(info.isActive) and info.isActive == false
        or Suite.IsReadable(info.isEnabled) and info.isEnabled == false then return end
    local start, duration, rate = info.startTime, info.duration, info.modRate
    if not Number(start) or not Number(duration) or duration == 0 or not Suite.IsReadable(rate) then return end
    if rate == nil then rate = 1 end
    if not Number(rate) or rate == 0 then return end
    if not includeGCD then
        local gcd = CooldownInfo(GLOBAL_COOLDOWN)
        if gcd and Number(gcd.duration) and (gcd.duration == 0 or Number(gcd.startTime)) then
            if gcd.duration == duration and gcd.startTime == start then return end
        elseif onGCD ~= false then
            return
        end
    end
    if TimeLeft(start, duration, rate) then return start, duration, rate end
end

function Timers:ActiveSpellCooldown(id, onGCD, widget, actionSlot, actionOnGCD)
    local start, duration, rate = self:SpellCooldown(id, onGCD)
    if start then return true, math.max(0.02, start + duration / rate - GetTime() + 0.05) end
    if not widget or not widget.SetCooldownFromDurationObject then return false end
    local native = CooldownDuration(id, actionSlot, true)
    if not native then return false end
    -- Read duration state only when the client identifies the object as public.
    -- Otherwise rely on the public active and GCD flags, then bind the object
    -- directly to the swipe.
    if native.HasSecretValues and native.IsActive then
        local ok, secret = pcall(native.HasSecretValues, native)
        if ok and Suite.IsReadable(secret) and secret == false then
            local success, active = pcall(native.IsActive, native)
            if success and Suite.IsReadable(active) and type(active) == "boolean" then return active end
        end
    end
    local info
    -- On some updates the action's sampled GCD flag is absent. If the GCD
    -- spell is publicly inactive, an active action cooldown cannot be the GCD.
    local gcd = actionSlot and actionOnGCD == nil and CooldownInfo(GLOBAL_COOLDOWN)
    local actionOwnCooldown = actionOnGCD == false
        or gcd and Suite.IsReadable(gcd.isActive) and gcd.isActive == false
    if actionSlot and actionOwnCooldown and C_ActionBar and type(C_ActionBar.GetActionCooldown) == "function" then
        if Suite.CountActivity then Suite.CountActivity("cooldownActionRead") end
        local ok, result = pcall(C_ActionBar.GetActionCooldown, actionSlot)
        if ok and Suite.IsReadable(result) and type(result) == "table" then info = result end
    end
    if not info and onGCD == false then info = CooldownInfo(id) end
    return info and Suite.IsReadable(info.isActive) and info.isActive == true
        and Suite.IsReadable(info.isEnabled) and info.isEnabled == true or false
end

function Timers:Create(owner, fontSize)
    local swipe = CreateFrame("Cooldown", nil, owner, "CooldownFrameTemplate")
    swipe:SetPoint("TOPLEFT", owner.icon, "TOPLEFT")
    swipe:SetPoint("BOTTOMRIGHT", owner.icon, "BOTTOMRIGHT")
    swipe:EnableMouse(false)
    if swipe.SetHideCountdownNumbers then swipe:SetHideCountdownNumbers(true) end
    if swipe.SetDrawSwipe then swipe:SetDrawSwipe(true) end
    if swipe.SetDrawBling then swipe:SetDrawBling(false) end
    if swipe.SetDrawEdge then swipe:SetDrawEdge(false) end
    if swipe.SetSwipeColor then swipe:SetSwipeColor(0, 0, 0, 0.80) end
    swipe:Hide()
    owner.cooldownSwipe = swipe
    if not fontSize then return end
    local overlay = CreateFrame("Frame", nil, owner)
    -- The expiry number has its own visibility and draws over the swipe.
    overlay:SetPoint("CENTER", owner.icon, "CENTER")
    overlay:SetSize(1, 1)
    if overlay.SetFrameLevel and swipe.GetFrameLevel then overlay:SetFrameLevel(swipe:GetFrameLevel() + 1) end
    overlay:EnableMouse(false)
    local label = overlay:CreateFontString(nil, "OVERLAY")
    label:SetPoint("CENTER")
    Suite.Theme:HUDText(label, fontSize)
    label:SetTextColor(1, 0.94, 0.72)
    owner.countdown = label
end

function Timers:Swipe(owner, start, duration, rate)
    local swipe = owner.cooldownSwipe
    if not swipe or not swipe.SetCooldown then return end
    if not start then
        if swipe.start then
            swipe.start, swipe.duration, swipe.rate = nil, nil, nil
            swipe:Hide()
        end
    elseif swipe.start ~= start or swipe.duration ~= duration or swipe.rate ~= rate then
        swipe.start, swipe.duration, swipe.rate = start, duration, rate
        swipe:SetCooldown(start, duration, rate)
        if Suite.CountActivity then Suite.CountActivity("cooldownValueWrite") end
        swipe:Show()
    elseif Suite.CountActivity then Suite.CountActivity("cooldownValueUnchanged") end
end

function Timers:UpdateCooldown(owner, spellID, onGCD, cooldownEvent, rebind, actionSlot, includeGCD, itemID, batch)
    local swipe = owner.cooldownSwipe
    if not spellID and not itemID and not (swipe and (swipe.spellID or swipe.itemID or swipe.start)) then return end
    -- An action-bar-only notification cannot change a spell-only source.
    -- Adding bag events still doesn't affect a spell-only source. Spell/GCD
    -- notifications and changed bindings always receive a fresh native read.
    if batch and (batch.actionOnly or batch.bagAndAction) and not rebind and spellID and not itemID and not actionSlot
        and swipe and swipe.spellID == spellID and not swipe.actionSlot and not swipe.itemID
        and swipe.includeGCD == includeGCD then
        if Suite.CountActivity then
            Suite.CountActivity("cooldownUnboundSkip")
            if batch.bagAndAction then Suite.CountActivity("cooldownMixedSkip") end
        end
        return
    end
    if Suite.CountActivity and cooldownEvent then
        Suite.CountActivity(actionSlot and "cooldownBoundTarget" or itemID and "cooldownLooseItem" or "cooldownLooseSpell")
        if swipe and swipe.spellID == spellID and swipe.itemID == itemID and swipe.actionSlot == actionSlot then
            Suite.CountActivity("cooldownSameSource")
        end
    end
    local start, duration, rate, itemSpell, native
    if (spellID or itemID) and swipe.SetCooldownFromDurationObject then
        if swipe.spellID == spellID and swipe.itemID == itemID and swipe.actionSlot == actionSlot and swipe.includeGCD == includeGCD
            and not cooldownEvent and not rebind then
            if Suite.CountActivity then Suite.CountActivity("cooldownIdentitySkip") end
            return
        end
        -- Several recipients can use one spell. Share only a readable native
        -- duration handle inside this synchronous group update.
        -- Small flat list for this synchronous pass only. Native results may
        -- change between notifications, including notifications in one frame.
        local last = batch and batch.used or 0
        for i = last, 5, -5 do
            if batch[i-4] == spellID and batch[i-3] == actionSlot and batch[i-2] == itemID
                and batch[i-1] == includeGCD then
                native = batch[i]
                if Suite.CountActivity then
                    Suite.CountActivity("cooldownReuse")
                    if i ~= last then Suite.CountActivity("cooldownNonAdjacent") end
                end
                break
            end
        end
        if not native then
            if Suite.CountActivity then Suite.CountActivity("cooldownCheck") end
            native = CooldownDuration(spellID, actionSlot, not includeGCD)
            if batch and native and last < 160 then
                batch[last+1], batch[last+2], batch[last+3] = spellID, actionSlot, itemID
                batch[last+4], batch[last+5], batch.used = includeGCD, native, last + 5
            end
        end
    elseif Suite.CountActivity and (spellID or itemID) then Suite.CountActivity("cooldownCheck") end
    if itemID and not native then
        start, duration, rate = ItemCooldown(itemID)
        if not start then
            itemSpell = ItemSpell(itemID)
            if swipe.SetCooldownFromDurationObject then native = CooldownDuration(itemSpell, nil, not includeGCD) end
        end
    end
    -- Duration objects can mutate in place. Only a publicly inactive
    -- duration following another confirmed inactive write is redundant.
    local idle
    if native and native.HasSecretValues and native.IsActive then
        local ok, secret = pcall(native.HasSecretValues, native)
        if ok and Suite.IsReadable(secret) and secret == false then
            local success, active = pcall(native.IsActive, native)
            idle = success and Suite.IsReadable(active) and active == false
        end
    end
    if idle and swipe.nativeIdle and not rebind and swipe.spellID == spellID and swipe.itemID == itemID
        and swipe.actionSlot == actionSlot and swipe.includeGCD == includeGCD then
        if Suite.CountActivity then Suite.CountActivity("cooldownIdleSkip") end
        return
    end
    swipe.nativeIdle = nil
    if native and pcall(swipe.SetCooldownFromDurationObject, swipe, native, true) then
        swipe.nativeIdle = idle
        if idle and Suite.CountActivity then Suite.CountActivity("cooldownIdleWrite") end
        if Suite.CountActivity then
            Suite.CountActivity("cooldownNativeWrite")
            Suite.CountActivity(rebind and "cooldownWriteRebind" or not cooldownEvent and "cooldownWriteSetup"
                or batch and batch.bagOnly and "cooldownWriteBag" or batch and batch.actionOnly and "cooldownWriteAction"
                or batch and batch.bagAndAction and "cooldownWriteMixed" or "cooldownWriteSpell")
        end
        swipe.spellID, swipe.itemID, swipe.actionSlot, swipe.includeGCD = spellID, itemID, actionSlot, includeGCD
        swipe.start, swipe.duration, swipe.rate = nil, nil, nil
        swipe:Show()
        return
    end
    if swipe.spellID or swipe.itemID then
        swipe.spellID, swipe.itemID, swipe.actionSlot, swipe.includeGCD = nil, nil, nil, nil
        swipe:Hide()
    end
    if itemID and native then
        start, duration, rate = ItemCooldown(itemID)
        if not start then itemSpell = itemSpell or ItemSpell(itemID) end
    end
    if not start then start, duration, rate = self:SpellCooldown(spellID or itemSpell, onGCD, cooldownEvent, includeGCD) end
    self:Swipe(owner, start, duration, rate)
end

function Timers:Expiry(owner, remaining)
    -- Blizzard's buff frame formats fractional seconds as a whole number.
    local seconds = remaining and remaining > 0 and math.floor(remaining)
    if owner.expirySeconds ~= seconds or not owner.expirySet then
        owner.expirySet, owner.expirySeconds = true, seconds
        owner.countdown:SetText(seconds and tostring(seconds) or "")
        if Suite.CountActivity then Suite.CountActivity("countdownWrite") end
    end
    if seconds then return math.max(0.02, remaining - seconds) end
end
