# M9 — The shared library (AzerothLib)

**Goal:** the code that FDCP shares with the owner's other addons comes from [AzerothLib](https://github.com/Finland6738/azeroth-lib), and the old code leaves. Which modules, and why, is in [ADR 0013](../adr/0013-which-modules-of-azerothlib.md).

**Exit criterion:** the [checklist](../checklists/azerothlib.md) passes in the real client, and the release that carries the library is with the players.

**Where it stands (2027-01-01).** `.pkgmeta` names `v1.0.0`, the latest. *Bus*, *Comm*, *Timers* and *Store* are in the code (M9-1). No release has them yet (1.0.5 is still on the old code) and nothing was seen in the game. **M9-2, M9-3 and M9-4 are written here only: none is started.**

## The order

Decided by the owner on 2027-01-01. The steps below wait for the first line **and for the owner's go**: until then a session skips them.

1. The interface kit enters FDCP, after Threatwarden, Accord and Unspoken ([M10](M10-the-kit.md)): M10-1 is done, and **M10-2 to M10-9, the new look, come before the lines below** (the owner's answer, 2027-01-01).
2. M9-2, M9-3 and M9-4.
3. The whole test suite, once, with the code finished, at an hour the owner chooses.
4. The checklist in the game (M9-5).
5. The release. None comes out before the new look, unless a defect that players feel asks for one.

**Changed the same day, accepted by the owner:** such a defect exists, so the first part of [M11](M11-architecture.md#the-order) and its release of corrections come before line 1, and the checklist is run for that release too. The second part of M11 comes between lines 2 and 3.

Installing in the game folder and the release each need their own yes.

## Steps

### M9-1 — Bus, Comm, Timers and Store
- Branch: `step/m9-1-library-modules`
- Depends on: –
- Scope: the four modules replace the copies kept here. It was done before this page, in several pull requests with other branch names.
- Done when:
  - [x] The four modules are loaded from the tag in `.pkgmeta`, and the code they replace is gone.
  - [x] The messages are the same bytes as in 1.0.5, and each version opens the saved data of the other (offline).
  - [x] `v1.0.0` is taken.
- Tests: `Tests/test_wire_compat.lua`, `Tests/test_transport.lua`.
- Docs: ADR 0012, ADR 0013, CHANGELOG.
- Real client: M9-5.
- Suggested model/effort: `opus` / high

### M9-2 — *Safe* for the values the game hides *(owner)*
- Branch: `step/m9-2-safe-values`
- Depends on: M9-1, the kit, the owner's go
- Scope: *Safe* only to recognise a secret value and to copy a table. `Core/Compat.lua` does not ask `canaccesstable`, so a table the game does not let us read could raise while it is copied. Our own question `issecrettable` stays, because *Safe* does not ask it. The rest of `Core/Compat.lua` stays: its answers are not those of *Safe*.
- Done when:
  - [ ] A table that cannot be read raises nothing and counts as secret; every other answer is as before.
  - [ ] ADR 0013 says *Safe*: in part, and why.
- Tests: the tests of Compat, with a case for a table that cannot be read.
- Docs: ADR 0013, `docs/third-party.md`, CHANGELOG.
- Real client: none of its own; the checklist covers it.
- Suggested model/effort: `sonnet` / high

### M9-3 — The time limits of the performance test *(owner)*
- Branch: `step/m9-3-perf-clock`
- Depends on: the kit, the owner's go
- Scope: `Tests/test_perf.lua` measures with the simulated clock, which stands still, so its limits always pass. It measures with a real one. It is not a module of the library: it comes here because its numbers say whether *Jobs* is ever needed.
- Done when:
  - [ ] A piece of work made slow on purpose fails the test.
  - [ ] The limits hold on a loaded computer.
- Tests: `Tests/test_perf.lua`.
- Docs: CHANGELOG.
- Real client: –
- Suggested model/effort: `sonnet` / medium

### M9-4 — Two issues read again *(owner)*
- Branch: `step/m9-4-issues-again`
- Depends on: M9-1, the kit, the owner's go
- Scope: [#169](https://github.com/Finland6738/finland-dragon-credit-points/issues/169) (a schema that is not a number) and [#201](https://github.com/Finland6738/finland-dragon-credit-points/issues/201) (errors in repeated work and in the events). *Store* and *Timers* seem to have solved the first and half of the second.
- Done when:
  - [ ] A test shows what is solved; what is solved is closed, and what is left is said in the issue.
- Tests: one case for each issue.
- Docs: CHANGELOG if something changes.
- Real client: –
- Suggested model/effort: `sonnet` / medium

### M9-5 — The checklist in the game *(owner)*
- Branch: `step/m9-5-in-game`
- Depends on: M9-2, M9-3, M9-4, the whole suite
- Scope: the owner runs [`docs/checklists/azerothlib.md`](../checklists/azerothlib.md): about fifteen minutes alone, and a second player for the messages and the names.
- Done when:
  - [ ] The results are written in the checklist. *(in game)*
- Tests: –
- Docs: the checklist.
- Real client: all of it.
- Suggested model/effort: `sonnet` / low

## Only if the game shows the need

- **The queue wakes as soon as a restriction ends** ([#186](https://github.com/Finland6738/finland-dragon-credit-points/issues/186)), with `Client.Listen`. Medium risk: it touches the rules of sending.
- **The long calculations over several frames**, with *Jobs*. With 20 nights and 40 players, outside the game and on a loaded computer: attendance 63 ms, backup 63 ms, the site's file 44 ms, the credits table 25 ms. The code now expects the results at once.

*Client* for the keys and the names, *Safe* in place of the whole `Core/Compat.lua`, *Report*, and a queue inside *Comm* stay out: they would change what is saved, what is sent or what the player reads.
