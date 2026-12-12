#!/usr/bin/env bash
# From flutter/: a fast gate before the full widget suite.
set -euo pipefail
flutter test --reporter expanded \
  test/trail_shell_outcomes_test.dart \
  test/level_transition_targets_test.dart \
  test/level_transition_test.dart \
  test/sudoku_resume_test.dart \
  test/spatial_rotation_trail_test.dart \
  test/spatial_tatham_trail_test.dart \
  test/spatial_hub_trail_screen_test.dart \
  test/language_trail_test.dart \
  test/arcade_announcer_test.dart \
  test/level_result_test.dart \
  test/shared_outcome_policy_test.dart \
  test/victory_style_test.dart \
  test/design/restart_only_in_pause_test.dart \
  test/spatial_lab_outcome_test.dart
