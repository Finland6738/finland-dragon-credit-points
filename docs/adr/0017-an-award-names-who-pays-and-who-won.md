# 0017. An award names who pays and who won, and only the roster rolls

- Status: Accepted (who may roll: decided by the owner; the form of the data: step M11-2)
- Date: 2027-01-02 (step M11-2)

## Context

The loot session received the ledger and the gate, and nothing about the roster. Three defects came from it.

- A linked alt rolled with its own credits, always 0, and the award charged the alt ([#95](https://github.com/Finland6738/finland-dragon-credit-points/issues/95)). Credits belong to mains only, so nobody paid.
- A player outside the roster rolled and won the same way. Asked whether they may, the owner said: **"No, non può"** (no, they may not). And then: **"però il roster deve poter essere modificabile se si fanno cambi"** (but the roster must be editable when there are changes).
- "Credits per night" never had the nights, so it ranked by credits ([#109](https://github.com/Finland6738/finland-dragon-credit-points/issues/109)).

Events are never changed, version 1.0.5 must still read them, and its messages must keep their form.

## Decision

**One object tells the session what it needs.** `App/SessionContext.lua` takes the place of `SC:Env()`. For each character it gives the main that pays, the credits and the nights of that main, and whether it is inactive. The domain receives data and looks nothing up.

**An award names both.** In `ITEM_AWARDED` and `LEGENDARY_PROJECT_PAID`, `member` is the main, who pays. `char` is the character that won, written only when it is not the main. Every sum of credits keeps reading `member` and needs no change. What follows the item (delivery, trade, chat, gear checks, the names in the windows) reads the character.

**The master looter's client decides who may roll.** A raider's client may have no roster. Who is outside gets a refusal for the answer (`NOT_IN_ROSTER`, or `INACTIVE`); a roll is kept with that code and never counts.

**The raid is told with a new message, `SWHO`.** It carries who is outside, who is inactive and the credits the roll is decided with. So the popup gives the reason and shows the same credits as the master looter's window. It is a new type, so an older client drops it unread. It has no sequence number, so that client sees no gap.

**The roster may only grow while an item is in progress.** It is read again at every step of the session. Who is added, approved, linked or made active again is admitted, also in the round that is open. A roll made before does not count, and they roll again. Nobody is taken out.

**A session does not start when nobody of the raid could roll.** The window says that the roster is empty, or that nobody here is in it.

## Alternatives considered

| Alternative | Why not |
|---|---|
| `member` stays the character, and a new field names the main | 1.0.5 and every sum of credits would charge the alt |
| Work out the main when the credits are added up | The link may change later, and old awards would move with it |
| Let the player's client decide | It may have no roster, or an old one |
| New fields in `SROLL` | Forty names make a long message, and the opening of the roll would wait for it |
| An added player rolls only from the next item | Safe too, but the owner wants changes to count during the night. The round that collects the answers already takes them one by one |
| Count the roll made before being added | It was refused in front of the raid. Replaying the rounds could change a winner |

## Consequences

- A linked alt is ranked as its main, and the main pays.
- A raid must be in the roster before its first roll. **Add the raid group** does it at once, for the members of the guild.
- On a client of 1.0.5 a player outside the roster does not see why: only the master looter does. That client shows the main as the winner in the history, because it does not know `char`.
- A cheating penalty for an alt goes to its main.
- **Awards already written stay as they are** ([analysis §13](../ANALISI.md#13-domande-aperte)). On WoW Forever there are none.
- Who changes main starts again as a new player, and no credits move: the owner's answer of 2027-01-02 ([analysis §13](../ANALISI.md#13-domande-aperte)), built in M11-2b.
- Not verified in the game: a raid with an alt and with a player outside the roster, the popup's text, and how long an addition by another officer takes to arrive.
