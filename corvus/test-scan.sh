#!/bin/bash
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
fixture="$(mktemp -d)"
trap '/usr/bin/find "$fixture" -depth -delete' EXIT
mkdir "$fixture/root" "$fixture/root/Fixture.app"
dd if=/dev/zero of="$fixture/root/a.bin" bs=1048576 count=1 2>/dev/null
cp "$fixture/root/a.bin" "$fixture/root/b.bin"
ln "$fixture/root/a.bin" "$fixture/root/hard-link"
ln -s "$fixture/root/b.bin" "$fixture/root/symlink.bin"
touch -t 200001010000 "$fixture/root/old.txt"
touch "$fixture/root/recent.txt"
cp "$fixture/root/a.bin" "$fixture/root/Fixture.app/package-data"
"$here/scan" --root "$fixture/root" --min-mib 1 --age 30 --duplicates --json > "$fixture/report.json"
python3 - "$fixture/report.json" <<'PY'
import json
import sys
from pathlib import Path
report = json.loads(Path(sys.argv[1]).read_text())
items = {Path(row["path"]).name: row["kind"] for row in report["candidates"]}
assert items["old.txt"] == "older-file"
assert items["Fixture.app"] == "app-review"
assert not {"recent.txt", "package-data", "symlink.bin"} & items.keys()
assert len(report["duplicateGroups"]) == 1
copies = {Path(path).name for path in report["duplicateGroups"][0]}
assert len(copies) == 2 and "b.bin" in copies and copies & {"a.bin", "hard-link"}
assert sum(name in items for name in ("a.bin", "hard-link")) == 1
assert all(path.is_file() for path in (Path(sys.argv[1]).parent / "root").glob("*.bin"))
print("Verified metadata, duplicates, hard links, symlinks, app boundaries and non-destructive scan.")
PY
