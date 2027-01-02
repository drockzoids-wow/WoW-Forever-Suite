local addonName, Suite = ...
Suite.name = addonName
Suite.version = "1.0.48"
Suite.modules = {}
Suite.pending = {}
Suite.alwaysEnabled = { macroUpdates = true, inventorySearch = true, itemInventory = true, offlineBank = true, bagMoney = true }
Suite.defaults = {
    schema = 1,
    updateNotifications = false,
    borderColorMode = "default", customBorderColor = { r = 0.41, g = 0.84, b = 0.75 },
    setupGuide = { version = 2, seen = false, completed = false },
    squareMinimap = false, minimapStats = false,
    revealWorldMap = false, mapRevealOpacity = 0.6, mapExploreOutlines = false,
    transportTimers = false, cityBoatTimers = false, transportTimerPosition = {}, transportDockRanges = {},
    minimapButton = true, minimapButtonAngle = 225,
    minimapDrawer = false, drawerPins = {}, minimapDrawerAngle = 225, minimapDrawerMoved = false,
    showFPS = true, showLatency = true, showCoordinates = true, showClock = true,
    bankColumns = 8, combinedBagColumns = 10,
    windowTools = false, guiPosition = {}, newsSeenVersion = "", homeFavorites = {}, homeWidgets = {}, settingsScale = 100, settingsDensity = "standard", navigationPreview = false, bankDepositReagents = false,
    fullButtonRange = false, actionBarSkin = false, hideMacroNames = false, autoRankBuffs = false, upgradeBuffSlots = false, autoRankHeals = false, classHealthBars = false, targetThreat = false,
    customNameplates = false, nameplateDebuffs = "all", nameplateCastHeight = 12,
    combatIndicator = false, combatIndicatorPersistent = false, combatIndicatorLocked = false, combatIndicatorPosition = {},
    procAlerts = false, procAlertPosition = {}, procAlertIconSize = 42,
    statusBarSkin = false, maxLevelHonorBar = false, bagBarSkin = false, microBarSkin = false, playerBuffBorders = false,
    progressBarValues = false, progressBarCustomSize = false, progressBarWidth = 600, progressBarHeight = 14, progressBarSegments = false,
    progressBarSegmentPercent = 10,
    shortKeybinds = false, keybindFontStyle = false, keybindFont = "default", keybindSize = 12,
    keybindOutline = "default", keybindBold = false,
    autoRepair = false, repairSource = "personal", autoSellJunk = false, junkMode = "slow", autoVendor = false, vendorKnownItems = false,
    autoQuestPickup = false, autoQuestTurnIn = false, autoGossip = false, questTrackerRemember = false,
    quickLoot = false, sortBagsOnOpen = false, reverseCombinedBags = false, reverseBagSlots = false, autoOpenContainers = false, questTrackerSkin = false, questItemButton = false, questItemPosition = {},
    modifierDisenchant = false, modifierComprehendScroll = false, disenchantModifier = "alt", autoReplaceEnchant = false, professionLeveling = false, castbars = {}, zoneReputation = false,
    targetCraftingCasts = false, focusCraftingCasts = false,
    professionLevelingHideDone = true, professionLevelingAutoSteps = true, professionLevelingViewVersion = 1,
    professionLevelingAutoRecipe = true, professionLevelingAutoRecipeVersion = 1,
    professionLevelingHideStocked = true,
    professionLevelingMaterialsCollapsed = false, professionLevelingStepsCollapsed = false,
    professionLevelingCurrentFirst = false,
    bagSpaceAlert = false, bagSpaceBlacklist = {}, bagSpacePosition = {},
    itemKeepRulesEnabled = false, itemKeepRules = {}, professionUsage = false,
    mailHelper = false, mailRememberRecipient = false, mailExpiry = false, supplyChecklist = false, professionShopping = false, merchantRestock = false, merchantBulkBuy = false,
    mailContacts = { schema = 2, entries = {}, removed = {} }, coordinateTellHistory = {},
    autoThanks = false,
    chatHistory = false, chatStyle = false, chatFontSize = 14, chatOpacity = 0.5, audioSync = false, chatShortcuts = false,
    itemLevels = true, itemTooltipLevels = true, characterItemLevel = true, equipmentSetToggle = false,
    equipmentIconSearch = false,
    characterDashboard = false, altProfessionCooldowns = false,
    moonclothIcon = false, moonclothPosition = {}, moonclothReminder = 0,
    arcaniteIcon = false, arcanitePosition = {}, arcaniteReminder = 0,
    inventoryDetail = "full",
    inventory = { schema = 1, characters = {}, accountBanks = {} },
    inventoryBrowser = { schema = 1, favorites = {} },
    playerItemLevel = false, classNames = false, unitLevelColors = false,
    macroOwnership = {},
    campingBar = false, campingPose = "sit", campingPosition = {},
    sleepingBagWarnings = false, sleepingBagPosition = {},
    levelingBar = false, levelingStopAt60 = false, trainingPlanner = false, trainingAuto = true, trainingLevelUp = true, trainingSpellbook = true,
    talentPlanner = false, talentPlannerRules = false, talentPlannerFullBuild = false, talentBuilds = { schema = 1, classes = {} },
    missingBuffExpiry = false, missingBuffCombat = false, missingBuffWeapons = false, missingBuffWarning = 60, missingBuffCustom = {},
    missingBuffScale = 1, missingBuffIconSize = 34, missingBuffRested = true, missingBuffSmart = true,
    missingBuffCampfire = false,
    missingBuffs = false, missingBuffSelf = true, missingBuffOutgoing = true, missingBuffIncoming = true, missingBuffClass = true,
    missingBuffPosition = {}, missingBuffChoices = {},
    damageMeters = false, meterSnap = true, meterGap = 4, meterLocked = false,
    meterWindows = {}, meterDock = { anchor = 1, side = "RIGHT" },
}

