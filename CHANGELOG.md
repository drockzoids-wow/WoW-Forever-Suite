# Forever Suite

## 1.0.48 — January 2, 2027

### New features

- In World Map, enable **Transport timers** and **Show all boats in town** to see one bar per route. Auberdine shows all three departures. Darnassus and Rut'theran Village share the boat to Auberdine.
- Enable **Remember tracker collapse** to keep All Objectives minimized across reloads and logins for each character. Click **+** to expand it. If needed, the tracker opens after combat.
- Enable **XP, honor and reputation bars** to see how much remains until the next level, standing or Honor cap. The XP bar includes rested XP. Wider Honor bars also show your PvP rank and title when available.
- Hover over an alt or guild member in **Contacts** to see their last recorded primary professions and available ranks. Enable **Show Contacts with Send Mail** to check while writing a letter.
- **Auto-thanks** in Chat now includes replies tailored to your class and the buff you received.

### Fixes and performance

- Missing Buffs keeps weapon imbues, coatings, shields and spell reminders in one row, including in combat. Key labels now follow the active branch of learned-spell macros such as Shaman weapon imbues and shields.
- Auto-thanks recognizes Mark of the Wild and Gift of the Wild by spell rank when the localized name is unavailable at login.
- Follow Windows audio device skips the startup restart when System Default is already selected. It waits for output notifications to settle before refreshing sound. Switching devices can still briefly pause the game.
- Automatic bag sorting waits a quarter second before cleanup and skips recently sorted bags when their contents and sorting preferences are unchanged.
- Item levels update in smaller batches during bag changes and merchant visits. Equipment updates skip unaffected slots. Combined bags avoid repeated layout checks, and the camping bar reuses current supply counts.
- Inventory updates and Auto Open spread work across frames after loading screens. Talent Builds and the automatic Training Planner window also spread initial setup across frames.

## 1.0.47 — January 1, 2027

- Modifier-click Disenchant cancels if the highlighted piece of gear was replaced, even by another copy of the same item, or if its identity cannot be verified.
- In Chat, enable Auto-thanks to whisper a thank-you and send a random emote to players outside your group who buff you. It works outside combat, at most once per player every ten minutes.
- Automatic Food uses XP food until Well Fed, then switches to mage food while the buff lasts. Automatic Drink prefers mage water. Manual selections take priority.
- What's New links open the relevant settings and highlight individual controls.
- Item levels combine repeated updates while bags are rearranged. Combined bags reuse the header layout while its geometry stays stable.
- Follow Windows audio device no longer restarts sound on every instance transition. Automatic device switching and Sync now remain available.
- After combat, the Suite updates changed borders and spreads item labels and skin updates across frames.
- The Deeprun Tram timer now appears throughout the zone and shows which side has the next tram at the nearer station. A tram already boarding takes priority.
- Mages can enable modifier-click Comprehend Scroll under Professions. It shares the Disenchant modifier and works independently.
- Item levels now discover buttons in batches. Talent Planner spreads its initial setup across frames, and transport timers combine rapid movement updates during combat.
- Training Planner reuses spell details and combines trainer updates. Some window updates now run across several frames after combat.
- Low bag space alert lists eligible stacks by total vendor value. Shift-left-click destroys the cheapest stack immediately without a Suite confirmation. Plain left-click does nothing.
- Reduced repeat scans after casts, coin pickups and merchant visits. Bag Space and Inventory share more checks. Buff reminders, supply lists and training updates reuse unchanged information.
- Fixed repeated loot closures discarding Auto Open's item list. Reduced duplicate work during combat, quest movement and window updates.
- Auto Open now shares more bag checks after looting and pauses during merchant visits. Reduced repeated work for item levels, supply macros, camping, buff reminders and talent displays.
- Reduced repeated checks during bank and bag updates, shortcut changes and minimap refreshes. Talent Builds waits until the talent tab is visible to create its controls.

## 1.0.46 — December 28, 2026

- **Contacts** now opens in a compact layout. Browse guild rosters across characters, scroll with the mouse wheel or scrollbar, and open the editor from Contacts or Send Mail.
- **Shift-click bulk purchases** lets you type a bundle count at eligible gold vendors. Check the total before confirming. This optional feature leaves saved restock targets unchanged.
- **Restock** can fill a shortage across multiple stacks in one batch. The Slow junk sale option is now called Buyback and sells up to 12 stacks per visit, marked stacks first. Instant gray sales remain permanent.
- **Deposit Reagents** moves eligible whole stacks of several materials together while respecting each reserve.
- **Mooncloth and Arcanite** have separate movable cooldown icons and repeat reminders under Characters & Inventory. Arcanite tracks the shared transmute cooldown.
- **Equipment set icon search** filters the picker by English gear names such as dagger, boots or shield. Enable it under `/wfs items`.
- **Transport timers** support custom ranges near boat docks and zeppelin towers. Use `/wfs dock` near a stop and `/wfs dock reset` to undo.
- **Random mount** shuffles usable mounts in rounds and avoids immediate repeats when possible.
- **Missing Buffs** recognizes shortcuts across ranks of the same spell, including Divine Spirit, and handles loading macro and spell names more reliably.
- Reduced repeated work during combat, looting, bank and merchant visits, and training. Bag Space still checks all eligible bags before picking up a suggested stack.

## 1.0.45 — December 26, 2026

- **Missing Buffs** checks whether party members have moved into range without repeatedly scanning the whole group. Reminders also update more efficiently when buffs expire, combat ends or you change action bar shortcuts.
- **Transport timers** now show the destination above a progress bar. Flights show distance and time remaining when available. Boat, zeppelin and tram timers distinguish arrivals from departures.
- **Profession Leveling** shows how many reagents you can use and how many more you need for each recipe in your open profession. Other guides label saved supplies as **Recorded**. Shopping totals still include recorded supplies on alts.
- Reduced repeated bag and bank scans after looting and moving items. Auto Open waits while supported merchant, bank, mail, trade and auction windows are open.
- Reduced background work during combat and when opening the World Map, updating damage meters or changing equipment.

## 1.0.44 — December 25, 2026

- **Transport timers** in World Map settings show estimated arrivals for boats, zeppelins and the Deeprun Tram, plus flight destinations and landing times. Drag the timer to move it. Shift-click when a ship or tram arrives to correct that route until reload.
- **Camping** adds a shortcut for a carried Cozy Sleeping Bag and optional Well-Rested warnings at 30, 15 and 5 minutes remaining and at expiry.
- **Action Bars** can upgrade supported buff buttons when you learn a higher rank. This changes the buttons themselves. Turning it off leaves upgraded ranks in place. Separate experimental options adjust supported buffs and heals for lower-level recipients outside combat. All three options start off.
- **Macro Builder** adds eight recipes for Druids, Paladins and Priests. Check the preview for updated friendly mouseover targeting and form changes across six classes.
- Buff reminders show cooldowns and keyboard shortcuts. Use **Test notification** in Camping to preview and move the sleeping bag warning.
- Reduced repeated bag scans and unnecessary updates. Improved watched reputation tracking and excluded messages with hidden-name markers from saved chat history.
- **Suite Settings → Support → Visit Project Page** selects the CurseForge address for copying.

## 1.0.43 — December 24, 2026

- **Macro Builder** adds 54 searchable recipes on English clients, six per class. Compare manual edits with the proposed update before replacing a shared General macro, even on another character.
- **Supply Checklist** and **Restock** share an Auto-buy switch for each manual target. Increasing an automatic target now asks for confirmation. Automatic purchases wait for junk sales and repairs.
- **Restock** divides free bag space among selected items, accounts for partial stacks and bundles, and reports remaining shortages when an item cannot fit.
- **Inventory** preserves recorded counts while equipped bags load. Low-space alerts and supply macros wait for reliable bag data. Profession shopping shows unknown stock while character information is unavailable.
- **Damage Meters** remember their dock through login and temporary window-size changes. Buff reminders keep their order as new reminders appear.
- Fixed personal settings carrying over to newly created profiles and missed empty inbox updates during combat. An error in one module no longer interrupts other pending updates.
- Refreshed the Suite header and minimap icon.

