# 0016. One door to write the ledger

- Status: Accepted by the owner
- Date: 2027-01-02 (step M11-1)

## Context

The ledger is a log of events that are never changed or deleted. What an event needs besides its own content is always the same: who writes it, when, in which season, and whether the writer's rank allows it. Eleven files of `App/` each built their own permission gate, four their own way to open the ledger for writing, and each picked a clock.

Two mistakes came from it. Both were invisible to the tests, which wrote the ledger by hand.

- The loot session has a clock of its own, the seconds since the client started, for its timers. It used the same clock for what it wrote ([#96](https://github.com/Finland6738/finland-dragon-credit-points/issues/96)). An award came before every night, so it belonged to none, and the guild's own table of permissions was not applied to it.
- The roster passed nothing where the domain expects the guild's rules ([#103](https://github.com/Finland6738/finland-dragon-credit-points/issues/103)). Who joined late started with the average credits, not with the fewest.

Up to 1.0.5 nobody could write the ledger on WoW Forever ([ADR 0014](0014-names-of-players-without-realms.md)), so the next version is the first whose mistakes would stay for ever.

## Decision

`App/LedgerWriter.lua` is the only file of `App/` that writes the ledger. A caller gives the ledger and the content of the event; the writer adds the rest, and a caller cannot choose it.

| What | Where it comes from |
|---|---|
| Author | The player |
| Time | The server's time |
| Season | The open one, for what happens in a season |
| Permission | The gate of `App/PermissionService.lua`, as before |
| How a late joiner starts | The rules in force, for the three writes that bring a player into the pool. The preview reads them from the same function |

- **The rules of each event stay in the domain.** The writer calls the functions that were there; their signatures do not change. `Domain/SessionFSM.lua` writes its award itself, so it receives the gate and a function that gives the time and the open night.
- **The session keeps its own clock for the timers.** Only what it writes changes.
- **The award names its night** (`night`, in `ITEM_AWARDED` and `LEGENDARY_PROJECT_PAID`). The field is optional. Version 1.0.5 already reads it in an award and ignores it in the other event; the messages do not change form.
- **A time that is not a date is refused.** Anything before September 2001 is not one; a client's uptime would get there after 31 years. The check is in the writer's gate, so it covers the award too.
- **A merge is not a write.** The officers' sync and a restore take what others wrote, with the time they gave it.
- **A test reads the sources**: no other file of `App/` or `UI/` builds a gate, appends to the ledger or signs an event.

## Alternatives considered

| Alternative | Why not |
|---|---|
| Correct only the two mistakes | The next service would pick its clock again |
| Refuse the time in `Ledger.Append` | The domain takes the time it is given, and some 45 test files write with small numbers as time. The gate covers every write of the addon without touching them |
| The writer checks the permission of every write before building the event | The gate already judges the event itself. `LedgerWriter.Ready` stays for the windows, which must know before |
| Repair the events already written | See below |

## Consequences

- An award made during a night is in that night in the credits table, the history and the site's file, and the guild's own permissions apply to it.
- A new write is one line in the writer's table.
- **Events already written stay as they are.** On WoW Forever there are none. On a client with realms, awards of 1.0.5 or earlier keep counting in the totals and belong to no night, and who joined late keeps the credits written then. It can still be changed: the events have all that a later correction needs ([analysis §13](../ANALISI.md#13-domande-aperte)).
- Not verified in the game: the award, its night and its date in the history, and how far the server time of two clients may differ. An award names its night, so a small difference does not move it.