function Suite.IsReadable(value)
    if issecretvalue and issecretvalue(value) then return false end
    if canaccessvalue and not canaccessvalue(value) then return false end
    return true
end

function Suite.Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, child in pairs(value) do result[key] = Suite.Copy(child) end
    return result
end

function Suite.LiveBankReady()
    -- Camelot's native OnShow grants the free first character-bank tab.
    -- Do not attach to its live UI while that protected path is still needed.
    if not Suite.IsReadable(BankFrame) then return false end
    if not BankFrame then return true end
    local first = BankFrame.PurchaseFirstSlot
    if not Suite.IsReadable(first) then return false end
    if type(first) ~= "function" then return true end
    local bankType = Enum and Enum.BankType and Enum.BankType.Character
    local countTabs = C_Bank and C_Bank.FetchNumPurchasedBankTabs
    if not Suite.IsReadable(bankType) or type(bankType) ~= "number" or type(countTabs) ~= "function" then return false end
    local ok, count = pcall(countTabs, bankType)
    return ok and Suite.IsReadable(count) and type(count) == "number" and count >= 1 and count % 1 == 0
end

-- Preserve a missing value for partial character overrides so they still inherit.
function Suite.TransportTimerSetting(source)
    if Suite.IsReadable(source.transportTimers) and type(source.transportTimers) == "boolean" then
        return source.transportTimers
    end
    local enabled
    for _, key in ipairs({ "boatTimer", "zeppelinTimer", "tramTimer", "flightTimer" }) do
        local value = source[key]
        if Suite.IsReadable(value) and type(value) == "boolean" then enabled = enabled or value end
    end
    return enabled
end

