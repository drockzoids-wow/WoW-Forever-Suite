# Forever Suite · After maintenance

## Follow-up checks for tool windows

- [x] Preview and close Talent Builds without spending points on the level 16 Shaman.
- [x] At 2560 × 1440, reopen the remembered comparison after reload, check Last at points 49–51, switch to Leveling and try the wheel and My level.
- [x] Level 33 Priest — checked First and Last in Discipline PvE and long names in Discipline Leveling, Order and import review.
- [x] Copied live talents, edited a draft, used Undo, saved notes and reordered points. Imported a separate copy and verified notes and order after reload.
- [ ] Verify a secondary spec keeps its own comparison on a character with Secondary unlocked.
- [ ] At a smaller scale, page through an endgame build to points 49–51, then switch to a leveling preview and check My level.
- [x] Checked Guild, Alts and Friends beside Send Mail on the Priest without sending.
- [x] Compare the saved Roasted Quail target with the vendor's bundle price, selection total and disabled Buy after deselection. Check a second vendor with no matching offers.
- [ ] After reload check On/Off on both Restock tabs. With automatic purchases off, select all and confirm Select available disables. Deselect the last item and check the footer explains how to select again.
- [x] Verify the edited Keep Rules item stays named across pages and changes with a new selection.
- [ ] Check Keep Rules with uncached items. Page away while data loads and check that names stay paired with the correct icons.
- [ ] With Auto-open enabled, compare a locked box and an ordinary lootable container during normal play. Check /wfs containerstatus with the item ID.
- [ ] Repeat the tool checks at a smaller UI scale and check that combat pauses editing.

Start with the quick checks. Keep your usual addons and existing settings for the first run. Mark anything you cannot exercise as **not tested**, especially on characters without recorded data. There is no need to spend talent points, send mail, destroy items or make permanent sales.

**Test record**

Date __________   WoW build and Interface __________   Suite footer version __________

Resolution __________   UI scale __________   Layout __________   Character or class __________

## 1 · First five minutes

- [ ] **Check short and long pages.** Support should have no scrollbar when all rows fit. Scroll Progress Bars to the bottom and check that Width, Thickness and their help clear the footer.
- [ ] **Open tools from Settings.** The support report should open in front with the build visible. Open Shopping List, then Supply Checklist. Verify that Settings returns to the checklist page.
- [ ] **Check both layouts.** Read the Setup Guide instructions above the step buttons. In tabbed preview, check that Professions & Training fits and that Castbars highlights the selected unit. Exit preview when finished.

- [ X] **Load and reload.** Open `/wfs`. Check for Lua errors, missing text or unexpected enabled features. Run `/reload` and confirm your profile, saved positions, plans and contact records are still present.
- [ ] **What's New.** Look below Tools in the main sidebar and above Suite Settings in the tabbed layout. Check that only NEW pulses before first viewing. Open the page and confirm the badge disappears. Reload or change characters and check it stays gone. Repeat after a version update to confirm it returns.
- [ ] **Open a tool.** Use Home → Review enabled features. Check that the list replaces the main content and the sidebar remains usable. Filter and page through the list, then use Back to Home. Reopen it, select a setting and check the page and highlighted control match. Return Home and open Training Planner.
- [ ] **Read the settings.** In `/wfs appearance`, try Compact and Standard. Change the window size one step up and down. Check that you can still reach Close, search, the scrollbar and the bottom row. On a short widescreen, check the scroll area becomes shorter before the font shrinks. On the Setup Guide review step, make sure the footer buttons remain visible. Leave the size you prefer.
- [ ] **Try the HUD editor.** In Appearance, choose Arrange HUD elements. Show all four samples, hide one, then return to settings. Check the guides and samples disappear and the original live displays return.
- [ ] **Check bag interaction.** With automation in its usual state, open bags and bank, close the bank, then try a harmless, familiar right-click such as opening a bag menu. Check for blocked actions. Do not use a consumable for testing.

If anything fails here, record the exact steps and first error before making other changes.

## 2 · Navigation, readability and setup

