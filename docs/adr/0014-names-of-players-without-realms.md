# 0014. How the ledger writes the names of players on a client without realms

- Status: Accepted by the owner
- Date: 2026-12-31 (feat/names-without-realms)

## Context

The ledger writes every player as `Name-Realm`: the authors of its events, the members, the council's list, the names in messages. WoW Forever has no realms. There a character has a first name and a surname, the second result of `UnitFullName`, and several players may share a first name. Up to 1.0.5 the addon had no name for anybody on such a client, so nobody could open a season, write credits or sync.

The form is hard to change later: it stays in the saved ledger, it is part of every event's id, and it travels between players. Nobody has used the addon on a real guild yet, so now it costs nothing.

## Decision

On a client without realms a name is **`Name-Surname-Forever`**, for example `Aurel-Bell-Forever`. With realms nothing changes. `Forever` is also the realm in the guild's key.

- **One rule in one place**: `Compat.FullName` in `Core/Compat.lua`. It reads `Aurel Bell`, `Aurel-Bell`, `Aurel-Bell-Forever`, and both spellings with a realm added by the client.
- **A bare first name is nobody's.** `Aurel` gives no name, because others may have it, and it is never guessed. So a player without a surname cannot write or sync. Whether such characters exist is not known.
- **Nothing before the player is in the world.** Until `PLAYER_ENTERING_WORLD` a missing realm may be a late answer. A client that gave a realm in the session keeps the form with realms, also when the realm is missing for a moment.
- **Ranks compare name and surname.** Comparing the first name only, as with realms, would give a player the rank, and so the permissions, of a namesake.
- **Whispers go to `Aurel Bell`**, with a space, as the client writes the sender of a message. The change is made when the whisper leaves; the queue and the ledger keep their form.
- **The council's list** is compared in the form of the ledger, so an officer may type `Aurel Bell`. In a command and in a legendary project's queue, where a space separates names, it is `Aurel-Bell`.
- **The raid**: where its list gives the first name alone, the surname is asked of the unit.
- **The bug report** removes every spelling.

### Other forms considered

| Form | Why not |
|---|---|
| `Name Surname-Forever` | Proposed to the owner as the first choice: the windows would show the surname with no other change. The owner chose the hyphen, which is also Prestige's form, and has no space inside a name typed in a command |
| `Name-Surname` | Cannot be told from `Name-Realm`. In Accord that mistake has already split one account's data |
| `Name-Forever` | Two players with one first name would be one player |
| The character's GUID | It would survive a change of name, but the ledger, the messages and the windows would all have to change |

## Consequences

- The addon can open a season, write and sync on WoW Forever. Tried only against the simulated client.
- **The windows, the messages in chat and the exports show the first name only**, as they cut a name at its first hyphen. Two players called Aurel are two players in the ledger, with their own credits and rank, and look the same on the screen, in Discord and in the site's files. There they are two equal rows called `Aurel`, and an award does not say whose it is.
- A player who changes name or surname is a new player for the ledger, as with realms today.
- 1.0.5 has no names on such a client: it neither writes nor takes part in the sync there. With realms the two versions understand each other as before.
- The public API gives the same form in `name` ([ADR 0009](0009-public-read-only-api.md)). With realms it does not change, so `API_VERSION` stays.

### Azeroth Accord does not recognise the names it receives

Tried with the real code of both addons (Accord at `830192fd`) on the simulated client. **From Accord to this addon it works**: `GetMember` and `GetCredits` find a player given as `Aurel Bell`, as Accord writes it, and as `Aurel-Bell`. **The other way it does not**: Accord takes off what follows the last hyphen, gets `Aurel-Bell`, and its roster has `Aurel Bell`. So when a guild uses this addon as the source of the season:

- "who has not declared" lists everybody, also who is in the pool;
- the reminder for a guild event finds nobody of the season, and the roles declared for the season are not used (read in its code, not run);
- names are shown as `Aurel-Bell`.

The counts by role and the credits on the member card work. Accord also asks for the player's own entry with the first name alone (`UI/ScheduleCard.lua`), which gives nothing here. Accord would understand `Aurel Bell-Forever`. Whether this addon's API gives that form, or Accord learns this one, is open and the owner's.

### Not verified in the game

Seen there: no realm, the surname as second result, and `Name Surname` as sender. Not seen: how the client writes other players in the raid list, the guild roster, loot and roll messages, master loot candidates and the calendar; which spelling a whisper reaches; whether a realm is added inside an instance. The steps are in [the checklist](../checklists/azerothlib.md). If a place gives the bare first name, that place does not recognise the player: no member is added and no roll counts, and in the calendar such a sign-up is not seen, so an absence has the wrong cause. If an instance added a realm to a bare first name (`Aurel-Realm`), the realm would be taken for the surname. The API dump also has a game rule about showing surnames (`C_GameRules.ShouldDisplaySurname`): what the client gives when it is off is not known.