## 1.0.42 — December 24, 2026

- Personalize Home with favorites and summaries, adjust settings size and spacing, and arrange HUD previews together. Review enabled features inside the Suite. **What's New** highlights each update until you open it.
- **Leveling** can now stop at 60 while continuing on lower-level characters. Improved session history and corrected misleading gold changes on logout.
- **Talent Builds** has clearer previews, rank markers and leveling steps. Fixed a Lua error when staging a talent with a comparison active.
- **Contacts** detects your server type and asks for a character-specific choice when needed. Improved handling of incomplete character information.
- **Inventory** preserves spaces in multi-word searches and offers three tooltip detail settings. Keep Rules identifies the selected item across pages.
- **Professions** has clearer leveling steps and shopping previews. Hide stocked materials or right-click to locate supplies. Restock separates saved targets from current offers.
- Added optional target and focus crafting casts, minimap drawer pins and clearer trainer tooltips. Improved locked container detection and empty input handling.

## 1.0.41 — December 21, 2026

- In **Bags & Bank**, choose 8 to 20 slots per row independently for the bank and combined bag. The bank starts at 8 and the combined bag at 10. Saved banks follow your bank width. Separate bags keep their usual layout.
- Bag search now leaves search ownership and sort-button visibility to Blizzard. Blocked right-clicks after visiting a bank are still under investigation.

## 1.0.40 — December 19, 2026

- With **Automatically sell junk** enabled, Shift + middle-click a stack in your bags away from a vendor to mark it for one sale. A coin shows the mark. Repeat to undo. Instant mode sells grays permanently and marked stacks separately through normal Buyback.
- New characters get a one-time Contacts tip. If your alts are missing, open **/wfs contacts** to see regional counts and choose your server type.
- Updated endgame talent builds and added Destruction Pandemic PvE. Existing Destruction selections keep Demonic Sacrifice.
- Fixed a border refresh error that could interrupt other updates after raid combat.

## 1.0.39 — December 11, 2026

- Try **Automatically downrank buffs** in Action Bars. Supported Druid, Mage, Paladin and Priest spells choose a learned rank for a friendly mouseover or target outside combat. Keep your existing Blizzard buttons and keybinds without using a macro slot. Optional Auto rank macros are also available.
- See who needs a missing buff, a refresh or a higher rank. The tooltip names the next recipient. Party reminders recognize additional ranks of Prayer of Fortitude and Gift of the Wild.
- Hunters can change the food used by FS Pet Care from the pet frame. The picker follows the saved Suite macro and respects manual edits.
- Updated Suite fonts, controls and labels for readability. Smoothed action button corners and improved Training Planner row tooltips.
- Fixed a world map error when opening unexplored terrain for the first time during combat.

## 1.0.38 — December 10, 2026

- Drink, bandage, and weapon-coating macros refresh when you restock. Coating macros also follow weapon swaps, and automatic bandages choose the strongest usable bandage you carry.
- Macro Builder checks that its preview matches the saved General macro before showing it as current. Custom item macros stay tied to the chosen item.
- Class spell macros, cross-character item search, inventory counts in tooltips, bank snapshots, and coin-hover balances work without setup switches. The three equipment item-level displays default to on for new settings.
- Use **Outlines** on the world map to see undiscovered terrain borders, with a map rectangle where a terrain outline is unavailable.
- Remove saved targets directly from Restock, Supply Checklist, and Item Keep Rules using the row's trash button and confirmation.

## 1.0.37 — December 9, 2026

- Automatically replace existing enchants now skips the confirmation when you reapply an enchant from the Enchanting window.
- Choose Materials first or Current first in profession leveling guides. See rank requirements and training alerts, and pin eligible trainers, including Master Mycologist Shurome in Felwood.
- Refresh profession recipes and shopping estimates. Choose alternate routes for Engineering, Blacksmithing, Leatherworking, and Tailoring. Saved shopping plans keep their selected route.
- See Transmute and Mooncloth readiness, remaining cooldowns, and learned profession specializations in Characters. Enable optional on-screen and chat alerts when a recorded alt cooldown ends.
- Remember the objective tracker’s last collapse choice without automatically restoring it while investigating combat errors.

## 1.0.36 — December 8, 2026

- **Automatically replace existing enchants** now skips the Yes prompt when you reapply an enchant from the Enchanting window.

## 1.0.35 — December 4, 2026

- Missing Buffs centers active reminders beneath the title and keeps their placement when combat begins. Buffs that expire mid-fight appear in centered rows. Combat tooltips open closer to the icon and use columns for larger groups.
- Show action-bar shortcuts on missing buffs cast through single-spell macros. Applicable cooldown swipes also cover both weapon reminders, and their expiry numbers follow WoW’s countdown rounding.
- Remember talent comparisons separately for Primary and Secondary. Fix Priest and Hunter presets that failed to load or left build actions unavailable.
- Update Fury, Shadow, Subtlety, and Survival leveling builds and the Holy Paladin endgame build. Add Combat Venom and Survival Melee Weaving variants.
- Refresh crafting routes and their shopping lists. Mining adds an optional smelting list through 175 that credits intermediate bars. Update Camping blueprint sources and skill requirements.
- Class-color character names in account-wide money tooltips and improve the objective tracker skin’s alignment.

## 1.0.34 — November 28, 2026

- Honor follows the saved status-bar position at level 60. Automatically positioned bars stay aligned, and the Status Bar 2 outline matches the configured Suite size in Edit Mode.
- Restock reports confirmed purchases and remaining shortages. Offer rows explain limits from bundles, vendor stock or bag space.
- The Characters sort dropdown adds **Rested XP %**. The highest comparable percentage appears first, and offline estimates stay labeled.
- Refresh the Icy Veins endgame presets across all nine classes and add a Protection Warrior dungeon build. Update Balance Druid's leveling plan for the revised talent tree.

## 1.0.33 — November 27, 2026

- Try the optional tabbed settings layout from **Appearance → Preview tabbed layout**. It adds Home shortcuts and groups Restock, Shopping List, and Supply Checklist together. Return to the original layout from the header with your settings intact.
- Mail Deadlines scrolls as one list and keeps its position when you refresh. Inventory search results and saved bag and bank views keep their height on shorter pages.
- Profiles uses clear dropdowns for **Saved Profiles** and **Copy settings from**. Settings outlines remain visible, and profile switch and delete reviews scroll into view.
- Suite window launchers toggle their windows on a second click. The Auction House **Shopping list** button is fully visible.
- Clickable Missing Buffs spell reminders show the global cooldown swipe. The expiry number stays separate. Combat reminders reuse their displays, and the shaman imbue picker stays open when its reminder moves.
- Bank recording waits for the first personal bank tab before saving a snapshot.

## 1.0.32 — November 26, 2026

- Missing Buffs shares one position in and out of combat. Missing spells can show their existing action-bar shortcut, and combat expiry warnings show a countdown.
- Right-click a missing shaman weapon imbue to choose Rockbiter, Flametongue, or another learned imbue. The choice survives reloads and rank upgrades. Weapon buff reminders pause while a fishing pole is equipped.
- Profiles puts the character picker and new profile name together. Scroll to page through character choices, create a copy, and switch to it when ready.
- At level 60, optionally show Honor in a Suite progress bar alongside watched reputation.
- Optional custom nameplates keep Blizzard colors and outlined names while adding a left-side level, health and mana values, and debuff controls. Restricted regions retain their native anchors.
- Live-bank controls wait for Blizzard to grant a new character’s first bank tab.

