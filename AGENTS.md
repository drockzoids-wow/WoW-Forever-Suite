# Forever Suite development

## Required working directory

- User instruction, October 25, 2026: use `C:\Games\Development\GitHub Repos\WoW Forever Suite` as the primary and canonical working copy for code, documentation, artwork, checks and release configuration in every Forever Suite chat. This supersedes the October 16 P: checkout requirement.
- If a chat starts in another directory, direct file edits and command working directories to this canonical checkout and read its project instructions before continuing. Do not synchronize changes to other copies unless requested. Historical P: references in development records describe earlier work, not the current destination.
- Optional standalone Lua tools are available at `P:\lua-5.5.0_Win64_bin`. These are Lua 5.5 tools; retain the project's Lua 5.1 syntax checks for WoW compatibility.
- The user will manage the junction into the game's AddOns folder. Do not deploy or change that junction unless the user later requests it.

Build a personal, modular addon for WoW Forever. The user wants selected QoL features and an original GUI. Treat Enhance QoL as a feature reference; do not copy its implementation, assets, layouts or visual identity. Its upstream LICENSE is all rights reserved.

Read `docs/forever-development.md`, `docs/feature-plan.md` and `docs/testing.md` before substantial changes. Keep these findings and feature decisions current.

## Workflow defaults

Define success in terms of what the player can observe. Use your judgment on reversible implementation and design details. Confirm decisions that expand the requested scope, materially change existing player-facing behavior or saved data beyond the requested outcome, or require publication authorization.

### Bug fixes

- Trace the failing flow from its normal entry point through the UI, native API calls and saved state as applicable. Use the reported build, steps and setting-toggle results to isolate the cause. Ask for the smallest missing detail that would distinguish likely causes when the available evidence is insufficient.
- Preserve existing preferences and records. Check both fresh and existing saved data when a change touches persistence, including reload or relog where relevant. Add a focused regression case when existing checks miss the failure. Report what was reproduced, what was checked and what still needs an in-game test.

### UI design

- Start with the player's primary task and what they need to see or act on first. Use screenshots to identify the important interaction, hierarchy or layout problem. Reuse Suite controls and work within the existing visual style. Use other addons as references for specific interactions.
- Check realistic cases such as long names, wrapped help, small UI scales and empty results. Verify labels and values stay aligned, controls remain reachable, and dropdowns, tooltips and dialogs draw above the windows they belong to.

### Release preparation

- For every release, compare all player-facing changes since the previous tag against the in-game What’s New page and CHANGELOG.md. Reserve in-game What's New for newly available public features, settings and capabilities added to existing features. Include every such addition and explain how players can use it. Keep bug fixes, performance work, internal changes and reminders about unchanged features in the changelog only. Do not add filler for a fixes-only release. Link each news row to its related page, update GUI.newsVersion, and test all destinations. Keep explicitly unlisted features private.

- Review the affected player flows for regressions, saved-data loss and unreachable code before preparing a release. Keep cleanup tied to confirmed findings in scope. Run addon and packaging checks on the exact release snapshot and state which in-game checks remain outstanding.
- Keep the version and changelog in sync. Verify that the package contains only addon files and preserves the existing install folder and SavedVariables names for in-place updates. Publish only with user authorization. Check upload success and public download availability, and report the status of each.

## Client and source

- November 7 installed executable observation: `Wow.exe` `1.60.1.70862`. The public Forever UI source now matches build 70862 at `9dc84f0d3bbae1768ac3405b3716000bd93eda06`; review snapshot is `.cache/review-20261107/wow-ui-source-9dc84f0d3bbae1768ac3405b3716000bd93eda06/Interface/AddOns`. This supersedes the earlier public-source lag for this review. Actual running build/Interface and native results still require an in-game report.
- Current stress-test game: `C:\Games\World of Warcraft\_forever_` (user-selected October 21, 2026).
- October 31 installed executable observation: `Wow.exe` `1.60.1.70707`; actual running build/Interface remains unreported. The public Forever source branch still points to build 70532, so its minimap layout is earlier evidence, not an exact-build match.
- October 21 installed executable: `Wow.exe` `1.60.1.70532`, flavor `wowf`; actual running build/Interface unreported. Installed stress-test Suite is a separate 0.2.93 directory; this canonical source is newer. The public source mirror at build 70450 is earlier evidence, not an exact match for 70532.
- Verified on October 5, 2026: product `wow_classic_beta`, executable `1.60.1.70205`, Interface `16001`.
- This client uses modern API conventions. A low Interface number does not imply Classic Era APIs. Prefer capability checks and exact build sources.
- Source of truth for implementations: the running client, then its matching Blizzard API and UI source. The cached mirror is `.cache/wow-ui-source/Interface/AddOns`; revision metadata is `.cache/forever-ui-source.json`.
- `.cache/forever-api.json` is a community export from build 70170. It is a secondary signature index and omits important restrictions. Never treat it as proof that an API is available to ordinary addon code on build 70205.
- Cache files and third-party source are development references. Never package them with the addon.

