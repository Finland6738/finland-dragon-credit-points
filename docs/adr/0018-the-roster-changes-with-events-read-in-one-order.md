# 0018. The roster changes with events read in one order

- Status: Accepted (a player who changes main starts again as new: decided by the owner; the form of the data: step M11-2b)
- Date: 2027-01-02 (step M11-2b)

## Context

Only who is in the roster rolls ([ADR 0017](0017-an-award-names-who-pays-and-who-won.md)), and the owner added: **"però il roster deve poter essere modificabile se si fanno cambi"** (but the roster must be editable when there are changes). Almost nothing could be changed ([#140](https://github.com/Finland6738/finland-dragon-credit-points/issues/140)): a declaration was locked, no window took a member out, and a link between an alt and its main was for ever. A linked alt could not become a main, and a main could not become an alt, not even once out of the roster.

Asked what happens to the credits of who changes main, the owner said: **"Riparte come nuovo"** (they start again as new).

Events are never changed or deleted. Several officers write at the same time, each on their own client, so the events arrive in any order. Version 1.0.5 must still read the ledger.

## Decision

**One new event, `MEMBER_UNLINKED_ALT{alt, main}`**, with the permission `roster.manage`, like the link. It names the main, so it ends only the link the officer saw.

**A change of main has no event of its own.** It is written as what it is: a join like any other (`MEMBER_JOINED`, with the late-joiner rule), the old main set inactive (`ROSTER_CHANGED`, reason `MAIN_CHANGED`) and, if the officer wants, the old main linked as an alt (`MEMBER_LINKED_ALT`). Everything is checked before the first one is written. No credits move, and no adjustment is written.

**Who is a main and who is an alt is read in the canonical order of the events** (time, author, sequence), in one pass (`Members.State`):

1. The first `MEMBER_JOINED` of a character counts, and it ends the character's own link. The others change nothing.
2. Becoming active or on trial ends the character's own link too: **who plays as a main is never an alt**.
3. A link is ignored when the alt is linked already, when it is a main that plays, or when the main is unknown or of the other faction. A main that is out may be linked.
4. A link to a main that became an alt goes to that one's main. The alts of a main that becomes an alt follow it. So there are no chains.
5. An unlink counts only if it names the main of that moment.

A character may so be a member that is out **and** an alt: as long as the link lasts, it is an alt. Its own credits wait, and count again if it comes back as a main.

**Who is out is not in the basis of who joins late.** With "the fewest credits" the newcomer takes the place of the last one in the queue, and who left holds no place. In a change of main the old main still counts: until that moment it held its place.

**The past stays.** An award names the main that paid, so a link or an unlink never moves credits. Attendance reads who was in the roster *at that moment*, not today's status. An absence penalty is not proposed for who is out of the roster when it is proposed.

**Who is out does not come back as new.** Their request to join is refused (`INACTIVE`), and an officer takes them back with the credits they had. Otherwise leaving and joining would be a way to reset the credits.

## Alternatives considered

| Alternative | Why not |
|---|---|
| An event `MAIN_CHANGED{old, new}` | 1.0.5 would ignore it, and its officer would see the new main with no credits and outside the roster. With a join and a status it reads the same credits and the same new main |
| Void the link (`AWARD_VOIDED`) | It is for awards and adjustments. 1.0.5 knows no voided link, and "who unlinked" would be lost among the corrections |
| Move the credits to the new main | The owner said no |
| A rule on which event is the latest, without the order of authors | Two clients could read two rosters when two events have the same second |
| Delete the old main | The awards name it, and the history needs it |

## Consequences

- An officer changes the roster from **Roster › Pool**, a night or a loot session open or not. The item whose roll is open keeps the mains it was opened with ([ADR 0017](0017-an-award-names-who-pays-and-who-won.md)); the next one reads the new roster.
- Two officers who do the same change at once write it twice, and it reads as one. A second click is refused with the reason.
- **What an officer still on 1.0.5 sees wrong:** it keeps the new event and passes it on, but an unlinked alt is still linked there, a second link after an unlink is ignored, and the old main is a member that is inactive, not an alt. Credits and members are the same. If that officer is the master looter, those readings decide the rolls: update the master looter first.
- A player can change main as often as an officer allows it. With "the fewest credits" a change never puts the player before the others of the roster, but it does forget what they had spent. No limit is written: it is the officers' choice each time, and the confirmation shows the credits before and after.
- Bringing a member back makes them a raider, also if they were on trial. The arrow on the row puts them on trial again.
- Not verified in the game: the windows, and how long a change by another officer takes to reach the master looter.