function Suite.InitializeDB(saved)
    local db = Suite.IsReadable(saved) and type(saved) == "table" and saved or {}
    db.transportTimers = Suite.TransportTimerSetting(db)
    db.boatTimer, db.zeppelinTimer, db.tramTimer, db.flightTimer = nil, nil, nil, nil
    -- Adopt automatic selection once for existing settings; later opt-outs persist.
    if not Suite.IsReadable(db.professionLevelingAutoRecipeVersion) or db.professionLevelingAutoRecipeVersion ~= 1 then
        db.professionLevelingAutoRecipe, db.professionLevelingAutoRecipeVersion = true, 1
    end
    -- One-time adoption of the user's requested Hide Done default. Later choices persist.
    if not Suite.IsReadable(db.professionLevelingViewVersion) or db.professionLevelingViewVersion ~= 1 then
        db.professionLevelingHideDone, db.professionLevelingViewVersion = true, 1
    end
    if not Suite.IsReadable(db.reverseBagSlots) or type(db.reverseBagSlots) ~= "boolean" then
        -- The user's clarified goal is slot display within each bag, rather than bag cleanup priority.
        db.reverseBagSlots = Suite.IsReadable(db.reverseBagSort) and db.reverseBagSort == true or false
    end
    db.reverseBagSort = nil
    -- Retire removed Suite gear-comparison settings, including old enabled profiles.
    db.upgradeHints, db.scorePreset, db.upgradePreference = nil, nil, nil
    if not Suite.IsReadable(db.minimapDrawerMoved) or type(db.minimapDrawerMoved) ~= "boolean" then
        local angle = db.minimapDrawerAngle
        -- Older releases did not distinguish their default angle from a dragged position.
        db.minimapDrawerMoved = Suite.IsReadable(angle) and type(angle) == "number"
            and angle == angle and math.abs(angle) < math.huge and angle ~= 315 or false
        if not db.minimapDrawerMoved then db.minimapDrawerAngle = 225 end
    end
    for key, value in pairs(Suite.defaults) do
        if not Suite.IsReadable(db[key]) or type(db[key]) ~= type(value) then db[key] = Suite.Copy(value) end
    end
    for key in pairs(Suite.alwaysEnabled) do db[key] = true end
    -- Retire saved fields from the removed quest map, catalog and nameplate modules.
    db.questLocations, db.questNameplates, db.questRecordLocations = nil, nil, nil
    db.questLocationHidden, db.questKnowledge = nil, nil
    Suite.Theme:Initialize(db)
    db.inventoryBrowser = Suite.CharacterBrowser:InitializeOptions(db.inventoryBrowser)
    db.coordinateTellHistory = Suite.Minimap:CoordinateRecipients(db.coordinateTellHistory)
    db.chatFontSize, db.chatOpacity = Suite.Chat:Options(db)
    db.keybindFont, db.keybindSize, db.keybindOutline, db.keybindBold = Suite.Keybinds:Options(db)
    for _, key in ipairs({ "bankColumns", "combinedBagColumns" }) do
        local columns = db[key]
        if columns < 8 or columns > 20 or columns % 1 ~= 0 then db[key] = Suite.defaults[key] end
    end
    db.procAlertIconSize = Suite.ProcAlerts:IconSize(db)
    db.progressBarWidth, db.progressBarHeight = Suite.HUDSkin:Options(db)
    db.progressBarSegmentPercent = Suite.HUDSkin:SegmentPercent(db)
    -- Retain the native text preference across reloads until Always show values releases it.
    local nativeText = db.progressBarTextRestore
    if not Suite.IsReadable(nativeText) or type(nativeText) ~= "string" or (nativeText ~= "0" and nativeText ~= "1") then
        db.progressBarTextRestore = nil
    end
    local nativeSort = db.bagSortDirectionRestore
    if not Suite.IsReadable(nativeSort) or type(nativeSort) ~= "boolean" then db.bagSortDirectionRestore = nil end
    db.mapRevealOpacity = Suite.WorldMap:Opacity(db)
    db.setupGuide = Suite.Setup:InitializeState(db.setupGuide)
    db.missingBuffChoices = Suite.MissingBuffs:InitializeChoices(db.missingBuffChoices, db.missingBuffCustom)
    db.bagSpaceBlacklist = Suite.BagSpace:InitializeBlacklist(db.bagSpaceBlacklist)
    db.itemKeepRules = Suite.ItemRules:Normalize(db.itemKeepRules)
    db.bagSpacePosition = Suite.BagSpace:InitializePosition(db.bagSpacePosition)
    db.questItemPosition = Suite.BagSpace:InitializePosition(db.questItemPosition)
    db.combatIndicatorPosition = Suite.CombatIndicator:InitializePosition(db.combatIndicatorPosition)
    if db.missingBuffWarning ~= 30 and db.missingBuffWarning ~= 60 and db.missingBuffWarning ~= 120 then db.missingBuffWarning = 60 end
    db.missingBuffScale, db.missingBuffIconSize = Suite.MissingBuffs:DisplayOptions(db)
    db.missingBuffCustom = Suite.BuffReminders:Custom(db.missingBuffCustom)
    return db
