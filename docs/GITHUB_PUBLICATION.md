# GitHub Release e GitHub Pages — Web 1.2.1

La versione originale della documentazione è conservata nel tag `v1.2.1`
del 17 novembre 2026. Questa guida spiega come pubblicare una propria
installazione mantenendo separati il sito statico e il servizio di gioco.

## Release ufficiale

Repository: `eruggie/qbert-pyramid`; tag stabile **v1.2.1** sul commit definitivo.
Windows v1.1.0 e Web v1.2.0 mantengono tag e asset originali. La versione 1.2.1 è ricostruita
con Godot e template 4.7.2: non si rinominano gli ZIP delle versioni precedenti.
Le release GitHub identificano un tag e possono allegare binari e note:
[documentazione ufficiale](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases).

Asset principali: Runtime, Complete, Source, WebStatic e SHA256SUMS.txt.
Rapporto QA, evidenze e BUILD_INFO possono essere allegati separatamente.
Runtime serve a giocare senza Godot; Complete aggiunge tutti i sorgenti.
I download “Source code” automatici di GitHub sono sorgenti, non il runtime.

Prima di rendere pubblica la release verificare suite, export, ZIP, manifest,
identità commit/tag, avvio dopo estrazione e checksum. Dopo l'upload scaricare
nuovamente gli asset pubblici e confrontarne gli hash.

## Sito e classifica

La voce [80 Arcade Games](https://eruggie.github.io/it/#arcade) del sito personale
apre il gioco. Per replicare questa configurazione, pubblicare su GitHub Pages
solo le pagine statiche e le risorse destinate ai visitatori. Il gioco e la
classifica condividono la stessa origine HTTPS e richiedono un
[server WSGI con spazio persistente](WSGI_DEPLOY.md).

Conservare le credenziali, la configurazione del server e i rapporti di
collaudo fuori dal repository pubblico. Verificare il collegamento al gioco
prima di pubblicarlo.

## Preparazione e attivazione Pages

Dopo il deployment del gioco e dell'API sul backend scelto, usare il suo URL:

```bash
python3 tools/prepare_pages.py /percorso/al/runtime/site /nuova/cartella/pages-output \
  --game-url https://HOST-REALE/80_arcade_games/qbert/
```

Sostituire HOST-REALE con il dominio del gioco. Lo strumento prepara una
pagina di esempio nella cartella di destinazione. Per integrare il gioco
in un sito esistente basta aggiungere il collegamento alla propria pagina.

1. Scegliere il repository del proprio sito.
2. Per un nuovo sito, copiare nella radice di `main` i file pubblici
   generati e `.nojekyll`. Verificare i collegamenti e le licenze.
3. Eseguire commit e push. In Settings → Pages scegliere Deploy from a branch,
   ramo main e cartella `/ (root)`; oppure usare l'equivalente API GitHub Pages.
4. Attivare HTTPS e attendere l'esito della build Pages. Controllare home e link
   dall'esterno e con un browser desktop.
5. Sul sottodominio dedicato al gioco configurare la radice `/` come redirect
   verso la propria homepage. HOME e la voce di menu continueranno a
   usare il percorso relativo `../../`. Non cambiare la radice di un sito che
   ospita altri contenuti. In localhost HOME torna alla home locale.
6. Verificare gioco/API HTTPS, MIME WASM/PCK, audio, focus, classifica condivisa,
   salvataggio e lettura da un altro profilo, quindi persistenza al riavvio.

Fonti ufficiali verificate il 17 novembre 2026:
[sorgente Pages](https://docs.github.com/en/pages/getting-started-with-github-pages/configuring-a-publishing-source-for-your-github-pages-site),
[API Pages](https://docs.github.com/en/rest/pages/pages),
[limiti Pages](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits).
GitHub Free supporta Pages da repository pubblici. Eventuali dominio proprio
e hosting backend hanno condizioni separate; Google AI Plus non li include
automaticamente.
