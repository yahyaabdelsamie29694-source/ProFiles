#!/usr/bin/env bash
# Builds dist/ProFiles-<version>.rbz (an .rbz is a zip of the loader + its folder).
set -euo pipefail
cd "$(dirname "$0")"
VER=$(ruby -e 'puts File.read("src/ya_profiles.rb")[/VERSION\s*=\s*.(\d+\.\d+\.\d+)/, 1]')
mkdir -p dist
OUT="dist/ProFiles-$VER.rbz"
rm -f "$OUT"
(cd src && zip -qr "../$OUT" ya_profiles.rb ya_profiles)
echo "$OUT"
