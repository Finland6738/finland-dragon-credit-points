# AzerothLib in-game checklist / Checklist in gioco di AzerothLib

This is the owner's check of the move to the shared library ([ADR 0013](../adr/0013-which-modules-of-azerothlib.md)) in the real WoW: Forever client: loading, saved data, timers, messages and the names of players. It takes about fifteen minutes alone, and a second player for sections 3 and 4. A session cannot run the game, so every item is **not verified** until the owner ticks it.

Questa è la verifica del proprietario del passaggio alla libreria condivisa ([ADR 0013](../adr/0013-which-modules-of-azerothlib.md)) nel client reale di WoW: Forever: avvio, dati salvati, timer, messaggi e nomi dei giocatori. Richiede circa quindici minuti da soli, e un secondo giocatore per le sezioni 3 e 4. Una sessione non può avviare il gioco, quindi ogni voce è **non verificata** finché il proprietario non la spunta.

> Status / Stato: **checklist ready, owner run pending** / **checklist pronta, esecuzione del proprietario in attesa**.

## 0. Before you start / Prima di iniziare

1. Close the game. If `FinlandDragonCreditPoints.lua` is in the `SavedVariables` folder of your account, copy it somewhere else: it is your way back. / Chiudi il gioco. Se nella cartella `SavedVariables` del tuo account c'è `FinlandDragonCreditPoints.lua`, copialo altrove: serve per tornare indietro.
2. From the repository root, on an up-to-date `main`: / Dalla radice del repository, con `main` aggiornato:

   ```bash
   python -I -X utf8 tools/fetch_libs.py
   python -I -X utf8 tools/install_addon.py --wow "<WoW folder>"
   ```

3. Start the game (a `/reload` is not enough: there are new files) and run `/console scriptErrors 1`. / Avvia il gioco (un `/reload` non basta: ci sono file nuovi) ed esegui `/console scriptErrors 1`.

Write each result as `ok`, `fail` or `not tested`, without names of characters or guilds. / Annota ogni risultato come `ok`, `fail` o `non provato`, senza nomi di personaggi o di gilda.

## 1. Loading / Avvio

| # | Check / Verifica | Expected / Atteso |
|---|---|---|
| 1.1 | Log in and wait a minute. / Entra e aspetta un minuto. | No Lua error. / Nessun errore Lua. |
| 1.2 | Open and close the window with `/fdcp`, and click every tab. / Apri e chiudi la finestra con `/fdcp` e clicca ogni scheda. | Everything opens as before. / Tutto si apre come prima. |
| 1.3 | `/fdcp debug`. | "Errors of the addon" says "none"; the transport line says `registered: yes`. / "Errori dell'addon" dice "nessuno"; la riga del trasporto dice `registrato: sì`. |

## 2. Saved data / Dati salvati

| # | Check / Verifica | Expected / Atteso |
|---|---|---|
| 2.1 | If you had used 1.0.5: look at the theme, the language and the profiles. / Se avevi usato la 1.0.5: guarda tema, lingua e profili. | They are as you left them. / Sono come li avevi lasciati. |
| 2.2 | `/fdcp theme aurora`, drag the minimap button elsewhere, then `/reload`. / `/fdcp theme aurora`, sposta il pulsante della minimappa, poi `/reload`. | Theme and button stay. / Tema e pulsante restano. |
| 2.3 | In **Settings › Profiles** make a new profile, change the theme in it, go back to the first one. Then log out to the character list and log in. / In **Impostazioni › Profili** crea un profilo nuovo, cambia il tema, torna al primo. Poi esci alla lista personaggi e rientra. | Each profile keeps its own theme. / Ogni profilo tiene il suo tema. |
| 2.4 | Close the game completely, start it again and log in. / Chiudi del tutto il gioco, riavvialo ed entra. | Everything of 2.2 and 2.3 is still there. / C'è ancora tutto quello di 2.2 e 2.3. |
| 2.5 | Optional. With the game closed, change `["schema"] = 1` into `["schema"] = 2` inside `["global"]` in the saved file, and keep a copy. Log in, try `/fdcp theme drago`, log out, and compare the two files. Then put the `1` back. / Facoltativo. A gioco chiuso, nel file salvato cambia `["schema"] = 1` in `["schema"] = 2` dentro `["global"]` e tienine una copia. Entra, prova `/fdcp theme drago`, esci e confronta i due file. Poi rimetti `1`. | The theme is refused with a message, and the settings and the data in the file are the same (the client may write the lines in another order). / Il tema viene rifiutato con un messaggio, e impostazioni e dati nel file sono gli stessi (il client può scrivere le righe in un altro ordine). |

