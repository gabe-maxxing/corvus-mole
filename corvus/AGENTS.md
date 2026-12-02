# Corvus Silt contributor instructions

## Boundaries

Keep the user-facing scan read-only. Work in a temporary fixture before testing an actual directory. Keep the upstream license and copyright. Do not copy the proprietary Mole application or third-party mole artwork. Silt's original 32×32 portrait is the Corvus Court asset in this directory.

Do not upload home-directory inventory, authentication data, application data, or absolute paths from a live machine. Public PR evidence should use synthetic filenames. No root privileges, Full Disk Access, background daemon, or telemetry are needed for this tool.

## Code map

- `scan` resolves the checked-in Swift program relative to the launcher.
- `scan.swift` enumerates requested roots, produces a report, and optionally hashes equal-size candidates.
- `reveal` selects a manually chosen local path in Finder.
- `test-scan.sh` makes temporary fixtures and exercises the packaged CLI contract.
- `silt.png` is the transparent Court portrait.

Keep directory traversal separate from classification. Age and size are ranking signals. Keep duplicate matching opt-in. When adding a write-capable flow, keep it separate from scanning, use a small reviewed selection, validate file identity at execution time, and offer recoverable Trash semantics.

## Handoff sequence

1. Read the upstream repository instructions and this file.
2. Run `./corvus/test-scan.sh` and record results.
3. For Hub integration, consume the documented JSON locally. Keep GPL-derived code in this fork and connect through the CLI boundary. Expose read-only results first.
4. For app cleanup, plan a separate application-bundle review covering app data, owned paths, and recovery. Large code checkouts, package bundles and inactive applications need different explanations.
5. Review the diff for credentials and live paths, and use `git archive` to hand off a clean snapshot of tracked files.
