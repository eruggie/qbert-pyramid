# Avviare ed esportare Q*BERTESCHE 2.0.4

Per giocare dai sorgenti importa `project.godot` in Godot 4.7.2 standard. Apri il progetto e premi **F5**. Il progetto usa GDScript e il renderer Compatibility. **F8** termina la sessione.

## Ambiente di compilazione

Gli script usano Linux x86_64 o WSL2 con Bash 5.1+, Python 3.10+, Git, zip, unzip e GNU coreutils. Installa Godot 4.7.2 standard con i template di esportazione della stessa versione. [Versioni e impronte SHA-256](../tools/toolchain.json)

Per indicare percorsi diversi da quelli predefiniti usa `GODOT_BIN` per l’eseguibile e `GODOT_TEMPLATE_DIR` per la cartella contenente `version.txt` e i template Windows x86_64.

```bash
git clone --branch windows/qbertesche-2.0.4 --single-branch https://github.com/eruggie/qbert-pyramid.git
cd qbert-pyramid
bash tools/doctor.sh
bash tools/test.sh
bash tools/build_windows.sh
```

Per riprodurre una revisione precisa seleziona il commit registrato in `BUILD_INFO.json` prima dell’esportazione. Lo script di build ripete i test, esporta il preset **Windows Desktop**, verifica le scene nel PCK e scrive i pacchetti in una nuova cartella sotto `builds/`.

## Archivio sorgenti separato

Dopo aver estratto `QBertPyramid-source.zip`, esegui `sha256sum -c ../SOURCE_FILES.sha256` dentro `source/`. Il file `PROVENANCE.json` identifica la revisione di origine. Per usare gli script da un archivio estratto, inizializza un repository con `git init`, aggiungi i sorgenti con `git add .` e crea un commit locale prima della build. Il nuovo pacchetto riporterà l’identificativo di quel commit.

[Verifiche](TESTING.md) · [Guida a Windows](INSTALL_WINDOWS.md)
