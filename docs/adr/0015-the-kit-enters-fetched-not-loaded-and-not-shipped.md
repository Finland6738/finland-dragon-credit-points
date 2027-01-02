# 0015. The kit enters: fetched at a tag, not loaded and not shipped

- Status: Accepted by the owner
- Date: 2027-01-01 (chore/kit-enters, step M10-1)

## Context

[azeroth-kit](https://github.com/Finland6738/azeroth-kit) (same owner, GPL-3.0) is the common interface (theme, fonts, icons, motion, widgets) and the common development tools (mock client, test runner, checks, release) of the owner's addons. This addon takes it so that a correction is made once and reaches every addon ([the kit's ADR 0001](https://github.com/Finland6738/azeroth-kit/blob/v1.0.0/docs/adr/0001-how-the-kit-reaches-an-addon.md)) and so that they all look the same ([its ADR 0002](https://github.com/Finland6738/azeroth-kit/blob/v1.0.0/docs/adr/0002-one-look-for-the-whole-family.md)); the copies here are the oldest of the family.

On 2027-01-01 the owner chose to add `v1.0.0` to every addon and to write the plan of the refactor, without starting it. The plan is milestone [M10](../roadmap/M10-the-kit.md).

## Decision

1. `.pkgmeta` names `FinlandDragonCreditPoints/Libs/AzerothKit` at the tag `v1.0.0`, like the libraries. The copy is fetched, never committed and never edited. Raised to `v1.1.0`, then `v1.2.0`, on 2027-01-02 (point 7).
2. `tools/kit.py` is the exact copy of the kit's file at that tag, and `kit.toml` says what differs here (name, prefix `FDCP`, folder, TOC files, languages).
3. **One fetcher:** `python tools/kit.py fetch` takes the libraries and the kit. `tools/fetch_libs.py` stays as a door to it, because the documents and the test runner call it, and as the reading of the list that `tools/check_package.py` uses. Two fetchers would delete each other's folders.
4. **Nothing loads the kit** until the refactor: no TOC and no `embeds.xml` names it.
5. **It stays out of the package:** about 13 MB of files that the game would not use. The `ignore:` list of `.pkgmeta` names its folder and `kit.toml`. `tools/check_package.py` fails when the kit would ship or be loaded, and when an entry of `ignore:` has a slash or a comment at its end, because the packager then leaves nothing out.
6. `tools/ship_step.py` runs `kit.py check` with the local checks. `tools/install_addon.py` copies without what `ignore:` names, so an installed addon is what the package would hold.
7. **From now on every release of the kit comes here** (the kit's ADR 0001, points 13 to 15): one pull request that raises the tag with `python tools/kit.py raise <tag>`. The owner's yes for the tag of the kit covers it. If the tests or the checks do not pass with it, the addon stays on the old tag and the owner is told.

## Alternatives considered

- **Load it now.** About 1.2 MB of memory for the player, for something nothing uses yet.
- **Ship it unloaded.** The download would grow by about 13 MB for nothing.
- **Wait for the refactor to add it.** The owner asked to add it now; and the fetch, the check of the copy and the package rule are proved on their own, before any code depends on them.
- **Keep the two fetchers.** They mark the folders in different ways, and each would throw away what the other brought.

## Consequences

- The player notices nothing: same files in the package, same memory.
- The development tools that fetch need **Python 3.11 or later** (before: 3.9), so the manual's page of the installation from source says so.
- The first fetch downloads the libraries once more. The kit takes about 28 MB on a developer's disk (its documents, tests and gallery too).
- The kit's own checks (`check-addon`, `check-docs`) are **not** run yet: they would report things that the refactor changes ([M10](../roadmap/M10-the-kit.md)).
- The packager was not run for this step. The same `ignore:` rule was tried with it in Azeroth Threatwarden, the first addon that took the kit.
