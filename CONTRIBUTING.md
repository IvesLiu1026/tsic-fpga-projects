# Contributing

Contributions are welcome when they preserve authorship, reproducibility, and hardware verification boundaries.

## Before changing a project

1. Read the root README, the target project's README, and its architecture, integration, and verification notes.
2. Preserve the official baseline repository and full commit identity.
3. Do not replace student-provided requirements or assets with another team's complete game.
4. Keep Windows-first `.cmd`, PowerShell, `.gprj`, and `.vscode` workflows intact unless the change explicitly targets that workflow. Add macOS support through separate shell scripts or targets.
5. Keep source assets, deterministic generated assets, runtime assets, and RTL preview evidence separate.

## Verification

Run the target project's documented tests. A browser mirror, RTL frame, Gowin P&R report, and physical-board test prove different things and must not be substituted for one another. Do not label a project `ready` or `final` while its documented hardware gates remain open.

## Public-tree rules

Do not commit:

- raw submission archives or grading/course administration;
- `build/`, `impl/`, release ZIPs, `.fs` bitstreams, wave dumps, caches, or editor user files;
- API keys, access tokens, private keys, machine-specific absolute paths, or nested `.git` metadata;
- art without a provenance note and clear reuse boundary.

Run before opening a pull request:

```bash
./scripts/audit-public-tree.sh
```

The repository-level CI performs public-tree, shell, Python, and JavaScript syntax checks. Full RTL and Gowin validation remains project-specific.
