# 0013. Which modules of AzerothLib this addon takes, and version 0.6.0

- Status: Accepted by the owner. Bus, Comm and Timers are in use from `v0.6.0`; Store is accepted and not built yet
- Date: 2026-12-31 (chore/azerothlib-0-6-0)

## Context

[ADR 0012](0012-network-base-from-a-shared-library.md) took three modules of [AzerothLib](https://github.com/Finland6738/azeroth-lib) at `v0.1.0`. The library is now at `v0.6.0` and has eight modules, whose names are kept from `v0.5.0` on. Two questions: whether to raise the version, and which of the other five modules replace code of this addon.

The three modules in use kept their names, arguments and results since `v0.1.0`, so no code of the addon has to change. The one that behaves differently is Comm. No release of this addon has the library yet: 1.0.5 is still on the old code.

## Decision

`.pkgmeta` names `v0.6.0`. The modules:

| Module | Taken | Why |
|---|---|---|
| Bus | **yes**, in use | [ADR 0012](0012-network-base-from-a-shared-library.md) |
| Comm | **yes**, in use | [ADR 0012](0012-network-base-from-a-shared-library.md); what changed is [below](#what-changes-with-the-comm-of-v060) |
| Timers | **yes**, in use | [ADR 0012](0012-network-base-from-a-shared-library.md) |
| Store | **yes**, not built yet | It opens saved data with a schema number, whole or not at all, and leaves newer or damaged data as it was. It will work under AceDB, which stays. The owner wants it now: nobody has used this addon yet, so the risk for saved data is low now and would grow later |
| Safe | no | `Core/Compat.lua` does the same work. It answers `restricted` also from the words of an error, and asks `issecrettable` where Safe asks `canaccesstable`: to keep the same answers, most of our code would have to stay |
| Client | no | Its key of a guild without a realm is `/<guild>`; ours is `Forever/<guild>`, and it is saved. It also notices about two seconds later that the player has left a guild |
| Report | no | It would change the text of `/fdcp debug` and hide less: ours takes every quoted text out of an error |
| Jobs | no | This addon has no long work to cut into slices; the library's own ADR 0011 says so too |

The folder `Libs/AzerothLib` holds the whole repository at the tag, as for the other libraries. `embeds.xml` loads only the modules in use.

### The plan

One step at a time, each with its own pull request:

1. the version `v0.6.0` and this decision (this step);
2. Store under AceDB;
3. a checklist for the game, because this addon has never run there with the library.

Left out on purpose: open issues, improvements, new features, any refactoring the port does not need, and a release.

## What changes with the Comm of v0.6.0

Read in the code of the module, and tried offline with this addon.

- **A few pieces at a time.** Comm gave ChatThrottleLib all the pieces of a message at once. Now ChatThrottleLib holds at most **four** pieces of the addon's prefix, all of one priority; the next one goes when one is answered. Outside instances whispers have four of their own; in an instance they normally share the four of the rest.
- **The most urgent first.** An urgent message no longer waits behind a long one of another priority, only for the pieces already handed over. Messages of one priority take turns between distributions, and inside one distribution leave in the order they were given.
- **A long `BULK` message may take longer** while more urgent ones leave. This is the credits table and the officers' ledger here. After ten seconds without a turn, what waits gets one piece in four, so it normally goes on; with very many messages at once it can still stop for two minutes and end as `stalled`.
- **`stalled` has a narrower meaning.** It is told when a message has begun and then nothing of it is answered for 120 seconds (Comm looks every 15). A message that waits for its first turn is not `stalled`, however long that takes. After `stalled` the rest of the message does not leave: only the pieces already handed over, four at most, still may. Before, all of it could.
- **The bytes on the wire are the same.** `Tests/test_wire_compat.lua` still passes against 1.0.5, in both directions.

[ADR 0012](0012-network-base-from-a-shared-library.md) says that a message never waits in Comm. That needs precision. No message waits there for *another long one to end*: that is still the work of `Net/Transport.lua`. But a message already handed over may now wait in Comm **for its turn**. Before, it waited in ChatThrottleLib. In both places the queue of this addon cannot reach it: a lockdown, a lifetime, a change of guild or the outbox saved at logout do not apply to it any more. So nothing is lost that was there before, and `Net/Transport.lua` changes only in its comments.

## Alternatives considered

- **Stay at `v0.1.0`.** Nothing to check again, but an urgent message can wait for minutes behind a long one, and Store does not exist there.
- **`v0.5.0`.** The three modules in use are the same files there. `v0.6.0` adds only to Jobs, which is not loaded, so the newer tag costs nothing and is the one the next step starts from.
- **Take all eight modules.** One vocabulary for every addon of the owner, but three of them would change what a player sees or what is saved, and one has nothing to do here.

## Consequences

- No change in the behaviour of this addon's own code. With only the tag changed, the full offline suite passed as with `v0.1.0` (1802 of 1802).
- A newer tag is still a normal pull request that changes `.pkgmeta`.
- **None of this was seen in the game with this addon**: neither the library, nor the new order of the messages, nor receiving from another client. The three modules, the same files as in `v0.5.0`, passed the library's own check on WoW Forever with one client on 2026-12-27.
