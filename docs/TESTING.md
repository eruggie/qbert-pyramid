# Test della variante Windows 2.0.4

Dalla radice del progetto esegui `bash tools/doctor.sh` per verificare Godot e i template. Esegui `bash tools/test.sh` per le prove Python, l’importazione e la suite GDScript. Ogni sessione scrive i log e `report.json` in una cartella dedicata sotto `.local-state/`.

| Area | Verifica |
|---|---|
| Colori | Confronto con le regole 1.1, regressione del sabotatore e completamento dell’ultima tessera |
| Percorsi | Salti riproducibili nei quattro round, comprese le configurazioni degli snodi |
| Avversari | Vie d’uscita, cambio di orientamento in volo, stasi e catture simultanee |
| Input | Equivalenza fra lettere, frecce e tastierino, pausa e menu |
| Profilo | Persistenza delle impostazioni e isolamento delle prove dalla classifica |
| Pacchetti | Integrità dei file, controllo dei percorsi, manifest e checksum |

La versione 2.0.4 ha superato 185 test GDScript con 187.650 asserzioni e 20 test Python, di cui 13 sul confezionamento e 7 sulle risorse.

La verifica grafica dei sorgenti su Linux comprende i quattro round a 960×540, 1280×720 e 1920×1080. La schermata del README mostra l’uscita dal mosaico dopo quattro salti.

Per il controllo di avvio su Windows esegui `tests/tooling/test_escher_windows.ps1` con i parametri `-RuntimePath` per la cartella estratta e `-EvidencePath` per i risultati. In modalità predefinita il gioco parte senza finestra con audio simulato. La [prova manuale](qbertesche/WINDOWS_TEST.md) copre i comandi e l’uscita audio reale.