- [ ] In both layouts, check sidebar icons and selection, long category names, the last tab in Combat and the last tab in Maps & Interface. Try a smaller UI scale. Look for cropped text, controls behind panels, empty menus and unexpected scrolling.
- [ ] Pin four pages, including Inventory and Characters. Cycle Favorites, visit each view, remove one and check the page control disappears. Switch profiles and reload. Favorites should persist. Recent should restart with visits in this session.
- [ ] Pin Shopping List in the tabbed layout. Exit and re-enter the preview. The pin should return.
- [ ] Under Appearance → Home summaries, add all three. Move one first and reload. Check the order in both layouts and scroll down to the quick tools. Click each card to open its records. Check the XP bars against the last six finished sessions, skipping partial, paused and sub-minute sessions. Check gold coverage with character recording on. Unknown balances must not appear as zero. Hide the summaries and confirm the space collapses without changing tracking settings.
- [ ] Search for “restock” in the tabbed layout. Confirm the launcher opens the tool and the switch result reveals its setting. Check the scope beneath a switch. With Stats row off and Frame rate saved on, look for **Saved On** and the parent requirement.
- [ ] Expand a changed section, select Review defaults and cancel. Nothing should change. On a harmless display setting, review and apply once. Only listed switches should reset. Restore your original choice.
- [ ] In a long Suite dropdown, try Up, Down, Enter, mouse wheel, Escape and clicking outside. Headings and disabled rows must be skipped. Check focus moves between edit boxes and the underline clears when leaving.
- [ ] Run `/wfs setup`. Check the progress bar, review overlaps and leave without applying. Compare `/wfs enabled` before and after. Staged choices should stay unapplied.

## 3 · HUD and combat

- [ ] In `/wfs leveling`, turn on **Leveling tracker** and **Stop tracking at level 60**. Confirm the bar stays hidden at 60 after reload, History is readable and both switches stay on. Log into a lower-level character and check the bar appears. On the 60, turn off just the second switch to resume tracking. Restore your preferred setting.

- [ ] Move the HUD toolbar away from the samples. Test a single preview and all four. Toggle Center guides and Snap to center. Release a sample near one guide, then farther away. With guides hidden there should be no snap. Check positions after closing and reloading.
- [ ] Try Combat text, including its four-second timeout. Ending one preview should leave the others available. Escape or Return to settings should close the editor cleanly.
- [ ] In `/wfs meters`, try each row preset on one window. Confirm the other windows retain their text size, dimensions and docking. Check narrow widths, long names, empty data, live data, the shared lock, both resize corners and click-through.
- [ ] With the editor open, enter ordinary combat safely. Check for lingering mouse capture, blocked actions or preview elements. Settings should return after combat. Check normal action buttons, proc alerts, buff bars and real casts. Test native castbars separately on their own page.
- [ ] Toggle the minimap drawer open and closed. Check its selected color, Escape, button clicks and dragging. Right-click the grid, pin an addon, then reopen it. Check the pinned button comes first, its own right-click still works and unpinning restores alphabetical order. On a small minimap, check FPS, home and world latency, coordinates and clock for duplicates or clipping. Verify the original minimap returns when enhancements are off.

## 4 · Inventory, professions and planning

- [x] Hunter — check blank profile creation, empty reserve rejection, Suite search, Contacts with zero results and clearing the Hunter buff filter.
- [x] Hunter after reload — Load item clears the reserve warning. Both buff searches stay still while typing. Character, inventory and learned-spell hints return when empty and unfocused.

