# Crediti e info

> **Costruita, non ancora vista in gioco.** La pagina funziona nei test offline; come appare nel gioco vero è ancora da confermare. [English](About)

![La pagina Info](../specs/mockups/fdcp-about-it.webp)

*Mockup, non uno screenshot del gioco.*

**Finland Dragon Credit Points** è stato ideato e realizzato da **Finland** per la gilda italiana **NEBULA**. Gestisce il loot della gilda a crediti: ogni serata di raid, ogni drop e ogni assegnazione finiscono in un registro che tutta la gilda può controllare, e i crediti si calcolano sempre da lì.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../assets/nebula-logo-dark.png">
    <img src="../../assets/nebula-logo-light.png" alt="Logo della community NEBULA" width="220">
  </picture>
</p>

NEBULA è una gilda e community italiana su WoW Forever; il suo sito, <https://nebula-community.github.io/giochi/wow-forever/>, ha il roster, il loot e i progressi su cui questo addon esporta ([[Esportazione per il sito|Site-Export-it]]).

## In gioco

Apri **Impostazioni › Info**, oppure scrivi `/fdcp about` (`/fdcp about chat` scrive le stesse informazioni in chat). L'unico link nell'addon è la pagina Ko-fi. Il gioco non può aprire una pagina web, quindi sta in una casella: **cliccaci e premi Ctrl+C** per copiarlo, poi incollalo nel browser. La casella non si può modificare.

| Casella | Cos'è |
|---|---|
| Sostieni il progetto | La pagina Ko-fi, <https://ko-fi.com/finland6738> |

## Versione

**1.0.5** è una versione di sole correzioni: su WoW Forever i timer si possono di nuovo fermare e la gilda viene riconosciuta quando il client non dà il reame o il nome della gilda; i messaggi lunghi inviati insieme non si distruggono più a vicenda e i valori che andavano persi in alcune risposte del client ora arrivano. Sono difetti trovati leggendo il codice e provati offline, non visti in gioco. Limite noto: su un client senza reame l'addon non scrive e non si sincronizza ancora. **1.0.4** corregge ciò che hanno trovato le prime prove nel gioco vero: i giocatori possono entrare nel roster e gli officer possono aggiungerli ([[Roster e Serate|Roster-and-Nights-it]]), le pagine di Impostazioni e Regole, il popup del loot e la finestra del master looter non si sovrappongono più, il selettore Orda / Alleanza non c'è più e l'unico link nell'addon è Ko-fi. **1.0.3** aggiunge il controllo della preparazione del raid ([[Preparazione del raid|Raid-Readiness-it]]): il master looter vede chi non ha incantamenti o consumabili e può avvisare il raid in `/raid` e con un sussurro. **1.0.2** aggiunge un'API in sola lettura per gli altri addon ([[API per altri addon|API-for-Addons-it]]): possono leggere crediti, roster e serata, mai presenze, assenze o council. **1.0.1** è stata la prima versione pubblicata: tutto l'addon (roster e serate, crediti, sessioni di loot, council, storico ed esportazione, impostazioni, tre temi, italiano e inglese) con il logo della community NEBULA nei crediti. È stato costruito e provato offline; le verifiche nel gioco vero sono nella checklist di rilascio del repository, quindi segnala ogni stranezza con una issue. L'elenco completo delle modifiche è nel [changelog](https://github.com/Finland6738/finland-dragon-credit-points/blob/main/CHANGELOG.md).

## Sostegno

L'addon è gratuito. Se aiuta la tua gilda e ti va di sostenerlo, un caffè su Ko-fi è sempre gradito; anche una segnalazione o un'idea su GitHub aiutano molto.

## Licenza e materiale di terzi

L'addon è sotto la **GNU General Public License v3.0**: puoi usarlo, studiarlo, modificarlo e condividerlo alle stesse condizioni. Include i font **Outfit**, **JetBrains Mono** e **Orbitron** (SIL Open Font License 1.1) e le librerie **Ace3**, **LibDataBroker-1.1**, **LibDBIcon-1.0** e **AzerothLib**, ciascuna con la propria licenza libera; l'elenco completo è in `docs/third-party.md` del repository. Il logo della gilda è usato con il permesso del proprietario, e così il logo della community NEBULA (qui e nella pagina Info, scuro o chiaro secondo il tema); nessuno dei due è coperto dalla licenza del codice.

Addon creato da fan, non affiliato né approvato da Blizzard Entertainment.
