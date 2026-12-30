# Grafica di Q*BERTESCHE

- `assets/escher/actors.svg` contiene le pose di riposo, salto e atterraggio del protagonista e del frate, in quattro direzioni.
- `assets/escher/capture.svg` contiene la posa di cattura.
- `assets/escher/icon.svg` e `icon.ico` forniscono le icone del progetto e dell’eseguibile Windows.

La grafica vettoriale è definita da `tools/generate_escher_art.py`. Le icone multirisoluzione usano anche `tools/generate_escher_icon.gd` e `tools/pack_escher_icon.py`.

`PyramidView` disegna terrazze, gradini, archi, snodi e sagome Cycle in base allo stato delle tessere. Le palette cambiano a ogni round.

Le risorse originali della variante sono distribuite con licenza GPL-3.0-only. [Registro delle risorse](../ASSET_LICENSES.md)
