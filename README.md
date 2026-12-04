# Stone Age

Versione digitale di **Stone Age** (Bernd Brunnhofer, 2008) fatta con Godot 4.7: piazzamento lavoratori nell'età della pietra,
da 1 a 4 giocatori. Si gioca qui: https://tannoiser2.github.io/Stone-Age/

## Cosa c'è

- **Regole complete del gioco base**: 36 carte Civiltà, 28 tessere Capanna, regole per 2 e 3 giocatori, punteggio finale con serie di
  carte verdi e moltiplicatori, spareggio.
- **Tabellone 3D a diorama**: il disegno originale steso su un rilievo con montagne, colline, cascata e bosco; capanne del villaggio;
  ai lati dello schermo le plance originali dei giocatori (due a sinistra, due a destra) con lavoratori, cibo, risorse, attrezzi, capanne e carte.
- **Miniature animate**: un cavernicolo e una donna (modello di Stefano) riggati e animati con Meshy; ogni tribù comincia con 3 uomini e 2 donne,
  e alla capanna vanno un uomo e una donna. Capanna, edificio e campo di grano (modelli di Stefano) coprono i disegni del villaggio. Cammina fino al luogo scelto e lavora: lancia per la
  caccia, colpi d'ascia nella foresta, raccolta per argilla, oro e campo, martello per pietra e attrezzi.
- **Mammut nel terreno di caccia**: pascolano, scappano quando arrivano i cacciatori e uno cade se la caccia dà cibo.
- **Espansione «Alla Meta con Stile»** (opzione nel menu): fino a 5 tribù, denti alla caccia, Commerciante e lastra degli scambi, quinta carta pagata con i denti, 9 carte e 9 capanne nuove (botteghe del legno e dell'oro comprese), mappa sovrapposta sul tabellone 3D. **Tessere Spielbox** come opzione a parte. Le immagini vengono dalle scansioni di Stefano (`tools/espansione.py`).
- **Vista 2D**: lo stesso tavolo piatto e visto dall'alto, con le pedine a disco.
- **Solitario** contro l'Automa di Ricardo Norton (griglia 10x10 e 20 carte), tre difficoltà.
- **IA** per le tribù senza giocatore e partite a turni sullo stesso schermo.
- **Tavolo sulla TV con i telefoni**: la TV (o l'iPad, o il computer) apre una stanza e mostra il codice QR; ogni giocatore decide dal
  telefono con una pagina semplice, senza mappa. Chi ha un computer o un iPad può entrare nella stanza anche con il gioco completo.
- **Salvataggi**: la partita si riprende dal menu; una copia va su Firebase (`stoneage/salvataggi`), le stanze stanno in `stoneage/rooms`.
- Camera: trascinare per spostarsi, rotella o pizzico per lo zoom, tasto destro o due dita per girare e inclinare.

## Struttura

- `scripts/dati.gd` carte, tessere, luoghi del tabellone, griglia dell'Automa
- `scripts/motore.gd` regole: lo stato è un dizionario salvabile in JSON, le mosse lecite stanno in `azioni()`
- `scripts/ia.gd` avversario artificiale
- `scripts/tavolo.gd` diorama 3D, vista 2D, miniature, camera con mouse e tocco
- `scripts/main.gd` menu, pannelli, scelte, stanza online
- `scripts/rete.gd` + `web/js/` ponte con Firebase e pagina dei telefoni (`web/telefono.html`)
- `tools/` estrazione della grafica dal modulo di Tabletop Simulator, rilievo del tabellone, unione delle animazioni Meshy,
  controllo dei caratteri, costruzione della versione web
- `tests/sim.gd` partite automatiche, `tests/foto.gd` fotografie dell'interfaccia, `tests/web.py` prova con TV e telefoni nel browser

## Prove

```
godot --headless --path . -s tests/sim.gd -- 40
python3 tools/controlla_glifi.py
tools/costruisci_web.sh godot
```

## Pubblicazione

Il workflow `Pubblica` parte a mano (Actions → Pubblica → Run workflow) oppure con un commit che contiene `[pubblica]` nel messaggio.

Grafica del gioco originale di Michael Menzel, usata per uso personale.

Il mammut è il modello «MAMMOTH» di seth the yutyrannus (https://sketchfab.com/3d-models/mammoth-5e0a1d6bb8a74c0f906bafa34cffa0c5),
licenza CC-BY-4.0, usato con le sue animazioni (cammina, corre, cade).
