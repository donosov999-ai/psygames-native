import 'package:flutter/widgets.dart' show StringCharacters;

import 'board.dart';

/// WW-258 uses one fixed direction and leaves one cell between letters.
class SkipWordSearchBoard extends WordSearchBoard {
  const SkipWordSearchBoard(super.rows, super.words) : super(stride: 2);

  @override
  Iterable<List<int>> pathsWith(String word, Map<int, String> filled) =>
      solutions(word);

  Iterable<List<int>> solutions(String word) sync* {
    if (!words.contains(word)) return;
    for (var from = 0; from < cellCount; from++) {
      if (letter(from) != word.characters.first) continue;
      for (var to = 0; to < cellCount; to++) {
        if (wordAt(from, to) == word) yield path(from, to);
      }
    }
  }
}

const skipWordSearchBanks = <String, List<SkipWordSearchBoard>>{
  'ru': [
    SkipWordSearchBoard(
      ['ПДТТО', 'ЖДЦЗЯ', 'УАЁОН', 'МЖУКЩ', 'ЖЕТКС'],
      ['КОТ', 'ПЁС'],
    ),
    SkipWordSearchBoard(
      ['ДЛЖУЮ', 'СОЫТР', 'ЗЕОЩФ', 'ЯЯГТЮ', 'ЩСККМ'],
      ['ЛЕС', 'ДОМ', 'СЫР'],
    ),
    SkipWordSearchBoard(
      [
        'ЖПЦФЦАЛОУ',
        'АРРКЖЯЛЮЕ',
        'УЛЦБЧКФЛС',
        'ЛОЮПЭСМДС',
        'РИЛХЗЛЮЖО',
        'ЭВВАФЛГМЯ',
        'АВСИИЕЛДВ',
        'ГГЖТЖХПУЦ',
        'КИИДХБАТА',
      ],
      ['БЕЛКА', 'ЛИСА', 'СОВА'],
    ),
    SkipWordSearchBoard(
      [
        'ГАЭЩЧМЦЯЭ',
        'СИЛРКЗФГЯ',
        'СХОЦСРНЭА',
        'ЦИИЭЛРЕЯХ',
        'ВГХЖВДЛЖН',
        'РОППЁЯЦАМ',
        'НЗЯПИЕДКП',
        'ЭМАЖНКГНЦ',
        'НВКСЦКУТЗ',
      ],
      ['ЛИПА', 'КЛЁН', 'СОСНА', 'КЕДР'],
    ),
    SkipWordSearchBoard(
      [
        'ЖЯРЧЕХКНА',
        'ВЭВХЧОЗСЩ',
        'ЯЕЩАРЩЯЗЭ',
        'ЕЧМПЛЕХСВ',
        'ЯШЭЙЫАМХЦ',
        'ЮВГОЧВШПЩ',
        'НАЕКБЩПЭО',
        'АЕНРЛООМВ',
        'ЛВДААШЮФЮ',
      ],
      ['РЕКА', 'ВОЛНА', 'МОРЕ', 'РЫБА', 'ЧАЙКА'],
    ),
  ],
  'en': [
    SkipWordSearchBoard(
      ['OEGCJ', 'XCEUO', 'QKOAB', 'XVQKB', 'LZDTC'],
      ['CAT', 'DOG'],
    ),
    SkipWordSearchBoard(
      ['ADLHN', 'YHKCS', 'EJUTI', 'AELQH', 'SDLZU'],
      ['SUN', 'SKY', 'SEA'],
    ),
    SkipWordSearchBoard(
      [
        'HZUMIJAIQ',
        'BHDYWLIPQ',
        'GJOORSFSQ',
        'RCMFIKBJF',
        'UKPUDPFHV',
        'JQTEQJQHW',
        'WSYSODEOO',
        'DPBUIKRLD',
        'DQSEVFFZS',
      ],
      ['FROG', 'BIRD', 'MOUSE'],
    ),
    SkipWordSearchBoard(
      [
        'VPYPHVSWM',
        'HITZYPSMC',
        'TEPSIPAUQ',
        'YHMXPJPBX',
        'QVALPIYOU',
        'MKXABOYXY',
        'WOLRDNSHU',
        'VYYVIKHAS',
        'ECMCNETPN',
      ],
      ['PINE', 'PALM', 'MAPLE', 'OAK'],
    ),
    SkipWordSearchBoard(
      [
        'OTRWPJXXE',
        'VHDSSIDFI',
        'RDIJRQISW',
        'PEKCPEABB',
        'XLVNYHUWC',
        'EERVOAHWS',
        'YSETFTAIH',
        'PHEOKZAQL',
        'BXRHFDYFU',
      ],
      ['RIVER', 'WAVE', 'LAKE', 'SHORE', 'FISH'],
    ),
  ],
};