## Implementation

- Use WoW-compatible Lua 5.1 syntax and current `C_Item`, `C_Container`, `C_Spell` and tooltip APIs. Check functions and return shapes, including nil results and asynchronous data.
- Keep addon code in the namespace passed through `...`. Avoid global writes except declared SavedVariables, slash commands and narrowly documented compatibility hooks.
- Guard secret values before using them in conditions, comparisons, arithmetic, formatting, keys or serialization. Do not try to recover hidden combat information. Check per-function predicates and permitted widget operations.
- Defer protected frame creation, anchors, movement and scale changes while `InCombatLockdown()` is true. Do not modify `UIPanelWindows`, replace Blizzard secure functions, or detach protected HUD elements from their native management.
- Each module must be independently optional. Defaults start off so the user can test against the existing addon setup. Use events, coalesced work and cancellable timers; avoid idle per-frame updates.
- The requested minimap settings launcher starts visible and can be disabled independently. Save its angle, project it onto circular or rectangular map edges, and use OnUpdate only during a drag gesture; preserve `/wfs` access when hidden.
- Movement restores original anchors and scale. Resize standard windows proportionally; do not claim that all protected frames or third-party UIs are supported.
- When window tools are enabled, supported windows and bags stay movable without an unlock/lock mode or separate drag bars. Use empty native header space, preserving native close buttons, arrows, filters, menus and clickable titles. Bag title menu routers can be anonymous children; Calendar has a raised central header. Parent transparent input frames to their windows and keep them above native header layers (Blizzard commonly uses level 510). Passive or unlaid-out descendants must not erase a whole header's input area. Resize exclusively with Ctrl+mouse-wheel over the header; never add a resize icon/grip. Per-window reset requires Ctrl-right-click on empty header space or the background; plain right-click must preserve saved positions.
- Bag titles share native menu and drag input: recognize the anonymous PortraitButton router, forward ordinary left-clicks on release, and cancel clicks on drag, wheel, hide or combat. Exclude the actual portrait and close buttons.
- The user explicitly requested draggable lower-left and lower-right corners for the Suite-owned damage meters on October 6. Those meters may use corner grips and free width/height resizing; the Ctrl-wheel-only rule above still applies to the general native window tools. Keep meter selectors visibly distinct from the header's drag area.
- The user's subsequent October 6 meter redesign requests a shared lock that hides corner grips and prevents movement/resizing. This lock applies only to Suite-owned damage meters; native window tools remain movable without an unlock mode.
- Preserve Blizzard's minimap coordinate frame and CVar. November 14 user request supersedes native coordinate presentation: with minimap stats and clickable coordinates enabled, suppress the native frame's opacity and show a matching Suite coordinate bar above stats; restore native opacity on opt-out. Avoid duplicate coordinates/time, and keep native header widgets' parents and scripts while restoring their layout when square mode is disabled.
- Tooltip post-calls must use the supplied data and guard optional methods. Comparison tooltips lack GameTooltip's `GetItem`/`GetUnit` compatibility methods on this client.
- Upgrade hints mean improvements under disclosed stat weights. Do not label them definitive best-in-slot decisions. Do not compare weapon configurations without a model for DPS and hand combinations.
- The GUI is an original slate-and-teal panel with a sidebar, reusable controls and clear wording. Keep implementation and research details out of normal user flows.
- User instruction, November 16, 2026: design for visual scanning. Item lists include item icons beside names; quantities use aligned, clearly labelled columns where useful. Use spacing, hierarchy and consistent colors to distinguish requirements, observed stock and shortages. Color supplements written labels, never replaces them; preserve explicit unknown/incomplete states.

## Validation and delivery

- User instruction, November 16, 2026: development/test builds automatically enable level-2 taint logging at addon load and login. Keep this temporary instrumentation during testing/updates, but never ship it to CurseForge. Remove `TestDiagnostics.lua` and its entries in both TOCs before release; retain `scripts/check-release.cjs` and the local/CI release gates. Restore the temporary instrumentation for the next development/testing cycle. Removing it does not turn off a client CVar already enabled; use `/console taintLog 0` when testing ends.
- Run `node scripts/check-addon.cjs` after code changes. If its cache is missing, `scripts/Bootstrap-Checks.ps1` fetches pinned test dependencies without install scripts.
- The checks cover Lua syntax, packaging inputs and behavior with API substitutes. They do not prove game compatibility, taint safety or visual correctness.
- In-game smoke tests in `docs/testing.md` are required before calling a feature verified. Record the actual build and results.
- `scripts/Deploy.ps1` creates a new junction to this workspace and refuses to overwrite an existing addon. Do not delete or modify the user's other addons or SavedVariables.
- Ship only `src/WoWForeverSuite` through `scripts/Package.ps1`. Keep both TOC variants identical.