## 3. Messages, with a second player / Messaggi, con un secondo giocatore

You need a raid group of two, both with the addon. / Serve un gruppo raid di due persone, entrambe con l'addon.

| # | Check / Verifica | Expected / Atteso |
|---|---|---|
| 3.1 | Both with this version: make the raid, wait twenty seconds, then `/fdcp debug` on both. / Entrambi con questa versione: fate il raid, aspettate venti secondi, poi `/fdcp debug` su entrambi. | `sent`: raid 1 or more, failed 0. `received`: 1 or more, rejected 0. / `inviati`: raid 1 o più, falliti 0. `ricevuti`: 1 o più, respinti 0. |
| 3.2 | The second player with 1.0.5 instead: the same check. / Il secondo giocatore con la 1.0.5: stessa verifica. | The same on both sides. / Lo stesso da entrambe le parti. |
| 3.3 | `/reload` in the raid, wait twenty seconds, `/fdcp debug`. / `/reload` in raid, aspetta venti secondi, `/fdcp debug`. | No error; `sent` raid is 1 or more again. / Nessun errore; `inviati` raid è di nuovo 1 o più. |
| 3.4 | Stay in the raid for a few minutes, enter and leave a dungeon or a raid instance. / Resta in raid qualche minuto, entra ed esci da un'istanza. | No error, and `queued` goes back to 0 outside a fight. / Nessun errore, e `in coda` torna a 0 fuori dal combattimento. |

## 4. Names on WoW Forever / Nomi su WoW Forever

There a player is written `Name-Surname-Forever` ([ADR 0014](../adr/0014-names-of-players-without-realms.md)). Use a test guild or a season you can close: what you write stays in the ledger. The windows show `Name Surname`. / Lì un giocatore si scrive `Nome-Cognome-Forever`. Usa una gilda di prova o una season che puoi chiudere: quello che scrivi resta nel registro. Le finestre mostrano `Nome Cognome`.

