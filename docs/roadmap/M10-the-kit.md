# M10 — The interface kit (azeroth-kit)

**Goal:** the tools, the look and the widgets of FDCP come from [azeroth-kit](https://github.com/Finland6738/azeroth-kit), the common base of the owner's addons ([ADR 0015](../adr/0015-the-kit-enters-fetched-not-loaded-and-not-shipped.md)), and no copy of them stays here. What the addon does stays.

**Exit criterion:** no copy is left, and a release with the kit is out.

**Where it stands (2027-01-02).** The kit is in the repository at `v1.2.0` (M10-1 brought `v1.0.0`): fetched, checked, not loaded, not in the package. **M10-2 to M10-9 are planned, not started: the owner opens them.** Until then a session skips them. This page is a proposal, made from the code of both sides.

## Rules

1. One step, one pull request. The old code goes away in the same pull request.
2. The tests of the step pass before and after. The look changes, to the one of the family: the owner sees the previews first, and the change is in the changelog.
3. No setting of the player is lost.
4. What the kit lacks is added to the kit, with a new tag. It is never written here as a copy.
## M9 and M10: which comes first

**M10 first, decided by the owner on 2027-01-01:** the next release of FDCP waits for the new look, not only for the kit in the repository. So the order is M10-2 to M10-9, after Threatwarden, Accord and Unspoken; then [M9-2 to M9-4](M9-azeroth-lib.md#the-order), the whole suite once, the game, and one release with all of it. Each part waits for the owner's go.

**Changed the same day, accepted by the owner:** a release of corrections, with the look of today, comes out before M10-2 ([M11](M11-architecture.md#the-order), steps M11-1 to M11-4). The second part of M11 comes after M9-4.

No work is in both. [M9](M9-azeroth-lib.md) is the code under the windows: the values the game hides (`Core/Compat.lua`), the performance test, two issues. M10 is the tools, the look and the widgets.
They meet in the tests: M9-2, M9-3 and M9-4 write theirs on the runner and the mock client that M10-3 brings. M9-3 needs there a real clock for the performance test, and M9-2 a table that cannot be read.

## Part by part

*Theirs* means replaced by the kit; *ours* means it stays.

| Here today | In the kit | Step |
|---|---|---|
| `UI/Theme.lua`: colours, themes Nebula, Aurora, Drago, glows, pixel rules | Theirs: `Kit.Theme`, themes Nebula, Aurora, Comet (Comet takes Drago's place) | M10-4 |
| No palette for colour blindness, no high contrast | Theirs, new: two palettes, high contrast, text size, window scale | M10-4 |
| `Media/Fonts`, `tools/make_fonts.py` | Theirs: the same three families, and the *readable* font. Since `v1.1.0` a name in another alphabet takes a font that draws it, in every text written with `Theme.SetText`; the fonts of those alphabets are one more external (9.1 MB, 5.0 in the download): asked to the owner in M10-4 | M10-4 |
| `Media/icons.tga`, 40 icons | Theirs: each has one in the kit (`dashed` becomes `radio_button_unchecked`) | M10-4 |
| `Media/` shapes (rounded, shadow, glow, pill, circle, blob) | Theirs. `tools/make_media.py` keeps only the logos | M10-4 |
| Logos of the guild and of the community | Ours | – |
| `Button`, its hand-made confirmation, `Segmented` | Theirs: `Button` (with `confirm`), `IconButton`, `ButtonGroup` | M10-5 |
| `MainWindow` frame, resize grip, place of windows, `TitleBar`, `Tabs` | Theirs: `Window`, `TitleBar`, `Tabs` | M10-6 |
| `Dialog`, `Snackbar` | Theirs: `Dialog` (one Escape closes one thing), `Toast` | M10-6 |
| `UI/Motion.lua` | Theirs: `Kit.Motion` (a panel opened twice no longer stays lower) | M10-6 |
| `Badge`, `Chip`, `ThinBar`, the tooltips of cut texts and lines | Theirs: `Badge`, `Chip`, `Progress`, `Tooltip` | M10-6 |
| `Skeleton`, `Slider` | Used by no window: deleted | M10-5, M10-7 |
| `EditBox`, the hand-made boxes to copy from | Theirs: `TextBox`, `CopyBox` | M10-7 |
| `Switch`, `Select`, `ChoiceList`, `FormList`, the personal page of the settings | Theirs: `Switch`, `Select`, `RadioGroup` or `List`, `Form` with `ScrollArea`, `AppearanceForm` | M10-7 |
| `DataTable`, the list windows of a member and of an item | Theirs: `Table` (it keeps the place when data change), `List` | M10-8 |
| `Card` | Theirs: `Card`. The raid cards with the game's cover art stay ours, inside it | M10-8 |
| Names with a surname, cut at the first name ([ADR 0014](../adr/0014-names-of-players-without-realms.md)), class marks | Ours: the kit cuts a text at its end. Class colours stay the game's, darker on a light theme with the kit | – |
| Minimap button (LibDBIcon), sounds, what every page says | Ours | – |
| `Tests/run_tests.py`, `Tests/lib`, most of `Tests/mock` | Theirs: the kit's runner and its strict mock client | M10-3 |
| `Tests/sim` (network of several clients), golden files, fixtures, the calendar of the mock | Ours | – |
| `tools/check_addon.py`, `check_locale.py`, `check_docs.py`, `check_package.py`, `check_pr_docs.py`, `release_notes.py`, `sync_wiki.py`, `ship_step.py`, `install_addon.py`, `fetch_libs.py`, the three workflows | Theirs: the commands of `tools/kit.py` and the reusable workflows | M10-2 |
| `tools/check_probe.py`, `install_probe.py`, `probe/`, `site_export.py` | Ours | – |
| `tools/make_mockups.py`, `mockup_lib.py` | Ours: the pictures are drawn again with the new look (the owner's choice) | M10-9 |

## What the player keeps

Converted once, with a test; also when it comes in with a profile string.

| Today | After |
|---|---|
| Theme Nebula, Aurora | The same |
| Theme Drago | Comet (without the conversion the kit would show Nebula) |
| Fonts of the addon, of the game | *Of the kit*, *Of the game* |
| Neon effects, animations | The same two choices |
| Sounds, language, guild language, roll time, minimap button | Untouched |
| Place and size of the window and of the popup | The same on the screen, written the kit's way |
| – | Palette, high contrast, text size, scale, readable font: new, and at their first value nothing changes |
| – | Colour of what is on (`activeColour`, `v1.1.0`): new. Its first value here is the theme's colour, as today, not the kit's teal; it needs the kit's four `KIT_ACTIVE_COLOUR…` texts in our languages |

## Memory

Orders of size, not measured in the game. Today: Lua memory of all the files of the TOC on our mock client after login. The kit: its own measures of `v1.0.0`.

| | About |
|---|---|
| Today | 4.3 MB, of which the interface 0.9 MB and the libraries 0.9 MB |
| Kit: core (1.2) and the families FDCP needs (Actions 0.2, Choices 0.5, Content 0.2, Data 0.1, Feedback 0.2, Navigation 0.1, Windows 0.2) | + 2.7 MB |
| Copies deleted (theme, widgets, controls, table, bar, motion, assets) | − 0.2 MB |
| After M10-9 | 6.8 MB. Charts (0.9) and Game (0.5) are not loaded |

Windows are made when first opened, and their frames cannot be measured here. The package grows too: the kit is about 13 MB of files, and our `Media/` (1.8 MB) mostly leaves. `v1.1.0` also lets a family sit in a second folder loaded when needed: the plan does not use it.

## Missing in the kit

Asked there, never copied here.

1. `check-docs` does not know a link from a wiki page to another by its name (54 of its 58 findings here).
2. The mock client: a `/reload` that writes the saved variables and reads them back, and several clients in one test (`Tests/sim` needs both). Not found in `v1.0.0`: to try in M10-3.
3. `Table`: a tooltip of its own on a cell. `Text`: cut a name and keep its surname.
4. `install-addon`: a link in place of a copy (`--link`).

## What the owner decided

On 2027-01-01: the order [above](#m9-and-m10-which-comes-first); about 2.5 MB more of memory and about 11 MB more in the package are accepted, and each step writes the numbers before and after; the
new choices of the look are shown to the player, at first as today; the pictures for CurseForge and the wiki are drawn again with the new look.

Not asked, because nothing changes: sessions go on shipping alone ([ADR 0001](../adr/0001-git-flow-and-automated-shipping.md)), so they make both calls of the kit's `ship-step`; the one old commit of `main` without the
noreply address stays, and the kit's `check-docs` is told to start after it (asked of the kit if it cannot be).

## Steps

### M10-1 — The kit enters
- Branch: `step/m10-1-kit-enters` (made as `chore/kit-enters`)
- Depends on: –
- Analysis: §8
- Scope: the external in `.pkgmeta`, `tools/kit.py`, `kit.toml`; one fetcher; `kit.py check` among the local checks; the kit out of the package and of a local install.
- Done when:
  - [x] An empty clone fetches everything with `tools/kit.py fetch`, and `tools/kit.py check` passes.
  - [x] `tools/check_package.py` fails if the kit would ship or be loaded.
  - [x] No file of the addon changed.
- Tests: the self-test of `tools/check_package.py`.
- Docs: ADR 0015, this page, `docs/third-party.md`, CHANGELOG.
- Real client: nothing new.
- Suggested model/effort: `sonnet` / medium

### M10-2 — Checks, shipping and workflows from the kit
- Branch: `step/m10-2-kit-tools`
- Depends on: M10-1, the owner's go
- Analysis: §8.2
- Scope: *planned, not started: the owner opens it.* The tools of the table above become commands of `tools/kit.py` and are deleted; the workflows call the kit's at the tag. What `check-addon` finds today (156: mostly notes and diagnostics texts in the code, and colour values of the theme) is fixed or allowed in `kit.toml`, each with its reason. Our rules on the TOC that the kit has not stay as a test.
- Done when:
  - [ ] `kit.py check-addon`, `check-docs` and `check-package` pass.
  - [ ] A pull request gets the same rule on documents as before.
- Tests: `Tests/test_addon_check.lua`, `Tests/test_locale.lua`.
- Docs: ADR 0001, CLAUDE.md, both READMEs, the wiki page of the installation, `docs/RELEASING.md`, CHANGELOG.
- Real client: –
- Suggested model/effort: `sonnet` / medium

### M10-3 — Test runner and mock client from the kit
- Branch: `step/m10-3-kit-tests`
- Depends on: M10-2, the owner's go
- Analysis: §8.2
- Scope: *planned, not started: the owner opens it.* `Tests/run_tests.py`, `Tests/lib` and the part of `Tests/mock` that the kit's mock has are deleted; the test files move to the kit's runner. The kit's mock refuses what it does not know, so errors it finds in the addon are fixed. What it lacks is asked of the kit first.
- Done when:
  - [ ] Every test of today runs and passes, the same number or with each one left out explained.
- Tests: all of them; the whole suite only if the owner says yes.
- Docs: CLAUDE.md, CHANGELOG.
- Real client: –
- Suggested model/effort: `sonnet` / high

### M10-4 — The look
- Branch: `step/m10-4-kit-look`
- Depends on: M10-1, the owner's go (better after M10-3)
- Analysis: §8.5, [`docs/specs/ui-style.md`](../specs/ui-style.md)
- Scope: *planned, not started: the owner opens it.* The first step that loads the kit: `ns.KitSettings` and its core. It removes the entry of the kit in `ignore:` of `.pkgmeta`, and the guard `KIT_HELD` with it. Colours, fonts, icons and shapes are the kit's; `UI/Theme.lua` stays only as a thin reading of `Kit.Theme` for what is still ours. The settings are converted.
- Done when:
  - [ ] The package holds the kit; the old media and their makers are gone.
  - [ ] Each row of *What the player keeps* has a test.
  - [ ] Three themes, three palettes and high contrast on every page. *(in game)*
- Tests: `Tests/test_theme.lua`, `Tests/test_config.lua`, `Tests/test_profiles.lua`, the `test_ui_*` files.
- Docs: ADR 0004 (superseded for the look), `docs/specs/ui-style.md`, `docs/third-party.md`, wiki and READMEs (themes), CHANGELOG.
- Real client: fonts, icons and colours; memory after login.
- Suggested model/effort: `sonnet` / high

### M10-5 — Buttons
- Branch: `step/m10-5-kit-buttons`
- Depends on: M10-4
- Analysis: §8.5
- Scope: *planned, not started: the owner opens it.* Family `Actions`. Our button and segmented control are deleted, also the confirmations made by hand in the windows.
- Done when:
  - [ ] No button of ours is left; each question before a serious action is still asked.
- Tests: `Tests/test_controls.lua`, `Tests/test_ui_layout.lua`, the `test_ui_*` files.
- Docs: wiki pages whose buttons change, CHANGELOG.
- Real client: sizes and long Italian texts.
- Suggested model/effort: `sonnet` / medium

### M10-6 — Windows, tabs, dialogs and messages
- Branch: `step/m10-6-kit-windows`
- Depends on: M10-5
- Analysis: §8.5
- Scope: *planned, not started: the owner opens it.* Families `Windows`, `Navigation`, `Feedback`. The main window, the loot popup and the small windows; their places converted; badges, chips, bars, tooltips, messages; `Kit.Motion`. Our window code, dialog, snackbar, thin bar and motion are deleted.
- Done when:
  - [ ] A window opens where and as large as before.
  - [ ] One Escape closes one thing.
  - [ ] The popup still works during a raid, with sound and item tooltip. *(in game)*
- Tests: `Tests/test_ui_shell.lua`, `Tests/test_ui_popup.lua`, `Tests/test_config.lua`.
- Docs: wiki pages of the window and of the popup, CHANGELOG.
- Real client: moving and resizing, Escape, fight.
- Suggested model/effort: `sonnet` / high

### M10-7 — Fields, choices and forms
- Branch: `step/m10-7-kit-forms`
- Depends on: M10-6
- Analysis: §8.5
- Scope: *planned, not started: the owner opens it.* Families `Inputs`, `Choices`. The rules form, the personal settings (with `AppearanceForm`), the boxes to copy from. `UI/Widgets/Controls.lua` is deleted.
- Done when:
  - [ ] Each rule and setting is still written and read as before.
  - [ ] What is copied is the same text.
- Tests: `Tests/test_ui_settings.lua`, `Tests/test_export.lua`, `Tests/test_backup.lua`, `Tests/test_ui_about.lua`.
- Docs: wiki **Settings**, **Export**, CHANGELOG.
- Real client: typing, selecting and copying.
- Suggested model/effort: `sonnet` / high

### M10-8 — Tables, lists and cards
- Branch: `step/m10-8-kit-tables`
- Depends on: M10-7
- Analysis: §8.5, ADR 0014
- Scope: *planned, not started: the owner opens it.* Families `Data`, `Content`. Every table and list, and the raid cards. `DataTable` is deleted. Names keep their surname.
- Done when:
  - [ ] Each table has the same columns, order and full names in the tooltip.
- Tests: `Tests/test_ui_roster.lua`, `Tests/test_ui_credits.lua`, `Tests/test_ui_council.lua`, `Tests/test_ui_ml_session.lua`, `Tests/test_history.lua`, `Tests/test_names.lua`.
- Docs: wiki pages whose tables change, CHANGELOG.
- Real client: scrolling, long names, 40 raiders.
- Suggested model/effort: `sonnet` / high

### M10-9 — No copy left
- Branch: `step/m10-9-kit-no-copy`
- Depends on: M10-8
- Analysis: §8.2
- Scope: *planned, not started: the owner opens it.* What is left of `UI/Theme.lua`, `UI/Assets.lua` and `UI/Widgets.lua` is deleted or kept as ours with its reason; the pictures drawn again with the new look, for CurseForge, the READMEs and the wiki; a last look for anything that repeats a component of the kit. Memory measured again.
- Done when:
  - [ ] No file here does what a component or a tool of the kit does.
  - [ ] The previews are seen by the owner.
- Tests: the `test_ui_*` files; the whole suite before the release, if the owner says yes.
- Docs: analysis §8.2, CLAUDE.md, READMEs, CHANGELOG.
- Real client: every page once, then the release.
- Suggested model/effort: `sonnet` / medium