## 1.0.31 — November 26, 2026

- Victory Rush shows during a confirmed Victorious window in combat and clears when used. A fresh proc can show its countdown and cooldown swipe together. Fix a stray line left by the combat display.
- Overpower, Revenge, Riposte, Mongoose Bite, and Counterattack show for confirmed openings and clear when used. Revenge reminders appear only in Defensive Stance.
- Show Shadow Bolt for Nightfall when Shadow Trance or a native proc alert confirms the opening.
- Darken the cooldown swipe so it is easier to read alongside the proc countdown.

## 1.0.30 — November 26, 2026

- Hide macro names on native action bars from **Action Bars** or **Macro Builder**. Both controls share one setting. Hotkeys, counts, and cooldowns stay visible.
- The Quest Item Button now offers **Umi’s Mechanical Yeti** near Sprinkle, Legacki, and Quixxil, and the **Book of Aquor** near the summoning circle in Tanaris.
- Buff reminders and combat proc icons distinguish the spell’s cooldown swipe from the remaining buff or proc countdown. Warrior reminders show confirmed Overpower openings across stances where the client exposes them, and Victory Rush can display the Victorious countdown in or out of combat.
- Standalone previews temporarily hide Settings and return you to the same page when the preview ends. Castbar previews keep Settings open for adjustments.
- The watched reputation bar updates its color after a standing change without a UI reload.

## 1.0.29 — November 23, 2026

- The backpack and bank character pickers now switch their own windows independently. Saved bags open in the backpack’s place and keep the last in-world contents through logout. Log into an alt once to refresh an older blank bag record.
- Saved bag and bank pickers list eligible characters with missing snapshots as **Not recorded**. They share the blank-realm fallback with account gold and Contacts. The saved bank also draws above the player cast bar.
- Open Contacts away from a mailbox to see recorded alts. Mail Deadlines distinguishes an unvisited mailbox from a checked inbox with zero mail, and login reminders count only recorded deadlines.
- Keep cross-character item totals working when two characters share a name and one has no recorded realm. Settings profile sources retain their saved character labels.

## 1.0.28 — November 22, 2026

- Characters shows a level percentage beside confirmed and estimated rested XP. One full level is 100%, and any XP beyond it uses the next level’s XP requirement.

## 1.0.27 — November 22, 2026

- Characters now shows each alt’s last confirmed rested XP. Enable **Record character dashboard** and log into each character to start recording.
- Offline rested XP estimates account for whether the character logged out in a rested area and their **Well Rested** Legacy rank. If the rank or logout data is unavailable, the roster shows the last confirmed amount.

## 1.0.26 — November 21, 2026

- When WoW leaves the server type blank, Mailbox Contacts prompts for it at login and saves the choice per character. You can also choose it under **Contacts → Preferences**. Updating in place keeps existing saved contacts.
- Every Inventory result can copy a Wowhead Forever link. Use the **×** inside Inventory search to clear the text while keeping your filters.

## 1.0.25 — November 21, 2026

- Profession recipe waypoints now show a smooth gold navigation arrow, a recipe action such as **Learn Imperial Plate Belt**, distance, and an estimated arrival time. It stays visible after closing the profession window and disappears when the map pin is cleared or replaced, or when you arrive.
- Quick loot honors the configured Auto Loot modifier, so holding Shift with WoW Auto Loot enabled leaves the loot available for manual pickup.
- The nearby quest-item button offers the matching carried jar when targeting a Cursed Ooze or Tainted Ooze for **A Little Slime Goes a Long Way**.
- Settings help text wraps clear of switches and controls, including **Select current leveling recipe** in Professions.

## 1.0.24 — November 20, 2026

- Restore saved Mail Contacts, alts, and guild members when WoW returns blank realm labels. Contacts still follow the signed-in character’s region and server type.
- Save and reopen personal bank snapshots when realm labels are missing. Restore equipped bag icons in saved bank views.
- Show recorded account balances when hovering over player coins in the backpack or personal bank.
- Refresh eight crafting routes and their shopping estimates. Update Lockpicking and Camping blueprint sources, and add the combined Fishing and Cooking guide link.

## 1.0.23 — November 18, 2026

- Restock docks beside the vendor window, on the right when there is room. Use **Show Restock** or **Hide Restock** beside the vendor tabs.
- Restock shows the exact shortage in **Need** and the purchasable quantity in **Buy**. Short bundle notes stay in the Item column. Purchases still respect the saved target.
- Inventory searches all recorded bags and banks in the current region. Saved categories keep their query and item filters. Shared bank contents count once.
- Give Inventory filter buttons more vertical room and keep the settings border visible beside the sidebar.
- Fix shared dropdowns opening behind Suite windows, including the group picker in Send Mail Contacts.

## 1.0.22 — November 18, 2026

- Drag independent Suite windows by their titles. Custom placement stays in effect when you reopen them during the session.
- See class-colored names, short server labels, mail counts and each character's last mailbox check in a compact Mail Deadlines window.
- Select an alt or guild member in Send Mail to fill a blank subject. Suite updates its own defaults as you switch recipients and preserves subjects you enter.

## 1.0.21 — November 17, 2026

- Add merchant restocking for saved carried targets. Drag items from a vendor or your bags, edit quantities in the Saved list, and confirm shortages at vendors or opt into Automatic Purchase per item.
- Add shared item keep rules and per-character carried reserves for Suite junk sales, trash suggestions and reagent deposits. Wait for each bank transfer to settle and prevent duplicate restock requests across merchant visits.
- Add profession shopping plans, recipe routes and intermediate recipe navigation. Show material usage in optional tooltips and distinguish carried stock from recorded bags and banks.
- Add inventory filters and saved categories, character-owned native window layouts, and an enabled-features and addon-overlap review.
- Add all-spec leveling and endgame talent presets. Keep quest choices accessible when opening vendor shops.
- Remove Suite gear scores, upgrade suggestions and stat-weight settings. Item levels and native equipment comparisons remain available.

## 1.0.20 — November 16, 2026

- Preserve the last recorded in-world gold balance at logout in both account money and the character dashboard. Cancel pending captures so client teardown cannot overwrite balances with zero; genuine zero balances still record normally. Previously overwritten balances require a fresh login with recording enabled.
- Hide incoming missing-buff reminders when their teammate provider is outside native group proximity. Recheck as providers approach or leave, including beyond visibility, and reject stale requests. This proximity check does not establish each teammate spell's exact range.
- Collect EasyFishing's minimap button in the optional drawer while preserving its original actions, tooltip and restored position/dragging when disabled.
- Offline checks pass; native persistence, rendering, range/input and taint confirmation remain pending. The existing bag-use taint investigation remains open.

## 1.0.19 — November 15, 2026

- Hide missing and expiring group-buff reminders for recipients outside the selected spell's range, both outside combat and in combat. Recheck as members move, exclude distant names from tooltips, and reject stale outside-combat clicks. Preserve self reminders and safely handle unknown range.
- Prepare known distant group members before combat so reminders can return as they approach. Suppress combat contributions from dead, disconnected, invisible or unassistable members and restore them when eligible again.
- Unify ordinary Suite buttons, checkboxes and selectors with slate surfaces, consistent labels, theme borders and clear interaction feedback. Add opaque scrolling selector lists with selection markers, Escape/click-away dismissal and lifecycle cleanup. Fix stale macro item-picker selections.
- Improve the profession companion with a direct profession dropdown, matching controls and a drawn close cross. Hide entire completed steps when requested. Automatic recipe selection now runs only while the companion is visible and showing the native profession; closing or browsing another guide preserves manual choices.
- Separate each profession material's current-section requirement and shortage from its all-remaining totals. Allocate saved stock once in guide order, fix repeated-material fallback rows and keep alternative recipes independent. Audit all eight modeled professions across 2,416 skill states.
- Offline checks pass; native rendering, combat/range behavior and taint confirmation remain pending. The existing bag-use taint investigation remains open.

