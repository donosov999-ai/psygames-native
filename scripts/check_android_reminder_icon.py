#!/usr/bin/env python3
"""Значок напоминаний доехал до готового пакета Android.

Его зовут только по имени из Dart, поэтому сжатие ресурсов считает его лишним.
Без значка flutter_local_notifications не запускается: системный вопрос не
появляется, напоминания не включаются. В отладочной сборке этого не видно.

Usage: check_android_reminder_icon.py app-release.aab [app-release.apk ...]
"""
import re
import sys
import zipfile

ICON = 'ic_reminder'
# Выброшенный ресурс сжатие иногда оставляет пустышкой; настоящий рисунок больше.
MIN_BYTES = 200
# Запись таблицы целиком, с длиной перед именем. Просто искать имя нельзя: в AAB 2.75.26
# от выброшенного значка осталась строка с путём к исходнику «/drawable/ic_reminder.xml».
_SIZE = bytes([len(ICON)])
BUNDLE_ENTRY = b'\x12' + _SIZE + ICON.encode()
APK_ENTRIES = (
    _SIZE * 2 + ICON.encode() + b'\0',
    _SIZE + b'\0' + ICON.encode('utf-16-le') + b'\0\0',
)


def problem(path):
    with zipfile.ZipFile(path) as package:
        names = package.namelist()
        bundle = 'base/resources.pb' in names
        table = package.read('base/resources.pb' if bundle else 'resources.arsc')
        if not any(entry in table for entry in ((BUNDLE_ENTRY,) if bundle else APK_ENTRIES)):
            return f'в таблице ресурсов нет {ICON}'
        if not bundle:
            return None  # В APK имена файлов бывают укорочены: рисунок проверяем в AAB.
        files = [n for n in names if re.fullmatch(rf'base/res/drawable[^/]*/{ICON}\.xml', n)]
        if not files:
            return f'нет файла {ICON}.xml'
        size = max(package.getinfo(n).file_size for n in files)
        return f'{ICON}.xml пустой: {size} байт' if size < MIN_BYTES else None


def main(paths):
    if not paths:
        print(__doc__)
        return 2
    failed = False
    for path in paths:
        try:
            found = problem(path)
        except (OSError, KeyError, zipfile.BadZipFile) as error:
            found = f'пакет не читается: {error}'
        if found:
            failed = True
            print(f'::error title=Напоминания::{path}: {found}. Проверь res/raw/keep.xml')
        else:
            print(f'{path}: значок напоминаний на месте')
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