end

function Suite.Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cff68d5bfForever Suite|r  " .. message)
end

function Suite.AfterCombat(key, callback)
    if InCombatLockdown() then
        if Suite.CountActivity then Suite.CountActivity("workDeferred") end
        if Suite.CountDeferred then Suite.CountDeferred(key, Suite.pending[key] and "replace" or "queue") end
        Suite.pending[key] = callback
        return false
    end
    Suite.pending[key] = nil
    callback()
    return true
end

-- A failed optional module must not discard unrelated work. Keep only the
-- operation in diagnostics and forward the error to the client's Lua handler.
local function RunOperation(label, callback, ...)
    local ok, problem = pcall(callback, ...)
    if ok then return end
    if type(label) == "table" then
        local module = label
        label = "deferred update"
        for key, value in pairs(Suite) do
            if type(key) == "string" and Suite.IsReadable(value) and rawequal(value, module) then label = key; break end
        end
    end
    if type(label) ~= "string" then label = "deferred update" end
    Suite.lastFailedOperation = label
    local message = "Forever Suite (" .. label .. "): " ..
        (Suite.IsReadable(problem) and type(problem) == "string" and problem or "Lua error")
    if type(geterrorhandler) == "function" then
        local found, handler = pcall(geterrorhandler)
        if found and type(handler) == "function" and pcall(handler, message) then return end
    end
    pcall(Suite.Print, message)
end

-- Batched widget updates retain the same per-operation error isolation.
Suite.RunOperation = RunOperation

local function Release(key, callback)
    if Suite.CountActivity then Suite.CountActivity("workReleased") end
    if Suite.CountDeferred then Suite.CountDeferred(key, "run") end
    if Suite.ProfileRelease then return Suite.ProfileRelease(RunOperation, key, callback) end
    RunOperation(key, callback)
end

-- Keep cancellation and replacement on the original pending keys. Never
-- delay secure controls, inventory actions or explicit requests to open UI.
local later = { "trainingLevelUp", "borderTheme", "hudSkin", "actionBarSkin", "questTrackerSkin",
    "worldMap", "worldMapOutlineButton", "zoneReputation", "trainingIcons", "listIcons", "itemLabels" }
local function ScheduleNext()
    if InCombatLockdown() then return end
    -- A new combat exit replaces the pending table and starts its own chain.
    local queue = Suite.pending
    for _, key in ipairs(later) do
        if Suite.pending[key] then
            C_Timer.After(0.02, function()
                if queue ~= Suite.pending or InCombatLockdown() then return end
                local callback = Suite.pending[key]
                if callback then
                    Suite.pending[key] = nil
                    if Suite.CountActivity then Suite.CountActivity("workStaggered") end
                    Release(key, callback)
                end
                ScheduleNext()
            end)
            return
        end
    end
end

function Suite.Apply()
    if not Suite.db then return end
    for _, module in ipairs(Suite.modules) do RunOperation(module, module.Apply, module) end
end

function Suite.Set(key, value)
    if Suite.alwaysEnabled[key] then return end
    Suite.db[key] = value
    Suite.Apply()
end

