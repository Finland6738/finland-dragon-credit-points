# 0014. How the names of players are written, shown and given on a client without realms

- Status: Accepted by the owner
- Date: 2026-12-31 (feat/names-without-realms; shown and given names: feat/show-name-and-surname; the site's files: feat/site-files-name-and-surname)

## Context

The ledger writes every player as `Name-Realm`: the authors of its events, the members, the council's list, the names in messages. WoW Forever has no realms. There a character has a first name and a surname, the second result of `UnitFullName`, and several players may share a first name. Up to 1.0.5 the addon had no name for anybody on such a client, so nobody could open a season, write credits or sync.

The form is hard to change later: it stays in the saved ledger, it is part of every event's id, and it travels between players. Nobody has used the addon on a real guild yet, so now it costs nothing.

## Decision

On a client without realms a player has three forms. With realms nothing changes.

| Where | Form | Example |
|---|---|---|
| Saved: the ledger, the saved data, the messages between the addon's users | `Name-Surname-Forever` | `Aurel-Bell-Forever` |
| Shown: windows, tooltips, chat, notices, the exports for Discord, CSV and JSON, the files for the community site | `Name Surname` | `Aurel Bell` |
| Given to other addons by the public API | `Name Surname-Forever` | `Aurel Bell-Forever` |

The owner chose the first two: name and surname when shown, name, surname and realm when saved. The third was read as part of that answer, because Azeroth Accord recognises only that form (below). `Forever` is also the realm in the guild's key.

### Saved

- **One rule in one place**: `Compat.FullName` in `Core/Compat.lua`. It reads `Aurel Bell`, `Aurel-Bell`, `Aurel-Bell-Forever`, and both spellings with a realm added by the client.
- **A bare first name is nobody's.** `Aurel` gives no name, because others may have it, and it is never guessed. So a player without a surname cannot write or sync. Whether such characters exist is not known.
- **Nothing before the player is in the world.** Until `PLAYER_ENTERING_WORLD` a missing realm may be a late answer. A client that gave a realm in the session keeps the form with realms, also when the realm is missing for a moment.
- **Ranks compare name and surname.** Comparing the first name only, as with realms, would give a player the rank, and so the permissions, of a namesake.
- **Whispers go to `Aurel Bell`**, with a space, as the client writes the sender of a message. The change is made when the whisper leaves; the queue and the ledger keep their form.
- **The council's list** is saved in the form of the ledger and shown as `Aurel Bell`; an officer may type either. A list saved as typed is still read. The council's commands and a legendary project's queue take `Aurel Bell` and `Aurel-Bell`. In a queue names with a space need a comma between them.
- **The raid**: where its list gives the first name alone, the surname is asked of the unit.
- **The bug report** removes every spelling.

### Shown

- **One rule in one place**: `Names.Display` in `Domain/Names.lua`. It looks only at the text: a realm has no hyphen in it, so `Aurel-Bell-Forever` cannot be a name with a realm. Every window and message used its own copy of the old rule.
- **Two players called Aurel look different everywhere.** Where a name does not fit, the first name is cut and the surname stays (`Thund… Wintermane`), and the tooltip has the whole name. Only when the surname alone does not fit is it cut too. Columns of names with a fixed width are 50 points wider.
- **Where a line of text with names is cut** (the audit, the proposed bench, the members without a declaration), the tooltip has the whole line. The confirmation of "Add the raid group" grows with its list. The button that confirms a penalty has no room for a surname: the question with the name is in the message line.
- **In a night's detail** (History) the list of what dropped starts under the names of the raid, and keeps room for three rows. A longer list of names is cut, and its tooltip has it whole.

### Given to other addons

`Names.Public`, used only where `App/PublicAPI.lua` gives an answer: the pool, its alts and twins, the credits, the night's raid and bench. The getters still find a player asked for as `Aurel Bell`, `Aurel-Bell`, `Aurel-Bell-Forever`, and now `Aurel Bell-Forever`. No version of the API with the hyphen was ever released, so `API_VERSION` stays 1. The `id` of a night contains its author's saved name; it is an identifier, not a name to read.

### The files for the community site

They have `Name Surname` too, by the owner's choice. The site joins an award to its player by the text of the name, so with the first name alone two players called Aurel were two equal rows, and an award did not say whose it was. Nothing on the site changes: files built by this addon and merged by `tools/site_export.py` into a copy of the site's content passed the site's own check (`scripts/validate.mjs`), and its page compares names as plain text.

### Other forms considered for the ledger

| Form | Why not |
|---|---|
| `Name Surname-Forever` | Proposed to the owner as the first choice. The owner chose the hyphen, which is also Prestige's form, and has no space inside a name typed in a command |
| `Name-Surname` | Cannot be told from `Name-Realm`. In Accord that mistake has already split one account's data |
| `Name-Forever` | Two players with one first name would be one player |
| The character's GUID | It would survive a change of name, but the ledger, the messages and the windows would all have to change |

## Consequences

- The addon can open a season, write and sync on WoW Forever. Tried only against the simulated client.
- A player who changes name or surname is a new player for the ledger, as with realms today.
- 1.0.5 has no names on such a client: it neither writes nor takes part in the sync there. With realms the two versions understand each other as before.
- With realms the public API ([ADR 0009](0009-public-read-only-api.md)) gives `Name-Realm`, as before.

### Azeroth Accord

Tried with the real code of both addons (Accord at `830192fd`) on the simulated client: the answers of this addon's API were given to Accord's own code. Accord takes off what follows the last hyphen and looks for the rest in its roster, which has `Aurel Bell`.

| Accord | with `Aurel-Bell-Forever` | with `Aurel Bell-Forever` |
|---|---|---|
| A player of the pool in its roster | not found | found |
| Who has not declared for the season | everybody | only who has not |
| The roles declared for the season | none | all |
| The reminder for a guild event | nobody | who has not answered; an alt's answer counts for its main |

One thing stays: for the player's own entry Accord asks with the first name alone (`UI/ScheduleCard.lua`), which gives nothing here. It is Accord's to change.

### Not verified in the game

How the shown names look, and whether they fit: the widths were checked against an approximation of the font. The rest:

Seen there: no realm, the surname as second result, and `Name Surname` as sender. Not seen: how the client writes other players in the raid list, the guild roster, loot and roll messages, master loot candidates and the calendar; which spelling a whisper reaches; whether a realm is added inside an instance. The steps are in [the checklist](../checklists/azerothlib.md). If a place gives the bare first name, that place does not recognise the player: no member is added and no roll counts, and in the calendar such a sign-up is not seen, so an absence has the wrong cause. If an instance added a realm to a bare first name (`Aurel-Realm`), the realm would be taken for the surname. The API dump also has a game rule about showing surnames (`C_GameRules.ShouldDisplaySurname`): what the client gives when it is off is not known.
