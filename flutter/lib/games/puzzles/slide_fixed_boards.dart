/// The already validated Slide L4–20 boards, ported from the exact game IDs
/// in the spatial author’s ordinary-chain.json. Their seeds and level numbers
/// are unchanged; opening them need not run the expensive generator again.
const _slide8x6 = {
  1956587472: 'w9md1ad1d1aw2d7d1d6ad1aw2ad1a2d1efewa2d1a2efew8,6,3,74',
  50: 'w9md1ad1a2w2d7d1ad1d8d8w2ad1d7d1aefewa4d1efew8,6,3,55',
  34: 'w9md1ad1ad1w2d7d1d7a3w2a2d7d1aefewad1a2d1efew8,6,3,61',
  52: 'w9md1ad1ad1w2d7d1a2d1aw2a4d1efewd8d8d8d1aefew8,6,3,70',
  1: 'w9md1a2d1aw2d7d1a3d8w2a2d7d1d8efewd8a3d1efew8,6,3,73',
  13: 'w9md1ad1a2w2d7d1ad1a2w2a2d1d8aefewad7d1ad1efew8,6,3,76',
  22: 'w9md1a2d1aw2d7d1a2d1d8w2ad1ad1aefewad1d7d1d8efew8,6,3,87',
  24: 'w9md1a3d1w2d7d1a3d8w2ad1d8ad8efewad1ad8aefew8,6,3,93',
  30: 'w9md1ad1d1aw2d7d1a3d8w2a3d1aefewa2d1d8d8efew8,6,3,101',
  21: 'w9md1a2d1aw2d7d1d8d7d1aw2a2d1a2efewd8a2d8d8efew8,6,3,104',
  36: 'w9md1a2d1d1w2d7d1d8ad1aw2a2d1a2efewd8a2d8d8efew8,6,3,108',
  58: 'w9md1ad1d1aw2d7d1ad1d8aw2a5efewa2d7d1aefew8,6,3,122',
  55: 'w9md1ad1ad1w2d7d1a2d1aw2a3d1d1efewa4d1efew8,6,3,123',
  43: 'w9md1a3d1w2d7d1ad1d7d1w2ad1d7a2efewad1ad1aefew8,6,3,134',
  23: 'w9md1ad1a2w2d7d1a3d8w2a3d1d8efewad8d7d1d1efew8,6,3,137',
  33: 'w9md1a4w2d7d1ad8d8d8w2a2d1d1aefewad6d1d1d8efew8,6,3,141',
  5: 'w9md1a2d1d1w2d7d1a2d1aw2a2d8d7aefewad8a2d8efew8,6,3,145',
  37: 'w9md1ad1d1aw2d7d1a2d7d1w2a5efewad8d1ad8efew8,6,3,158',
};

/// Upstream Tatham save format, with one initial game state and no moves.
String? authoredSlideSnapshot(String params, int seed) {
  final description = switch ((params, seed)) {
    ('7x6m5', 1) => 'w8md1ae2w2d6d1d7e2w2ad1e3fewd6d1e3few7,5,3,2',
    ('7x6m25', 1109544090) => 'w8md1ad1aw2d6d1a2d7w2a4efewd7d7ad7efew7,5,3,23',
    ('7x6u', 2008404745) => 'w8md1ad1d1w2d6d1a2d1w2a4efewad1ad1efew7,5,3,34',
    ('8x6u', _) => _slide8x6[seed],
    _ => null,
  };
  if (description == null) return null;
  return {
        'SAVEFILE': "Simon Tatham's Portable Puzzle Collection",
        'VERSION': '1',
        'GAME': 'Slide',
        'PARAMS': params,
        'CPARAMS': params,
        'SEED': '$seed',
        'DESC': description,
        'NSTATES': '1',
        'STATEPOS': '1',
      }.entries
      .map((row) => '${row.key.padRight(8)}:${row.value.length}:${row.value}\n')
      .join();
}
