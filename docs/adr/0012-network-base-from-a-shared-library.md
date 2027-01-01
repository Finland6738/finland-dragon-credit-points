# 0012. The bus, the timers and the base of the network code come from a shared library

- Status: Accepted. Amended by [0013](0013-which-modules-of-azerothlib.md) (2026-12-31): the tag, how Comm hands over the pieces, what `stalled` means
- Date: 2026-12-26 (feat/m1-6-azerothlib)

## Context

Finland Dragon Credit Points started from copies of Azeroth Accord's foundations. The owner has five addons with such copies, and each defect has to be found and fixed in every one of them: the timers of WoW Forever and the crossing of two long messages ([#145](https://github.com/Finland6738/finland-dragon-credit-points/issues/145)) were in more than one.

[AzerothLib](https://github.com/Finland6738/azeroth-lib) (same owner, MIT) is a set of small modules loaded through LibStub next to Ace3: *Bus* (events inside one addon), *Comm* (long addon messages over ChatThrottleLib, in the wire format of AceComm-3.0) and *Timers* (delays and repetitions with a handle that can always be cancelled). This addon is the first to use them.

The wire format may not change: players update on different days, and a raid mixes versions.

## Decision

- **Embedded from a tag.** `.pkgmeta` names the repository at a tag (`v0.1.0` at first, `v0.6.0` with [0013](0013-which-modules-of-azerothlib.md), `v1.0.0` now) as `Libs/AzerothLib`; `embeds.xml`, which both TOC files load, loads the three modules after LibStub and ChatThrottleLib. The folder ships with its own licence. A newer tag is a normal pull request that changes `.pkgmeta`. The modules are never copied or changed here.
- **Bus: the library's own functions, no wrapper.** `ns.Bus` is a bus of the library with `passEvent` (handlers still get the event's name first) and `quietErrors` (a failing handler goes to the addon's log, as before). No code of the addon removed a listener or used the result of `On` and `Emit`, so no caller changed.
- **Timers: the library's own functions, no wrapper.** `ns.Timers:After` and `ns.Timers:Every` replace `Compat.After`, `Compat.NewTimer` and `Compat.NewTicker`, which are removed. About twenty lines changed; a wrapper would have been as long and would have hidden the handle's own functions.
- **Comm: the part below the send queue.** Pieces, the hand-over to ChatThrottleLib, the result and the reassembly are Comm's. `Net/Transport.lua` keeps the queue and every rule of this addon: the gap of each distribution, `RATE`, the waits for lockdown, restriction and encounter, lifetimes, keys, retries, the saved outbox and the guild check. `Codec` and `Protocol` do not change.
- **One place to wait.** Comm can queue long messages for one destination too. This addon never lets it: it gives Comm a message only when it may leave at once, and keeps "one long message at a time for each destination" in its own queue. A message that waited inside Comm would escape the lockdown, its lifetime, the guild check and the outbox saved at logout. This is about waiting for *another message to end*. A message already handed over may wait in Comm for its turn to leave (since `v0.6.0`); before, it waited in ChatThrottleLib, equally out of reach of this queue ([0013](0013-which-modules-of-azerothlib.md)).
- **Keys stay in the queue.** Here a key is one for every destination (`SSYNCQ` is used by a whisper and by the raid); in Comm a key belongs to one prefix, distribution and target. Comm gets none.
- **Order.** A message never passes a waiting one of its own priority to the same destination, as before. The second guarantee of the fix of #145 (after a refused piece, the priority waits) needed to know of the refusal while the other pieces are still leaving; Comm tells it only at the end. So a message of one piece now waits for **every** long message of its own priority to the same destination. It would have left after it in any case, because the order inside one priority is kept below this queue: by ChatThrottleLib, and since `v0.6.0` by Comm before it.
- **AceComm-3.0 is no longer loaded**, only the ChatThrottleLib in its folder. Two receivers on one prefix would deliver each message twice.

## Alternatives considered

- **Keep the copies.** Nothing to learn, but every defect stays to be fixed five times.
- **A thin adapter with the old names (`Off(event, owner)`, `Compat.NewTicker`).** Less to change in the callers, but a second vocabulary for the same thing, to be explained to whoever reads the library's manual.
- **Let Comm own the wait for a busy destination.** Less code here, but messages would wait in two places with different rules.
- **Read the fields of Comm's handle to see a refusal early.** The library does not promise them.

## Consequences

- 1.0.5 and this version understand each other in both directions: the pieces are the same byte for byte. `Tests/test_wire_compat.lua` proves it on `RAID`, `GUILD`, `OFFICER` and `WHISPER` with the real transport of 1.0.5 (`Tests/fixtures/v1.0.5/`) on the real AceComm-3.0.
- Differences in behaviour:
  - a short message queued behind a long one of its own priority leaves when the long one has ended, one for each gap, instead of being handed over with it; until then it can still be replaced, expire or be saved;
  - a message that ChatThrottleLib never answers, of one piece too, fails with the reason `stalled` after 120 to 135 seconds, and its caller is told; before, only the destination of a long one was freed. It is not sent again: it may still leave later. Since `v0.6.0` the 120 seconds count only for a message that has begun to leave, and at most four of its pieces may still leave ([0013](0013-which-modules-of-azerothlib.md));
  - a long message that never ends is forgotten after 120 seconds, and one longer than the codec accepts is dropped while it arrives; at most 128 can be arriving together;
  - an error that a timer's callback repeats goes to the game's error window once, not at every pass.
- The timers start on a client that has no `GetTime`, and on one whose `GetTime` raises or answers a secret value, as those of `Compat` did (since `v0.1.0`). ChatThrottleLib reads it directly, so nothing would be sent there in any case.
- The tests run the real modules. A change of the library reaches this addon only with a new tag in `.pkgmeta`.
- Not verified in the game: this addon with the library, and receiving from another client. The three modules alone passed their own check on WoW Forever with one client (2026-12-27, `docs/checklists/M1.md` of AzerothLib).
