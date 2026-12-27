local Suite, equal, Frame, SetCombat = ...
local leveling, guides = Suite.ProfessionLeveling, Suite.ProfessionGuides
local saved, state = {}, {}
local globals = { "CreateFrame", "ProfessionsFrame", "C_TradeSkillUI", "Enum", "C_Timer", "UIParent", "GameTooltip", "GetCurrentRegion", "UnitFactionGroup", "UnitCastingInfo", "UnitChannelInfo", "C_Map", "UiMapPoint", "C_SuperTrack", "GetProfessions", "GetProfessionInfo", "MenuUtil" }
for _, name in ipairs(globals) do saved[name] = _G[name] end
for key, value in pairs(leveling) do state[key] = value end
local db, pending = Suite.db, Suite.pending
local scrollCount = #(Suite.GUI.scrollWidgets or {})
Suite.db, Suite.pending = Suite.InitializeDB(nil), {}
leveling:InitializeCharacter(nil)
GetProfessions, GetProfessionInfo = nil, nil
equal(Suite.db.professionLevelingAutoRecipe, true, "automatic recipe selection defaults on")
equal(Suite.InitializeDB({ professionLevelingAutoRecipe = false }).professionLevelingAutoRecipe, true, "legacy disabled recipe selection adopts on once")
equal(Suite.Profiles:Settings({ professionLevelingAutoRecipe = false }).professionLevelingAutoRecipe, true, "legacy profiles adopt recipe selection once")
equal(Suite.db.professionLevelingAutoRecipeVersion, 1, "default selection adoption has a marker")
local adopted = Suite.InitializeDB({ professionLevelingAutoRecipe = false })
adopted.professionLevelingAutoRecipe = false
equal(Suite.InitializeDB(adopted).professionLevelingAutoRecipe, false, "later disabled selection survives reload")
local adoptedProfile = Suite.Profiles:Settings({ professionLevelingAutoRecipe = false })
adoptedProfile.professionLevelingAutoRecipe = false
equal(Suite.Profiles:Settings(adoptedProfile).professionLevelingAutoRecipe, false, "later disabled selection survives profile normalization")
equal(Suite.Profiles:Settings({ professionLevelingAutoRecipe = false }, true).professionLevelingAutoRecipe, true, "legacy personal override adopts selection")
equal(Suite.Profiles:Settings({ professionLevelingAutoRecipe = false, professionLevelingAutoRecipeVersion = 1 }, true).professionLevelingAutoRecipe, false, "marked personal override preserves later opt-out")
equal(Suite.Profiles:Settings({}, true).professionLevelingAutoRecipe, nil, "empty personal overrides inherit profile choice")
local profiles = Suite.Profiles
local oldStore, oldState, oldID, oldPersonal, oldGUID = profiles.store, profiles.state, profiles.activeID, profiles.activePersonal, profiles.guid
profiles.store = { entries = { { id = "default", values = Suite.Profiles:Settings(Suite.db) } } }
profiles.state, profiles.activeID, profiles.activePersonal, profiles.guid = { overrides = {} }, "default", true, nil
Suite.db.professionLevelingAutoRecipe = false
profiles:SaveActive()
equal(profiles.state.overrides.default.professionLevelingAutoRecipeVersion, 1, "personal opt-out saves adoption marker even when equal to shared profile")
equal(profiles:Settings(profiles.state.overrides.default, true).professionLevelingAutoRecipe, false, "saved personal opt-out survives next load")
profiles.store, profiles.state, profiles.activeID, profiles.activePersonal, profiles.guid = oldStore, oldState, oldID, oldPersonal, oldGUID
Suite.db.professionLevelingAutoRecipe = false -- Exercise optional selection separately below.
equal(Suite.db.professionLevelingHideStocked, true, "shortage-only material view defaults on")
Suite.db.professionLevelingHideStocked = false -- Keep full reference visible for existing coverage.
equal(Suite.db.professionLevelingHideDone, true, "Hide Done defaults on")
equal(Suite.db.professionLevelingViewVersion, 1, "default adoption records a one-time version")
equal(Suite.InitializeDB({ professionLevelingHideDone = false }).professionLevelingHideDone, true, "legacy default switches to Hide Done once")
equal(Suite.InitializeDB({ professionLevelingHideDone = false, professionLevelingViewVersion = 1 }).professionLevelingHideDone, false, "later saved Show Done choice survives initialization")
equal(Suite.Profiles:Settings({ professionLevelingHideDone = false }).professionLevelingHideDone, true, "old settings profile adopts new default")
equal(Suite.Profiles:Settings({ professionLevelingHideDone = false, professionLevelingViewVersion = 1 }).professionLevelingHideDone, false, "upgraded profile retains explicit Show Done")
Suite.db.professionLevelingHideDone = false -- Exercise the full reference before testing filters.
UnitFactionGroup = function() return "Alliance" end
local timers, made, info = {}, 0
local function Widget(parent)
    local frame = Frame(); frame.parent = parent
    frame.SetFontString = function(self, label) self.fontString = label end
    local setText = frame.SetText
    frame.SetText = function(self, text)
        setText(self, text)
        if self.fontString then self.fontString:SetText(text) end
    end
    frame.EnableKeyboard = function(self, value) self.keyboard = value end
    frame.SetPropagateKeyboardInput = function(self, value) self.propagate = value end
    frame.RegisterEvent = function(self, event) self.registered = self.registered or {}; self.registered[event] = true end
    frame.UnregisterAllEvents = function(self) self.registered = {} end
    frame.IsForbidden = function(self) return self.forbidden or false end
    frame.SetSpacing = function(self, value) self.spacing = value end
    frame.SetFocus = function(self) self.focused = true; if self.OnEditFocusGained then self:OnEditFocusGained() end end
    frame.ClearFocus = function(self) self.focused = false end
    frame.HighlightText = function(self) self.highlighted = true end
    frame.CreateFontString = function(self) return Widget(self) end
    return frame
end
CreateFrame = function(_, _, parent)
    assert(not InCombatLockdown(), "profession guide frame creation must wait for combat")
    made = made + 1; return Widget(parent)
