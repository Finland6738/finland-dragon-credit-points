# Project decisions (ADRs)

The architecture and method decisions of Finland Dragon Credit Points, one per file, in the [MADR](https://adr.github.io/madr/) format in English: **context**, **decision**, **alternatives considered**, **consequences**.

They record *why* the project is built a certain way. A decision that changes is not rewritten: a new ADR supersedes it, and the old one moves to the "superseded" status. The functional and technical analysis is in [docs/ANALISI.md](../ANALISI.md) (Italian).

## Index

| No. | Decision | Status |
|---|---|---|
| [0001](0001-git-flow-and-automated-shipping.md) | Git flow, CI and automated shipping of roadmap steps | accepted |
| [0002](0002-github-wiki-generated-from-docs-wiki.md) | The GitHub wiki: a bilingual user manual generated from `docs/wiki/` | accepted |
| [0003](0003-documentation-languages.md) | Documentation languages: English, Italian, or both | accepted |
| [0004](0004-interface-style-of-the-community-site.md) | The interface follows the community site's style | accepted |
| [0005](0005-officer-ledger-sync.md) | Officer ledger sync: pull by heads, gate per event, vouching for unknown authors | accepted |
| [0006](0006-read-only-credits-snapshot.md) | Read-only credits for members: an officer's snapshot, newest ledger wins | accepted |
| [0007](0007-backup-and-season-compaction.md) | Backup by merge, guild-wide season compaction with tombstones | accepted |
| [0008](0008-automatic-upgrade-badge.md) | An automatic upgrade badge by quality tier, against the gear of the fight | accepted |
| [0009](0009-public-read-only-api.md) | A public read-only API for other addons | accepted |
| [0010](0010-self-reported-transient-readiness.md) | Raid readiness is self-reported and transient | accepted |
| [0011](0011-roster-requests-and-direct-additions.md) | Roster requests over GUILD, direct additions, the raid group without a declaration | accepted |
| [0012](0012-network-base-from-a-shared-library.md) | The bus, the timers and the base of the network code come from a shared library | accepted, amended by 0013 |
| [0013](0013-which-modules-of-azerothlib.md) | Which modules of AzerothLib this addon takes, and version 0.6.0 | accepted |
| [0014](0014-names-of-players-without-realms.md) | How the names of players are written, shown and given on a client without realms | accepted |
| [0015](0015-the-kit-enters-fetched-not-loaded-and-not-shipped.md) | The kit enters: fetched at a tag, not loaded and not shipped | accepted |
| [0016](0016-one-door-to-write-the-ledger.md) | One door to write the ledger | accepted |
| [0017](0017-an-award-names-who-pays-and-who-won.md) | An award names who pays and who won, and only the roster rolls | accepted |
| [0018](0018-the-roster-changes-with-events-read-in-one-order.md) | The roster changes with events read in one order | accepted |
