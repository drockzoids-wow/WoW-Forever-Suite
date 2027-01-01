local addonName, Suite = ...
local GUI = { rows = {}, tabs = {} }
Suite.GUI = GUI
GUI.newsVersion = "1.0.47"
local LOGO_TEXTURE = "Interface\\AddOns\\" .. addonName .. "\\Media\\ForeverSuiteLogo.tga"
local Catalog = Suite.SettingsCatalog
local CONTENT_WIDTH, BODY_HEIGHT = 816, 640
local WINDOW_WIDTH, WINDOW_HEIGHT, SIDEBAR_WIDTH = 1120, 760, 208
GUI.contentWidth = CONTENT_WIDTH

local palette = {
    background = Suite.Theme.background, sidebar = Suite.Theme.sidebar,
    error = { 1, 0.3, 0.3 }, row = Suite.Theme.row, accent = Suite.Theme.accent,
    text = Suite.Theme.text, muted = Suite.Theme.secondary, gold = { 0.9, 0.72, 0.4 },
}

local function Fill(frame, color)
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    frame:SetBackdropColor(unpack(color))
end

local function Text(parent, size, color)
    local font = parent:CreateFontString(nil, "OVERLAY")
    Suite.Theme:Font(font, math.max(11, size), size >= 13 or color == palette.accent)
    font:SetTextColor(unpack(color))
    font:SetJustifyH("LEFT")
    return font
end

local hideMacroNamesRow = { key = "hideMacroNames", label = "Hide macro names on action bars",
    help = "Hide the name printed on macro buttons. Hotkey labels, counts and cooldowns stay visible." }
local pages = {
    support = { title = "Support", singleColumn = true, description = "Review unavailable or paused features and copy a support snapshot.", rows = {
        { key = "updateNotifications", label = "Update notifications", help = "Warn once per login or reload when another Suite user has a newer version.\nChecks nearby players, guild and groups; check CurseForge to download updates." },
        { action = "projectPage", label = "Visit Project Page", help = "Copy the CurseForge link for downloads, release notes and screenshots." },
        { action = "supportOpen", label = "Open support report", help = "Copy client/build details, feature switches and capability reasons.\nNames, contacts, chat, inventory contents and private notes are omitted." },
        { passive = true, label = "Current status in chat", help = "Use /wfs status, including during combat. /wfs support also captures in combat;\nrun it again afterward to copy that snapshot. Refresh captures current state." },
        { action = "enabledFeatures", label = "Review enabled features", help = "See enabled switches and options, their settings scope and links to their controls.\nSaved On options include preferences waiting for a main feature." },
        { action = "addonOverlap", label = "Review possible addon overlap", help = "Check known addons that may offer the same tools as your enabled Suite features.\nPresence is only a hint; matching options may be off. No settings change automatically." },
    }, note = "Reports are snapshots. Refresh to capture current reasons. Ready means capabilities are present;\nit does not verify gameplay, visuals or taint safety. Nothing is uploaded automatically." },
    whatsnew = { title = "What's New", singleColumn = true, description = "Version " .. GUI.newsVersion .. " · Choose an update to open its related page.", rows = {
        { action = "newsThanks", setting = "autoThanks", label = "Thank players who buff you", help = "Enable Auto-thanks in Chat to whisper a thank-you and send a random emote.\nOnly for players outside your group, outside combat, once per player per 10 minutes." },
        { action = "newsScroll", setting = "modifierComprehendScroll", label = "Use Comprehend Scroll from your bags", help = "Mages who know the spell can enable this shortcut in Professions. Hold the selected\nmodifier and left-click a highlighted scroll. Disenchant can stay off." },
        { action = "newsDisenchant", setting = "modifierDisenchant", label = "Protect gear when bag contents change", help = "Disenchant checks the exact piece of gear again when you click. If another copy\ntakes its place or the game cannot identify it, the shortcut cancels." },
        { action = "newsSpace", setting = "bagSpaceAlert", label = "Review cheap stacks when bags are nearly full", help = "The alert ranks eligible stacks by total vendor value. Shift-left-click destroys the\ncheapest stack without a Suite confirmation. Right-click to exclude that item type." },
        { action = "newsTram", setting = "transportTimers", label = "See which tram arrives next", help = "Enable Transport timers to see the next tram at the nearer station throughout the\nDeeprun Tram zone. A tram already boarding takes priority." },
        { action = "newsFood", page = "macros", label = "Switch to mage food while Well Fed", help = "Auto uses XP food until Well Fed, then mage food until the buff expires.\nDrink prefers mage water. Your manual choices still come first." },
        { action = "newsAudio", setting = "audioSync", label = "Keep sound playing when entering instances", help = "Follow Windows audio device now avoids restarting sound on every instance change.\nUse Sync now in Audio if you need to refresh the output." },
        { action = "newsOpen", setting = "autoOpenContainers", label = "Open loot containers after looting", help = "Auto-open keeps track of loot when the loot window closes more than once.\nIt pauses while you visit a merchant." },
        { action = "newsItems", setting = "itemLevels", label = "Reduce repeated item level updates", help = "Item levels on icons now combine updates while bags are rearranged and spread\nlabel updates across frames after combat." },
        { action = "newsProject", page = "support", label = "Find the project on CurseForge", help = "Choose Visit Project Page in Support to copy the link for downloads and release notes." },
    }, note = "Open What's New from the sidebar or type /wfs whatsnew. Opening a settings page keeps your choices." },
    supplies = { title = "Supply Checklist", singleColumn = true, description = "Plan the items you want to carry for your next trip.", rows = {
        { action = "suppliesOpen", label = "Open Supply Checklist", help = "Drop an item into the editor, or paste an ID/link, then Save target.\nHover rows for item details; click to edit. Targets save per character." },
        { key = "supplyChecklist", label = "Track carried supplies", help = "Count current bags while the checklist is open.\nBank stock is excluded; unreadable inventory is shown as unavailable." },
        { key = "merchantRestock", label = "Merchant restocking", help = "Review shortages when opening a merchant that sells your checklist items.\nEnable Automatic Purchase on individual items to buy them on later visits." },
        { action = "restockOpen", label = "Open Restock list", help = "Edit saved targets and Automatic Purchase settings anywhere.\nVendor offers appear when a shop is open." },
        { key = "professionShopping", label = "Track profession shopping stock", help = "Record bags on each character and banks when visited.\nProfession plans subtract all recorded stock; shared banks count once." },
        { key = "itemKeepRulesEnabled", label = "Enable shared keep rules", help = "Shared sell/trash/sort rules apply to Suite actions on every character.\nCarried reserves are character-specific. Manual game actions stay available." },
        { action = "keepRulesOpen", label = "Edit keep rules and reserves", help = "Choose Never sell, Never suggest deleting or Pause auto sort per item.\nKeep a minimum carried quantity; crossing stacks stay until split manually." },
        { action = "shoppingOpen", label = "Open profession shopping list", help = "Review material targets; Shift-click items for auction search or chat.\nA small Shopping list button is available above the auction house when tracking is on." },
    }, note = "Open directly with /wfs checklist. Targets remain available with tracking off." },
    shortcuts = { title = "Chat Shortcuts", singleColumn = true, description = "Open familiar Blizzard tools with a short chat command.", rows = {
        { key = "chatShortcuts", label = "Enable chat shortcuts", help = "Existing commands from the game or other addons take priority.\nUse /wfs commands for the list, or /wfs followed by a shortcut if its alias is taken." },
        { passive = true, label = "/kb  ·  Quick Keybind", help = "Hover an action button and press a key using Blizzard's binding mode." },
        { passive = true, label = "/edit  ·  Edit Mode     /binds  ·  Key bindings", help = "Arrange your HUD or open the full list of keyboard bindings." },
        { passive = true, label = "/macros  ·  Macros     /cal  ·  Calendar", help = "Open Blizzard's macro editor or calendar." },
        { passive = true, label = "/settings  ·  Settings     /addons  ·  AddOns     /rl  ·  Reload UI", help = "Open game options, manage addons, or reload the interface." },
    }, note = "Available outside combat. Binding and layout changes use Blizzard's normal controls.\nDisabling shortcuts releases their aliases. /wfs macros still opens the Suite Macro Builder." },
    talents = { title = "Talent Builds", description = "Explore builds on your talent tree without spending points.", rows = {
        { key = "talentPlanner", label = "Talent build planner", help = "Add a build library beside the native talent window.\nDrafts are shared across your characters of the same class." },
        { key = "talentPlannerRules", label = "Limit to current level", help = "On: also enforce your current level and earned point budget.\nOff: plan ahead. Tree tiers and prerequisites always apply." },
        { key = "talentPlannerFullBuild", label = "Always show full build information", help = "Show the current spec's remembered comparison even with Builds closed.\nLeveling builds show the full level-60 plan. Talent points are spent manually." },
        { action = "talentsOpen", label = "Open Talent Builds", help = "Create an empty draft or copy the native tree, then edit its overlay.\nLeft-click adds ranks; right-click removes. Drafts save automatically." },
    }, note = "Tree tiers and prerequisites always apply. Turn Limit to current level off to plan ahead.\nSuite build codes work with this planner. Selecting a draft never applies talents." },
    appearance = { title = "Appearance", description = "Adjust settings size and spacing, try tabbed navigation or change Suite borders.", rows = {
        { action = "navigationPreview", label = "Preview tabbed layout", help = "Try the new sidebar, tabs and Home shortcuts. Both layouts use your existing settings.\nChoose Exit layout preview in the header to switch back." },
        { action = "settingsScale", label = "Settings window size", help = "Choose a preferred size for this account. The window shrinks to fit smaller screens." },
        { action = "settingsDensity", label = "Settings row spacing", help = "Compact fits more settings on screen without reducing text size." },
        { action = "homeSummaries", label = "Home summaries", help = "Show, hide or move a summary first for this account. Open Home to refresh its numbers." },
        { action = "hudLayout", label = "Arrange HUD elements", help = "Position Suite previews against center guides outside combat. Live features stay optional." },
    },
        note = "Applies to borders added or styled by the Suite. Changes during combat apply when combat ends." },
    leveling = { title = "Leveling", description = "Your XP, gold and pace in one compact tracker.", rows = {
        { key = "levelingBar", label = "Leveling tracker", help = "Stack XP/hour, net gold/hour, level progress and time to level.\nStarts at the top left. Drag its unlocked header; position saves per character." },
        { key = "levelingStopAt60", label = "Stop tracking at level 60", help = "Save the session and hide the tracker at level 60. Characters below 60 keep tracking." },
        { action = "levelingLock", label = "Lock tracker", help = "Locked clicks pass through; hover details remain available.\nThe header lock and minimize buttons stay clickable." },
        { action = "levelingMinimize", label = "Minimize tracker", help = "Show only the Leveling header. Tracking continues while minimized.\nClick the header's + button to expand it again." },
        { action = "levelingSession", label = "Start a new session", help = "Save this session in the log and start fresh. Rates appear after one minute.\nReload keeps the session; a fresh login starts a new one. Idle time counts." },
        { action = "levelingPosition", label = "Reset tracker position", help = "Return this character's tracker to the top left.\nCtrl-right-clicking its unlocked header also resets its position." },
    }, note = "Gold/hour includes spending and transfers. Estimates use your session pace; incomplete XP tracking shows no estimate." },
    professions = { title = "Professions", description = "Leveling guides, bag shortcuts and enchanting options.", rows = {
        { key = "modifierDisenchant", label = "Modifier-click Disenchant", help = "Hold the selected modifier and left-click highlighted bag equipment.\nDisenchant destroys the item; the character must know the spell." },
        { key = "modifierComprehendScroll", label = "Modifier-click Comprehend Scroll", help = "Mages who know Comprehend Scroll can hold the selected modifier and left-click a highlighted untranslated scroll in their bags." },
        { action = "disenchantModifier", label = "Modifier key", help = "Choose Alt, Ctrl or Shift. Hold only that modifier.\nEquipped gear, bank items, locked slots and combat are excluded." },
        { key = "autoReplaceEnchant", label = "Automatically replace existing enchants", help = "Enchanters: skip Yes when replacing an enchant on your gear or through trade.\nThe old enchant is lost. You still choose the enchant and item; unavailable in combat." },
        { key = "professionLeveling", label = "Profession leveling guides", help = "Add Leveling to the profession window. Collapse materials and steps separately.\nChoose any profession from the dropdown; Current returns to your open profession.\nUse Materials first / Current first in the guide header to change the order." },
        { key = "professionLevelingAutoRecipe", label = "Select current leveling recipe", help = "While the guide is open and showing your active profession, select the current step's learned recipe on opening or a recipe-range change.\nClosing the guide leaves your recipe choice alone. Crafting stays manual; waits for active crafting to finish. Reopen the profession after combat." },
    }, note = "Disenchant highlights uncommon, rare or epic weapons and armor.\nThe game makes the final skill and eligibility check. Both shortcuts require a click." },
    training = { title = "Training Planner", description = "Review class skills, future training costs and weapon trainers.", rows = {
        { action = "trainingOpen", label = "Open Training Planner", help = "Browse class skills through level 60; pin ranks to a wishlist with estimated costs.\nWeapon trainers include locations, class eligibility and base costs." },
        { key = "trainingPlanner", label = "Record trainer offerings", help = "Save class skills separately from weapon trainer visits.\nTraining purchases remain manual." },
        { key = "trainingSpellbook", label = "Show with spellbook", help = "Open your class catalog with the spellbook while recording is enabled.\nClosing the spellbook dismisses its companion." },
        { key = "trainingAuto", label = "Show Training Planner at trainers", help = "Open Class or Weapons beside the trainer after offerings arrive.\nClosing the planner dismisses it for that visit." },
        { key = "trainingLevelUp", label = "Show Training Planner on level up", help = "Review the built-in catalog after leveling while recording is enabled.\nWeapon trainer visits keep their own list." },
    }, note = "The built-in level 1–60 catalog works without trainer recording. Base costs exclude discounts; visits add recorded prices. Enable recording for automatic openings. Purchases stay manual." },
    castbars = { title = "Castbars", description = "Adjust player, target and focus castbar sizes. Native positions are kept.", rows = {
        { key = "targetCraftingCasts", label = "Show crafting casts on target", help = "See what your target is crafting on the target frame.\nWorks with the default castbar size, even outside combat." },
        { key = "focusCraftingCasts", label = "Show crafting casts on focus", help = "See what your focus is crafting while targeting someone else.\nWorks with the default castbar size, even outside combat." },
    }, note = "Reset restores the selected bar’s native size. Preview ends when you leave this page or a real cast starts." },
    audio = { title = "Audio", description = "Keep game sound with the Windows playback device you choose.", rows = {
        { key = "audioSync", label = "Follow Windows audio device", help = "Switch game sound when your default Windows playback device changes.\nUses System Default output; refreshing may briefly interrupt sound." },
        { action = "audioRefresh", label = "Sync now", help = "Refresh game sound for your current Windows default device.\nWaits until movies and cinematics finish." },
    }, note = "Disabling stops syncing. Choose a fixed device in the game's Audio settings.\nYour volume, mute, microphone and voice-chat choices stay under your control." },
    profiles = { title = "Profiles", description = "Save a familiar setup, share it, or make it personal.", rows = {},
        note = "Switches reload the UI. Macros, inventory and contacts stay separate.\nNative Edit Mode layouts, keybindings and the character leveling tracker keep their own settings." },
    setup = { title = "Setup guide", description = "Choose your tools in five steps, then review and apply.", rows = {} },
    overview = { title = "A little less friction.", description = "Choose the tools that belong in your everyday setup.\nStart with Setup guide for a tour of the main choices.", rows = {
        { key = "squareMinimap", label = "Square minimap", help = "Equal-width-and-height map with an area and subzone header.\nUse Edit Mode to change its overall size and position." },
        { key = "minimapStats", label = "Minimap stats", help = "FPS and home/world latency below Blizzard's coordinates.\nClick the stats row to open this panel; customize it in Minimap." },
        { key = "windowTools", label = "Window tools", help = "Drag a header to move. Ctrl+scroll to resize.\nCtrl+right-click the header to reset position and size." },
        { key = "itemLevels", label = "Item levels on icons", help = "Show quality-colored levels at the top right of gear icons.\nEnable tooltip item levels separately in Items or Tooltips." },
        { key = "playerItemLevel", label = "Player item levels", help = "Hover yourself or a nearby player to see equipment level.\nOther players need an available inspect; requests pause in combat." },
    } },
    minimap = { title = "Minimap", description = "A compact header, a clear map, and coordinates you can share.", rows = {
        { key = "minimapButton", label = "Minimap button", help = "Show the Suite settings button. /wfs works when hidden." },
        { key = "minimapDrawer", label = "Addon button drawer", help = "Click the grid to open addons. Right-click to pin favorites. Drag to move the grid." },
        { key = "squareMinimap", label = "Square map and header", help = "Expand the shorter side for a square map. Size and move it in Edit Mode.\nKeeps the header and clock; turning this off restores the native shape." },
        { key = "minimapStats", label = "Stats row", help = "A slim row below the coordinates. Click to open Forever Suite." },
        { key = "showFPS", label = "Frame rate", help = "Show frames per second in the enabled stats row." },
        { key = "showLatency", label = "Home and world latency", help = "Show H: home and W: world response times in milliseconds." },
        { key = "showCoordinates", label = "Clickable coordinates", help = "Match the stats row and replace Blizzard's coordinate text while Stats row is enabled.\nChoose a channel to send coordinates and an available map pin immediately." },
        { key = "showClock", label = "Fallback local clock", help = "Show local time here when the native clock is hidden." },
    }, note = "The drawer includes Suite settings. Turn it off to return addon buttons to the map." },
    worldmap = { title = "See the road ahead.", description = "Reveal unexplored terrain and see area bounds on the world map.", rows = {
        { key = "revealWorldMap", label = "Reveal unexplored areas", help = "Show unvisited terrain over a dark, translucent area cover.\nExplored areas and surrounding map artwork keep their normal appearance." },
        { key = "mapExploreOutlines", label = "Exploration outlines", help = "Mark approximate bounds of undiscovered areas. Also available through Outlines on the world map." },
        { key = "transportTimers", label = "Transport timers", help = "Show boat, zeppelin, Deeprun Tram and flight path countdowns.\nDrag the bar to move it. Ctrl-right-click to reset its position.\nShift-click on arrival to correct a boat, zeppelin or tram timer until reload." },
    }, note = "Discoveries and exploration credit still require visiting each area." },
    windows = { title = "Put things where you want them.", description = "Window movement, bag sorting and bank snapshots have independent switches.", rows = {
        { key = "windowTools", label = "Move and remember windows", help = "Save positions and sizes separately for each character.\nDrag a header to move. Ctrl+scroll to resize. Ctrl+right-click to reset." },
        { action = "reset", label = "Reset all windows", help = "Clear this character's saved window positions and sizes.\nBags return to Blizzard's default arrangement." },
        { action = "bankView", label = "Open bank view", help = "Browse saved character and account bank pages.\nMoving items and buying bank slots require a bank visit." },
        { action = "bankBindings", label = "Bank keybind", help = "Assign Open bank view under Forever Suite in Keybindings.\nYou can also open the saved view with /wfs bank." },
        { key = "sortBagsOnOpen", label = "Sort bags on opening", help = "Use the game's cleanup and bag exclusions once per opening.\nWaits through combat; skips sorting while you hold an item." },
        { action = "keepRulesOpen", label = "Keep rules and reagent reserves", help = "Protect selected items from Suite sales and trash suggestions.\nReserves retain carried stock during Suite reagent deposits." },
    }, note = "Move and resize outside combat. Layouts save automatically. Bag title clicks open their menus; dragging moves the bag." },
    items = { title = "Know what you picked up.", description = "Item levels for equipment, plus equipment-set tools.", rows = {
        { key = "itemLevels", label = "Item levels on icons", help = "Show quality-colored equipment and weapon levels at the top right of icons." },
        { key = "itemTooltipLevels", label = "Item levels in tooltips", help = "Show item levels for equipment and weapons only." },
        { key = "characterItemLevel", label = "Character frame item level", help = "Show your equipped average above the character model.\nThe level and class line keeps its full space." },
        { key = "equipmentSetToggle", label = "Equipment set slot toggle", help = "Show a small button when an existing equipment set is selected.\nIgnore or include non-weapon slots; weapons and ammo stay unchanged. Use Save to keep changes." },
        { key = "equipmentIconSearch", label = "Equipment set icon search", help = "Search the icon picker by type, such as dagger, boots or shield.\nSearch uses English icon names and the current dropdown filter." },
    }, note = "Show item levels without scoring or upgrade recommendations." },
    tooltips = { title = "Useful details, right on hover.", description = "A few additions to the tooltips you already use.", rows = {
        { key = "itemTooltipLevels", label = "Item level", help = "Show item levels for equipment and weapons, including comparisons." },
        { key = "playerItemLevel", label = "Player equipment level", help = "Inspect nearby players when possible; recent results are cached." },
        { key = "classNames", label = "Class color names", help = "Use each player's class color for their tooltip name." },
        { key = "unitLevelColors", label = "Level difficulty colors", help = "Color the level number in unit tooltips by difficulty relative to your level.\nAdd a black outline to target and focus level numbers." },
        { key = "professionUsage", label = "Profession material uses", help = "Show professions and skill ranges from the leveling guides.\nThese are guide recipe ranges, not every possible use or recipe difficulty." },
        { action = "inventoryDetail", label = "Inventory tooltip detail", help = "In Shift for owners mode, hold Shift before hovering an item to see who has it." },
    }, note = "Player equipment details depend on inspect range and availability. New inspect requests pause during combat." },
    macros = { title = "Useful macros, without the setup.", cardDescription = "Preview and create macros for your class and supplies.",
        description = "Shared recipes and macros for your class. Choose, preview, then create.\nGeneral macros are shared; the last character to update sets their supplies.", rows = { hideMacroNamesRow },
        note = "Create never uses an item. Drag the macro from Blizzard's General tab onto your action bar." },
    camping = { title = "A quiet moment by the fire.", description = "Rest, share a camp object, and continue your journey.", rows = {
        { key = "campingBar", label = "Camping bar", help = "Show a small bar while the Campfire Nearby buff is active.\nYour carried camp objects appear automatically, with counts and cooldowns." },
        { action = "campingPose", label = "Preferred resting pose", help = "Choose Sit, Kneel, Sleep or Lie down.\nThe bar's arrow also lets you choose; click its Rest button to perform it." },
        { action = "campingPreview", label = "Preview position", help = "Drag the preview header to move the bar, even away from camp." },
        { action = "campingReset", label = "Reset bar position", help = "Return the camping bar to its starting position." },
        { key = "sleepingBagWarnings", label = "Sleeping bag warnings", help = "Show a 5-second reminder at 30, 15 and 5 minutes left and when Well-Rested expires." },
        { action = "sleepingBagTest", label = "Test notification", help = "Drag the sample to move it. Ctrl-right-click it to reset." },
    }, note = "Rest and place objects outside combat. Camp capacity, profession requirements and shared cooldowns still apply." },
    meters = { title = "Two views of the fight.", description = "Suite colors, familiar bars, and independent metric and fight menus.", rows = {
        { key = "damageMeters", label = "Damage meters", help = "Show up to three windows using the game's recorded fights. Choose a window below to customize it." },
    }, note = "Unlock windows to drag the dotted header or resize from a lower corner. Ctrl+scroll also resizes.\nAlt+drag detaches a window. Ctrl+right-click resets its position." },
    buffs = { title = "Ready for the next pull.", description = "Missing buffs for you and your group, plus class upkeep.\nClickable outside combat; optional passive combat reminders.", rows = {
        { key = "missingBuffs", label = "Missing buff bar", help = "Show reminders for missing buffs and class upkeep." },
        { key = "missingBuffSelf", label = "My missing buffs", help = "Show learned group buffs you can cast on yourself." },
        { key = "missingBuffOutgoing", label = "Buff my party and raid", help = "Click to buff the first listed member missing your learned buff." },
        { key = "missingBuffIncoming", label = "Buffs my group can give me", help = "Show gold Group icons for relevant buffs a nearby teammate may provide.\nLeft-click an icon to request that buff in group chat; browsing never sends." },
        { key = "missingBuffClass", label = "Self upkeep", help = "Aspects, armor, auras, shields, imbues, rogue poisons and learned tracking spells. Tracking reminders appear only outside combat." },
        { action = "buffPreview", label = "Preview position", help = "Drag the preview header, then return to Settings when you're done." },
        { action = "buffReset", label = "Reset bar position", help = "Restore the top-center position near breath and fatigue bars.\nCtrl+right-click its header also resets." },
        { action = "buffChoices", label = "Restore buff choices", help = "Undo hidden families, selected alternatives and chosen poisons." },
        { key = "missingBuffExpiry", label = "Warn before buffs expire", help = "Short buffs warn at 15 seconds; long buffs use your chosen interval.\nUnknown expiry never counts as an expiring buff." },
        { action = "buffWarning", label = "Long-buff warning interval", help = "Cycle 30, 60 or 120 seconds for buffs lasting at least 30 minutes and coatings." },
        { key = "missingBuffCombat", label = "Combat buff reminders", help = "Show passive checks for your learned buffs when missing or nearing expiry.\nBattle Shout and Commanding Shout reminders appear only in combat.\nUses your self, class and party/raid scopes; refresh from your action bar." },
        { key = "missingBuffWeapons", label = "Weapon coating reminders", help = "Use main/off-hand choices from Macros for stones, oils and poisons.\nCarried compatible supplies appear on the bar.\nMissing supplies use local chat reminders." },
        { action = "buffCustom", label = "Custom learned buff spells", help = "Find learned spells by name and icon; add up to eight reminders.\nChoose Self or Party / raid; custom spells stay outside combat." },
        { action = "buffManage", label = "Manage buff reminders", help = "See hidden families, restore individual reminders and choose learned alternatives." },
        { action = "buffAppearance", label = "Buff bar appearance", help = "Shared size and scale sliders for normal and combat icons.\nUse the normal preview to move both bars; the live bar stays fixed." },
    }, note = "Teal icons cast your buffs; gold Group icons show buffs teammates may provide. Missing supplies use local chat. Right-click chooses alternatives or hides a family." },
    actionbars = { title = "Your buttons, Suite style.", description = "Slate and teal to match your meters and minimap.", rows = {
        { key = "fullButtonRange", label = "Full button range indicator", help = "Turn the whole action icon red when your target is out of range.\nButtons return to their normal colors when range clears." },
        { key = "actionBarSkin", label = "Suite action bar skin", help = "Square icons, slate backgrounds and fine Suite borders.\nIncludes pet and stance buttons; removes the main bar's ornamental art." },
        hideMacroNamesRow,
        { key = "autoRankBuffs", label = "Automatically downrank buffs (experimental)", help = "Choose the highest eligible rank for a friendly mouseover, then your target.\nWorks outside combat on Blizzard bars with spells or simple mouseover macros." },
        { key = "upgradeBuffSlots", label = "Keep buff buttons at highest rank", help = "Replace lower ranks on your bars when enabled, at login and after training.\nMacros stay unchanged. Turning this off keeps the upgraded buttons." },
        { key = "autoRankHeals", label = "Automatically downrank heals (experimental)", help = "Outside combat, cap targeted heals at the recipient's level plus 10.\nChecks friendly mouseover, then target. Keeps lower ranks you chose." },
        { key = "procAlerts", label = "Ability proc popups", help = "Show spell icons and names when class procs light up.\nWarriors see countdowns for Overpower and ready Victory Rush. Victory Rush also shows outside combat." },
        { action = "procPreview", label = "Preview proc popups", help = "Drag the preview to choose a position, then return to Settings.\nLive popups let mouse clicks pass through." },
        { action = "procReset", label = "Reset proc popup position", help = "Return ability popups above the center of the screen." },
    }, note = "Combat and modifier keys use the rank on your bar.\nBuff upgrades wait until combat ends and your cursor is empty." },
    bars = { title = "The finishing touches.", description = "Slate surfaces and fine Suite borders for your other bars.", rows = {
        { key = "statusBarSkin", label = "XP, honor and reputation bars", help = "Give your progress bars a slate background and thin Suite outline.\nKeep native fill colors, rested XP, text and tooltips." },
        { key = "bagBarSkin", label = "Suite bag bar skin", help = "Frame native bag icons with fitted Suite borders and hover feedback.\nKeep free-slot counts, highlights and clicks." },
        { key = "microBarSkin", label = "Suite micro menu skin", help = "Slate menu buttons with Suite borders and hover feedback.\nKeep native icons, alerts, tooltips and shortcuts." },
        { key = "playerBuffBorders", label = "Player buff borders", help = "Square icons with fine Suite borders in your top-right buff display.\nDebuffs, weapon enchants and unit-frame auras keep their native appearance." },
        { key = "maxLevelHonorBar", label = "Show Honor at level 60", help = "Show your current Honor and its cap in a Suite progress bar when you reach level 60." },
    }, note = "Move these bars in Edit Mode. Progress options use the progress bar skin.\nValues stay visible in combat; layout and skin changes wait until it ends." },
    combat = { title = "Know when the fight changes.", description = "A clear signal when combat starts and ends.", rows = {
        { key = "combatIndicator", label = "Combat indicator", help = "Show IN COMBAT in gold and COMBAT ENDED in green.\nEach message stays visible for four seconds." },
        { key = "combatIndicatorPersistent", label = "Stay visible during combat", help = "Keep IN COMBAT visible for the entire fight.\nRequires the combat indicator above." },
        { key = "combatIndicatorLocked", label = "Lock indicator", help = "Make the indicator click-through and prevent dragging.\nUnlock to move it outside combat." },
        { action = "combatPreview", label = "Preview indicator", help = "Show a four-second preview, even while the feature is off.\nDrag to position it when unlocked; dragging holds the preview." },
        { action = "combatReset", label = "Reset indicator position", help = "Return the indicator above the center of the screen." },
    }, note = "Drag outside combat to move. Ctrl+right-click resets its position.\nThe lock makes the indicator click-through." },
    unitframes = { title = "Unit frame details", description = "Optional color and threat details on your existing unit frames.", rows = {
        { key = "classHealthBars", label = "Class colored health bars", help = "Softer class colors for player, target, target of target and focus.\nReplace the original fill so its color stays clear." },
        { key = "targetThreat", label = "Target threat indicator", help = "Your threat against the target: grey at 0%, red at 100%.\nA translucent Blizzard-style rectangle moves below the frame when buffs are on top." },
        { key = "customNameplates", label = "Custom nameplates", help = "Keep Blizzard colors and outlined names. Put the level on the left, health and mana values inside the bars, and casts underneath." },
        { action = "nameplateDebuffs", label = "Nameplate debuffs", help = "Choose which regular debuffs appear above the name. Large crowd-control icons appear to the right and are click-through." },
        { action = "nameplateCastHeight", label = "Nameplate cast bar height", help = "Adjust the height of the cast bar under the health and mana bars." },
    }, note = "NPCs and vehicles keep their normal health bars. Party and raid use Blizzard's class color setting.\nThreat appears for enemy NPCs; -- means no percentage is available." },
    mail = { title = "A familiar name, a quicker letter.", description = "One place for contacts, groups and mail recipients.", rows = {
        { action = "mailBook", label = "Open Contacts", help = "Browse contacts, edit notes and organize groups in one window.\nThe same window is used beside Send Mail." },
        { key = "mailHelper", label = "Show Contacts with Send Mail", help = "Open Contacts beside Send Mail.\nClick a contact to fill To. You still choose when to send." },
        { key = "mailRememberRecipient", label = "Remember recipient", help = "Keep the recipient in the To field after a successful send.\nClosing the mailbox clears it for the next visit." },
        { action = "mailDeadlines", label = "Review mail deadlines", help = "Review recorded mailbox deadlines for characters in this region.\nVisit each mailbox to refresh; saved mail may have changed." },
        { key = "mailExpiry", label = "Record mail deadlines and remind at login", help = "Record the earliest deadline when visiting a mailbox.\nAt login, flag deadlines within three days or already passed; partial inboxes are labelled." },
    }, note = "Open Contacts here or type /wfs contacts anywhere outside combat. Saved contacts are immediately available for mailing.\nYour active character stays hidden from Send Mail; known alts fill missing last names when available." },
    chat = { title = "A quieter place for conversation.", description = "A clean chat panel using your active settings profile.", rows = {},
        note = "Click the small copy icon on chat, then drag across text and release to copy. A chat message reports the result. Click the icon again for normal chat." },
    vendor = { title = "Ready for the next trip.", description = "Open shops, repair your gear and choose how to clear gray-quality junk.", rows = {
        { key = "autoRepair", label = "Automatically repair", help = "Repair when you visit a vendor who offers repairs." },
        { action = "repairSource", label = "Repair funding", help = "Personal uses your gold. Guild requires full permitted guild funds.\nGuild mode skips repairs if those funds are unavailable." },
        { key = "autoSellJunk", label = "Automatically sell junk", help = "Sell grays and marked stacks at your next vendor.\nShift + middle-click a bag item to mark or unmark it.\nExcluded bags and keep rules still apply." },
        { action = "junkMode", label = "Junk sale mode", help = "Buyback sells up to 12 stacks together per vendor visit.\nInstant permanently sells grays, then sells up to 12 marked stacks." },
        { action = "junkDetails", label = "Sale and recovery", help = "", passive = true },
        { key = "autoVendor", label = "Automatically open vendor shops", help = "Open the shop when it is the only service and no quests remain listed.\nInformational chat is ignored; quests and several services wait for your choice.\nHold Shift when talking to keep the menu open." },
        { key = "vendorKnownItems", label = "Highlight already-known vendor items", help = "Green highlights and a checkmark mark learned or collected items.\nIncludes already-known recipes and collected pets; not ordinary bag contents." },
        { key = "merchantRestock", label = "Merchant restocking", help = "Review carried shortages and their cost when you open a merchant.\nOnly targets marked Automatic Purchase can buy without confirmation." },
        { key = "merchantBulkBuy", label = "Shift-click bulk purchases", help = "Shift-click a vendor item to buy several stacks at once for gold.\nType a stack count in the normal picker. Check the total before buying." },
    }, note = "Instant gray sales are permanent. Marked stacks use Buyback, which keeps only the last 12 individual sales.\nShop opening pauses for confirmations and menus with more than one shop." },
    quests = { title = "Keep your journey moving.", description = "Style your tracker and choose how conversations and looting are handled.", rows = {
        { key = "autoQuestPickup", label = "Automatically pick up quests", help = "Open and accept available quests, including low-level quests.\nIgnored quests and PvP confirmations stay manual." },
        { key = "autoQuestTurnIn", label = "Automatically turn in quests", help = "Complete ready quests with no reward choice or one item.\nChoose between multiple rewards yourself; gold costs stay manual." },
        { key = "autoGossip", label = "Automatically advance gossip", help = "Select a single conversation option when no quests are listed.\nA sole shop or home-setting service can open beside informational chat.\nSeveral services and confirmation prompts wait for your choice." },
        { key = "quickLoot", label = "Quick loot", help = "Collect auto-loot as soon as it is ready.\nUses the game's Auto Loot setting and modifier key." },
        { key = "questTrackerSkin", label = "Suite quest tracker skin", help = "A slate tracker with one outline, underlined headers and teal buttons.\nKeep native quest colors, controls and text-size settings." },
        { key = "questItemButton", label = "Nearby quest-item button", help = "Keep a carried quest item visible near its quest area, including after completion and in combat.\nLeft-click to use in or out of combat. Ctrl-right-click resets its position; bind it under Forever Suite." },
        { key = "zoneReputation", label = "Track reputation for this zone", help = "Watch the primary quest faction in known outdoor zones.\nLocal towns and faction hubs take priority; reputation changes also update the watch.\nManual choices stay until another reputation change or zone change; instances keep your watch." },
        { key = "questTrackerRemember", label = "Remember tracker collapse", help = "Save each character's last expanded or minimized choice from the All Objectives button.\nAutomatic restoration is paused to avoid combat errors." },
    }, note = "Hold Shift when talking to pause quests. Repeatable quests run once per visit.\nLoot rolls and bind confirmations keep their normal behavior." },
}