end
C_Timer = { NewTimer = function(_, callback)
    local timer = { Cancel = function(self) self.cancelled = true end, callback = callback }
    timers[#timers + 1] = timer; return timer
end }
local function Flush()
    local work = timers; timers = {}
    for _, timer in ipairs(work) do if not timer.cancelled then timer.callback() end end
end
local function Pending()
    local work = Suite.pending; Suite.pending = {}
    for _, callback in pairs(work) do callback() end
end
UIParent = Widget(); UIParent:SetSize(1900, 1000)
Enum = { Profession = { Blacksmithing = 1, Alchemy = 3, FirstAid = 0 } }
C_TradeSkillUI = { GetBaseProfessionInfo = function() return info end }
ProfessionsFrame = Widget(); ProfessionsFrame:SetSize(782, 594); ProfessionsFrame:Show()
ProfessionsFrame.GetLeft = function() return 30 end
ProfessionsFrame.GetRight = function() return 812 end
ProfessionsFrame.CraftingPage = Widget(ProfessionsFrame); ProfessionsFrame.CraftingPage:Show()
ProfessionsFrame.CraftingPage.LinkButton = Widget(ProfessionsFrame.CraftingPage)
ProfessionsFrame.CraftingPage.CreateInternal = function() end
ProfessionsFrame.SetProfessionInfo = function() end
ProfessionsFrame.SelectBookPage = function() ProfessionsFrame.CraftingPage:Hide() end
local function Blacksmith(rank)
    info = { profession = 1, professionID = 164, professionName = "Blacksmithing", skillLevel = rank or 173, maxSkillLevel = 225 }
end
Blacksmith()
leveling:Apply()
equal(Suite.db.professionLeveling, false, "profession leveling starts off")
equal(made, 0, "disabled guide constructs nothing")
Suite.db.professionLeveling = true
local owner = ProfessionsFrame
ProfessionsFrame = nil
leveling:Apply()
equal(leveling.button, nil, "load-on-demand owner may be absent when enabled")
ProfessionsFrame = owner
leveling.events:OnEvent("ADDON_LOADED"); Flush()
equal(leveling.button.text, "Leveling", "native header launcher label")
equal(leveling.button.point[2], ProfessionsFrame.CraftingPage.LinkButton, "launcher follows native link without moving it")
equal(leveling.frame, nil, "content is lazy until clicked")
leveling.button:OnClick()
equal(leveling.frame:IsShown(), true, "explicit button opens companion")
equal(leveling.frame.parent, ProfessionsFrame, "companion inherits native movement and hiding")
equal(leveling.frame:GetWidth(), 460, "flyout widened for shopping lists")
local oldShoppingReview, shoppingReview = Suite.ShoppingList.Review
Suite.ShoppingList.Review = function(_, name, rank, limit, owner) shoppingReview = { name = name, rank = rank, limit = limit, owner = owner } end
leveling.frame.trackSection:OnClick()
equal(shoppingReview.name, "Blacksmithing", "section tracking uses the selected guide")
equal(shoppingReview.rank, 173, "shopping review uses current guide skill")
equal(shoppingReview.limit > 173, true, "section tracking limits the current unfinished range")
equal(shoppingReview.owner, leveling.frame, "shopping review opens beside its guide")
leveling.frame.trackRemaining:OnClick()
equal(shoppingReview.limit, nil, "remaining-material action removes the section limit")
equal(Suite.db.professionShopping, false, "guide actions only stage review without recording opt-in")
Suite.ShoppingList.Review = oldShoppingReview
equal(leveling.frame.previous, nil, "previous-guide button removed")
equal(leveling.frame.nextGuide, nil, "next-guide button removed")
leveling.frame.guideDropdown:OnClick()
equal(#leveling.guideMenu.rows, #guides, "dropdown includes every available guide")
equal(leveling.guideMenu.list.point[1], "TOPLEFT", "menu aligns to selector left edge")
equal(leveling.guideMenu.list.point[2], leveling.frame.guideDropdown, "menu attaches directly to selector")
equal(leveling.guideMenu.list.point[3], "BOTTOMLEFT", "menu opens below selector")
equal(leveling.guideMenu.list.backdropAlpha, 1, "menu background is opaque")
for index, guide in ipairs(guides) do
    if not leveling.guideMenu:IsShown() then leveling.frame.guideDropdown:OnClick() end
    local row = leveling.guideMenu.rows[index]
    equal(row.label.text, guide.name, "dropdown names guide " .. index)
    equal(row.marker:IsShown(), index == leveling.selected, "dropdown marks selected guide " .. index)
    row:OnClick()
    equal(leveling.guideMenu:IsShown(), false, "selection closes guide list")
    equal(leveling.selected, index, "dropdown opens guide " .. guide.name)
    equal(leveling.frame.guideDropdown.label.text, guide.name, "dropdown reflects selection " .. guide.name)
    equal(leveling.url, guide.url, "dropdown refreshes source " .. guide.name)
end
leveling.frame.follow:OnClick()
equal(leveling.selected, leveling.current, "Current returns to native profession after browsing")
leveling.frame.guideDropdown:OnClick(); leveling.guideMenu:OnKeyDown("A")
equal(leveling.guideMenu.propagate, true, "ordinary keys propagate while menu is open")
leveling.guideMenu:OnKeyDown("ESCAPE")
equal(leveling.guideMenu:IsShown(), false, "Escape dismisses guide list")
equal(leveling.open, true, "menu Escape keeps companion open")
leveling.frame.guideDropdown:OnClick(); leveling.guideMenu:OnClick()
equal(leveling.guideMenu:IsShown(), false, "outside click dismisses guide list")
leveling.frame.guideDropdown:OnClick(); leveling.frame.guideDropdown:OnClick()
equal(leveling.guideMenu:IsShown(), false, "selector toggles guide list closed")
leveling:Refresh()
equal(leveling.frame.scroll:GetWidth(), 410, "readable content uses wider panel")
equal(Suite.db.professionLevelingCurrentFirst, false, "existing profiles default to materials first")
equal(leveling.frame.materialsHeader.point[3] > leveling.frame.stepsHeader.point[3], true, "default layout puts the shopping list first")
equal(leveling.frame.stepRows[1].point[3] > leveling.frame.stepRows[4].point[3], true, "default layout keeps chronological ranges")
equal(leveling.frame.order.label.text, "Materials first", "compact toggle names the default layout")
leveling.frame.order:OnClick()
equal(Suite.db.professionLevelingCurrentFirst, true, "layout toggle saves the current-first choice")
equal(Suite.Profiles:Settings(Suite.db).professionLevelingCurrentFirst, true, "the choice is included in the settings profile")
equal(leveling.frame.order.label.text, "Current first", "compact toggle names the active layout")
equal(leveling.frame.stepsHeader.point[3] > leveling.frame.materialsHeader.point[3], true, "leveling steps precede the full shopping list")
equal(leveling.frame.stepRows[4].point[3] > leveling.frame.stepRows[1].point[3], true, "current range precedes earlier ranges")
equal(leveling.frame.stepRows[4].recipeButtons[1].label.text:find("Next recipe", 1, true) ~= nil, true, "current range identifies the next craft")
leveling.frame.order:OnClick()
equal(leveling.frame.materialsHeader.point[3] > leveling.frame.stepsHeader.point[3], true, "toggle returns to materials first")
equal(leveling.frame.materialsHeader.label.text, "−  Required materials", "full shopping list still has its own heading")
equal(leveling.frame.materialRows[1].materialID, 2835, "first shopping item uses Rough Stone item ID")
local oldLinkClick, linkedMaterial = Suite.Items.ModifiedClick
Suite.Items.ModifiedClick = function(_, id) linkedMaterial=id; return true end
leveling.frame.materialRows[1]:OnClick("LeftButton")
equal(linkedMaterial,2835,"leveling Materials row delegates its exact item identity to native link click")
Suite.Items.ModifiedClick = oldLinkClick
equal(leveling.frame.materialRows[1].quantity.text, "198 x", "first quantity matches published list")
equal(leveling.frame.scroll.suiteMaximum > 500, true, "long materials list remains scrollable")
local shoppingCreated = made
leveling:Refresh()
equal(made, shoppingCreated, "same-guide updates reuse material widgets")
local function Material(id)
    for _, row in ipairs(leveling.frame.materialRows) do
        if row.materialID == id and row:IsShown() then return row end
    end
end
local function StepText()
    local text = { leveling.frame.text.text }
    for _, row in ipairs(leveling.frame.stepRows or {}) do
        if row:IsShown() then
            text[#text + 1] = row.heading.text
            if row.detail:IsShown() then text[#text + 1] = row.detail.text end
            for _, label in ipairs(row.estimateLabels or {}) do if label:IsShown() and row.expanded then text[#text + 1] = label.text end end
            for _, button in ipairs(row.recipeButtons or {}) do if button:IsShown() and row.expanded then text[#text + 1] = button.label.text end end
            for _, item in ipairs(row.estimateItems or {}) do if item:IsShown() and row.expanded then text[#text + 1] = item.label.text end end
        end
    end
    return table.concat(text, "\n")
end
local thorium = Material(12359)
equal(thorium.quantity.text, "1770 x", "top estimate sums recipe inputs without a quest allowance")
GetCurrentRegion = function() return 110 end
Suite.db.inventory.characters = {
    ["Guide-Alt-A"] = { name = "GuideAltA", realm = "Test", region = 110,
        bags = { items = { [12359] = 17 } }, bank = { items = { [12359] = 4 } } },
    ["Guide-Alt-B"] = { name = "GuideAltB", realm = "Test", region = 110,
        bags = { items = { [12359] = 2 } }, bank = { items = { [12359] = 30 } } },
}
Suite.db.inventory.accountBanks[110] = { items = { [12359] = 5 } }
leveling:Refresh()
equal(Material(2835).done, true, "skill 173 marks Rough Stone done")
equal(Material(2835).need.text, "Done", "past materials have no shopping shortage")
equal(Material(2841).done, true, "earlier bronze supplies marked done")
equal(Material(3575).done, false, "current iron band remains active")
equal(Material(12359).have.text, "58", "Have combines both characters and shared bank once")
equal(Material(12359).need.text, "1712", "Need subtracts all recorded stock from projected requirement")
equal(Material(3575).have.text, "0", "complete empty records are known zero")
equal(Material(3575).quantity.text, "18 x", "top iron quantity matches remaining step at 173")
equal(Material(3575).need.text, "18", "top shortage uses remaining whole-craft estimate")
equal(Material(2605).quantity.text, "3 x", "top dye quantity matches three remaining crafts")
Suite.db.inventory.characters["Guide-Alt-A"].bags.items[3575] = 10
Suite.db.inventory.characters["Guide-Alt-A"].bags.items[2605] = 2
leveling:Refresh()
equal(Material(3575).need.text, "8", "projected iron shortage subtracts recorded stock")
equal(Material(2605).need.text, "1", "projected dye shortage subtracts recorded stock")
Blacksmith(174); leveling:Refresh()
equal(Material(3575).quantity.text, "12 x", "top material estimate updates with current skill")
equal(Material(3575).need.text, "2", "top shortage updates with remaining crafts")
equal(Material(2605).need.text, "0", "existing dye covers next skill-point estimate")
equal(Material(2605).check:IsShown(), true, "stocked dye has a green check")
equal(Material(2605).check.texture, "Interface\\RaidFrame\\ReadyCheck-Ready", "stock mark uses native green ready check")
equal(Material(3575).check:IsShown(), false, "shortage has no success check")
leveling.frame.hideStocked:OnClick()
equal(Suite.db.professionLevelingHideStocked, true, "Hide Stocked preference saved")
equal(leveling.frame.hideStocked.text, "Show Stocked", "toggle offers restoring stocked materials")
equal(Material(2605), nil, "stocked dye removed from shopping view")
equal(Material(3575).need.text, "2", "shortage remains visible and unchanged")
local currentGuide = guides[leveling.current]
local fullRecipes = currentGuide.estimates
for _, recipe in ipairs(fullRecipes) do if recipe.recipeID == 3501 then currentGuide.estimates = {recipe}; break end end
Suite.db.inventory.characters["Guide-Alt-A"].bags.items[3575] = 12
leveling:Refresh()
local emptyCovered = false
for _, label in ipairs(leveling.frame.materialLabels) do
    if label:IsShown() and label.text == "No materials to get in the current view." then emptyCovered = true end
end
equal(emptyCovered, true, "fully stocked plan explains empty shopping view")
currentGuide.estimates = fullRecipes
Suite.db.inventory.characters["Guide-Alt-A"].bags.items[3575] = 10
leveling.frame.hideStocked:OnClick()
equal(Material(2605).check:IsShown(), true, "Show Stocked restores checked reference")
Blacksmith(173)
Suite.db.inventory.characters["Guide-Alt-A"].bags.items[3575] = nil
Suite.db.inventory.characters["Guide-Alt-A"].bags.items[2605] = nil
leveling:Refresh()
equal(Material(2605).check:IsShown(), false, "recycled row clears success check when stock no longer covers estimate")
Suite.db.inventory.characters["Guide-Alt-A"].bags.items[3860] = 100
leveling:Refresh()
local repeatedMithril = 0
for _, row in ipairs(leveling.frame.materialRows) do
    if row.materialID == 3860 and not row.done then
        repeatedMithril = repeatedMithril + 1
        equal(row.have.text, "100", "repeated material displays actual owned total")
        equal(row.need.text, "430", "Need combines remaining 376 and 154 before subtracting stock")
    end
end
equal(repeatedMithril, 2, "both unfinished Mithril brackets included")
Suite.db.professionLevelingHideStocked = true; leveling:Refresh()
equal(Material(3860).need.text, "430", "shortage filter uses the whole plan rather than individually affordable rows")
Suite.db.professionLevelingHideStocked = false; leveling:Refresh()
local savedBank = Suite.db.inventory.characters["Guide-Alt-B"].bank
Suite.db.inventory.characters["Guide-Alt-B"].bank = nil
leveling:Refresh()
equal(Material(12359).have.text, "28+", "unrecorded bank gives known minimum stock")
equal(Material(12359).need.text, "≤1742", "partial storage gives upper projected shortage estimate")
Suite.db.inventory.characters["Guide-Alt-B"].bank = savedBank
-- Screenshot case: the section's shortage must be distinct from all future uses.
local savedMithril = Suite.db.inventory.characters["Guide-Alt-A"].bags.items[3860]
Suite.db.inventory.characters["Guide-Alt-A"].bags.items[3860] = 21
Suite.db.inventory.characters["Guide-Alt-B"].bank = nil
Blacksmith(218); leveling:Refresh()
local function UnfinishedMithril()
    local rows = {}
    for _, row in ipairs(leveling.frame.materialRows) do
        if row:IsShown() and row.materialID == 3860 and not row.done then rows[#rows + 1] = row end
    end
    return rows
end
local mithrilRows = UnfinishedMithril()
equal(#mithrilRows, 2, "current and future Mithril sections remain separate")
equal(mithrilRows[1].quantity.text, "70 x", "skill 218 current section requires seven coifs")
equal(mithrilRows[1].have.text, "21+", "section keeps incomplete stock marker")
equal(mithrilRows[1].sectionNeed.text, "≤49", "current section subtracts 21 recorded bars from 70")
equal(mithrilRows[1].totalSummary.text, "All remaining: 224 required · Still need", "overall requirement has its own labeled line")
equal(mithrilRows[1].need.text, "≤203", "overall shortage subtracts recorded stock once from 224")
equal(mithrilRows[2].sectionNeed.text, "≤154", "future section cannot reuse stock consumed by the current section")
equal(mithrilRows[2].need.text, "≤203", "future section repeats the same explicitly labeled overall shortage")
equal(mithrilRows[1].need.point[3] < mithrilRows[1].sectionNeed.point[3], true, "overall shortage is laid out beneath section shortage")
Suite.db.inventory.characters["Guide-Alt-A"].bags.items[3860] = 200; leveling:Refresh()
mithrilRows = UnfinishedMithril()
equal(mithrilRows[1].sectionNeed.text, "0", "stock covers the current section first")
equal(mithrilRows[2].sectionNeed.text, "≤24", "future section uses only leftover stock")
equal(mithrilRows[1].need.text, "≤24", "overall shortage agrees with chronological allocation")
Suite.db.inventory.characters["Guide-Alt-A"].bags.items[3860] = 400; leveling:Refresh()
mithrilRows = UnfinishedMithril()
equal(mithrilRows[1].sectionNeed.text, "0", "surplus does not produce a negative current shortage")
equal(mithrilRows[2].sectionNeed.text, "0", "surplus covers future section too")
equal(mithrilRows[1].need.text, "0", "overall shortage is zero when covered")
Suite.db.inventory.characters["Guide-Alt-A"].bags.items[3860] = savedMithril
Suite.db.inventory.characters["Guide-Alt-B"].bank = savedBank
Blacksmith(173); leveling:Refresh()
local savedInventory = Suite.db.inventory
Suite.db.inventory = { schema = 1, characters = {}, accountBanks = {} }
leveling:Refresh()
equal(Material(12359).have.text, "?", "absent inventory is not asserted empty")
equal(Material(12359).need.text, "?", "absent inventory does not invent shortage")
equal(Material(12359).sectionNeed.text, "?", "absent inventory does not invent a section shortage")
Suite.db.inventory = savedInventory
Suite.db.inventory.characters["Guide-Alt-A"].bags.items[12359] = 3000
leveling:Refresh()
equal(Material(12359).need.text, "0", "surplus never produces negative Need")
Suite.db.inventory.characters["Guide-Alt-A"].bags.items[12359] = 17
Blacksmith(175); leveling:Refresh()
equal(Material(3575).done, true, "current materials become done at next skill band")
equal(Material(2605).need.text, "Done", "dye no longer suggested after bracers")
Blacksmith(173); leveling:Refresh()
local originalSummary = Suite.Inventory.Summary
Suite.Inventory.Summary = function() return { observed = true, total = {}, incomplete = false } end
equal(leveling:Stock(12359, 50), "?", "restricted count omitted before arithmetic")
Suite.db.professionLevelingHideStocked = true
leveling:Refresh()
equal(Material(12359) ~= nil, true, "unknown stock is never hidden as satisfied")
equal(Material(12359).check:IsShown(), false, "unknown stock is never checked")
Suite.db.professionLevelingHideStocked = false
Suite.Inventory.Summary = originalSummary
leveling:InventoryChanged(); leveling:InventoryChanged()
equal(#timers, 1, "inventory updates coalesce while guide open")
Flush()
equal(Material(12359).need.text, "1712", "inventory refresh updates projected shortage")
GameTooltip = Widget()
GameTooltip.SetOwner = function(self, row) self.owner = row end
GameTooltip.IsOwned = function(self, row) return self.owner == row end
GameTooltip.GetOwner = function(self) return self.owner end
local tooltipIDs = {}
leveling.frame.hideDone:Show() -- Native template buttons start shown; the generic substitute starts hidden.
leveling.frame.hideDone:OnEnter()
equal(GameTooltip.owner, leveling.frame.hideDone, "completed filter owns its explanation tooltip")
equal(GameTooltip.text:find("Show or hide completed steps", 1, true) ~= nil, true, "completed filter explains entire-step filtering")
leveling.frame.hideDone:OnLeave()
equal(GameTooltip:IsShown(), false, "leaving completed filter hides explanation")
GameTooltip.SetItemByID = function(self, id)
    tooltipIDs[#tooltipIDs + 1] = id; self.lines = {}; Suite.Tooltips.records[self] = nil
    -- Simulate the native item post-call through the real Suite tooltip pipeline.
    Suite.Tooltips:Item(self, { id = id })
end
thorium:OnEnter()
equal(tooltipIDs[#tooltipIDs], 12359, "hover uses exact native item ID")
equal(Suite.db.itemInventory, true, "profession hover leaves built-in inventory active")
local tooltipText = {}
for _, line in ipairs(GameTooltip.lines) do tooltipText[#tooltipText + 1] = table.concat(line, " ") end
tooltipText = table.concat(tooltipText, "\n")
equal(tooltipText:find("GuideAltA", 1, true) ~= nil, true, "material tooltip shows first recorded character")
equal(tooltipText:find("GuideAltB", 1, true) ~= nil, true, "material tooltip shows second recorded character")
equal(tooltipText:find("Bags:|r 17", 1, true) ~= nil, true, "material tooltip retains recorded bags count")
equal(tooltipText:find("Bank:|r 30", 1, true) ~= nil, true, "material tooltip retains recorded bank count")
local _, inventoryBlocks = tooltipText:gsub("Inventory", "")
equal(inventoryBlocks, 1, "existing pipeline appends inventory exactly once")
thorium:OnLeave()
equal(GameTooltip:IsShown(), false, "leaving material hides owned tooltip")
thorium:OnEnter(); GameTooltip.owner = Widget(); leveling:HideTooltip()
equal(GameTooltip:IsShown(), true, "guide never hides a tooltip acquired by another owner")
thorium:OnEnter(); leveling.frame.scroll:SetVerticalScroll(10)
equal(GameTooltip:IsShown(), false, "scrolling dismisses stale material tooltip")
local savedID = thorium.materialID
thorium.materialID = {}; local beforeHover = #tooltipIDs; thorium:OnEnter()
equal(#tooltipIDs, beforeHover, "restricted material ID never reaches tooltip API")
thorium.materialID = savedID
GameTooltip.forbidden = true; thorium:OnEnter()
equal(#tooltipIDs, beforeHover, "forbidden tooltip remains untouched")
GameTooltip.forbidden = false
local setItem = GameTooltip.SetItemByID
GameTooltip.SetItemByID = function() error("unavailable item tooltip") end
thorium:OnEnter()
equal(leveling.hovered, nil, "tooltip API rejection clears hover state")
GameTooltip.SetItemByID = setItem
thorium:OnEnter()
leveling:Select(8)
equal(GameTooltip:IsShown(), false, "changing guides dismisses previous material tooltip")
for _, row in ipairs(leveling.frame.materialRows) do
    equal(row:IsShown(), false, "gathering guide hides unused material rows")
    equal(row.materialID, nil, "hidden pooled row clears old ID")
end
leveling:Refresh(true)
equal(guides[leveling.selected].name, "Blacksmithing", "guide follows selected profession")
equal(leveling.frame.status.text, "Your skill: 173 / 225", "native rank shown")
equal(StepText():find("Current range  |  140%-175") ~= nil, true, "current blacksmithing band marked")
equal(StepText():find("18 x|r Iron Bar", 1, true) ~= nil, true, "current step estimates materials for remaining skill points")
equal(StepText():find("3 x|r Green Dye", 1, true) ~= nil, true, "step rounds crafts before multiplying dye quantity")
equal(StepText():find("estimated 3 crafts to 175", 1, true) ~= nil, true, "skill 173 estimates three crafts remaining")
equal(StepText():find("Bombus Finespindle", 1, true) ~= nil, true, "Alliance sees Alliance dye vendor")
equal(StepText():find("Tamar", 1, true), nil, "Alliance omits Horde dye vendor")
UnitFactionGroup = function() return "Horde" end
leveling:Refresh()
equal(StepText():find("Tamar", 1, true) ~= nil, true, "Horde sees Horde dye vendor")
equal(StepText():find("Bombus Finespindle", 1, true), nil, "Horde omits Alliance dye vendor")
UnitFactionGroup = function() return {} end
leveling:Refresh()
equal(StepText():find("Tamar", 1, true), nil, "restricted faction never guesses Horde directions")
equal(StepText():find("Bombus Finespindle", 1, true), nil, "restricted faction never guesses Alliance directions")
UnitFactionGroup = function() return "Alliance" end
leveling:Refresh()
local bracerEstimate = leveling:StepEstimates(guides[leveling.current], guides[leveling.current].sections[4], 174)[1]
equal(bracerEstimate.crafts, 2, "one remaining skill point rounds whole expected crafts upward")
equal(bracerEstimate.materials[1].count, 12, "one-point iron estimate preserves six bars per craft")
local fullBracers = leveling:StepEstimates(guides[leveling.current], guides[leveling.current].sections[4], nil)[1]
equal(fullBracers.crafts, 40, "unrelated/unknown rank keeps whole-band reference")
equal(fullBracers.materials[1].count, 240, "full-band iron reference is 240")
local stepIron = leveling.frame.stepRows[4].estimateItems[1]
equal(stepIron.materialID, 3575, "step material uses sourced item ID")
stepIron:OnEnter()
equal(tooltipIDs[#tooltipIDs], 3575, "step ingredient uses ordinary item tooltip")
stepIron:OnLeave()
do
    local oldItems, oldInfo = ItemUtil, info
    local oldGUID = Suite.Inventory.guid
    Suite.Inventory.guid = "Player-Tailor"
    local usable = { [4305] = 84, [2604] = 42, [2321] = 38 }
    ItemUtil = { GetCraftingReagentCount = function(id) return usable[id] end }
    Suite.Inventory.Summary = function(_, id)
        if id == 2321 then return { observed = true, total = 42, incomplete = true,
            rows = { { current = true, bags = 38 }, { current = false, bags = 4 } } } end
    end
    info = { professionID = 197, professionName = "Tailoring", skillLevel = 150, maxSkillLevel = 225 }
    leveling:Refresh(true)
    local function Thread()
        for _, row in ipairs(leveling.frame.stepRows) do
            if row:IsShown() and row.expanded then
                for _, item in ipairs(row.estimateItems or {}) do
                    if item:IsShown() and item.materialID == 2321 and item.need.text ~= "Done" then return item end
                end
            end
        end
    end
    equal(leveling:Stock(2321, 42), "42+", "shopping still includes the alt's four thread")
    equal(Thread().have.text, "38", "only enough usable thread for 19 of 21 vests")
    equal(Thread().need.text, "4", "alt stock cannot cover the missing two vests")
    equal(Thread().check:IsShown(), false, "no false ready check")
    equal(Thread().label.text:find("4 recorded on alts", 1, true) ~= nil, true, "locate the extra thread")
    equal(StepText():find("Materials for 19 of 21 crafts", 1, true) ~= nil, true, "explain the two missing crafts")
    info.skillLevel, usable[2321] = 152, 34
    leveling.events:OnEvent("SKILL_LINES_CHANGED"); Flush()
    equal(Thread().need.text, "4", "17 of 19 remaining vests after two crafts")
    equal(StepText():find("Materials for 17 of 19 crafts", 1, true) ~= nil, true, "remaining capacity follows skill")
    usable[2321] = 38
    leveling.events:OnEvent("BAG_UPDATE_DELAYED"); Flush()
    equal(Thread().check:IsShown(), true, "acquiring thread refreshes readiness")
    equal(Thread().label.text:find("recorded on alts", 1, true), nil, "ready row clears the alt hint")
    equal(StepText():find("Materials for 17 of 19 crafts", 1, true), nil, "ready recipe clears shortage")
    usable[2321] = {}
    leveling:Refresh()
    equal(Thread().need.text, "?", "unknown usable count never falls back to alt stock")
    ItemUtil, info, Suite.Inventory.Summary = oldItems, oldInfo, originalSummary
    Suite.Inventory.guid = oldGUID
    leveling:Refresh(true)
end
local recipeRequests = {}
local nativeRecipe = { recipeID = 3501, name = "Localized Green Iron Bracers", learned = true }
local recipeBelongs, recipeLoading, recipeRejected, shiftOnRead = true, false, false, false
C_TradeSkillUI.GetRecipeInfo = function(id)
    if id ~= 3501 then return end
    equal(id, 3501, "click looks up exact sourced bracer recipe ID")
    if shiftOnRead then info = { profession = 3, professionID = 171, professionName = "Alchemy", skillLevel = 50, maxSkillLevel = 75 } end
    return nativeRecipe
end
C_TradeSkillUI.IsRecipeInSkillLine = function(id, skillLine)
    equal(id, 3501, "native membership checks exact recipe")
    equal(skillLine, 164, "native membership checks open profession skill line")
    return recipeBelongs
end
C_TradeSkillUI.IsDataSourceChanging = function() return recipeLoading end
C_TradeSkillUI.OpenRecipe = function(id)
    assert(not InCombatLockdown(), "recipe selection never runs in combat")
    if recipeRejected then error("native request rejected") end
    recipeRequests[#recipeRequests + 1] = id
end
C_TradeSkillUI.CraftRecipe = function() error("guide must never craft") end
leveling:Refresh()
local recipeButton = leveling.frame.stepRows[4].recipeButtons[1]
equal(recipeButton.recipeID, 3501, "render binds sourced recipe ID to clickable name")
equal(recipeButton.enabled, true, "matching open profession enables recipe button")
recipeButton:OnClick("LeftButton")
equal(recipeRequests[1], 3501, "click requests native recipe opening")
nativeRecipe.learned = false
recipeButton:OnClick("LeftButton")
equal(#recipeRequests, 1, "unlearned recipe is never sent to native opener")
equal(leveling.frame.status.text:find("Not trained", 1, true) ~= nil, true, "unlearned click replaces opening status")
local recipeSource = "Trainer: |Hworldmap:1455:5250:4150|h[Bengus Deepforge, Ironforge]|h"
C_TradeSkillUI.GetRecipeSourceText = function() return recipeSource end
local waypoints, tracked, allowWaypoint = {}, false, true
C_Map = {
    CanSetUserWaypointOnMap = function(map) return allowWaypoint and map == 1455 end,
    SetUserWaypoint = function(point) waypoints[#waypoints + 1] = point end,
}
UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { map = map, x = x, y = y } end }
C_SuperTrack = { SetSuperTrackedUserWaypoint = function(value) tracked = value end }
leveling:Refresh()
local trainingButton = leveling.frame.stepRows[4].trainingButtons[1]
equal(trainingButton:IsShown(), true, "unlearned warning appears beneath recipe")
equal(trainingButton.label.text:find("Not trained", 1, true) ~= nil, true, "compact warning includes training state")
equal(trainingButton.label.text:find("Bengus", 1, true) ~= nil, true, "compact warning includes trainer location")
trainingButton:OnClick("LeftButton")
equal(#waypoints, 1, "trainer click places a waypoint")
equal(waypoints[1].map, 1455, "trainer waypoint uses source map")
equal(waypoints[1].x, 0.525, "trainer waypoint prefers native source X")
equal(waypoints[1].y, 0.415, "trainer waypoint prefers native source Y")
equal(tracked, true, "trainer waypoint is super tracked")
allowWaypoint = false; trainingButton:OnClick("LeftButton"); allowWaypoint = true
equal(#waypoints, 1, "unsupported map leaves waypoint unchanged")
SetCombat(true); trainingButton:OnClick("LeftButton"); SetCombat(false)
equal(#waypoints, 1, "combat blocks trainer waypoint")
recipeSource = nil; leveling:Refresh()
equal(trainingButton.location.name, "Bengus Deepforge, Ironforge", "missing native source uses reviewed recipe acquisition")
trainingButton:OnClick("LeftButton")
equal(#waypoints, 2, "reviewed source still places a waypoint without native source text")
equal(leveling:RecipeLocation(9920, "").name, "Bengus Deepforge, Ironforge", "solid grinding stone has reviewed Alliance fallback")
UnitFactionGroup = function() return "Horde" end
equal(leveling:RecipeLocation(7223, "").map, 1454, "golden scale bracers have reviewed Horde fallback")
UnitFactionGroup = function() return nil end
equal(leveling:RecipeLocation(9920, ""), nil, "unknown faction does not guess a trainer")
UnitFactionGroup = function() return "Alliance" end
nativeRecipe.learned = nil; leveling:Refresh()
equal(trainingButton:IsShown(), false, "unknown training state hides warning")
recipeButton:OnClick("LeftButton")
equal(#recipeRequests, 1, "unknown training state never opens recipe")
nativeRecipe.learned = false; leveling:Refresh()
leveling.events:OnEvent("NEW_RECIPE_LEARNED", 3501); Flush()
equal(trainingButton:IsShown(), true, "early learning notification waits for authoritative metadata")
nativeRecipe.learned = true
leveling.events:OnEvent("TRADE_SKILL_DETAILS_UPDATE"); Flush()
equal(trainingButton:IsShown(), false, "learning recipe removes compact warning")
trainingButton:OnClick("LeftButton")
equal(#waypoints, 2, "stale warning callback cannot place waypoint")
C_TradeSkillUI.GetRecipeSourceText = nil
recipeButton:OnClick("RightButton")
equal(#recipeRequests, 1, "right-click does not select a recipe")
recipeLoading = true; recipeButton:OnClick("LeftButton"); recipeLoading = false
equal(#recipeRequests, 1, "loading profession cannot receive selection request")
recipeBelongs = false; recipeButton:OnClick("LeftButton"); recipeBelongs = true
equal(#recipeRequests, 1, "wrong profession membership cannot select")
nativeRecipe.recipeID = {}; recipeButton:OnClick("LeftButton"); nativeRecipe.recipeID = 3501
equal(#recipeRequests, 1, "restricted native recipe ID cannot select")
local savedNativeRecipe = nativeRecipe
nativeRecipe = nil; recipeButton:OnClick("LeftButton"); nativeRecipe = savedNativeRecipe
equal(#recipeRequests, 1, "unavailable metadata never replays a click")
shiftOnRead = true; recipeButton:OnClick("LeftButton"); shiftOnRead = false
equal(#recipeRequests, 1, "profession change during metadata lookup cancels the click")
Blacksmith(173); leveling:Refresh(true)
recipeRejected = true; recipeButton:OnClick("LeftButton"); recipeRejected = false
equal(#recipeRequests, 1, "native selection error is contained without retries")
local openRecipe = C_TradeSkillUI.OpenRecipe
C_TradeSkillUI.OpenRecipe = nil; leveling:Refresh()
equal(recipeButton.enabled, false, "missing selection capability disables recipe button")
recipeButton:OnClick("LeftButton")
equal(#recipeRequests, 1, "missing native opening API cannot select")
C_TradeSkillUI.OpenRecipe = openRecipe
leveling:Refresh()
ProfessionsFrame.forbidden = true; recipeButton:OnClick("LeftButton"); ProfessionsFrame.forbidden = false
equal(#recipeRequests, 1, "forbidden profession frame cannot receive selection")
SetCombat(true); recipeButton:OnClick("LeftButton"); SetCombat(false); Flush()
equal(#recipeRequests, 1, "combat click is not queued for later")
leveling:ToggleStep(4)
equal(recipeButton.recipeID, nil, "collapsed step clears stale recipe binding")
recipeButton:OnClick("LeftButton")
equal(#recipeRequests, 1, "collapsed recipe callback is inert")
leveling:ToggleStep(4)
local boundGuide = recipeButton.guideIndex
recipeButton.guideIndex = 1; recipeButton:OnClick("LeftButton"); recipeButton.guideIndex = boundGuide
equal(#recipeRequests, 1, "unrelated browsed guide cannot switch professions")
C_TradeSkillUI.GetRecipeInfo, C_TradeSkillUI.IsRecipeInSkillLine, C_TradeSkillUI.OpenRecipe = nil, nil, nil
C_TradeSkillUI.IsDataSourceChanging, C_TradeSkillUI.CraftRecipe = nil, nil
leveling:Refresh(true)
equal(Suite.db.professionLevelingAutoSteps, true, "automatic step folding starts on")
equal(Suite.db.professionLevelingHideDone, false, "explicit Show Done remains available after default adoption")
for index, row in ipairs(leveling.frame.stepRows) do
    equal(row.expanded, index == 4, "skill 173 expands only its current section")
end
leveling.frame.stepRows[1].header:OnClick()
equal(leveling.frame.stepRows[1].expanded, true, "earlier step header can expand manually")
equal(leveling.frame.stepRows[4].expanded, true, "opening one header preserves current section")
leveling:Refresh()
equal(leveling.frame.stepRows[1].expanded, true, "inventory/context refresh retains manual expansion")
leveling.frame.scroll.suiteOffset = leveling.frame.scroll.suiteMaximum
leveling.frame.scroll:SetVerticalScroll(leveling.frame.scroll.suiteMaximum)
leveling.frame.stepRows[4].header:OnClick()
equal(leveling.frame.stepRows[4].expanded, false, "current section can be collapsed explicitly")
equal(leveling.frame.scroll.verticalScroll <= leveling.frame.scroll.suiteMaximum, true, "collapse clamps native scroll to shortened content")
leveling.frame.autoSteps:OnClick()
equal(Suite.db.professionLevelingAutoSteps, false, "Auto steps toggle saves preference")
for _, row in ipairs(leveling.frame.stepRows) do
    if row:IsShown() then equal(row.expanded, true, "Auto steps Off restores all details") end
end
leveling.frame.autoSteps:OnClick()
equal(leveling.frame.stepRows[4].expanded, true, "Auto steps On returns to current range")
equal(leveling.frame.stepRows[1].expanded, false, "Auto steps On clears manual overrides")
local originalShortage = Material(3860).need.text
Material(2835):OnEnter()
leveling.frame.hideDone:OnClick()
equal(Suite.db.professionLevelingHideDone, true, "Hide Done preference saved")
equal(leveling.frame.hideDone.text, "Show completed", "toggle offers restoring hidden rows")
equal(GameTooltip:IsShown(), false, "hiding Done clears old hovered tooltip")
equal(Material(2835), nil, "Hide Done removes completed rough stone")
equal(Material(2841), nil, "Hide Done removes completed bronze")
equal(Material(3575) ~= nil, true, "Hide Done preserves current materials")
equal(Material(3860).need.text, originalShortage, "filter does not change aggregated stock or Need")
for index, row in ipairs(leveling.frame.stepRows) do
    equal(row:IsShown(), index >= 4 and index <= #guides[leveling.current].sections, "Hide completed removes finished step " .. index)
end
equal(leveling.frame.stepRows[4].expanded, true, "Hide completed retains current expanded step")
leveling.frame.stepRows[1].header:OnClick()
equal(leveling.frame.stepRows[1].expanded, false, "hidden completed header cannot expand")
local hiddenStepsHeight = leveling.frame.body:GetHeight()
Blacksmith(175); leveling:Refresh()
equal(leveling.frame.stepRows[4]:IsShown(), false, "newly completed step disappears on skill transition")
equal(leveling.frame.stepRows[5]:IsShown(), true, "new current step remains visible")
Blacksmith(173); leveling:Refresh()
local oldBracketShown = false
for _, label in ipairs(leveling.frame.materialLabels) do
    if label:IsShown() and label.text == "1-150" then oldBracketShown = true end
end
equal(oldBracketShown, false, "empty completed bracket heading removed")
info.skillLevel = {}; leveling:Refresh()
equal(Material(2835) ~= nil, true, "unknown rank never filters materials as completed")
for index, row in ipairs(leveling.frame.stepRows) do
    equal(row:IsShown(), index <= #guides[leveling.current].sections, "unknown skill never hides a step as completed")
end
Blacksmith(173); leveling:Refresh()
leveling.frame.hideDone:OnClick()
equal(Material(2835).need.text, "Done", "Show Done restores completed reference")
equal(leveling.frame.body:GetHeight() > hiddenStepsHeight, true, "restoring completed content expands scroll extent")
for index, row in ipairs(leveling.frame.stepRows) do
    equal(row:IsShown(), index <= #guides[leveling.current].sections, "Show completed restores step headings")
end
Blacksmith(175); leveling:Refresh()
equal(leveling.frame.stepRows[4].expanded, false, "previous current range folds on skill transition")
equal(leveling.frame.stepRows[5].expanded, true, "new current range opens on skill transition")
Blacksmith(173); leveling:Refresh()
equal(leveling.frame.point[3], "TOPRIGHT", "roomy layout docks on right beyond tabs")
equal(leveling.frame.point[4], 58, "right dock clears side tabs")
equal(leveling.frame.source.focused, false, "opening does not steal keyboard focus")
equal(leveling.frame.source:IsShown(), false, "reference URL stays out of the reading area")
leveling.frame.sourceButton:OnClick()
equal(leveling.frame.source:IsShown(), true, "source action reveals the URL")
equal(leveling.frame.source:GetWidth(), 432, "source uses the full footer when no button shares it")
equal(leveling.frame.credit:IsShown(), false, "URL replaces the credit while copying")
equal(leveling.frame.source.focused, true, "source button focuses selectable URL")
equal(leveling.frame.source.highlighted, true, "URL selected for native copy")
equal(leveling.url, "https://www.wow-professions.com/forever/blacksmithing-leveling-guide", "Forever source rather than Classic")
leveling.frame.source.text = "https://untrusted.invalid/"
leveling.frame.source:OnTextChanged()
equal(leveling.frame.source.text, leveling.url, "source field rejects edits")
leveling.frame.source.text = {}
leveling.frame.source:OnTextChanged()
equal(leveling.frame.source.text, leveling.url, "restricted source-field input restored")
leveling.frame.source:OnEditFocusLost()
equal(leveling.frame.credit:IsShown(), true, "leaving the link restores the source credit")
local firstText = StepText()
leveling:Select(1)
equal(guides[leveling.selected].name, "Alchemy", "manual library browsing")
equal(leveling.frame.status.text:find("Your skill", 1, true), nil, "manual guide does not inherit other skill rank")
leveling:Refresh(true)
equal(StepText(), firstText, "Current returns to active profession")
local retainedScroll = 47
leveling.frame.scroll.suiteOffset = retainedScroll
leveling.frame.scroll:SetVerticalScroll(retainedScroll)
leveling:Refresh()
equal(leveling.frame.scroll.verticalScroll, retainedScroll, "same-context updates preserve scrolling")
info.skillLevel = 175
leveling:Queue(); leveling:Queue()
equal(#timers, 1, "profession updates coalesce")
Flush()
equal(StepText():find("Current range  |  175%-195") ~= nil, true, "rank updates current range")
info = { profession = 3, professionID = 171, professionName = "Localized alchemy", skillLevel = 50, maxSkillLevel = 75 }
ProfessionsFrame:SetProfessionInfo()
Flush()
equal(guides[leveling.selected].name, "Alchemy", "profession switch resolves localized name through enum")
equal(leveling.frame.scroll.verticalScroll, 0, "profession switch resets scroll")
equal(leveling.frame.source.text:find("/alchemy-leveling-guide", 1, true) ~= nil, true, "profession switch changes source")
info = { profession = 0, professionID = 129, professionName = "First Aid", skillLevel = 1, maxSkillLevel = 75 }
leveling:Refresh()
equal(guides[leveling.selected].name, "First Aid", "zero enum is valid")
info = { profession = {}, professionID = 9999, professionName = "Unknown", skillLevel = {}, maxSkillLevel = 75 }
leveling:Refresh()
equal(leveling.selected, nil, "unknown profession never displays previous guide as current")
equal(leveling.url, nil, "unknown profession clears stale source")
equal(leveling.frame.text.text:find("No summary", 1, true) ~= nil, true, "unknown profession explained")
leveling.frame.guideDropdown:OnClick(); leveling.guideMenu.rows[2]:OnClick()
equal(guides[leveling.selected].name, "Blacksmithing", "unknown context can still browse summaries")
Blacksmith(); info.skillLevel = {}; leveling:Refresh(true)
equal(leveling.rank, nil, "restricted rank omitted before arithmetic")
equal(StepText():find("Current range", 1, true), nil, "restricted rank never labels current band")
info.skillLevel, info.maxSkillLevel = 226, 225; leveling:Refresh()
equal(leveling.rank, nil, "impossible rank omitted")
for _, row in ipairs(leveling.frame.stepRows) do
    if row:IsShown() then equal(row.expanded, true, "unknown rank never hides route details automatically") end
end
info = nil; leveling:Refresh()
equal(leveling.context, "unavailable", "missing native data distinguished")
equal(leveling.url, nil, "missing data clears stale guide")
local getInfo = C_TradeSkillUI.GetBaseProfessionInfo
C_TradeSkillUI.GetBaseProfessionInfo = function() error("unavailable") end
leveling:Refresh()
equal(leveling.url, nil, "native API failure cannot retain stale source")
C_TradeSkillUI.GetBaseProfessionInfo = getInfo
Blacksmith(); leveling:Refresh()
ProfessionsFrame.GetLeft = function() return 1300 end
ProfessionsFrame.GetRight = function() return 1782 end
leveling:Place()
equal(leveling.frame.point[3], "TOPLEFT", "dock flips left at right screen edge")
equal(leveling.frame.clamped, true, "flyout clamps when neither side fits")
ProfessionsFrame:SelectBookPage(); Flush()
equal(leveling.current, nil, "overview has no stale active profession")
equal(leveling.button.point[1], "TOPRIGHT", "overview keeps a launcher for gathering guides")
for index, guide in ipairs(guides) do
    leveling:Select(index)
    equal(leveling.frame.source.text, guide.url, guide.name .. " accessible from overview")
    local related = guide.name == "Cooking" or guide.name == "Fishing"
    equal(leveling.frame.relatedSource:IsShown(), related, guide.name .. " combined route visibility")
    if related then
        leveling.frame.relatedSource:OnClick()
        equal(leveling.frame.source.text, "https://www.wow-professions.com/forever/fishing-and-cooking-leveling-guide", "combined route has a copyable URL")
        leveling.frame.sourceButton:OnClick()
        equal(leveling.frame.source.text, guide.url, "standalone source remains copyable")
    end
    equal(guide.url:find("https://www.wow-professions.com/forever/", 1, true), 1, guide.name .. " uses Forever source")
    local words = guide.name .. " " .. guide.note
    for _, section in ipairs(guide.sections) do
        equal(section[1] < section[2], true, guide.name .. " valid skill band")
        words = words .. " " .. section[3] .. " " .. section[4] .. " " .. (section[5] or "") .. " " .. (section[6] or "")
    end
    local count = 0; for _ in words:gmatch("%S+") do count = count + 1 end
    if guide.name ~= "Camping" then equal(count <= 200, true, guide.name .. " remains a concise original summary") end
    for _, recipe in ipairs(guide.estimates or {}) do
        equal(recipe[1] < recipe[2] and recipe[3] > 0 and recipe[3] % 1 == 0, true, guide.name .. " estimate uses valid band and whole crafts")
        equal(type(recipe.recipeID) == "number" and recipe.recipeID > 0 and recipe.recipeID % 1 == 0, true, guide.name .. " recipe has sourced numeric selection ID")
        for _, material in ipairs(recipe[5]) do
            equal(type(material[2]) == "string" and material[1] > 0 and material[1] % 1 == 0, true, guide.name .. " recipe has whole reagent quantities")
        end
    end
end
local function Guide(name) for _, guide in ipairs(guides) do if guide.name == name then return guide end end end
local migrated = Suite.ShoppingList:Normalize({
    Alchemy = { rank = 52, endSkill = 55 },
    Blacksmithing = { rank = 136, endSkill = 170 },
    Tailoring = { rank = 255, endSkill = 265 },
    Cooking = { rank = 250, endSkill = 275 },
})
equal(migrated.Alchemy.endSkill, 56, "a saved Alchemy section follows the revised first route")
equal(migrated.Blacksmithing.endSkill, 140, "legacy section follows its saved skill when split")
local stonePlan = Suite.ShoppingList:Normalize({ Blacksmithing = { rank = 124, endSkill = 125 } })
equal(stonePlan.Blacksmithing.endSkill, 126, "a saved Blacksmithing section follows the revised bronze route")
equal(migrated.Tailoring.endSkill, 280, "legacy tailoring plan follows extended runecloth section")
equal(migrated.Cooking.endSkill, 285, "legacy cooking plan follows extended fish section")
local hidden = Suite.db.professionLevelingHideDone
Suite.db.professionLevelingHideDone = true
local function ProjectedCount(guide, rank, name)
    local _, _, shopping = leveling:MaterialPlan(guide, rank)
    local count = 0
    for _, group in ipairs(shopping or {}) do
        for _, row in ipairs(group.rows) do
            if not row.completed then for _, item in ipairs(row) do if item[3] == name then count = count + item[1] end end end
        end
    end
    return count
end
equal(ProjectedCount(Guide("Blacksmithing"), 173, "Iron Bar"), 18, "top and step share rounded current-recipe calculation")
equal(ProjectedCount(Guide("Blacksmithing"), 220, "Mithril Bar"), 204, "top projects the current recipe within a multi-recipe band plus future uses")
equal(ProjectedCount(Guide("Blacksmithing"), 173, "Solid Grinding Stone"), 0, "planned grinding outputs cover later axes without duplicate shopping")
equal(ProjectedCount(Guide("Blacksmithing"), 180, "Solid Grinding Stone"), 6, "completed production is not assumed still in inventory")
equal(ProjectedCount(Guide("Alchemy"), 130, "Fire Oil"), 0, "two oils per craft cover future fire-power ingredients")
equal(ProjectedCount(Guide("Alchemy"), 145, "Fire Oil"), 22, "partial remaining production leaves only uncovered intermediate demand")
equal(ProjectedCount(Guide("Alchemy"), 145, "Firefin Snapper"), 10, "top keeps raw inputs required for planned intermediate production")
equal(ProjectedCount(Guide("Blacksmithing"), nil, "Iron Bar"), 240, "unknown rank retains full modeled reference")
equal(ProjectedCount(Guide("Cooking"), 280, "Raw Spotted Yellowtail"), 6, "Cooking keeps the yellowtail step through 285")
equal(ProjectedCount(Guide("Cooking"), 285, "Raw Nightfin Snapper"), 18, "Cooking finishes with Nightfin Soup")
equal(ProjectedCount(Guide("Cooking"), 285, "Refreshing Spring Water"), 18, "Nightfin Soup shopping includes its vendor reagent")
equal(ProjectedCount(Guide("Alchemy"), 250, "Stonescale Oil"), 0, "planned Stonescale Oil output covers the later elixirs")
equal(ProjectedCount(Guide("Alchemy"), 250, "Stonescale Eel"), 47, "Alchemy shops for eel while the oil step remains")
equal(ProjectedCount(Guide("Alchemy"), 265, "Stonescale Oil"), 88, "Alchemy checks stock once the oil step is complete")
equal(ProjectedCount(Guide("Tailoring"), 280, "Ironweb Spider Silk"), 116, "Tailoring shopping switches to the shoulders at 280")
equal(ProjectedCount(Guide("First Aid"), 260, "Runecloth"), 71, "both late bandages use the revised Runecloth estimate")
equal(ProjectedCount(Guide("Cooking"), 100, "Raw Bristle Whisker Catfish"), 53, "Cooking uses the revised catfish estimate")
equal(ProjectedCount(Guide("Cooking"), 150, "Tangy Clam Meat"), 28, "Cooking shopping follows the Goblin Deviled Clams step")
equal(ProjectedCount(Guide("Cooking"), 150, "Raptor Egg"), 0, "the previous omelet route is absent from shopping")
equal(ProjectedCount(Guide("Tailoring"), 120, "Blue Dye"), 10, "the Azure Silk Hood step contributes its vendor dye")
equal(ProjectedCount(Guide("Alchemy"), 235, "Goldthorn"), 19, "both new Greater Agility stretches contribute Goldthorn")
equal(ProjectedCount(Guide("Alchemy"), 235, "Blindweed"), 5, "only the shorter Greater Intellect stretch needs Blindweed")
local engineering = Guide("Engineering")
local shells = Suite.ProfessionRouteGuide(engineering, { finish = "shells" })
equal(ProjectedCount(engineering, 225, "Thorium Bar"), 177, "vendor tube fallback keeps the full Thorium budget")
equal(ProjectedCount(shells, 225, "Thorium Bar"), 111, "the shell branch saves 66 Thorium Bars")
equal(ProjectedCount(shells, 225, "Dense Blasting Powder"), 0, "planned powder supplies the later shells")
equal(ProjectedCount(shells, 285, "Dense Blasting Powder"), 15, "shells count powder in stock after production is complete")
equal(ProjectedCount(engineering, 1, "Silver Contact"), 0, "Silver Contact crafts yield enough for both bomb stretches")
equal(ProjectedCount(engineering, 1, "Gold Power Core"), 0, "Gold Power Core crafts cover both Gyrochronatom steps")
equal(ProjectedCount(engineering, 1, "Gold Bar"), 3, "engineering buys raw gold for the core step")
local blacksmithing = Guide("Blacksmithing")
equal(ProjectedCount(Suite.ProfessionRouteGuide(blacksmithing, { finish = "thorium" }), 270, "Red Power Crystal"), 108, "Thorium Leggings include crystals")
equal(ProjectedCount(Suite.ProfessionRouteGuide(blacksmithing, { finish = "radiant" }), 270, "Heart of Fire"), 128, "both Radiant pieces include Hearts of Fire")
local leatherworking = Guide("Leatherworking")
local suede = Suite.ProfessionRouteGuide(leatherworking, { rugged = "shoes", finish = "chimeric" })
equal(ProjectedCount(suede, 235, "Blue Dye"), 36, "Blue Suede Shoes use blue dye")
equal(ProjectedCount(suede, 235, "Black Dye"), 0, "the older gauntlet recipe is replaced in the selected range")
equal(ProjectedCount(suede, 235, "Chimera Leather"), 490, "independent leatherworking choices can be combined")
for _, option in ipairs(leatherworking.routes[2].options) do
    local route = Suite.ProfessionRouteGuide(leatherworking, { finish = option.key })
    local targets, missing = Suite.ShoppingList:Targets({ Leatherworking = { rank = 265, route = { finish = option.key } } })
    equal(#targets > 0 and not missing, true, option.label .. " has item IDs for every shopping ingredient")
    equal(route.routeLabel, option.label, option.label .. " resolves to its matching route")
end
equal(ProjectedCount(Suite.ProfessionRouteGuide(Guide("Tailoring"), { silk = "cloak" }), 150, "Blue Dye"), 52, "Azure Silk Cloak uses vendor blue dye")

local shop = Suite.ShoppingList
local previousEngineering = leveling.skills and leveling.skills.Engineering
if leveling.skills then leveling.skills.Engineering = nil end
local selectedPlan = shop:Normalize({ Engineering = { rank = 225, route = { finish = "shells", removed = "old" } } })
equal(selectedPlan.Engineering.route.finish, "shells", "shopping plans restore a recognized choice")
equal(selectedPlan.Engineering.route.removed, nil, "shopping plans reject unknown ranges")
local function TrackedThorium(plans)
    for _, row in ipairs(shop:Targets(plans)) do if row.id == 12359 then return row.wanted end end
end
equal(TrackedThorium(selectedPlan), 111, "saved plans use their own route")
equal(TrackedThorium(shop:Normalize({ Engineering = { rank = 225, route = { finish = "removed" } } })), 177, "invalid saved route falls back")
equal(TrackedThorium(shop:Normalize({ Engineering = { rank = 225 } })), 177, "older plans retain the vendor route")
if leveling.skills then leveling.skills.Engineering = previousEngineering end

local previousRoutes, previousSelected = leveling.routes, leveling.selected
local routeSettings = leveling:InitializeRoutes({ Leatherworking = { rugged = "shoes" } })
leveling:Select(4)
equal(leveling.frame.route:IsShown(), true, "the guide offers a route menu for Engineering")
leveling.frame.route:OnClick()
equal(Suite.Menus.rows[2].selected, true, "the alternate route menu starts on the fallback")
Suite.Menus.rows[3]:OnClick()
equal(routeSettings.Engineering.finish, "shells", "choosing shells saves the character's Engineering route")
equal(leveling:SelectedGuide().routeLabel, "Thorium Shells", "the guide uses the saved option immediately")
leveling.frame.route:OnClick()
equal(Suite.Menus.rows[3].selected, true, "the menu remembers the chosen recipe")
Suite.Menus.rows[2]:OnClick()
equal(routeSettings.Engineering, nil, "choosing the fallback clears the alternate")
equal(routeSettings.Leatherworking.rugged, "shoes", "changing Engineering leaves Leatherworking alone")
leveling.routes = previousRoutes
leveling:Select(previousSelected)
equal(ProjectedCount(Guide("Mining"), 1, "Copper Ore"), 140, "Mining tracks raw copper for the full smelting route")
equal(ProjectedCount(Guide("Mining"), 1, "Tin Ore"), 70, "Mining tracks the tin consumed by bronze")
equal(ProjectedCount(Guide("Mining"), 1, "Copper Bar"), 0, "planned copper smelting supplies the bronze step")
equal(ProjectedCount(Guide("Mining"), 1, "Tin Bar"), 0, "planned tin smelting supplies the bronze step")
equal(ProjectedCount(Guide("Mining"), 75, "Tin Bar"), 70, "completed tin output is left to recorded inventory")
equal(ProjectedCount(Guide("Mining"), 140, "Gold Ore"), 25, "gathering through 155 leaves future smelting available to track")
local _, finishedMining = leveling:MaterialPlan(Guide("Mining"), 175)
equal(next(finishedMining), nil, "Mining has no shopping requirement beyond smelting")
local savedMining = leveling.skills.Mining
for index, guide in ipairs(guides) do
    if guide.name == "Mining" then
        leveling.skills.Mining = { rank = 75, maximum = 150 }
        leveling:Select(index)
        equal(leveling.frame.trackSection:IsEnabled(), true, "a smelting section can be tracked")
        leveling.skills.Mining = { rank = 120, maximum = 150 }
        leveling:Render()
        equal(leveling.frame.trackSection:IsEnabled(), false, "the early gathering section cannot create an empty plan")
        equal(leveling.frame.trackRemaining:IsEnabled(), true, "the early gathering section can still track iron and gold")
        leveling.skills.Mining = { rank = 140, maximum = 225 }
        leveling:Render()
        equal(leveling.frame.trackSection:IsEnabled(), false, "a gathering break cannot create an empty section plan")
        equal(leveling.frame.trackRemaining:IsEnabled(), true, "a gathering break can still track later smelting")
        leveling.skills.Mining = { rank = 175, maximum = 225 }
        leveling:Render()
        equal(leveling.frame.trackRemaining:IsEnabled(), false, "tracking stops when the last smelting step is complete")
        break
    end
end
leveling.skills.Mining = savedMining
equal(ProjectedCount(Guide("Enchanting"), 225, "Dream Dust"), 104, "Artisan Enchanting has the revised Dream Dust estimate")
equal(ProjectedCount(Guide("Enchanting"), 225, "Illusion Dust"), 88, "Wizard Oil and the final rod both contribute to Illusion Dust")
equal(#leveling:StepEstimates(Guide("Blacksmithing"), Guide("Blacksmithing").sections[4], 175), 0, "finished recipe removes its step estimate")
local unknownEstimates = leveling:StepEstimates(Guide("Blacksmithing"), Guide("Blacksmithing").sections[4], {})
equal(unknownEstimates[1].crafts, 40, "restricted rank cannot enter step arithmetic")
Suite.db.professionLevelingHideDone = hidden
-- Browsing another profession cannot apply the active blacksmith's skill.
leveling.skills.Alchemy = nil -- This case exercises an unrecorded guide.
leveling:Select(1)
for _, row in ipairs(leveling.frame.materialRows) do
    if row.materialID then equal(row.done, false, "manual other-profession guide has no assumed rank") end
end
Suite.db.inventory.characters["Guide-Alt-A"].bags.items[785] = 55
leveling:Refresh()
local mageroyalNeeds = {}
for _, row in ipairs(leveling.frame.materialRows) do
    if row.materialID == 785 then mageroyalNeeds[#mageroyalNeeds + 1] = row.need.text end
end
equal(mageroyalNeeds[1], "0", "main ingredient stock satisfies main-route total")
equal(#mageroyalNeeds, 1, "projected shopping uses the chosen primary step route rather than mixing alternative routes")
leveling:Refresh(true)
equal(#guides, 14, "profession, lockpicking and camping summaries available")
leveling:Select(0); equal(leveling.selected, #guides, "previous wraps library")
leveling:Select(#guides + 1); equal(leveling.selected, 1, "next wraps library")
local size = made
leveling.frame.guideDropdown:OnClick()
local staleChoice, selectedBeforeCombat = function() leveling.guideMenu.rows[2]:OnClick() end, leveling.selected
SetCombat(true)
leveling.events:OnEvent("PLAYER_REGEN_DISABLED")
leveling.frame.guideDropdown:OnClick(); staleChoice()
equal(leveling.guideMenu:IsShown(), false, "combat closes menu and prevents reopening")
equal(leveling.selected, selectedBeforeCombat, "combat ignores retained menu selection")
local hidePreference = Suite.db.professionLevelingHideDone
local autoPreference = Suite.db.professionLevelingAutoSteps
local stockedPreference = Suite.db.professionLevelingHideStocked
leveling.frame.hideStocked:OnClick()
equal(Suite.db.professionLevelingHideStocked, stockedPreference, "combat cannot alter stocked filter")
leveling.frame.hideDone:OnClick(); leveling.frame.autoSteps:OnClick(); leveling:ToggleStep(1)
equal(Suite.db.professionLevelingHideDone, hidePreference, "combat cannot alter material filter")
equal(Suite.db.professionLevelingAutoSteps, autoPreference, "combat cannot alter folding preference")
local combatTooltipCount = #tooltipIDs
leveling:ItemTooltip(leveling.frame.materialRows[1])
equal(#tooltipIDs, combatTooltipCount, "combat does not open material tooltips")
leveling:Toggle(); leveling:Select(2); leveling:Apply(); leveling:Queue()
equal(made, size, "combat performs no UI construction")
equal(leveling.open, nil, "combat cancels open intent")
equal(Suite.pending.professionLevelingApply ~= nil, true, "combat layout defers")
SetCombat(false); Pending(); Flush()
equal(leveling.frame:IsShown(), false, "combat exit does not reopen cancelled guide")
staleChoice()
equal(leveling.selected, selectedBeforeCombat, "closed guide ignores retained menu selection")
leveling:Toggle()
leveling:Queue()
ProfessionsFrame:OnHide()
equal(leveling.timer, nil, "native hide cancels queued refresh")
equal(leveling.frame:IsShown(), false, "native hide dismisses flyout")
Flush(); leveling:Toggle()
-- Follow native skill boundaries only while the guide is open; never start a craft.
equal(Suite.db.professionLevelingAutoRecipe, false, "automatic recipe selection can be disabled")
local autoRequests, learned, canSkillUp, loading, rejects, cast = {}, true, true, false, false, nil
UnitCastingInfo = function() return cast end
UnitChannelInfo = function() return nil end
C_TradeSkillUI.GetRecipeInfo = function(id) return { recipeID = id, learned = learned, canSkillUp = canSkillUp } end
C_TradeSkillUI.IsRecipeInSkillLine = function(_, skill) return skill == 164 end
C_TradeSkillUI.IsDataSourceChanging = function() return loading end
C_TradeSkillUI.OpenRecipe = function(id)
    assert(not InCombatLockdown(), "automatic selection must stay out of combat")
    autoRequests[#autoRequests + 1] = id
    leveling:Queue() -- Native selection feeds list-update events back to us.
    if rejects then error("native request rejected") end
end
C_TradeSkillUI.CraftRecipe = function() error("automatic selection must never craft") end
Blacksmith(173); ProfessionsFrame.CraftingPage:Show(); leveling:Close(); ProfessionsFrame:OnShow(); Flush()
equal(#autoRequests, 0, "opening does not auto-select with option off")
Suite.db.professionLevelingAutoRecipe = true; leveling:Apply(); Flush()
equal(#autoRequests, 0, "enabling with guide closed preserves manual recipe choice")
equal(leveling.open, nil, "automatic selection does not open flyout")
Blacksmith(175); leveling.events:OnEvent("TRADE_SKILL_LIST_UPDATE"); Flush()
equal(#autoRequests, 0, "closed guide ignores queued recipe-range transitions")
Blacksmith(173); leveling:Refresh()
local guideContext = leveling.context
leveling:RequestRecipe(3501, leveling.current, guideContext, true, 173)
equal(#autoRequests, 0, "direct automatic request cannot bypass closed-guide guard")
leveling:Toggle()
equal(autoRequests[1], 3501, "opening guide selects current Green Iron Bracers")
equal(leveling.frame.status.text:find("173 /", 1, true) ~= nil, true, "automatic recipe selection preserves visible skill")
leveling.frame:Hide(); Blacksmith(175); leveling:AutoSelectRecipe()
equal(#autoRequests, 1, "hidden guide cannot change a manually chosen recipe")
Blacksmith(173); leveling.frame:Show()
leveling:Select(1); Blacksmith(175); leveling:AutoSelectRecipe()
equal(#autoRequests, 1, "browsing another guide cannot drive native profession selection")
Blacksmith(173); leveling:Refresh(true)
Flush(); leveling:Refresh(); Blacksmith(174); leveling:Refresh()
equal(#autoRequests, 1, "feedback and skill gains within a recipe preserve manual choices")
ProfessionsFrame.CraftingPage:CreateInternal()
Blacksmith(175); leveling:Refresh()
equal(#autoRequests, 1, "step boundary waits for manually started batch")
leveling.events:OnEvent("UPDATE_TRADESKILL_CAST_STOPPED", false); Flush()
equal(autoRequests[2], 9920, "batch completion selects next Solid Grinding Stone recipe")
Flush(); equal(#autoRequests, 2, "next-recipe feedback does not loop")
ProfessionsFrame:OnHide(); ProfessionsFrame:OnShow(); Flush()
equal(#autoRequests, 2, "reopening native profession alone preserves manual recipe")
leveling:Toggle()
equal(#autoRequests, 3, "explicitly reopening guide selects the current recipe anew")
Blacksmith(173); learned = false; leveling:Refresh()
equal(#autoRequests, 3, "automatic path never previews unlearned recipes")
equal(leveling.frame.status.text:find("173 /", 1, true) ~= nil, true, "unlearned auto recipe leaves skill visible")
learned = true; canSkillUp = false; leveling:Refresh()
equal(#autoRequests, 3, "automatic path skips grey recipes")
canSkillUp = true; loading = true; leveling:Refresh()
equal(#autoRequests, 3, "loading data cannot trigger selection")
equal(leveling.frame.status.text:find("173 /", 1, true) ~= nil, true, "background loading leaves skill visible")
loading = false; cast = "Craft"; leveling:Refresh()
equal(#autoRequests, 3, "player cast blocks automatic changes")
cast = nil; leveling:Refresh()
equal(#autoRequests, 4, "ready data can resolve pending current recipe")
Blacksmith(175); rejects = true; leveling:Refresh(); Flush(); leveling:Refresh()
equal(#autoRequests, 5, "native rejection is attempted only once per target")
rejects = false
SetCombat(true); leveling.events:OnEvent("PLAYER_REGEN_DISABLED"); Blacksmith(180)
SetCombat(false); leveling.events:OnEvent("PLAYER_REGEN_ENABLED"); Pending(); Flush()
equal(#autoRequests, 5, "combat exit cannot replay automatic selection")
ProfessionsFrame:OnHide(); ProfessionsFrame:OnShow(); Flush()
equal(#autoRequests, 5, "native reopen after combat does not resume selection with guide closed")
leveling:Toggle()
equal(#autoRequests, 6, "explicitly reopening guide after combat resumes automatic selection")
Suite.db.professionLevelingAutoRecipe = false; leveling:Refresh(); Blacksmith(173); leveling:Refresh()
equal(#autoRequests, 6, "disabling optional selection stops following skill")
-- Closing during a native data read must invalidate the final OpenRecipe call.
local automaticRecipeInfo = C_TradeSkillUI.GetRecipeInfo
local automaticRecipeReads = 0
Suite.db.professionLevelingAutoRecipe = true
C_TradeSkillUI.GetRecipeInfo = function(id)
    automaticRecipeReads = automaticRecipeReads + 1
    leveling:Close()
    return { recipeID = id, learned = true, canSkillUp = true }
end
leveling:RequestRecipe(3501, leveling.current, leveling.context, true, 173)
equal(automaticRecipeReads, 1, "close-during-read regression reaches native metadata lookup")
equal(#autoRequests, 6, "closing guide during native reads prevents final automatic selection")
C_TradeSkillUI.GetRecipeInfo = automaticRecipeInfo
Suite.db.professionLevelingAutoRecipe = false
equal(Suite.Profiles:Settings({ professionLevelingAutoRecipe = true }).professionLevelingAutoRecipe, true, "auto-selection participates in settings profiles")
C_TradeSkillUI.OpenRecipe, C_TradeSkillUI.GetRecipeInfo, C_TradeSkillUI.IsRecipeInSkillLine = nil, nil, nil
-- Every modeled profession/recipe must retain training and acquisition behavior
-- even on clients without native source strings or embedded map links.
local allLearned, professionRequests, professionPins, faction = false, 0, {}, "Alliance"
UnitFactionGroup = function() return faction end
C_TradeSkillUI.GetRecipeInfo = function(id) return { recipeID = id, learned = allLearned, canSkillUp = true } end
C_TradeSkillUI.IsRecipeInSkillLine = function(_, skill) return skill == info.professionID end
C_TradeSkillUI.IsDataSourceChanging = function() return false end
C_TradeSkillUI.GetRecipeSourceText = nil
C_TradeSkillUI.OpenRecipe = function() professionRequests = professionRequests + 1 end
C_Map.CanSetUserWaypointOnMap = function() return true end
C_Map.SetUserWaypoint = function(point) professionPins[#professionPins + 1] = point; return true end
Suite.db.professionLevelingHideDone, Suite.db.professionLevelingAutoSteps = false, false
ProfessionsFrame:Show(); ProfessionsFrame.CraftingPage:Show()
leveling.open = true; leveling.frame:Show()
local seenRecipes, professionCount = {}, 0
for guideIndex, guide in ipairs(guides) do
    if guide.estimates then
        professionCount = professionCount + 1
        info = { professionName = guide.name, professionID = 100 + guideIndex, skillLevel = 1, maxSkillLevel = 300 }
        for _, side in ipairs({ "Alliance", "Horde" }) do
            faction = side
            leveling:Refresh(true)
            equal(leveling.selected, guideIndex, "recipe warnings follow actual profession " .. guide.name)
            for _, row in ipairs(leveling.frame.stepRows) do
                if row:IsShown() and row.expanded then
                    for recipeIndex, button in ipairs(row.recipeButtons or {}) do
                        if button:IsShown() then
                            local id = button.recipeID
                            local reference = Suite.ProfessionRecipeSources[id]
                            equal(type(reference), "table", "every route recipe has acquisition data: " .. tostring(id))
                            equal(reference.profession, guide.name, "recipe source belongs to its profession")
                            seenRecipes[id] = true
                            local warning = row.trainingButtons[recipeIndex]
                            equal(warning:IsShown(), true, "every unlearned recipe displays a warning")
                            equal(warning.label.text:find("Not trained", 1, true) ~= nil, true, "every warning remains compact and explicit")
                            equal(type(warning.source), "string", "every warning has acquisition hover text without native API")
                            local before = #professionPins
                            local point = reference.neutral or reference[side]
                            warning:OnClick("LeftButton")
                            if point then
                                equal(#professionPins, before + 1, "each fixed learning location places a waypoint")
                                equal(professionPins[#professionPins].map, point.map, "each recipe uses its own source map")
                                equal(professionPins[#professionPins].x, point.x, "each recipe uses its own source X")
                                equal(professionPins[#professionPins].y, point.y, "each recipe uses its own source Y")
                                equal(warning.label.text:find(reference.kind .. ":", 1, true) ~= nil, true, "compact label distinguishes acquisition type")
                            else
                                equal(type(reference.note) == "string" and reference.note ~= "", true, "sources without coordinates still explain acquisition")
                                equal(#professionPins, before, "source without coordinates never invents a waypoint")
                            end
                            button:OnClick("LeftButton")
                            equal(professionRequests, 0, "unlearned selection is blocked across all professions")
                        end
                    end
                end
            end
        end
        equal(leveling.events.registered.NEW_RECIPE_LEARNED, true, "recipe-learning event is registered")
        equal(leveling.events.registered.TRADE_SKILL_DETAILS_UPDATE, true, "late recipe metadata updates are registered")
        allLearned = true
        leveling.frame.scroll.suiteOffset = 24
        leveling.events:OnEvent("NEW_RECIPE_LEARNED", guide.estimates[1].recipeID)
        local learningTimer = leveling.timer
        equal(type(learningTimer), "table", "learning schedules an immediate next-turn refresh")
        leveling.events:OnEvent("TRADE_SKILL_DETAILS_UPDATE")
        equal(leveling.timer, learningTimer, "learning and detail events share one refresh")
        Flush()
        equal(leveling.selected, guideIndex, "learning preserves the browsed profession")
        equal(leveling.frame.scroll.suiteOffset, 24, "learning preserves scroll while reflowing warning rows")
        for _, row in ipairs(leveling.frame.stepRows) do
            for _, warning in ipairs(row.trainingButtons or {}) do
                equal(warning:IsShown(), false, "learning recipes clears warnings across all professions")
            end
        end
        allLearned = false
    end
end
equal(professionCount, 9, "all nine recipe guides exercised for both factions")
for _, guide in ipairs(guides) do
    for _, branch in ipairs(guide.routes or {}) do
        for _, option in ipairs(branch.options) do
            for _, recipe in ipairs(option.recipes) do
                equal(type(Suite.ProfessionRecipeSources[recipe.recipeID]), "table", option.label .. " has recipe acquisition details")
                seenRecipes[recipe.recipeID] = true
            end
        end
    end
end
for id in pairs(Suite.ProfessionRecipeSources) do equal(seenRecipes[id], true, "acquisition catalog has no orphan recipe ID " .. id) end
-- Acquisition fixtures check meaningful source choices, not only table shape.
faction = "Alliance"
equal(leveling:RecipeLocation(3171, "").name, "Lilyssia Nightbreeze, Stormwind City", "Alchemy uses its own journeyman trainer")
equal(leveling:RecipeLocation(25125, "").name, "Tilli Thistlefuzz, Ironforge", "Enchanting oil directs to a formula vendor")
equal(leveling:RecipeLocation(19795, "").name, "Xizzer Fizzbolt, Winterspring", "Engineering tube directs to schematic vendor")
equal(leveling:RecipeLocation(19049, "").name, "Leonard Porter, Western Plaguelands", "Leatherworking pattern uses Alliance vendor")
equal(leveling:RecipeLocation(18417, "").name, "Qia, Winterspring", "Tailoring gloves direct to pattern vendor")
equal(leveling:RecipeLocation(7929, "").name, "Deneb Walker, Arathi Highlands", "First Aid manual uses book vendor")
equal(leveling:RecipeLocation(7751, "").name, "Catherine Leland, Stormwind City", "Cooking fish directs to recipe vendor")
equal(leveling:RecipeLocation(16647, "").name, "Derotain Mudsipper, Tanaris", "Imperial Plate directs to plan quests")
faction = "Horde"
equal(leveling:RecipeLocation(19049, "").name, "Werg Thickblade, Tirisfal Glades", "Horde uses its own pattern vendor")
equal(leveling:RecipeLocation(7929, "").name, "Balai Lok'Wein, Dustwallow Marsh", "Horde uses its own manual vendor")
faction = nil
equal(leveling:RecipeLocation(7751, ""), nil, "unknown faction cannot choose a faction vendor")
equal(leveling:RecipeLocation(19795, "").map, 1452, "neutral vendors work without faction data")
equal(leveling:RecipeLocation(9000000, "|Hworldmap:1455:5250:4150|h[New recipe source]|h").x, 0.525, "uncataloged native recipe can supply its own map link")
equal(leveling:RecipeLocation(9000000, "|Hworldmap:1455:5250:4150|h[A]|h |Hworldmap:1454:8200:2300|h[H]|h"), nil, "multiple native sources never choose an arbitrary first faction")
equal(leveling:RecipeLocation(9000000, "|Hworldmap:1455:99999:4150|h[Invalid]|h"), nil, "malformed source coordinates are rejected")
faction = "Horde"
equal(leveling:RecipeLocation(9920, "|Hworldmap:1455:5250:4150|h[A]|h |Hworldmap:1454:8200:2300|h[H]|h").map, 1454, "catalog picks current faction when native source lists multiple factions")
assert(loadfile("tests/profession_trainer_spec.lua"))(Suite, equal, function(name, rank, maximum)
    info = { professionName = name, professionID = 197, skillLevel = rank or 30, maxSkillLevel = maximum or 75 }
    allLearned = false
end, Flush)
C_TradeSkillUI.OpenRecipe, C_TradeSkillUI.GetRecipeInfo, C_TradeSkillUI.IsRecipeInSkillLine = nil, nil, nil
C_TradeSkillUI.GetRecipeSourceText, C_TradeSkillUI.IsDataSourceChanging = nil, nil
-- Independent section minimization and character-owned profession snapshots.
Suite.db.professionLevelingAutoRecipe = false
Suite.db.professionLevelingAutoSteps = true
Blacksmith(173); leveling.open = true; leveling:Refresh(true)
local characterSkills = leveling:InitializeCharacter({ Blacksmithing = { rank = 173, maximum = 225 },
    Alchemy = { rank = {}, maximum = 75 }, Fishing = { rank = 80, maximum = 75 } })
equal(characterSkills.Alchemy, nil, "restricted saved skills are discarded")
equal(characterSkills.Fishing, nil, "invalid saved skills are discarded")
leveling:Refresh(true)
leveling.frame.materialsHeader:OnClick()
equal(Suite.db.professionLevelingMaterialsCollapsed, true, "materials minimize preference saved")
for _, row in ipairs(leveling.frame.materialRows) do equal(row:IsShown(), false, "minimized materials hide rows") end
equal(leveling.frame.text:IsShown(), true, "materials collapse keeps leveling visible")
leveling.frame.stepsHeader:OnClick()
equal(Suite.db.professionLevelingStepsCollapsed, true, "steps independently minimize")
equal(leveling.frame.text:IsShown(), false, "steps collapse hides summary")
for _, row in ipairs(leveling.frame.stepRows) do
    equal(row:IsShown(), false, "minimized steps hide rows")
    for _, button in ipairs(row.recipeButtons or {}) do equal(button.recipeID, nil, "minimized recipes clear click bindings") end
end
leveling.frame.materialsHeader:OnClick()
equal(leveling.frame.text:IsShown(), false, "restoring materials leaves steps minimized")
equal(Material(3575) ~= nil, true, "restoring materials restores current inputs")
leveling.frame.stepsHeader:OnClick()
equal(leveling.frame.text:IsShown(), true, "steps independently restore")
GetProfessions = function() return 1, nil, 3 end
GetProfessionInfo = function(id)
    if id == 1 then return "Blacksmithing", nil, 174, 225, 1, 0, 164 end
    return "Alchemy", nil, 50, 75, 1, 0, 171
end
C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(id)
    return { profession = id == 164 and 1 or 3 }
end
leveling:CaptureSkills()
equal(characterSkills.Blacksmithing.rank, 174, "roster captures other known skills without opening books")
equal(characterSkills.Alchemy.rank, 50, "roster preserves entries after nil slots")
GetProfessions, GetProfessionInfo = nil, nil
info = { profession = 3, professionID = 171, professionName = "Alchemy", skillLevel = 50, maxSkillLevel = 75 }
leveling:Refresh(true)
leveling:Select(2) -- Blacksmithing while Alchemy remains open.
equal(leveling.frame.status.text, "Saved skill: 174 / 225 · last recorded", "browsed guide discloses its own saved rank")
equal(Material(3575).quantity.text, "12 x", "browsed materials use saved blacksmith rank")
equal(leveling.frame.stepRows[4].heading.text:find("Current range", 1, true) ~= nil, true, "browsed step follows saved skill")
equal(leveling.current, 1, "browsing snapshot never changes the native profession")
local reloaded = leveling:InitializeCharacter(characterSkills)
equal(reloaded.Blacksmithing.rank, 174, "snapshot survives character normalization on reload")
leveling:RememberSkill(2, {}, 225)
equal(reloaded.Blacksmithing.rank, 174, "unreadable refresh preserves last readable snapshot")
C_TradeSkillUI.IsTradeSkillLinked = function() return true end
Blacksmith(200); leveling:Refresh(true)
equal(reloaded.Blacksmithing.rank, 174, "linked book cannot overwrite personal snapshot")
C_TradeSkillUI.IsTradeSkillLinked = nil
Blacksmith(175); leveling:Refresh()
equal(reloaded.Blacksmithing.rank, 175, "own live book refreshes snapshot after skill gains")
equal(Suite.Profiles:Settings(Suite.db).professionSkills, nil, "profession snapshots stay outside account settings profiles")
Suite.db.professionLevelingAutoSteps = true
Suite.db.professionLeveling = false
leveling:Apply()
equal(leveling.button:IsShown(), false, "disable removes launcher")
equal(leveling.frame:IsShown(), false, "disable closes companion")
equal(leveling.events.registered.NEW_RECIPE_LEARNED, nil, "disable removes recipe-learning listener")
equal(leveling.events.registered.TRADE_SKILL_DETAILS_UPDATE, nil, "disable removes recipe-detail listener")
local disabled = made
ProfessionsFrame:OnShow(); Flush()
equal(made, disabled, "retained native hooks inert when off")
Suite.db.professionLeveling = {}; leveling:Apply()
equal(leveling:Enabled(), false, "restricted setting stays off")
Suite.db.professionLeveling = true
ProfessionsFrame.forbidden = true
leveling:Discover()
equal(made, disabled, "forbidden owner never modified")
ProfessionsFrame.forbidden = false
equal(Suite.Profiles:Settings(Suite.db).professionLeveling, true, "guide switch included in ordinary settings profiles")
equal(Suite.Profiles:Settings(Suite.db).professionLevelingHideDone, false, "material filter participates in settings profiles")
equal(Suite.Profiles:Settings(Suite.db).professionLevelingAutoSteps, true, "automatic folding participates in settings profiles")
equal(Suite.Profiles:Settings(Suite.db).professionLevelingHideStocked, false, "stocked filter participates in settings profiles")
local found = Suite.SettingsCatalog:Search("blacksmithing")
equal(#found > 0, true, "profession guides discoverable through settings search")
assert(loadfile("tests/profession_material_math_spec.lua"))(Suite, equal)
leveling:Cancel()
while Suite.GUI.scrollWidgets and #Suite.GUI.scrollWidgets > scrollCount do table.remove(Suite.GUI.scrollWidgets) end
for key in pairs(leveling) do leveling[key] = nil end
for key, value in pairs(state) do leveling[key] = value end
for _, name in ipairs(globals) do _G[name] = saved[name] end
Suite.db, Suite.pending = db, pending
SetCombat(false)