## 1.0.18 — November 14, 2026

- Restore the nearby quest-item action after dragging, including the first deliberate click before queued work finishes. Keep drag releases inactive and defer interrupted-drag cleanup through combat.
- Update the retained quest item's cooldown display during combat without changing its secure action, selection, position or visibility.
- Prune auto-open attempt records for containers no longer carried after complete readable bag scans. Preserve retry suppression for moved, locked and rejected stacks and retain records while inventory data is incomplete.
- Add black outlines to native target/focus level numbers when Level difficulty colors is enabled; preserve native colors and restore owned font flags when disabled.

- Keep nearby quest-item icons visible through target changes, combat and quest completion. Continue hiding when the quest leaves the log, its item is no longer carried or the player leaves its quest area; protected changes reconcile after combat. Allow mouse/keybinding use of the prepared item in combat, subject to native item restrictions; selection changes wait until combat ends.

- Add optional update notifications under Suite Settings → Support. Exchange installed stable versions with nearby Suite users through invisible addon YELL messages, plus guild and party/raid/instance groups. Show one local chat warning per login/reload when a newer version is detected, directing the user to CurseForge.
- Keep networking event-driven, coalesced and throttled, with cancellation on disable/logout and transmission deferred during combat. This does not query CurseForge or provide realm-wide delivery. The setting starts off; native delivery/range and combat/taint tests remain pending.

## 1.0.17 — November 14, 2026

- Add a clickable coordinate bar matching minimap stats. Choose a chat destination to share the captured location immediately, with a native map pin where available. Preserve native coordinate settings and restore native rendering when disabled.
- Add a Recent menu with the five latest coordinate Tell recipients. Tell opens blank; selecting a saved full name fills the field without sending. History persists independently of settings profiles.
- Add Random mount / dismount under Keybindings → Forever Suite, unassigned by default. Remove Random Mount from Macro Builder while preserving existing native macros and their ownership safeguards.
- Discover profession-only tracking abilities such as Find Minerals from native profession spellbook ranges, including sparse profession rosters. Tracking reminders remain manual and outside combat only.
- Make talent comparison badges more compact, with centered text and consistent silver borders.
- Fix coordinate sharing to require confirmed waypoint placement before attaching a link; rejected placement falls back to text. Reuse one legacy mount status record to prevent accumulation on repeated use.
- Offline review passes; native appearance, input, chat delivery, mount permissions and combat/taint checks remain pending. The existing bag-use taint investigation remains open.

## 1.0.16 — November 14, 2026

- Add learned tracking spells such as Find Minerals, Find Herbs and Find Treasure to the optional Missing Buffs bar. Use native tracking state, offer individual Track choices under Self upkeep, and show these reminders only outside combat. Casting remains manual.
- Color missing-rank talent badges green for the next reference talent and red for other planned talents. Passive comparisons use the earliest unfilled point in the reference order; learning and purchase checks remain unchanged.
- Remove obsolete Contacts category and deletion helpers and their unused confirmation state. Exercise the current confirmation and shared deletion path in regression checks.
- Offline checks pass: 92 Lua 5.1 files, matching TOCs, 46,381 behavior assertions and all 11 gear-baseline tests. Native appearance, input and combat/taint smoke tests remain pending. The existing bag-use taint investigation remains open.

## 1.0.15 — November 13, 2026

- Expand food and drink macro detection with 345 reviewed direct-use candidates, including Forever consumables, edible raw fish and quest food. Recognize decimal restoration, restorative Well Fed drinks, heals-damage wording and direct health/mana percentages. Preserve native usability checks, explicit choices, XP-food priority and macro ownership safeguards; exclude deployable feasts and equipped gear from recovery macros.
- Improve bank snapshot recovery when container or item data loads late. Request missing item records together, retry briefly without permanent polling, and keep the last complete snapshot until new data is ready. Recognize unequipped purchased bank bags and add /wfs bankstatus diagnostics.
- Give profession guides separate, independently collapsible Required materials and Leveling steps sections. Save observed profession skill levels per character and use each guide's own last recorded skill when browsing other professions.
- Add optional Account money on bag hover under Bags & bank. Show character balances and a recorded total over native bag coins, separated by region and server type. Other characters' balances require a login with recording enabled; this feature starts off.
- Add a soft hover glow to the existing modifier-click Disenchant shortcut while preserving its eligibility and secure visibility rules.
- Offline checks pass. The user confirmed recovery from an FS Food ownership pause through one explicit Update; subsequent automatic refresh, native appearance/input and combat/taint checks remain pending. The existing bag-use taint investigation remains open.

## 1.0.14 — November 12, 2026

- Add an optional persistent full-build talent comparison. Remember the selected leveling or personal build per character and show its markers when native Talents opens, including with Builds closed. Leveling references use the full level-60 plan; native point spending stays manual.

- Simplify settings into scrollable pages with inline sections, direct choice menus and easier buff tracking. Preserve saved preferences, advanced weight drafts and search access.
- Unify Contacts, Groups and Preferences in one compact workspace. Add shared custom groups and parent unions, staged membership editing, scoped recipient selection and readable multiline notes. Contact clicks fill To when Send Mail is open; sending remains manual.
- Show learning-source hints for untrained profession-guide recipes, including trainer, vendor, manual and quest sources. Click a supported source to set a waypoint; warnings refresh after learning. Recipe teaching and coordinates remain reference guidance.
- Apply castbar sizing automatically when adjusting dimensions, with Reset to restore native size. Match Player, Target or Focus sizes through a dropdown; linked bars follow source edits. Moving a slider or typing a dimension switches the edited bar back to Manual immediately.
- Keep combat buff reminders active through harmless roster/connection notifications while suspending changed or unreadable prepared identities. Use native creature difficulty colors for tooltip levels.
- Fix buff pagination counts after filter changes and protect preselected new-contact group memberships as unsaved drafts.
- Offline validation passes; native layout, input, recipe/waypoint permissions and combat/taint smoke tests remain pending. The existing bag-use taint investigation remains open.

## 1.0.13 — November 11, 2026

- Add optional attached profession leveling guides with original summaries and links to the WoW-Professions Forever guides, faction-specific directions and collapsible skill ranges.
- Show estimated remaining recipe materials with recorded cross-character Have/Need counts and native item tooltips. Hide completed and sufficiently stocked materials by default; estimates follow primary example routes and retain incomplete-route caveats.
- Click guide recipe names to select them in the native profession window. Current-step selection starts on and is adopted once for existing settings/profiles; later Off choices persist. Follow recipe boundaries and wait for manually started crafting batches to stop. Crafting stays manual.
- Synchronize saved-bank search with live bag/bank search while retaining native filtering. Add an independent, default-off Deposit Reagents button at the personal bank; transfers require a click and stop on combat or bank/context changes.
- Replace sliced buff-icon borders with flat themed edges to address reported corner specks.
- Offline checks pass. Native recipe selection, crafting-batch behavior, deposit transfers, rendering and taint smoke tests remain pending; this release does not claim to resolve the existing bag-use taint investigation.

## 1.0.12 — November 11, 2026

