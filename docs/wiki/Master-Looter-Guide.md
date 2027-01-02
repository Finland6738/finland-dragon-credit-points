# Master Looter Guide

> **Built, not yet seen in the game.** The session window works in the offline tests with a simulated raid; how it looks and feels in a real raid, and the delivery of the item, are still to be confirmed. [Italiano](Master-Looter-Guide-it)

![The master looter's session window](../specs/mockups/fdcp-loot-session-en.webp)

*Mockup, not an in-game screenshot.*

This page is for the **master looter**: the player who opens the boss's body and runs the roll. The addon does the sums and writes the proposal; **you confirm, reject or modify it**. You never calculate credits by hand and you never write the reason of a normal award: the addon does. You write a reason only when you depart from the rule.

## Before the raid

- Set the loot method to **Master Looter** (the addon works from the master looter's client only) and the threshold to the quality the guild rolls for.
- Everybody in the raid needs the addon active: only players with the addon can answer and roll. See [[Addon Check|Addon-Check]]. The Loot tab warns you, for example **3 raid members cannot roll**, with a **Notify in /raid** button (for who may use the addon check) that writes the notice for you.
- Everybody must be in the **roster**: a main of the open season, or an alt linked to one. Who is not **cannot roll**. Before the start, and until the round closes, the Session page names who in the raid is outside the roster or inactive in it. Add them in **Roster › Pool** with **Add a player** or **Add the raid group**; a player can also ask with **Join the roster** or **Link as alt**. Any officer can do it: the addition reaches you with the officers' sync. With an empty roster the session does not start and the window says why.
- Open the night ([[Roster and Nights|Roster-and-Nights]]) so the kills and the awards belong to it.
- Choose **who receives the items for the guild bank and those to disenchant** tonight ([see below](#the-bank-and-the-disenchanter)).

## The bank and the disenchanter

At the top right of **Loot › Session** there are two buttons, **Bank** and **Disenchanter**, with who receives those items tonight. Only the master looter has them, in a raid, also before the first boss and while a session is open.

- **Choose.** Click a button and pick a character. The list has who is in the raid, you too; they need not be in the roster, because nobody pays. **Nobody** takes the choice off.
- **Each night starts with nobody chosen.** The list offers last time's choice first, if it is in the raid, but you choose. The choice stays after a `/reload`. Another master looter chooses again on their own client.
- **While nobody is chosen** the bank and disenchant are off in **Modify** and in **Reject**: click one and the window says where to choose. An item the rules send there waits, also with the automatic award: choose somebody, or give the item to a player with **Modify**.
- **Once somebody is chosen** the item goes to them at no cost, by master loot or by trade like any other, and the line in `/raid` has their name. If you change the choice, a proposal still open follows it; an item already confirmed stays with who received it.
- **If they leave the raid** the chat tells you and the button says *away*. Until they are back, or you choose somebody else, it counts as nobody chosen.

## A boss, step by step

1. **Kill the boss.** The addon starts a session on your client when the boss dies. Nothing opens by itself during the fight: the session waits for the fight, an addon restriction or the chat lockdown to end.
2. **Open the body.** When you open the loot window the main window opens on **Loot › Session**. The items at or above the loot threshold are listed on the left, each with its category and cost (for example *Jewelry · 1 credit*), proposed by the addon from the guild's table. If the drops were read during a lockdown, the window says they are held and reads them as soon as it ends.
3. **Check the list.** Select an item to see it on the right. If a category or a cost is wrong, press **Correct** (see below). **Remove** takes an item you do not want in the session off the list.
4. **Press Start the session.** The categories and costs go to the raid, also written in `/raid` ([see below](#announcements-in-raid)). With the guild's usual settings (automatic advance) the first roll opens by itself; if not, press **Open the roll** on the item you want.
5. **The roll.** Every raider with the addon gets a popup, answers with one of three buttons, *Pass*, *Roll Main-spec* or *Roll Off-spec* (a roll button answers and rolls in one click): see [[Rolling for Loot|Rolling-for-Loot]]. The right side of your window fills as the answers and the rolls arrive: for each candidate the credits, the answer, the roll and a note. A thin bar and a clock count down the round. The round closes by itself on its timer or when everybody has answered and rolled; you can close it earlier with **Close the round**. If nobody asked for the item in main-spec, the off-spec round opens by itself; if two players are tied on credits and roll, a reroll opens among them.

   **Somebody you add to the roster during the session** can roll from then on, also in the round that is open. If they had rolled before, they press the button again: the old roll does not count. Nobody is taken out of an item whose roll is open.
6. **The proposal.** When the round closes the addon writes **who, how much and why**, for example *Proposal: Bryn, 1 credit. Same credits as the others, highest roll.* The proposed player is marked in the list. Under the sentence, in amber, are the things to look at (rolls set aside, a cost the council has to fix, a tie the rules cannot break, a proposal after a rejection, and the [council flags](#council-flags)).
7. **You decide:**
   - **Confirm and assign** writes the award in the ledger with the addon's reason and charges the credits. Nothing else to type. When an alt won, the window says which main pays; the item still goes to the alt.
   - **Reject** charges nobody and puts the item back (see below).
   - **Modify** changes the winner or the cost, and needs a reason (see below).
8. **The next item.** With automatic advance the next roll opens by itself after each award, so a boss with five items is five confirmations. There is only ever **one item in progress**: the next roll opens after the previous award, so its winner's credits are already charged. For that reason there is no *Confirm all* button: there is never a second proposal waiting.
9. **End the session** with **End session** when the last item is done (it is available while no item is in progress). Items you never rolled stay listed as waiting. A new boss kill also ends the previous session if no item is in progress.

If the window is closed, `/fdcp` opens it on the Loot tab while a session runs.

> **Handing over the item.** **Confirm and assign** also hands the item over, in the same click: see [Handing over the item](#handing-over-the-item) below.

## Handing over the item

**Confirm and assign** does two things in the same click: it writes the award and charges the credits, and it asks the game to hand the item over to the winner by **master loot**. Your click is the one the game may ask for.

**Plan A: master loot.** The addon looks for the item in the open loot window (by the item, not by its position: the list closes its gaps as items go) and for the winner in the master loot list, and hands it over. The item then waits in **Loot › To deliver** as *Handed over: waiting for the loot message* until the winner's loot message in the chat (*Bryn receives loot*) is read: then it is **Delivered** and leaves the list. If you win an item yourself, your own *You receive loot* is the receipt.

**Plan B: by trade.** When master loot cannot do it, the award stays in the ledger (the credits are charged all the same) and the item goes to the **To deliver** list with the reason:

| The list says | What happened |
|---|---|
| Master loot is not in use here | You are not the master looter, or the group uses another loot method: the usual case of plan B. |
| The loot window is closed | You closed the body before confirming. Open it again: the addon tries again by itself. |
| The item is no longer in the loot window | Someone looted it, or it was already handed over. |
| The winner is not on the master loot list | Too far away, or not in the raid. Ask them to come closer and press **Hand over now**, or trade. |
| The game refused to hand the item over | The game did not accept the call. Press **Hand over now** (your click), or trade. |

Hand the item over with an **ordinary trade**: the addon never starts, fills or accepts a trade for you, it only watches the trades you make. When a trade that gives the item to its winner goes through (or you receive in a trade an item you won yourself), the item is marked **Delivered**. When a loot message shows who holds the item, the list says so (*Held by Corin*). An item the winner already looted before you confirmed is delivered at once.

**The To deliver tab** lists every awarded item that has not reached its winner: the item, the winner and where it stands. Select a row and use:

- **Hand over now (master loot)**: tries master loot again, from your click. Use it after reopening the body or when the game refused. It is hidden while the item is waiting for its loot message.
- **Mark as delivered**: your word that the item reached its winner (a trade the addon could not read, a loot message the game hid). It is written as delivered by hand.

The header of the Session tab counts the items still to deliver.

**Rolling everything at the end of the night.** You may roll all the items first and hand them over later: the items stay in the list, **End session** keeps them, and when the next boss dies they move to the next session's list, so nothing is lost between bosses, even after a `/reload`. When you open a body again, the items that were waiting for it are tried again by themselves (not the ones the game refused: those wait for your click).

> **Not yet checked in the game:** that an addon may call `GiveMasterLoot` from a click, that the loot window and the master loot list read as described, what the trade events carry and whether the loot messages are readable inside an instance. If a step does not work, the item waits in the list and you hand it over by trade.

## Announcements in /raid

Everything the addon writes in `/raid` is written in the **guild language** the Guild Master chose in the settings, whatever the language of your own game, so the whole raid reads the same words. The wording and the on/off switch are the Guild Master's (rules section `announce`).

## What the addon writes in /raid

- **When you press Start the session**, one line per item: the item's link, its **category** and its **cost**, for example *[Ring of Embers]: Jewelry, 1 credit.* The category is announced **before** the first roll opens. An item whose cost the council sets says so (*cost set by the council*).
- **If you correct an item after the start**, a line says *Correction: [item] is now Weapon, 2 credits.*
- **When you confirm an award**, one line with the item, the winner, the cost and **why**, composed by the addon from the reason codes, for example *[Ring of Embers]: Bryn, 1 credit. Same credits as the others, highest roll.* An item that goes to the guild bank or is disenchanted says so, with who receives it: *[Mantle of Embers]: to the guild bank (Corin).*
- Every line starts with **[FDCP]**, is at most 255 characters (a longer text is split, an item link is never cut) and is written in the guild language. Nothing is written outside a raid group: the popups and your window carry the same news.

**When it writes.** Never while a boss fight is going on: the lines wait in a queue and go out as soon as the fight is over and the game's chat accepts them (a chat lockdown also makes them wait), a few per second, in order. If the game refuses a line five times in a row the queue is emptied. A raider's popup and the window show everything whether or not the lines go out.

**Changing the wording (Guild Master).** The Guild Master can switch the announcements off, change the item text and the result text and leave out the reason sentence. In a text, `{item}`, `{category}` and `{cost}` are replaced for the item line; `{item}`, `{winner}`, `{cost}`, `{category}` and `{reason}` for the result line. An empty text uses the default of the guild language. The change is saved in the rules and the audit says who made it. There is no window for it yet.

> **Not yet verified in the game:** that the game lets the addon write in `/raid` from your click (and from the automatic award, which has no click), and how the chat throttles a long list.

## Reading the candidates table

| Column | Meaning |
|---|---|
| **Candidate** | The name, in the class colour. |
| **Credits** | The player's credits when this item's roll opened, those of the main for an alt; the player's popup shows the same number (frozen for the item, so the result is the one the raid rolled against). |
| **Response** | Main-spec, Off-spec or Pass; a dot when nothing yet. Players no longer add a label or a note: the addon says how much of an upgrade the item is (the next column). A label or a note sent by an older addon is ignored. |
| **Upgrade** | The badge the player's own addon computed for the spec of their answer, against the gear they wore during the boss fight: *Major upgrade · ilvl +26* (green or empty slot), *Medium upgrade · ilvl +13* (blue, or a purple of an older season), *Minor upgrade · ilvl +6* (purple of this season), *No upgrade*, *Not comparable*, *Not usable*; a dot when their addon sent nothing (an older version, or the guild turned the badge off). **Hover the row** to see both specs' badges, the pieces they wore and the rule. It informs the council and never changes the proposal (see [[Upgrade Hints|Upgrade-Hints]]). Click the header to sort: major upgrades first. |
| **Roll** | The first 1-100 roll of the current round (a reroll replaces it for the tied players). |
| **Notes** | *Proposed* for the winner; *No answer yet* while the round is open; the reason a roll was set aside (a second roll, not 1-100, rolled too early, **the addon is not active**, **not in the roster**); *Upgrade ignored* or *Possible waste* when a [council flag](#council-flags) names the player. |

Sort by clicking a header. The list is ordered main-spec first, then fewest credits, then the highest roll. In a reroll the players who are not tied are dimmed.

Every cell takes one line. In a narrow window a long text (an upgrade badge, a note) is cut at its column: hover the row to read it whole in the tooltip. The proposal under the table grows with its sentence and the lines under it, and the table ends above it. At least two candidates stay in view (the mouse wheel reaches the others): in a low window the text that has no room is cut, and you read it whole with the mouse on it.

A player who rolls without the addon is **not** counted: the roll appears with *The addon is not active* so you see it, and they cannot answer.

## Council flags

Two flags help you and the council spot the cases the guild's rules say must be raised **before** the item is awarded. They appear under the candidates, in amber, **as soon as the answers arrive** (you do not have to wait for the round to close), stay with the proposal, and the candidate they name says so in the **Notes** column.

| Flag | When | Example |
|---|---|---|
| **Upgrade ignored** | A raider with the addon **passes** on an item that is a **major upgrade for their main spec** (MS1). | *Upgrade ignored: Bryn passed on it (Major upgrade · ilvl +26).* |
| **Possible waste** | The **first in line** of the main-spec answers has a **minor upgrade or none**, while another main-spec candidate has a **major** one (when both show an item-level gain, at least **twice** as large: the ratio is a guild rule). | *Possible waste: Aurel is first in line (Minor upgrade · ilvl +3), Corin has more to gain (Major upgrade · empty slot).* |

- **They never change the winner.** The proposal is still the rules' own. If the council agrees it is a case to act on, you **Modify** the proposal with the reason *Obvious waste* (another candidate) or *Passed to game the system* (to the player who passed, at full cost); the award keeps the flag in the audit.
- **Main spec only.** Both flags read the badge for the player's **MS1**; an off-spec answer and the off-spec badge never raise them. A medium upgrade raises neither; an item the player cannot use never counts.
- **Before the proposal** the "first in line" follows the credits and the roll; once the proposal is written, it is the player the rules chose (and if the item went to the off-spec round, the bank or your choice, there is no "possible waste").
- **Automatic award.** When the guild awards automatically, a proposal with a council flag is **not** confirmed by itself: it waits for you.
- **Who sees them.** You always do. Besides you, the guild decides who sees the badges and the flags: the **council** (the preset: the rank with the *council member* permission, who then gets the read-only window even without being an officer), **all officers**, or **only the master looter**. Others see only the codes of the proposal, without names. The flags can be turned off by the guild.
- **What they cannot know.** A raider who never answers sends no badge, so a silent player is flagged only if their addon has already sent one. The badge is computed by the player's own addon from colour and item level (see [[Upgrade Hints|Upgrade-Hints]]).

## Possible roll cheating

Besides the two council flags, the addon raises **Possible cheating** (*Cheating?* in the Notes column) when a raider's addon reports one of the guild's four cases (see [Loot Rules](Loot-Rules.md#roll-cheating)): gear swapped for a lower item level after the fight, a piece taken off, a pass on a medium or major main-spec upgrade (a pass on a major one is the *Upgrade ignored* flag and counts as this case), or an off-spec piece that hides the upgrade. The line under the candidates names the player and the evidence: *Possible cheating, piece taken off: Bryn wore Helm of Embers (ilvl 226) in the fight, the slot is empty at the roll.*

- **Penalize +2.** The button appears in the session window and on the Council page for the first flag not yet penalized. The first click asks *Confirm +2 to Bryn?* in the window's message line; a second click within five seconds writes the penalty. Nothing is written on the first click. With the Guild Master's automatic penalties on, your addon writes it by itself when the proposal is made.
- **It never changes the winner**, and an automatic award waits for you, like the other flags.
- **Inspection.** When the flagged player is in range, your addon inspects them (one at a time, never in combat) and adds *the gear worn now matches* or *does NOT match what their addon reported*. The gear of the fight is only their addon's word: a modified addon could lie.
- **Taking it back.** The penalty is a credit correction with the reason *Roll cheating*: cancel it from the Council page like any correction. It is never proposed again for the same case on the same item.

## The council: interventions and the vote

**Who is on the council.** By default, the guild ranks with the *council member* permission (officers) who are **in the raid**. The guild may instead write an **explicit list of characters** in its rules: then the list replaces the rank (still only those in the raid, unless the guild turns the presence rule off). Type `/fdcp council` to see whether you are on it. The **Loot › Council** page does the same from the window, with buttons and dialogs: see [[Council|Council]].

**What the council can do, always with a reason.** You carry out the council's decisions from your window, and each one is written in the log with its reason and your name:

| What | How | Reason |
|---|---|---|
| Fix the category or the cost | **Correct**, before the item's roll opens. Once it is open the addon refuses (*The category cannot change once the roll is open.*). | *The category or the cost was wrong*, *The council priced the item* |
| Obvious waste: another candidate | **Modify**, pick the candidate. They pay the cost of their own answer. | *Obvious waste* |
| Passed to game the system | **Modify**, pick the player who did not roll. They pay the **full cost**. | *Passed to game the system* |
| Cancel an award | `/fdcp council awards`, then `/fdcp council void <n> <reason>`. The credits come back; the award stays in the log, marked cancelled. | *mistake*, *duplicate_award*, *obvious_waste*, *passed_to_game*, *council_vote*, *legendary*, *other* |
| Correct a member's credits by hand | `/fdcp council adjust <player> <credits> <reason>` (positive adds credits, like a cost; negative removes them; at most 1000). | *mistake*, *penalty*, *bonus*, *council_vote*, *other* |

Without a reason nothing is written. Cancelling and correcting credits need the *night* permission while a night of the season is open (you, the master looter, write the council's corrections) and the *credits correction* permission outside a night (the Guild Master in the preset). Other players' addons check the same permission when the event reaches them. `/fdcp council audit` lists the last interventions of the season: modified awards (with the rules' winner), corrections before the roll, votes, cancellations and credit corrections.

**The vote.** When the guild's award mode is **council**, or the guild turns the **council vote** on, every council member votes from their own game with `/fdcp council vote <player>` once the proposal is up (a member votes only for themselves; a vote from someone who is not on the council is ignored, and a member can change their vote until it is closed). You see the votes in the strip under the proposal, for example *Council votes (open): Corin 2, Bryn 1.*, and the main button becomes **Close the vote**:

- in **council** mode you cannot confirm before closing the vote. A strict majority decides; if it names someone else, the proposal changes with the reason *Decided by the council's vote*. A tie or no votes: you decide with **Modify**;
- with the vote in the other modes the votes only inform you: you may confirm at once, close the vote to apply the majority, or modify. In **automatic** mode a vote for another player stops the automatic award and waits for you (*A council vote disagrees: the master looter decides.*);
- the votes go into the award in the log.

## Modify

Press **Modify** on a proposal. A card opens with:

- **New winner**: the candidates first (with their answer and credits), then the rest of the raid that is in the roster (for the others nobody would pay), then **To the guild bank** and **To be disenchanted**, with who receives them tonight: they are off while [nobody is chosen](#the-bank-and-the-disenchanter), and cost nothing whatever you write as the cost. A new winner pays the cost of their own answer, or the full cost if they did not answer.
- **Cost in credits**: change it if the winner should pay something else.
- **Reason (required)**: one of the list, never free text:

| Reason | When |
|---|---|
| Obvious waste | Given to another candidate instead of the first in line. |
| Passed to game the system | Given to someone who did not roll, at full cost. |
| The council priced the item | A cost decided by the council. |
| The category or the cost was wrong | A correction after the fact. |
| A piece of a legendary chain | Legendary pieces. |
| A mistake by the master looter or the addon | A slip. |
| Another reason | Anything else (say it to the raid). |

While you choose, the card shows the proposal that would result and **how it departs from the rules**: *Out of line: Bryn was first in line, Corin instead.* and *Cost: 2 credits instead of the 1 credit the rules chose.* **Save** is refused, with the reason in plain words, while no reason is chosen or nothing changed. A modified proposal stays a proposal: you still press **Confirm and assign**. The award is flagged in the audit as an intervention, with the rule's winner and cost, your reason code and your name.

## Reject

**Reject** opens the choices of what happens to the item. Nobody is charged:

| Choice | Effect |
|---|---|
| Put the item back: reopen it later | It goes back to waiting, marked *On hold*; you open its roll when you want (select it and press **Open the roll**). Automatic advance does not reopen it. |
| Reopen the roll now | A fresh roll opens at once. |
| Go on to the next tier | The tiers up to the proposal's are skipped (for example main-spec finished, go to off-spec). |
| Send it to the guild bank / Disenchant it | A new proposal for who you chose tonight, at no cost. Off while [nobody is chosen](#the-bank-and-the-disenchanter). |

The next proposal carries the note *This is a new proposal after a rejection.*

## Correct (before the roll)

**Correct** is available while the item has not been proposed: choose the right **category**, or type the **base cost** (the multiplier of each answer still applies), and give a reason. It is blocked once the item's roll is open when the guild's rules lock the category on opening.

## Pause, timers and the lockdown

- **Pause** stops the timers and the automatic steps and keeps the time that was left; **Resume** goes on. Your own buttons keep working while paused.
- The session never opens or closes anything during a boss fight or a chat lockdown: it waits and goes on afterwards. A roll the game hid during the lockdown is read when it ends, and the round does not close before then.
- **Rolls only from the button** (rule *Rolls count only from the popup's Roll button*, on by default; *Seconds between the Roll click and the roll*, 10 by default): a raider's click on **Roll** tells your addon about it just before the game's roll. A roll without that click is a `/roll` typed by hand: your addon waits a few seconds for the click (longer during a lockdown, which does not count), then sets it aside as *Typed by hand: only the Roll button of the popup counts*. The raider can still click afterwards. A second click or a second roll is a duplicate. Raiders with an addon older than the rule roll as before. Turn the rule off in the session rules if your guild wants typed rolls to count.
- If you `/reload` or disconnect, the session comes back as you left it, even in the middle of a reroll: type `/fdcp` to see the window again. The raid is asked again who runs the addon; while the answers come back, everyone keeps the state the session knew, so nobody is left out of the next roll. The loot window closes with a `/reload`: an item you confirm before opening the body again waits in **To deliver** and is handed over as soon as you open the body.

## After the raid: absences

When you **close the night** ([[Roster and Nights|Roster-and-Nights]]), the Night tab lists the **absence penalties** the addon proposes: +1 credit to each roster member who did not sign up, signed up and did not come, or benched themselves. Players you benched yourself are never on the list. Check it and press **Confirm the penalties**; nothing is written before that (unless the Guild Master made it automatic). A penalty written by mistake is cancelled from the council like any correction. The rules are in [[Loot Rules|Loot-Rules]], Absences.

## Other officers

Officers who are not the master looter see the same window **read-only**: the items, the round, the proposal and its reasons, but no buttons and no credits or rolls (they stay with the master looter). Where the guild lets them see the verdicts (the council, by default) they also see who answered what, the Upgrade column and the [council flags](#council-flags). Players without the permission see their own popup instead.

## If the guild uses other modes

The guild may set the award to **automatic** (the addon confirms a clean proposal by itself after a short window, never after you intervene and never with a [council flag](#council-flags) up; the strip says *The addon confirms by itself in N s* and you can still Reject or Modify during it) or to **council** (the council votes on every proposal and you close the vote before confirming: see [The council: interventions and the vote](#the-council-interventions-and-the-vote)). Which mode is in force is a guild rule: see [[Loot Rules|Loot-Rules]].
