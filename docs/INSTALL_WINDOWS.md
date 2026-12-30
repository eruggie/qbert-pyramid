# Avvio su Windows 11 x64

1. Estrai l’intero ZIP portabile in una cartella.
2. Verifica che `QBERTESCHE.exe` e `QBERTESCHE.pck` siano affiancati.
3. Avvia `QBERTESCHE.exe` e scegli **Nuova partita**.

Il gioco funziona offline. Il pacchetto contiene il motore e le risorse. Se l’avvio segnala un file PCK mancante, estrai di nuovo lo ZIP completo.

Le impostazioni e la classifica sono in `%APPDATA%\QBERTESCHE\`. Le edizioni precedenti di Q*Bert Pyramid usano un’altra cartella.

## Controllare il download

In PowerShell esegui `Get-FileHash -Algorithm SHA256 .\nome-archivio.zip` sostituendo il nome del file. Confronta il risultato con la voce corrispondente in `SHA256SUMS.txt` distribuito accanto allo ZIP. Il file omonimo dentro lo ZIP elenca le impronte dei singoli file estratti.

[Guida al gioco](PLAYER_GUIDE.md) · [Novità](qbertesche/RELEASE_NOTES_2.0.md)
