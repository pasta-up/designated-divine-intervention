#!/usr/bin/env bash
# Offline checks: Lua syntax, TOC file list, unit tests with a stubbed WoW API, packaging. Needs lua5.1, luac5.1, zip, unzip.
set -euo pipefail
cd "$(dirname "$0")/.."
status=0
ADDON=DesignatedDivineIntervention

echo "== Lua syntax"
for f in "$ADDON"/*.lua tests/*.lua; do luac5.1 -p "$f" || status=1; done

echo "== TOC references"
while IFS= read -r line; do
    line=${line%$'\r'}
    [[ -z "$line" || "$line" == \#* ]] && continue
    [ -f "$ADDON/$line" ] || { echo "FAIL: TOC lists missing file $line"; status=1; }
done < "$ADDON/$ADDON.toc"
grep -q '^## Interface: 16001' "$ADDON/$ADDON.toc" || { echo "FAIL: TOC is not Forever (16001)"; status=1; }

echo "== Unit tests"
lua5.1 tests/test_ddi.lua || status=1

echo "== Package build"
_script/package.sh test >/dev/null || status=1
zip="_release/$ADDON-test-forever.zip"
unzip -p "$zip" "$ADDON/$ADDON.toc" | grep -q '^## Version: test' || { echo "FAIL: packaged TOC version"; status=1; }
for f in Core.lua UI.lua Options.lua; do unzip -l "$zip" | grep -q "$ADDON/$f" || { echo "FAIL: zip lacks $f"; status=1; }; done

[ "$status" -eq 0 ] && echo "All checks passed" || echo "Some checks FAILED"
exit "$status"
