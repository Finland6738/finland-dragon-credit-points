# M11 — The architecture

**Goal:** each thing is done in one place. One door writes the ledger, one object tells the loot session what it needs to know, the windows ask the services and never the rules, and a test keeps it so.

**Exit criterion:** the test of the layers passes with an empty list of exceptions, and the first part is in a release.

**Where it stands (2027-01-01).** Written at the owner's request. **M11-1, M11-2, M11-2b and M11-3 are done offline (2027-01-02, [ADR 0016](../adr/0016-one-door-to-write-the-ledger.md), [ADR 0017](../adr/0017-an-award-names-who-pays-and-who-won.md) and [ADR 0018](../adr/0018-the-roster-changes-with-events-read-in-one-order.md)); the other steps wait for the owner's go.** Until then a session skips them.

## What is there today

Measured on `bc77d2a`. The layers are sound and stay ([analysis §8.1](../ANALISI.md#8-architettura)): the domain never calls the game, the game has one door (`Core/Compat.lua`), the ledger is a log of events. **Nothing is rewritten from zero.** What is missing is between the layers:

| Today | What it caused |
|---|---|
| Ten files of `App/` build their own permission gate, four their own way to open the ledger for writing, and each picks a clock by itself | The session picked the wrong clock: awards carry the seconds since the client started ([#96](https://github.com/Finland6738/finland-dragon-credit-points/issues/96)) |
| `SC:Env()` gives the session the ledger and the gate, not the credits of a main, nor the nights played. `Roster.CreditHolder` has no caller | An alt rolls with 0 credits ([#95](https://github.com/Finland6738/finland-dragon-credit-points/issues/95)); "credits per night" ranks by credits ([#109](https://github.com/Finland6738/finland-dragon-credit-points/issues/109)) |
| The roster gives `nil` in place of the guild's rules | Who joins late enters at the average ([#103](https://github.com/Finland6738/finland-dragon-credit-points/issues/103)) |
| 21 of the 32 files of `UI/` name a module of `Domain/`; five of `Net/` name a service of `App/`; `App/SettingsController.lua` names windows | The same question is answered in several places, and nothing stops the next one |
| Four files are over 1000 lines: `Core/Compat.lua` (1739), `Net/Protocol.lua` (1213), `Domain/SessionFSM.lua` (1198), `UI/Windows/MLSession.lua` (1097) | Hard to read and to test in pieces |

The tests did not see the first three: they write the ledger by hand, or call the domain with values the app never gives.

## The patterns, and where each one is used

Only where it removes something of the table above. A pattern with no defect behind it is not added.

| Pattern | Here | Step |
|---|---|---|
| Ports and adapters | There already: `Domain/` is pure, `Adapters/` and `Compat` touch the game. The test of the layers makes it a rule | M11-5 |
| Gateway: one door for the writes | `App/LedgerWriter.lua`: author, server time, open season and gate, in one place | M11-1 |
| Context object | `App/SessionContext.lua`: what the session needs, built once, with every main already resolved | M11-2 |
| Presenter | The boards that exist (`SessionBoard`, `PopupBoard`) give a window values ready to show; the other windows get the same | M11-6 |
| Dependency inversion | `Net/` and `App/` receive a function, or send an event on `ns.Bus`, in place of naming a layer above | M11-6 |
| Facade | `ns.Compat` and `ns.Protocol` keep their names and functions, with smaller files behind | M11-7 |
| State machine with a handler per state | `SessionFSM` keeps its inputs, answers and saved form | M11-8 |

## The order

Accepted by the owner on 2027-01-01. It changes one thing of [M9](M9-azeroth-lib.md#the-order) and [M10](M10-the-kit.md#m9-and-m10-which-comes-first): a release of corrections comes out before the new look.

1. **Part one, before the kit:** M11-1, M11-2, M11-2b, M11-3, then the release of corrections (M11-4).
2. M10-2 to M10-9, at the turn of FDCP.
3. M9-2 to M9-4.
4. **Part two, after the kit:** M11-5 to M11-8. Not before, because M10 makes the windows and the test runner again, and M9-2 touches `Compat`.
5. The whole suite once, the game, the release.

**Why part one cannot wait.** Up to 1.0.5 nobody could write the ledger on WoW Forever, because players there had no name ([ADR 0014](../adr/0014-names-of-players-without-realms.md)). So no guild has wrong data today. The next version can write, and its events are never changed or deleted: with the defects above inside, the first real night would write wrong awards for ever. For the same reason the questions of #95, #96 and #103 on the data *already written* ask for nothing now.

## Rules

1. One step, one pull request. What a step replaces is deleted in the same pull request.
2. A step of part two changes nothing the player sees, no message on the wire and no byte of the saved data. A step that must do it says so first.
3. The test that fails today is written first, and it goes **through the controller**, never straight into the ledger.
4. No new global, no class library: plain Lua tables, as today.

## Steps

### M11-1 — One door to write the ledger *(owner)*
- Branch: `step/m11-1-ledger-writer`
- Depends on: the owner's go
- Analysis: §8.1, §8.3
- Scope: `App/LedgerWriter.lua` fills the author, the server time, the open season and the gate, and calls the writers of the domain. The controllers and services use it, and their own gates, writers and clocks for the ledger are deleted. The session keeps its own clock for the timers and gets the server time for what it writes, with the open night in the award. The roster gives the rules in force to its four ways in. The writer refuses a time that is not a date (in its gate, not in `Ledger.Append`: the domain takes the time it is given, and its tests write with small numbers); a merge still takes what others wrote. Issues [#96](https://github.com/Finland6738/finland-dragon-credit-points/issues/96) and [#103](https://github.com/Finland6738/finland-dragon-credit-points/issues/103).
- Done when:
  - [x] No file of `App/` outside the writer builds a gate or picks a clock for the ledger.
  - [x] An award of an open night is found in that night by the credits table, the history and the site's file.
  - [x] With the Patto rules and a pool of 0, 4 and 8, each of the four ways in gives 0 credits, and the preview says the same.
  - [ ] The award, its night and its date show in the history. *(in game)*
- Tests: `Tests/test_ledger_writer.lua` (new), `Tests/test_session_controller.lua`, `Tests/test_roster_join.lua`, `Tests/test_ledger.lua`, `Tests/test_history.lua`, `Tests/test_site_export.lua`.
- Docs: an ADR (one door for the writes), analysis §8.1, CHANGELOG, the wiki pages of the credits and of the history if what they say changes.
- Real client: an award, its night and its date in the history.
- Suggested model/effort: `opus` / high

### M11-2 — What the session knows *(owner)*
- Branch: `step/m11-2-session-context`
- Depends on: M11-1, the owner's answer on players outside the pool
- Analysis: §3.4, §4.1, §8.1
- Scope: `App/SessionContext.lua` takes the place of `SC:Env()`: credits and nights of each character, read from its main; rules, season, open night, gate and both clocks. The award charges the main and keeps the character that won in a field of its own. Who is outside the roster cannot roll (the owner's answer), and the master looter sees their names before the start. Issues [#95](https://github.com/Finland6738/finland-dragon-credit-points/issues/95) and [#109](https://github.com/Finland6738/finland-dragon-credit-points/issues/109).
- Done when:
  - [x] A linked alt is ranked with the credits of its main, and the main pays.
  - [x] "Credits per night" ranks by credits divided by the nights played.
  - [x] The popup of the player and the window of the master looter show the same credits.
  - [x] A player outside the roster cannot roll, and both sides read why; added during the session, they can.
  - [ ] A raid with an alt and a player outside the roster. *(in game)*
- Tests: `Tests/test_session_context.lua` (new), `Tests/test_session_controller.lua`, `Tests/test_session_fsm.lua`, `Tests/test_sim_boss.lua`.
- Docs: [ADR 0017](../adr/0017-an-award-names-who-pays-and-who-won.md), analysis §3.4, §4.1, §8.1 and §13, wiki **Loot Rules**, **Master Looter Guide**, **Rolling for Loot** and **Roster and Nights**, CHANGELOG.
- Real client: a raid with a linked alt that wins (the main pays, the alt receives the item); a player outside the roster, who reads why in the popup; then an officer who is not the master looter adds them with the round open, and they roll.
- Suggested model/effort: `opus` / high

### M11-2b — Change the roster *(owner)*
- Branch: `step/m11-2b-change-roster`
- Depends on: M11-2
- Analysis: §3.4, §6, §8.3, §13
- Scope: the owner's words: "the roster must be editable when there are changes". An officer, from the **Roster** window and also with a night open, corrects a member's class, specs, days and note; takes a member out of the roster and back; unlinks an alt linked by mistake, with a new event that only officers may write. An officer also changes a player's main. The owner's answer of 2027-01-02 on the credits: **"Riparte come nuovo"** (they start again as new). The new main joins like any new player, with the guild's late-joiner rule; no credits move and no adjustment is written. The old main leaves the roster (inactive), its past stays as it is, and if it comes back as a main it has the credits it left with. Defaults that can be changed: the officer may then link the old main as an alt of the new one, and it uses the new main's credits; only who may manage the roster (`roster.manage`) changes a main; the confirmation shows the credits before and after. Two checks of `Domain/Members.lua` refuse this today: an alt cannot join as a main while it is linked (`IS_ALT`), which is the most common change, and a member cannot be linked as an alt, also when inactive (`ALT_IS_MAIN`). An item whose roll is open keeps the mains it was opened with ([ADR 0017](../adr/0017-an-award-names-who-pays-and-who-won.md)). Issue [#140](https://github.com/Finland6738/finland-dragon-credit-points/issues/140).
- Done when:
  - [x] An officer corrects a member's class, specs, days and note, and the ledger says who did it.
  - [x] A member taken out cannot roll from the next roll; taken back, they can, with the credits they had.
  - [x] An alt unlinked by an officer no longer uses the credits of that main; what it won stays charged as written.
  - [x] A client of 1.0.5 ignores the new event and keeps reading the ledger.
  - [x] After a change of main the new main has the credits of a late joiner (the fewest of the roster in the Patto preset), the old one is inactive with its past untouched, and no adjustment is in the ledger.
  - [x] The confirmation of a change of main shows the credits before and after, and the old main, linked as an alt, uses the credits of the new one.
  - [ ] The changes reach the master looter with a session open. *(in game)*
- Tests: `Tests/test_roster_changes.lua` (new), `Tests/test_roster.lua`, `Tests/test_roster_join.lua`, `Tests/test_ledger_writer.lua`, `Tests/test_session_context.lua`, `Tests/test_wire_compat.lua`, `Tests/test_ui_layout.lua`.
- Docs: [ADR 0018](../adr/0018-the-roster-changes-with-events-read-in-one-order.md), analysis §3.5, §6, §8.3 and §13, wiki **Roster and Nights**, **Loot Rules** and **Quick Start for Officers**, CHANGELOG.
- Real client: a correction and an unlinked alt during a night, seen by another officer.
- Suggested model/effort: `opus` / high

### M11-3 — The bank and the disenchanter *(owner)*
- Branch: `step/m11-3-bank-disenchanter`
- Depends on: M11-2
- Analysis: §3.4, §3.8, §10, §13
- Scope: *Bank* and *Disenchant* never give the item to the winner of the rules. Without a character set they are off, with the reason. The owner's answer of 2027-01-02 on where the two characters are set: **"Ogni serata, dal ML"** (each night, by the master looter). So they are chosen in **Loot › Session** among who is in the raid, last one night, survive a `/reload`, and are neither in the guild's rules nor an event of the ledger; the two fields leave the rules, and older rules stay readable. Issue [#110](https://github.com/Finland6738/finland-dragon-credit-points/issues/110). It is not architecture: it is here because it writes a wrong award, like the two steps before it.
- Done when:
  - [x] The master looter chooses the two characters before the first boss or during the night, also with a session open; each night starts with nobody chosen.
  - [x] Without a character set, no award is written and the master looter reads why; an item the rules send there waits, also in the automatic mode.
  - [x] With one, the award goes there at no cost, and the delivery and the line in `/raid` name that character.
  - [x] If the character leaves the raid, the master looter is told and it counts as not set until it is back.
  - [ ] The choice in the window, and an item handed to the character chosen. *(in game)*
- Tests: `Tests/test_night_receivers.lua` (new), `Tests/test_session_fsm.lua`, `Tests/test_priority.lua`, `Tests/test_boe.lua`, `Tests/test_legendary.lua`, `Tests/test_rules.lua`, `Tests/test_ui_ml_session.lua`, `Tests/test_ui_layout.lua`, `Tests/test_wire_compat.lua`.
- Docs: wiki **Loot Rules**, **Master Looter Guide** and **Commands**, CHANGELOG.
- Real client: the choice in the window.
- Suggested model/effort: `sonnet` / high

### M11-4 — The release of corrections *(owner)*
- Branch: `step/m11-4-corrections-release`
- Depends on: M11-1, M11-2, M11-2b, M11-3
- Scope: a release of `main` with the look of today. It also carries the shared library and the names without realms, which no release has and nobody has seen in the game: so [the checklist](../checklists/azerothlib.md) comes first, with one award and one alt added to it. The suite, the install in the game folder and the release each need their own yes.
- Done when:
  - [ ] The results of the checklist are written in it. *(in game)*
  - [ ] The release is out, and its notes say what was not seen in the game.
- Tests: the whole suite, if the owner says yes.
- Docs: `docs/RELEASING.md` is followed; READMEs, wiki **About**, CHANGELOG.
- Real client: the checklist.
- Suggested model/effort: `sonnet` / medium

### M11-5 — The test of the layers *(owner)*
- Branch: `step/m11-5-layers-test`
- Depends on: M10-3, the owner's go for part two
- Analysis: §8.1
- Scope: a test reads which module each file names and fails when a lower layer names a higher one, or a window names the rules. What breaks it today is a written list that may only get shorter. The fixed tables of `Data/` are allowed everywhere. It runs with the local checks.
- Done when:
  - [ ] A wrong line added on purpose fails the test, with the file and the layer in the message.
  - [ ] The list of exceptions holds only what is there today.
- Tests: the new one.
- Docs: an ADR (the layers and who may name whom), analysis §8.1, CLAUDE.md, CHANGELOG.
- Real client: –
- Suggested model/effort: `sonnet` / high

### M11-6 — The windows ask the services *(owner)*
- Branch: `step/m11-6-windows-ask-services`
- Depends on: M11-5, M10-9
- Analysis: §8.1
- Scope: each window takes what it shows from a service or a board of `App/`. `Net/` receives what it needs when the addon starts. `App/SettingsController.lua` sends an event in place of naming windows. If it is too large for one pull request it is divided by window, with a letter.
- Done when:
  - [ ] The list of exceptions of M11-5 is empty.
  - [ ] Every page shows the same as before.
- Tests: the `test_ui_*` files, `Tests/test_sync.lua`, `Tests/test_snapshot.lua`.
- Docs: analysis §8.1, CHANGELOG.
- Real client: every page once.
- Suggested model/effort: `sonnet` / high

### M11-7 — `Compat` and `Protocol` in smaller files *(owner)*
- Branch: `step/m11-7-split-compat-protocol`
- Depends on: M11-5, M9-2
- Analysis: §8.1, §8.4
- Scope: `Core/Compat.lua` by subject (names, items, group and ranks, chat, loot and trade, calendar), `Net/Protocol.lua` in presence and session. Callers do not change.
- Done when:
  - [ ] The same functions exist, and the messages are the same bytes.
  - [ ] No file of the two is over 600 lines, or the reason is written.
- Tests: `Tests/test_compat.lua`, `Tests/test_wire_compat.lua`, `Tests/test_protocol_session.lua`.
- Docs: analysis §8.1, CHANGELOG.
- Real client: loading, and `/fdcp debug`.
- Suggested model/effort: `sonnet` / high

### M11-8 — The session and its window in smaller files *(owner)*
- Branch: `step/m11-8-split-session`
- Depends on: M11-6
- Analysis: §8.1
- Scope: `Domain/SessionFSM.lua` with a handler per state, the proposal and the award on their own; `UI/Windows/MLSession.lua`, as M10 leaves it, by part of the window.
- Done when:
  - [ ] A session saved before the step is resumed after it.
  - [ ] No file of the two is over 600 lines, or the reason is written.
- Tests: `Tests/test_session_fsm.lua`, `Tests/test_session_controller.lua`, `Tests/test_sim_boss.lua`, `Tests/test_ui_ml_session.lua`.
- Docs: analysis §8.1, CHANGELOG.
- Real client: a boss from start to end.
- Suggested model/effort: `opus` / high

## What the owner still decides

Each one has a default that can be changed later.

| Question | Default proposed | Before |
|---|---|---|
| ~~May a player outside the pool roll~~ ([#95](https://github.com/Finland6738/finland-dragon-credit-points/issues/95)) | **Answered on 2027-01-02: no.** The roster must be editable when there are changes: M11-2b | M11-2 |
| ~~What happens to the credits when somebody changes main~~ ([#140](https://github.com/Finland6738/finland-dragon-credit-points/issues/140)) | **Answered on 2027-01-02: they start again as new**, with the late-joiner rule; no credits move | M11-2b |
| ~~Where the bank character and the disenchanter are set~~ ([#110](https://github.com/Finland6738/finland-dragon-credit-points/issues/110)) | **Answered on 2027-01-02: each night, by the master looter**; until they are chosen the two choices are off | M11-3 |

## Left out on purpose

- **A new structure, or an object library.** The layers work, and every event already saved or sent depends on them.
- **The other issues of the review** ([#229](https://github.com/Finland6738/finland-dragon-credit-points/issues/229)). They keep their order; a step above closes only those it names.
- **New features.**