function Suite.Status()
    Suite.Diagnostics:PrintStatus()
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event, name, second)
    if event == "ADDON_LOADED" and name == addonName then
        Suite.loadedSavedVariables = type(WoWForeverSuiteDB) == "table"
        WoWForeverSuiteDB = Suite.InitializeDB(WoWForeverSuiteDB)
        Suite.db = WoWForeverSuiteDB
        local character = Suite.IsReadable(WoWForeverSuiteCharDB) and type(WoWForeverSuiteCharDB) == "table" and WoWForeverSuiteCharDB or {}
        local windowPositions = Suite.Windows:InitializeCharacter(character.windowPositions, Suite.db, character.suiteProfile)
        local leveling = Suite.Leveling:InitializeCharacter(character.leveling)
        local training = Suite.Training:InitializeCharacter(character.training)
        local supplies = Suite.SupplyChecklist:InitializeCharacter(character.supplies)
        local itemReserves = Suite.ItemRules:InitializeCharacter(character.itemReserves)
        local chatHistory = Suite.ChatHistory:InitializeCharacter(character.chatHistory)
        local talentGuide = Suite.TalentPlanner:InitializeGuide(character.talentGuide)
        WoWForeverSuiteCharDB = Suite.Macros:Initialize(character)
        Suite.FlightTimer:Restore(character.activeFlight)
        if Suite.IsReadable(character.contactsTipSeen) and type(character.contactsTipSeen) == "boolean" then
            WoWForeverSuiteCharDB.contactsTipSeen = character.contactsTipSeen
        end
        WoWForeverSuiteCharDB.leveling = leveling
        WoWForeverSuiteCharDB.training = training
        WoWForeverSuiteCharDB.supplies = supplies
        WoWForeverSuiteCharDB.itemReserves = itemReserves
        WoWForeverSuiteCharDB.vendorMarks = Suite.Vendor:LoadMarks(character.vendorMarks)
        WoWForeverSuiteCharDB.chatHistory = chatHistory
        WoWForeverSuiteCharDB.talentGuide = talentGuide
        WoWForeverSuiteCharDB.windowPositions = windowPositions
        WoWForeverSuiteCharDB.professionSkills = Suite.ProfessionLeveling:InitializeCharacter(character.professionSkills)
        WoWForeverSuiteCharDB.professionRoutes = Suite.ProfessionLeveling:InitializeRoutes(character.professionRoutes)
        local trackerCollapsed = character.questTrackerCollapsed
        if Suite.IsReadable(trackerCollapsed) and type(trackerCollapsed) == "boolean" then
            WoWForeverSuiteCharDB.questTrackerCollapsed = trackerCollapsed
        end
        WoWForeverSuiteCharDB.suiteProfile = Suite.Profiles:Initialize(Suite.db, character.suiteProfile)
        Suite.InitializeDB(Suite.db)
    elseif event == "PLAYER_LOGIN" then
        Suite.Profiles:RegisterCharacter()
        Suite.GUI:RegisterSettings()
        Suite.Apply()
        Suite.Macros:CheckAtLogin()
    elseif event == "ADDON_LOADED" and Suite.db then
        Suite.GUI:RegisterSettings()
        if name == "Blizzard_WorldMap" then Suite.WorldMap:Apply() end
    elseif event == "PLAYER_ENTERING_WORLD" then
        if Suite.CountActivity then
            Suite.CountActivity("worldEntryStart")
            Suite.CountActivity(Suite.IsReadable(name) and name == true and "worldLogin"
                or Suite.IsReadable(second) and second == true and "worldReload" or "worldTransition")
        end
        Suite.Inventory:MarkWorldEntry()
        Suite.Leveling:OnWorld(name, second)
        Suite.Setup:OnLogin()
        Suite.Mail:PromptContactRuleset()
    elseif event == "PLAYER_LOGOUT" then
        Suite.Profiles:SaveActive()
        Suite.Leveling:SaveSession()
    elseif event == "PLAYER_REGEN_ENABLED" then
        local pending = Suite.pending
        Suite.pending = {}
        if C_Timer and type(C_Timer.After) == "function" then
            for _, key in ipairs(later) do
                Suite.pending[key], pending[key] = pending[key], nil
            end
            ScheduleNext()
        end
        for key, callback in pairs(pending) do Release(key, callback) end
        if Suite.GUI.page == "setup" then Suite.GUI:RefreshSetup() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if Suite.GUI.page == "setup" then Suite.GUI:RefreshSetup() end
    end
end)

