# Pubblicare Q*Bert Pyramid con WSGI

Il pacchetto Runtime contiene il gioco, la classifica e un adattatore WSGI.
Servono Python 3.10 o successivo con SQLite, un server WSGI con HTTPS e una
directory scrivibile che mantenga i dati fra un riavvio e l’altro.

## Preparare i file

Estrarre l’archivio Runtime in una directory privata del server. Al suo
interno si trovano `site/` e `server/`. Creare una directory distinta per
la classifica, fuori da `site/`. Concedere all’utente del processo WSGI
il permesso di scrittura nella directory dei dati.

## Configurare l’applicazione

Aggiungere la directory `server/` al percorso di ricerca dei moduli Python.
Impostare queste variabili nell’ambiente del processo WSGI, sostituendo
gli esempi con i valori della propria installazione.

| Variabile | Esempio | Funzione |
| --- | --- | --- |
| `QBERT_SITE_ROOT` | `/srv/game/site` | Directory che contiene `80_arcade_games/` |
| `QBERT_SCORE_DB` | `/srv/data/scores.sqlite3` | File persistente della classifica |
| `QBERT_PUBLIC_ORIGIN` | `https://game.example.org` | Origine HTTPS del gioco, senza percorso |
| `QBERT_HOME_URL` | `https://www.example.org/` | Pagina aperta dal pulsante HOME |

Configurare il server per caricare `hosted_wsgi:application`. Se richiede
un file di ingresso Python, usare il seguente contenuto dopo aver configurato
le variabili e il percorso dei moduli.

```python
from hosted_wsgi import application
```

Dedicare un host al gioco. L’adattatore reindirizza la radice `/` alla
homepage e gestisce sia i file del gioco sia l’API della classifica.
Lasciare all’adattatore tutte le richieste sotto `/80_arcade_games/qbert/`,
comprese quelle per `api/leaderboard`. Tenere privati la directory dei dati,
gli archivi, il codice del server e la configurazione locale.

## Collaudo e aggiornamenti

1. Aprire `/80_arcade_games/qbert/` nel browser e avviare il gioco.
2. Controllare che il server restituisca `.wasm` come `application/wasm` e
   `.pck` come `application/octet-stream`.
3. Controllare che una richiesta GET a `/80_arcade_games/qbert/api/leaderboard`
   restituisca JSON. Verificare il pulsante HOME.
4. Su un database di prova, salvare un punteggio e verificarlo da un altro
   browser anche dopo il riavvio del servizio.

Per aggiornare il gioco, fare un backup coerente con l’API di SQLite oppure
a servizio fermo. Estrarre la nuova versione in una cartella separata,
mantenere il percorso del database e conservare la configurazione precedente.
Prima di ripristinare il software verificare la compatibilità dello schema.
