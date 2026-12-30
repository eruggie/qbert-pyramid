# Struttura della variante Windows

| Componente | Responsabilità |
|---|---|
| [PyramidBoard](scripts/core/pyramid_board.gd) | Identità, stati cromatici e completamento delle tessere |
| [EscherLayout](scripts/core/escher_layout.gd) | Orientamento, snodi e percorso Cycle |
| [PyramidWorld](scripts/core/pyramid_world.gd) | Avversari, stasi e scelta dei percorsi |
| [PyramidGame](scripts/core/pyramid_game.gd) | Partita, collisioni e avanzamento dei round |
| [PyramidView](scripts/presentation/pyramid_view.gd) | Disegno, animazioni e indicazioni di percorso |
| [DirectionalInputAdapter](scripts/input/directional_input_adapter.gd) | Traduzione delle azioni di movimento |
| [PlayerProfile](scripts/core/player_profile.gd) | Impostazioni e classifica locale |

[Regole](SPEC.md) · [Test](docs/TESTING.md)