SLASH_WOWFOREVERSUITE1 = "/wfs"
SLASH_WOWFOREVERSUITE2 = "/foreversuite"
local commandPages = {
    appearance = "appearance", colors = "appearance",
    profiles = "profiles", profile = "profiles", characters = "characters", dashboard = "characters", gear = "items", items = "items",
    bags = "bags", macros = "macros", camping = "camping", campfire = "camping",
    actionbars = "actionbars", unitframes = "unitframes", combat = "combat", vendor = "vendor", buffs = "buffs", missingbuffs = "buffs",
    bars = "bars", map = "worldmap", worldmap = "worldmap",
    quests = "quests", gossip = "quests", loot = "quests", mail = "mail", chat = "chat", audio = "audio",
    leveling = "leveling", xp = "leveling", shortcuts = "shortcuts", supplies = "supplies", whatsnew = "whatsnew", news = "whatsnew",
}
SlashCmdList.WOWFOREVERSUITE = function(message)
    local command = message:match("^%s*(%S*)"):lower()
    if command == "status" then Suite.Status()
    elseif command == "dock" then Suite.BoatTimer:SetRange(message:match("^%s*%S+%s*(.-)%s*$"):lower())
    elseif command == "support" or command == "diagnostics" then Suite.Diagnostics:Open()
    elseif command == "commands" then Suite.Shortcuts:Help()
    elseif Suite.Shortcuts:Handle(command) then return
    elseif command == "copychat" or command == "chatcopy" then
        Suite.ChatCopy:Open(SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME)
    elseif command == "buffstatus" then Suite.CombatBuffs:Status()
    elseif command == "procstatus" then Suite.ProcAlerts:Status()
    elseif command == "talentstatus" then
        local spellID = message:match("^%s*%S+%s+(%d+)%s*$")
        if spellID then Suite.TalentPlanner:Status(tonumber(spellID))
        elseif message:match("^%s*%S+%s*$") then Suite.TalentPlanner:Status()
        else Suite.Print("Usage: /wfs talentstatus [spellID]") end
    elseif command == "containerstatus" then
        local itemID = message:match("^%s*%S+%s+(%d+)%s*$")
        if itemID then Suite.AutoOpen:Status(tonumber(itemID))
        elseif message:match("^%s*%S+%s*$") then Suite.AutoOpen:Status()
        else Suite.Print("Usage: /wfs containerstatus [itemID]") end
    elseif command == "setup" then Suite.Setup:Open()
    elseif command == "windows" then Suite.Windows:Status()
    elseif command == "resetwindows" then Suite.Windows:ResetAll()
    elseif command == "training" or command == "trainer" then Suite.Training:Open()
    elseif command == "talents" or command == "builds" then Suite.TalentPlanner:Open()
    elseif command == "inventory" then Suite.CharacterBrowser:Open()
    elseif command == "bank" then Suite.OfflineBank:Toggle()
    elseif command == "bankstatus" then Suite.OfflineBank:Status()
    elseif command == "contacts" or command == "addressbook" then Suite.Mail:OpenBook()
    elseif command == "checklist" then Suite.SupplyChecklist:Open()
    elseif command == "shopping" then Suite.ShoppingList:Open()
    elseif command == "restock" then Suite.MerchantRestock:Open()
    elseif command == "keep" or command == "itemrules" then Suite.ItemRules:Open()
    elseif command == "enabled" or command == "features" then Suite.FeatureReview:Open("enabled")
    elseif command == "overlap" or command == "overlaps" then Suite.FeatureReview:Open("overlaps")
    elseif command == "maildeadlines" then Suite.MailExpiry:Open()
    elseif command == "wishlist" then Suite.Training.wishlistOnly = true; Suite.Training:SelectView("class"); Suite.Training:Open()
    elseif command == "macrostatus" then Suite.Macros:Status()
    elseif command == "randommount" then Suite.Macros:RandomMount()
    elseif command == "meters" or command == "damage" then Suite.GUI:OpenMeters()
    elseif commandPages[command] then Suite.GUI:OpenPage(commandPages[command])
    else Suite.GUI:Toggle() end
end