- Expand automatic reputation tracking to primary-faction outdoor regions, including Riverglades, Zephras Isle, Mount Hyjal and neutral reputation zones. Local hubs such as Powderfuse Port and Shadowgale Forest take priority.
- Follow native reputation changes for factions under Other, even with their reputation headers collapsed. Preserve instance tracking and defer switches during combat.
- Add None, 10% and 5% progress-bar line choices under Other bars. Five-percent spacing gives twenty bubbles; existing enabled settings retain ten-percent spacing.
- Recognize shared health-and-mana restoration wording, such as Tessa's Tonic, when choosing combat potions for FS Food and FS Drink.
- Show Battle Shout and Commanding Shout upkeep reminders only during combat, preserving learned ranks, reminder scopes and hidden-family choices.
- The user confirmed reputation switching and progress-bar appearance in game. Other detailed native checks remain documented separately; the recurring native bag-use taint investigation remains open.

## 1.0.11 — November 10, 2026

- Add Warrior Charge / Intercept, Stance interrupt and Overpower macros, with stance and equipment requirements explained in their previews.
- Refresh existing FS Food macros automatically after inventory changes and level-ups, including when settings and bags are closed. Preserve combat, native-editor and manual-edit safeguards.
- Recognize edible cooking reagents such as Raw Spotted Yellowtail when their use spell and English tooltip confirm restorative seated eating. Include qualifying items in food choices without broadening drink choices.
- The user confirmed Yellowtail is selected automatically after reload. Warrior execution, restocking, actual running build/Interface and combat/taint checks remain pending.

## 1.0.10 — November 10, 2026

- Add optional tooltip level difficulty colors using the native relative-difficulty palette. Preserve surrounding text and restore owned text when disabled; the user confirmed colors change in game.
- Remove Detect Invisibility and Unending Breath from built-in missing-buff reminders; explicit custom reminders remain independent.

- Share complete talent plans with build names, exact per-point order and notes. Keep existing WFS1 codes working with a generated legal order and empty notes.
- Review a pasted talent plan before explicitly importing it as a separate draft. Validate class/tree revision, ranks, prerequisite order and limits; cancel stale/combat reviews without changing existing builds or spending native talent points.

- Preserve complete inventory counts when backpack capacity is temporarily unavailable; keep Supply Checklist quantities unknown until a complete carried scan is possible.

- Add item drops and click-to-place input to Supply Checklist's item field while preserving the chosen quantity and explicit Save target action. Keep ID/link input and reject invalid/restricted/non-item or combat cursor input.
- Add native item tooltips to checklist rows, including page/metadata refresh and ownership-safe cleanup on leaving, hiding or combat. Keep row clicks, wheel paging and optional carried tracking independent.

- Add Suite Settings → Support and `/wfs support` / `/wfs diagnostics` for a copyable capability snapshot. Expand `/wfs status` with unavailable/paused/unknown reasons. Capture combat context without opening a window, then copy the exact snapshot afterward or Refresh for current state.
- Report allowlisted switches, build/Interface/locale, known deferred work, function-level requirements, selected-profile school-parser limits, meter availability and audio permission flags. Omit private records, custom names/weights and raw native errors. No scans, retries, uploads or automatic feature changes are performed.

- Add 29 manual class spec/role choices and expand gear weights to 46 stats, including hit/crit/haste, expertise, defenses, penetration, school bonuses and resistances. Preserve existing custom coefficients, names, active choice and comparison preferences, including unchanged high-precision values when editing.
- Share guarded native stat/alias and English static school-tooltip reading between markers and explanations. Keep old custom spell-field arithmetic, provide nonoverlapping effective spell/healing totals for new spec starters, and keep new editor controls scrollable.

- Show stat/weapon upgrade hints as rounded weighted-score percentages: whole percentages from 1% upward, one decimal below 1%, and a less-than-0.1% label for tiny gains. Keep labeled points when a percentage has no positive baseline, and clarify that the percentage is not a damage/healing prediction.
- Combine Supply Checklist bag/item-data event bursts into one refresh, ignore unrelated metadata and avoid duplicate scans when opening. Cancel pending work on combat, closing, disabling or an explicit refresh.
- Add Refresh times and a calculation timestamp to Mail Deadlines. Recalculate saved countdowns without changing the original mailbox check time.
- Offline checks pass; native appearance, input and taint checks remain pending.

## 1.0.9 — November 9, 2026

- Add Random mount to the Macros page. Create FS Random Mount once, then press it to choose from collected mounts usable at your location; newly acquired mounts enter automatically and the icon follows the chosen mount. Random choices may repeat, and riding requirements still apply.
- Press the same macro while mounted to dismount instead. Keep the last selected icon and preserve the existing combat, native-editor and macro-ownership safeguards.
- Add Discard beside unfinished item-macro rows and Discard draft in their details. Remove a draft without creating or changing a game macro; created choices retain the existing remove-from-Suite action that keeps their game macro.
- Validate Lua 5.1 syntax, matching TOCs and behavior with API substitutes. Native summoning, dismounting, icon rendering, draft-button input and taint checks remain pending.

## 1.0.8 — November 8, 2026

- Recover older contacts with no assigned server type through Contact book's Recover unassigned contacts view. Select a name and Save to assign it to the current server type while preserving notes and categories.
- Keep player-created contacts in account-wide SavedVariables independently of mail-feature switches, guild membership, settings profiles and filtered views. Preserve the original book during legacy migration or unfamiliar-format recovery. WoW writes SavedVariables on reload or orderly logout; a crash can lose changes made since its last save.
- Add Alts, Guild and Other tabs beside Send Mail and to Contact book, with All in the book. Include available offline guild members, prioritize known account alts, retain custom categories/notes and save guild members as ordinary contacts.
- Color names by known class across all mail groups and retain observed guild classes on saved contacts after guild departure and reload. Contacts without known class data retain normal text.
- Add mouse-wheel paging across Suite lists, including rows, child buttons, list gaps and paging controls. Preserve normal settings/text scrolling and existing slider behavior. Include saved bag/bank pages and standalone tools.
- Prefer food with a disclosed positive kill-experience bonus in automatic FS Food selection. Explicit carried food choices retain priority; existing combat, editor, item-data and macro-ownership safeguards remain.
- Offline checks cover persistence, recovery, guild classes and wheel routing; actual in-game wheel capture and detailed color/taint retests remain pending. The reported game crash has not been diagnosed.

## 1.0.7 — November 8, 2026

- Keep bag selectors hidden during gamepad label refreshes and preserve independently enabled saved bags when bank snapshots are disabled or unrelated settings change.
- Recheck the created food macro when native bags open, even with background updates off; coalesce opening bursts and preserve combat, editor, item-data and manual-edit safeguards.
- Show concise server types such as PvE in inventory character dropdowns and match Contact Book's region/server-type isolation for bag and bank selections.
- Add a tiny refresh-icon button beside each inventory character dropdown to return to the current character.
- Add character dropdowns to bank and backpack/combined bags for saved inventory slots. Keep shortened combined search on the right and stack individual backpack search above its selector; show recording time and view-only status.
- Keep available ability proc popups visible with the native low-resource icon tint when rage, mana or energy is insufficient; restore brightness when resources recover.
- Strengthen the Shift bypass for innkeeper, vendor and quest conversations: check physical Shift independently of bindings and latch presses between dialogue events and queued advancement.
- Keep input fonts and anchors stable while typing; apply pending changes after focus loss or hide and honor combat deferral. Initialize chat appearance even when native inactive input stays shown, hide unpainted backdrops and avoid resetting matching fonts or anchors.

## 1.0.6 — November 7, 2026

