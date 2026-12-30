# Regole di Q*BERTESCHE 2.0.4

Ogni livello contiene quattro round. Un round termina quando tutte le tessere bersaglio hanno il colore obiettivo dopo l’applicazione degli effetti di atterraggio. Il contatore comprende anche le tre tessere Cycle del quarto round.

| Livello | Regola | Stati a ogni atterraggio del giocatore |
|---|---|---|
| 1, 4, 7… | Permanente | 0 → 1 → 1 |
| 2, 5, 8… | Due passaggi | 0 → 1 → 2 → 2 |
| 3, 6, 9… | Reversibile | 0 → 1 → 0 |

Il sabotatore fa arretrare di uno stato la tessera visitata, fino al minimo di zero. Ogni salto del giocatore applica il colore una volta. Completare di nuovo uno stato già premiato nello stesso round mantiene il punteggio già assegnato.

Il primo round ha due terrazze, il secondo tre. Il terzo introduce uno snodo e il quarto ne contiene due. Il ribaltamento cambia i collegamenti aperti, conservando identità e colore delle tessere. Il movimento dei personaggi in volo termina sulla destinazione stabilita alla partenza.

[Comandi e percorso Cycle](docs/PLAYER_GUIDE.md) · [Configurazione dei livelli](data/README.md)
