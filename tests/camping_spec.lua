local Suite, equal, Frame, SetCombat = ...
local camping, items = Suite.Camping, Suite.CampingItems
SetCombat(false)
Suite.db = Suite.InitializeDB(nil)
equal(Suite.db.campingBar, false, "camping display defaults off")
equal(Suite.db.campingPose, "sit", "sitting is the default pose")
camping:Apply()
equal(camping.bar, nil, "disabled camping creates no secure UI")
equal(camping.events, nil, "disabled camping registers no feature events")

local timers, secure, made = {}, false, {}
C_Timer.NewTimer = function(delay, callback)
    local timer = { delay = delay, callback = callback, Cancel = function(self) self.cancelled = true end }
    timers[#timers + 1] = timer
    return timer
end
local function Flush()
    local pending = timers; timers = {}
    for _, timer in ipairs(pending) do if not timer.cancelled then timer.callback() end end
end
local function Mutate(frame)
    assert(not InCombatLockdown() or not frame.protected or secure, "protected camping mutation in combat")
end
local function RestrictedHandle(frame)
    if frame.handle then return frame.handle end
    local function Check()
        -- RestrictedFrames.lua rejects unprotected handles in combat even in secure code.
        assert(not InCombatLockdown() or frame.protected, "Invalid frame handle")
    end
    frame.handle = {
        GetFrameRef = function(_, key) Check(); return frame.refs[key] end,
        Show = function() Check(); frame:Show() end,
        Hide = function() Check(); frame:Hide() end,
    }
    return frame.handle
end
CreateFrame = function(kind, name, parent, templates)
    local frame = Frame(name)
    frame.objectType, frame.parent = kind, parent
    frame.explicitlyProtected = templates and templates:find("Secure", 1, true) ~= nil or false
    if frame.explicitlyProtected then
        -- A protected child protects its ancestors, not its unrelated siblings/descendants.
        local ancestor = frame
        while ancestor do ancestor.protected = true; ancestor = ancestor.parent end
    end
    frame.IsProtected = function(self) return self.protected == true, self.explicitlyProtected end
    if parent and parent.children then parent.children[#parent.children + 1] = frame end
    frame.attributes, frame.refs, frame.registered = {}, {}, {}
    frame.SetAttribute = function(self, key, value) Mutate(self); self.attributes[key] = value end
    frame.GetAttribute = function(self, key) return self.attributes[key] end
    frame.SetFrameRef = function(self, key, value) Mutate(self); self.refs[key] = RestrictedHandle(value) end
    frame.RegisterEvent = function(self, event) self.registered[event] = true end
    frame.UnregisterAllEvents = function(self) self.registered = {} end
    frame.SetAllPoints = function(self, target) Mutate(self); self.allPoints = target end
    frame.SetTexture = function(self, texture) self.texture = texture end
    frame.SetTexCoord = function() end
    frame.SetDrawLayer = function() end
    frame.SetCooldown = function(self, start, duration) self.cooldownStart, self.duration = start, duration end
    frame.IsVisible = function(self) return self:IsShown() and (not self.parent or self.parent:IsVisible()) end
    for _, method in ipairs({ "SetPoint", "ClearAllPoints", "SetSize", "StartMoving", "StopMovingOrSizing", "Show", "Hide", "SetShown" }) do
        local original = frame[method]
        frame[method] = function(self, ...) Mutate(self); return original(self, ...) end
    end
    frame.CreateTexture = function() return CreateFrame("Texture", nil, frame) end
    frame.CreateFontString = function() return CreateFrame("FontString", nil, frame) end
    made[#made + 1] = frame
    return frame
end
RegisterStateDriver = function(frame, state, condition)
    assert(frame.explicitlyProtected, "state drivers require an explicitly protected controller")
    frame.driverState, frame.driverCondition = state, condition
    local compile = loadstring or load
    local snippet = assert(compile("return function(self, newstate) " .. frame.attributes["_onstate-" .. state] .. " end"))()
    frame.RunState = function(self, newstate)
        local previous = secure
        secure = true
        local ok, message = pcall(snippet, RestrictedHandle(self), newstate)
        secure = previous
        assert(ok, message)
    end
    frame:RunState("peaceful")
end
local nearby, restrictedAura, auraReads = false, false, 0
C_UnitAuras = { GetAuraDataByIndex = function(_, index, filter)
    assert(filter == "HELPFUL", "only helpful player auras determine proximity")
    assert(not InCombatLockdown(), "never scan combat auras")
    auraReads = auraReads + 1
    if index == 1 and restrictedAura then return { name = { secret = true }, spellId = { secret = true } } end
    if index == 1 and nearby then return { name = "Campfire Nearby", spellId = 1283391 } end
end }
C_Spell = { GetSpellName = function() return "Campfire Nearby" end }
equal(camping:Nearby(), false, "no aura means no nearby camp")
nearby = true
equal(camping:Nearby(), true, "the screenshot's nearby aura is detected")
restrictedAura = true
equal(camping:Nearby(), false, "secret aura fields cannot establish proximity")
restrictedAura = false
local auraAPI = C_UnitAuras.GetAuraDataByIndex
C_UnitAuras.GetAuraDataByIndex = function(_, index) if index == 1 then return { name = "Camping Benefit", spellId = 1229739 } end end
equal(camping:Nearby(), false, "a reward buff never substitutes for camp proximity")
C_UnitAuras.GetAuraDataByIndex = auraAPI

local data = {
    [211527] = { name = "Cozy Sleeping Bag", text = "Place a sleeping bag." },
    [900] = { name = "Lodestone", text = "Requires a Campfire nearby. All camping features share a cooldown of 1 hour." },
    [901] = { name = "New Camp Object", text = "|cff00ff00Requires a\nCampfire nearby.|r" },
    [902] = { name = "Blueprint: Lodestone", class = 9, text = "Requires a Campfire nearby." },
    [903] = { name = "Copper Bar", noUse = true, text = "Requires a Campfire nearby." },
    [904] = { name = "Potion", text = "Restores health." },
    [905] = { name = "Late Object", text = "Requires a Campfire nearby." },
}
local bag = { 900, 900, 901, 902, 903, 904 }
local requests, missing, secretBag, secretTooltip = {}, nil, false, nil
local bagReads, itemReads = 0, 0
C_Item = {
    GetItemInfo = function(id)
        itemReads = itemReads + 1
        if id == missing then return nil end
        local item = data[id]
        if not item then return nil end
        return item.name, "item:" .. id, 1, 1, 0, "", "", 20, "", 134400, 0, item.class or 0
    end,
    GetItemSpell = function(id) return data[id] and not data[id].noUse and "Place" or nil end,
    RequestLoadItemDataByID = function(id) requests[id] = (requests[id] or 0) + 1 end,
    GetItemCooldown = function() return 5, 3600, true end,
}
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5
C_Container = {
    GetContainerNumSlots = function(index) assert(index >= 0 and index <= 5, "never scan banks"); return index == 0 and #bag or 0 end,
    GetContainerItemInfo = function(_, slot)
        assert(not InCombatLockdown(), "never scan combat inventory")
        bagReads = bagReads + 1
        return { itemID = secretBag and { secret = true } or bag[slot], stackCount = 2, iconFileID = 134400 }
    end,
}
C_TooltipInfo = { GetBagItem = function(_, slot)
    if bag[slot] == secretTooltip then return { lines = { { leftText = { secret = true } } } } end
    return { lines = { { leftText = data[bag[slot]].name }, { rightText = data[bag[slot]].text } } }
end }
local snapshot = items:Scan()
equal(#snapshot.list, 2, "discover every camp-use object without an ID catalog")
equal(snapshot.byID[900].count, 4, "duplicate carried stacks share one action and a combined count")
equal(snapshot.byID[901].count, 2, "unknown IDs and wrapped colored requirement text are supported")
equal(snapshot.byID[902], nil, "exclude camp object recipes")
equal(snapshot.byID[903], nil, "exclude ingredients without a use action")
equal(snapshot.byID[904], nil, "exclude unrelated use items")
do
    local before = bagReads
    local pass = { supplies = { carried = { { id = 900, count = 4 }, { id = 902, count = 2 } } },
        supplyFirst = { [900] = 1, [902] = 4 }, read = function() return { iconFileID = 123 } end }
    local grouped = items:Scan(pass)
    equal(grouped.byID[900].count, 4, "camping uses grouped stack totals")
    equal(grouped.byID[900].icon, 123, "camping reads the current first slot icon")
    equal(grouped.carried[902], true, "non-camp items remain in the carried set")
    equal(bagReads, before, "grouped camping view avoids another slot walk")
    pass.supplyFirst, pass.read = nil, nil
    equal(items:Scan(pass).byID[901].count, 2, "incomplete supply pass falls back to current bags")
end
bag[#bag + 1], missing = 905, 905
snapshot = items:Scan(); items:Scan()
equal(snapshot.incomplete, true, "uncached objects report incomplete data")
equal(requests[905], 1, "request missing metadata only once")
missing = nil
snapshot = items:Scan()
equal(snapshot.byID[905].id, 905, "item data arrival includes the newly loaded object")
items.catalog[901], secretTooltip = nil, 901
snapshot = items:Scan()
equal(snapshot.byID[901], nil, "restricted tooltip text is skipped without comparison")
secretTooltip = nil
secretBag = true
snapshot = items:Scan()
equal(#snapshot.list, 0, "secret item IDs never become secure action attributes")
secretBag = false

UIParent = Frame()
UIParent:SetSize(1000, 800)
UIParent:Show()
bag[7] = nil
Suite.db.campingBar = true
camping:Apply()
equal(camping.bar:IsShown(), true, "nearby camp shows the optional bar")
equal(camping.controller.driverCondition, "[combat] combat; peaceful", "secure state driver owns combat hiding")
equal(camping.rest.attributes.type1, "macro", "rest requires a hardware secure macro action")
equal(camping.rest.attributes.macrotext1, "/sit", "rest performs the selected pose")
equal(camping.rest.attributes.useOnKeyDown, false, "rest only runs on release")
equal(camping.buttons[1].attributes.item1, "item:900", "object action uses item ID rather than an unstable bag slot")
equal(camping.buttons[1].count.text, "4", "bar shows the combined item count")
equal(camping.buttons[1].cooldown.duration, 3600, "native item cooldown swipe receives guarded duration")
equal(camping.bar:GetScript("OnUpdate"), nil, "bar has no idle OnUpdate")
equal(camping.events.registered.UNIT_AURA, true, "enabled bar observes proximity changes")
do
    local first = camping.buttons[1]
    local write = first.SetAttribute
    first.SetAttribute = function() error("unchanged camp item rewrote its secure action") end
    camping.events.OnEvent(nil,"BAG_UPDATE_DELAYED"); Flush()
    first.SetAttribute = write
end
bag[7] = 211527
camping.events.OnEvent(nil, "BAG_UPDATE_DELAYED"); Flush()
local action = camping.buttons[1].attributes
equal(action.type1, "macro", "carried sleeping bag appears without a campfire requirement")
equal(action.macrotext1, "/use [@player] item:211527", "place the sleeping bag at the player")
equal(action.item1, nil, "sleeping bag clears the previous item action")
bag[7] = nil
camping.events.OnEvent(nil, "BAG_UPDATE_DELAYED"); Flush()
equal(action.type1, "item", "ordinary objects keep native placement after button reuse")
equal(action.item1, "item:900", "restore Lodestone on the recycled button")
equal(action.macrotext1, nil, "remove stale sleeping bag macro")
bag[7], missing, items.catalog[905] = 905, 905, nil
camping.events.OnEvent(nil, "BAG_UPDATE_DELAYED"); Flush()
equal(camping.snapshot.byID[905], nil, "pending item data does not expose an unknown action")
missing = nil
camping.events.OnEvent(nil, "ITEM_DATA_LOAD_RESULT", 905, true); Flush()
equal(camping.snapshot.byID[905].id, 905, "relevant item-data events refresh the carried actions")
bag[7] = nil
camping.events.OnEvent(nil, "BAG_UPDATE_DELAYED"); Flush()
local readsBefore = bagReads
camping.events.OnEvent(nil, "UNIT_AURA", "target")
equal(camping.timer, nil, "non-player aura updates do no work")
camping.events.OnEvent(nil, "UNIT_AURA", "player")
camping.events.OnEvent(nil, "UNIT_AURA", "player")
equal(#timers, 1, "coalesce aura bursts into one cancellable refresh")
Flush()
equal(bagReads, readsBefore, "unchanged camp proximity reuses the inventory snapshot")
camping.header.OnDragStart()
camping:Refresh()
equal(camping.bar.moving, true, "aura refreshes do not cancel a live drag")
camping.header.OnDragStop()
equal(type(Suite.db.campingPosition.x), "number", "drag saves normalized screen position")

local executed = 0
DoEmote = function() executed = executed + 1 end
EMOTE1_TOKEN, EMOTE1_CMD1 = "KNEEL", "/knien"
camping:SelectPose("kneel")
equal(camping.rest.attributes.macrotext1, "/knien", "poses prefer the client's localized native command")
equal(executed, 0, "choosing a pose never performs it automatically")
camping:SelectPose("sleep")
equal(camping.rest.attributes.macrotext1, "/sleep", "sleep is selectable")
camping:SelectPose("lie")
equal(camping.rest.attributes.macrotext1, "/lie", "lie down is selectable")
camping:SelectPose("bad")
equal(Suite.db.campingPose, "lie", "invalid pose settings cannot inject macro commands")

nearby = false
camping.events.OnEvent(nil, "UNIT_AURA", "player"); Flush()
equal(camping.bar:IsShown(), false, "leaving the proximity buff hides the bar")
local inventoryBefore = bagReads
camping.events.OnEvent(nil, "BAG_UPDATE_DELAYED"); Flush()
equal(bagReads, inventoryBefore, "inventory changes away from camp defer bag scanning")
camping:SetSettingsVisible(true); camping:SetPreview(true)
equal(camping.preview:IsShown(), true, "explicit position preview works away from camp")
equal(camping.bar:IsShown(), false, "position preview never reveals gameplay buttons away from camp")
equal(camping.preview.protected, nil, "preview has no secure action children")
camping:SetSettingsVisible(false)
equal(camping.preview:IsShown(), false, "leaving settings ends position preview")

bag = {}; nearby = true
camping.events.OnEvent(nil, "UNIT_AURA", "player"); Flush()
equal(camping.bar:IsShown(), true, "rest remains available when no objects are carried")
equal(camping.empty:IsShown(), true, "empty inventory receives a quiet status")
equal(camping.buttons[1].attributes.item1, nil, "recycled empty item buttons clear their old action")
equal(camping.buttons[1]:IsShown(), false, "removed objects disappear")
camping.arrow.OnClick()
equal(camping.flyout:IsShown(), true, "pose chooser can open with no carried camp objects")
SetCombat(true); camping.controller:RunState("combat")
equal(camping.flyout:IsShown(), false, "combat can securely hide the open chooser without item actions")
equal(camping.bar:IsShown(), false, "combat hides the empty-inventory bar through valid frame handles")
equal(camping.rest:IsVisible(), false, "rest action is inaccessible while the secure controller is hidden")
camping.events.OnEvent(nil, "PLAYER_REGEN_DISABLED")
SetCombat(false); camping.controller:RunState("peaceful")
equal(camping.bar:IsShown(), false, "secure exit alone does not reveal stale actions before refresh")
equal(camping.flyout:IsShown(), false, "secure exit does not reopen the pose chooser")
camping.events.OnEvent(nil, "PLAYER_REGEN_ENABLED")
equal(camping.bar:IsShown(), true, "fresh nearby check restores the empty-inventory bar after combat")
equal(camping.flyout:IsShown(), false, "fresh nearby check keeps the pose chooser closed")
bag = {}
for id = 910, 921 do data[id] = { name = "Object " .. id, text = "Requires a Campfire nearby." }; bag[#bag + 1] = id end
camping.events.OnEvent(nil, "BAG_UPDATE_DELAYED"); Flush()
equal(#camping.snapshot.list, 12, "all distinct objects remain available beyond one row")
equal(camping.bar.height, 92, "additional objects wrap into a compact second row")
equal(camping.buttons[12].attributes.item1, "item:921", "wrapped objects retain secure use actions")
C_Item.GetItemCooldown = function() return { secret = true }, { secret = true }, { secret = true } end
camping:Cooldowns()
equal(camping.buttons[1].cooldown:IsShown(), false, "restricted cooldown values are never compared or formatted")

camping:SetSettingsVisible(true); camping:SetPreview(true)
camping.arrow.OnClick(); camping.header.OnDragStart()
camping:Queue(true)
local auraBefore, bagBefore, actionBefore = auraReads, bagReads, camping.rest.attributes.macrotext1
SetCombat(true); camping.controller:RunState("combat")
equal(camping.flyout:IsShown(), false, "secure combat state hides the Escape-managed chooser itself")
camping.events.OnEvent(nil, "PLAYER_REGEN_DISABLED")
camping:SelectPose("sit"); camping:Refresh(); camping:Cooldowns(); Flush()
equal(camping.controller:IsShown(), false, "native secure handler hides the entire combat bar")
equal(camping.bar:IsShown(), false, "combat exit cannot reveal a stale shown bar")
equal(camping.preview:IsShown(), false, "combat ends the inert position preview")
equal(auraReads, auraBefore, "combat performs no aura scans")
equal(bagReads, bagBefore, "combat performs no bag scans")
equal(camping.rest.attributes.macrotext1, actionBefore, "combat cannot change secure pose actions")
equal(camping.timer, nil, "entering combat cancels queued work")
nearby = false
SetCombat(false); camping.controller:RunState("peaceful")
equal(camping.bar:IsShown(), false, "repeated combat exit waits for refreshed proximity")
camping.events.OnEvent(nil, "PLAYER_REGEN_ENABLED")
equal(camping.bar:IsShown(), false, "combat exit checks fresh proximity before revealing actions")
equal(camping.bar.moving, nil, "interrupted movement stops after combat")
equal(camping.flyout:IsShown(), false, "combat closes the pose chooser")
nearby = true
camping.events.OnEvent(nil, "UNIT_AURA", "player"); Flush()
SetCombat(true)
Suite.db.campingBar = false; camping:Apply()
equal(camping.events.registered.UNIT_AURA, nil, "disabling during combat unregisters events immediately")
equal(type(Suite.pending.camping), "function", "protected cleanup defers until combat ends")
SetCombat(false)
Suite.pending.camping(); Suite.pending.camping = nil
equal(camping.bar:IsShown(), false, "deferred disable leaves the bar hidden")
equal(camping.timer, nil, "disabled camping leaves no timer")
SetCombat(true); camping.controller:RunState("combat")
equal(camping.flyout:IsShown(), false, "retained secure driver safely handles combat while camping is disabled")
SetCombat(false); camping.controller:RunState("peaceful")
equal(camping.bar:IsShown(), false, "retained driver cannot show disabled camping on combat exit")
camping:ResetPosition()
equal(next(Suite.db.campingPosition), nil, "position reset restores the default without changing other layouts")
local beforeGUI = #made
Suite.GUI:OpenPage("camping")
equal(Suite.GUI.page, "camping", "camping has its own settings page")
equal(Suite.GUI.rows[2].value.text, "Lie down", "settings show the remembered pose")
equal(#made, beforeGUI, "opening settings reuses controls and creates no secure buttons")
Suite.GUI:Select("overview")
equal(camping.settingsVisible, false, "leaving the Camping page stops positioning")

local warnings = Suite.SleepingBag
equal(Suite.db.sleepingBagWarnings, false, "sleeping bag warnings default off")
local oldCreate, oldTime, oldAuras, oldSecrets = CreateFrame, GetTime, C_UnitAuras, C_Secrets
local now, expires, top = 100, nil, 660
GetTime = function() return now end
C_Secrets = nil
C_UnitAuras = { GetPlayerAuraBySpellID = function(id)
    assert(id == 429959)
    if expires then return { expirationTime = expires, icon = 123 } end
end }
local function noop() end
local oldTexture = C_Texture
C_Texture = { GetAtlasInfo = function() return {} end }
CreateFrame = function(...)
    local frame = oldCreate(...)
    frame.SetAtlas = function(self, atlas) self.atlas = atlas end
    frame.GetTop = function() return top end
    frame.CreateAnimationGroup = function()
        return { SetLooping = function(self, mode) self.mode = mode end,
            Play = function(self) self.playing = true end, Stop = function(self) self.playing = false end,
            CreateAnimation = function(_, kind)
                if kind == "FlipBook" then
                    return { SetOrder = noop, SetDuration = noop, SetFlipBookRows = noop, SetFlipBookColumns = noop,
                        SetFlipBookFrames = noop, SetFlipBookFrameWidth = noop, SetFlipBookFrameHeight = noop }
                end
                equal(kind, "Translation", "only motion repeats, never opacity")
                return { SetOffset = noop, SetDuration = noop, SetSmoothing = noop }
            end }
    end
    return frame
end
Suite.GUI:Select("camping")
local testButton = Suite.GUI.rows[6]
equal(testButton.value.text, "Test", "Camping offers a sleeping bag test button")
testButton:OnClick()
equal(warnings.notice:IsShown(), true, "test works with warnings off and no buff")
equal(warnings.notice.strata, "FULLSCREEN_DIALOG", "test appears above settings")
equal(warnings.message.text, "Well-Rested: 5 min left", "test shows the real five-minute message")
equal(Suite.db.sleepingBagWarnings, false, "preview preserves preference")
equal(next(warnings.anchor.registered), nil, "preview alone does not track auras")
local firstHide = warnings.hideTimer
testButton:OnClick()
equal(firstHide.cancelled, true, "repeated previews restart the countdown")
equal(warnings.hideTimer.delay, 5, "preview lasts five seconds")
local notice = warnings.notice
equal(notice.glow.atlas, "UI-HUD-ActionBar-Proc-Loop-Flipbook", "sample uses the Overpower proc glow")
equal(notice.glow.point[2], warnings.icon, "glow centers on the bag icon alone")
equal(notice.glow:GetWidth(), warnings.icon:GetWidth() * 1.4, "glow scales to the bag icon")
equal(notice.glowAnimation.playing, true, "sample plays the icon glow")
equal(notice.alpha, 0, "restarted preview begins transparent")
for _, alpha in ipairs({ 0.5, 1, 1, 1, 1, 1, 1, 1, 0.5, 0 }) do
    notice:OnUpdate(0.5)
    equal(notice.alpha, alpha, "one fade in, steady text, one fade out")
end
warnings.hideTimer.callback()
equal(notice:GetScript("OnUpdate"), nil, "dismissal stops fade updates")
equal(warnings.notice:IsShown(), false, "preview clears itself")
equal(notice.glowAnimation.playing, false, "dismissal stops the icon glow")
equal(notice.backdrop, nil, "no moving border or background")
local oldBuffPosition = Suite.db.missingBuffPosition
testButton:OnClick()
equal(notice.mouseEnabled, true, "test sample accepts drags with alerts disabled")
notice:OnDragStart()
equal(warnings.hideTimer, nil, "sample stays visible during drag")
equal(notice.alpha, 1, "dragging stops the fade")
notice.centerX, notice.centerY = 250, 600
notice:OnDragStop()
equal(Suite.db.sleepingBagPosition.x, 0.25, "save independent fractional x")
equal(Suite.db.sleepingBagPosition.y, 0.75, "save independent fractional y")
equal(Suite.db.missingBuffPosition, oldBuffPosition, "drag leaves buff settings alone")
local restored = Suite.InitializeDB({ sleepingBagPosition = Suite.Copy(Suite.db.sleepingBagPosition) })
equal(restored.sleepingBagPosition.y, 0.75, "position survives reload")
UIParent:SetSize(800, 600)
warnings:Place()
equal(notice.point[4], 200, "custom location scales with width")
equal(notice.point[5], 450, "custom location scales with height")
UIParent:SetSize(1000, 800)
local oldControl = IsControlKeyDown
IsControlKeyDown = function() return true end
notice:OnMouseUp("RightButton")
IsControlKeyDown = oldControl
equal(next(Suite.db.sleepingBagPosition), nil, "Ctrl-right-click restores automatic placement")
notice:OnDragStart()
SetCombat(true)
notice:OnEvent("PLAYER_REGEN_DISABLED")
SetCombat(false)
equal(notice.moving, false, "combat cancels dragging")
equal(notice.mouseEnabled, false, "combat closes the interactive preview")
equal(next(Suite.db.sleepingBagPosition), nil, "interrupted drag does not overwrite position")
Suite.db.sleepingBagWarnings = true
warnings:Apply()
equal(warnings.timer, nil, "no warning on login without a sleeping bag buff")
equal(warnings.notice.point[1], "BOTTOM", "notification sits above buff reminders")
top = 790
warnings:Place()
equal(warnings.notice.point[1], "TOP", "near the top edge the alert moves below reminders")
top = 660
expires = 3700
warnings.anchor.OnEvent(nil, "UNIT_AURA", "player")
equal(warnings.timer.delay, 1800, "sleeping bag schedules one threshold at a time")
local first = warnings.timer
warnings.anchor.OnEvent(nil, "UNIT_AURA", { secret = true })
equal(warnings.timer, first, "restricted aura events leave the pending warning alone")
testButton:OnClick()
notice:OnDragStart()
notice:OnDragStop()
equal(warnings.timer, first, "preview preserves the next real threshold")
Suite.GUI:Select("overview")
warnings:Apply()
equal(warnings.timer, first, "unrelated settings changes preserve the timer")
expires = 4000
warnings:Refresh()
equal(first.cancelled, true, "refresh cancels the old deadline")
for _, minutes in ipairs({ 30, 15, 5, 0 }) do
    now = 4000 - minutes * 60
    if minutes == 0 then expires = nil end
    warnings.timer.callback()
    equal(warnings.notice.strata, "HIGH", "real warning uses its normal layer after a test")
    equal(notice.mouseEnabled, false, "live alerts pass clicks through")
    equal(notice.glowAnimation.playing, true, "live alerts glow too")
    equal(notice.point[4], 250, "live alerts use the saved sample position")
    equal(warnings.pulse.mode, "BOUNCE", "notification bounces")
    equal(warnings.pulse.playing, true, "pulse starts at threshold")
    equal(warnings.message.text, minutes == 0 and "Well-Rested expired" or "Well-Rested: " .. minutes .. " min left", "correct sleeping bag warning")
    local hide = warnings.hideTimer
    warnings:Refresh()
    equal(warnings.hideTimer, hide, "aura events do not repeat a threshold")
    equal(hide.delay, 5, "brief warning duration")
    now = now + 5
    hide.callback()
    equal(warnings.notice:IsShown(), false, "no persistent warning")
end
equal(warnings.timer, nil, "expiry ends scheduling")
expires = now + 400
warnings:Refresh()
equal(warnings.timer.delay, 100, "joining late skips past warnings")
expires = { secret = true }
warnings:Refresh()
equal(warnings.notice:IsShown(), false, "restricted expiry does not imply expiration")
expires = nil
warnings:Refresh()
equal(warnings.notice:IsShown(), false, "early removal does not report expiration")
expires = now + 301
warnings:Refresh()
now = now + 1
warnings.timer.callback()
Suite.db.sleepingBagWarnings = false
warnings:Apply()
equal(warnings.notice:IsShown(), false, "disable dismisses an active warning")
equal(warnings.timer, nil, "disable cancels upcoming warnings")
CreateFrame, GetTime, C_UnitAuras, C_Secrets = oldCreate, oldTime, oldAuras, oldSecrets
C_Texture = oldTexture