Catalog:Configure(pages)

function GUI:Choose(anchor, options, current, apply)
    if InCombatLockdown() then return end
    if not Suite.Menus or type(Suite.Menus.CreateContextMenu) ~= "function" then
        Suite.Print("Selection menus are unavailable on this client."); return
    end
    local page, serial = self.page, self.selectionSerial
    Suite.Menus.CreateContextMenu(anchor or self.frame, function(_, root)
        for _, option in ipairs(options) do
            local value, label = option.value, option.label
            root:CreateRadio(label, function() return current == value end, function()
                if InCombatLockdown() or self.page ~= page or self.selectionSerial ~= serial or not self.frame:IsShown() then return end
                apply(value)
            end)
        end
    end)
end

local PROJECT_URL = "https://www.curseforge.com/wow/addons/wow-forever-suite"

function GUI:ShowProjectPage()
    if InCombatLockdown() then Suite.Print("Open the project link outside combat."); return end
    if not self.projectLink then
        local panel = CreateFrame("Frame", nil, self.frame, "BackdropTemplate")
        self.projectLink = panel
        panel:SetSize(510, 90); panel:SetPoint("CENTER")
        panel:SetFrameStrata("DIALOG"); panel:EnableMouse(true)
        Suite.Theme:FlatBackdrop(panel, 1)
        local title = Text(panel, 13, palette.text)
        title:SetPoint("TOPLEFT", 14, -13)
        title:SetText("CurseForge · Press Ctrl+C, then paste into your browser.")
        local function Close() panel:Hide() end
        local close = Suite.Theme:IconButton(panel, "Close", Close)
        close:SetPoint("TOPRIGHT", -7, -7)
        local edit = CreateFrame("EditBox", nil, panel, "BackdropTemplate")
        panel.edit = edit
        edit:SetSize(482, 32); edit:SetPoint("BOTTOMLEFT", 14, 14)
        edit:SetAutoFocus(false); edit:SetTextInsets(8, 8, 0, 0)
        Suite.Theme:Font(edit, 12); Suite.Theme:Field(edit)
        edit:SetScript("OnEscapePressed", Close)
        edit:SetScript("OnEnterPressed", Close)
        edit:SetScript("OnTextChanged", function(_, userInput)
            if userInput then edit:SetText(PROJECT_URL); edit:HighlightText() end
        end)
        panel:SetScript("OnHide", function() edit:ClearFocus() end)
    end
    self.projectLink:Show()
    local edit = self.projectLink.edit
    edit:SetText(PROJECT_URL); edit:SetFocus(); edit:HighlightText()
end

local news = {}
for _, row in ipairs(pages.whatsnew.rows) do news[row.action] = row end

