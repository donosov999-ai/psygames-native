typedef DictationPrompt = ({String spoken, List<String> answers});

const factDictation = <String, List<DictationPrompt>>{
  'en': [
    (
      spoken: 'The bus leaves at eight forty.',
      answers: ['8:40', '08:40', '840'],
    ),
    (spoken: 'Your room is number two hundred and five.', answers: ['205']),
    (spoken: 'The ticket costs twelve euros.', answers: ['12', '12€', '€12']),
    (
      spoken: 'Tomorrow we start at half past nine in the morning.',
      answers: ['9:30', '09:30', '930'],
    ),
    (spoken: 'The shelf holds thirty-six books.', answers: ['36']),
    (spoken: 'The next bus is number forty-two.', answers: ['42']),
  ],
  'de': [
    (
      spoken: 'Der Bus fährt um acht Uhr vierzig.',
      answers: ['8:40', '08:40', '840'],
    ),
    (spoken: 'Ihr Zimmer hat die Nummer zweihundertfünf.', answers: ['205']),
    (spoken: 'Die Fahrkarte kostet zwölf Euro.', answers: ['12', '12€', '€12']),
    (
      spoken: 'Morgen beginnen wir um halb zehn.',
      answers: ['9:30', '09:30', '930'],
    ),
    (spoken: 'Im Regal stehen sechsunddreißig Bücher.', answers: ['36']),
    (spoken: 'Der nächste Bus hat die Nummer zweiundvierzig.', answers: ['42']),
  ],
  'es': [
    (
      spoken: 'El autobús sale a las ocho y cuarenta.',
      answers: ['8:40', '08:40', '840'],
    ),
    (spoken: 'Su habitación es la número doscientos cinco.', answers: ['205']),
    (spoken: 'El billete cuesta doce euros.', answers: ['12', '12€', '€12']),
    (
      spoken: 'Mañana empezamos a las nueve y media.',
      answers: ['9:30', '09:30', '930'],
    ),
    (spoken: 'Hay treinta y seis libros en la estantería.', answers: ['36']),
    (
      spoken: 'El próximo autobús es el número cuarenta y dos.',
      answers: ['42'],
    ),
  ],
};

const wordDictation = <String, List<String>>{
  'en': [
    'book',
    'milk',
    'hand',
    'chair',
    'train',
    'apple',
    'water',
    'green',
    'bread',
    'night',
    'flower',
    'window',
    'garden',
    'pencil',
    'school',
    'orange',
    'rabbit',
    'letter',
    'little',
    'mother',
  ],
  'de': [
    'Buch',
    'Milch',
    'Hand',
    'Stuhl',
    'Zug',
    'Apfel',
    'Wasser',
    'grün',
    'Brot',
    'Nacht',
    'Blume',
    'Fenster',
    'Garten',
    'Stift',
    'Schule',
    'Orange',
    'Hase',
    'Brief',
    'klein',
    'Mutter',
  ],
  'es': [
    'libro',
    'leche',
    'mano',
    'silla',
    'tren',
    'manzana',
    'agua',
    'verde',
    'pan',
    'noche',
    'flor',
    'ventana',
    'jardín',
    'lápiz',
    'escuela',
    'naranja',
    'conejo',
    'carta',
    'pequeño',
    'madre',
  ],
};

/// Spacing and capitalisation are immaterial; accents belong to spelling.
String normalizeDictationEntry(String text) =>
    text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');