- Use the native macro-with-tooltip predicate for action-bar use detection; a resolved legacy item action must not prevent a supply check. Add one coalesced check of created item-use macros at login/reload, independent of background updates. Finish incomplete stock checks on bounded bag-completion events; retain no idle refresh.
- User confirms the automatic food fix works in game. Other detailed native checks remain qualified separately.
- Check created item-use macros once after native macro/action use, independently of background class-spell updates. Keep carried choices, fall back when depleted, clear unavailable custom-item actions and retain saved preferences for restocking. No idle supply polling; combat/editor writes defer and incomplete data preserves existing text.
- Render short keybind labels in Suite-owned overlays, preserving Blizzard's HotKey text. The reported action-bar visibility block still needs a focused native retest.
- Scope mail contacts automatically to the current region/server type, add an existing-category chooser, and recover recorded contacts with CAMWOW realm labels while preserving metadata and removal decisions.
- Open Suite companion tools beside their launcher with scale-aware screen clamping; retain dragged Chat Copy placement on Refresh and keep inventory browsers visible when opening saved banks.
- Refresh the pinned Forever training data: correct Paladin Righteous Fury level/cost and Retribution Aura cost, correct three Shaman prices, and include level-50 Lava Burst rank 3 with its talent/rank requirements. Recorded trainer prices remain independent.
- Remove unused settings/planner bookkeeping and review all shipped modules against pinned build-70862 Blizzard UI/API source. Offline checks do not establish native compatibility or taint safety.

## 1.0.5 — November 6, 2026

- Add a per-character Training Planner wishlist with Pin/Unpin controls, search and pagination. Estimate outstanding costs using base or recorded prices, excluding trained ranks and disclosing unknown prices. Widen Unpin buttons to prevent truncation.
- Add an optional Supply Checklist with up to 32 per-character item targets, carried-stock shortages, editable quantities and confirmed removal. Tracking starts off; unavailable bag data remains unknown and bank stock is excluded.
- Add optional mailbox deadline recording, regional saved-record review, character-dashboard summaries and one login reminder for nearby/passed recorded deadlines. Show partial inbox coverage and checked times; a passed observation never claims confirmed mail loss.
- Add What's New under Suite Settings, with links to recent features and their settings.
- Add a standalone contact book with full-name/ruleset editing, categories, notes, search, filters and paging, available away from a mailbox and independently of mailbox integrations.
- Expand every class's macro library with leveling and PvP utilities, plus the requested Druid Prowl recipe. Keep explicit creation/update, localized spell lookup where applicable, ownership protection and combat deferral.
- Restore ordinary bandage targeting/self-cast behavior in FS Bandage while retaining automatic supply updates at the existing managed macro index.
- Add default-off chat shortcuts for Blizzard key bindings, Edit Mode, macros, calendar, settings, AddOns and reload. Preserve existing alias owners and provide namespaced alternatives outside combat.
- Add default-off automatic own-item/trade enchant replacement confirmation for enchanters, independent of modifier Disenchant. Other confirmations and final trade acceptance remain manual.
- Widen damage-meter session selectors so the Overall initial fits beside the dropdown arrow; user confirms the fix in game.
- Validate 80 Lua files as Lua 5.1, identical TOCs and 30,536 behavior assertions with API substitutes. Relevant native checks remain documented separately. The previously reported world-map and quest-tracker combat taint issues remain open for monitoring; the user reports no recent recurrence and defers further investigation. No taint fix is claimed in this release.

## 1.0.4 — November 6, 2026

- Replace expanding workspace navigation with fixed sidebar sections and category directories. Add focused views for bags, item levels/upgrades, action bars and buff reminders, with search links into nested settings.
- Add an optional talent build planner beside the native talent window: saved class builds, draft editing, point order, undo/redo, notes, import/export and guidance through manual native learning.
- Add nine built-in leveling starter references with level browsing, talent comparisons and editable personal copies.
- Make talent icons reflect draft spending and orange outlines reflect available next ranks. Enforce per-tree row requirements independently of learned native talents, including zero-spending condition handling.
- Show the no-bonus point-based level reference below the actual earned-point budget. Add an undoable Reset draft button beside Limit to current level. User accepts the current talent workflow for production.
- Add optional per-character quest-tracker collapse persistence.
- Add campfire hiding for normal buff reminders, retain rested-area hiding and keep enabled combat reminders independent of those filters. Move buff positioning into the settings preview and remove its movement-lock control.
- Exclude armor kits from weapon-coating choices/reminders and remove Shaman totems from the built-in buff reminder catalog.
- Prefer word-prefix matches in weapon trainer search, so Bows wins over Crossbows when searching for bow.

## 1.0.3 — Release candidate (November 5, 2026)

- Center and scale spell labels, progress markers, cast-edge effects and clipping masks with custom castbar height. Restore native geometry when custom sizing is disabled or Edit Mode opens.
- Replace direct chat selection with a Suite copy window using ordinary Ctrl+C. Preserve native message/class/item colors, add a bottom-right Refresh button and match Suite styling. Paper opens its own chat tab; /wfs copychat uses the selected tab. Unavailable/hidden-name text is omitted; closing/combat clears the snapshot. Remove the retired selection, copytest and probe paths.
- Add optional combat ability proc popups with animated borders, saved placement, a 24–128 px size control and an outside-combat preview. Live popups always pass mouse input through. Native Overpower consistency and other-class coverage remain under test.
- Add an optional equipment-manager control to ignore/include non-weapon slots for an existing selected set. Save remains manual; weapons and ammo stay unchanged.
- Add Class spell search and Weapons trainer search to the Training Planner, with compact controls, centered labels and a borderless clear button. Class matches retain their original page references.
- Add consistent theme-colored hover/press feedback and shared close, clear and recipient-removal controls throughout Suite windows.
- Allow settings to move beyond screen edges; right-click the minimap launcher to center and open settings again.
- Establish combat buff title-mask anchors before native descendants become forbidden, fixing the reported dungeon anchor-error path in substitute tests. Native dungeon verification remains pending.
- Combine recipients of the same missing buff in one icon/tooltip. Keep a floating title and icon-only reminders, shared size/scale controls and normal/combat previews; locked title space passes clicks through.
- Center combat weapon reminders on their own row beneath native aura reminders. Unavailable coatings no longer reserve empty combat space. Native aura slots remain reserved when healthy; full visible-icon compaction is not implemented.
- Restore enabled damage-meter windows on world entry after reload.
- Include armor in built-in gear comparisons, preserving custom weights and preferred-armor colors.
- Preserve multiple-service gossip menus and the Training Planner's saved All levels / By level choice.
- Include health-restoring buff food in automatic FS Food selection and normalize tooltip colors/wrapping during recovery-item classification, preserving mage and seasonal priority.
- Remove the superseded session-only Battle Shout prototype and its slash command, empty buff-caption widgets, duplicate inventory hover artwork and a redundant damage-detail close callback.
- Remove the resolved temporary castbar artwork report and an unused proc-size cache.
- Align Core and both TOCs at 1.0.3, avoiding existing local release tags. Offline checks and packaging do not establish in-game compatibility or taint safety.

## 1.0.1

- Collect the ForeverWoW.gg BiS minimap button even though its icon texture is private.
- Make Square minimap expand the shorter side to match the longer side, retaining Edit Mode scale and position. Disabling restores the latest native dimensions; combat defers resizing. No new map icons or controls.

## 1.0.0 — Initial release (planned November 4, 2026)

- Remove unused runtime fields and callback arguments; simplify buff-border creation and test visible buff/chat behavior directly.
- Establish the accepted 0.2.104 feature set as the planned Forever launch release.
- Include the modular Suite settings, profiles and setup guide; inventory and gear tools; window, minimap, chat and combat tools; vendor helpers; readable journey journal; and built-in class/weapon training planner.
- Preserve existing preferences, session history and optional feature defaults.
- Prefer seasonal food/water after mage supplies, including Hallow's End candy for health and mana.
- Show blocked or failed macro updates in red and confirmed saves in teal.
- Let explicit Update apply the preview to previously owned, manually edited macros; preserve background and food-picker edit protection.
- Keep macro Create/Update and automatic-update buttons above the copyable preview input layer.
- Feed pets using the chosen food's exact localized name, with separate combat/dead/absent guards for item targeting.
- Apply deliberate pet-food changes to existing owned macros even when automatic updates are off; retain reagent-bag ingredient support.
- Add an optional combat start/end indicator with persistent display, saved movement, click-through lock, preview and reset.


