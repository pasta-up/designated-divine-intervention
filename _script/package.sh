#!/usr/bin/env bash
# Builds _release/DesignatedDivineIntervention-<version>-forever.zip. Usage: _script/package.sh [version] (default dev)
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=${1:-dev}
ADDON=DesignatedDivineIntervention
rm -rf _release && mkdir -p _release/stage
cp -r "$ADDON" _release/stage/
sed -i "s/^## Version: .*/## Version: $VERSION/" "_release/stage/$ADDON/$ADDON.toc"
(cd _release/stage && zip -qr "../$ADDON-$VERSION-forever.zip" "$ADDON")
echo "_release/$ADDON-$VERSION-forever.zip"