- [x] Restore the cloth search, Common filter, page 2 and scroll position after two shopping material lookups. The Wowhead popup closes.
- [x] Check alt bag and bank splits, long names, stale dates, partial coverage and a material with no records.
- [x] Save a Tailoring section, replace it with remaining materials, reload and verify totals. Cancel removal, reopen, confirm cleanup and check that manual supplies remain.
- [x] Shift-click a restored shopping material into an unsent chat draft. Player confirmed one Mageweave Cloth link.
- [x] Check consecutive Shift-click searches from the Tailoring preview and run Search for Mageweave Cloth.
- [ ] Check profession shopping keep-rule labels, uncached icons and narrower layouts.
- [x] Priest inventory tooltips. Compare All owners, Totals only and Shift for owners with Shift released. Check known totals, bag and bank splits, and menu placement after reload.
- [ ] In Shift for owners, hold Shift before hovering a new item. Check full totals with known empty banks and comparison tooltips on spare gear.
- [x] Compare live Blacksmithing progress with 250/300 after recipe selection. Hide stocked keeps all three incomplete shortages visible.
- [x] Priest saved Enchanting matched 121/150. Hiding stocked rows preserved the count of 3 out of 23.
- [x] Hide and restore the only stocked material in game using a temporary First Aid preview with sample skill and real recorded stock.
- [x] Hunter inventory. Pause between words, correct a typo, paste the phrase, filter by record age, clear filters and clear search independently.
- [x] Page through all three character roster pages. Check known class icons, profession details and the single-entry last page.
- [x] Hunter Contacts. Check both pages and filter to Friends. The contact with no class or level shows neutral text and no stale class icon. Verify the singular count, saved note and empty Guild view after reload.
- [ ] When a roster record lacks class data, confirm “Unknown class” and no previous icon in game. Covered with simulated data so far.
- [x] Hunter leveling journal. Check Current after reload, Previous against Levels, all three History pages and Overall totals. Verify incomplete XP has no stale estimate.
- [ ] Gain XP through a level-up and compare a known wallet change before logout and after login. Check that Previous retains the correct level, XP and net gold. Compare two complete sessions of at least one minute each and check the optional Home session cards.
- [x] Check the level 60 training hint, priced group, empty wishlist and automatic close with the spellbook.
- [x] On the level 34 Priest, compare affordable and unaffordable groups, scroll under a stationary pointer, compare search results with colored tooltips and clear the search.
- [x] Clear the Discipline preview level, press Enter to restore 34 and check the next rank at 35.
- [x] Priest after reload. Check badge spacing, full comparison heading, level 34 and 60 outlines, then return to the library and close Talents.
- [x] With a spare point and the Discipline comparison active, stage and undo a native talent. Check markers and the pending warning with no draft selected.
- [ ] Check a manually opened planner, missing prices and populated wishlist estimates and paging. Inspect the learning guide without spending points and check mode headings.

## 5 · Mail, vendors and the bank regression

- [x] After a bank visit with combined bags already open, stage and clear a stack in Sell. Verify Supply Checklist Shift-click fills the auction search and returns results on Search.
- [x] After reload, check Shopping list button spacing, toggle and empty state. Confirm the saved Restock quantity and Automatic Purchase On label.

- [x] Level 60 Warrior after reload showed PvE in Preferences, 9 alts and 48 guild members. Verified full-name confirmation and closing Send Mail without sending.
- [ ] With blank server labels and no recorded choice, check the login picker on a new and an existing character. Try Decide later, zone, then reload. Choose the correct type and check that Contacts populates and the prompt stays dismissed after relog.
- [ ] Revisit a shop with no restock targets. Check guidance on both tabs and disabled Select available. With targets that the shop does not sell, check the no-match message. Check the missing totals explanation after a normal automatic repair with journal tracking off.
- [x] Compared bank visits with combined bags closed and already open in separate UI sessions. Confirmed bag menu access and Runecloth counts after reload.

- [x] Priest mailbox. Verified long names, Friends membership, unsaved note retention and the filtered editor label while addressing another recipient.
- [x] Priest Mail Deadlines. Compared the recorded time and countdown after reload with the inbox. Checked recorded zero and unvisited mailboxes.
- [ ] Check the wording and colors of near-term and passed deadlines in game when available.
- [ ] At a normal merchant visit, review the recovery text for Slow and Instant. Instant gray sales are permanent. Marked stacks use limited Buyback. If you normally use automatic repairs, sales or restocking, compare confirmed activity with `/wfs vendor` after closing. The summary is partial and session-only. Sales and repairs depend on active journal tracking.
- [x] Compared bank visits with combined bags closed and already open in separate UI sessions. Bag menus and right-click auction preparation worked in both. No posting or visible blocked action. See the [December 22 results](testing.md#live-gui-check--december-22-2026).

## Report a failure

Copy the section and checkbox, expected and actual behavior, build, UI scale and exact sequence. Attach a screenshot if it is visual. For combat failures, run `/wfs status` and review `/wfs support` after combat. Redact private information before sharing screenshots or logs.

This development checkout enables level-2 taint logging on load and login. When testing ends use `/console taintLog 0`. Loading the instrumented build again enables it again.
