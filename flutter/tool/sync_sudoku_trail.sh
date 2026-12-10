#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

case "${1:---write}" in
  --write) write=true ;;
  --check) write=false ;;
  *) echo "Usage: $0 [--write|--check]" >&2; exit 2 ;;
esac

if [[ ! -f build/tatham/libtatham.dylib && ! -f build/tatham/libtatham.so ]]; then
  bash tool/build_tatham.sh
fi
if [[ ! -f .dart_tool/package_config.json ]]; then
  flutter pub get --offline
fi
flutter test --no-pub test/sudoku_trail_plan_test.dart \
  --dart-define=PSYGAMES_SYNC_SUDOKU_TRAIL=true \
  --dart-define="PSYGAMES_WRITE_SUDOKU_TRAIL=$write"
