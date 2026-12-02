# Silt · the Corvus disk scout

![Silt, an original pixel mole from the Corvus Court](silt.png)

Silt starts with inspection. It ranks large and older files, shows application bundles for review, and can look for exact content duplicates on demand. The inherited Mole CLI is a separate entry point and has its own cleanup and uninstall behavior. The fork retains upstream's GPL-3.0 license and attribution.

```sh
./corvus/scan
./corvus/scan --root ~/Downloads --root ~/Movies --min-mib 250 --age 365
./corvus/scan --root ~/Downloads --min-mib 25 --duplicates --json
./corvus/reveal "/absolute/path/from/the/report"
```

With no roots, Silt checks Downloads, Desktop, Documents, Movies and /Applications. Pass an explicit root to include other directories. It skips hidden entries, symbolic links, iCloud items detected by Foundation, and package contents. Files are listed by logical size. Application bundles are listed separately with no estimated byte size. The output contains local paths, so keep real reports off public GitHub.

The age filter is based on modification date. Access date is shown as a hint and can be affected by the operating system or this scanner's optional hashing. Exact duplicate groups use equal size and SHA-256. Hard-link aliases are counted once. APFS clones and compression mean logical bytes do not necessarily translate into reclaimable space. One existing copy can still be required by another application or project.

The scanner runs locally and uses no administrator privileges or network services. The default scans metadata. Duplicate mode reads regular-file contents, rechecks identity, and skips files that change while hashing. It has no deletion operation. Inspect shortlisted paths in Finder with `corvus/reveal` and use the Trash for items you choose to remove.
