# Official Windows baseline snapshot

This directory is a byte-for-byte archive of the Windows workflow received from
the official Project 2 baseline:

```text
repository: https://github.com/czl0706/tsic-proj2-coin.git
commit:     432e9ace9683961aff70fc0005bb98091c9a4419
```

The active `.vscode/` workflow at the project root now builds and programs
T3-G01-A BIT NUT RUSH. These archived files remain unchanged so the original
Run Task, converters, monitor, ZIP script, project file, and skill patch runner
can always be inspected or compared.

Do not run the archived `run.ps1` when you intend to play BIT NUT RUSH. It opens
the original `hdmi_coin.gprj`, builds the old `src/` tree, and uses Gowin run
mode 5. The current workflow uses the independent `fpga/` tree, SRAM run mode 2
by default, and Flash run mode 6 only after an explicit confirmation.

See `SHA256SUMS` for the preserved file hashes.
