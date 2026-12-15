#!/usr/bin/env bash
# From flutter/: a fast gate before the full widget suite.
set -euo pipefail
flutter test --reporter expanded \
  test/game_clock_discipline_test.dart \
  test/targets_grid_test.dart \
  test/targets_grid_screen_test.dart \
  test/authored_hub_trail_test.dart \
  test/search_trail_guest_test.dart \
  test/hub_trail_memory_hearing_flow_test.dart \
  test/trail_shell_outcomes_test.dart \
  test/shared_trail_core_test.dart \
  test/trail_credit_service_test.dart \
  test/span_trail_real_credit_test.dart \
  test/sorting_trail_transit_test.dart \
  test/counting_trail_guest_test.dart \
  test/math_slider_screen_test.dart \
  test/span_grid_trail_test.dart \
  test/attention_trail_screen_test.dart \
  test/attention_phased_restore_test.dart \
  test/attention_trail_risk_test.dart \
  test/attention_switching_resume_test.dart \
  test/attention_iowa_resume_test.dart \
  test/attention_prl_resume_test.dart \
  test/attention_bart_resume_test.dart \
  test/attention_wcst_resume_test.dart \
  test/attention_gonogo_resume_test.dart \
  test/attention_stop_signal_resume_test.dart \
  test/attention_inhibition_resume_test.dart \
  test/attention_posner_resume_test.dart \
  test/attention_ant_resume_test.dart \
  test/attention_cpt_resume_test.dart \
  test/level_transition_targets_test.dart \
  test/level_transition_test.dart \
  test/fractal_outcome_test.dart \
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