function GUI:Action(action, anchor)
    local destination = news[action]
    if destination then
        if destination.setting then
            for _, entry in ipairs(Catalog.entries) do
                if entry.key == destination.setting then return self:RevealSetting(entry) end
            end
            return
        end
        self:OpenPage(destination.page)
    elseif action == "navigationPreview" then self:ToggleNavigationPreview()
    elseif action == "settingsScale" then
        local options = {}
        for _, size in ipairs({ 85, 90, 100, 110, 120, 130 }) do
            options[#options + 1] = { value = size, label = size .. "%" }
        end
        self:Choose(anchor, options, Suite.db.settingsScale, function(size)
            Suite.db.settingsScale = size
            self:FitToScreen(); self:RecoverPosition(); self:Select("appearance")
        end)
    elseif action == "settingsDensity" then
        self:Choose(anchor, { { value = "standard", label = "Standard" }, { value = "compact", label = "Compact" } },
            Suite.db.settingsDensity, function(value) Suite.db.settingsDensity = value; self:Select("appearance") end)
    elseif action == "inventoryDetail" then
        self:Choose(anchor, { { value = "full", label = "All owners" }, { value = "total", label = "Totals only" },
            { value = "shift", label = "Shift for owners" } }, Suite.db.inventoryDetail, function(value)
            Suite.Set("inventoryDetail", value); self:Select("tooltips")
        end)
    elseif action == "homeSummaries" then self:ChooseHomeSummaries(anchor)
    elseif action == "hudLayout" then self:StartWorldPreview(self:HUDLayout())
    elseif action == "suppliesOpen" then Suite.ToggleWindow(Suite.SupplyChecklist, self.frame)
    elseif action == "shoppingOpen" then Suite.ToggleWindow(Suite.ShoppingList, self.frame)
    elseif action == "restockOpen" then Suite.ToggleWindow(Suite.MerchantRestock, self.frame)
    elseif action == "keepRulesOpen" then Suite.ToggleWindow(Suite.ItemRules, self.frame)
    elseif action == "mailDeadlines" then Suite.ToggleWindow(Suite.MailExpiry, self.frame)
    elseif action == "combatPreview" then self:StartWorldPreview(Suite.CombatIndicator)
    elseif action == "combatReset" then Suite.CombatIndicator:ResetPosition()
    elseif action == "nameplateDebuffs" or action == "nameplateCastHeight" then
        local plates=Suite.Nameplates
        local choices=action == "nameplateDebuffs" and plates.debuffChoices or plates.castChoices
        self:Choose(anchor,choices,plates:Option(action).value,function(value) Suite.Set(action,value);self:Select("unitframes") end)
    elseif action == "levelingSession" then Suite.Leveling:ResetSession()
    elseif action == "levelingPosition" then Suite.Leveling:ResetPosition()
    elseif action == "levelingLock" then Suite.Leveling:SetLocked(not Suite.Leveling.db.locked); self:Select("leveling")
    elseif action == "levelingMinimize" then Suite.Leveling:SetMinimized(not Suite.Leveling.db.minimized); self:Select("leveling")
    elseif action == "disenchantModifier" then
        self:Choose(anchor, {{value="alt",label="Alt"},{value="ctrl",label="Ctrl"},{value="shift",label="Shift"}},
            Suite.ProfessionHelper:Modifier(), function(value) Suite.Set("disenchantModifier",value);self:Select("professions") end)
    elseif action == "trainingOpen" then Suite.ToggleWindow(Suite.Training, nil, nil, self.frame)
    elseif action == "mailBook" then Suite.Mail:ToggleBook(self.frame)
    elseif action == "talentsOpen" then Suite.TalentPlanner:Toggle()
    elseif action == "buffCustom" then Suite.BuffReminders:OpenOptions()
    elseif action == "buffAppearance" then Suite.BuffSettings:Open("display")
    elseif action == "buffManage" then Suite.BuffSettings:Open("choices")
    elseif action == "buffWarning" then
        Suite.Set("missingBuffWarning", ({ [30]=60, [60]=120, [120]=30 })[Suite.db.missingBuffWarning] or 60)
        self:Select("buffs")
    elseif action == "audioRefresh" then Suite.Audio:SyncNow()
    elseif action == "reset" then Suite.Windows:ResetAll()
    elseif action == "bagSpaceReset" then Suite.BagSpace:ResetBlacklist()
    elseif action == "bankColumns" or action == "combinedBagColumns" then
        local options = {}
        for n = 8, 20 do
            options[#options + 1] = { value = n, label = n .. " slots" .. (n == Suite.defaults[action] and " (default)" or "") }
        end
        self:Choose(anchor, options, Suite.db[action], function(value)
            Suite.Set(action, value)
            self:Select("bags")
        end)
    elseif action == "bankView" then Suite.OfflineBank:Toggle()
    elseif action == "bankBindings" then
        if InCombatLockdown() then Suite.Print("Open keybinding settings outside combat."); return end
        if Settings and Settings.OpenToCategory and Settings.KEYBINDINGS_CATEGORY_ID then
            self.frame:Hide()
            Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID, BINDING_HEADER_WOWFOREVERSUITE)
        else Suite.Print("Open Options → Keybindings → Forever Suite to assign Open bank view.") end
    elseif action == "supportOpen" then Suite.ToggleWindow(Suite.Diagnostics, self.frame)
    elseif action == "projectPage" then self:ShowProjectPage()
    elseif action == "enabledFeatures" then Suite.FeatureReview:Toggle("enabled", self.frame)
    elseif action == "addonOverlap" then Suite.FeatureReview:Toggle("overlaps", self.frame)
    elseif action == "campingPose" then
        local poses, current = Suite.Camping.poses, Suite.Camping:GetPose()
        local options={};for _,pose in ipairs(poses) do options[#options+1]={value=pose.key,label=pose.label} end
        self:Choose(anchor,options,current.key,function(value) Suite.Camping:SelectPose(value);self:Select("camping") end)
    elseif action == "campingPreview" then
        self:StartWorldPreview(Suite.Camping)
    elseif action == "campingReset" then Suite.Camping:ResetPosition()
    elseif action == "sleepingBagTest" then Suite.SleepingBag:Test()
    elseif action == "buffPreview" then self:StartWorldPreview(Suite.MissingBuffs)
    elseif action == "buffReset" then Suite.MissingBuffs:ResetPosition()
    elseif action == "buffChoices" then Suite.MissingBuffs:ResetChoices()
    elseif action == "procPreview" then self:StartWorldPreview(Suite.ProcAlerts)
    elseif action == "procReset" then Suite.ProcAlerts:ResetPosition()
    elseif action == "repairSource" then
        self:Choose(anchor,{{value="personal",label="Personal gold"},{value="guild",label="Guild gold"}},Suite.db.repairSource,
            function(value) Suite.Set("repairSource",value);self:Select("vendor") end)
    elseif action == "junkMode" then
        self:Choose(anchor,{{value="slow",label="Buyback (up to 12 stacks)"},{value="instant",label="Instant (permanent grays)"}},Suite.db.junkMode,
            function(value) Suite.Set("junkMode",value);self:Select("vendor") end)
    end
end

-- Use one raised hit area across the text, open space and arrow, inside the scroll child.
local function OpenNewsRow(row)
    if GUI.page == "whatsnew" and row.newsAction then GUI:Action(row.newsAction, row) end
end

local function NewsLinkClick(link)
    OpenNewsRow(link:GetParent())
end

function GUI:GetRow(index)
    if self.rows[index] then return self.rows[index] end
    local row = CreateFrame("Button", nil, self.content, "BackdropTemplate")
    Suite.Theme:ButtonFeedback(row)
    row:SetSize(CONTENT_WIDTH, 66)
    row:SetPoint("TOPLEFT", 0, -88 - (index - 1) * 72)
    row.label = Text(row, 14, palette.text)
    row.label:SetPoint("TOPLEFT", 14, -16)
    row.label:SetWidth(CONTENT_WIDTH - 150)
    row.help = Text(row, 12, palette.muted)
    row.help:SetPoint("TOPLEFT", 13, -29)
    row.help:SetWidth(CONTENT_WIDTH - 130)
    row.help:SetHeight(30)
    row.help:SetWordWrap(true)
    row.help:SetJustifyV("TOP")
    row.switch = CreateFrame("Frame", nil, row, "BackdropTemplate")
    row.switch:SetSize(38, 18)
    row.switch:SetPoint("RIGHT", -14, 0)
    row.switch.knob = row.switch:CreateTexture(nil, "OVERLAY")
    row.switch.knob:SetSize(12, 12)
    row.switch.knob:SetColorTexture(0.9, 0.94, 0.95)
    row.state = Text(row, 12, palette.accent)
    row.state:SetPoint("TOPRIGHT", -62, -12); row.state:SetSize(82, 18); row.state:SetJustifyH("RIGHT")
    row.scope = Text(row, 11, palette.muted)
    row.scope:SetPoint("TOPRIGHT", -14, -33); row.scope:SetSize(134, 16)
    row.scope:SetJustifyH("RIGHT"); row.scope:SetWordWrap(false)
    row.value = Text(row, 12, palette.accent)
    row.menuAlignRight = true
    row.value:SetPoint("RIGHT", -14, 0)
    row.value:SetJustifyH("RIGHT")
    row.value:SetSize(120, 17); row.value:SetWordWrap(false)
    Fill(row, palette.row)
    row:SetScript("OnEnter", function() row:SetBackdropColor(unpack(Suite.Theme.hover)) end)
    row:SetScript("OnLeave", function() Fill(row, row.baseColor or palette.row) end)
    row.rule = row:CreateTexture(nil, "BACKGROUND")
    row.rule:SetHeight(1); row.rule:SetPoint("BOTTOMLEFT"); row.rule:SetPoint("BOTTOMRIGHT")
    Suite.Theme:Texture(row.rule, 0.2)
    self.rows[index] = row
    return row
end

function GUI:NavigationPreviewEnabled()
    return Suite.db and Suite.db.navigationPreview == true
end

function GUI:ToggleNavigationPreview()
    if not Suite.db or InCombatLockdown() then return end
    local enable = not self:NavigationPreviewEnabled()
    Suite.db.navigationPreview = enable
    self:Select(enable and "overview" or self.page)
end

function GUI:Select(key, view)
    if self.projectLink then self.projectLink:Hide() end
    self:StopScrollDrags()
    if not Suite.IsReadable(key) or type(key) ~= "string" then return end
    local preview = self:NavigationPreviewEnabled()
    if preview and pages[key] and pages[key].directory and key ~= "overview" then
        key = Catalog.pageGroup[key].pages[1][1]
    elseif not preview then
        key = Catalog.previewFallback[key] or key
    end
    local page = Catalog:Page(key, preview)
    if not page then return end
    if Suite.FeatureReview.frame and Suite.FeatureReview.frame:IsShown() then Suite.FeatureReview.frame:Hide() end
    if key ~= "leveling" then Suite.pending.levelingJournalLayout = nil end
    local previousPage, previousScroll = self.page, self.scrollOffset or 0
    self.pageScroll = self.pageScroll or {}
    if previousPage then self.pageScroll[previousPage] = previousScroll end
    Suite.pending.settingsReveal = nil
    self.selectionSerial = (self.selectionSerial or 0) + 1
    if key == "setup" and not self.setupPanel and InCombatLockdown() then Suite.Setup:Open(); return end
    if key ~= "setup" then Suite.pending.setupOpen = nil end
    if key ~= "characters" then
        Suite.pending.dashboardBuild, Suite.pending.dashboardView = nil, nil
        Suite.CharacterBrowser:SetVisible(false)
    end
    if self.page == "setup" and key ~= "setup" then Suite.Setup:Dismiss() end
    if key ~= "buffs" then Suite.BuffSettings:Dismiss() end
    if key ~= "profiles" then Suite.ProfileSettings:Dismiss() end
    self.page = key
    if key == "characters" and Suite.IsReadable(view) and (view == "characters" or view == "inventory") then
        Suite.CharacterDashboard.view = view
    end
    self:ClearSettingHighlight()
    self:ClearSearch()
    self:LayoutNavigation(key)
    Suite.ProfileSettings:RefreshCaption()
    local dashboardTitle = Suite.CharacterDashboard.view == "inventory" and "Inventory" or "Characters"
    self.heading:SetText(preview and key == "characters" and dashboardTitle or page.title)
    self:UpdatePageShortcut()
    local description = page.description
    if key == "vendor" and Suite.Vendor.lastSummary then description = Suite.Vendor.lastSummary end
    self.description:SetText(description)
    self.note:SetHeight(key == "setup" and 12 or 40)
    self.note:SetText(page.note or "Every tool is optional. Changes apply as you make them.")
    for i = 1, #page.rows do self:GetRow(i) end
    for _, row in ipairs(self.rows) do
        row:Hide()
        row.newsAction = nil
        if row.newsLink then row.newsLink:Hide() end
    end
    for _, section in ipairs(self.sections or {}) do section:Hide() end
    if self.homePanel then self.homePanel:SetShown(page.directory == true) end
    if page.directory then self:BuildHome(key) end
    if self.profilePanel then self.profilePanel:SetShown(key == "profiles") end
    if key == "profiles" then Suite.ProfileSettings:Build(); Suite.ProfileSettings:Refresh() end
    if self.macroPanel then self.macroPanel:SetShown(key == "macros") end
    if key == "buffs" then
        Suite.BuffSettings.mode = Suite.BuffSettings.mode or "choices"
        Suite.BuffSettings:Build(); Suite.BuffSettings:Refresh()
    elseif self.buffPanel then self.buffPanel:Hide() end
    if self.meterPanel then self.meterPanel:SetShown(key == "meters") end
    if self.chatPanel then self.chatPanel:SetShown(key == "chat") end
    if self.characterPanel then self.characterPanel:SetShown(key == "characters") end
    if self.keybindPanel then self.keybindPanel:SetShown(key == "actionbars") end
    if self.procPanel then self.procPanel:SetShown(key == "actionbars") end
    if self.progressPanel then self.progressPanel:SetShown(key == "bars") end
    if self.mapPanel then self.mapPanel:SetShown(key == "worldmap") end
    if self.castbarPanel then self.castbarPanel:SetShown(key == "castbars") end
    if self.setupPanel then self.setupPanel:SetShown(key == "setup") end
    if self.levelingLogPanel then self.levelingLogPanel:SetShown(key == "leveling") end
    if key == "leveling" then self:BuildLevelingLog(); self:RefreshLevelingLog() end
    if self.appearancePanel then self.appearancePanel:SetShown(key == "appearance") end
    if key == "appearance" then self:BuildAppearance(); self:RefreshAppearance() end
    if key == "setup" then Suite.Setup:Begin(); self:BuildSetup(); self:RefreshSetup() end
    if key == "macros" then self:BuildMacros() end
    if key == "meters" then self:BuildMeters(); self:RefreshMeters() end
    if key == "chat" then self:BuildChat(); self:RefreshChat() end
    if key == "characters" then self:BuildCharacterDashboard(); Suite.CharacterDashboard:Render() end
    if key == "actionbars" then self:BuildKeybinds(); self:RefreshKeybinds() end
    if key == "bars" then self:BuildProgress(); self:RefreshProgress() end
    if key == "worldmap" then self:BuildWorldMap(); self:RefreshWorldMap() end
    if key == "castbars" then self:BuildCastbars(); self:RefreshCastbars() end
    Suite.Macros:SetVisible(key == "macros" and self.frame:IsShown())
    Suite.Camping:SetSettingsVisible(key == "camping" and self.frame:IsShown())
    Suite.MissingBuffs:SetSettingsVisible(key == "buffs" and self.frame:IsShown())
    if key ~= "actionbars" then Suite.ProcAlerts:SetPreview(false) end
    if key ~= "combat" then Suite.CombatIndicator:StopPreview() end
    local offset, sectionIndex, sectionStart, collapsed = 0, 0, nil, false
    local column, lineHeight, pairedRow = 0, 0, nil
    local function FlushRows()
        if column > 0 then offset = offset + lineHeight + 12; column, lineHeight, pairedRow = 0, 0, nil end
    end
    self.rowOffsets = {}
    for i, data in ipairs(page.rows) do
        if not data.hidden then
        local section = Catalog.sections[key] and Catalog.sections[key][i]
        if section then
            FlushRows()
            if i > 1 then offset = offset + 12 end
            sectionIndex = sectionIndex + 1
            sectionStart = i
            collapsed = self:IsSectionCollapsed(key, i)
            local header = self:GetSection(sectionIndex)
            header.page, header.firstRow = key, i
            header:SetPoint("TOPLEFT", 0, -offset)
            header.label:SetText(section)
            header.reset:SetShown(#self:SectionChanges(key, i) > 0)
            header.indicator:SetText(collapsed and "+" or "-")
            header:Show()
            offset = offset + 25
        end
        if not collapsed then
            local row = self:GetRow(i)
            row.baseColor = page.singleColumn and palette.background or palette.row
            Fill(row, row.baseColor); row.rule:SetShown(page.singleColumn == true)
            local top, gap, bottom = page.singleColumn and 10 or 16, page.singleColumn and 4 or 6, page.singleColumn and 10 or 16
            local compact = page.singleColumn and Suite.db.settingsDensity == "compact"
            if compact then top, gap, bottom = 6, 2, 6 end
            local nextSection = Catalog.sections[key] and Catalog.sections[key][i + 1]
            local paired = not page.singleColumn and (column > 0 or (i < #page.rows and not nextSection))
            local width = paired and (CONTENT_WIDTH - 16) / 2 or CONTENT_WIDTH
            row:SetWidth(width)
            local textWidth = width - (data.passive and 28 or 162)
            row.label:SetText(data.label); row.label:SetWidth(textWidth)
            row.label:ClearAllPoints(); row.label:SetPoint("TOPLEFT", 14, -top)
            row.label:SetWordWrap(true); row.label:SetHeight(0)
            local labelHeight = 18 * math.max(1, math.ceil(#data.label / math.max(1, math.floor(textWidth / 7))))
            if row.label.GetStringHeight then
                local measured = row.label:GetStringHeight()
                if Suite.IsReadable(measured) and type(measured) == "number" and measured > 0 and measured < 100 then labelHeight = math.max(labelHeight, math.ceil(measured)) end
            end
            row.label:SetHeight(labelHeight)
            row.help:ClearAllPoints(); row.help:SetPoint("TOPLEFT", 14, -top - labelHeight - gap)
            row.help:SetWidth(textWidth)
            row.switch:ClearAllPoints(); row.switch:SetPoint("TOPRIGHT", -14, -15)
            row.value:ClearAllPoints(); row.value:SetPoint("TOPRIGHT", -14, -17)
            local help = data.help
            row.state:SetShown(data.key ~= nil); row.scope:SetShown(data.key ~= nil)
            if data.key then
                local ready, parent = Suite.FeatureReview:Ready(data.key)
                local dependency = parent and Suite.FeatureReview:Entry(parent)
                local active = Suite.db[data.key] == true
                row.state:SetText(active and (ready and "On" or "Saved On") or "Off")
                row.state:SetTextColor(unpack(active and (ready and palette.accent or palette.gold) or palette.muted))
                local scope = Suite.FeatureReview:Scope(data.key)
                row.scope:SetText(scope:match("^Shared") and "Shared profile" or scope)
                if dependency then help = help .. "\nRequires " .. dependency.label .. "." end
            end
            if data.action == "junkDetails" then
                help = Suite.db.junkMode == "instant"
                    and "Instant gray sales need no confirmation and aren't recoverable.\nMarked stacks sell separately and appear in Buyback until replaced."
                    or "Sold stacks are recoverable through the vendor's Buyback tab.\nStops at 12 stacks; later sales can replace them in Buyback."
            end
            -- The reused row must measure wrapped text without its old height limit.
            row.help:SetHeight(0)
            row.help:SetText(help)
            local lines = select(2, help:gsub("\n", "\n")) + 1
            local helpHeight = lines * 15
            if row.help.GetStringHeight then
                local measured = row.help:GetStringHeight()
                if Suite.IsReadable(measured) and type(measured) == "number" and measured >= 0 and measured < 200 then
                    helpHeight = math.max(helpHeight, math.ceil(measured))
                end
            end
            local height = top + labelHeight + gap + helpHeight + bottom
            if data.cooldownSlider then height = height + 30 end
            row.help:SetHeight(helpHeight)
            if data.key then height = math.max(54, height) end
            row:SetHeight(height)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", column * ((CONTENT_WIDTH + 16) / 2), -offset)
            self.rowOffsets[i] = offset
            lineHeight = math.max(lineHeight, height)
            if paired and column == 0 then column, pairedRow = 1, row
            else
                if pairedRow then pairedRow:SetHeight(lineHeight); row:SetHeight(lineHeight) end
                offset = offset + lineHeight + (compact and 2 or page.singleColumn and 6 or 12); column, lineHeight, pairedRow = 0, 0, nil
            end
            row.label:SetText(data.label)
            row.help:SetText(help)
            row.switch:SetShown(data.key ~= nil)
            row.value:SetShown(data.key == nil)
            if row.reminder then row.reminder:Hide() end
            if data.key then
                local active = Suite.db[data.key]
                Fill(row.switch, active and palette.accent or { 0.2, 0.27, 0.3 })
                row.switch.knob:ClearAllPoints()
                row.switch.knob:SetPoint(active and "RIGHT" or "LEFT", active and -3 or 3, 0)
                row:SetScript("OnClick", function() Suite.Set(data.key, not Suite.db[data.key]); self:Select(key) end)
            else
                row.value:SetText((data.action == "bankColumns" or data.action == "combinedBagColumns") and (Suite.db[data.action] .. " slots")
                    or data.cooldownSlider and Suite.ProfessionCooldowns:ReminderLabel(data.action)
                    or data.action == "buffWarning" and (Suite.db.missingBuffWarning .. "s")
                    or data.action == "inventoryDetail" and (Suite.db.inventoryDetail == "total" and "Totals only"
                        or Suite.db.inventoryDetail == "shift" and "Shift for owners" or "All owners")
                    or data.action == "settingsScale" and (Suite.db.settingsScale .. "%")
                    or data.action == "settingsDensity" and (Suite.db.settingsDensity == "compact" and "Compact" or "Standard")
                    or data.action == "navigationPreview" and (preview and "On" or "Off")
                    or data.action == "disenchantModifier" and Suite.ProfessionHelper:Modifier():upper()
                    or data.action == "campingPose" and Suite.Camping:GetPose().label
                    or data.action == "sleepingBagTest" and "Test"
                    or (data.action == "nameplateDebuffs" or data.action == "nameplateCastHeight") and Suite.Nameplates:Option(data.action).label
                    or data.action == "repairSource" and (Suite.db.repairSource == "guild" and "Guild gold" or "Personal gold")
                    or data.action == "junkMode" and (Suite.db.junkMode == "instant" and "Instant" or "Buyback")
                    or data.action == "levelingLock" and (Suite.Leveling.db and Suite.Leveling.db.locked and "Locked" or "Unlocked")
                    or data.action == "levelingMinimize" and (Suite.Leveling.db and Suite.Leveling.db.minimized and "Minimized" or "Expanded") or ">")
                if key == "whatsnew" and news[data.action] then
                    row.newsAction = data.action
                    row:SetScript("OnClick", OpenNewsRow)
                    if not row.newsLink then
                        local link = CreateFrame("Button", nil, row)
                        row.newsLink = link
                        link:SetAllPoints(row)
                        link:SetFrameLevel(row:GetFrameLevel() + 2)
                        Suite.Theme:ButtonFeedback(link)
                        link:SetScript("OnClick", NewsLinkClick)
                        link:SetScript("OnEnter", row:GetScript("OnEnter"))
                        link:SetScript("OnLeave", row:GetScript("OnLeave"))
                    end
                    row.newsLink:Show()
                elseif data.cooldownSlider then
                    self:ShowCooldownSlider(row, data.action)
                    row:SetScript("OnClick", nil)
                elseif data.passive then row.value:Hide(); row:SetScript("OnClick", nil)
                else row:SetScript("OnClick", function() self:Action(data.action, row) end) end
            end
            row:Show()
        end
    end
    end
    FlushRows()
    self.detailSection = sectionStart
    self.controlsOffset = offset + (#page.rows > 0 and not collapsed and 12 or 0)
    self:LayoutPage(key)
    self:ScrollTo(self.pageScroll[key] or 0)
    for tabKey, tab in pairs(self.tabs) do
        if self.groupTabs[Suite.SettingsCatalog.pageGroup[tabKey].key] ~= tab then
        Fill(tab, tabKey == key and Suite.Theme.active or (tab:GetParent() == self.body and palette.row or palette.sidebar))
        tab.indicator:SetShown(tabKey == key)
        tab.label:SetTextColor(unpack(tabKey == key and palette.accent or palette.muted))
        end
    end
end

function GUI:ShowCooldownSlider(row, key)
    local cooldowns = Suite.ProfessionCooldowns
    if not row.reminder then
        local slider = CreateFrame("Slider", nil, row)
        row.reminder = slider
        slider:SetPoint("BOTTOMLEFT", 14, 8); slider:SetPoint("BOTTOMRIGHT", -14, 8); slider:SetHeight(22)
        slider:SetOrientation("HORIZONTAL"); slider:SetMinMaxValues(0, 60)
        slider:SetValueStep(1); slider:SetObeyStepOnDrag(true)
        slider:EnableMouse(true); slider:EnableMouseWheel(true)
        slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
        local thumb = slider:GetThumbTexture()
        thumb:SetSize(10, 16); thumb:SetColorTexture(unpack(palette.accent))
        local track = slider:CreateTexture(nil, "BACKGROUND")
        track:SetPoint("LEFT", 5, 0); track:SetPoint("RIGHT", -5, 0)
        track:SetHeight(3); track:SetColorTexture(0.24, 0.36, 0.4)
        local function Commit()
            if slider.pending then
                Suite.db[slider.setting] = slider.pending
                slider.pending = nil
                cooldowns:CheckAlts()
            end
        end
        slider:SetScript("OnMouseUp", Commit)
        slider:SetScript("OnHide", Commit)
        slider:SetScript("OnMouseWheel", function(_, step)
            if Suite.IsReadable(step) and type(step) == "number" then
                slider:SetValue(math.max(0, math.min(60, cooldowns:Reminder(slider.setting) + step)))
                Commit()
            end
        end)
        slider:SetScript("OnValueChanged", function(_, value)
            if slider.syncing or not Suite.IsReadable(value) or type(value) ~= "number" or not (value >= 0 and value <= 60) then return end
            -- Dragging past shorter intervals must not deliver a premature alert.
            slider.pending = math.floor(value + 0.5)
            row.value:SetText(cooldowns:ReminderLabel(slider.setting, slider.pending))
        end)
    end
    row.reminder.setting = key
    row.reminder.syncing = true
    row.reminder:SetValue(cooldowns:Reminder(key))
    row.reminder.syncing = nil
    row.reminder:Show()
end

function GUI:FitToScreen()
    if not self.frame then return end
    if InCombatLockdown() then
        Suite.pending.guiScreenFit = function() self:FitToScreen() end
        return
    end
    Suite.pending.guiScreenFit = nil
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    if not Suite.IsReadable(width) or not Suite.IsReadable(height) or type(width) ~= "number" or type(height) ~= "number"
        or width ~= width or height ~= height or width < 320 or height < 240 or width > 100000 or height > 100000 then return end
    local preferred = Suite.db and Suite.db.settingsScale
    if not Suite.IsReadable(preferred) or type(preferred) ~= "number" or not (preferred >= 85 and preferred <= 130) then preferred = 100 end
    -- Give up some scroll area before shrinking the fonts on wide, short
    -- displays. Keep the header, navigation and setup buttons at full size.
    local target = math.min(preferred / 100, (width - 48) / WINDOW_WIDTH)
    local cut = math.min(88, math.max(0, WINDOW_HEIGHT - math.floor((height - 48) / target)))
    local scale = math.min(target, (height - 48) / (WINDOW_HEIGHT - cut))
    if cut ~= (self.heightCut or 0) then
        self:StopScrollDrags()
        self.heightCut = cut
        self.frame:SetHeight(WINDOW_HEIGHT - cut)
        self.body:SetHeight(BODY_HEIGHT - cut)
        if self.page then
            local offset = self.scrollOffset or 0
            self:LayoutNavigation(self.page)
            if self.page == "setup" then self:RefreshSetup() end
            self:LayoutPage(self.page)
            self:ScrollTo(offset)
        end
    end
    if self.frame:GetScale() ~= scale then self:StopScrollDrags(); self.frame:SetScale(scale) end
end

function GUI:RecoverPosition()
    if not self.frame or InCombatLockdown() then return end
    local position = Suite.Windows:CapturePosition(self.frame)
    if not position then return end
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    -- CapturePosition validates the screen geometry and scale before arithmetic.
    local x, y = (position.x + 0.5) * width, (position.y + 0.5) * height
    local halfWidth, halfHeight = WINDOW_WIDTH * position.scale / 2, (WINDOW_HEIGHT - (self.heightCut or 0)) * position.scale / 2
    local top = y + halfHeight
    -- Reopening recovers an unreachable header; dragging itself remains unrestricted.
    if x + halfWidth < 80 or x - halfWidth > width - 80 or top < 24 or top - 76 * position.scale > height - 24 then
        self.frame:ClearAllPoints()
        self.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        Suite.db.guiPosition = {}
    end
end

function GUI:ResetPosition()
    if not Suite.db then return end
    Suite.AfterCombat("guiResetPosition", function()
        self:Initialize()
        self.frame:StopMovingOrSizing()
        Suite.db.guiPosition = {}
        self.frame:ClearAllPoints()
        self.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        self.frame:Show()
        self.frame:Raise()
    end)
end

-- Only store stable page IDs. A preview-only destination stays pinned while
-- the original layout is in use, without redirecting to an unrelated page.
local function ShortcutLabel(id, preview)
    if not Suite.IsReadable(id) or type(id) ~= "string" then return end
    if id == "inventory" then return "Inventory" end
    if id == "characters" then return "Characters" end
    local page = Catalog:Page(id, preview)
    if page and not page.directory then return page.title end
end

local function FavoritePages()
    local list, seen = {}, {}
    for _, id in ipairs(Suite.db.homeFavorites) do
        if ShortcutLabel(id, true) and not seen[id] then
            list[#list + 1], seen[id] = id, true
        end
    end
    return list, seen
end

function GUI:UpdatePageShortcut()
    local id = self.page
    if id == "characters" and Suite.CharacterDashboard.view == "inventory" then id = "inventory" end
    local button = self.favoriteButton
    local visible = ShortcutLabel(id, self:NavigationPreviewEnabled()) ~= nil
    button:SetShown(visible)
    self.homeReview:SetShown(id == "overview")
    self.heading:SetWidth((visible or id == "overview") and CONTENT_WIDTH - 194 or CONTENT_WIDTH)
    if not visible then return end
    local _, pinned = FavoritePages()
    button.route = id
    button.label:SetText(pinned[id] and "Remove from favorites" or "Add to favorites")
    Suite.Theme:StyleAction(button, "normal", pinned[id])
    self.recentPages = self.recentPages or {}
    local recent = self.recentPages
    for i = #recent, 1, -1 do if recent[i] == id then table.remove(recent, i) end end
    table.insert(recent, 1, id)
    recent[4] = nil
end

function GUI:ToggleFavorite()
    if InCombatLockdown() then return end
    local id = self.favoriteButton.route
    if not ShortcutLabel(id, self:NavigationPreviewEnabled()) then return end
    local list, pinned = FavoritePages()
    if pinned[id] then
        for i, value in ipairs(list) do if value == id then table.remove(list, i); break end end
    else
        table.insert(list, 1, id)
    end
    Suite.db.homeFavorites = list
    self:UpdatePageShortcut()
end

function GUI:BuildShortcuts()
    local preview = self:NavigationPreviewEnabled()
    if not self.shortcuts then
        self.shortcuts = CreateFrame("Frame", nil, self.homePanel)
        self.shortcuts:SetPoint("TOPLEFT"); self.shortcuts:SetSize(780, 78)
        self.shortcutRows = {}
        for i, title in ipairs({ "Favorites", "Recent" }) do
            local row = {}
            self.shortcutRows[i] = row
            local top = -(i - 1) * 40
            row.title = Text(self.shortcuts, 13, palette.accent)
            row.title:SetPoint("TOPLEFT", 0, top - 8); row.title:SetSize(124, 18); row.title:SetText(title)
            row.hint = Text(self.shortcuts, 12, palette.muted)
            row.hint:SetPoint("TOPLEFT", 132, top - 8); row.hint:SetSize(640, 18)
            for j = 1, 3 do
                local button = Suite.Theme:ActionButton(self.shortcuts, "", 210, 32)
                row[j] = button
                button:SetPoint("TOPLEFT", 132 + (j - 1) * 219, top)
                button:SetScript("OnClick", function()
                    if self.page ~= "overview" or InCombatLockdown() or not button.route then return end
                    local id = button.route
                    if id == "inventory" or id == "characters" then self:Select("characters", id)
                    else self:Select(id) end
                end)
            end
        end
        self.nextFavorites = Suite.Theme:ActionButton(self.shortcuts, "", 120, 32, function()
            self.favoritePage = self.favoritePage % self.favoritePages + 1
            self:BuildShortcuts()
        end)
        self.nextFavorites:SetPoint("TOPLEFT")
    end
    self.shortcuts:Show()
    for i, list in ipairs({ FavoritePages(), self.recentPages or {} }) do
        local row, available = self.shortcutRows[i], {}
        for _, id in ipairs(list) do
            if ShortcutLabel(id, preview) then available[#available + 1] = id end
        end
        local start = 0
        if i == 1 then
            self.favoritePages = math.max(1, math.ceil(#available / 3))
            self.favoritePage = math.min(self.favoritePage or 1, self.favoritePages)
            start = (self.favoritePage - 1) * 3
            self.nextFavorites:SetShown(self.favoritePages > 1)
            self.nextFavorites.label:SetText("Favorites " .. self.favoritePage .. "/" .. self.favoritePages .. " ›")
            row.title:SetShown(self.favoritePages == 1)
        end
        row.hint:SetShown(#available == 0)
        row.hint:SetText(i == 2 and "Pages you visit this session appear here."
            or #list > 0 and "Your favorites are in the tabbed layout. Open Appearance to switch."
            or "Choose Add to favorites on a page to keep it here across characters.")
        for j = 1, 3 do
            local button, id = row[j], available[start + j]
            button.route = id
            button:SetShown(id ~= nil)
            if id then button.label:SetText(ShortcutLabel(id, preview)) end
        end
    end
end

local widgetNames = { gold = "Recorded gold", session = "Current session", history = "XP per hour" }

local function HomeOrder()
    local saved, order, seen = Suite.db.homeWidgets, {}, {}
    if Suite.IsReadable(saved) and type(saved) == "table" then
        for i = 1, 3 do
            local key = saved[i]
            if Suite.IsReadable(key) and type(key) == "string" and widgetNames[key] and not seen[key] then
                order[#order + 1], seen[key] = key, true
            end
        end
    end
    return order, seen
end

function GUI:ChooseHomeSummaries(anchor)
    local order, seen = HomeOrder()
    local options = {}
    for _, key in ipairs({ "gold", "session", "history" }) do
        local name = widgetNames[key]
        if seen[key] and order[1] ~= key then
            options[#options + 1] = { label = "Move first · " .. name, value = { key, true } }
        end
        options[#options + 1] = { label = (seen[key] and "Hide · " or "Show · ") .. name, value = { key, not seen[key] } }
    end
    self:Choose(anchor, options, nil, function(choice)
        local updated = choice[2] and { choice[1] } or {}
        for _, key in ipairs(order) do
            if key ~= choice[1] then updated[#updated + 1] = key end
        end
        Suite.db.homeWidgets = updated
        self:Select("appearance")
    end)
end

local function SessionRate(entry)
    if entry and not entry.timePartial and not entry.xpPartial and not entry.xpPaused and entry.elapsed >= 60 then
        return entry.xp * 3600.0 / entry.elapsed
    end
end

local function HomeSnapshot(card, key)
    if InCombatLockdown() then return "Unavailable", "Reopen outside combat" end
    if key == "gold" then
        local dashboard = Suite.CharacterDashboard
        if not dashboard:Enabled() then return "Recording off", "Open Characters" end
        local _, total, gold, known, limited, scoped = dashboard:Rows("")
        if not scoped or total == 0 then return "No records", "Open Characters" end
        return dashboard:Money(known > 0 and gold or nil),
            known .. " of " .. total .. " balances known" .. (limited and " (limited)" or "")
    end
    local journal = Suite.Journey
    if key == "session" then
        if Suite.Leveling.stoppedAt60 then return "Off at level 60", "Open Leveling Tracker" end
        if not Suite.db.levelingBar then return "Tracking off", "Open Leveling Tracker" end
        local current = Suite.Leveling:Recap("Current")
        if not current then return "No session", "Open Leveling Tracker" end
        return current.xpPartial and "XP incomplete" or journal:Count(current.xp) .. " XP",
            (current.timePartial and "Time incomplete" or journal:Duration(current.elapsed))
            .. (current.goldPartial and "" or "   ·   " .. journal:Money(current.gold) .. " net")
    end
    local history = Suite.Leveling.db and Suite.Leveling.db.history or {}
    local rates, peak = {}, 1
    for i = math.max(1, #history - 5), #history do
        local rate = SessionRate(history[i])
        if rate then rates[#rates + 1], peak = rate, math.max(peak, rate) end
    end
    if #rates == 0 then return "No qualifying runs", "Needs a full minute of tracked XP" end
    for i, rate in ipairs(rates) do
        local bar = card.bars[i]
        bar:SetHeight(math.max(1, 23 * rate / peak))
        bar:Show()
    end
    return "Latest full · " .. journal:Count(rates[#rates]), #rates .. " of last " .. math.min(6, #history)
end

function GUI:BuildHomeSummaries(home)
    self.homeSummaries = self.homeSummaries or {}
    for _, card in ipairs(self.homeSummaries) do card:Hide() end
    if not home then return 0 end
    local order = HomeOrder()
    if #order == 0 then return 0 end
    local pitch = 792 / #order
    for index, key in ipairs(order) do
        local card = self.homeSummaries[index]
        if not card then
            card = Suite.Theme:ActionButton(self.homePanel, "", 252, 86)
            card.label:Hide()
            card.title, card.value, card.detail = Text(card, 12, palette.accent), Text(card, 15, palette.text), Text(card, 12, palette.muted)
            card.title:SetPoint("TOPLEFT", 14, -8)
            card.value:SetPoint("TOPLEFT", 14, -28)
            card.detail:SetPoint("TOPLEFT", 14, -56)
            card.bars = {}
            for i = 1, 6 do
                local bar = card:CreateTexture(nil, "ARTWORK")
                bar:SetColorTexture(unpack(palette.accent))
                bar:SetPoint("BOTTOMRIGHT", -14 - (6 - i) * 14, 12)
                bar:SetWidth(10)
                card.bars[i] = bar
            end
            card:SetScript("OnClick", function(button)
                if InCombatLockdown() then return end
                if button.key == "gold" then self:Select("characters", "characters"); return end
                self.levelingRecord, self.levelingScope, self.levelingLogPage = nil, "Current", 1
                self.levelingView = button.key == "history" and "History" or "Summary"
                self:Select("leveling")
                self:ScrollTo(self.controlsOffset or 0)
            end)
            self.homeSummaries[index] = card
        end
        card.key = key
        card:ClearAllPoints(); card:SetPoint("TOPLEFT", (index - 1) * pitch, -84)
        card:SetSize(pitch - 12, 86)
        for _, bar in ipairs(card.bars) do bar:Hide() end
        local value, detail = HomeSnapshot(card, key)
        card.title:SetText(widgetNames[key])
        card.value:SetSize(pitch - 40, 22); card.value:SetWordWrap(false); card.value:SetText(value)
        card.detail:SetSize(pitch - (card.bars[1]:IsShown() and 130 or 40), 20)
        card.detail:SetWordWrap(false); card.detail:SetText(detail)
        card:Show()
    end
    return 96
end

function GUI:BuildHome(key)
    key = key or "overview"
    if not self.homePanel then
        self.homePanel = CreateFrame("Frame", nil, self.content)
        self.homeCards = {}
    end
    local panel, entries = self.homePanel, {}
    local preview = self:NavigationPreviewEnabled()
    if preview then
        entries = Catalog.previewHome
    elseif key == "overview" then
        for _, group in ipairs(Catalog.groups) do
            if group.key ~= "overview" and not group.direct and not group.utility then entries[#entries + 1] = { group.directory, group.label, group.description } end
        end
    else
        for _, entry in ipairs(Catalog.pageGroup[key].pages) do
            local page = pages[entry[1]]
            entries[#entries + 1] = { entry[1], entry[2], page.cardDescription or page.description }
        end
    end
    local home = key == "overview"
    local extra = self:BuildHomeSummaries(home)
    local top, pitch = home and 88 + extra or 0, home and 98 or 112
    if home then
        self.favoritePage = 1
        self:BuildShortcuts()
    elseif self.shortcuts then self.shortcuts:Hide() end
    panel:SetSize(780, top + math.ceil(#entries / 2) * pitch - (home and 8 or 12))
    if self.homeToolHeading then self.homeToolHeading:Hide() end
    for _, button in ipairs(self.homeToolButtons or {}) do button:Hide() end
    if home then
        if not self.homeToolHeading then
            self.homeToolHeading = Text(panel, 14, palette.text)
            self.homeToolHeading:SetText("Open a tool")
            self.homeToolButtons = {}
            for index, route in ipairs({ "characters", "training", "talents", "macros" }) do
                local button = Suite.Theme:ActionButton(panel, route == "characters" and "Characters & inventory" or Catalog.labels[route], 186, 34)
                button:SetSize(186, 34)
                button:SetScript("OnClick", function()
                    if self.page ~= "overview" or InCombatLockdown() then return end
                    if route == "training" then Suite.ToggleWindow(Suite.Training, nil, nil, self.frame)
                    elseif route == "talents" then Suite.TalentPlanner:Toggle()
                    elseif route == "characters" then self:Select(route, "characters")
                    else self:Select(route) end
                end)
                button.page = route; self.homeToolButtons[index] = button
            end
        end
        local toolsTop = (preview and 288 or 386) + extra
        self.homeToolHeading:ClearAllPoints(); self.homeToolHeading:SetPoint("TOPLEFT", 0, -toolsTop); self.homeToolHeading:Show()
        for index, button in ipairs(self.homeToolButtons) do
            button:ClearAllPoints(); button:SetPoint("TOPLEFT", (index - 1) * 198, -toolsTop - 24)
            button:Show()
        end
        panel:SetHeight(toolsTop + 58)
    end
    panel:Show()
    for _, card in ipairs(self.homeCards) do card:Hide() end
    for index, entry in ipairs(entries) do
        local card = self.homeCards[index]
        if not card then
        card = CreateFrame("Button", nil, panel, "BackdropTemplate")
        Suite.Theme:ButtonFeedback(card)
        Suite.Theme:FlatBackdrop(card, 0.35)
        card:SetBackdropColor(unpack(palette.row))
        card.label = Text(card, 14, palette.text); card.label:SetPoint("TOPLEFT", 18, -17)
        card.label:SetSize(330, 22); card.label:SetWordWrap(false)
        card.help = Text(card, 12, palette.muted); card.help:SetPoint("TOPLEFT", 18, -44)
        card.help:SetSize(346, 42); card.help:SetWordWrap(true); card.help:SetJustifyV("TOP"); card.help:SetText(entry[3])
        card.arrow = Text(card, 16, palette.accent); card.arrow:SetPoint("TOPRIGHT", -16, -16); card.arrow:SetText("›")
        card:SetScript("OnClick", function()
            if InCombatLockdown() then return end
            if card.action then self:Action(card.action, card)
            else
                self:Select(card.page, card.view)
                if card.view == "inventory" then self:FocusInventorySearch() end
            end
        end)
        card:SetScript("OnEnter", function() Suite.Theme:Backdrop(card, 1) end)
        card:SetScript("OnLeave", function() Suite.Theme:Backdrop(card, 0.35) end)
        self.homeCards[index] = card
        end
        card:SetSize(382, home and 90 or 100); card:ClearAllPoints()
        card:SetPoint("TOPLEFT", ((index - 1) % 2) * 398, -top - math.floor((index - 1) / 2) * pitch)
        card.page, card.action, card.view = entry[1], entry.action, entry.view
        card.label:SetText(entry[2]); card.help:SetText(entry[3]); card:Show()
    end
end

function GUI:FocusInventorySearch()
    local search = Suite.CharacterBrowser.search
    if not search or self.page ~= "characters" or Suite.CharacterDashboard.view ~= "inventory" then return end
    self:ScrollTo(0)
    search:SetFocus()
end

function GUI:BuildLevelingLog()
    if self.levelingLogPanel then return end
    if InCombatLockdown() then
        Suite.pending.levelingLogBuild = function()
            if self.page == "leveling" and self.frame:IsShown() then self:BuildLevelingLog(); self:Select("leveling") end
        end
        return
    end
    local width = CONTENT_WIDTH - 36
    local panel = CreateFrame("Frame", nil, self.content)
    panel:SetSize(width, 600)
    self.levelingLogPanel, self.levelingLogRows, self.levelingScopeButtons = panel, {}, {}
    local function Label(parent, size, color, x, y, w, height)
        local text = Text(parent, size, color)
        text:SetPoint("TOPLEFT", x, y); text:SetWidth(w); text:SetHeight(height)
        text:SetWordWrap(true); text:SetJustifyV("TOP")
        return text
    end
    local function Button(label, x, y, width, callback)
        local button = Suite.Theme:ActionButton(panel, label, width, 30, function() if not InCombatLockdown() then callback() end end)
        button:SetPoint("TOPLEFT", x, y)
        return button
    end
    Label(panel, 17, palette.text, 0, -2, width, 22):SetText("Session journal")
    Label(panel, 11, palette.muted, 0, -30, width, 30):SetText("Your progress, rewards and milestones, one session at a time.")
    local scopeWidth = math.min(112, (width - 136) / 3)
    for index, scope in ipairs({ "Current", "Previous", "Overall" }) do
        self.levelingScopeButtons[scope] = Button(scope, (index - 1) * (scopeWidth + 8), -66, scopeWidth, function()
            self.levelingScope, self.levelingRecord, self.levelingLogPage = scope, nil, 1
            if self.levelingView == "History" then self.levelingView = "Summary" end
            self:RefreshLevelingLog()
        end)
    end
    self.levelingNewSession = Button("New session", width - 112, -66, 112, function() Suite.Leveling:ResetSession(); self:RefreshLevelingLog() end)
    self.levelingViewButtons = {}
    local viewWidth = (width - 32) / 5
    for index, view in ipairs({ "Summary", "Loot", "Reputation", "Levels", "History" }) do
        self.levelingViewButtons[view] = Button(view, (index - 1) * (viewWidth + 8), -110, viewWidth, function()
            self.levelingView, self.levelingLogPage = view, 1; self:RefreshLevelingLog()
        end)
    end
    self.levelingJournalTitle = Label(panel, 15, palette.text, 0, -162, width, 23)
    self.levelingJournalSubtitle = Label(panel, 11, palette.muted, 0, -188, width, 32)
    local summary = CreateFrame("Frame", nil, panel); self.levelingSummaryPanel = summary
    summary:SetPoint("TOPLEFT", 0, -230); summary:SetSize(width, 1)
    self.levelingCards = {}
    local columns = width >= 660 and 3 or 2
    local cardWidth = (width - (columns - 1) * 12) / columns
    for index = 1, 6 do
        local card = CreateFrame("Frame", nil, summary, "BackdropTemplate")
        card:SetPoint("TOPLEFT", (index - 1) % columns * (cardWidth + 12), -math.floor((index - 1) / columns) * 78)
        card:SetSize(cardWidth, 66); Fill(card, palette.row)
        card.caption = Label(card, 11, palette.muted, 12, -10, cardWidth - 24, 16)
        card.value = Label(card, 19, palette.text, 12, -32, cardWidth - 24, 26)
        if index == 6 then card.progress = Suite.Theme:Progress(card, cardWidth, 63) end
        self.levelingCards[index] = card
    end
    local detailY = math.ceil(6 / columns) * 78 + 8
    Label(summary, 13, palette.text, 0, -detailY, width, 20):SetText("Adventure & gold")
    self.levelingDetailTop = detailY + 31
    self.levelingDetails = {}
    local labelWidth = math.floor(width * 0.34)
    for index = 1, 9 do
        local row = { label = Label(summary, 11, palette.muted, 0, -self.levelingDetailTop - (index - 1) * 28, labelWidth, 24),
            value = Label(summary, 12, palette.text, labelWidth + 12, -self.levelingDetailTop - (index - 1) * 28, width - labelWidth - 12, 24) }
        self.levelingDetails[index] = row
    end
    self.levelingColumnHeaders = {}
    local function ItemTooltip(row, show)
        local tip = GameTooltip
        if InCombatLockdown() or not Suite.IsReadable(tip) or not tip or type(tip.IsForbidden) ~= "function" then return end
        local ok, forbidden = pcall(tip.IsForbidden, tip)
        if not ok or not Suite.IsReadable(forbidden) or forbidden ~= false then return end
        if show then
            if not row.itemID or type(tip.SetOwner) ~= "function" or type(tip.SetHyperlink) ~= "function" then return end
            pcall(function() tip:SetOwner(row, "ANCHOR_RIGHT"); tip:SetHyperlink("item:" .. row.itemID) end)
        elseif type(tip.GetOwner) == "function" and type(tip.Hide) == "function" then
            local ownerOK, owner = pcall(tip.GetOwner, tip)
            if ownerOK and Suite.IsReadable(owner) and owner == row then tip:Hide() end
        end
    end
    for index = 1, 4 do
        local column = index
        self.levelingColumnHeaders[index] = Button("", 0, -230, 100, function()
            if self.levelingView ~= "Loot" then return end
            local field = ({ "name", "quantity", "value" })[column]
            if not field then return end
            if self.levelingLootSort == field then self.levelingLootDescending = not self.levelingLootDescending
            else self.levelingLootSort, self.levelingLootDescending = field, field ~= "name" end
            self.levelingLogPage = 1; self:RefreshLevelingLog()
        end)
    end
    for index = 1, 6 do
        local row = CreateFrame("Button", nil, panel, "BackdropTemplate")
        Suite.Theme:ButtonFeedback(row)
        row:SetSize(width, 54); Fill(row, palette.row); row.cells = {}
        row.icon = Suite.Items:CreateListIcon(row, 22, 10, -5); row.icon:Hide()
        for cell = 1, 4 do row.cells[cell] = Label(row, 12, palette.text, 12, -8, 100, 18); row.cells[cell]:SetWordWrap(false) end
        row.detail = Label(row, 10, palette.muted, 12, -31, width - 24, 16); row.detail:SetWordWrap(false)
        row.hideTooltip = function() ItemTooltip(row, false) end
        row:SetScript("OnEnter", function()
            if row.number or row.itemID then row:SetBackdropColor(0.09, 0.13, 0.145) end
            ItemTooltip(row, true)
        end)
        row:SetScript("OnLeave", function() Fill(row, palette.row); row.hideTooltip() end)
        row:SetScript("OnHide", row.hideTooltip)
        row:SetScript("OnClick", function()
            if InCombatLockdown() or not row.number then return end
            self.levelingRecord, self.levelingView, self.levelingLogPage = row.number, "Summary", 1; self:RefreshLevelingLog()
        end)
        self.levelingLogRows[index] = row
    end
    self.levelingJournalEmpty = Label(panel, 13, palette.muted, 12, -250, width - 24, 80)
    self.levelingLogBack = Button("Previous page", 0, -626, 112, function()
        self.levelingLogPage = math.max(1, (self.levelingLogPage or 1) - 1); self:RefreshLevelingLog()
    end)
    self.levelingLogNext = Button("Next page", width - 112, -626, 112, function()
        self.levelingLogPage = (self.levelingLogPage or 1) + 1; self:RefreshLevelingLog()
    end)
    self.levelingLogCount = Label(panel, 11, palette.muted, 120, -634, width - 240, 22)
    Suite.Theme:PageWheel(panel, self.levelingLogRows, self.levelingLogBack, self.levelingLogNext, self.levelingLogNext)
    self.levelingLogCount:SetJustifyH("CENTER")
    self.levelingJournalNote = Label(panel, 10, palette.muted, 0, -670, width, 48)
end

function GUI:RefreshLevelingLog()
    if self.page ~= "leveling" or not self.levelingLogPanel then return end
    if InCombatLockdown() then
        Suite.pending.levelingJournalLayout = function()
            if self.page == "leveling" and self.frame:IsShown() then self:RefreshLevelingLog() end
        end
        return
    end
    Suite.pending.levelingJournalLayout = nil
    local feature, journal, panel = Suite.Leveling, Suite.Journey, self.levelingLogPanel
    local width = panel:GetWidth()
    local view, scope = self.levelingView or "Summary", self.levelingScope or "Current"
    local record = self.levelingRecord and feature.db and feature.db.history[self.levelingRecord] or nil
    if record then scope = "Session #" .. self.levelingRecord else self.levelingRecord = nil; record = feature:Recap(scope) end
    for name, button in pairs(self.levelingScopeButtons) do
        local selected = view ~= "History" and not self.levelingRecord and name == scope
        Suite.Theme:StyleAction(button, nil, selected)
    end
    for name, button in pairs(self.levelingViewButtons) do
        Suite.Theme:StyleAction(button, nil, name == view)
    end
    local canRestart = feature.active == true and feature:Enabled()
    self.levelingNewSession:SetEnabled(canRestart)
    self.levelingNewSession.label:SetTextColor(unpack(canRestart and palette.accent or palette.muted))
    local summary, model
    if view == "Summary" then summary = journal:Summary(record, scope)
    else model = journal:Rows(feature, record, scope, view, self.levelingLootSort or "quantity", self.levelingLootDescending ~= false) end
    if summary and not record and feature.stoppedAt60 then
        summary.note = "Tracking stops at level 60. Turn off Stop tracking at level 60 to resume."
    end
    local rows = model and model.rows or {}
    local pages = math.max(1, math.ceil(#rows / 6))
    self.levelingLogPage = math.max(1, math.min(self.levelingLogPage or 1, pages))
    local visible = math.min(6, math.max(0, #rows - (self.levelingLogPage - 1) * 6))
    local detailCount = summary and #summary.details or 0
    local detailHeights, detailHeight = {}, 0
    self.levelingSummaryPanel:SetShown(summary ~= nil and record ~= nil)
    self.levelingJournalTitle:SetText(summary and summary.title or view == "History" and "Session history" or scope .. " · " .. view)
    self.levelingJournalSubtitle:SetText(summary and summary.subtitle or model.title)
    self.levelingJournalEmpty:SetShown(summary and record == nil or model ~= nil and #rows == 0)
    self.levelingJournalEmpty:SetText(model and model.empty or "Turn on the Leveling tracker to begin. Existing sessions remain available in History.")
    if summary then
        for index, card in ipairs(self.levelingCards) do
            local data = summary.cards[index]
            card:SetShown(data ~= nil)
            if data then
                card.caption:SetText(data[1]); card.value:SetText(data[2])
                if card.progress then
                    card.progress:Update(scope ~= "Overall" and summary.progressXP, record and record.maxXP)
                end
                local size = #data[2] > math.floor((card:GetWidth() - 24) / 10) and 13 or 19
                Suite.Theme:Font(card.value, size)
                card.value:SetTextColor(unpack(data[3] == "negative" and { 1, 0.52, 0.45 } or palette.text))
            end
        end
        for index, row in ipairs(self.levelingDetails) do
            local data = summary.details[index]
            row.label:SetShown(data ~= nil); row.value:SetShown(data ~= nil)
            row.label:SetText(data and data[1] or ""); row.value:SetText(data and data[2] or "")
            if data then
                local measured = row.value.GetStringHeight and row.value:GetStringHeight()
                local height = Suite.IsReadable(measured) and type(measured) == "number" and measured == measured
                    and measured > 0 and measured < 96 and math.max(24, math.ceil(measured)) or 24
                detailHeights[index] = height; detailHeight = detailHeight + height + 4
            end
        end
    end
    local layout = view .. ":" .. visible .. ":" .. detailCount .. ":" .. tostring(record ~= nil) .. ":" .. table.concat(detailHeights, ",")
    local changed = self.levelingJournalLayout ~= layout
    self.levelingJournalLayout = layout
    for index, header in ipairs(self.levelingColumnHeaders) do
        local title = model and model.headers[index]
        header:SetShown(title ~= nil and #rows > 0); header:SetEnabled(view == "Loot")
        header.label:SetText(title or "")
    end
    for index, row in ipairs(self.levelingLogRows) do
        local data = rows[(self.levelingLogPage - 1) * 6 + index]
        local itemID = data and data.id or nil
        if row.itemID ~= itemID then row.hideTooltip() end
        row.itemID = itemID
        row.icon:SetShown(itemID ~= nil)
        if itemID then Suite.Items:SetListIcon(row.icon, itemID) end
        row:SetShown(data ~= nil); row.number = data and data.number or nil
        row.detail:SetText(data and data.detail or "")
        Fill(row, palette.row)
        for cell, text in ipairs(row.cells) do
            text:SetShown(data ~= nil and data.cells[cell] ~= nil)
            text:SetText(data and data.cells[cell] or "")
            text:SetTextColor(unpack(data and cell == #data.cells and data.tone == "negative" and { 1, 0.52, 0.45 }
                or data and cell == #data.cells and data.tone == "positive" and { 0.48, 0.86, 0.62 } or palette.text))
        end
    end
    if changed then
        if model then
            local x = 0
            for cell, fraction in ipairs(model.widths) do
                local columnWidth = width * fraction
                local header = self.levelingColumnHeaders[cell]
                header:ClearAllPoints(); header:SetPoint("TOPLEFT", x, -230); header:SetWidth(columnWidth - 4)
                header.label:ClearAllPoints(); header.label:SetPoint("LEFT", cell == 1 and view == "Loot" and 40 or 12, 0); header.label:SetWidth(columnWidth - (cell == 1 and view == "Loot" and 56 or 28))
                header.label:SetJustifyH(cell == 1 and "LEFT" or "RIGHT")
                for index, row in ipairs(self.levelingLogRows) do
                    row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -270 - (index - 1) * 62)
                    local text = row.cells[cell]
                    text:ClearAllPoints(); text:SetPoint("TOPLEFT", x + (cell == 1 and view == "Loot" and 40 or 12), -8)
                    text:SetWidth(columnWidth - (cell == 1 and view == "Loot" and 52 or 24))
                    text:SetJustifyH(cell == 1 and "LEFT" or "RIGHT")
                end
                x = x + columnWidth
            end
        elseif summary and record then
            local offset, labelWidth = 0, math.floor(width * 0.34)
            for index = 1, detailCount do
                local row, height = self.levelingDetails[index], detailHeights[index]
                row.label:ClearAllPoints(); row.label:SetPoint("TOPLEFT", 0, -self.levelingDetailTop - offset)
                row.value:ClearAllPoints(); row.value:SetPoint("TOPLEFT", labelWidth + 12, -self.levelingDetailTop - offset)
                row.value:SetHeight(height); offset = offset + height + 4
            end
            self.levelingSummaryPanel:SetHeight(self.levelingDetailTop + detailHeight)
        end
        local bottom = summary and record and 230 + self.levelingDetailTop + detailHeight
            or model and (#rows > 0 and 270 + visible * 62 or 350) or 350
        if not summary and pages > 1 then
            self.levelingLogBack:ClearAllPoints(); self.levelingLogBack:SetPoint("TOPLEFT", 0, -bottom)
            self.levelingLogNext:ClearAllPoints(); self.levelingLogNext:SetPoint("TOPLEFT", width - 112, -bottom)
            self.levelingLogCount:ClearAllPoints(); self.levelingLogCount:SetPoint("TOPLEFT", 120, -bottom - 8)
            bottom = bottom + 44
        end
        self.levelingJournalNote:ClearAllPoints(); self.levelingJournalNote:SetPoint("TOPLEFT", 0, -bottom - 12)
        panel:SetHeight(bottom + 76)
        self:LayoutPage("leveling"); self:ScrollTo(self.scrollOffset or 0)
    end
    local navigation = not summary and pages > 1
    self.levelingLogBack:SetShown(navigation); self.levelingLogNext:SetShown(navigation); self.levelingLogCount:SetShown(navigation)
    self.levelingLogBack:SetEnabled(self.levelingLogPage > 1); self.levelingLogNext:SetEnabled(self.levelingLogPage < pages)
    self.levelingLogCount:SetText(self.levelingLogPage .. " / " .. pages)
    local note = summary and summary.note or model.note
    if summary and record and scope == "Current" then
        local previous = feature:Recap("Previous")
        local function Rate(entry)
            local rate = SessionRate(entry)
            if rate then return journal:Count(rate) end
        end
        local currentRate, previousRate = Rate(record), Rate(previous)
        if currentRate and previousRate then
            note = "XP per hour    Current " .. currentRate .. "    ·    Previous " .. previousRate .. "\n" .. note
        end
    end
    self.levelingJournalNote:SetText(note)
    for _, row in ipairs(self.levelingLogRows) do if row:IsShown() then
        for _, text in ipairs(row.cells) do if text:IsShown() then
            Suite.Theme:Font(text, 12)
            local measured = text.GetUnboundedStringWidth and text:GetUnboundedStringWidth()
            if Suite.IsReadable(measured) and type(measured) == "number" and measured == measured
                and measured > text:GetWidth() and measured < 10000 then
                Suite.Theme:Font(text, math.max(9, math.floor(12 * text:GetWidth() / measured)))
            end
        end end
    end end
end

function GUI:BuildAppearance()
    if self.appearancePanel then return end
    local panel = CreateFrame("Frame", nil, self.content)
    panel:SetSize(CONTENT_WIDTH - 36, 236)
    self.appearancePanel, self.borderModeControls = panel, {}
    local title = Text(panel, 14, palette.text)
    title:SetPoint("TOPLEFT", 0, -4); title:SetText("Border color")
    local help = Text(panel, 11, palette.muted)
    help:SetPoint("TOPLEFT", 0, -30); help:SetWidth(CONTENT_WIDTH - 40); help:SetHeight(34)
    help:SetText("Choose the default teal, this character's class color, or your own color.\nYour choice follows the active settings profile; class color follows each character.")
    local choiceWidth = (CONTENT_WIDTH - 36 - 24) / 3
    for index, choice in ipairs({ { "default", "Default teal" }, { "class", "My class" }, { "custom", "Custom" } }) do
        local mode = choice[1]
        local button = CreateFrame("Button", nil, panel, "BackdropTemplate")
        Suite.Theme:ButtonFeedback(button)
        button:SetSize(choiceWidth, 38); button:SetPoint("TOPLEFT", (index - 1) * (choiceWidth + 12), -76)
        Suite.Theme:FlatBackdrop(button, 0.35)
        button.label = Text(button, 12, palette.text)
        button.label:SetPoint("CENTER"); button.label:SetText(choice[2])
        button:SetScript("OnClick", function() Suite.Theme:SetMode(mode) end)
        button:SetScript("OnEnter", function() Suite.Theme:Backdrop(button, 1) end)
        button:SetScript("OnLeave", function() self:RefreshAppearance() end)
        self.borderModeControls[mode] = button
    end
    local button = CreateFrame("Button", nil, panel, "BackdropTemplate")
    Suite.Theme:ButtonFeedback(button)
    self.borderColorButton = button
    button:SetSize(206, 38); button:SetPoint("TOPLEFT", 0, -136)
    Suite.Theme:FlatBackdrop(button, 0.65)
    button:SetBackdropColor(unpack(palette.row))
    button.swatch = button:CreateTexture(nil, "ARTWORK")
    button.swatch:SetSize(22, 22); button.swatch:SetPoint("LEFT", 8, 0)
    button.label = Text(button, 12, palette.text)
    button.label:SetPoint("LEFT", 40, 0); button.label:SetText("Choose custom color")
    button:SetScript("OnClick", function() Suite.Theme:OpenPicker() end)
    self.borderColorPreview = Text(panel, 12, palette.text)
    self.borderColorPreview:SetPoint("TOPLEFT", 224, -148)
    local hint = Text(panel, 11, palette.muted)
    hint:SetPoint("TOPLEFT", 0, -194); hint:SetWidth(CONTENT_WIDTH - 40); hint:SetHeight(32)
    hint:SetText("The color wheel previews changes as you choose. Cancel restores your previous choice.\nBorder hover effects and transparency are kept.")
end

function GUI:RefreshAppearance()
    if not self.appearancePanel or not Suite.db then return end
    for mode, button in pairs(self.borderModeControls) do
        local selected = Suite.db.borderColorMode == mode
        button:SetBackdropColor(unpack(selected and Suite.Theme.active or palette.row))
        Suite.Theme:Backdrop(button, selected and 1 or 0.35)
        button.label:SetText((selected and "• " or "") .. ({ default = "Default teal", class = "My class", custom = "Custom" })[mode])
    end
    local r, g, b = Suite.Theme:RGB()
    self.borderColorButton.swatch:SetColorTexture(r, g, b, 1)
    self.borderColorPreview:SetText(string.format("Current: #%02X%02X%02X", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5)))
end

function GUI:BuildCharacterDashboard()
    if self.characterPanel then return end
    if InCombatLockdown() then
        Suite.pending.dashboardBuild = function()
            if self.page == "characters" then self:BuildCharacterDashboard(); self:Select("characters") end
        end
        return
    end
    self.characterPanel = Suite.CharacterDashboard:Build(self.content)
end

local SETUP_STEP_TOP = 77
function GUI:BuildSetup()
    if self.setupPanel then return end
    local width, viewport = (self.contentWidth or CONTENT_WIDTH) - 36, 316
    local panel = CreateFrame("Frame", nil, self.body)
    panel:SetPoint("TOPLEFT", 18, 0)
    panel:SetSize(width, 550)
    self.setupProgress = Suite.Theme:Progress(panel, width, 104)
    self.setupPanel, self.setupCards, self.setupSteps = panel, {}, {}
    local function Button(x, y, width, label, callback)
        local button = Suite.Theme:ActionButton(panel, label, width, 26, callback)
        button.setupX = x
        button:SetPoint("TOPLEFT", x, y)
        return button
    end
    local stepWidth = (width - (#Suite.Setup.pages - 1) * 6) / #Suite.Setup.pages
    for i, page in ipairs(Suite.Setup.pages) do
        local step = Button((i - 1) * (stepWidth + 6), -SETUP_STEP_TOP, stepWidth, i .. "  " .. page.short, function() Suite.Setup:Move(i) end)
        Suite.Theme:Font(step.label, 11, true)
        self.setupSteps[i] = step
    end
    self.setupSuggested = Button(0, -109, 194, "Use suggested choices", function()
        Suite.Setup:ChoosePage(true); self:RefreshSetup()
    end)
    self.setupCurrent = Button(200, -109, 172, "Use current choices", function()
        Suite.Setup:ChoosePage(false); self:RefreshSetup()
    end)
    self.setupCount = Text(panel, 10, palette.muted)
    self.setupCount:SetPoint("TOPRIGHT", -2, -117)
    local choices = self:CreateSuiteScrollFrame(panel)
    choices:SetPoint("TOPLEFT", 0, -143)
    choices:SetSize(width - 30, viewport)
    self.setupChoices = choices
    local choiceChild = CreateFrame("Frame", nil, choices)
    choiceChild:SetSize(width - 30, viewport)
    choices:SetScrollChild(choiceChild)
    self.setupChoiceChild = choiceChild
    local capacity, cardWidth = 0, (width - 38) / 2
    for _, page in ipairs(Suite.Setup.pages) do capacity = math.max(capacity, #page.options) end
    for i = 1, capacity do
        local card = CreateFrame("Button", nil, choiceChild, "BackdropTemplate")
        Suite.Theme:ButtonFeedback(card)
        card:SetSize(cardWidth, 66)
        card:SetPoint("TOPLEFT", (i - 1) % 2 * (cardWidth + 8), -math.floor((i - 1) / 2) * 70)
        Fill(card, palette.row)
        card.label = Text(card, 11, palette.text)
        card.label:SetPoint("TOPLEFT", 9, -7)
        card.label:SetSize(cardWidth - 78, 17)
        card.value = Text(card, 10, palette.accent)
        card.value:SetPoint("TOPRIGHT", -9, -8)
        card.help = Text(card, 10, palette.muted)
        card.help:SetPoint("TOPLEFT", 9, -25)
        card.help:SetSize(cardWidth - 18, 34)
        card.help:SetWordWrap(true)
        card.help:SetJustifyV("TOP")
        card:SetScript("OnEnter", function() card:SetBackdropColor(0.09, 0.13, 0.145) end)
        card:SetScript("OnLeave", function() Fill(card, palette.row) end)
        card:EnableMouseWheel(true)
        card:SetScript("OnMouseWheel", choices:GetScript("OnMouseWheel"))
        card:SetScript("OnClick", function()
            local option = card.option
            if not option or not Suite.Setup.draft then return end
            local value = Suite.Setup.draft[option.key]
            if option.choices then
                local options, draft = {}, Suite.Setup.draft
                for _, choice in ipairs(option.choices) do options[#options+1]={value=choice,label=option.labels[choice]} end
                self:Choose(card,options,value,function(selected)
                    if Suite.Setup.draft~=draft or card.option~=option then return end
                    Suite.Setup:Stage(option.key,selected);self:RefreshSetup()
                end)
            else Suite.Setup:Stage(option.key, not value) end
            self:RefreshSetup()
        end)
        self.setupCards[i] = card
    end
    local scroll = self:CreateSuiteScrollFrame(panel)
    scroll:SetPoint("TOPLEFT", 0, -143)
    scroll:SetSize(width - 30, viewport)
    self.setupReview = scroll
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(width - 30, viewport)
    scroll:SetScrollChild(child)
    self.setupReviewChild = child
    self.setupReviewText = Text(child, 11, palette.text)
    self.setupReviewText:SetPoint("TOPLEFT", 10, -8)
    self.setupReviewText:SetWidth(width - 50)
    self.setupReviewText:SetWordWrap(true)
    self.setupReviewText:SetJustifyV("TOP")
    self.setupTip = Text(panel, 10, palette.muted)
    self.setupTip:SetPoint("TOPLEFT", 0, -467)
    self.setupTip:SetSize(width, 38)
    self.setupTip:SetJustifyV("TOP")
    self.setupBack = Button(0, -512, 88, "Back", function() Suite.Setup:Move(Suite.Setup.page - 1) end)
    self.setupLater = Button(94, -512, 110, "Later", function() self:Select("overview") end)
    self.setupOverlap = Button(214, -512, 152, "Review overlaps", function()
        Suite.FeatureReview:Toggle("overlaps", self.frame, Suite.Setup.draft)
    end)
    self.setupNext = Button(width - 174, -512, 174, "Next", function()
        if Suite.Setup.page == #Suite.Setup.pages then Suite.Setup:Finish()
        else Suite.Setup:Move(Suite.Setup.page + 1) end
    end)
end

function GUI:RefreshSetup()
    local setup = Suite.Setup
    if self.page ~= "setup" or not self.setupPanel or not setup.draft then return end
    local cut = self.heightCut or 0
    local viewport = 316 - cut
    self.setupPanel:SetHeight(550 - cut)
    self.setupChoices:SetHeight(viewport); self.setupReview:SetHeight(viewport)
    self.setupTip:ClearAllPoints(); self.setupTip:SetPoint("TOPLEFT", 0, -467 + cut)
    for _, button in ipairs({ self.setupBack, self.setupLater, self.setupOverlap, self.setupNext }) do
        button:ClearAllPoints(); button:SetPoint("TOPLEFT", button.setupX, -512 + cut)
    end
    local page = setup.pages[setup.page]
    local review = setup.page == #setup.pages
    self.heading:SetText(page.title)
    self.description:SetText(page.description)
    self.note:SetText("Step " .. setup.page .. " of " .. #setup.pages .. "  ·  Choices apply only when you finish.  ·  /wfs setup")
    if self.setupDisplayedDraft ~= setup.draft or self.setupDisplayedPage ~= setup.page then
        for _, scroll in ipairs({ self.setupChoices, self.setupReview }) do
            scroll.suiteOffset = 0
            scroll:SetVerticalScroll(0)
        end
        self.setupDisplayedDraft, self.setupDisplayedPage = setup.draft, setup.page
    end
    for i, step in ipairs(self.setupSteps) do
        Fill(step, i == setup.page and Suite.Theme.active or palette.row)
        step.label:SetTextColor(unpack(i == setup.page and palette.accent or palette.muted))
    end
    self.setupSuggested:SetShown(not review)
    self.setupCurrent:SetShown(not review)
    self.setupChoices:SetShown(not review)
    self.setupReview:SetShown(review)
    local choiceHeight = math.max(viewport, math.ceil(#page.options / 2) * 70)
    self.setupChoiceChild:SetHeight(choiceHeight)
    self.setupChoices.suiteMaximum = choiceHeight - viewport
    self.setupChoices.suiteOffset = math.min(self.setupChoices.suiteOffset, self.setupChoices.suiteMaximum)
    self.setupChoices:SetVerticalScroll(self.setupChoices.suiteOffset)
    self:SyncScrollBar(self.setupChoices)
    local count, summary = 0, {}
    for i = 1, #setup.pages - 1 do
        local changes = setup:Changes(i)
        count = count + #changes
        summary[#summary + 1] = "|cff68d5bf" .. i .. "  " .. setup.pages[i].short .. "|r\n"
            .. (#changes > 0 and table.concat(changes, "\n") or "Keep current choices.")
    end
    self.setupProgress:Update(setup.page, #setup.pages)
    self.setupCount:SetText(count .. (count == 1 and " change" or " changes"))
    for i, card in ipairs(self.setupCards) do
        local option = page.options[i]
        card.option = option
        card:SetShown(option ~= nil)
        if option then
            local value = setup.draft[option.key]
            local available = not option.native or setup:AutoLoot() ~= nil
            card:SetEnabled(available)
            card.label:SetText(option.label)
            card.value:SetText(not available and "N/A" or option.choices and option.labels[value] or (value and "ON" or "OFF"))
            card.value:SetTextColor(unpack(available and (option.choices or value) and palette.accent or palette.muted))
            card.help:SetText(available and option.help or "Change this in Options > Controls.\nThe game setting stays unchanged.")
        end
    end
    if review then
        summary[#summary + 1] = Suite.FeatureReview:SetupSummary(setup.draft)
        self.setupReviewText:SetText(table.concat(summary, "\n\n"))
        self.setupReviewText:SetHeight(0)
        local height = self.setupReviewText:GetStringHeight()
        if Suite.IsReadable(height) and type(height) == "number" and height >= 0 and height < math.huge then
            self.setupReviewText:SetHeight(height)
            self.setupReviewChild:SetHeight(math.max(viewport, height + 16))
            self.setupReview.suiteMaximum = math.max(0, height + 16 - viewport)
            self.setupReview.suiteOffset = math.min(self.setupReview.suiteOffset, self.setupReview.suiteMaximum)
            self.setupReview:SetVerticalScroll(self.setupReview.suiteOffset)
            self:SyncScrollBar(self.setupReview)
        end
    end
    self.setupTip:SetText(setup.message or (review and InCombatLockdown()
        and "Apply setup after combat ends. Your choices are still staged." or page.tip))
    self.setupTip:SetTextColor(unpack(setup.message and palette.gold or palette.muted))
    if Suite.FeatureReview.preview == setup.draft then Suite.FeatureReview:Apply() end
    self.setupBack:SetEnabled(setup.page > 1)
    self.setupNext:SetEnabled(not review or not InCombatLockdown())
    self.setupNext.label:SetText(review and "Apply setup" or "Next")
end

function GUI:BuildCastbars()
    if self.castbarPanel then return end
    if InCombatLockdown() then
        Suite.pending.castbarBuild = function()
            if self.page == "castbars" and self.frame:IsShown() then self:BuildCastbars(); self:RefreshCastbars(); self:LayoutPage("castbars") end
        end
        return
    end
    local panel = CreateFrame("Frame", nil, self.content)
    self.castbarPanel, self.castbarKey, self.castbarFields, self.castbarTabs = panel, "player", {}, {}
    panel:SetSize(514, 302)
    local function Button(x, y, width, label, callback)
        local button = Suite.Theme:ActionButton(panel, label, width, 32, callback)
        button:SetPoint("TOPLEFT", x, -y)
        return button
    end
    for index, key in ipairs(Suite.Castbars.order) do
        self.castbarTabs[key] = Button((index - 1) * 176, 0, 162, key:sub(1,1):upper() .. key:sub(2), function()
            Suite.Castbars:StopPreview(); self.castbarKey = key; self.castbarMessage = nil; self:RefreshCastbars()
        end)
    end
    self.castbarReset = Button(0, 46, 244, "Reset to native size", function()
        if InCombatLockdown() then return end
        Suite.Castbars:Reset(self.castbarKey); self.castbarMessage = nil; self:RefreshCastbars()
    end)
    self.castbarPreviewButton = Button(264, 46, 244, "Preview native castbar", function()
        if Suite.Castbars.preview then Suite.Castbars:StopPreview(); self.castbarMessage = "Preview stopped."
        else local _, message = Suite.Castbars:Preview(self.castbarKey); self.castbarMessage = message end
        self:RefreshCastbars()
    end)
    for index, spec in ipairs({ { "width", "Width", 80, 600 }, { "height", "Height", 8, 60 } }) do
        local key, label, low, high = unpack(spec)
        local x = (index - 1) * 264
        local caption = Text(panel, 12, palette.text); caption:SetPoint("TOPLEFT", x, -103); caption:SetText(label .. " (" .. low .. "–" .. high .. ")")
        local input = CreateFrame("EditBox", nil, panel, "BackdropTemplate")
        input:SetSize(70, 26); input:SetPoint("TOPLEFT", x+174, -96)
        input:SetJustifyH("RIGHT"); input:SetTextInsets(6, 6, 0, 0); input:SetTextColor(unpack(palette.text))
        Suite.Theme:Font(input, 12); input:SetAutoFocus(false); input:SetNumeric(true); input:SetMaxLetters(3)
        local slider = CreateFrame("Slider", nil, panel)
        slider:SetSize(244, 20); slider:SetPoint("TOPLEFT", x, -136); slider:SetOrientation("HORIZONTAL")
        slider:SetMinMaxValues(low, high); slider:SetValueStep(1); slider:SetObeyStepOnDrag(true); slider:EnableMouse(true); slider:EnableMouseWheel(true)
        slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
        slider:GetThumbTexture():SetSize(10, 16); slider:GetThumbTexture():SetColorTexture(unpack(palette.accent))
        local track = slider:CreateTexture(nil, "BACKGROUND"); track:SetHeight(3)
        track:SetPoint("LEFT", 5, 0); track:SetPoint("RIGHT", -5, 0); track:SetColorTexture(0.17, 0.25, 0.29)
        local function Commit(value)
            if InCombatLockdown() or self.castbarSyncing or not Suite.IsReadable(value) or type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return end
            Suite.Castbars:Set(self.castbarKey, key, math.max(low, math.min(high, math.floor(value+0.5))))
            self.castbarMessage = nil; self:RefreshCastbars()
        end
        input:SetScript("OnEnterPressed", function() local value = input:GetText(); Commit(Suite.IsReadable(value) and tonumber(value)); input:ClearFocus() end)
        input:SetScript("OnEditFocusLost", function()
            if not input.suiteEdited then return end
            input.suiteEdited = nil
            local value = input:GetText(); Commit(Suite.IsReadable(value) and tonumber(value))
        end)
        input:SetScript("OnTextChanged", function(_, userInput)
            if InCombatLockdown() or self.castbarSyncing or not Suite.IsReadable(userInput) or userInput ~= true then return end
            input.suiteEdited = true
            local text = input:GetText()
            local value = Suite.IsReadable(text) and tonumber(text)
            -- Leave partial input alone; valid typed dimensions take effect live,
            -- just like dragging the slider, without requiring Enter first.
            if not Suite.IsReadable(value) or type(value) ~= "number" or value < low or value > high or value ~= math.floor(value) then return end
            Suite.Castbars:Set(self.castbarKey, key, value)
            self.castbarSyncing = true; slider:SetValue(value); self.castbarSyncing = nil
            self.castbarMessage = nil; self.castbarMatch.label:SetText("Match size to: Manual")
            self.castbarStatus:SetText(Suite.Castbars:SizeStatus(self.castbarKey) or "Size updated.")
        end)
        input:SetScript("OnEscapePressed", function() self:RefreshCastbars(); input:ClearFocus() end)
        Suite.Theme:Field(input)
        slider:SetScript("OnValueChanged", function(_, value) Commit(value) end)
        slider:SetScript("OnMouseWheel", function(_, direction)
            if Suite.IsReadable(direction) and type(direction) == "number" and math.abs(direction) == 1 then Commit(Suite.Castbars:DisplayOptions(self.castbarKey)[key] + direction) end
        end)
        self.castbarFields[key] = { input=input, slider=slider }
    end
    self.castbarMatch = Button(0, 177, 508, "", function()
        local selected = self.castbarKey
        local options = {{value="manual",label="Manual"}}
        for _, key in ipairs(Suite.Castbars.order) do
            if key ~= selected then options[#options+1] = {value=key,label=key:sub(1,1):upper() .. key:sub(2)} end
        end
        self:Choose(self.castbarMatch, options, Suite.Castbars:Options(selected).match, function(source)
            if self.castbarKey ~= selected then return end
            local ok = Suite.Castbars:SetMatch(selected, source)
            self.castbarMessage = not ok and "Choose a match source without a loop." or nil
            self:RefreshCastbars()
        end)
    end)
    local help = Text(panel, 11, palette.muted); help:SetPoint("TOPLEFT", 0, -225); help:SetSize(514, 36); help:SetJustifyV("TOP")
    help:SetText("Matched sizes follow the selected bar. Editing a dimension switches to Manual. Reset restores native size.")
    self.castbarStatus = Text(panel, 11, palette.muted); self.castbarStatus:SetPoint("TOPLEFT", 0, -273); self.castbarStatus:SetSize(514, 36); self.castbarStatus:SetJustifyV("TOP")
    panel:SetScript("OnHide", function() Suite.Castbars:StopPreview(); for _, field in pairs(self.castbarFields) do field.input:ClearFocus() end end)
end
function GUI:RefreshCastbars()
    if not self.castbarPanel then return end
    local settings = Suite.Castbars:DisplayOptions(self.castbarKey)
    self.castbarSyncing = true
    for key, field in pairs(self.castbarFields) do field.input.suiteEdited = nil; field.input:SetText(tostring(settings[key])); field.slider:SetValue(settings[key]) end
    self.castbarSyncing = nil
    for key, tab in pairs(self.castbarTabs) do Suite.Theme:StyleAction(tab, "normal", key == self.castbarKey) end
    self.castbarMatch.label:SetText("Match size to: " .. (settings.match == "manual" and "Manual" or settings.match:sub(1,1):upper() .. settings.match:sub(2)))
    self.castbarPreviewButton.label:SetText(Suite.Castbars.preview and "Stop preview" or "Preview native castbar")
    self.castbarStatus:SetText(Suite.Castbars:SizeStatus(self.castbarKey) or self.castbarMessage or (settings.enabled and "Custom size applied." or "Using native size."))
end

function GUI:BuildProgress()
    if self.progressPanel then return end
    local panel = CreateFrame("Frame", nil, self.content)
    self.progressPanel, self.progressControls, self.progressFields = panel, {}, {}
    panel:SetPoint("TOPLEFT", 0, -314); panel:SetSize(514, 194)
    local heading = Text(panel, 14, palette.text)
    heading:SetPoint("TOPLEFT"); heading:SetText("Progress bar options")
    local function Button(key, label, x, y, callback)
        local button = Suite.Theme:ActionButton(panel, "", 244, 34, function() callback(); self:RefreshProgress() end)
        self.progressControls[key] = { button = button, label = label }
        button:SetPoint("TOPLEFT", x, -y)
    end
    local function Toggle(key)
        return function() Suite.Set(key, not (Suite.IsReadable(Suite.db[key]) and Suite.db[key] == true)) end
    end
    Button("progressBarValues", "Always show values", 0, 24, Toggle("progressBarValues"))
    Button("progressBarSegments", "Lines", 264, 24, function()
        local current=Suite.db.progressBarSegments and Suite.HUDSkin:SegmentPercent() or 0
        self:Choose(self.progressControls.progressBarSegments.button,{{value=0,label="None"},{value=10,label="10% (10 bubbles)"},{value=5,label="5% (20 bubbles)"}},current,function(value)
            if value>0 then Suite.db.progressBarSegmentPercent=value end
            Suite.Set("progressBarSegments",value>0);self:RefreshProgress()
        end)
    end)
    Button("progressBarCustomSize", "Custom size", 0, 64, Toggle("progressBarCustomSize"))
    Button("reset", "Use Edit Mode size", 264, 64, function() Suite.Set("progressBarCustomSize", false) end)
    local function Field(key, label, x, low, high)
        local caption = Text(panel, 12, palette.text)
        caption:SetPoint("TOPLEFT", x, -111); caption:SetText(label)
        local input = CreateFrame("EditBox", nil, panel, "BackdropTemplate")
        input:SetPoint("TOPLEFT", x + 174, -104); input:SetSize(70, 24)
        Suite.Theme:Font(input, 12); input:SetTextColor(unpack(palette.text))
        input:SetAutoFocus(false); input:SetNumeric(true); input:SetMaxLetters(4)
        input:SetJustifyH("RIGHT"); input:SetTextInsets(6, 6, 0, 0)
        local slider = CreateFrame("Slider", nil, panel)
        self.progressFields[key] = { input = input, slider = slider }
        slider:SetPoint("TOPLEFT", x, -137); slider:SetSize(244, 20)
        slider:SetOrientation("HORIZONTAL"); slider:SetMinMaxValues(low, high)
        slider:SetValueStep(1); slider:SetObeyStepOnDrag(true)
        slider:EnableMouse(true); slider:EnableMouseWheel(true)
        slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
        local thumb = slider:GetThumbTexture()
        if thumb then thumb:SetSize(10, 16); thumb:SetColorTexture(unpack(palette.accent)) end
        local track = slider:CreateTexture(nil, "BACKGROUND")
        track:SetPoint("LEFT", 5, 0); track:SetPoint("RIGHT", -5, 0)
        track:SetHeight(3); track:SetColorTexture(0.17, 0.25, 0.29)
        local function Commit(value)
            if not self.progressSyncing and Suite.IsReadable(value) and type(value) == "number"
                and value == value and math.abs(value) ~= math.huge then
                value = math.max(low, math.min(high, math.floor(value + 0.5)))
                if not Suite.IsReadable(Suite.db[key]) or Suite.db[key] ~= value then Suite.Set(key, value) end
            end
            self:RefreshProgress()
        end
        local function CommitInput()
            local value = input:GetText()
            Commit(Suite.IsReadable(value) and type(value) == "string" and tonumber(value) or nil)
        end
        input:SetScript("OnEnterPressed", function() CommitInput(); input:ClearFocus() end)
        input:SetScript("OnEditFocusLost", CommitInput)
        Suite.Theme:Field(input)
        input:SetScript("OnEscapePressed", function() self:RefreshProgress(); input:ClearFocus() end)
        slider:SetScript("OnValueChanged", function(_, value) if not self.progressSyncing then Commit(value) end end)
        slider:SetScript("OnMouseWheel", function(_, direction)
            if not Suite.IsReadable(direction) or type(direction) ~= "number" or direction ~= direction
                or math.abs(direction) == math.huge then return end
            local width, height = Suite.HUDSkin:Options()
            Commit((key == "progressBarWidth" and width or height) + direction)
        end)
    end
    Field("progressBarWidth", "Width (120–1600)", 0, 120, 1600)
    Field("progressBarHeight", "Thickness (6–40)", 264, 6, 40)
    local help = Text(panel, 10, palette.muted)
    help:SetPoint("TOPLEFT", 0, -168); help:SetSize(508, 36); help:SetJustifyV("TOP")
    help:SetText("Choose None, 10% or 5% lines from the menu.\nType a size and press Enter, or use sliders. Your Edit Mode position is kept.")
end
function GUI:RefreshProgress()
    if not self.progressPanel then return end
    for key, control in pairs(self.progressControls) do
        local active = Suite.IsReadable(Suite.db[key]) and Suite.db[key] == true
        if key == "progressBarSegments" then
            control.button.label:SetText(active and ("Lines: " .. Suite.HUDSkin:SegmentPercent() .. "%") or "Lines: None")
        else control.button.label:SetText(control.label .. (key ~= "reset" and (active and ": On" or ": Off") or "")) end
    end
    local width, height = Suite.HUDSkin:Options()
    self.progressSyncing = true
    for key, field in pairs(self.progressFields) do
        local value = key == "progressBarWidth" and width or height
        field.input:SetText(tostring(value)); field.slider:SetValue(value)
    end
    self.progressSyncing = nil
end

function GUI:BuildProcSize(panel)
    local heading = Text(panel, 14, palette.text)
    heading:SetPoint("TOPLEFT"); heading:SetText("Proc popup icon size")
    self.procSizeLabel = Text(panel, 13, palette.accent)
    self.procSizeLabel:SetPoint("TOPRIGHT", -10, 0)
    local slider = CreateFrame("Slider", nil, panel)
    self.procSizeSlider = slider
    slider:SetPoint("TOPLEFT", 0, -30); slider:SetSize(504, 20)
    slider:SetOrientation("HORIZONTAL"); slider:SetMinMaxValues(24, 128)
    slider:SetValueStep(1); slider:SetObeyStepOnDrag(true)
    slider:EnableMouse(true); slider:EnableMouseWheel(true)
    slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local thumb = slider:GetThumbTexture()
    if thumb then thumb:SetSize(10, 16); thumb:SetColorTexture(unpack(palette.accent)) end
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", 5, 0); track:SetPoint("RIGHT", -5, 0)
    track:SetHeight(3); track:SetColorTexture(0.17, 0.25, 0.29)
    slider:SetScript("OnValueChanged", function(_, value)
        if self.procSizeSyncing or InCombatLockdown() or not Suite.IsReadable(value) or type(value) ~= "number"
            or value ~= value or math.abs(value) == math.huge then return end
        Suite.ProcAlerts:SetPreview(true)
        Suite.ProcAlerts:SetIconSize(value)
        self:RefreshProcSize()
    end)
    slider:SetScript("OnMouseWheel", function(_, direction)
        if InCombatLockdown() or not Suite.IsReadable(direction) or type(direction) ~= "number"
            or direction ~= direction or math.abs(direction) == math.huge then return end
        slider:SetValue(math.max(24, math.min(128, Suite.ProcAlerts:IconSize() + direction)))
    end)
    local help = Text(panel, 10, palette.muted)
    help:SetPoint("TOPLEFT", 0, -62); help:SetSize(504, 36); help:SetJustifyV("TOP")
    help:SetText("24–128 px. Adjust to show a preview, then drag it into place.\nThe border and spacing follow your size. Adjust outside combat.")
end

function GUI:RefreshProcSize()
    if not self.procSizeSlider or not Suite.db then return end
    local size = Suite.ProcAlerts:IconSize()
    self.procSizeLabel:SetText(size .. " px")
    self.procSizeSyncing = true; self.procSizeSlider:SetValue(size); self.procSizeSyncing = nil
    self.procSizeSlider:SetEnabled(not InCombatLockdown())
end

function GUI:BuildKeybinds()
    if self.keybindPanel then return end
    local container = CreateFrame("Frame", nil, self.content)
    self.keybindPanel, self.keybindControls = container, {}
    container:SetPoint("TOPLEFT", 0, -238); container:SetSize(514, 276)
    self.procPanel = CreateFrame("Frame", nil, self.content)
    self.procPanel:SetSize(514, 90)
    self:BuildProcSize(self.procPanel)
    local panel = CreateFrame("Frame", nil, container)
    panel:SetPoint("TOPLEFT", 0, 0); panel:SetSize(514, 276)
    local heading = Text(panel, 14, palette.text)
    heading:SetPoint("TOPLEFT"); heading:SetText("Keybind labels")
    local function Button(key, x, y, callback)
        local button = Suite.Theme:ActionButton(panel, "", 244, 34, function() callback(); self:RefreshKeybinds() end)
        self.keybindControls[key] = button
        button:SetPoint("TOPLEFT", x, -y)
    end
    local function Toggle(key)
        return function() Suite.Set(key, not (Suite.IsReadable(Suite.db[key]) and Suite.db[key] == true)) end
    end
    Button("shortKeybinds", 0, 28, Toggle("shortKeybinds"))
    Button("keybindFontStyle", 264, 28, Toggle("keybindFontStyle"))
    local function Choose(key, order, definitions, selected, anchor)
        local options={};for _,value in ipairs(order) do options[#options+1]={value=value,label=definitions[value].label} end
        self:Choose(anchor,options,selected,function(value) Suite.Set(key,value);self:RefreshKeybinds() end)
    end
    Button("font", 0, 76, function()
        local font = Suite.Keybinds:Options()
        Choose("keybindFont", Suite.Keybinds.fontOrder, Suite.Keybinds.fonts, font, self.keybindControls.font)
    end)
    Button("outline", 264, 76, function()
        local _, _, outline = Suite.Keybinds:Options()
        Choose("keybindOutline", Suite.Keybinds.outlineOrder, Suite.Keybinds.outlines, outline, self.keybindControls.outline)
    end)
    Button("keybindBold", 264, 132, Toggle("keybindBold"))
    self.keybindSizeLabel = Text(panel, 12, palette.text)
    self.keybindSizeLabel:SetPoint("TOPLEFT", 0, -128)
    local slider = CreateFrame("Slider", nil, panel)
    self.keybindSizeSlider = slider
    slider:SetPoint("TOPLEFT", 0, -155); slider:SetSize(244, 20)
    slider:SetOrientation("HORIZONTAL"); slider:SetMinMaxValues(8, 24)
    slider:SetValueStep(1); slider:SetObeyStepOnDrag(true)
    slider:EnableMouse(true); slider:EnableMouseWheel(true)
    slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local thumb = slider:GetThumbTexture()
    if thumb then thumb:SetSize(10, 16); thumb:SetColorTexture(unpack(palette.accent)) end
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", 5, 0); track:SetPoint("RIGHT", -5, 0)
    track:SetHeight(3); track:SetColorTexture(0.17, 0.25, 0.29)
    slider:SetScript("OnValueChanged", function(_, value)
        if self.keybindSyncing or not Suite.IsReadable(value) or type(value) ~= "number"
            or value ~= value or math.abs(value) == math.huge then return end
        Suite.Set("keybindSize", math.max(8, math.min(24, math.floor(value + 0.5))))
        self:RefreshKeybinds()
    end)
    slider:SetScript("OnMouseWheel", function(_, direction)
        if not Suite.IsReadable(direction) or type(direction) ~= "number" or direction ~= direction
            or math.abs(direction) == math.huge then return end
        local _, size = Suite.Keybinds:Options()
        slider:SetValue(math.max(8, math.min(24, size + direction)))
    end)
    local preview = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    preview:SetPoint("TOPLEFT", 0, -194); preview:SetSize(508, 42); Fill(preview, palette.row)
    self.keybindPreview = Text(preview, 12, palette.text)
    self.keybindPreview:SetPoint("LEFT", 12, 0); self.keybindPreview:SetWidth(484)
    local help = Text(panel, 10, palette.muted)
    help:SetPoint("TOPLEFT", 0, -248); help:SetSize(508, 36); help:SetJustifyV("TOP")
    help:SetText("Choose a font or outline from its menu. Font controls use Custom font.\nBold adds a little size and a stronger shadow; preview your choices above.")
end
function GUI:RefreshKeybinds()
    self:RefreshProcSize()
    if not self.keybindPanel then return end
    local module, controls = Suite.Keybinds, self.keybindControls
    local font, size, outline, bold = module:Options()
    local short = Suite.IsReadable(Suite.db.shortKeybinds) and Suite.db.shortKeybinds == true
    local style = Suite.IsReadable(Suite.db.keybindFontStyle) and Suite.db.keybindFontStyle == true
    controls.shortKeybinds.label:SetText("Short keybinds: " .. (short and "On" or "Off"))
    controls.keybindFontStyle.label:SetText("Custom font: " .. (style and "On" or "Off"))
    controls.font.label:SetText("Font: " .. module.fonts[font].label)
    controls.outline.label:SetText("Outline: " .. (outline == "outline" and "Standard" or module.outlines[outline].label))
    controls.keybindBold.label:SetText("Bold treatment: " .. (bold and "On" or "Off"))
    self.keybindSizeLabel:SetText("Text size: " .. size)
    self.keybindSyncing = true
    self.keybindSizeSlider:SetValue(size)
    self.keybindSyncing = nil
    local preview = self.keybindPreview
    local nativePath, nativeFlags = "Fonts\\ARIALN.TTF", "THICKOUTLINE"
    if Suite.IsReadable(NumberFontNormalSmallGray) and NumberFontNormalSmallGray and type(NumberFontNormalSmallGray.GetFont) == "function" then
        local path, _, flags = NumberFontNormalSmallGray:GetFont()
        if Suite.IsReadable(path) and type(path) == "string" and path ~= "" then nativePath = path end
        if Suite.IsReadable(flags) and type(flags) == "string" then nativeFlags = flags end
    end
    local ok, success = pcall(preview.SetFont, preview, module:FontPath(font, nativePath), size + (bold and 1 or 0), module.outlines[outline].flags or nativeFlags)
    if not ok or not Suite.IsReadable(success) or success ~= true then preview:SetFont("Fonts\\ARIALN.TTF", size, "OUTLINE") end
    if type(preview.SetShadowColor) == "function" and type(preview.SetShadowOffset) == "function" then
        preview:SetShadowColor(0, 0, 0, bold and 0.95 or 0)
        preview:SetShadowOffset(bold and 1 or 0, bold and -1 or 0)
    end
    preview:SetText(short and "SCM4   S1   N7   MWU" or "Shift-Ctrl-Mouse4   Shift-1")
end

function GUI:BuildWorldMap()
    if self.mapPanel then return end
    local panel = CreateFrame("Frame", nil, self.content)
    self.mapPanel = panel
    panel:SetPoint("TOPLEFT", 0, -178); panel:SetSize(514, 132)
    local caption = Text(panel, 13, palette.text)
    caption:SetPoint("TOPLEFT"); caption:SetText("Unexplored area opacity")
    self.mapOpacityValue = Text(panel, 13, palette.accent)
    self.mapOpacityValue:SetPoint("TOPRIGHT", -10, 0)
    local slider = CreateFrame("Slider", nil, panel)
    self.mapOpacitySlider = slider
    slider:SetPoint("TOPLEFT", 0, -31); slider:SetSize(504, 20)
    slider:SetOrientation("HORIZONTAL"); slider:SetMinMaxValues(0, 100)
    slider:SetValueStep(1); slider:SetObeyStepOnDrag(true)
    slider:EnableMouse(true); slider:EnableMouseWheel(true)
    slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local thumb = slider:GetThumbTexture()
    if thumb then thumb:SetSize(10, 16); thumb:SetColorTexture(unpack(palette.accent)) end
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", 5, 0); track:SetPoint("RIGHT", -5, 0)
    track:SetHeight(3); track:SetColorTexture(0.17, 0.25, 0.29)
    local help = Text(panel, 11, palette.muted)
    help:SetPoint("TOPLEFT", 0, -62); help:SetSize(504, 36); help:SetJustifyV("TOP"); help:SetWordWrap(true)
    help:SetText("0% hides unvisited terrain; 100% shows it fully.\nThe dark cover follows each area; surrounding map artwork stays visible.")
    slider:SetScript("OnValueChanged", function(_, value)
        if self.mapSyncing or not Suite.IsReadable(value) or type(value) ~= "number"
            or value ~= value or math.abs(value) == math.huge then return end
        Suite.WorldMap:SetOpacity(value / 100)
        self:RefreshWorldMap()
    end)
    slider:SetScript("OnMouseWheel", function(_, direction)
        if not Suite.IsReadable(direction) or type(direction) ~= "number" or direction ~= direction
            or math.abs(direction) == math.huge then return end
        slider:SetValue(math.max(0, math.min(100, Suite.WorldMap:Opacity() * 100 + direction)))
    end)
end

function GUI:RefreshWorldMap()
    if not self.mapPanel then return end
    local value = math.floor(Suite.WorldMap:Opacity() * 100 + 0.5)
    self.mapSyncing = true
    self.mapOpacitySlider:SetValue(value)
    self.mapOpacityValue:SetText(tostring(value) .. "%")
    self.mapSyncing = false
end

function GUI:BuildChat()
    if self.chatPanel then return end
    local panel = CreateFrame("Frame", nil, self.content)
    self.chatPanel, self.chatFields = panel, {}
    panel:SetPoint("TOPLEFT", 0, -88); panel:SetSize(514, 656)
    local function Field(key, label, y, low, high, percent)
        local caption = Text(panel, 13, palette.text)
        caption:SetPoint("TOPLEFT", 0, -y); caption:SetText(label)
        local valueText = Text(panel, 13, palette.accent)
        valueText:SetPoint("TOPRIGHT", -10, -y)
        local slider = CreateFrame("Slider", nil, panel)
        self.chatFields[key] = { slider = slider, value = valueText, percent = percent }
        slider:SetPoint("TOPLEFT", 0, -y - 31); slider:SetSize(504, 20)
        slider:SetOrientation("HORIZONTAL"); slider:SetMinMaxValues(low, high)
        slider:SetValueStep(1); slider:SetObeyStepOnDrag(true)
        slider:EnableMouse(true); slider:EnableMouseWheel(true)
        slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
        local thumb = slider:GetThumbTexture()
        if thumb then thumb:SetSize(10, 16); thumb:SetColorTexture(unpack(palette.accent)) end
        local track = slider:CreateTexture(nil, "BACKGROUND")
        track:SetPoint("LEFT", 5, 0); track:SetPoint("RIGHT", -5, 0)
        track:SetHeight(3); track:SetColorTexture(0.17, 0.25, 0.29)
        local help = Text(panel, 10, palette.muted)
        help:SetPoint("TOPLEFT", 0, -y - 62)
        help:SetText(percent and "Message panel and tabs; the typing box stays dark." or "Message and typing text, saved for all characters.")
        slider:SetScript("OnValueChanged", function(_, value)
            if self.chatSyncing or not Suite.IsReadable(value) or type(value) ~= "number"
                or value ~= value or math.abs(value) == math.huge then return end
            value = math.max(low, math.min(high, math.floor(value + 0.5)))
            Suite.Chat:SetOption(key, percent and value / 100 or value)
            valueText:SetText(tostring(value) .. (percent and "%" or ""))
        end)
        slider:SetScript("OnMouseWheel", function(_, direction)
            if not Suite.IsReadable(direction) or type(direction) ~= "number" or direction ~= direction
                or math.abs(direction) == math.huge then return end
            local size, opacity = Suite.Chat:Options()
            slider:SetValue(math.max(low, math.min(high, (percent and opacity * 100 or size) + direction)))
        end)
    end
    Field("chatFontSize", "Default text size", 0, 10, 24, false)
    Field("chatOpacity", "Background opacity", 112, 0, 100, true)
    local apply = Suite.Theme:ActionButton(panel, "", 504, 34)
    self.chatApply = apply
    apply:SetPoint("TOPLEFT", 0, -235)
    apply:SetScript("OnClick", function()
        Suite.Set("chatStyle", not Suite.Chat:Enabled()); self:RefreshChat()
    end)
    self.chatStatus = Text(panel, 11, palette.muted)
    self.chatStatus:SetPoint("TOPLEFT", 0, -283); self.chatStatus:SetSize(504, 36); self.chatStatus:SetJustifyV("TOP"); self.chatStatus:SetWordWrap(true)
    local heading = Text(panel, 13, palette.text)
    heading:SetPoint("TOPLEFT", 0, -350); heading:SetText("Keep the conversation")
    local help = Text(panel, 11, palette.muted)
    help:SetPoint("TOPLEFT", 0, -376); help:SetSize(504, 36); help:SetJustifyV("TOP"); help:SetWordWrap(true)
    help:SetText("Remember up to 250 recent main-chat lines for this character. Restore automatically after reload or login, with either chat style.")
    local function HistoryButton(field, x, width, callback)
        local button = Suite.Theme:ActionButton(panel, "", width, 34)
        self[field] = button
        button:SetPoint("TOPLEFT", x, -426)
        button:SetScript("OnClick", function() callback(); self:RefreshChat() end)
        return button
    end
    HistoryButton("chatHistoryToggle", 0, 320, function()
        Suite.Set("chatHistory", not Suite.ChatHistory:Enabled())
    end)
    HistoryButton("chatHistoryClear", 330, 174, function() Suite.ChatHistory:Clear() end).label:SetText("Clear saved history")
    self.chatHistoryStatus = Text(panel, 11, palette.muted)
    self.chatHistoryStatus:SetPoint("TOPLEFT", 0, -474); self.chatHistoryStatus:SetSize(504, 36); self.chatHistoryStatus:SetJustifyV("TOP"); self.chatHistoryStatus:SetWordWrap(true)
    local thanks = Text(panel, 13, palette.text)
    thanks:SetPoint("TOPLEFT", 0, -520); thanks:SetText("Auto-thank players for buffs")
    local explanation = Text(panel, 11, palette.muted)
    explanation:SetPoint("TOPLEFT", 0, -546); explanation:SetSize(504, 56)
    explanation:SetJustifyV("TOP"); explanation:SetWordWrap(true)
    explanation:SetText("Whisper a thank-you for class buffs from outside your group, then /thank, /love or /cheer the caster at random. Only outside combat, once per player every 10 minutes.")
    self.autoThanksToggle = Suite.Theme:ActionButton(panel, "", 504, 34)
    self.autoThanksToggle:SetPoint("TOPLEFT", 0, -610)
    self.autoThanksToggle:SetScript("OnClick", function()
        Suite.Set("autoThanks", not Suite.db.autoThanks)
        self:RefreshChat()
    end)
end
function GUI:RefreshChat()
    if not self.chatPanel then return end
    local size, opacity = Suite.Chat:Options()
    self.chatSyncing = true
    self.chatFields.chatFontSize.slider:SetValue(size)
    self.chatFields.chatFontSize.value:SetText(tostring(size))
    self.chatFields.chatOpacity.slider:SetValue(math.floor(opacity * 100 + 0.5))
    self.chatFields.chatOpacity.value:SetText(tostring(math.floor(opacity * 100 + 0.5)) .. "%")
    self.chatSyncing = false
    local enabled = Suite.Chat:Enabled()
    self.chatApply.label:SetText(enabled and "Restore Blizzard chat" or "Use Suite chat")
    local remembering = Suite.ChatHistory:Enabled()
    self.autoThanksToggle.label:SetText(Suite.db.autoThanks and "Disable auto-thanks" or "Enable auto-thanks")
    self.chatHistoryToggle.label:SetText(remembering and "Disable chat history" or "Enable chat history")
    local store = Suite.ChatHistory:Store()
    local count = store and #store.lines or 0
    self.chatHistoryStatus:SetText((remembering and "Recording" or "Off") .. " - " .. count .. " saved lines. Clearing saved history keeps live chat visible.")
    self.chatStatus:SetText(enabled and "Active for this account, including new characters. Blizzard's scroll-to-current button stays available."
        or "Choose your defaults, then use Suite chat. Restoring Blizzard chat keeps these account defaults saved.")
end
-- Only the visible profile switches in this section participate. Never
-- reset records, action buttons, protected choices or account-level switches.
function GUI:SectionChanges(key, first)
    local page = Catalog:Page(key, self:NavigationPreviewEnabled())
    local changes = {}
    for index = first, #page.rows do
        if index > first and Catalog.sections[key][index] then break end
        local row = page.rows[index]
        local id = row.key
        if id and not row.hidden and not row.passive and not Suite.alwaysEnabled[id] and not Suite.Profiles.excluded[id]
            and type(Suite.defaults[id]) == "boolean" and Suite.IsReadable(Suite.db[id])
            and type(Suite.db[id]) == "boolean" and Suite.db[id] ~= Suite.defaults[id] then
            changes[#changes + 1] = { id = id, label = row.label, value = Suite.defaults[id] }
        end
    end
    return changes
end

function GUI:ReviewSection(header)
    if InCombatLockdown() or self.page ~= header.page then return end
    local key, first, serial = header.page, header.firstRow, self.selectionSerial
    local changes = self:SectionChanges(key, first)
    if #changes == 0 then return end
    Suite.Menus.CreateContextMenu(header.reset, function(_, root)
        root:CreateTitle("Switch defaults · " .. #changes .. (#changes == 1 and " change" or " changes"))
        for _, change in ipairs(changes) do
            root:CreateTitle((change.value and "On   " or "Off   ") .. change.label)
        end
        root:CreateButton("Apply listed defaults", function()
            if InCombatLockdown() or not self.frame:IsShown() or self.page ~= key or self.selectionSerial ~= serial then return end
            local current = self:SectionChanges(key, first)
            if #current ~= #changes then return end
            for i, change in ipairs(current) do if change.id ~= changes[i].id then return end end
            for _, change in ipairs(changes) do Suite.db[change.id] = change.value end
            Suite.Apply(); self:Select(key)
        end)
        root:CreateButton("Cancel", function() end)
    end)
end

function GUI:GetSection(index)
    self.sections = self.sections or {}
    if not self.sections[index] then
        local header = CreateFrame("Button", nil, self.content, "BackdropTemplate")
        Suite.Theme:ButtonFeedback(header)
        header:SetSize(CONTENT_WIDTH, 22)
        header:RegisterForClicks("LeftButtonUp")
        header.label = Text(header, 13, palette.accent)
        header.label:SetPoint("LEFT", 22, 0); header.label:SetSize(CONTENT_WIDTH - 182, 18)
        header.reset = Suite.Theme:ActionButton(header, "Review defaults", 136, 22, function() self:ReviewSection(header) end)
        header.reset:SetPoint("RIGHT", -14, 0)
        header.indicator = Text(header, 13, palette.accent)
        header.indicator:SetPoint("LEFT", 4, 0); header.indicator:SetSize(12, 18)
        header.indicator:SetJustifyH("CENTER")
        Fill(header, palette.background)
        header:SetScript("OnEnter", function() Fill(header, palette.row) end)
        header:SetScript("OnLeave", function() Fill(header, palette.background) end)
        header:SetScript("OnClick", function()
            if self.page ~= header.page then return end
            self:SetSectionCollapsed(header.page, header.firstRow, not self:IsSectionCollapsed(header.page, header.firstRow))
            self:Select(header.page)
        end)
        self.sections[index] = header
    end
    self.sections[index]:ClearAllPoints()
    return self.sections[index]
end

function GUI:IsSectionCollapsed(page, firstRow)
    return firstRow ~= nil and self.collapsedSections ~= nil and self.collapsedSections[page] ~= nil
        and self.collapsedSections[page][firstRow] == true or false
end

function GUI:SetSectionCollapsed(page, firstRow, collapsed)
    if not firstRow then return end
    -- Presentation memory belongs to this login session, independently of feature preferences.
    self.collapsedSections = self.collapsedSections or {}
    self.collapsedSections[page] = self.collapsedSections[page] or {}
    self.collapsedSections[page][firstRow] = collapsed or nil
end

local function ScrollNumber(value)
    return Suite.IsReadable(value) and type(value) == "number" and value == value and math.abs(value) < 1000000
end

local function ScrollCursor(bar)
    local _, y = GetCursorPosition()
    local scale = bar:GetEffectiveScale()
    if ScrollNumber(y) and ScrollNumber(scale) and scale > 0 then return y / scale end
end

function GUI:StopScrollDrag(scroll)
    local bar = scroll.suiteScrollBar
    if not bar then return end
    bar.drag = nil; bar:SetScript("OnUpdate", nil); bar:UnregisterAllEvents()
    if bar.thumbFill then bar.thumbFill:SetColorTexture(0.41, 0.84, 0.75, 0.75) end
end

function GUI:StopScrollDrags()
    for _, scroll in ipairs(self.scrollWidgets or {}) do self:StopScrollDrag(scroll) end
end

function GUI:SyncScrollBar(scroll, range)
    local bar, height = scroll.suiteScrollBar, scroll:GetHeight()
    if not bar or not ScrollNumber(height) or height <= 0 then return end
    if ScrollNumber(range) and range >= 0 then scroll.suiteMaximum = range end
    local maximum = scroll.suiteMaximum or 0
    local offset = math.max(0, math.min(maximum, scroll.suiteOffset or 0))
    scroll.suiteOffset = offset
    if InCombatLockdown() then
        self:StopScrollDrag(scroll)
        Suite.pending[scroll.suiteLayoutKey] = function() self:SyncScrollBar(scroll) end
        return
    end
    Suite.pending[scroll.suiteLayoutKey] = nil
    local thumbHeight = math.min(height, math.max(24, height * height / (height + maximum)))
    local travel = height - thumbHeight
    local top = maximum > 0 and travel * (offset / maximum) or 0
    if bar:GetHeight() ~= height then bar:SetHeight(height) end
    if bar.thumb:GetHeight() ~= thumbHeight then bar.thumb:SetHeight(thumbHeight) end
    if bar.thumbTop ~= top then
        bar.thumb:ClearAllPoints(); bar.thumb:SetPoint("TOP", bar, "TOP", 0, -top)
        bar.thumbTop = top
    end
    bar.travel = travel
    bar:SetShown(maximum > 0)
end

function GUI:CreateSuiteScrollFrame(parent)
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    self.scrollWidgets = self.scrollWidgets or {}
    self.scrollWidgets[#self.scrollWidgets + 1] = scroll
    scroll.suiteLayoutKey = "suiteScrollLayout:" .. #self.scrollWidgets
    scroll.suiteOffset, scroll.suiteMaximum = 0, 0
    local bar = CreateFrame("Frame", nil, scroll)
    scroll.suiteScrollBar = bar
    bar:EnableMouse(true)
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 6, 0); bar:SetSize(14, 100)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetWidth(4); track:SetPoint("TOP", 0, 0); track:SetPoint("BOTTOM", 0, 0)
    track:SetColorTexture(0.12, 0.19, 0.21, 1)
    local thumb = CreateFrame("Button", nil, bar)
    bar.thumb = thumb
    thumb:SetSize(14, 24)
    local fill = thumb:CreateTexture(nil, "ARTWORK"); bar.thumbFill = fill
    fill:SetPoint("TOP", 0, 0); fill:SetPoint("BOTTOM", 0, 0); fill:SetWidth(10)
    fill:SetColorTexture(0.41, 0.84, 0.75, 0.75)
    bar:Hide()
    local function Stop() self:StopScrollDrag(scroll) end
    local function SetOffset(offset)
        if scroll == self.scrollFrame then self:ScrollTo(offset)
        else
            scroll.suiteOffset = math.max(0, math.min(scroll.suiteMaximum, offset))
            scroll:SetVerticalScroll(scroll.suiteOffset); self:SyncScrollBar(scroll)
        end
    end
    local function PaintHover() fill:SetColorTexture(0.41, 0.84, 0.75, 1) end
    local function PaintRest() if not bar.drag then fill:SetColorTexture(0.41, 0.84, 0.75, 0.75) end end
    bar:SetScript("OnEnter", PaintHover); bar:SetScript("OnLeave", PaintRest)
    thumb:SetScript("OnEnter", PaintHover); thumb:SetScript("OnLeave", PaintRest)
    thumb:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" or InCombatLockdown() then return end
        local y = ScrollCursor(bar)
        if not y or not bar.travel or bar.travel <= 0 or scroll.suiteMaximum <= 0 then return end
        -- Preserve the grab point. Only the free track, excluding the thumb, maps to content travel.
        bar.drag = { y = y, offset = scroll.suiteOffset, travel = bar.travel, maximum = scroll.suiteMaximum }
        PaintHover()
        pcall(bar.RegisterEvent, bar, "GLOBAL_MOUSE_UP")
        bar:RegisterEvent("PLAYER_REGEN_DISABLED")
        bar:SetScript("OnUpdate", function()
            local drag = bar.drag
            if not drag or InCombatLockdown() or not scroll:IsVisible() then Stop(); return end
            local cursor = ScrollCursor(bar)
            if not cursor then Stop(); return end
            SetOffset(drag.offset + (drag.y - cursor) * drag.maximum / drag.travel)
        end)
    end)
    thumb:SetScript("OnMouseUp", function(_, button) if button == "LeftButton" then Stop() end end)
    bar:SetScript("OnEvent", function(_, event, button)
        if event == "PLAYER_REGEN_DISABLED" or event == "GLOBAL_MOUSE_UP" and button == "LeftButton" then Stop() end
    end)
    bar:SetScript("OnHide", Stop); scroll:SetScript("OnHide", Stop)
    bar:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" or InCombatLockdown() then return end
        Stop()
        local cursor = ScrollCursor(bar)
        local _, bottom, _, height = bar:GetRect()
        if not cursor or not ScrollNumber(bottom) or not ScrollNumber(height) then return end
        local position = bottom + height - cursor
        local top, extent = bar.thumbTop or 0, bar.thumb:GetHeight()
        if position < top then SetOffset(scroll.suiteOffset - scroll:GetHeight() * 0.9)
        elseif position > top + extent then SetOffset(scroll.suiteOffset + scroll:GetHeight() * 0.9) end
    end)
    local function Wheel(_, delta)
        if not ScrollNumber(delta) then return end
        Stop(); SetOffset(scroll.suiteOffset - delta * 40)
    end
    scroll:EnableMouseWheel(true); scroll:SetScript("OnMouseWheel", Wheel)
    bar:EnableMouseWheel(true); bar:SetScript("OnMouseWheel", Wheel)
    thumb:EnableMouseWheel(true); thumb:SetScript("OnMouseWheel", Wheel)
    scroll:SetScript("OnVerticalScroll", function(_, offset)
        if not ScrollNumber(offset) or offset < 0 then return end
        scroll.suiteOffset = offset
        if scroll == self.scrollFrame then self.scrollOffset = offset end
        self:SyncScrollBar(scroll)
    end)
    scroll:SetScript("OnScrollRangeChanged", function(_, _, range)
        if not ScrollNumber(range) or range < 0 then return end
        -- Native bounds can include decorations outside the measured page.
        -- Keep a fully visible settings page stationary, even after changing tabs.
        if scroll == self.scrollFrame and self.viewportHeight and self.contentHeight == self.viewportHeight then
            -- WoW rounds the resolved frame size at fractional UI scales.
            local height = scroll:GetHeight()
            if ScrollNumber(height) and math.abs(height - self.viewportHeight) < 1 then range = 0 end
        end
        if range ~= scroll.suiteMaximum then Stop() end
        scroll.suiteMaximum = range
        SetOffset(math.max(0, math.min(range, scroll.suiteOffset)))
    end)
    scroll:SetScript("OnSizeChanged", function() Stop(); self:SyncScrollBar(scroll) end)
    return scroll
end


function GUI:ScrollTo(offset)
    if not Suite.IsReadable(offset) or type(offset) ~= "number" or offset ~= offset or math.abs(offset) == math.huge then return end
    local maximum = self.scrollFrame and self.scrollFrame.suiteMaximum
        or math.max(0, (self.contentHeight or 0) - (self.viewportHeight or 0))
    self.scrollOffset = math.max(0, math.min(maximum, offset))
    if self.page == "characters" and Suite.CharacterDashboard.view == "inventory" then
        Suite.CharacterBrowser.scrollOffset = self.scrollOffset
    end
    if self.scrollFrame and self.scrollFrame.SetVerticalScroll then
        self.scrollFrame.suiteOffset = self.scrollOffset
        self.scrollFrame:SetVerticalScroll(self.scrollOffset)
        self:SyncScrollBar(self.scrollFrame)
    end
end

-- Original 7 x 7 sidebar marks. Merge horizontal runs into single strips.
local categoryMarks = {
    overview = "0001000/0011100/0110110/1100011/0100010/0101010/0111110",
    inventory = "0011100/0010100/1111111/1000001/1010101/1000001/1111111",
    combat = "1000001/1100011/0110110/0011100/1010101/0100010/1010101",
    layout = "0010010/1110011/0010010/0100100/1101111/0100100/0000000",
    journey = "0000011/0000011/0001100/0001100/0110000/0110000/1000000",
    everyday = "0111110/1001001/1011101/1010101/1011101/1001001/0111110",
    tools = "1100111/0100101/1111111/1000001/1110111/1000001/1111111",
    whatsnew = "0001000/0001000/0011100/1111111/0011100/0001000/0001000",
    suite = "0011100/0110110/1100011/1001001/1100011/0110110/0011100",
    supplies = "0001000/0011100/0100010/1111111/1010101/0101010/0111110",
    mail = "0000000/1111111/1100011/1010101/1001001/1111111/0000000",
    professions = "0011100/0111110/1101011/0001000/0001000/0001000/0001000",
}
local function CategoryMark(tab, key)
    tab.mark = {}
    local y = 0
    for line in (categoryMarks[key] or ""):gmatch("[01]+") do
        for x, run in line:gmatch("()(1+)") do
            local strip = tab:CreateTexture(nil, "ARTWORK")
            strip:SetPoint("TOPLEFT", 12 + 2 * (x - 1), -11 - 2 * y)
            strip:SetSize(2 * #run, 2)
            tab.mark[#tab.mark + 1] = strip
        end
        y = y + 1
    end
end

function GUI:CreateCategoryTab(entry, callback)
    local tab = CreateFrame("Button", nil, self.sidebar, "BackdropTemplate")
    Suite.Theme:ButtonFeedback(tab)
    tab:SetSize(SIDEBAR_WIDTH - 24, 36)
    tab.label = Text(tab, 13, palette.muted)
    CategoryMark(tab, entry.key)
    if entry.key == "whatsnew" then
        local badge = Text(tab, 11, palette.gold)
        tab.badge = badge
        badge:SetPoint("RIGHT", -10, 0); badge:SetText("NEW"); badge:Hide()
        if type(badge.CreateAnimationGroup) == "function" then
            local pulse = badge:CreateAnimationGroup()
            local fade = pulse:CreateAnimation("Alpha")
            fade:SetFromAlpha(1); fade:SetToAlpha(0.48); fade:SetDuration(1.1)
            fade:SetSmoothing("IN_OUT"); pulse:SetLooping("BOUNCE")
            badge.pulse = pulse
        end
    end
    tab.label:SetPoint("LEFT", 34, 0); tab.label:SetSize(SIDEBAR_WIDTH - 64, 34)
    tab.label:SetWordWrap(true); tab.label:SetJustifyV("MIDDLE"); tab.label:SetText(entry.label)
    tab.indicator = tab:CreateTexture(nil, "ARTWORK")
    tab.indicator:SetWidth(2)
    tab.indicator:SetPoint("TOPLEFT", 0, -8); tab.indicator:SetPoint("BOTTOMLEFT", 0, 8)
    Suite.Theme:Texture(tab.indicator, 1)
    tab:SetScript("OnClick", function() if not InCombatLockdown() then callback() end end)
    return tab
end

local function PaintCategory(tab, active)
    Fill(tab, active and Suite.Theme.active or palette.sidebar)
    for _, strip in ipairs(tab.mark) do strip:SetColorTexture(unpack(active and palette.accent or palette.muted)) end
    tab.indicator:SetShown(active); tab.label:SetTextColor(unpack(active and palette.accent or palette.text))
end

function GUI:LayoutPreviewNavigation(key)
    if not self.previewCategoryTabs then
        self.previewCategoryTabs, self.previewTabs, self.previewLastTab = {}, {}, {}
        for index, entry in ipairs(Catalog.previewGroups) do
            local tab = self:CreateCategoryTab(entry, function()
                local page = self.previewLastTab[entry.key] or entry.pages[1]
                self:Select(page[1], page[3])
            end)
            tab:SetPoint("TOPLEFT", 12, -42 - (index - 1) * 42)
            self.previewCategoryTabs[entry.key] = tab
        end
    end
    local group = Catalog.previewPageGroup[key]
    self.group = group.key
    for category, tab in pairs(self.previewCategoryTabs) do
        PaintCategory(tab, category == group.key); tab:Show()
    end
    for _, tab in ipairs(self.previewTabs) do tab:Hide() end
    local view = Suite.CharacterDashboard.view or "characters"
    local x = 0
    for index, entry in ipairs(group.pages) do
        local active = entry[1] == key and (not entry[3] or view == entry[3])
        if active then self.previewLastTab[group.key] = entry end
        if #group.pages > 1 then
            local tab = self.previewTabs[index]
            if not tab then
                tab = Suite.Theme:ActionButton(self.body, "", 80, 29, function(button)
                    if not InCombatLockdown() then self:Select(button.entry[1], button.entry[3]) end
                end)
                self.previewTabs[index] = tab
            end
            -- Allow for side padding and the wide capitals in Window Movement.
            local width = math.max(76, #entry[2] * 7 + 23, entry[1] == "windows" and 142 or 0)
            tab.entry, tab.selected = entry, active
            tab:ClearAllPoints(); tab:SetPoint("TOPLEFT", x, 0)
            tab:SetWidth(width); tab.label:SetWidth(width - 12); tab.label:SetText(entry[2])
            tab:Show(); tab.paint()
            x = x + width + 6
        end
    end
end

function GUI:LayoutDirectoryNavigation(key)
    for _, tab in pairs(self.previewCategoryTabs or {}) do tab:Hide() end
    for _, tab in ipairs(self.previewTabs or {}) do tab:Hide() end
    local group = Catalog.pageGroup[key]
    self.group = group.key
    local y = 42
    for _, candidate in ipairs(Catalog.groups) do
        local tab, active = self.groupTabs[candidate.key], group == candidate
        tab:Show();tab:ClearAllPoints()
        if candidate.utility then tab:SetPoint("BOTTOMLEFT", 12, 46)
        else tab:SetPoint("TOPLEFT", 12, -y); y = y + 42 end
        PaintCategory(tab, active)
        if #candidate.pages > 1 then
            for _, leaf in ipairs(candidate.pages) do
                local child = self.tabs[leaf[1]]
                child:Hide()
            end
        end
    end
    self.breadcrumbGroup.label:SetText(group.label)
    self.breadcrumbGroup:SetShown(key ~= "overview" and not group.direct)
    self.breadcrumbGroup.route = group.directory
end

-- Pulse only the unread badge. The label stays steady and usable at all times.
function GUI:RefreshNewsBadge()
    local preview = self:NavigationPreviewEnabled()
    local tab = preview and self.previewCategoryTabs and self.previewCategoryTabs.whatsnew or self.groupTabs.whatsnew
    local visible = self.frame:IsShown()
    if visible and self.page == "whatsnew" and self.body:IsShown() then
        Suite.db.newsSeenVersion = self.newsVersion
    end
    local unseen = not Suite.IsReadable(Suite.db.newsSeenVersion) or Suite.db.newsSeenVersion ~= self.newsVersion
    for _, candidate in ipairs({ self.groupTabs.whatsnew, self.previewCategoryTabs and self.previewCategoryTabs.whatsnew }) do
        local badge = candidate.badge
        local show = visible and candidate == tab and unseen
        badge:SetShown(show)
        if badge.pulse then
            if show then
                if not badge.pulse:IsPlaying() then badge.pulse:Play() end
            else badge.pulse:Stop() end
        end
    end
end

function GUI:LayoutNavigation(key)
    local preview = self:NavigationPreviewEnabled()
    self.layoutPreviewExit:SetShown(preview)
    self.breadcrumbHome:SetShown(not preview); self.navHelp:SetShown(not preview)
    self.searchBox.placeholder:SetText(preview and "Search tools and settings…" or "Search settings…")
    local titleTop, descriptionTop, viewportTop = 24, 58, 100
    if preview then
        for _, tab in pairs(self.groupTabs) do tab:Hide() end
        self.breadcrumbGroup:Hide()
        self:LayoutPreviewNavigation(key)
        if key == "overview" or key == "whatsnew" then titleTop, descriptionTop, viewportTop = 0, 34, 72
        else titleTop, descriptionTop, viewportTop = 40, 74, 116 end
    else
        self:LayoutDirectoryNavigation(key)
    end
    self:RefreshNewsBadge()
    self.heading:ClearAllPoints(); self.heading:SetPoint("TOPLEFT", 0, -titleTop)
    self.description:ClearAllPoints(); self.description:SetPoint("TOPLEFT", 0, -descriptionTop)
    self.viewportHeight = BODY_HEIGHT - (self.heightCut or 0) - viewportTop - 40
    self.scrollFrame:ClearAllPoints(); self.scrollFrame:SetPoint("TOPLEFT", 0, -viewportTop)
    self.scrollFrame:SetSize(CONTENT_WIDTH, self.viewportHeight)
    self.viewportTop = viewportTop
end

function GUI:LayoutPage(key)
    local panels = { leveling = self.levelingLogPanel, appearance = self.appearancePanel, buffs = Suite.BuffSettings.mode and self.buffPanel or nil, profiles = self.profilePanel, overview = self.homePanel, macros = self.macroPanel, meters = self.meterPanel, chat = self.chatPanel,
        actionbars = self.procPanel,
        bars = self.progressPanel, worldmap = self.mapPanel, characters = self.characterPanel, castbars = self.castbarPanel }
    local preview = self:NavigationPreviewEnabled()
    if Catalog:Page(key, preview).directory then panels[key] = self.homePanel end
    if key == "setup" and self.setupPanel then
        self.setupPanel:ClearAllPoints()
        self.setupPanel:SetPoint("TOPLEFT", 18, SETUP_STEP_TOP - self.viewportTop)
    end
    if key == "actionbars" then
        self.keybindPanel:Show(); self.procPanel:Show()
    end
    local panel, bottom = panels[key], self.controlsOffset or 0
    local inventory = key == "characters" and Suite.CharacterDashboard.view == "inventory"
    if key == "characters" then
        -- The two views share a page. Classic tabs can switch without rebuilding rows.
        for index in pairs(self.rowOffsets) do self.rows[index]:SetShown(not inventory) end
        if inventory then bottom = 0 end
    end
    if panel then
        local collapsed = self:IsSectionCollapsed(key, key == "items" and 4 or self.detailSection)
        panel:SetShown(not collapsed)
        if not collapsed then
            panel:ClearAllPoints(); panel:SetPoint("TOPLEFT", math.max(18, (CONTENT_WIDTH - panel:GetWidth()) / 2), -bottom)
            local height = panel:GetHeight()
            if Suite.IsReadable(height) and type(height) == "number" and height >= 0 and height < 10000 then bottom = bottom + height end
        end
    end
    if key == "actionbars" then
        -- Font controls stay beside the other action-button options on this page.
        self.keybindPanel:ClearAllPoints()
        self.keybindPanel:SetPoint("TOPLEFT", math.max(18, (CONTENT_WIDTH - self.keybindPanel:GetWidth()) / 2), -bottom - 20)
        bottom = bottom + 20 + self.keybindPanel:GetHeight()
    end
    -- Only add end padding when there is content to scroll to.
    local endPadding = inventory and 0 or 36
    self.contentHeight = bottom <= self.viewportHeight and self.viewportHeight or bottom + endPadding
    self.scrollFrame.suiteMaximum = math.max(0, self.contentHeight - self.viewportHeight)
    self.content:SetHeight(self.contentHeight)
    self.scrollFrame:SetShown(key ~= "setup")
    self:SyncScrollBar(self.scrollFrame)
    Suite.Theme:RouteWheel(self.content, self.scrollFrame:GetScript("OnMouseWheel"), true)
end

function GUI:ClearSettingHighlight()
    if self.settingHighlight then self.settingHighlight:Hide() end
end

function GUI:RevealSetting(entry)
    if not entry then return end
    if InCombatLockdown() then
        self:ClearSearch()
        Suite.AfterCombat("settingsReveal", function()
            if self.frame and self.frame:IsShown() then self:RevealSetting(entry) end
        end)
        return
    end
    local preview = self:NavigationPreviewEnabled()
    if preview then entry = Catalog.previewEntriesByKey[entry.key] or entry end
    if not Catalog:Page(entry.page, preview) then return end
    self:SetSectionCollapsed(entry.page, Catalog:SectionFor(entry.page, entry.row, preview), false)
    local view = entry.view
    if entry.page == "characters" then view = entry.key == "inventoryBrowser" and "inventory" or "characters" end
    self:Select(entry.page, view)
    if entry.page == "buffs" then Suite.BuffSettings:Reveal(entry.target) end
    local target, offset = Catalog:Target(self, entry)
    if not target then return end
    self:ScrollTo(offset or 0)
    local serial = self.selectionSerial
    -- First construction/anchors stay outside combat; a search never focuses or invokes an action control.
    Suite.AfterCombat("settingsReveal", function()
        if self.page ~= entry.page or self.selectionSerial ~= serial or not self.frame:IsShown() then return end
        if not self.settingHighlight then
            self.settingHighlight = CreateFrame("Frame", nil, self.frame, "BackdropTemplate")
            self.settingHighlight:EnableMouse(false)
            self.settingHighlight:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
            Suite.Theme:Backdrop(self.settingHighlight, 1)
        end
        local ring = self.settingHighlight
        ring:SetParent(target); ring:ClearAllPoints()
        ring:SetPoint("TOPLEFT", target, "TOPLEFT", -2, 2)
        ring:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 2, -2)
        ring:Show()
    end)
end

function GUI:ActivateSearchResult(entry)
    if not entry then return end
    if entry.launch and self:NavigationPreviewEnabled() then
        self:ClearSearch()
        self:Action(entry.launch)
    elseif entry.key == "inventoryBrowser" and self:NavigationPreviewEnabled() and not InCombatLockdown() then
        self:Select("characters", "inventory")
        self:FocusInventorySearch()
    else self:RevealSetting(entry) end
end

function GUI:ClearSearch()
    if self.searchBox then
        self.searchBox:SetText(""); self.searchBox:ClearFocus()
    end
    if self.searchPopup then self.searchPopup:Hide() end
    self.searchResults, self.searchPage = nil, 1
end

function GUI:PaintSearch()
    local results, page = self.searchResults or {}, self.searchPage or 1
    local pagesCount = math.max(1, math.ceil(#results / 6))
    page = math.max(1, math.min(pagesCount, page)); self.searchPage = page
    for index, button in ipairs(self.searchRows) do
        local entry = results[(page - 1) * 6 + index]; button.entry = entry
        if entry then
            local value = Suite.FeatureReview:Value(entry.key)
            local state = value == true and (Suite.FeatureReview:Ready(entry.key) and "On" or "Saved On")
                or value == false and "Off" or ""
            button.state:SetText(state)
            button.state:SetTextColor(unpack(state == "On" and palette.accent or state == "Saved On" and palette.gold or palette.muted))
            button.context:SetWidth(state == "" and 316 or 250)
            button.label:SetText(entry.label); button.context:SetText(entry.context)
        end
        button:SetShown(entry ~= nil)
    end
    self.searchEmpty:SetShown(#results == 0)
    self.searchPopup:SetHeight(26 + math.max(1, math.min(6, #results)) * 45 + 28)
    local preview = self:NavigationPreviewEnabled()
    self.searchCount:SetText(#results .. (preview and (#results == 1 and " result" or " results") or (#results == 1 and " setting" or " settings")))
    self.searchEmpty:SetText(preview and "No matching tools or settings." or "No matching settings. Try a shorter phrase.")
    self.searchPrevious:SetEnabled(page > 1); self.searchNext:SetEnabled(page < pagesCount)
    self.searchPrevious:SetShown(pagesCount > 1); self.searchNext:SetShown(pagesCount > 1)
    self.searchPageLabel:SetText(page .. "/" .. pagesCount); self.searchPageLabel:SetShown(pagesCount > 1)
    self.searchPopup:Show()
end

function GUI:UpdateSearch()
    local query = self.searchBox:GetText()
    if not Suite.IsReadable(query) or type(query) ~= "string" or query:match("^%s*$") or #query > 100 or query:find("[%c|]") then
        self.searchPopup:Hide(); self.searchResults = nil
        return
    end
    self.searchResults, self.searchPage = Catalog:Search(query, self:NavigationPreviewEnabled()), 1
    self:PaintSearch()
end

function GUI:BuildSettingsSearch(header)
    local search = CreateFrame("EditBox", nil, header, "BackdropTemplate")
    self.searchBox = search
    search:SetSize(310, 32); search:SetPoint("RIGHT", self.closeButton, "LEFT", -12, 0)
    search:SetFrameLevel(header:GetFrameLevel() + 2)
    Suite.Theme:Font(search, 11); search:SetTextColor(unpack(palette.text))
    search:SetAutoFocus(false); search:SetMaxLetters(100); search:SetTextInsets(11, 30, 0, 0)
    Suite.Theme:Field(search)
    search.placeholder = Text(search, 11, palette.muted)
    search.placeholder:SetPoint("LEFT", 11, 0); search.placeholder:SetText("Search settings…")
    local clear = Suite.Theme:IconButton(search, "Clear search", function() self:ClearSearch() end)
    self.searchClear = clear
    clear:SetSize(25, 26); clear:SetPoint("RIGHT", -2, 0)
    local popup = CreateFrame("Frame", nil, self.frame, "BackdropTemplate")
    self.searchPopup, self.searchRows = popup, {}
    popup:SetWidth(350); popup:SetPoint("TOPRIGHT", search, "BOTTOMRIGHT", 0, -5)
    popup:SetFrameLevel(header:GetFrameLevel() + 10); popup:EnableMouse(true); popup:EnableMouseWheel(true)
    Suite.Theme:FlatBackdrop(popup, 1)
    popup:SetBackdropColor(0.035, 0.05, 0.065, 0.98)
    self.searchCount = Text(popup, 10, palette.muted); self.searchCount:SetPoint("TOPLEFT", 12, -9)
    self.searchEmpty = Text(popup, 11, palette.muted)
    self.searchEmpty:SetPoint("TOPLEFT", 12, -34); self.searchEmpty:SetText("No matching settings. Try a shorter phrase.")
    for index = 1, 6 do
        local button = CreateFrame("Button", nil, popup, "BackdropTemplate")
        Suite.Theme:ButtonFeedback(button)
        button:SetSize(334, 42); button:SetPoint("TOPLEFT", 8, -25 - (index - 1) * 45); Fill(button, palette.row)
        button.label = Text(button, 12, palette.text); button.label:SetPoint("TOPLEFT", 9, -6); button.label:SetSize(316, 17)
        button.context = Text(button, 10, palette.muted); button.context:SetPoint("TOPLEFT", 9, -23); button.context:SetSize(316, 16)
        button.context:SetWordWrap(false)
        button.state = Text(button, 11, palette.muted); button.state:SetPoint("TOPRIGHT", -9, -23)
        button.state:SetSize(62, 16); button.state:SetJustifyH("RIGHT")
        button:SetScript("OnEnter", function() button:SetBackdropColor(0.09, 0.13, 0.145) end)
        button:SetScript("OnLeave", function() Fill(button, palette.row) end)
        button:SetScript("OnClick", function() self:ActivateSearchResult(button.entry) end)
        self.searchRows[index] = button
    end
    local function PageButton(x, label, delta)
        local button = CreateFrame("Button", nil, popup)
        Suite.Theme:ButtonFeedback(button)
        button:SetSize(30, 24); button:SetPoint("BOTTOMRIGHT", x, 2)
        local text = Text(button, 13, palette.accent); text:SetPoint("CENTER"); text:SetText(label)
        button:SetScript("OnClick", function() self.searchPage = (self.searchPage or 1) + delta; self:PaintSearch() end)
        return button
    end
    self.searchPrevious, self.searchNext = PageButton(-83, "‹", -1), PageButton(-7, "›", 1)
    self.searchPageLabel = Text(popup, 10, palette.muted); self.searchPageLabel:SetPoint("BOTTOMRIGHT", -44, 9)
    popup:SetScript("OnMouseWheel", function(_, delta)
        if Suite.IsReadable(delta) and type(delta) == "number" and (delta == 1 or delta == -1) then
            self.searchPage = (self.searchPage or 1) - delta; self:PaintSearch()
        end
    end)
    search:SetScript("OnTextChanged", function() self:UpdateSearch() end)
    Suite.Theme:RouteWheel(popup, popup:GetScript("OnMouseWheel"))
    search:SetScript("OnEditFocusGained", function() self:UpdateSearch() end)
    Suite.Theme:SearchHint(search, search.placeholder)
    search:SetScript("OnEscapePressed", function() self:ClearSearch() end)
    search:SetScript("OnEnterPressed", function()
        local entry = self.searchResults and self.searchResults[((self.searchPage or 1) - 1) * 6 + 1]
        self:ActivateSearchResult(entry)
    end)
    popup:Hide()
end

function GUI:Initialize()
    if self.frame or InCombatLockdown() then return end
    local frame = CreateFrame("Frame", "WoWForeverSuitePanel", UIParent, "BackdropTemplate")
    self.frame = frame
    frame:SetSize(WINDOW_WIDTH, WINDOW_HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    -- Let native focus raise the complete window when any child is clicked.
    frame:SetToplevel(true)
    frame:SetClampedToScreen(false)
    frame:EnableMouse(true)
    Suite.Theme:FlatBackdrop(frame, 1)
    frame:SetBackdropColor(unpack(palette.background))
    frame:Hide()
    table.insert(UISpecialFrames, frame:GetName())

    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    local headerHeight = 76
    header:SetHeight(headerHeight)
    Suite.BindWindowDrag(frame, header, function()
        Suite.db.guiPosition = Suite.Windows:CapturePosition(frame) or {}
    end)
    -- The banner includes the crest and wordmark. Leave the frame border and divider clear.
    self.branding = header:CreateTexture(nil, "BACKGROUND")
    self.branding:SetSize(WINDOW_WIDTH - 4, headerHeight - 4)
    self.branding:SetPoint("TOPLEFT", header, "TOPLEFT", 2, -2)
    self.branding:SetTexture(LOGO_TEXTURE)
    local subtitle = Text(header, 10, palette.muted)
    subtitle:SetPoint("TOPLEFT", 95, -44)
    subtitle:SetText("A setup that feels like yours.")
    subtitle:SetSize(420, 18); subtitle:SetWordWrap(false); self.profileSubtitle = subtitle
    Suite.ProfileSettings:RefreshCaption()
    -- Keep the button above the mouse-enabled drag header so the header cannot swallow clicks.
    local close = Suite.Theme:IconButton(header, "Close settings", function() frame:Hide() end)
    self.closeButton = close
    close:SetSize(30, 30)
    close:SetPoint("TOPRIGHT", -14, -22)
    close:SetFrameLevel(header:GetFrameLevel() + 1)
    self:BuildSettingsSearch(header)
    self.layoutPreviewExit = Suite.Theme:ActionButton(header, "Exit layout preview", 162, 32, function()
        self:ToggleNavigationPreview()
    end)
    self.layoutPreviewExit:SetPoint("RIGHT", self.searchBox, "LEFT", -12, 0)
    self.layoutPreviewExit:SetFrameLevel(header:GetFrameLevel() + 1)
    local rule = header:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", 24, 0)
    rule:SetPoint("BOTTOMRIGHT", -24, 0)
    Suite.Theme:Texture(rule, 0.35)

    local sidebar = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    sidebar:SetPoint("TOPLEFT", 2, -77)
    sidebar:SetPoint("BOTTOMLEFT", 2, 2)
    sidebar:SetWidth(SIDEBAR_WIDTH - 2)
    self.sidebar = sidebar
    Fill(sidebar, palette.sidebar)
    self.groupTabs = {}
    for i, entry in ipairs(Catalog.groups) do
        local tab = self:CreateCategoryTab(entry, function() self:Select(entry.directory) end)
        tab:SetPoint("TOPLEFT", 12, -18 - (i - 1) * 42)
        self.groupTabs[entry.key] = tab
        if #entry.pages == 1 then self.tabs[entry.pages[1][1]] = tab end
    end
    local stamp = Text(sidebar, 10, palette.gold)
    stamp:SetPoint("BOTTOMLEFT", 24, 22)
    stamp:SetText("PERSONAL EDITION  ·  " .. Suite.version)

    local navHelp = Text(sidebar, 10, palette.muted)
    self.navHelp = navHelp
    navHelp:SetPoint("BOTTOMLEFT", 24, 94); navHelp:SetSize(160, 32)
    navHelp:SetText("Browse a section.\nEvery feature is optional.")
    self.body = CreateFrame("Frame", nil, frame)
    self.body:Show()
    self.body:SetPoint("TOPLEFT", 240, -94); self.body:SetSize(CONTENT_WIDTH + 32, BODY_HEIGHT)
    self.scrollFrame = self:CreateSuiteScrollFrame(self.body)
    self.content = CreateFrame("Frame", nil, self.scrollFrame)
    self.content:SetSize(CONTENT_WIDTH, BODY_HEIGHT); self.scrollFrame:SetScrollChild(self.content)
    for _, group in ipairs(Catalog.groups) do
        if #group.pages > 1 then
            for _, entry in ipairs(group.pages) do
                local key = entry[1]
                local tab = CreateFrame("Button", nil, sidebar, "BackdropTemplate")
                Suite.Theme:ButtonFeedback(tab)
                tab:SetSize(SIDEBAR_WIDTH - 40, 27)
                tab.label = Text(tab, 12, palette.muted); tab.label:SetPoint("LEFT", 14, 0)
                tab.label:SetSize(SIDEBAR_WIDTH - 62, 18); tab.label:SetWordWrap(false); tab.label:SetText(entry[2])
                tab.indicator = tab:CreateTexture(nil, "ARTWORK"); tab.indicator:SetWidth(2)
                tab.indicator:SetPoint("TOPLEFT", 0, -5); tab.indicator:SetPoint("BOTTOMLEFT", 0, 5)
                Suite.Theme:Texture(tab.indicator, 1)
                tab:SetScript("OnClick", function() self:Select(key) end)
                self.tabs[key] = tab
            end
        end
    end
    local navTitle = Text(sidebar, 10, palette.muted)
    navTitle:SetPoint("TOPLEFT", 24, -20); navTitle:SetText("SECTIONS")
    local function Crumb(x, width, label, callback)
        local button = CreateFrame("Button", nil, self.body)
        button:SetSize(width, 20); button:SetPoint("TOPLEFT", x, 0)
        button.label = Text(button, 11, palette.accent); button.label:SetPoint("LEFT"); button.label:SetText(label)
        button:SetScript("OnClick", function() if not InCombatLockdown() then callback(button) end end)
        return button
    end
    self.breadcrumbHome = Crumb(0, 48, "Home", function() self:Select("overview") end)
    self.breadcrumbGroup = Crumb(64, 240, "", function(button) self:Select(button.route) end)
    self.heading = Text(self.body, 24, palette.text)
    self.heading:SetPoint("TOPLEFT", 0, 0)
    self.heading:SetSize(CONTENT_WIDTH, 32); self.heading:SetWordWrap(false)
    self.favoriteButton = Suite.Theme:ActionButton(self.body, "Add to favorites", 182, 30, function() self:ToggleFavorite() end)
    self.favoriteButton:SetPoint("TOPRIGHT", self.heading, "TOPLEFT", CONTENT_WIDTH, -1)
    self.homeReview = Suite.Theme:ActionButton(self.body, "Review enabled features", 182, 30, function()
        if not InCombatLockdown() then self:Action("enabledFeatures", self.homeReview) end
    end)
    self.homeReview:SetPoint("TOPRIGHT", self.heading, "TOPLEFT", CONTENT_WIDTH, -1)
    self.description = Text(self.body, 12, palette.muted)
    self.description:SetPoint("TOPLEFT", 0, -31)
    self.description:SetWidth(CONTENT_WIDTH)
    self.description:SetHeight(34)
    self.description:SetJustifyV("TOP")
    self.note = Text(self.body, 11, palette.muted)
    self.note:SetPoint("BOTTOMLEFT", 0, -2)
    self.note:SetWidth(CONTENT_WIDTH)
    self.note:SetHeight(28)
    self.note:SetWordWrap(true)
    self.note:SetJustifyV("BOTTOM")
    frame:SetScript("OnShow", function()
        self:RefreshNewsBadge()
        self:FitToScreen()
        self:RecoverPosition()
        Suite.CharacterDashboard:RefreshView()
        Suite.Macros:SetVisible(self.page == "macros")
        Suite.Camping:SetSettingsVisible(self.page == "camping")
        Suite.MissingBuffs:SetSettingsVisible(self.page == "buffs")
    end)
    frame:SetScript("OnHide", function()
        if self.projectLink then self.projectLink:Hide() end
        if Suite.FeatureReview.frame then Suite.FeatureReview.frame:Hide() end
        self:RefreshNewsBadge()
        self:StopScrollDrags()
        if self.worldPreview then
            self.searchBox:ClearFocus()
            self.searchPopup:Hide()
            return
        end
        Suite.pending.levelingJournalLayout = nil
        Suite.pending.dashboardBuild, Suite.pending.dashboardView = nil, nil
        self:ClearSearch(); self:ClearSettingHighlight(); Suite.pending.settingsReveal = nil
        Suite.CharacterBrowser:SetVisible(false)
        Suite.pending.setupOpen = nil
        if self.page == "setup" then Suite.Setup:Dismiss() end
        Suite.ProfileSettings:Dismiss()
        Suite.BuffSettings:Dismiss()
        Suite.Macros:SetVisible(false)
        Suite.Camping:SetSettingsVisible(false)
        Suite.MissingBuffs:SetSettingsVisible(false)
        Suite.ProcAlerts:SetPreview(false)
        Suite.CombatIndicator:StopPreview()
        if self.macroPreview then self.macroPreview:ClearFocus() end
    end)
    frame:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_LEAVING_WORLD" then
            if self.projectLink then self.projectLink:Hide() end
            self:EndWorldPreview(true)
        end
        if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then self:RefreshProcSize(); return end
        if event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then self:FitToScreen(); return end
        if event ~= "GLOBAL_MOUSE_DOWN" or not self.searchPopup:IsShown() then return end
        local function Over(widget)
            if not widget.IsMouseOver then return false end
            local ok, value = pcall(widget.IsMouseOver, widget)
            return ok and Suite.IsReadable(value) and value == true
        end
        if not Over(self.searchBox) and not Over(self.searchPopup) then self.searchPopup:Hide() end
    end)
    local valid = not C_EventUtils or not C_EventUtils.IsEventValid
    if not valid then
        local ok, value = pcall(C_EventUtils.IsEventValid, "GLOBAL_MOUSE_DOWN")
        valid = ok and Suite.IsReadable(value) and value == true
    end
    if valid then pcall(frame.RegisterEvent, frame, "GLOBAL_MOUSE_DOWN") end
    pcall(frame.RegisterEvent, frame, "DISPLAY_SIZE_CHANGED")
    pcall(frame.RegisterEvent, frame, "UI_SCALE_CHANGED")
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:RegisterEvent("PLAYER_LEAVING_WORLD")
    self:FitToScreen()
    local saved = Suite.db.guiPosition
    if type(saved.x) == "number" and type(saved.y) == "number" then
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", saved.x * UIParent:GetWidth(), saved.y * UIParent:GetHeight())
    end
    self:Select("overview")
end

function GUI:RegisterSettings()
    if self.settingsCategory or not Suite.db then return end
    Suite.AfterCombat("settingsCategory", function()
        if self.settingsCategory or not Settings
            or type(Settings.RegisterCanvasLayoutCategory) ~= "function"
            or type(Settings.RegisterAddOnCategory) ~= "function" then return end

        local panel = CreateFrame("Frame", nil, UIParent)
        panel:Hide()
        local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        Suite.Theme:PanelLabel(title, 19)
        title:SetPoint("TOPLEFT", 16, -16)
        title:SetText("Forever Suite")
        local description = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        Suite.Theme:PanelLabel(description, 12); description:SetHeight(54); description:SetJustifyV("TOP")
        description:SetPoint("TOPLEFT", 16, -56)
        description:SetPoint("TOPRIGHT", -16, -56)
        description:SetJustifyH("LEFT")
        description:SetText("Open the Suite panel to choose features and customize your setup.\nType /wfs setup for the five-step guide, or /wfs for settings.")
        local button = Suite.Theme:ActionButton(panel, "Open Forever Suite", 220, 28)
        button:SetSize(220, 28)
        button:SetPoint("TOPLEFT", description, "BOTTOMLEFT", 0, -20)
        Suite.Theme:StyleAction(button, "primary")
        button:SetText("Open Forever Suite")
        button:SetScript("OnClick", function()
            if self.frame and self.frame:IsShown() then self:Toggle() else self:OpenFromSettings() end
        end)
        panel.openButton = button
        self.settingsPanel = panel
        self.settingsCategory = Settings.RegisterCanvasLayoutCategory(panel, "Forever Suite")
        Settings.RegisterAddOnCategory(self.settingsCategory)
    end)
end

function GUI:OpenFromSettings()
    if self.settingsOpenTimer then self.settingsOpenTimer:Cancel(); self.settingsOpenTimer = nil end
    Suite.AfterCombat("settingsOpen", function()
        local panel = SettingsPanel
        if panel and panel:IsShown() and type(panel.Close) == "function" then
            if type(panel.HasUnappliedSettings) == "function" and type(StaticPopup_Show) == "function" then
                local unapplied = panel:HasUnappliedSettings()
                if not Suite.IsReadable(unapplied) then return end
                if unapplied then
                    -- Keep Blizzard's choices; wait until its close/menu cleanup has finished.
                    StaticPopup_Show("GAME_SETTINGS_CONFIRM_DISCARD", nil, nil, nil, nil, function()
                        if self.settingsOpenTimer then self.settingsOpenTimer:Cancel() end
                        self.settingsOpenTimer = C_Timer.NewTimer(0, function()
                            self.settingsOpenTimer = nil
                            if not panel:IsShown() then self:OpenFromSettings() end
                        end)
                    end)
                    return
                end
            end
            panel:Close(true)
            if panel:IsShown() then return end
        end
        self:OpenPage(self.page or "overview")
    end)
end

-- Inputs use UIParent units, measured from the bottom left. Snap the
-- element's center independently on each axis, never outside this editor.
function GUI:SnapHUD(x, y, width, height)
    local layout = self.hudLayout
    if not layout or self.worldPreview ~= layout or not layout.snap or not layout.guides:IsShown()
        or InCombatLockdown() then return x, y end
    if math.abs(x - width / 2) <= 8 then x = width / 2 end
    if math.abs(y - height / 2) <= 8 then y = height / 2 end
    return x, y
end

-- The layout toolbar borrows only Suite-owned previews. Each module still
-- owns its drag rules, locks, saved position and combat teardown.
function GUI:HUDLayout()
    if self.hudLayout then return self.hudLayout end
    local layout = { entries = {
        { "Buffs", Suite.MissingBuffs }, { "Camping", Suite.Camping },
        { "Proc alerts", Suite.ProcAlerts }, { "Meters", Suite.DamageMeters },
    } }
    self.hudLayout = layout
    local guides = CreateFrame("Frame", nil, UIParent)
    guides:SetAllPoints(UIParent); guides:EnableMouse(false); guides:Hide()
    guides:SetFrameStrata("BACKGROUND")
    local vertical = guides:CreateTexture(nil, "BACKGROUND")
    vertical:SetPoint("TOP"); vertical:SetPoint("BOTTOM"); vertical:SetWidth(1)
    vertical:SetColorTexture(0.41, 0.84, 0.75, 0.75)
    local horizontal = guides:CreateTexture(nil, "BACKGROUND")
    horizontal:SetPoint("LEFT"); horizontal:SetPoint("RIGHT"); horizontal:SetHeight(1)
    horizontal:SetColorTexture(0.41, 0.84, 0.75, 0.75)
    layout.guides = guides
    local bar = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    layout.bar = bar
    bar:Hide(); bar:SetSize(486, 158); bar:SetFrameStrata("FULLSCREEN_DIALOG")
    bar:SetClampedToScreen(true); bar:SetPoint("TOP", UIParent, "TOP", 0, -62)
    Suite.Theme:Panel(bar)
    local handle = CreateFrame("Frame", nil, bar)
    handle:SetPoint("TOPLEFT"); handle:SetSize(486, 36)
    Suite.BindWindowDrag(bar, handle)
    local title = Text(handle, 13, palette.text)
    title:SetPoint("LEFT", 12, 0); title:SetSize(462, 22)
    title:SetText("HUD layout   ·   Drag unlocked previews to save their positions")
    function layout:Toggle(entry, show)
        if show == entry.active or show and InCombatLockdown() then return end
        local module = entry[2]
        if show and module.SetSettingsVisible then module:SetSettingsVisible(true) end
        entry.active = show
        local started = module:SetPreview(show)
        if show and not started then entry.active = false end
        if not entry.active and module.SetSettingsVisible then module:SetSettingsVisible(false) end
        Suite.Theme:StyleAction(entry.button, "normal", entry.active)
    end
    for i, entry in ipairs(layout.entries) do
        entry.active = false
        entry.button = Suite.Theme:ActionButton(bar, entry[1], 110, 30, function()
            if not InCombatLockdown() then layout:Toggle(entry, not entry.active) end
        end)
        entry.button:SetPoint("TOPLEFT", 12 + (i - 1) * 117, -37)
    end
    local all = Suite.Theme:ActionButton(bar, "Show all four", 134, 30, function()
        for _, entry in ipairs(layout.entries) do layout:Toggle(entry, true) end
    end)
    all:SetPoint("TOPLEFT", 12, -78)
    local combat = Suite.Theme:ActionButton(bar, "Combat text · 4s", 154, 30, function()
        if not InCombatLockdown() then Suite.CombatIndicator:Preview() end
    end)
    combat:SetPoint("TOPLEFT", 154, -78)
    layout.lines = Suite.Theme:ActionButton(bar, "Center guides", 158, 30, function()
        if InCombatLockdown() then return end
        guides:SetShown(not guides:IsShown())
        layout.snapButton:SetEnabled(guides:IsShown())
        Suite.Theme:StyleAction(layout.lines, "normal", guides:IsShown())
    end)
    layout.lines:SetPoint("TOPLEFT", 316, -78)
    layout.snapButton = Suite.Theme:ActionButton(bar, "Snap to center", 158, 30, function()
        if InCombatLockdown() or not guides:IsShown() then return end
        layout.snap = not layout.snap
        Suite.Theme:StyleAction(layout.snapButton, "normal", layout.snap)
        layout.snapButton.label:SetText(layout.snap and "Snap to center · On" or "Snap to center · Off")
    end)
    layout.snapButton:SetPoint("TOPLEFT", 316, -116)
    local hint = Text(bar, 12, palette.muted)
    hint:SetPoint("TOPLEFT", 12, -114); hint:SetSize(296, 36)
    hint:SetText("With snapping on, drop within 8 px of a guide.\nDocked meters keep their relative positions.")
    function layout:SetPreview(show)
        if show and InCombatLockdown() then return end
        if show then
            guides:Show(); bar:Show()
            self.snapButton:SetEnabled(true)
            self.snapButton.label:SetText(self.snap and "Snap to center · On" or "Snap to center · Off")
            Suite.Theme:StyleAction(self.lines, "normal", true)
            return true
        end
        guides:Hide(); bar:Hide()
        for _, entry in ipairs(self.entries) do self:Toggle(entry, false) end
        Suite.CombatIndicator:StopPreview()
    end
    return layout
end

function GUI:StartWorldPreview(owner)
    if InCombatLockdown() or self.worldPreview or not self.frame or not self.frame:IsShown() then return end
    local start = owner.SetPreview or owner.Preview
    if not start(owner, true) then return end
    if not self.previewReturn then
        local frame = CreateFrame("Frame", "WoWForeverSuitePreviewReturn", UIParent)
        frame:Hide(); frame:SetSize(190, 28); frame:SetPoint("TOP", UIParent, "TOP", 0, -24)
        frame:SetFrameStrata("TOOLTIP")
        local button = Suite.Theme:ActionButton(frame, "Return to settings", 190, 28)
        frame.button = button
        button:SetPoint("CENTER")
        button:SetScript("OnClick", function() self:EndWorldPreview(true) end)
        frame:SetScript("OnHide", function() self:EndWorldPreview(true) end)
        table.insert(UISpecialFrames, frame:GetName())
        self.previewReturn = frame
    end
    Suite.pending.guiPreviewReturn = nil
    self.worldPreview = owner
    self.frame:Hide()
    self.previewReturn:Show()
end

function GUI:EndWorldPreview(restore, endedOwner)
    local owner = self.worldPreview
    if not owner then return end
    if endedOwner and endedOwner ~= owner then
        if owner == self.hudLayout then
            for _, entry in ipairs(owner.entries) do
                if entry[2] == endedOwner and entry.active then
                    entry.active = false
                    Suite.Theme:StyleAction(entry.button, "normal", false)
                    if endedOwner.SetSettingsVisible then endedOwner:SetSettingsVisible(false) end
                end
            end
        end
        return
    end
    self.worldPreview = nil
    self.previewReturn:Hide()
    if not endedOwner then
        local stop = owner.SetPreview or owner.StopPreview
        stop(owner, false)
    end
    if restore then
        Suite.AfterCombat("guiPreviewReturn", function()
            self.frame:Show(); self.frame:Raise()
            if self.page == "buffs" then Suite.BuffSettings:Refresh() end
        end)
    end
end

function GUI:Toggle()
    if not Suite.db then return end
    if self.worldPreview then self:EndWorldPreview(true); return end
    if InCombatLockdown() then
        if self.frame and self.frame:IsShown() then
            Suite.pending.guiOpen = nil
            self.frame:Hide()
        else Suite.AfterCombat("guiOpen", function() self:Toggle() end) end
        return
    end
    Suite.pending.guiOpen = nil
    self:Initialize()
    if not self.frame:IsShown() then self:Select(self.page or "overview") end
    self.frame:SetShown(not self.frame:IsShown())
    if self.frame:IsShown() then self.frame:Raise() end
end

function GUI:TogglePage(key, owner)
    if not self:NavigationPreviewEnabled() then key = Catalog.previewFallback[key] or key end
    if not InCombatLockdown() and self.frame and self.frame:IsShown() and self.page == key and self.body:IsShown() then return self:Toggle() end
    return self:OpenPage(key, nil, owner)
end

function GUI:OpenPage(key, view, owner)
    if not Suite.db then return end
    local preview = self:NavigationPreviewEnabled()
    if not preview then key = Catalog.previewFallback[key] or key end
    if not Catalog:Page(key, preview) then return end
    if key == "setup" and not self.setupPanel and InCombatLockdown() then Suite.Setup:Open(); return end
    if InCombatLockdown() then Suite.AfterCombat("guiOpen", function() self:OpenPage(key, view, owner) end); return end
    self:EndWorldPreview(false)
    Suite.pending.guiPreviewReturn = nil
    Suite.pending.guiOpen = nil
    self:Initialize()
    self:Select(key, view)
    self.frame:Show()
    Suite.PlaceWindow(self.frame, owner)
    self.frame:Raise()
end

function GUI:OpenMeters(index, owner)
    if not Suite.db then return end
    if InCombatLockdown() then Suite.AfterCombat("guiOpen", function() self:OpenMeters(index, owner) end); return end
    self:EndWorldPreview(false)
    Suite.pending.guiPreviewReturn = nil
    Suite.pending.guiOpen = nil
    self:Initialize()
    if index and index ~= self.meterIndex then self:FinishMeterInputs() end
    if index == 1 or index == 2 or index == 3 then self.meterIndex = index end
    self:Select("meters")
    self.frame:Show()
    Suite.PlaceWindow(self.frame, owner)
    self.frame:Raise()
end

function GUI:ToggleMeterPage(index, owner)
    if not InCombatLockdown() and self.frame and self.frame:IsShown()
        and self.page == "meters" and self.meterIndex == index then return self:Toggle() end
    return self:OpenMeters(index, owner)
end

local function MeterNumber(value)
    return Suite.IsReadable(value) and type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function MeterValueText(value)
    return string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", "")
end

function GUI:CommitMeterValues()
    if self.meterTimer then self.meterTimer:Cancel(); self.meterTimer = nil end
    local pending = self.meterPending or {}
    self.meterPending = {}
    for _, edit in pairs(pending) do
        if edit.key == "gap" then Suite.db.meterGap = edit.value; Suite.DamageMeters:Apply()
        else Suite.DamageMeters:SetOption(edit.index, edit.key, edit.value) end
    end
    self:RefreshMeters()
end

function GUI:QueueMeterValue(index, key, value)
    if not MeterNumber(value) then return end
    self.meterPending = self.meterPending or {}
    local id = key == "gap" and "gap" or index .. ":" .. key
    self.meterPending[id] = { index = index, key = key, value = value }
    if not self.meterTimer and C_Timer and C_Timer.NewTimer then
        self.meterTimer = C_Timer.NewTimer(0.05, function() self.meterTimer = nil; self:CommitMeterValues() end)
    elseif not C_Timer or not C_Timer.NewTimer then self:CommitMeterValues() end
end

function GUI:FinishMeterInputs()
    for _, field in pairs(self.meterFields or {}) do
        if field.HasFocus and field:HasFocus() then field:ClearFocus() end
    end
    self:CommitMeterValues()
end

function GUI:BuildMeters()
    if self.meterPanel then self.meterPanel:Show(); return end
    local panel = CreateFrame("Frame", nil, self.content)
    self.meterPanel, self.meterFields, self.meterButtons, self.meterIndex = panel, {}, {}, self.meterIndex or 1
    panel:SetPoint("TOPLEFT", 0, -154); panel:SetSize(514, 554)
    local function Button(name, x, y, width, callback)
        local button = Suite.Theme:ActionButton(panel, "", width, 30, function() self:FinishMeterInputs(); callback() end)
        self.meterButtons[name] = button
        button:SetPoint("TOPLEFT", x, -y)
        return button
    end
    for index = 1, 3 do
        local index = index
        local tab = Button("window" .. index, (index - 1) * 86, 0, 78, function()
            self.meterIndex = index; self:RefreshMeters()
        end)
        tab.label:SetText("Window " .. index)
    end
    Button("test", 264, 0, 248, function()
        if Suite.DamageMeters.preview then Suite.DamageMeters:SetPreview(false)
        else self:StartWorldPreview(Suite.DamageMeters) end
    end)
    Button("shown", 0, 38, 248, function()
        local settings = Suite.db.meterWindows[self.meterIndex]
        Suite.DamageMeters:SetOption(self.meterIndex, "shown", not settings.shown)
    end)
    Button("classColors", 264, 38, 248, function()
        local settings = Suite.db.meterWindows[self.meterIndex]
        Suite.DamageMeters:SetOption(self.meterIndex, "classColors", not settings.classColors)
    end)
    local function Field(key, label, x, y, low, high, percent)
        local caption = Text(panel, 11, palette.muted)
        caption:SetPoint("TOPLEFT", x, -y - 6); caption:SetSize(176, 17); caption:SetWordWrap(false); caption:SetText(label)
        local input = CreateFrame("EditBox", nil, panel, "BackdropTemplate")
        input:SetSize(64, 24); input:SetPoint("TOPLEFT", x + 184, -y)
        Suite.Theme:Font(input, 11); input:SetTextColor(unpack(palette.text))
        input:SetJustifyH("RIGHT"); input:SetAutoFocus(false); input:SetMaxLetters(8); input:SetTextInsets(6, 6, 0, 0)
        Suite.Theme:Field(input)
        local slider = CreateFrame("Slider", nil, panel)
        input.slider, input.caption = slider, caption
        slider:SetSize(248, 18); slider:SetPoint("TOPLEFT", x, -y - 32)
        slider:SetOrientation("HORIZONTAL"); slider:SetMinMaxValues(low, high); slider:SetValueStep(1); slider:SetObeyStepOnDrag(true)
        slider:EnableMouse(true); slider:EnableMouseWheel(true)
        slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
        local thumb = slider:GetThumbTexture()
        if thumb then thumb:SetSize(12, 16); thumb:SetColorTexture(unpack(palette.accent)) end
        local track = slider:CreateTexture(nil, "BACKGROUND")
        track:SetPoint("LEFT", 6, 0); track:SetPoint("RIGHT", -6, 0); track:SetHeight(3); track:SetColorTexture(0.17, 0.25, 0.29)
        slider.fill = slider:CreateTexture(nil, "ARTWORK")
        slider.fill:SetPoint("LEFT", 6, 0); slider.fill:SetHeight(3); slider.fill:SetColorTexture(0.20, 0.54, 0.49)
        function slider:PaintValue(value)
            self.fill:SetWidth(math.max(1, 236 * (value - low) / (high - low)))
            self.fill:SetShown(value > low)
        end
        slider:SetScript("OnValueChanged", function(_, value)
            if self.meterSyncing or not MeterNumber(value) then return end
            value = math.max(low, math.min(high, value))
            slider:PaintValue(value); input:SetText(MeterValueText(value))
            self:QueueMeterValue(self.meterIndex, key, percent and value / 100 or value)
        end)
        slider:SetScript("OnMouseDown", function() self:FinishMeterInputs() end)
        slider:SetScript("OnMouseUp", function() self:CommitMeterValues() end)
        slider:SetScript("OnMouseWheel", function(_, direction)
            local value = slider:GetValue()
            if MeterNumber(value) and MeterNumber(direction) then slider:SetValue(math.max(low, math.min(high, value + direction))) end
        end)
        slider:SetScript("OnEnter", function() if thumb then thumb:SetColorTexture(0.65, 0.95, 0.87) end end)
        slider:SetScript("OnLeave", function() if thumb then thumb:SetColorTexture(unpack(palette.accent)) end end)
        input:SetScript("OnEditFocusGained", function() input.editIndex = self.meterIndex end)
        input:SetScript("OnEnterPressed", function() input:ClearFocus() end)
        input:SetScript("OnEscapePressed", function() input.cancelEdit = true; input:ClearFocus(); self:RefreshMeters() end)
        input:SetScript("OnEditFocusLost", function()
            local index = input.editIndex or self.meterIndex
            input.editIndex = nil
            if input.cancelEdit then input.cancelEdit = nil; return end
            local text = input:GetText()
            local value = Suite.IsReadable(text) and tonumber(text)
            if MeterNumber(value) then
                value = math.max(low, math.min(high, value))
                self:QueueMeterValue(index, key, percent and value / 100 or value)
                self:CommitMeterValues()
            end
            self:RefreshMeters()
        end)
        self.meterFields[key] = input
    end
    Field("width", "Width", 0, 82, 240, 1600); Field("height", "Height", 264, 82, 120, 1000)
    Field("rowHeight", "Bar height", 0, 144, 18, 32); Field("fontSize", "Text size", 264, 144, 9, 16)
    Field("opacity", "Background opacity (%)", 0, 206, 20, 100, true); Field("gap", "Gap between snapped windows", 264, 206, 0, 16)
    Button("numbers", 0, 270, 248, function()
        local settings = Suite.db.meterWindows[self.meterIndex]
        Suite.DamageMeters:SetOption(self.meterIndex, "numbers", settings.numbers == "compact" and "full" or "compact")
    end)
    Button("snap", 264, 270, 248, function()
        Suite.db.meterSnap = not Suite.db.meterSnap; self:RefreshMeters()
    end)
    Button("lock", 0, 318, 160, function() Suite.DamageMeters:SetLocked(not Suite.db.meterLocked) end)
    Button("reset", 172, 318, 168, function() Suite.DamageMeters:Reset(self.meterIndex) end).label:SetText("Reset window layout")
    Button("detach", 352, 318, 160, function() Suite.DamageMeters:Detach() end).label:SetText("Detach windows")
    Button("content", 0, 356, 248, function()
        local index=self.meterIndex
        self:Choose(self.meterButtons.content,{{value="minimal",label="Primary value"},{value="standard",label="Standard"},
            {value="paired",label="Total + rate"},{value="complete",label="Total, rate, share"}},Suite.db.meterWindows[index].content,function(value)
            if self.meterIndex==index then Suite.DamageMeters:SetOption(index,"content",value);self:RefreshMeters() end
        end)
    end)
    Button("icons", 264, 356, 248, function()
        local settings = Suite.db.meterWindows[self.meterIndex]
        Suite.DamageMeters:SetOption(self.meterIndex, "icons", not settings.icons)
    end)
    Button("pinSelf", 0, 394, 248, function()
        local settings = Suite.db.meterWindows[self.meterIndex]
        Suite.DamageMeters:SetOption(self.meterIndex, "pinSelf", not settings.pinSelf)
    end)
    Button("minimized", 264, 394, 248, function()
        local settings = Suite.db.meterWindows[self.meterIndex]
        Suite.DamageMeters:SetOption(self.meterIndex, "minimized", not settings.minimized)
    end)
    Button("visibility", 0, 432, 248, function()
        local index=self.meterIndex
        self:Choose(self.meterButtons.visibility,{{value="always",label="Always"},{value="combat",label="In combat"},{value="group",label="In a group"}},
            Suite.db.meterWindows[index].visibility,function(value)
                if self.meterIndex==index then Suite.DamageMeters:SetOption(index,"visibility",value);self:RefreshMeters() end
            end)
    end)
    Button("clickThrough", 264, 432, 248, function()
        local settings = Suite.db.meterWindows[self.meterIndex]
        Suite.DamageMeters:SetOption(self.meterIndex, "clickThrough", not settings.clickThrough)
    end)
    Button("density", 0, 470, 248, function()
        local index = self.meterIndex
        local settings = Suite.db.meterWindows[index]
        self:Choose(self.meterButtons.density, {
            { value = 18, label = "Compact · 18 px rows, 12 px text" },
            { value = 22, label = "Standard · 22 px rows, 14 px text" },
            { value = 28, label = "Large · 28 px rows, 16 px text" },
        }, nil, function(height)
            if index ~= self.meterIndex or settings ~= Suite.db.meterWindows[index] then return end
            settings.rowHeight, settings.fontSize = height, height == 18 and 12 or height == 22 and 14 or 16
            Suite.DamageMeters:Apply(); self:RefreshMeters()
        end)
    end).label:SetText("Row and text presets")
    Button("layout", 264, 470, 248, function() self:Action("hudLayout") end).label:SetText("Arrange HUD elements")
    local inputHint = Text(panel, 12, palette.muted)
    inputHint:SetPoint("TOPLEFT", 0, -512); inputHint:SetSize(512, 36); inputHint:SetJustifyV("TOP")
    inputHint:SetText("Shift-click a bar to keep details open. Use /wfs to restore mouse input.")
    panel:SetScript("OnHide", function()
        for _, field in pairs(self.meterFields) do field.cancelEdit = true; field:ClearFocus(); field.cancelEdit = nil; field.editIndex = nil end
        self:CommitMeterValues()
    end)
end

function GUI:RefreshMeters()
    if not self.meterPanel or self.page ~= "meters" then return end
    Suite.DamageMeters:Normalize()
    local index = self.meterIndex or 1
    local settings, buttons = Suite.db.meterWindows[index], self.meterButtons
    for i = 1, 3 do Suite.Theme:StyleAction(buttons["window" .. i], "normal", i == index) end
    buttons.test.label:SetText(Suite.DamageMeters.preview and "Stop test"
        or #Suite.DamageMeters.windows == 3 and "Test windows" or "Test both windows")
    buttons.shown.label:SetText((Suite.DamageMeters.preview and "After test, Window " or "Show Window ") .. index .. ": " .. (settings.shown and "On" or "Off"))
    buttons.classColors.label:SetText(settings.classColors and "Bars: class colors" or "Bars: Suite teal")
    buttons.numbers.label:SetText(settings.numbers == "compact" and "Numbers: compact" or "Numbers: full")
    buttons.content.label:SetText("Values: " .. ({ minimal = "Primary", standard = "Standard", paired = "Total + rate", complete = "Total, rate, share" })[settings.content])
    buttons.icons.label:SetText("Class / spec icons: " .. (settings.icons and "On" or "Off"))
    buttons.pinSelf.label:SetText("Keep my row visible: " .. (settings.pinSelf and "On" or "Off"))
    buttons.minimized.label:SetText(settings.minimized and "Window: Minimized" or "Window: Expanded")
    buttons.visibility.label:SetText("Visible: " .. ({ always = "Always", combat = "In combat", group = "In a group" })[settings.visibility])
    buttons.clickThrough.label:SetText("Mouse input: " .. (settings.clickThrough and "Off" or "On"))
    buttons.snap.label:SetText("Snap windows: " .. (Suite.db.meterSnap and "On" or "Off"))
    buttons.lock.label:SetText(Suite.db.meterLocked and "Windows: Locked" or "Windows: Unlocked")
    buttons.detach:SetEnabled(Suite.db.meterDock.anchor ~= nil)
    self.meterSyncing = true
    for key, field in pairs(self.meterFields) do
        local value = key == "gap" and Suite.db.meterGap or settings[key]
        local id = key == "gap" and "gap" or index .. ":" .. key
        local pending = self.meterPending and self.meterPending[id]
        if pending then value = pending.value end
        if key == "opacity" then value = value * 100 end
        if not field.HasFocus or not field:HasFocus() then
            field:SetText(MeterValueText(value))
        end
        field.slider:SetValue(value); field.slider:PaintValue(value)
    end
    self.meterSyncing = nil
end

function GUI:RefreshCamping()
    if self.page == "camping" and self.rows[2] then self.rows[2].value:SetText(Suite.Camping:GetPose().label) end
end

local function MacroButton(parent, x, y, width, label, callback)
    local button = Suite.Theme:ActionButton(parent, label, width, 28, callback)
    button:SetPoint("TOPLEFT", x, y)
    return button
end

function GUI:ChooseMacroItem()
    if InCombatLockdown() then return end
    local macros, entry = Suite.Macros, self.macroSelected
    if not entry or not macros:Applicable(entry) then return end
    local recipe = macros.byRecipe[entry.recipe]
    if recipe.spell then return end
    if recipe.foodChoice then
        macros:OpenPetFoodPicker(self.macroChoose, entry, function() return self.macroSelected == entry end)
        return
    end
    macros.snapshot = Suite.MacroItems:Scan()
    local choices, choiceNote = Suite.MacroItems:Choices(macros.snapshot, entry.recipe)
    local function Choose(id)
        if InCombatLockdown() or self.macroSelected ~= entry then return end
        entry.item = id
        macros.statuses[entry] = nil
        macros.statusErrors[entry] = nil
        macros:Queue()
        self:RefreshMacros()
    end
    Suite.Menus.CreateContextMenu(self.macroChoose, function(_, root)
        if choiceNote then root:CreateTitle(choiceNote) end
        if entry.recipe ~= "item" then root:CreateButton("Select automatically", function() Choose(nil) end) end
        for _, item in ipairs(choices) do
            local id = item.id
            root:CreateButton(Suite.Items:IconText(id, item.name .. " (" .. item.count .. " carried)"), function() Choose(id) end)
        end
        if #choices == 0 and not choiceNote then root:CreateTitle("No suitable items in your bags.") end
    end)
end

local function MacroGroup(entry)
    local recipe = Suite.Macros.byRecipe[entry.recipe]
    return recipe.class and recipe.class:sub(1, 1) .. recipe.class:sub(2):lower() .. " Macros"
        or entry.recipe == "item" and "Item Macros" or "General"
end

function GUI:RemoveMacroChoice(entry)
    if not entry or not Suite.Macros:RemoveItem(entry) then return end
    if self.macroSelected == entry then self.macroSelected = Suite.Macros:Entries()[1] end
    self:RefreshMacros()
end

function GUI:BuildMacros()
    if self.macroPanel then self:RefreshMacros(); return end
    local panel = CreateFrame("Frame", nil, self.content)
    self.macroPanel = panel
    panel:SetPoint("TOPLEFT", 0, -88)
    panel:SetSize(780, 390)
    panel:Show()
    self.macroSelected = Suite.Macros:Entries()[1]
    local list = self:CreateSuiteScrollFrame(panel)
    self.macroListScroll = list
    list:SetPoint("TOPLEFT", 0, 0); list:SetSize(248, 346)
    local listContent = CreateFrame("Frame", nil, list)
    self.macroListContent = listContent
    listContent:SetSize(248, 1); list:SetScrollChild(listContent)
    self.macroCollapsed = self.macroCollapsed or {}
    self.macroListHeadings = {}
    for i = 1, 3 do
        local heading = MacroButton(listContent, 0, 0, 248, "", function()
            local button = self.macroListHeadings[i]
            if not button.group then return end
            self.macroCollapsed[button.group] = not self.macroCollapsed[button.group] or nil
            button.label:SetText((self.macroCollapsed[button.group] and "+ " or "− ") .. button.group)
            self:RefreshMacros()
        end)
        heading:SetHeight(22); heading:Hide()
        heading:EnableMouseWheel(true)
        heading:SetScript("OnMouseWheel", function(_, delta) list:GetScript("OnMouseWheel")(list, delta) end)
        self.macroListHeadings[i] = heading
    end
    self.macroRows = {}
    -- Prepare the bounded recipe/item capacity outside combat. Refresh only
    -- changes entries; the native scroll child clips rows to this viewport.
    for i = 1, Suite.Macros:VisibleCapacity() do
        local row = MacroButton(listContent, 0, -(i - 1) * 52, 248, "", function()
            local selected = self.macroRows[i].entry
            if selected then
                self.macroSelected, self.macroReveal = selected, selected
                self:RefreshMacros()
            end
        end)
        row:SetHeight(46)
        row.label:ClearAllPoints()
        row.label:SetPoint("TOPLEFT", 10, -7)
        row.label:SetJustifyH("LEFT")
        row.subtitle = Text(row, 10, palette.muted)
        row.subtitle:SetPoint("TOPLEFT", 10, -26)
        row.subtitle:SetSize(228, 16)
        row.subtitle:SetWordWrap(false)
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", function(_, delta) list:GetScript("OnMouseWheel")(list, delta) end)
        row.discard = MacroButton(row, 180, -10, 62, "Discard", function()
            local entry = row.entry
            if entry and not entry.created then self:RemoveMacroChoice(entry) end
        end)
        Suite.Theme:StyleAction(row.discard, "danger")
        row.discard:SetHeight(26)
        row.discard:SetFrameLevel(row:GetFrameLevel() + 1)
        row.discard:Hide()
        row.discard:EnableMouseWheel(true)
        row.discard:SetScript("OnMouseWheel", function(_, delta) list:GetScript("OnMouseWheel")(list, delta) end)
        self.macroRows[i] = row
    end
    self.macroAdd = MacroButton(panel, 0, -357, 248, "+ Add item macro", function()
        local entry, message = Suite.Macros:AddItem()
        if entry then
            self.macroSelected = entry
            self.macroCollapsed[MacroGroup(entry)] = nil
            self.macroReveal = entry
        else Suite.Macros.statuses[self.macroSelected] = message end
        self:RefreshMacros()
        if entry then self:ChooseMacroItem() end
    end)
    self.macroTitle = Text(panel, 16, palette.text)
    self.macroTitle:SetPoint("TOPLEFT", 288, 0)
    self.macroTitle:SetSize(492, 22)
    self.macroName = Text(panel, 11, palette.gold)
    self.macroName:SetPoint("TOPLEFT", 288, -24)
    self.macroName:SetSize(492, 18)
    self.macroHelp = Text(panel, 11, palette.muted)
    self.macroHelp:SetPoint("TOPLEFT", 288, -47)
    self.macroHelp:SetSize(492, 52)
    self.macroHelp:SetJustifyV("TOP")
    self.macroChoose = MacroButton(panel, 288, -105, 492, "Choose / change item", function() self:ChooseMacroItem() end)
    self.macroCombat = Suite.Theme:CheckButton(panel)
    self.macroCombat:SetPoint("TOPLEFT", 286, -146)
    self.macroCombat:SetSize(24, 24)
    self.macroCombat.label = Text(self.macroCombat, 10, palette.text)
    self.macroCombat.label:SetPoint("TOPLEFT", 29, -3)
    self.macroCombat.label:SetSize(460, 36)
    self.macroCombat:SetScript("OnClick", function(button)
        if InCombatLockdown() then self:RefreshMacros(); return end
        self.macroSelected.combat = button:GetChecked() == true
        Suite.Macros.statuses[self.macroSelected] = nil
        Suite.Macros:Queue()
        self:RefreshMacros()
    end)
    self.macroRemove = MacroButton(panel, 288, -146, 492, "Remove choice · game macro is kept", function()
        self:RemoveMacroChoice(self.macroSelected)
    end)
    self.macroStatus = Text(panel, 10, palette.muted)
    self.macroStatus:SetPoint("TOPLEFT", 288, -191)
    self.macroStatus:SetSize(492, 36)
    self.macroStatus:SetJustifyV("TOP")
    local caption = Text(panel, 10, palette.gold)
    caption:SetPoint("TOPLEFT", 288, -229)
    self.macroPreviewCaption = caption
    local scroll = self:CreateSuiteScrollFrame(panel)
    scroll:SetPoint("TOPLEFT", 288, -247)
    scroll:SetSize(464, 93)
    local preview = CreateFrame("EditBox", nil, scroll)
    self.macroPreview = preview
    preview:SetSize(460, 240)
    preview:SetMultiLine(true)
    Suite.Theme:Font(preview, 11)
    preview:SetAutoFocus(false)
    scroll:SetScrollChild(preview)
    preview:SetScript("OnTextChanged", function(box, user)
        if user then box:SetText(self.macroPreviewBody or "") end
    end)
    preview:SetScript("OnEscapePressed", function(box) box:ClearFocus(); self.frame:Hide() end)
    local savedScroll = self:CreateSuiteScrollFrame(panel)
    self.macroSavedScroll = savedScroll
    savedScroll:SetPoint("TOPLEFT", 288, -69)
    savedScroll:SetSize(464, 113)
    local saved = CreateFrame("EditBox", nil, savedScroll)
    self.macroSavedText = saved
    saved:SetSize(460, 240); saved:SetMultiLine(true); saved:SetAutoFocus(false)
    Suite.Theme:Font(saved, 11)
    savedScroll:SetScrollChild(saved)
    saved:SetScript("OnTextChanged", function(box, user)
        if user then box:SetText(self.macroReview and self.macroReview.saved or "") end
    end)
    local function CancelReview()
        self.macroReview = nil
        self:RefreshMacros()
    end
    saved:SetScript("OnEscapePressed", CancelReview)
    panel:HookScript("OnHide", function()
        self.macroReview, self.macroConflict = nil, nil
        saved:ClearFocus(); saved:SetText("")
    end)
    self.macroSave = MacroButton(panel, 288, -357, 492, "Create macro", function()
        if InCombatLockdown() then return end
        if self.macroConflict then
            self.macroReview = self.macroConflict
            self:RefreshMacros()
            savedScroll:SetVerticalScroll(0); scroll:SetVerticalScroll(0)
        else Suite.Macros:Save(self.macroSelected) end
    end)
    self.macroCancel = MacroButton(panel, 288, -357, 238, "Keep saved macro", CancelReview)
    self.macroReplace = MacroButton(panel, 534, -357, 246, "Replace saved macro", function()
        local review = self.macroReview
        self.macroReview = nil
        if review and review.entry == self.macroSelected then Suite.Macros:Save(review.entry, false, nil, review) end
        self:RefreshMacros()
    end)
    Suite.Theme:StyleAction(self.macroReplace, "danger")
    -- Multiline edit boxes can receive input beyond their scroll viewport.
    -- Keep the save action above the copyable preview's entire input frame.
    Suite.Theme:StyleAction(self.macroSave, "primary")
    self.macroSave:SetFrameLevel(preview:GetFrameLevel() + 1)
    self.macroCancel:SetFrameLevel(preview:GetFrameLevel() + 1)
    self.macroReplace:SetFrameLevel(preview:GetFrameLevel() + 1)
    self:RefreshMacros()
end

function GUI:LayoutMacroList()
    if not self.macroListScroll then return end
    if InCombatLockdown() then
        Suite.pending.macroListLayout = function() self:LayoutMacroList() end
        return
    end
    Suite.pending.macroListLayout = nil
    local entries, scroll = Suite.Macros:Entries(), self.macroListScroll
    local viewport = scroll:GetHeight()
    if not ScrollNumber(viewport) or viewport <= 0 then return end
    local y, bottom, group, headingIndex = 0, 0, nil, 0
    for index, entry in ipairs(entries) do
        local nextGroup = MacroGroup(entry)
        if nextGroup ~= group then
            if group then y = y + 4 end
            headingIndex = headingIndex + 1
            local heading = self.macroListHeadings[headingIndex]
            heading:ClearAllPoints(); heading:SetPoint("TOPLEFT", 0, -y)
            heading.group = nextGroup
            heading.label:SetText((self.macroCollapsed[nextGroup] and "+ " or "− ") .. nextGroup); heading:Show()
            bottom = y + 22
            y, group = y + 24, nextGroup
        end
        local row = self.macroRows[index]
        local expanded = not self.macroCollapsed[nextGroup]
        row:SetShown(expanded)
        row.listTop = expanded and y or nil
        if expanded then
            row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -y)
            bottom = y + 46
            y = y + 52
        end
    end
    for index = headingIndex + 1, #self.macroListHeadings do self.macroListHeadings[index]:Hide() end
    local height = math.max(1, bottom)
    scroll.suiteMaximum = math.max(0, height - viewport)
    self.macroListContent:SetHeight(height)
    local offset = math.max(0, math.min(scroll.suiteMaximum, scroll.suiteOffset or 0))
    if self.macroReveal then
        for index, entry in ipairs(entries) do
            if entry == self.macroReveal then
                local top = self.macroRows[index].listTop
                if top then
                    local bottom = top + 46
                    if top < offset then offset = top
                    elseif bottom > offset + viewport then offset = bottom - viewport end
                end
                break
            end
        end
        self.macroReveal = nil
    end
    scroll.suiteOffset = offset
    scroll:SetVerticalScroll(offset); self:SyncScrollBar(scroll)
end

function GUI:RefreshMacros()
    if not self.macroPanel then return end
    local macros = Suite.Macros
    local entries = macros:Entries()
    local entry = self.macroSelected
    local present = false
    for _, candidate in ipairs(entries) do if candidate == entry then present = true end end
    if not present then entry = entries[1]; self.macroSelected = entry end
    local recipe = macros.byRecipe[entry.recipe]
    local snapshot = macros.snapshot or { incomplete = true }
    for i, row in ipairs(self.macroRows) do
        local record = entries[i]
        row.entry = record
        local draft = record and record.recipe == "item" and not record.created
        row.discard:SetShown(draft == true)
        row.discard:SetEnabled(not InCombatLockdown())
        row.label:SetWidth(draft and 154 or 228)
        row.subtitle:SetWidth(draft and 154 or 228)
        row:SetShown(record ~= nil and not self.macroCollapsed[MacroGroup(record)])
        if record then
            local rowRecipe = macros.byRecipe[record.recipe]
            local title = rowRecipe.class and rowRecipe.title:gsub("^.- · ", "") or rowRecipe.title
            row.label:SetText(record.recipe == "item" and record.name or title)
            row.subtitle:SetText(record.created and (rowRecipe.class and "Created · General tab" or "General macros") or "Not created")
            Fill(row, record == entry and Suite.Theme.active or palette.row)
        end
    end
    self:LayoutMacroList()
    local paused = InCombatLockdown()
    self.macroTitle:SetText(recipe.title)
    self.macroName:SetText(entry.name .. " · General macros")
    self.macroHelp:SetText(recipe.help)
    local body, detail, pending, ready, selectedItem = macros:Generate(entry, snapshot)
    local choice = selectedItem or (entry.item and snapshot.byID and snapshot.byID[entry.item])
    self.macroChoose.label:SetText(entry.item and (choice and choice.name or "Chosen item · " .. entry.item)
        or (choice and "Auto: " .. choice.name or (recipe.foodChoice and "Choose pet food from bags"
            or entry.recipe == "item" and "Choose a carried item" or "Automatic · choose an override")))
    self.macroChoose:SetShown(not recipe.spell and not recipe.body)
    self.macroChoose:SetEnabled(not paused)
    self.macroAdd:SetEnabled(not paused)
    self.macroCombat:SetShown(entry.recipe == "food" or entry.recipe == "water")
    self.macroCombat:SetChecked(entry.combat == true)
    self.macroCombat:SetEnabled(not paused)
    self.macroRemove:SetShown(entry.recipe == "item")
    self.macroRemove.label:SetText(entry.created and "Remove choice · game macro is kept" or "Discard draft")
    self.macroRemove:SetEnabled(not paused)
    self.macroCombat.label:SetText(entry.recipe == "food" and "Combat: Healthstone + healing potion\nBoth are attempted when pressed." or "Combat: mana potion")
    self.macroPreviewBody = body or "#showtooltip"
    self.macroPreviewCaption:SetText(body == "#showtooltip" and not pending
        and "Preview · placeholder only. This macro has no action."
        or "Preview · select and copy the generated text")
    self.macroPreview:SetText(self.macroPreviewBody)
    local status, statusError, conflict, blocked = macros:PreviewStatus(entry, body, detail, pending)
    self.macroConflict = conflict
    local review = self.macroReview
    if review and (paused or not conflict or review.entry ~= entry or review.index ~= conflict.index
        or review.saved ~= conflict.saved or review.proposed ~= body) then
        self.macroReview, review = nil, nil
    end
    self.macroSavedScroll:SetShown(review ~= nil)
    self.macroCancel:SetShown(review ~= nil)
    self.macroReplace:SetShown(review ~= nil)
    self.macroSave:SetShown(not review)
    if review then
        self.macroHelp:SetText("Saved General macro")
        self.macroChoose:Hide(); self.macroCombat:Hide(); self.macroRemove:Hide()
        self.macroSavedText:SetText(review.saved)
        self.macroPreviewCaption:SetText("Proposed replacement")
        status, statusError = "Replacing this General macro changes it for all characters. Your manual edits will be lost.", true
    else
        self.macroSavedText:ClearFocus(); self.macroSavedText:SetText("")
    end
    if not statusError and status == recipe.help then status = nil end
    self.macroStatus:SetText(paused and "Changes are paused until combat ends." or status or "")
    local statusColor = (paused or statusError) and palette.error
        or (statusError == false and palette.accent) or palette.muted
    self.macroStatus:SetTextColor(unpack(statusColor))
    self.macroSave.label:SetText(conflict and "Review changes" or blocked and "Macro unavailable"
        or entry.created and "Update macro" or (not pending and not ready and recipe.slot and "Create placeholder" or "Create macro"))
    self.macroSave:SetEnabled(not blocked and macros:CanSave(entry, body, pending, ready))
end
