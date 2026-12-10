/// Fixed extensions to the original Tatham presets. Seeds are ordered from
/// lower to higher solver effort (or by clue density where no solver trace
/// is exposed). They do not replace the numbered presets that players saved.
const countingLevelExtensions = {
  'Tents': (
    params: '9x9dt',
    seeds: [20262104, 20262028, 20262033, 20262000, 20262009, 20262003],
  ),
  'Rectangles': (
    params: '9x9',
    seeds: [20262336, 20262021, 20262072, 20262001, 20262000],
  ),
  'Palisade': (
    params: '9x5n5',
    seeds: [
      20262052,
      20262049,
      20262008,
      20262000,
      20262003,
      20262001,
      20262018,
      20262006,
    ],
  ),
  'Mosaic': (
    params: '9x9h1',
    seeds: [20262066, 20262001, 20262008, 20262006, 20262031, 20262141],
  ),
  'Pattern': (
    params: '9x9',
    seeds: [
      20262006,
      20262000,
      20262005,
      20262207,
      20262104,
      20262518,
      20262196,
    ],
  ),
  'Range': (
    params: '9x9',
    seeds: [
      20262602,
      20262420,
      20262044,
      20262000,
      20262003,
      20262004,
      20262005,
      20262054,
    ],
  ),
  'Light Up': (params: '9x9b20s0d2', seeds: [20262012, 20262194, 20262384]),
  'Magnets': (
    params: '8x8dtS',
    seeds: [20262017, 20262004, 20262002, 20262009],
  ),
};
