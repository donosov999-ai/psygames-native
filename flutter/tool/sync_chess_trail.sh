#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:---check}" in
  --write) write=true ;;
  --check) write=false ;;
  *) echo "Usage: $0 [--write|--check]" >&2; exit 2 ;;
esac
if [[ ! -f .dart_tool/package_config.json ]]; then
  flutter pub get --offline
fi
flutter test --no-pub test/chess_trail_source_test.dart --dart-define="CHESS_TRAIL_WRITE=$write"
