import 'mate_attempt.dart';

// Original training positions generated locally from sparse KQK and KRK boards.
// All white keys and all legal replies are checked by tool/verify_chess_mate_bank.dart.
const beginnerMates = <MatePosition>[
  MatePosition('6k1/8/6K1/8/1Q6/8/8/8 w - - 0 1', 1, <String, Object?>{
    'b4b8': <String, Object?>{},
  }),
  MatePosition('2R5/8/8/k1K5/8/8/8/8 w - - 0 1', 1, <String, Object?>{
    'c8a8': <String, Object?>{},
  }),
  MatePosition('5k2/8/5K2/7Q/8/8/8/8 w - - 0 1', 1, <String, Object?>{
    'h5f7': <String, Object?>{},
    'h5h8': <String, Object?>{},
  }),
  MatePosition('6k1/8/6K1/R7/8/8/8/8 w - - 0 1', 1, <String, Object?>{
    'a5a8': <String, Object?>{},
  }),
  MatePosition('6k1/8/5K2/8/1Q6/8/8/8 w - - 0 1', 2, <String, Object?>{
    'f6g6': <String, Object?>{
      'g8h8': <String, Object?>{
        'b4f8': <String, Object?>{},
        'b4b8': <String, Object?>{},
      },
    },
    'b4e7': <String, Object?>{
      'g8h8': <String, Object?>{'e7g7': <String, Object?>{}},
    },
    'b4b7': <String, Object?>{
      'g8f8': <String, Object?>{
        'b7c8': <String, Object?>{},
        'b7a8': <String, Object?>{},
        'b7b8': <String, Object?>{},
        'b7f7': <String, Object?>{},
      },
      'g8h8': <String, Object?>{'b7g7': <String, Object?>{}},
    },
    'b4g4': <String, Object?>{
      'g8h7': <String, Object?>{'g4g7': <String, Object?>{}},
      'g8f8': <String, Object?>{'g4c8': <String, Object?>{}},
      'g8h8': <String, Object?>{'g4g7': <String, Object?>{}},
    },
    'b4h4': <String, Object?>{
      'g8f8': <String, Object?>{'h4h8': <String, Object?>{}},
    },
  }),
  MatePosition('3Q4/8/8/8/8/8/k2K4/8 w - - 0 1', 2, <String, Object?>{
    'd2c2': <String, Object?>{
      'a2a1': <String, Object?>{
        'd8a5': <String, Object?>{},
        'd8a8': <String, Object?>{},
      },
      'a2a3': <String, Object?>{'d8a5': <String, Object?>{}},
    },
  }),
];