## 0.2.104

- Hide gear-upgrade plus markers on equipped item buttons while preserving item-level labels.
- Keep separate bag copies eligible for second-slot upgrades and reset the equipped flag when buttons are reused.

## 0.2.103

- Reconcile the readable journey journal and default level 1–60 training catalog into the canonical P: repository.
- Add labeled journal cards and Loot/Reputation/Levels/History views while preserving prior session totals.
- Include base training costs/prerequisites from first login; preserve recorded prices and complete weapon-master references.
- Bring earlier layout/unused-code fixes into canonical source and dispatch combat reminders once after preview cleanup.
- Preserve newer vendor, chat, profile and setup changes; no deployment or junction change.

## 0.2.102

- Add optional green highlights and checkmarks for already-known vendor recipes and collected items, including pets when readable ownership is available.
- Refresh highlights when paging, switching Buyback, learning spells/recipes or updating the pet journal; keep native purchases, prices, quality colors and tooltips intact.
- Add the default-off setting under Vendor > Known Items and as an optional setup-guide choice.

## 0.2.101

- Add per-character leveling session history with Current, Previous and Overall recaps, dates, observed level endpoints, XP, net gold and rates. Reload continues Current; completed sessions remain available with tracking off.
- Expand the five-step setup guide with scrollable choices and show its first-use welcome after entering the world, preserving previous completion and profile behavior.
- Show green upgrade markers for preferred armor and yellow for other usable armor improvements, with matching tooltip explanations.
- Keep the quest tracker's owned background below native text, controls and timers during parent restacking.
- Reconcile these updates into the official P: checkout, preserving newer chat styling, vendor conversations, profiles and removal of standalone quest guidance.

## 0.2.100

- Brighten the channel-colored typing-box border for visibility while preserving the dark fill, alignment and visible gap.

## 0.2.99

- Match the typing-box border to the active chat channel color, including Say, Guild and whispers.
- Soften its border to the chat panel's opacity while preserving the dark input fill and visible gap.

## 0.2.98

- Darken the chat typing box for readability while preserving its visible gap and alignment below chat.
- Keep message/tab transparency adjustable and native typing behavior intact.

## 0.2.97

- Remove the standalone quest map pins, nameplate marks, location learning, bundled catalog and local updater at the user's request.
- Remove their settings page, search entries and command aliases; discard retired saved fields on reload.
- Keep the existing quest automation, tracker style, nearby quest-item button and vendor auto-talk.

## 0.2.96

- Show Suite quest pins only on individual zone maps; remove continent/world projection.
- Clear old pins immediately when changing maps, and skip quest scans on unsupported map scopes.
- Preserve zone coordinates, completion filtering, hidden quests and native map providers.

## 0.2.95

- Add standalone map markers for cataloged uncompleted quests, native active objectives and optional learned quest-giver locations.
- Add optional yellow quest-mob markers to the left of nameplates using public native quest relevance.
- Add per-quest map hiding, restore-hidden and clear-learned controls under Everyday → Quest Locations.
- Include a compact Classic reference catalog and local data update tools; neither Questie nor QuestieDB is required.

## 0.2.94

- Add an independent Vendor option to open a shop without the extra dialogue click, including menus with quests or other services.
- Hold Shift when talking to keep the menu open; multiple shops and confirmation prompts stay manual.
- Save shop-opening choices with the active settings profile.

## 0.2.93

- Add Interface → Appearance: default teal, your current class color, or a custom color wheel.
- Apply the choice across Suite-styled borders, including skins, minimap, chat, Training Planner and profile controls.
- Preserve hover feedback and transparency; preview custom colors live and restore the previous choice on Cancel.
- Save colors with your active settings profile and defer combat recoloring until combat ends.

## 0.2.92

- Add native ability icons to Class training, including saved and future-level offerings.
- Use gold ability names, teal level headings/numbers, green availability and amber requirements/confirmation text.
- Save validated trainer icons and resolve older entries by native name where possible; retain placeholders when data is unavailable.

## 0.2.91

- Apply the compact, color-coded trainer/city header to every weapon page, including saved visits and all Alliance/Horde masters.
- Show the full district/building for known masters; keep recorded locations as a fallback for other trainers.
- Identify historical weapon costs as Saved total in the footer while preserving the common window size and controls.

## 0.2.90

- Keep Training Planner at the same size across Class, weapon references and recorded visits.
- Keep totals and footer buttons in fixed positions while preserving the compact weapon reference header.

## 0.2.89

- Compact weapon reference headers into a teal trainer name and gold city, with the district/building in a muted line below.
- Remove the separate Reference/faction/trainer row and the header's base-price explanation; show the city only once.
- Move the list and footer up and shorten reference windows by 36 units; preserve full detail for saved and current trainer visits.

## 0.2.88

- Add native weapon proficiency icons beside names in Training Planner reference lists and recorded weapon-trainer visits.
- Separate weapon names from muted requirement text while keeping prices aligned.
- Refresh missing icon data asynchronously with bounded requests and cancellable work; preserve the Class tab's full text width.

## 0.2.87

- Add Home → Training Planner with an Open button, trainer recording and all automatic-opening choices together.
- Show saved class training beside the spellbook when recording is enabled; turn this off independently with Show with spellbook.
- Close only an automatically opened companion with the spellbook, retain manual dismissal for that opening, and cancel stale combat popups.
- Make every planner control searchable and point the planner's Settings button to its dedicated page.

## 0.2.86

- Add optional per-character main-chat history: remember up to 250 lines and restore automatically after reload or login.
- Keep saved messages before current-session chat, preserve links and mute old colors with a session divider.
- Add enable/disable and clear-history controls under Interface → Chat; no appearance changes or manual tuning required.
- Bound saved data, exclude inaccessible text, and prevent duplicate replays or recording of replayed messages.

## 0.2.85

- Left-click a gold incoming-buff reminder to ask for that buff in party, raid or instance chat.
- Recheck the current buff/provider before requesting; keep right-click hiding and original usable-spell/item actions.
- Add per-buff/global click cooldowns and local feedback for stale, restricted or unavailable requests. Never send from automatic updates or retry rejected messages.

## 0.2.84

- Keep teammate-provided missing buffs visible as gold Group icons instead of local-chat-only reminders, including Arcane Intellect for Hunters.
- Add class-aware incoming/outgoing targets and learned alternatives; accept readable level-zero metadata and retain conservative unknown-data handling.
- Update Forever baseline Spirit/Fear Ward and raid resistance-aura scope, without inferring unseen talents or future Salvation changes.
- Add learned-name/icon custom selection, a searchable hidden-family manager, individual restore, alternative choices and duplicate-rank protection.
- Add scale/icon-size controls, movement lock, class-aware targeting preference and configurable rested-area visibility; useful defaults require no manual edits.
- Keep secure combat hiding, native action checks, optional module switches, local notice throttling and no group messages/automatic casting.

## 0.2.83

- Move Profiles to its own top-level sidebar section alongside Home, Bags & Gear and Combat.
- Open the profile page directly without a duplicate nested entry; preserve all saved profiles, search and slash shortcuts.

## 0.2.82

