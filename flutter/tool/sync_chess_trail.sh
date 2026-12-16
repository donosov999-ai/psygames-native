#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:---check}" in
  --check) write=false ;;
  --write) write=true ;;
  *) echo "Usage: $0 [--write|--check]" >&2; exit 2 ;;
esac
if [[ ! -f .dart_tool/package_config.json ]]; then
  flutter pub get --offline
fi
flutter test --no-pub test/chess_trail_source_test.dart \
  --plain-name 'shared generator verifies the published chess asset and routes' \
  --dart-define="CHESS_TRAIL_WRITE=$write"
dart tool/sync_chess_puzzle_trail.dart "${1:---check}"