const advancedMates = <MatePosition>[
  MatePosition('8/7k/8/7K/8/7Q/8/8 w - - 0 1', 3, <String, Object?>{
    'h3g4': <String, Object?>{
      'h7h8': <String, Object?>{
        'h5g6': <String, Object?>{
          'h8g8': <String, Object?>{'g4c8': <String, Object?>{}},
        },
      },
    },
    'h3d7': <String, Object?>{
      'h7g8': <String, Object?>{
        'h5g6': <String, Object?>{
          'g8f8': <String, Object?>{
            'd7d8': <String, Object?>{},
            'd7f7': <String, Object?>{},
          },
          'g8h8': <String, Object?>{
            'd7e8': <String, Object?>{},
            'd7c8': <String, Object?>{},
            'd7d8': <String, Object?>{},
            'd7g7': <String, Object?>{},
            'd7h7': <String, Object?>{},
          },
        },
      },
      'h7h8': <String, Object?>{
        'h5g6': <String, Object?>{
          'h8g8': <String, Object?>{
            'd7e8': <String, Object?>{},
            'd7c8': <String, Object?>{},
            'd7d8': <String, Object?>{},
            'd7g7': <String, Object?>{},
          },
        },
        'h5h6': <String, Object?>{
          'h8g8': <String, Object?>{
            'd7e8': <String, Object?>{},
            'd7g7': <String, Object?>{},
          },
        },
      },
    },
    'h3g2': <String, Object?>{
      'h7h8': <String, Object?>{
        'h5g6': <String, Object?>{
          'h8g8': <String, Object?>{'g2a8': <String, Object?>{}},
        },
      },
    },
    'h3g3': <String, Object?>{
      'h7h8': <String, Object?>{
        'h5g6': <String, Object?>{
          'h8g8': <String, Object?>{'g3b8': <String, Object?>{}},
        },
      },
    },
  }),
  MatePosition('8/8/8/8/1K6/8/3R4/1k6 w - - 0 1', 3, <String, Object?>{
    'b4b3': <String, Object?>{
      'b1a1': <String, Object?>{
        'd2d3': <String, Object?>{
          'a1b1': <String, Object?>{'d3d1': <String, Object?>{}},
        },
        'd2d4': <String, Object?>{
          'a1b1': <String, Object?>{'d4d1': <String, Object?>{}},
        },
        'd2d5': <String, Object?>{
          'a1b1': <String, Object?>{'d5d1': <String, Object?>{}},
        },
        'd2d6': <String, Object?>{
          'a1b1': <String, Object?>{'d6d1': <String, Object?>{}},
        },
        'd2d7': <String, Object?>{
          'a1b1': <String, Object?>{'d7d1': <String, Object?>{}},
        },
        'd2d8': <String, Object?>{
          'a1b1': <String, Object?>{'d8d1': <String, Object?>{}},
        },
        'd2d1': <String, Object?>{},
        'd2e2': <String, Object?>{
          'a1b1': <String, Object?>{'e2e1': <String, Object?>{}},
        },
        'd2f2': <String, Object?>{
          'a1b1': <String, Object?>{'f2f1': <String, Object?>{}},
        },
        'd2g2': <String, Object?>{
          'a1b1': <String, Object?>{'g2g1': <String, Object?>{}},
        },
        'd2h2': <String, Object?>{
          'a1b1': <String, Object?>{'h2h1': <String, Object?>{}},
        },
      },
      'b1c1': <String, Object?>{
        'd2d3': <String, Object?>{
          'c1b1': <String, Object?>{'d3d1': <String, Object?>{}},
        },
        'd2d4': <String, Object?>{
          'c1b1': <String, Object?>{'d4d1': <String, Object?>{}},
        },
        'd2d5': <String, Object?>{
          'c1b1': <String, Object?>{'d5d1': <String, Object?>{}},
        },
        'd2d6': <String, Object?>{
          'c1b1': <String, Object?>{'d6d1': <String, Object?>{}},
        },
        'd2d7': <String, Object?>{
          'c1b1': <String, Object?>{'d7d1': <String, Object?>{}},
        },
        'd2d8': <String, Object?>{
          'c1b1': <String, Object?>{'d8d1': <String, Object?>{}},
        },
      },
    },
  }),
  MatePosition('8/2Q5/8/8/8/7k/8/5K2 w - - 0 1', 4, <String, Object?>{
    'c7c4': <String, Object?>{
      'h3h2': <String, Object?>{
        'c4g8': <String, Object?>{
          'h2h1': <String, Object?>{
            'g8h7': <String, Object?>{},
            'g8d5': <String, Object?>{
              'h1h2': <String, Object?>{'d5g2': <String, Object?>{}},
            },
            'g8c4': <String, Object?>{
              'h1h2': <String, Object?>{'c4h4': <String, Object?>{}},
            },
            'g8g7': <String, Object?>{
              'h1h2': <String, Object?>{'g7g2': <String, Object?>{}},
            },
            'g8g6': <String, Object?>{
              'h1h2': <String, Object?>{'g6g2': <String, Object?>{}},
            },
            'g8g5': <String, Object?>{
              'h1h2': <String, Object?>{
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
              },
            },
            'g8g4': <String, Object?>{
              'h1h2': <String, Object?>{
                'g4g2': <String, Object?>{},
                'g4h4': <String, Object?>{},
              },
            },
            'g8g2': <String, Object?>{},
            'g8g1': <String, Object?>{},
            'g8h8': <String, Object?>{},
            'g8d8': <String, Object?>{
              'h1h2': <String, Object?>{'d8h4': <String, Object?>{}},
            },
            'g8a8': <String, Object?>{
              'h1h2': <String, Object?>{'a8g2': <String, Object?>{}},
            },
            'f1f2': <String, Object?>{
              'h1h2': <String, Object?>{
                'g8h7': <String, Object?>{},
                'g8g2': <String, Object?>{},
                'g8h8': <String, Object?>{},
              },
            },
          },
          'h2h3': <String, Object?>{
            'g8g5': <String, Object?>{
              'h3h2': <String, Object?>{
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
              },
            },
          },
        },
        'c4d3': <String, Object?>{
          'h2h1': <String, Object?>{
            'd3e4': <String, Object?>{
              'h1h2': <String, Object?>{
                'e4g2': <String, Object?>{},
                'e4h4': <String, Object?>{},
              },
            },
            'd3g6': <String, Object?>{
              'h1h2': <String, Object?>{'g6g2': <String, Object?>{}},
            },
            'd3h7': <String, Object?>{},
            'd3c4': <String, Object?>{
              'h1h2': <String, Object?>{'c4h4': <String, Object?>{}},
            },
            'd3d4': <String, Object?>{
              'h1h2': <String, Object?>{'d4h4': <String, Object?>{}},
            },
            'd3d5': <String, Object?>{
              'h1h2': <String, Object?>{'d5g2': <String, Object?>{}},
            },
            'd3d8': <String, Object?>{
              'h1h2': <String, Object?>{'d8h4': <String, Object?>{}},
            },
            'd3f3': <String, Object?>{
              'h1h2': <String, Object?>{'f3g2': <String, Object?>{}},
            },
            'd3h3': <String, Object?>{},
            'f1f2': <String, Object?>{
              'h1h2': <String, Object?>{'d3h7': <String, Object?>{}},
            },
          },
        },
        'c4b3': <String, Object?>{
          'h2h1': <String, Object?>{
            'b3c4': <String, Object?>{
              'h1h2': <String, Object?>{'c4h4': <String, Object?>{}},
            },
            'b3d5': <String, Object?>{
              'h1h2': <String, Object?>{'d5g2': <String, Object?>{}},
            },
            'b3g8': <String, Object?>{
              'h1h2': <String, Object?>{'g8g2': <String, Object?>{}},
            },
            'b3a4': <String, Object?>{
              'h1h2': <String, Object?>{'a4h4': <String, Object?>{}},
            },
            'b3b4': <String, Object?>{
              'h1h2': <String, Object?>{'b4h4': <String, Object?>{}},
            },
            'b3b7': <String, Object?>{
              'h1h2': <String, Object?>{'b7g2': <String, Object?>{}},
            },
            'b3f3': <String, Object?>{
              'h1h2': <String, Object?>{'f3g2': <String, Object?>{}},
            },
            'b3h3': <String, Object?>{},
          },
        },
        'c4c3': <String, Object?>{
          'h2h1': <String, Object?>{
            'c3d4': <String, Object?>{
              'h1h2': <String, Object?>{'d4h4': <String, Object?>{}},
            },
            'c3f6': <String, Object?>{
              'h1h2': <String, Object?>{'f6h4': <String, Object?>{}},
            },
            'c3g7': <String, Object?>{
              'h1h2': <String, Object?>{'g7g2': <String, Object?>{}},
            },
            'c3h8': <String, Object?>{},
            'c3b4': <String, Object?>{
              'h1h2': <String, Object?>{'b4h4': <String, Object?>{}},
            },
            'c3e1': <String, Object?>{
              'h1h2': <String, Object?>{'e1h4': <String, Object?>{}},
            },
            'c3c4': <String, Object?>{
              'h1h2': <String, Object?>{'c4h4': <String, Object?>{}},
            },
            'c3c6': <String, Object?>{
              'h1h2': <String, Object?>{'c6g2': <String, Object?>{}},
            },
            'c3f3': <String, Object?>{
              'h1h2': <String, Object?>{'f3g2': <String, Object?>{}},
            },
            'c3h3': <String, Object?>{},
            'f1f2': <String, Object?>{
              'h1h2': <String, Object?>{'c3h8': <String, Object?>{}},
            },
          },
        },
        'c4f4': <String, Object?>{
          'h2h1': <String, Object?>{
            'f4g5': <String, Object?>{
              'h1h2': <String, Object?>{
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
              },
            },
            'f4h6': <String, Object?>{},
            'f4f6': <String, Object?>{
              'h1h2': <String, Object?>{'f6h4': <String, Object?>{}},
            },
            'f4f3': <String, Object?>{
              'h1h2': <String, Object?>{'f3g2': <String, Object?>{}},
            },
            'f4g4': <String, Object?>{
              'h1h2': <String, Object?>{
                'g4g2': <String, Object?>{},
                'g4h4': <String, Object?>{},
              },
            },
            'f4h4': <String, Object?>{},
            'f4e4': <String, Object?>{
              'h1h2': <String, Object?>{
                'e4g2': <String, Object?>{},
                'e4h4': <String, Object?>{},
              },
            },
            'f4d4': <String, Object?>{
              'h1h2': <String, Object?>{'d4h4': <String, Object?>{}},
            },
            'f4c4': <String, Object?>{
              'h1h2': <String, Object?>{'c4h4': <String, Object?>{}},
            },
            'f4b4': <String, Object?>{
              'h1h2': <String, Object?>{'b4h4': <String, Object?>{}},
            },
            'f4a4': <String, Object?>{
              'h1h2': <String, Object?>{'a4h4': <String, Object?>{}},
            },
          },
          'h2h3': <String, Object?>{
            'f4g5': <String, Object?>{
              'h3h2': <String, Object?>{
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
              },
            },
          },
        },
        'c4g4': <String, Object?>{
          'h2h1': <String, Object?>{
            'g4h5': <String, Object?>{},
            'g4h3': <String, Object?>{},
            'g4f3': <String, Object?>{
              'h1h2': <String, Object?>{'f3g2': <String, Object?>{}},
            },
            'g4g5': <String, Object?>{
              'h1h2': <String, Object?>{
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
              },
            },
            'g4g6': <String, Object?>{
              'h1h2': <String, Object?>{'g6g2': <String, Object?>{}},
            },
            'g4g7': <String, Object?>{
              'h1h2': <String, Object?>{'g7g2': <String, Object?>{}},
            },
            'g4g8': <String, Object?>{
              'h1h2': <String, Object?>{'g8g2': <String, Object?>{}},
            },
            'g4g2': <String, Object?>{},
            'g4g1': <String, Object?>{},
            'g4h4': <String, Object?>{},
            'g4e4': <String, Object?>{
              'h1h2': <String, Object?>{
                'e4g2': <String, Object?>{},
                'e4h4': <String, Object?>{},
              },
            },
            'g4d4': <String, Object?>{
              'h1h2': <String, Object?>{'d4h4': <String, Object?>{}},
            },
            'g4c4': <String, Object?>{
              'h1h2': <String, Object?>{'c4h4': <String, Object?>{}},
            },
            'g4b4': <String, Object?>{
              'h1h2': <String, Object?>{'b4h4': <String, Object?>{}},
            },
            'g4a4': <String, Object?>{
              'h1h2': <String, Object?>{'a4h4': <String, Object?>{}},
            },
            'f1f2': <String, Object?>{
              'h1h2': <String, Object?>{
                'g4h5': <String, Object?>{},
                'g4g2': <String, Object?>{},
                'g4h4': <String, Object?>{},
              },
            },
          },
        },
        'c4h4': <String, Object?>{},
        'f1f2': <String, Object?>{
          'h2h1': <String, Object?>{
            'c4d5': <String, Object?>{
              'h1h2': <String, Object?>{
                'd5g2': <String, Object?>{},
                'd5h5': <String, Object?>{},
              },
            },
            'c4e6': <String, Object?>{
              'h1h2': <String, Object?>{'e6h6': <String, Object?>{}},
            },
            'c4f7': <String, Object?>{
              'h1h2': <String, Object?>{
                'f7h5': <String, Object?>{},
                'f7h7': <String, Object?>{},
              },
            },
            'c4g8': <String, Object?>{
              'h1h2': <String, Object?>{
                'g8h7': <String, Object?>{},
                'g8g2': <String, Object?>{},
                'g8h8': <String, Object?>{},
              },
            },
            'c4b5': <String, Object?>{
              'h1h2': <String, Object?>{'b5h5': <String, Object?>{}},
            },
            'c4a6': <String, Object?>{
              'h1h2': <String, Object?>{'a6h6': <String, Object?>{}},
            },
            'c4d3': <String, Object?>{
              'h1h2': <String, Object?>{'d3h7': <String, Object?>{}},
            },
            'c4e2': <String, Object?>{
              'h1h2': <String, Object?>{'e2h5': <String, Object?>{}},
            },
            'c4f1': <String, Object?>{
              'h1h2': <String, Object?>{'f1g2': <String, Object?>{}},
            },
            'c4c5': <String, Object?>{
              'h1h2': <String, Object?>{'c5h5': <String, Object?>{}},
            },
            'c4c6': <String, Object?>{
              'h1h2': <String, Object?>{
                'c6g2': <String, Object?>{},
                'c6h6': <String, Object?>{},
              },
            },
            'c4c8': <String, Object?>{
              'h1h2': <String, Object?>{'c8h8': <String, Object?>{}},
            },
            'c4c3': <String, Object?>{
              'h1h2': <String, Object?>{'c3h8': <String, Object?>{}},
            },
            'c4c2': <String, Object?>{
              'h1h2': <String, Object?>{'c2h7': <String, Object?>{}},
            },
            'c4c1': <String, Object?>{
              'h1h2': <String, Object?>{'c1h6': <String, Object?>{}},
            },
            'c4d4': <String, Object?>{
              'h1h2': <String, Object?>{
                'd4h8': <String, Object?>{},
                'd4h4': <String, Object?>{},
              },
            },
            'c4e4': <String, Object?>{
              'h1h2': <String, Object?>{
                'e4h7': <String, Object?>{},
                'e4g2': <String, Object?>{},
                'e4h4': <String, Object?>{},
              },
            },
            'c4g4': <String, Object?>{
              'h1h2': <String, Object?>{
                'g4h5': <String, Object?>{},
                'g4g2': <String, Object?>{},
                'g4h4': <String, Object?>{},
              },
            },
            'c4h4': <String, Object?>{},
            'c4b4': <String, Object?>{
              'h1h2': <String, Object?>{'b4h4': <String, Object?>{}},
            },
            'c4a4': <String, Object?>{
              'h1h2': <String, Object?>{'a4h4': <String, Object?>{}},
            },
            'f2g3': <String, Object?>{
              'h1g1': <String, Object?>{'c4c1': <String, Object?>{}},
            },
            'f2f1': <String, Object?>{
              'h1h2': <String, Object?>{'c4h4': <String, Object?>{}},
            },
          },
          'h2h3': <String, Object?>{
            'c4d4': <String, Object?>{
              'h3h2': <String, Object?>{
                'd4h8': <String, Object?>{},
                'd4h4': <String, Object?>{},
              },
            },
            'c4e4': <String, Object?>{
              'h3h2': <String, Object?>{
                'e4h7': <String, Object?>{},
                'e4g2': <String, Object?>{},
                'e4h4': <String, Object?>{},
              },
            },
            'c4b4': <String, Object?>{
              'h3h2': <String, Object?>{'b4h4': <String, Object?>{}},
            },
            'c4a4': <String, Object?>{
              'h3h2': <String, Object?>{'a4h4': <String, Object?>{}},
            },
          },
        },
      },
      'h3g3': <String, Object?>{
        'c4e4': <String, Object?>{
          'g3h2': <String, Object?>{
            'e4g2': <String, Object?>{},
            'e4d3': <String, Object?>{
              'h2h1': <String, Object?>{
                'd3h7': <String, Object?>{},
                'd3h3': <String, Object?>{},
              },
            },
            'e4e3': <String, Object?>{
              'h2h1': <String, Object?>{
                'e3h6': <String, Object?>{},
                'e3g1': <String, Object?>{},
                'e3h3': <String, Object?>{},
              },
            },
            'e4g4': <String, Object?>{
              'h2h1': <String, Object?>{
                'g4h5': <String, Object?>{},
                'g4h3': <String, Object?>{},
                'g4g2': <String, Object?>{},
                'g4g1': <String, Object?>{},
                'g4h4': <String, Object?>{},
              },
            },
            'e4h4': <String, Object?>{},
          },
          'g3h3': <String, Object?>{
            'f1f2': <String, Object?>{
              'h3h2': <String, Object?>{
                'e4h7': <String, Object?>{},
                'e4g2': <String, Object?>{},
                'e4h4': <String, Object?>{},
              },
            },
          },
        },
      },
    },
    'c7g7': <String, Object?>{
      'h3h2': <String, Object?>{
        'g7e5': <String, Object?>{
          'h2h1': <String, Object?>{
            'e5f6': <String, Object?>{
              'h1h2': <String, Object?>{'f6h4': <String, Object?>{}},
            },
            'e5g7': <String, Object?>{
              'h1h2': <String, Object?>{'g7g2': <String, Object?>{}},
            },
            'e5h8': <String, Object?>{},
            'e5d4': <String, Object?>{
              'h1h2': <String, Object?>{'d4h4': <String, Object?>{}},
            },
            'e5e7': <String, Object?>{
              'h1h2': <String, Object?>{'e7h4': <String, Object?>{}},
            },
            'e5e4': <String, Object?>{
              'h1h2': <String, Object?>{
                'e4g2': <String, Object?>{},
                'e4h4': <String, Object?>{},
              },
            },
            'e5e1': <String, Object?>{
              'h1h2': <String, Object?>{'e1h4': <String, Object?>{}},
            },
            'e5g5': <String, Object?>{
              'h1h2': <String, Object?>{
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
              },
            },
            'e5h5': <String, Object?>{},
            'e5d5': <String, Object?>{
              'h1h2': <String, Object?>{'d5g2': <String, Object?>{}},
            },
          },
          'h2h3': <String, Object?>{
            'e5g5': <String, Object?>{
              'h3h2': <String, Object?>{
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
              },
            },
          },
        },
        'g7c3': <String, Object?>{
          'h2h1': <String, Object?>{
            'c3d4': <String, Object?>{
              'h1h2': <String, Object?>{'d4h4': <String, Object?>{}},
            },
            'c3f6': <String, Object?>{
              'h1h2': <String, Object?>{'f6h4': <String, Object?>{}},
            },
            'c3g7': <String, Object?>{
              'h1h2': <String, Object?>{'g7g2': <String, Object?>{}},
            },
            'c3h8': <String, Object?>{},
            'c3b4': <String, Object?>{
              'h1h2': <String, Object?>{'b4h4': <String, Object?>{}},
            },
            'c3e1': <String, Object?>{
              'h1h2': <String, Object?>{'e1h4': <String, Object?>{}},
            },
            'c3c4': <String, Object?>{
              'h1h2': <String, Object?>{'c4h4': <String, Object?>{}},
            },
            'c3c6': <String, Object?>{
              'h1h2': <String, Object?>{'c6g2': <String, Object?>{}},
            },
            'c3f3': <String, Object?>{
              'h1h2': <String, Object?>{'f3g2': <String, Object?>{}},
            },
            'c3h3': <String, Object?>{},
            'f1f2': <String, Object?>{
              'h1h2': <String, Object?>{'c3h8': <String, Object?>{}},
            },
          },
        },
        'g7g8': <String, Object?>{
          'h2h1': <String, Object?>{
            'g8h7': <String, Object?>{},
            'g8d5': <String, Object?>{
              'h1h2': <String, Object?>{'d5g2': <String, Object?>{}},
            },
            'g8c4': <String, Object?>{
              'h1h2': <String, Object?>{'c4h4': <String, Object?>{}},
            },
            'g8g7': <String, Object?>{
              'h1h2': <String, Object?>{'g7g2': <String, Object?>{}},
            },
            'g8g6': <String, Object?>{
              'h1h2': <String, Object?>{'g6g2': <String, Object?>{}},
            },
            'g8g5': <String, Object?>{
              'h1h2': <String, Object?>{
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
              },
            },
            'g8g4': <String, Object?>{
              'h1h2': <String, Object?>{
                'g4g2': <String, Object?>{},
                'g4h4': <String, Object?>{},
              },
            },
            'g8g2': <String, Object?>{},
            'g8g1': <String, Object?>{},
            'g8h8': <String, Object?>{},
            'g8d8': <String, Object?>{
              'h1h2': <String, Object?>{'d8h4': <String, Object?>{}},
            },
            'g8a8': <String, Object?>{
              'h1h2': <String, Object?>{'a8g2': <String, Object?>{}},
            },
            'f1f2': <String, Object?>{
              'h1h2': <String, Object?>{
                'g8h7': <String, Object?>{},
                'g8g2': <String, Object?>{},
                'g8h8': <String, Object?>{},
              },
            },
          },
          'h2h3': <String, Object?>{
            'g8g5': <String, Object?>{
              'h3h2': <String, Object?>{
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
              },
            },
          },
        },
        'g7g6': <String, Object?>{
          'h2h1': <String, Object?>{
            'g6h7': <String, Object?>{},
            'g6h5': <String, Object?>{},
            'g6e4': <String, Object?>{
              'h1h2': <String, Object?>{
                'e4g2': <String, Object?>{},
                'e4h4': <String, Object?>{},
              },
            },
            'g6g7': <String, Object?>{
              'h1h2': <String, Object?>{'g7g2': <String, Object?>{}},
            },
            'g6g8': <String, Object?>{
              'h1h2': <String, Object?>{'g8g2': <String, Object?>{}},
            },
            'g6g5': <String, Object?>{
              'h1h2': <String, Object?>{
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
              },
            },
            'g6g4': <String, Object?>{
              'h1h2': <String, Object?>{
                'g4g2': <String, Object?>{},
                'g4h4': <String, Object?>{},
              },
            },
            'g6g2': <String, Object?>{},
            'g6g1': <String, Object?>{},
            'g6h6': <String, Object?>{},
            'g6f6': <String, Object?>{
              'h1h2': <String, Object?>{'f6h4': <String, Object?>{}},
            },
            'g6c6': <String, Object?>{
              'h1h2': <String, Object?>{'c6g2': <String, Object?>{}},
            },
            'f1f2': <String, Object?>{
              'h1h2': <String, Object?>{
                'g6h7': <String, Object?>{},
                'g6h5': <String, Object?>{},
                'g6g2': <String, Object?>{},
                'g6h6': <String, Object?>{},
              },
            },
          },
          'h2h3': <String, Object?>{
            'g6g5': <String, Object?>{
              'h3h2': <String, Object?>{
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
              },
            },
          },
        },
        'g7g5': <String, Object?>{
          'h2h1': <String, Object?>{
            'g5h6': <String, Object?>{},
            'g5f6': <String, Object?>{
              'h1h2': <String, Object?>{'f6h4': <String, Object?>{}},
            },
            'g5e7': <String, Object?>{
              'h1h2': <String, Object?>{'e7h4': <String, Object?>{}},
            },
            'g5d8': <String, Object?>{
              'h1h2': <String, Object?>{'d8h4': <String, Object?>{}},
            },
            'g5h4': <String, Object?>{},
            'g5g6': <String, Object?>{
              'h1h2': <String, Object?>{'g6g2': <String, Object?>{}},
            },
            'g5g7': <String, Object?>{
              'h1h2': <String, Object?>{'g7g2': <String, Object?>{}},
            },
            'g5g8': <String, Object?>{
              'h1h2': <String, Object?>{'g8g2': <String, Object?>{}},
            },
            'g5g4': <String, Object?>{
              'h1h2': <String, Object?>{
                'g4g2': <String, Object?>{},
                'g4h4': <String, Object?>{},
              },
            },
            'g5g2': <String, Object?>{},
            'g5g1': <String, Object?>{},
            'g5h5': <String, Object?>{},
            'g5d5': <String, Object?>{
              'h1h2': <String, Object?>{'d5g2': <String, Object?>{}},
            },
            'f1f2': <String, Object?>{
              'h1h2': <String, Object?>{
                'g5h6': <String, Object?>{},
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
                'g5h5': <String, Object?>{},
              },
            },
          },
          'h2h3': <String, Object?>{
            'f1f2': <String, Object?>{
              'h3h2': <String, Object?>{
                'g5h6': <String, Object?>{},
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
                'g5h5': <String, Object?>{},
              },
            },
          },
        },
        'g7g4': <String, Object?>{
          'h2h1': <String, Object?>{
            'g4h5': <String, Object?>{},
            'g4h3': <String, Object?>{},
            'g4f3': <String, Object?>{
              'h1h2': <String, Object?>{'f3g2': <String, Object?>{}},
            },
            'g4g5': <String, Object?>{
              'h1h2': <String, Object?>{
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
              },
            },
            'g4g6': <String, Object?>{
              'h1h2': <String, Object?>{'g6g2': <String, Object?>{}},
            },
            'g4g7': <String, Object?>{
              'h1h2': <String, Object?>{'g7g2': <String, Object?>{}},
            },
            'g4g8': <String, Object?>{
              'h1h2': <String, Object?>{'g8g2': <String, Object?>{}},
            },
            'g4g2': <String, Object?>{},
            'g4g1': <String, Object?>{},
            'g4h4': <String, Object?>{},
            'g4e4': <String, Object?>{
              'h1h2': <String, Object?>{
                'e4g2': <String, Object?>{},
                'e4h4': <String, Object?>{},
              },
            },
            'g4d4': <String, Object?>{
              'h1h2': <String, Object?>{'d4h4': <String, Object?>{}},
            },
            'g4c4': <String, Object?>{
              'h1h2': <String, Object?>{'c4h4': <String, Object?>{}},
            },
            'g4b4': <String, Object?>{
              'h1h2': <String, Object?>{'b4h4': <String, Object?>{}},
            },
            'g4a4': <String, Object?>{
              'h1h2': <String, Object?>{'a4h4': <String, Object?>{}},
            },
            'f1f2': <String, Object?>{
              'h1h2': <String, Object?>{
                'g4h5': <String, Object?>{},
                'g4g2': <String, Object?>{},
                'g4h4': <String, Object?>{},
              },
            },
          },
        },
        'g7g2': <String, Object?>{},
        'g7g1': <String, Object?>{
          'h2h3': <String, Object?>{
            'g1g5': <String, Object?>{
              'h3h2': <String, Object?>{
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
              },
            },
          },
        },
        'f1e2': <String, Object?>{
          'h2h1': <String, Object?>{
            'e2f3': <String, Object?>{
              'h1h2': <String, Object?>{'g7g2': <String, Object?>{}},
            },
            'e2f1': <String, Object?>{
              'h1h2': <String, Object?>{'g7g2': <String, Object?>{}},
            },
            'e2f2': <String, Object?>{
              'h1h2': <String, Object?>{
                'g7h8': <String, Object?>{},
                'g7h6': <String, Object?>{},
                'g7g2': <String, Object?>{},
                'g7h7': <String, Object?>{},
              },
            },
          },
          'h2h3': <String, Object?>{
            'e2f3': <String, Object?>{
              'h3h2': <String, Object?>{'g7g2': <String, Object?>{}},
              'h3h4': <String, Object?>{
                'g7h6': <String, Object?>{},
                'g7g4': <String, Object?>{},
              },
            },
          },
        },
        'f1f2': <String, Object?>{
          'h2h1': <String, Object?>{
            'g7h8': <String, Object?>{},
            'g7f8': <String, Object?>{
              'h1h2': <String, Object?>{
                'f8h6': <String, Object?>{},
                'f8h8': <String, Object?>{},
              },
            },
            'g7h6': <String, Object?>{},
            'g7f6': <String, Object?>{
              'h1h2': <String, Object?>{
                'f6h8': <String, Object?>{},
                'f6h4': <String, Object?>{},
                'f6h6': <String, Object?>{},
              },
            },
            'g7d4': <String, Object?>{
              'h1h2': <String, Object?>{
                'd4h8': <String, Object?>{},
                'd4h4': <String, Object?>{},
              },
            },
            'g7c3': <String, Object?>{
              'h1h2': <String, Object?>{'c3h8': <String, Object?>{}},
            },
            'g7b2': <String, Object?>{
              'h1h2': <String, Object?>{'b2h8': <String, Object?>{}},
            },
            'g7a1': <String, Object?>{
              'h1h2': <String, Object?>{'a1h8': <String, Object?>{}},
            },
            'g7g8': <String, Object?>{
              'h1h2': <String, Object?>{
                'g8h7': <String, Object?>{},
                'g8g2': <String, Object?>{},
                'g8h8': <String, Object?>{},
              },
            },
            'g7g6': <String, Object?>{
              'h1h2': <String, Object?>{
                'g6h7': <String, Object?>{},
                'g6h5': <String, Object?>{},
                'g6g2': <String, Object?>{},
                'g6h6': <String, Object?>{},
              },
            },
            'g7g5': <String, Object?>{
              'h1h2': <String, Object?>{
                'g5h6': <String, Object?>{},
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
                'g5h5': <String, Object?>{},
              },
            },
            'g7g4': <String, Object?>{
              'h1h2': <String, Object?>{
                'g4h5': <String, Object?>{},
                'g4g2': <String, Object?>{},
                'g4h4': <String, Object?>{},
              },
            },
            'g7g2': <String, Object?>{},
            'g7g1': <String, Object?>{},
            'g7h7': <String, Object?>{},
            'g7f7': <String, Object?>{
              'h1h2': <String, Object?>{
                'f7h5': <String, Object?>{},
                'f7h7': <String, Object?>{},
              },
            },
            'g7e7': <String, Object?>{
              'h1h2': <String, Object?>{
                'e7h4': <String, Object?>{},
                'e7h7': <String, Object?>{},
              },
            },
            'g7d7': <String, Object?>{
              'h1h2': <String, Object?>{'d7h7': <String, Object?>{}},
            },
            'g7b7': <String, Object?>{
              'h1h2': <String, Object?>{
                'b7g2': <String, Object?>{},
                'b7h7': <String, Object?>{},
              },
            },
            'g7a7': <String, Object?>{
              'h1h2': <String, Object?>{'a7h7': <String, Object?>{}},
            },
            'f2g3': <String, Object?>{
              'h1g1': <String, Object?>{'g7a1': <String, Object?>{}},
            },
            'f2f3': <String, Object?>{
              'h1h2': <String, Object?>{'g7g2': <String, Object?>{}},
            },
            'f2f1': <String, Object?>{
              'h1h2': <String, Object?>{'g7g2': <String, Object?>{}},
            },
          },
          'h2h3': <String, Object?>{
            'g7d4': <String, Object?>{
              'h3h2': <String, Object?>{
                'd4h8': <String, Object?>{},
                'd4h4': <String, Object?>{},
              },
            },
            'g7g5': <String, Object?>{
              'h3h2': <String, Object?>{
                'g5h6': <String, Object?>{},
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
                'g5h5': <String, Object?>{},
              },
            },
            'g7g3': <String, Object?>{},
            'f2f3': <String, Object?>{
              'h3h2': <String, Object?>{'g7g2': <String, Object?>{}},
              'h3h4': <String, Object?>{
                'g7h6': <String, Object?>{},
                'g7g4': <String, Object?>{},
              },
            },
          },
        },
      },
      'h3h4': <String, Object?>{
        'g7g6': <String, Object?>{
          'h4h3': <String, Object?>{
            'g6g5': <String, Object?>{
              'h3h2': <String, Object?>{
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
              },
            },
          },
        },
        'f1g2': <String, Object?>{
          'h4h5': <String, Object?>{
            'g2f3': <String, Object?>{
              'h5h4': <String, Object?>{
                'g7h6': <String, Object?>{},
                'g7g4': <String, Object?>{},
              },
            },
          },
        },
        'f1e2': <String, Object?>{
          'h4h3': <String, Object?>{
            'e2f3': <String, Object?>{
              'h3h2': <String, Object?>{'g7g2': <String, Object?>{}},
              'h3h4': <String, Object?>{
                'g7h6': <String, Object?>{},
                'g7g4': <String, Object?>{},
              },
            },
          },
          'h4h5': <String, Object?>{
            'e2f3': <String, Object?>{
              'h5h4': <String, Object?>{
                'g7h6': <String, Object?>{},
                'g7g4': <String, Object?>{},
              },
            },
          },
        },
        'f1f2': <String, Object?>{
          'h4h3': <String, Object?>{
            'g7d4': <String, Object?>{
              'h3h2': <String, Object?>{
                'd4h8': <String, Object?>{},
                'd4h4': <String, Object?>{},
              },
            },
            'g7g5': <String, Object?>{
              'h3h2': <String, Object?>{
                'g5h6': <String, Object?>{},
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
                'g5h5': <String, Object?>{},
              },
            },
            'g7g3': <String, Object?>{},
            'f2f3': <String, Object?>{
              'h3h2': <String, Object?>{'g7g2': <String, Object?>{}},
              'h3h4': <String, Object?>{
                'g7h6': <String, Object?>{},
                'g7g4': <String, Object?>{},
              },
            },
          },
          'h4h5': <String, Object?>{
            'f2f3': <String, Object?>{
              'h5h4': <String, Object?>{
                'g7h6': <String, Object?>{},
                'g7g4': <String, Object?>{},
              },
            },
          },
        },
      },
    },
    'f1f2': <String, Object?>{
      'h3g4': <String, Object?>{
        'c7e5': <String, Object?>{
          'g4h3': <String, Object?>{
            'e5g3': <String, Object?>{},
            'e5d4': <String, Object?>{
              'h3h2': <String, Object?>{
                'd4h8': <String, Object?>{},
                'd4h4': <String, Object?>{},
              },
            },
            'e5e4': <String, Object?>{
              'h3h2': <String, Object?>{
                'e4h7': <String, Object?>{},
                'e4g2': <String, Object?>{},
                'e4h4': <String, Object?>{},
              },
            },
            'e5g5': <String, Object?>{
              'h3h2': <String, Object?>{
                'g5h6': <String, Object?>{},
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
                'g5h5': <String, Object?>{},
              },
            },
            'e5h5': <String, Object?>{},
          },
          'g4h4': <String, Object?>{
            'f2f3': <String, Object?>{
              'h4h3': <String, Object?>{
                'e5h8': <String, Object?>{},
                'e5g3': <String, Object?>{},
                'e5h5': <String, Object?>{},
              },
            },
          },
        },
      },
      'h3h4': <String, Object?>{
        'c7g7': <String, Object?>{
          'h4h3': <String, Object?>{
            'g7d4': <String, Object?>{
              'h3h2': <String, Object?>{
                'd4h8': <String, Object?>{},
                'd4h4': <String, Object?>{},
              },
            },
            'g7g5': <String, Object?>{
              'h3h2': <String, Object?>{
                'g5h6': <String, Object?>{},
                'g5h4': <String, Object?>{},
                'g5g2': <String, Object?>{},
                'g5h5': <String, Object?>{},
              },
            },
            'g7g3': <String, Object?>{},
            'f2f3': <String, Object?>{
              'h3h2': <String, Object?>{'g7g2': <String, Object?>{}},
              'h3h4': <String, Object?>{
                'g7h6': <String, Object?>{},
                'g7g4': <String, Object?>{},
              },
            },
          },
          'h4h5': <String, Object?>{
            'f2f3': <String, Object?>{
              'h5h4': <String, Object?>{
                'g7h6': <String, Object?>{},
                'g7g4': <String, Object?>{},
              },
            },
          },
        },
      },
    },
  }),
  MatePosition('8/R7/8/8/1K6/8/1k6/8 w - - 0 1', 4, <String, Object?>{
    'a7c7': <String, Object?>{
      'b2a1': <String, Object?>{
        'c7c2': <String, Object?>{
          'a1b1': <String, Object?>{
            'b4b3': <String, Object?>{
              'b1a1': <String, Object?>{'c2c1': <String, Object?>{}},
            },
          },
        },
        'b4a3': <String, Object?>{
          'a1b1': <String, Object?>{
            'c7c8': <String, Object?>{
              'b1a1': <String, Object?>{'c8c1': <String, Object?>{}},
            },
            'c7c6': <String, Object?>{
              'b1a1': <String, Object?>{'c6c1': <String, Object?>{}},
            },
            'c7c5': <String, Object?>{
              'b1a1': <String, Object?>{'c5c1': <String, Object?>{}},
            },
            'c7c4': <String, Object?>{
              'b1a1': <String, Object?>{'c4c1': <String, Object?>{}},
            },
            'c7c3': <String, Object?>{
              'b1a1': <String, Object?>{'c3c1': <String, Object?>{}},
            },
            'a3b3': <String, Object?>{
              'b1a1': <String, Object?>{'c7c1': <String, Object?>{}},
            },
          },
        },
        'b4b3': <String, Object?>{
          'a1b1': <String, Object?>{
            'c7c8': <String, Object?>{
              'b1a1': <String, Object?>{'c8c1': <String, Object?>{}},
            },
            'c7c6': <String, Object?>{
              'b1a1': <String, Object?>{'c6c1': <String, Object?>{}},
            },
            'c7c5': <String, Object?>{
              'b1a1': <String, Object?>{'c5c1': <String, Object?>{}},
            },
            'c7c4': <String, Object?>{
              'b1a1': <String, Object?>{'c4c1': <String, Object?>{}},
            },
            'c7c3': <String, Object?>{
              'b1a1': <String, Object?>{'c3c1': <String, Object?>{}},
            },
            'c7c2': <String, Object?>{
              'b1a1': <String, Object?>{'c2c1': <String, Object?>{}},
            },
            'b3a3': <String, Object?>{
              'b1a1': <String, Object?>{'c7c1': <String, Object?>{}},
            },
          },
        },
      },
      'b2b1': <String, Object?>{
        'b4a3': <String, Object?>{
          'b1a1': <String, Object?>{'c7c1': <String, Object?>{}},
        },
        'b4b3': <String, Object?>{
          'b1a1': <String, Object?>{
            'c7c1': <String, Object?>{},
            'c7d7': <String, Object?>{
              'a1b1': <String, Object?>{'d7d1': <String, Object?>{}},
            },
            'c7e7': <String, Object?>{
              'a1b1': <String, Object?>{'e7e1': <String, Object?>{}},
            },
            'c7f7': <String, Object?>{
              'a1b1': <String, Object?>{'f7f1': <String, Object?>{}},
            },
            'c7g7': <String, Object?>{
              'a1b1': <String, Object?>{'g7g1': <String, Object?>{}},
            },
            'c7h7': <String, Object?>{
              'a1b1': <String, Object?>{'h7h1': <String, Object?>{}},
            },
            'b3c2': <String, Object?>{
              'a1a2': <String, Object?>{'c7a7': <String, Object?>{}},
            },
          },
        },
      },
      'b2a2': <String, Object?>{
        'b4c3': <String, Object?>{
          'a2b1': <String, Object?>{
            'c7a7': <String, Object?>{
              'b1c1': <String, Object?>{'a7a1': <String, Object?>{}},
            },
            'c3b3': <String, Object?>{
              'b1a1': <String, Object?>{'c7c1': <String, Object?>{}},
            },
          },
          'a2a1': <String, Object?>{
            'c3c2': <String, Object?>{
              'a1a2': <String, Object?>{'c7a7': <String, Object?>{}},
            },
          },
          'a2a3': <String, Object?>{'c7a7': <String, Object?>{}},
        },
      },
    },
  }),
];