- Preserve the current setup as Default and add named settings/layout profiles under Home → Profiles.
- Add independent current/character copies, shared settings, per-character differences, rename and confirmed removal of unused profiles.
- Show the active editing scope throughout settings; review changes before an explicit UI reload. Keep outgoing settings and private overrides saved.
- Keep inventory, macros, gear weights, contacts, item protection, training and leveling records separate. Block profile changes in combat.
- Add bounded/readable-only persistence, corruption recovery and startup, inheritance, reload and GUI regression coverage.

## 0.2.81

- Replace unsupported arrow and multiplication glyphs in upgrade tooltips with plain `->` and `x`.
- Preserve comparison scores, signed stat changes, profile names and tooltip ownership.

## 0.2.80

- Add two researched class recipes each for Druid, Mage, Paladin, Priest, Rogue, Shaman, Warlock and Warrior; retain the Hunter pair.
- Use client-localized spell names and complete targeting defaults without manual name/rank/equipment edits.
- Reuse explicit Preview/Create, class filtering, General-tab ownership protection and combat deferral.
- Add class-spell search keywords and keep the macro UI pool bounded to the visible class, shared recipes and ten custom items.

## 0.2.79

- Redesign the Suite panel as a wider 1120×760 workspace that automatically fits the available screen.
- Replace the crowded horizontal page tabs with five expandable sidebar workspaces; keep Setup Guide separate at the bottom.
- Add a Home screen with six direct tool shortcuts and remove duplicate Home switches.
- Arrange related settings in aligned two-column cards with more padding and measured text space.
- Widen character/inventory tables, macro list/details and setup cards. Use three columns for gear profiles and weights to reduce scrolling.
- Preserve the user-confirmed scrollbar controller, feature switches, saved choices and all 24 page routes.

## 0.2.78

- Replace native-slider scrollbar dragging with explicit thumb movement that preserves where the thumb was grabbed.
- Map cursor motion across the actual free track, keeping large thumbs predictable on short-overflow pages.
- Page through content when clicking above/below the thumb; preserve wheel scrolling and proportional sizing.
- Cancel drag tracking on release, hide, page/range/viewport changes, invalid cursor data or combat. No idle update loop.
- Exercise real cursor deltas, grab points and UI scales in the scrollbar regression fixtures.

## 0.2.77

- Correct reversed scrollbar thumbs throughout the settings GUI, macro recipe list, macro preview and setup review.
- Keep top/middle/bottom thumb positions consistent with content, wheel scrolling and page changes.
- Synchronize nested scrollbar state when content shrinks even without a second native scroll callback.
- Correct the earlier direction assumption in regression coverage and check every settings page.

## 0.2.76

- Unify Characters, recorded inventory search and saved bank access in an original Characters/Inventory workspace.
- Browse all recorded items immediately, filter by owner and location, and save eight searches with their filters.
- Show snapshot ages, distinguish unrecorded locations from recorded empty locations, and count shared-bank contents once.
- Open an alt's saved bank explicitly without enabling recording or reading the live bank; preserve normal current-character bank access.
- Handle delayed item names in finite batches; cancel hidden or combat-deferred presentation work.

## 0.2.75

- Add character-specific gear-comparison profiles, with an Automatic class leveling starter and five ready-made roles; custom editing remains optional.
- Preserve existing role/comparison choices on migration and support eight named custom copies per character with explicit Save/Cancel and guarded removal.
- Explain upgrade hints with equipped/candidate scores, signed stat contributions, actual accessory replacements and complete weapon-hand comparisons.
- Add Summary/Full breakdown tooltips, small-gain formatting, searchable profile controls and /wfs gear.
- Keep unknown data conservative, built-in presets intact and editor setup deferred during combat.

## 0.2.74

- Show only the character's faction in the Weapons tab: Alliance masters for Alliance, Horde masters for Horde.
- Apply the same separation to recorded visits, preserve older history and retain class-only level-up reminders.


## 0.2.73

- Separate class training from weapon trainer visits so weapons cannot replace the class list or appear in level-up reminders.
- Add Class and Weapons tabs, with eight capital-city weapon masters, locations, stock and reference base prices plus separate recorded visit prices.
- Keep older mixed records out of level-up reminders; visit a class trainer once to refresh the Class list.

## 0.2.72

- Keep native quest timer headings and countdowns above the Suite quest tracker background.
- Move only the Suite background to a lower layer while preserving native timer layout and behavior.

## 0.2.71

- Fit the bag bar skin's backgrounds and teal borders to the native icons, correcting oversized frames around the backpack and keyring.
- Preserve native icon colors, counts, highlights and click areas; retain native frames when icon layout is unavailable.

## 0.2.70

- Fix overlapping Training Planner and settings windows drawing their text, borders and controls through each other.
- Bring opened windows forward together and make the planner background opaque.

## 0.2.69

- Wait for the current quest's data to load before automatic pickup, matching the readiness approach used by Retail ZoidsTools.
- Recheck the visible offer, NPC, Shift bypass and combat before acceptance; failed loads stay manual and can retry when the offer is opened again.

## 0.2.68

- Show missing buffs in local chat when you have no compatible spell or carried item; remove unavailable-supply and Ask placeholders from the buff window.
- Keep usable spells, selected coatings and carried alternatives on the bar, with native item icons and deliberate item selection.
- Move the default Missing Buffs position to top center near breath/fatigue bars while preserving saved custom positions.

## 0.2.67

- Fix damage-meter layout errors by giving pinned personal rows the backdrop template required for their opaque background.

## 0.2.66

- Fix reversed GUI scrollbar dragging so the thumb and page follow normal up/down movement.
- Keep mouse-wheel scrolling and nested macro/setup/preview scrollbars synchronized.

## 0.2.65

- Fix damage-meter refresh errors when startup layout has not prepared the visible rows yet.
- Keep new windows hidden until geometry is ready and recover through normal events, including combat exit and delayed third-window creation.

## 0.2.64

- Attach the Training Planner beside the native trainer, preserving standalone placement for saved views and level-up reminders.
- Open Available now after each level, with combat deferral and a separate reminder toggle.
- Include clearly labeled saved skills whose level requirement is newly met, while keeping known unmet prerequisites separate.

## 0.2.63

- Match supported native meter behavior with specialization icons, pinned personal rows, pet labels, death times and native recap clicks after combat.
- Add a live combat clock, native value-detail choices, icon/visibility/mouse-input controls and stable header-only minimization.
- Add an optional third meter while preserving the first pair's snapping, shared lock and saved appearance.
- Preserve native source order, totals and retained fights; keep hidden-value calculations and restricted detail queries guarded.

## 0.2.62

- Add an optional Training Planner with saved trainer offerings, future-level groups, costs and savings gaps.
- Add optional buff-expiry warnings, learned custom spells and weapon-coating reminders.
- Add passive combat reminders for selected class buffs and coatings, preserving native action restrictions.

## 0.2.61

- Fix damage-meter errors with class colors enabled, including player rows and spell details.
- Preserve class colors without allocating a color table for every row.

## 0.2.60

- Fix auto-open getting stuck after fast looting when several containers are acquired together.
- Resume after the native loot window finishes closing and continue past rejected items without repeatedly retrying them.

## 0.2.59

- Reduce damage-meter allocation overhead with viewport-sized player-row pools and fewer repeated native data queries.
- Build the main settings panel when first opened and defer settings opens during combat.

## 0.2.58

- Align the threat indicator with the target frame's visible left edge.
- Strengthen the threat background color for combat readability while retaining transparency.

## 0.2.57

- Fix automatic container opening being paused by a hidden bank panel, including the reported Small Barnacled Clam case.
- Restore native chat text-copy gestures to address the reported blocked clipboard action.
- Includes optional inventory, map, interface, combat, chat, mail and leveling tools.
