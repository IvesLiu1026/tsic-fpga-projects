# Official Windows baseline snapshot

This directory is a byte-for-byte archive of the Windows workflow received from
the official Project 2 baseline:

```text
repository: https://github.com/czl0706/tsic-proj2-coin.git
commit:     432e9ace9683961aff70fc0005bb98091c9a4419
```

The active `.vscode/` workflow at the project root now builds and programs
T4-B Dino Game from the fixed `dino_game.gprj`. These archived files remain
unchanged so the original Run Task, converters, monitor, ZIP script, project
file, and skill patch runner can always be inspected or compared.

Do not run the archived `.vscode/run.ps1` when you intend to program Dino Game.
It opens the original `hdmi_coin.gprj`, may select a different generated `.fs`,
and uses Gowin run mode 5. The active workflow builds a disposable staged copy
of `dino_game.gprj`, consumes only its fixed `impl/pnr/dino_game.fs`, uses SRAM
run mode 2 by default, and allows Flash run mode 6 only after the exact typed
confirmation `FLASH T4-B DINO`.

See `SHA256SUMS` for the preserved file hashes.
