# Forever Suite

Forever Suite brings character planning, inventory search, profession guides and interface tools to **WoW Forever**. Open `/wfs` or click the minimap button. Search by task, choose a section or open the setup guide.

## Start here

1. For a normal install, extract the release into the Forever client's `Interface/AddOns` folder. The folder `WoWForeverSuite` should contain the TOC files directly. For an update, keep the same folder name and your existing SavedVariables.
2. Open `/wfs setup`. Review the proposed choices and possible overlap with other addons before applying. You can leave the guide and configure features individually.
3. Choose **Add to favorites** on settings pages you return to often. Home keeps these shortcuts across characters. Recent lists up to three pages from this session. Under **Appearance → Home summaries**, choose recorded gold, current session or recent XP rates. The cards refresh when you open Home and link to the underlying records.
4. In **Suite Settings → Appearance**, pick a window size and row spacing. Try the tabbed layout or arrange HUD previews outside combat. Each preview uses its own lock and drag rules. If you use the minimap addon drawer, right-click its grid to pin your most-used buttons first.

Open **What's New** in the sidebar to see recent changes. The NEW label pulses until you open that version once per account. **Home → Review enabled features** shows your choices inside the same window. Use Back to return or select a feature to find its setting.

This README describes the development checkout. See the [changelog](CHANGELOG.md) for released versions. The [maintenance checklist](docs/post-maintenance-checklist.md) covers the latest interface work.

## Find a tool

| I want to… | Open | What to look for |
| --- | --- | --- |
| Find an item on another character | `/wfs inventory` | Search by name or ID. Check when bags and banks were recorded. |
| Collect profession materials | `/wfs shopping` | Hide stocked items. Right-click a material to find its owners. |
| Protect carried supplies | `/wfs keep` | Review shared rules and this character’s reserve. |
| Plan purchases | `/wfs restock` | Review the current offer, quantity and cost. Automatic purchasing is per target. |
| Budget for skills | `/wfs training` or `/wfs wishlist` | Compare listed prices with available gold. A trainer determines actual availability. |
| Plan a build | `/wfs talents` | Check whether you’re editing a draft, comparing or following a learning guide. |
| Set up combat displays | `/wfs meters` or **Appearance** | Try row sizes, preview several displays and align them with center guides. |
| Check mail | `/wfs contacts` or `/wfs maildeadlines` | Confirm the server type, recipient and date of the last mailbox visit. |
| Understand a setting | `/wfs enabled` or `/wfs overlaps` | **Saved On** means another switch must be enabled first. Overlap is a possibility, not a confirmed conflict. |

## Troubleshooting

- **Missing records.** Visit the relevant character, bank or mailbox with the appropriate recording feature enabled. Older snapshots can be incomplete.
- **Window out of reach.** Right-click the Suite minimap icon outside combat to center settings.
- **A feature pauses.** Run `/wfs status`. Open `/wfs support` to review and copy a [support report](docs/support-report.md).
- **Blocked bag clicks.** A report after a bank visit is still under investigation. Record the running build, bag type, bank steps and exact blocked action.

## Reference and development

Read the [detailed feature notes](docs/feature-reference.md), [development reference](docs/forever-development.md), [feature plan](docs/feature-plan.md) and [test guide](docs/testing.md). The [publishing guide](docs/publishing.md) covers release checks.

Run `node scripts/check-addon.cjs` in the repository root. If test dependencies are missing, run `scripts/Bootstrap-Checks.ps1` first. The development build enables temporary taint logging. Keep it out of release packages.
