local _, Suite = ...
local Catalog = { groups = {
    { key = "overview", label = "Home", description = "Browse a section or open a tool. Each feature remains optional.", pages = { { "overview", "Home" } } },
    { key = "inventory", label = "Bags & Gear", description = "Bags, bank, item levels and tooltip information.", pages = { { "bags", "Bags & Bank" }, { "items", "Item Levels" }, { "tooltips", "Tooltips" }, { "professions", "Professions" } } },
    { key = "combat", label = "Combat", description = "Buff reminders, damage meters, action buttons and unit frames.", pages = { { "buffs", "Buff Reminders" }, { "meters", "Damage Meters" }, { "actionbars", "Action Bars" }, { "castbars", "Castbars" }, { "unitframes", "Unit Frames" }, { "combat", "Combat Indicator" } } },
    { key = "layout", label = "Maps & Interface", description = "Maps, window movement, progress bars, chat and sound.", pages = { { "minimap", "Minimap" }, { "worldmap", "World Map" }, { "windows", "Window Movement" }, { "bars", "Progress Bars & UI Buttons" }, { "chat", "Chat" }, { "audio", "Audio" } } },
    { key = "journey", label = "Quests & Leveling", description = "Quests, looting, the leveling tracker and camping.", pages = { { "quests", "Quests, Loot & Tracker" }, { "leveling", "Leveling Tracker" }, { "camping", "Camping" } } },
    { key = "everyday", label = "Vendors & Mail", description = "Repairs, junk selling, shops and mail recipients.", pages = { { "vendor", "Vendor" }, { "mail", "Mail" } } },
    { key = "tools", label = "Tools", description = "Characters and inventory, training costs, supplies, talent builds, macros and chat shortcuts.", pages = { { "characters", "Characters & Inventory" }, { "training", "Training Planner" }, { "supplies", "Supply Checklist" }, { "talents", "Talent Builds" }, { "macros", "Macro Builder" }, { "shortcuts", "Chat Shortcuts" } } },
    { key = "whatsnew", label = "What's New", direct = true, pages = { { "whatsnew", "What's New" } } },
    { key = "suite", label = "Suite Settings", utility = true, description = "Appearance, settings profiles, support and guided setup.", pages = { { "appearance", "Appearance" }, { "profiles", "Profiles" }, { "support", "Support" }, { "setup", "Setup Guide" } } },
} }
Suite.SettingsCatalog = Catalog
Catalog.previewGroups = {
    { key = "overview", label = "Home", pages = { { "overview", "Home" } } },
    { key = "inventory", label = "Characters & Items", pages = {
        { "characters", "Inventory", "inventory" }, { "characters", "Characters", "characters" },
        { "bags", "Bags & Bank" }, { "items", "Item Levels" }, { "tooltips", "Tooltips" },
    } },
    { key = "supplies", label = "Supplies", pages = {
        { "restock", "Restock" }, { "shopping", "Shopping List" }, { "supplies", "Supply Checklist" }, { "vendor", "Vendors" },
    } },
    { key = "mail", label = "Mail", pages = { { "mail", "Contacts" }, { "deadlines", "Mail Deadlines" } } },
    { key = "professions", label = "Professions & Training", pages = {
        { "professions", "Profession Guides" }, { "training", "Training Planner" },
    } },
    { key = "combat", label = "Combat", pages = {
        { "buffs", "Buff Reminders" }, { "meters", "Damage Meters" }, { "actionbars", "Action Bars" },
        { "castbars", "Castbars" }, { "unitframes", "Unit Frames" }, { "combat", "Combat Indicator" }, { "macros", "Macro Builder" },
    } },
    { key = "journey", label = "Questing & Leveling", pages = {
        { "quests", "Quests & Loot" }, { "leveling", "Leveling Tracker" }, { "talents", "Talent Builds" }, { "camping", "Camping" },
    } },
    { key = "layout", label = "Maps & Interface", pages = {
        { "minimap", "Minimap" }, { "worldmap", "World Map" }, { "windows", "Window Movement" },
        { "bars", "Progress Bars" }, { "chat", "Chat" }, { "audio", "Audio" }, { "shortcuts", "Shortcuts" },
    } },
    { key = "whatsnew", label = "What's New", direct = true, pages = { { "whatsnew", "What's New" } } },
    { key = "suite", label = "Suite Settings", pages = {
        { "profiles", "Profiles" }, { "appearance", "Appearance" },
        { "support", "Support" }, { "setup", "Setup Guide" },
    } },
}
Catalog.previewHome = {
    { "characters", "Search Inventory", "Find an item across recorded bags and banks.", view = "inventory" },
    { "restock", "Open Restock", "Edit targets or review offers from the current vendor.", action = "restockOpen" },
    { "shopping", "Open Shopping List", "See the materials needed for your tracked plans.", action = "shoppingOpen" },
    { "mail", "Open Contacts", "Find an alt or guild member and manage groups.", action = "mailBook" },
}
Catalog.previewFallback = { restock = "supplies", shopping = "supplies", deadlines = "mail" }
Catalog.sections = {
    combat = { [1] = "Combat Indicator", [4] = "Position & Preview" },
    overview = { [1] = "Maps & Layout", [4] = "Gear Details" },
    minimap = { [1] = "Launcher & Addon Buttons", [3] = "Map Appearance", [4] = "Stats & Information" },
    windows = { [1] = "Window Layout" },
    bags = { [1] = "Bag Tools", [3] = "Recorded Inventory", [4] = "Bank Snapshots", [7] = "Low Bag Space", [9] = "Container Opening", [10] = "Bag Order", [12] = "Bank Deposits" },
    items = { [1] = "Item Levels", [4] = "Equipment Manager" },
    tooltips = { [1] = "Equipment", [3] = "Names & levels", [5] = "Materials & inventory" },
    camping = { [1] = "Camping Bar", [3] = "Position & Reset", [5] = "Well-Rested" },
    buffs = { [1] = "Missing Buff Bar", [2] = "Reminder Filters", [6] = "Position & Choices" },
    vendor = { [1] = "Repairs", [3] = "Junk Selling", [6] = "Vendor Conversation", [7] = "Known Items", [8] = "Restocking", [9] = "Bulk Purchases" },
    quests = { [1] = "Quests & Conversation", [4] = "Loot & Tracker" },
    actionbars = { [1] = "Appearance & Feedback", [4] = "Buffs & healing", [7] = "Ability Proc Popups" }, bars = { [1] = "Bar Appearance" },
    unitframes = { [1] = "Health Bars", [2] = "Target Threat", [3] = "Nameplates" }, mail = { [1] = "Recipients", [4] = "Mail Deadlines" }, meters = { [1] = "Damage Meters" },
    audio = { [1] = "Output Device" },
    leveling = { [1] = "Leveling Tracker", [3] = "Header Controls", [5] = "Session & Position" },
    professions = { [1] = "Bag Shortcuts", [4] = "Enchanting", [5] = "Leveling Guides" },
    training = { [1] = "Training Planner", [3] = "Automatic Opening" },
    talents = { [1] = "Talent Build Planner" },
}
local extras = {
    { page = "buffs", key = "missingBuffRested", label = "Hide in rested areas", help = "Out-of-combat bar only.", view = "visibility", owner = "BuffSettings", target = "rested", words = "inn city resting hide" },
    { page = "buffs", key = "missingBuffCampfire", label = "Hide near a campfire", help = "Out-of-combat bar only.", view = "visibility", owner = "BuffSettings", target = "campfire", words = "camping hide" },
    { page = "buffs", key = "missingBuffScale", label = "Buff bar scale", view = "appearance", owner = "BuffSettings", target = "scale" },
    { page = "buffs", key = "missingBuffIconSize", label = "Buff icon size", view = "appearance", owner = "BuffSettings", target = "size" },
    { page = "buffs", key = "buffPreview", label = "Preview buff bar position", view = "appearance", owner = "BuffSettings", target = "normalPreview" },
    { page = "buffs", key = "buffReset", label = "Reset buff bar position", view = "appearance", owner = "BuffSettings", target = "resetPosition" },
    { page = "appearance", key = "borderColorMode", label = "Border color", target = "borderModeControls.default", words = "appearance theme borders outline default teal class custom color colour" },
    { page = "appearance", key = "customBorderColor", label = "Choose custom border color", target = "borderColorButton", words = "appearance theme wheel swatch picker rgb hex colour" },
    { page = "profiles", key = "settingsProfiles", label = "Settings and layout profiles", target = "profilePanel", words = "default shared personal character overrides copy rename switch setup" },
    { page = "characters", key = "inventoryBrowser", label = "Browse recorded inventory", target = "characterPanel", words = "items owners bags bank shared snapshots dates favorites saved searches" },
    { page = "castbars", key = "castbarSizes", label = "Castbar sizes and preview", target = "castbarPanel", words = "player target focus casting width height resize preview match matching manual" },
    { page = "professions", key = "disenchantModifier", label = "Profession modifier key", words = "alt ctrl shift disenchant enchanting profession comprehend scroll" },
    { page = "actionbars", key = "shortKeybinds", label = "Short keybind labels", target = "keybindControls.shortKeybinds", words = "bindings shortcuts abbreviations" },
    { page = "actionbars", key = "keybindFontStyle", label = "Custom keybind font", target = "keybindControls.keybindFontStyle" },
    { page = "actionbars", key = "keybindFont", label = "Keybind font", target = "keybindControls.font", words = "typeface text" },
    { page = "actionbars", key = "keybindSize", label = "Keybind text size", target = "keybindSizeSlider", words = "font scale" },
    { page = "actionbars", key = "procAlertIconSize", label = "Proc popup icon size", target = "procSizeSlider", words = "ability skill proc scale larger smaller slider sparkle glow overpower" },
    { page = "actionbars", key = "keybindOutline", label = "Keybind outline", target = "keybindControls.outline" },
    { page = "actionbars", key = "keybindBold", label = "Bold keybind text", target = "keybindControls.keybindBold" },
    { page = "bars", key = "progressBarValues", label = "Always show progress values", target = "progressControls.progressBarValues.button", words = "xp experience honor reputation numbers text" },
    { page = "bars", key = "progressBarSegments", label = "Progress bar lines", target = "progressControls.progressBarSegments.button", words = "xp reputation honor none five ten percent ticks bubbles 5% 10%" },
    { page = "bars", key = "progressBarCustomSize", label = "Custom progress bar size", target = "progressControls.progressBarCustomSize.button" },
    { page = "bars", key = "progressBarWidth", label = "Progress bar width", target = "progressFields.progressBarWidth.input" },
    { page = "bars", key = "progressBarHeight", label = "Progress bar height", target = "progressFields.progressBarHeight.input" },
    { page = "bars", key = "progressReset", label = "Reset progress bar size", target = "progressControls.reset.button" },
    { page = "worldmap", key = "mapRevealOpacity", label = "Unexplored map opacity", target = "mapOpacitySlider", words = "reveal fog transparency terrain" },
    { page = "chat", key = "autoThanks", label = "Auto-thank players for buffs", target = "autoThanksToggle", words = "auto-thanks thanks thank you whisper emote love cheer random strangers social blessings" },
    { page = "chat", key = "chatHistory", label = "Remember chat history", target = "chatHistoryToggle", words = "reload login logout conversation saved messages persist" },
    { page = "chat", key = "chatHistoryClear", label = "Clear saved chat history", target = "chatHistoryClear" },
    { page = "chat", key = "chatStyle", label = "Suite chat style", target = "chatApply", words = "enable disable restore copy text messages" },
    { page = "chat", key = "chatFontSize", label = "Chat text size", target = "chatFields.chatFontSize.slider", words = "font" },
    { page = "chat", key = "chatOpacity", label = "Chat background opacity", target = "chatFields.chatOpacity.slider", words = "transparency" },
    { page = "macros", key = "macroCreate", label = "Create or edit macros", target = "macroSave", words = "food health drink mana bandage poison weapon oil stone class hunter misdirection mend feed revive pet druid innervate rebirth auto rank downrank class buffs fortitude divine spirit shadow protection thorns wisdom blessing light mage counterspell polymorph paladin freedom justice priest shield dispel rogue kick blind shaman earth shock chain heal warlock recall drain life warrior heroic strike taunt prowl cat form rejuvenation entangling roots concussive auto shot blink remove lesser curse flash light protection flash heal shackle undead sap vanish healing wave purge fear banish pummel sunder armor leveling pvp healing touch mark wild hibernate hunters mark pet pull raptor strike wing clip arcane intellect missiles frost nova might holy light repentance renew shadow pain psychic scream sinister strike eviscerate gouge lightning bolt shield frost shock corruption drain soul spell lock rend hamstring disarm charge intercept interrupt overpower battle berserker stance shield bash" },
    { page = "setup", key = "setupGuide", label = "Run the setup guide", words = "welcome installer auto loot first login" },
}
for _, item in ipairs({ { "width", "Meter width" }, { "height", "Meter height" }, { "rowHeight", "Meter bar height" },
    { "fontSize", "Meter text size" }, { "opacity", "Meter background opacity" }, { "gap", "Meter gap" } }) do
    extras[#extras + 1] = { page = "meters", key = "meter_" .. item[1], label = item[2], target = "meterFields." .. item[1], words = "damage healing dps hps font size appearance" }
end
for _, item in ipairs({ { "lock", "Lock damage meters" }, { "snap", "Snap damage meters" }, { "numbers", "Meter number format" },
    { "classColors", "Meter class colors" }, { "shown", "Show a meter window" }, { "reset", "Reset meter layout" },
    { "detach", "Detach meter windows" }, { "test", "Preview meters" },
    { "content", "Meter value details" }, { "icons", "Meter class and specialization icons" },
    { "pinSelf", "Keep my meter row visible" }, { "minimized", "Minimize a meter window" },
    { "visibility", "Meter visibility" }, { "clickThrough", "Meter mouse input" } }) do
    extras[#extras + 1] = { page = "meters", key = "meter_" .. item[1], label = item[2], target = "meterButtons." .. item[1], words = "damage healing dps hps" }
end
local synonyms = { characterDashboard = "recorded characters dashboard alts money gold professions levels rested xp snapshots dates cooldowns transmute mooncloth",
    altProfessionCooldowns = "alts profession cooldown transmute mooncloth raid warning chat notification crafting",
    professionLeveling = "profession leveling levelling guide flyout wow professions blacksmithing alchemy engineering enchanting tailoring leatherworking herbalism mining skinning cooking fishing first aid camping lockpicking materials trainers hide done stocked shortages enough green check collapse expand automatic steps select recipe click",
    professionLevelingAutoRecipe = "profession leveling levelling auto automatic select recipe current step skill up manual crafting",
    chatShortcuts = "slash commands hotkeys kb quick keybinding edit mode binds macros cal calendar settings addons rl reload",
    modifierComprehendScroll = "mage comprehension decipher untranslated scrolls alt ctrl shift",
    autoReplaceEnchant = "profession enchanting enchanter override overwrite replace existing enchant confirmation yes trade",
    minimapStats = "performance fps ping latency", showLatency = "ping connection", windowTools = "move drag position resize scale",
    merchantBulkBuy = "vendor merchant shift click bulk buy quantity stacks one time",
    vendorKnownItems = "vendor merchant already known owned collected green highlight recipe pet mount cosmetic",
    autoVendor = "auto talk gossip vendor merchant shop browse goods dialogue skip click",
    autoSellJunk = "vendor sell gray grey trash mark safe delete middle click", playerBuffBorders = "buff aura icon outline border top right player",
    bankColumns = "bank columns wider grid", combinedBagColumns = "bag columns wider grid all in one",
    bagSpaceAlert = "trash discard delete destroy gray grey white slots full bags",
    reverseCombinedBags = "reverse combined all in one bag order backpack bottom ammo quiver",
    reverseBagSlots = "reverse sort order direction slots within bag hearthstone bottom right backpack",
    combatIndicator = "combat banner indicator start end entering leaving alert notification",
    procAlerts = "skill ability proc popup reactive overpower revenge riposte mongoose counterattack alert available",
    combatIndicatorPersistent = "combat banner indicator persistent stay visible entire fight",
    combatIndicatorLocked = "combat banner indicator lock unlock click through drag move",
    targetThreat = "target threat indicator aggro percent percentage rectangle translucent blizzard buffs top bottom",
    levelingStopAt60 = "disable hide at max level cap 60 alts xp session tracker",
    levelingBar = "xp experience gold per hour net leveling session time next level eta estimate movable vertical tracker top left",
    levelingLock = "lock unlock click through hover tracker", levelingMinimize = "minimize collapse expand header tracker",
    questItemButton = "smart nearby quest objective special item use button keybind",
    audioSync = "audio sound windows default playback output device speakers headset headphones sync",
    audioRefresh = "sync audio sound windows playback device refresh",
    trainingPlanner = "class weapon trainer skills spells learn cost budget savings future level snapshot",
    trainingOpen = "class weapon weapons master trainers locations directory faction alliance horde training planner saved costs offerings",
    trainingLevelUp = "class trainer training planner level up available skills reminder",
    trainingSpellbook = "spellbook spell book player spells class training planner automatic popup",
    mailBook = "black book addressbook contacts recipients categories notes friends crafters alts edit add offline",
    buffCustom = "custom learned spell name icon search id group raid party", buffManage = "hidden buffs families show restore intellect spirit priest mage hunter",
    buffAppearance = "scale icon size header movement preview position", missingBuffExpiry = "expiry expiring duration refresh timer",
    missingBuffCombat = "combat shout thorns lightning shield righteous fury reminders",
    missingBuffWeapons = "weapon coating oil stone poison mainhand offhand",
    bagSpaceReset = "blacklist protect trash items", missingBuffClass = "poison imbue aspect upkeep tracking find minerals herbs treasure permanent" }

function Catalog:Configure(pages)
    self.pages, self.pageGroup, self.labels, self.entries = pages, {}, {}, {}
    pages.characters = { title = "Recorded characters", description = "Your characters, possessions and saved banks, together.", rows = {
        { key = "characterDashboard", label = "Record character dashboard", help = "Save level, gold, rested XP, professions, and inventory dates.\nOpen Alchemy or Tailoring on each alt to record Transmute and Mooncloth status." },
        { key = "altProfessionCooldowns", label = "Alt profession cooldown alerts", help = "Show an on-screen warning and a local chat message when an alt's recorded transmute or Mooncloth cooldown ends.\nOpen Alchemy or Tailoring on each alt while its cooldown is active to record it." },
        { key = "moonclothIcon", label = "Mooncloth cooldown icon", help = "Drag the icon to move it. It shows the next cooldown to finish. Hover for all active characters.\nOpen Tailoring on each character to record its cooldown." },
        { action = "moonclothReminder", cooldownSlider = true, label = "Repeat Mooncloth alerts", help = "Requires Alt profession cooldown alerts. Slide from Once to 1–60 minutes. Repeat the ready warning, sound and chat message until that character crafts Mooncloth again." },
        { key = "arcaniteIcon", label = "Arcanite transmute icon", help = "Drag to move. Hover for each character's shared transmute cooldown.\nOpen Alchemy on each character to record it. Other recipes that share Arcanite's timer count too." },
        { action = "arcaniteReminder", cooldownSlider = true, label = "Repeat Arcanite alerts", help = "Requires Alt profession cooldown alerts. Slide from Once to 1–60 minutes. Repeat the warning, sound and chat message until that character uses the shared transmute cooldown." },
    }, note = "Browse saved records even with recording off. Log into alts and visit banks to refresh them. Unknown locations stay unknown; shared contents count once." }
    local old = pages.windows.rows
    pages.windows.rows = { old[1], old[2] }
    pages.windows.description = "Move supported windows, save their layout and restore it when needed."
    pages.bags = { title = "Bags & bank", description = "Bag tools and recorded inventory, together in one place.", rows = {
        old[5], old[3], old[4],
        { key = "bagSpaceAlert", label = "Low bag space alert", help = "At two free regular bag slots or fewer, offer the cheapest gray or white stack.\nShift-left-click destroys it immediately. Right-click blacklists the item type." },
        { action = "bagSpaceReset", label = "Clear trash blacklist", help = "Allow blacklisted item types to be suggested again on every character.\nQuest items and items with no vendor sale value are always skipped." },
        { key = "autoOpenContainers", label = "Auto-open bag containers", help = "Open loot containers, including clams, one at a time with a free regular bag slot.\nPauses in combat and at vendors, banks or mail. Uses your normal loot settings." },
        { key = "reverseCombinedBags", label = "Reverse combined bag order", help = "Show equipped bags first and the backpack last in the combined bag.\nKeeps each bag's slot order. Changing this choice waits until combat ends." },
        { key = "reverseBagSlots", label = "Reverse slots within each bag", help = "Display each bag's first slot at its bottom-right end. Items stay in the same bag.\nCombine with reversed bag order to put the backpack's first slot at the bottom right." },
        { key = "bankDepositReagents", label = "Deposit Reagents button", help = "Add a button beside Purchase at your personal bank.\nClick to move carried crafting reagents that fit. Stops on combat or closing the bank." },
        { action = "bankColumns", label = "Bank width", help = "Choose 8 to 20 slots per row in the personal bank and saved bank. Default is 8." },
        { action = "combinedBagColumns", label = "Combined bag width", help = "Choose 8 to 20 slots per row in the all-in-one bag. Default is 10. Separate bags stay unchanged." },
    }, note = "Log into alts and visit their banks to update records. Hover over player coins for recorded balances." }
    self.sections.bags = { [1] = "Bag tools", [2] = "Saved bank", [4] = "Bag space & organization", [9] = "Bank deposits", [10] = "Slots per row" }
    self.sections.items = { [1] = "Item levels", [4] = "Equipment sets" }
    self.sections.actionbars = { [1] = "Action buttons", [4] = "Buffs & healing", [7] = "Proc popups" }
    pages.buffs.rows[#pages.buffs.rows + 1] = { key = "missingBuffSmart", label = "Class-aware buff targets",
        help = "Match mana buffs to eligible classes, including Hunters and Druids in any form." }
    pages.buffs.rows[13].label, pages.buffs.rows[14].label = "Custom learned spells", "Buffs to track"
    pages.buffs.rows[13].help = "Choose extra buffs from your learned spells."
    pages.buffs.rows[14].help = "Restore hidden families or choose learned alternatives."
    pages.buffs.rows[15].help = "Adjust shared icon size, scale and movement."
    -- One owned form; retain legacy actions and search identities without a second navigation layer.
    local buffTargets = { buffPreview = "normalPreview", buffReset = "resetPosition", buffChoices = "choices",
        buffWarning = "warning", buffCustom = "spells", buffManage = "choices", buffAppearance = "display" }
    for _, row in ipairs(pages.buffs.rows) do
        row.hidden, row.view = true, nil
        row.reveal = { owner = "BuffSettings", target = row.key and "settings." .. row.key or buffTargets[row.action] }
    end
    pages.buffs.description = "Choose when reminders appear and which buffs to track. Changes save automatically."
    pages.buffs.note = "Normal reminders are clickable. Combat reminders are passive; cast buffs from your action bar."
    pages.bars.description = "XP and reputation bars, bag buttons, micro menu and player buff borders."
    self.sections.buffs = {}
    -- Familiar labels are easier to scan than a different slogan on every destination.
    for _, group in ipairs(self.groups) do
        group.directory = (group.direct or group.key == "overview") and group.key or "browse_" .. group.key
        if not group.direct and group.key ~= "overview" then pages[group.directory] = { title = group.label, description = group.description, rows = {}, directory = true } end
        self.pageGroup[group.directory], self.labels[group.directory] = group, group.label
        for _, entry in ipairs(group.pages) do
            self.pageGroup[entry[1]], self.labels[entry[1]] = group, entry[2]
            pages[entry[1]].title = entry[2]
            pages[entry[1]].singleColumn = true
        end
    end
    pages.overview.description = "Choose a section on the left or search for a setting above.\nYour existing choices are kept; each tool remains optional."
    pages.overview.rows = {}
    pages.overview.title, pages.overview.directory = "What would you like to change?", true
    pages.overview.description = self.groups[1].description
    pages.overview.note = "Every tool is optional. Your existing settings are kept; changes save automatically."
    local seen = {}
    -- Prefer dedicated pages over duplicated Overview shortcuts when finding a setting.
    local order = {}
    -- Keep inventory's tooltip alias canonical while deriving coverage from the navigation manifest.
    order[1] = "bags"
    for _, group in ipairs(self.groups) do for _, entry in ipairs(group.pages) do if entry[1] ~= "bags" then order[#order + 1] = entry[1] end end end
    local function Add(entry)
        if seen[entry.key] then return end
        seen[entry.key] = true
        local group = self.pageGroup[entry.page]
        entry.context = group.label .. "  /  " .. self.labels[entry.page]
        entry.words = (entry.label .. " " .. entry.context .. " " .. (entry.help or "") .. " " .. (entry.words or "")
            .. " " .. (synonyms[entry.key] or "")):lower()
        if entry.key == "macroCreate" then
            local titles = {}
            for _, recipe in ipairs(Suite.Macros.recipes) do
                titles[#titles + 1] = recipe.name .. " " .. recipe.title
            end
            entry.words = entry.words .. " " .. table.concat(titles, " "):lower()
        end
        self.entries[#self.entries + 1] = entry
    end
    for _, page in ipairs(order) do
        for index, row in ipairs(pages[page].rows) do
            if not row.passive and (not row.hidden or page == "buffs") then
                local reveal = row.reveal
                Add({ page = page, key = row.key or row.action, label = row.label, help = row.help,
                    row = not reveal and index or nil, view = reveal and reveal.view or row.view,
                    owner = reveal and reveal.owner, target = reveal and reveal.target })
            end
        end
    end
    for _, entry in ipairs(extras) do
        if entry.page == "buffs" then entry.view = nil end
        if entry.page == "actionbars" then entry.view = nil end
        Add(entry)
    end
    self:ConfigurePreview()
end

function Catalog:ConfigurePreview()
    local pages, overrides, groups, labels = self.pages, {}, {}, {}
    local function Page(key, title, description, source, indices, note)
        local page = { title = title, description = description, rows = {}, singleColumn = true, note = note }
        for _, index in ipairs(indices) do page.rows[#page.rows + 1] = pages[source].rows[index] end
        overrides[key] = page
    end
    Page("restock", "Restock", "Set carried targets and review vendor offers.", "supplies", { 4, 3 })
    Page("shopping", "Shopping List", "Review the materials needed for your tracked profession plans.", "supplies", { 8, 5 })
    Page("supplies", "Supply Checklist", pages.supplies.description, "supplies", { 1, 2, 6, 7 }, pages.supplies.note)
    Page("vendor", "Vendors", pages.vendor.description, "vendor", { 1, 2, 3, 4, 5, 6, 7, 9 }, pages.vendor.note)
    Page("mail", "Contacts", pages.mail.description, "mail", { 1, 2, 3 }, pages.mail.note)
    Page("deadlines", "Mail Deadlines", "Review counts and deadlines from recorded mailbox visits.", "mail", { 4, 5 })
    overrides.overview = { title = "Home", description = "Open a tool or choose a section on the left.", rows = {}, directory = true }
    local relocated, movedLabels = {}, {
        restockOpen = "Open Restock", merchantRestock = "Restock Settings", shoppingOpen = "Open Shopping List",
        mailDeadlines = "Open Mail Deadlines",
    }
    local launches = { restockOpen = true, shoppingOpen = true, suppliesOpen = true, mailBook = true, mailDeadlines = true }
    for key, page in pairs(overrides) do
        for index, row in ipairs(page.rows) do
            if row.key or row.action then relocated[row.key or row.action] = { key, index } end
        end
    end
    for _, group in ipairs(self.previewGroups) do
        for _, tab in ipairs(group.pages) do groups[tab[1]], labels[tab[1]] = group, tab[2] end
    end
    self.previewPages, self.previewPageGroup = overrides, groups
    self.previewEntries, self.previewEntriesByKey = {}, {}
    for _, original in ipairs(self.entries) do
        local entry = Suite.Copy(original)
        local move = relocated[entry.key]
        if move then entry.page, entry.row = move[1], move[2] end
        if launches[entry.key] then entry.launch = entry.key end
        entry.label = movedLabels[entry.key] or entry.label
        if entry.key == "inventoryBrowser" then
            entry.label, entry.view = "Search Inventory", "inventory"
        end
        entry.context = groups[entry.page].label .. "  /  " .. (entry.view == "inventory" and "Inventory" or labels[entry.page])
        entry.words = entry.words .. " " .. (entry.label .. " " .. entry.context):lower()
        self.previewEntries[#self.previewEntries + 1] = entry
        self.previewEntriesByKey[entry.key] = entry
    end
end

function Catalog:Page(key, preview)
    return preview and self.previewPages[key] or self.pages[key]
end

function Catalog:Search(query, preview)
    if not Suite.IsReadable(query) or type(query) ~= "string" or #query > 100 or query:find("[%c|]") then return {} end
    query = query:match("^%s*(.-)%s*$"):lower()
    if query == "" then return {} end
    local tokens, results = {}, {}
    for token in query:gmatch("%S+") do tokens[#tokens + 1] = token end
    for _, entry in ipairs(preview and self.previewEntries or self.entries) do
        local matches = true
        for _, token in ipairs(tokens) do if not entry.words:find(token, 1, true) then matches = false; break end end
        if matches then results[#results + 1] = entry end
    end
    table.sort(results, function(a, b)
        -- A release note links to the feature. Prefer the actual control.
        if (a.page == "whatsnew") ~= (b.page == "whatsnew") then return b.page == "whatsnew" end
        local exactA, exactB = a.label:lower() == query, b.label:lower() == query
        if exactA ~= exactB then return exactA end
        if a.label ~= b.label then return a.label < b.label end
        return a.context < b.context
    end)
    return results
end

function Catalog:SectionFor(page, row, preview)
    local section
    local sections = self.sections[page]
    if not sections then return end
    for index = 1, row or #self:Page(page, preview).rows do
        if sections[index] then section = index end
    end
    return section
end

function Catalog:Target(gui, entry)
    if entry.row then return gui.rows[entry.row], gui.rowOffsets and gui.rowOffsets[entry.row] end
    local target = entry.owner and Suite[entry.owner] or gui
    for key in (entry.target or ""):gmatch("[^.]+") do
        if target == nil then return end
        target = target[key]
    end
    if target == gui then return end
    local offset, widget = 0, target
    -- Owned detail controls can sit several anchors below the scroll child.
    for _ = 1, 8 do
        if not widget or widget == gui.content or type(widget.GetPoint) ~= "function" then break end
        local ok, point, relative, relativePoint, _, y = pcall(widget.GetPoint, widget, 1)
        -- The small substitute uses the short SetPoint form; native GetPoint always returns five values.
        if Suite.IsReadable(relative) and type(relative) == "number" then y = relativePoint end
        if ok and Suite.IsReadable(point) and point == "TOPLEFT" and Suite.IsReadable(y)
            and type(y) == "number" and y <= 0 and y > -10000 then offset = offset - y end
        widget = type(widget.GetParent) == "function" and widget:GetParent() or nil
    end
    return target, offset
end
