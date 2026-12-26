# About

> **Built, not yet seen in the game.** The page works in the offline tests; how it looks in the real game is still to be confirmed. [Italiano](About-it)

![The Info page](../specs/mockups/fdcp-about-en.webp)

*Mockup, not an in-game screenshot.*

**Finland Dragon Credit Points** was conceived and made by **Finland** for the Italian guild **NEBULA**. It runs the guild's loot by credits: every raid night, every drop and every award is written in a ledger the whole guild can check, and the credits are always computed from it.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../assets/nebula-logo-dark.png">
    <img src="../../assets/nebula-logo-light.png" alt="NEBULA community logo" width="220">
  </picture>
</p>

NEBULA is an Italian guild and community on WoW Forever; its site, <https://nebula-community.github.io/giochi/wow-forever/>, has the roster, the loot and the progress that this addon exports to ([[Site Export|Site-Export]]).

## In the game

Open **Settings › Info**, or type `/fdcp about` (`/fdcp about chat` writes the same information in the chat). The only link in the addon is the Ko-fi page. The game cannot open a web page, so it is in a box: **click it and press Ctrl+C** to copy it, then paste it in your browser. The box cannot be edited.

| Box | What it is |
|---|---|
| Support the project | The Ko-fi page, <https://ko-fi.com/finland6738> |

## Version

**1.0.5** is a release of corrections only: on WoW Forever timers can be stopped again and the guild is recognised when the client gives no realm or no guild name; long messages sent together no longer destroy each other, and values that were lost from some answers of the client now arrive. These were found by reading the code and tested offline, not seen in the game. Known limit: on a client without a realm the addon does not write or sync yet. **1.0.4** fixes what the first tests in the real game found: players can join the roster and officers can add them ([[Roster and Nights|Roster-and-Nights]]), the Settings and Rules pages, the loot popup and the master looter window no longer overlap, the Horde / Alliance switch is gone, and the only link in the addon is Ko-fi. **1.0.3** adds the raid readiness check ([[Raid Readiness|Raid-Readiness]]): the master looter sees who lacks enchants or consumables and can notify the raid in `/raid` and by whisper. **1.0.2** adds a read-only API for other addons ([[API for Other Addons|API-for-Addons]]): they can read the credits, the roster and the night, never the attendance, the absences or the council. **1.0.1** was the first published version: the whole addon (roster and nights, credits, loot sessions, council, history and export, settings, three themes, English and Italian) with the NEBULA community logo in the credits. It was built and tested offline; the checks in the real game are listed in the repository's release checklist, so please report anything odd as an issue. The full list of changes is in the [changelog](https://github.com/Finland6738/finland-dragon-credit-points/blob/main/CHANGELOG.md).

## Support

The addon is free. If it helps your guild and you would like to support it, a coffee on Ko-fi is always welcome; a bug report or an idea on GitHub helps just as much.

## Licence and third-party material

The addon is under the **GNU General Public License v3.0**: you may use, study, change and share it under the same terms. It includes the fonts **Outfit**, **JetBrains Mono** and **Orbitron** (SIL Open Font License 1.1) and the libraries **Ace3**, **LibDataBroker-1.1**, **LibDBIcon-1.0** and **AzerothLib**, each under its own free licence; the complete list is in the repository's `docs/third-party.md`. The guild's logo is used with the owner's permission, and so is the NEBULA community logo (shown on this page and on the Info page, dark or light to match the theme); neither is covered by the code's licence.

This is a fan-made addon, not affiliated with or endorsed by Blizzard Entertainment.