| # | Check / Verifica | Expected / Atteso |
|---|---|---|
| 4.1 | As Guild Master or officer, open a season, then `/reload`. / Da Guild Master o officer, apri una season, poi `/reload`. | It opens, and is still open after. / Si apre, ed è ancora aperta dopo. |
| 4.2 | **Roster**: add yourself and a guildmate. / **Roster**: aggiungi te e un compagno di gilda. | Both are in the pool, no error. / Entrambi nel pool, nessun errore. |
| 4.3 | In a raid group of two, open the **Roster › Addon** page. / In un gruppo raid di due, apri la pagina **Roster › Addon**. | Both are listed, with the addon version of each. / Ci sono entrambi, con la versione dell'addon di ciascuno. |
| 4.4 | Two officers with the addon in the guild: one adds a member, the other waits two minutes. / Due officer con l'addon in gilda: uno aggiunge un membro, l'altro aspetta due minuti. | The other sees the member. / L'altro vede il membro. |
| 4.5 | In 4.3 and 4.4 look at the chat for yellow lines "No player named … is currently playing". / In 4.3 e 4.4 guarda in chat se compaiono righe gialle "nessun giocatore con quel nome". | None. If there is one, write whether the name in it has a space or a hyphen. / Nessuna. Se c'è, annota se il nome ha lo spazio o il trattino. |
| 4.6 | In a raid with loot: open a roll, answer and roll, both players. / In raid con un loot: apri un roll, rispondete e rollate entrambi. | Both rolls are in the master looter's window, each beside its player. / I due roll sono nella finestra del master looter, ognuno accanto al suo giocatore. |
| 4.7 | Confirm the award and hand the item over. / Conferma l'assegnazione e consegna l'oggetto. | The item is marked as received and the winner has the credits. / L'oggetto risulta ricevuto e il vincitore ha i crediti. |
| 4.8 | Repeat 4.3 inside a dungeon or raid instance. / Ripeti 4.3 dentro un'istanza. | The same two players, no one listed twice. / Gli stessi due giocatori, nessuno due volte. |
| 4.9 | Look at **Credits**, every page of **Roster**, **Loot** and **History**, with the window at its smallest and at its normal size. / Guarda **Crediti**, tutte le pagine di **Roster**, **Loot** e **Storico**, con la finestra alla misura minima e a quella normale. | Every player has name and surname, nowhere `-Forever`. A name that is too long is cut in the first name (`Thund… Wintermane`), it runs over nothing, and the mouse on the row shows it whole. / Ogni giocatore ha nome e cognome, mai `-Forever`. Un nome troppo lungo è tagliato nel nome (`Thund… Wintermane`), non copre niente, e con il mouse sulla riga si legge intero. |
| 4.10 | Read what the addon writes in chat: an award, an addon notice, `/fdcp council awards`. / Leggi quello che l'addon scrive in chat: un'assegnazione, un avviso sull'addon, `/fdcp council awards`. | Name and surname, with a space. / Nome e cognome, con lo spazio. |
| 4.11 | With Azeroth Accord too, and this addon as its source of the season: open Accord's season page. / Anche con Azeroth Accord, e questo addon come fonte della season: apri la pagina della season di Accord. | Who is in the pool is not in the list of who has not declared. / Chi è nel pool non è nell'elenco di chi non si è dichiarato. |
| 4.12 | **History › Nights**, a night with twenty raiders or more, the window at its smallest. / **Storico › Serate**, una serata con almeno venti raider, finestra alla misura minima. | The list of names stays above the list of what dropped; with the mouse on it you read it whole. / L'elenco dei nomi resta sopra quello degli oggetti; con il mouse sopra si legge intero. |
| 4.13 | As an officer in a raid, the window at its smallest: **Roster › Pool** (put a player on trial with the arrow and back), **Addon** and **Night**. / Da officer in un raid, finestra alla misura minima: **Roster › Pool** (metti in prova un giocatore con la freccia e torna indietro), **Addon** e **Serata**. | No text or button over another, nothing below the edge; the arrow points up on who is on trial and down on the others. / Nessun testo o pulsante sopra un altro, niente oltre il bordo; la freccia è in su per chi è in prova e in giù per gli altri. |
| 4.14 | **Council**, with a vote open and, if it happens, a possible cheating flag. / **Council**, con un voto aperto e, se capita, una segnalazione di possibile imbroglio. | **Vote** is beside the names, **Penalize** does not touch the other buttons, a cut text is whole with the mouse on it. / **Vota** è accanto ai nomi, **Penalizza** non tocca gli altri pulsanti, un testo tagliato si legge intero passando il mouse. |
| 4.15 | **Loot › Session** as the master looter, the window at its smallest, with a proposal on screen and, if it happens, a possible cheating flag. / **Loot › Sessione** da master looter, finestra alla misura minima, con una proposta aperta e, se capita, una segnalazione di possibile imbroglio. | No button touches **Confirm and assign**; the proposal does not run over the candidates; a cut text is whole with the mouse on it. / Nessun pulsante tocca **Conferma e assegna**; la proposta non finisce sui candidati; un testo tagliato si legge intero passando il mouse. |

## 5. Report / Segnalazione

Send the session the items with `fail` or `not tested` and the text of `/fdcp debug`. To go back to 1.0.5, install its package again: it reads the same saved file. / Invia alla sessione le voci `fail` o `non provato` e il testo di `/fdcp debug`. Per tornare alla 1.0.5 reinstalla il suo pacchetto: legge lo stesso file salvato.
