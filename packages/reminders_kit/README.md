# reminders_kit — напоминания на телефоне без сервера

Общий модуль приложений. Главное — не надоедать.

## Что уже внутри

- «Продолжим?» включено у всех, пока человек сам не выключит (решение Дениса 02.01.2027). Своё начальное состояние — параметр `defaults`. После обновления включается у тех, кто настройку не трогал; сохранённый выбор главнее.
- Разрешение телефона просим сами один раз (`askOnce`), после первой игры или урока, а не при запуске. Отказ повторно не спрашиваем.
- Без разрешения ничего не ставится и не записывается.
- Не больше одного уведомления в день на приложение: номер уведомления и есть день.
- Ставятся три ближайших. Не открыл приложение три раза подряд — дальше тишина до следующего входа. Запас меняется параметром `ahead`.
- Ежедневное сделано сегодня — сегодня о нём не напоминаем.
- «Продолжим?» один раз за перерыв, не раньше суток после последнего захода и не ночью.
- Меняется только разница с тем, что уже стоит в телефоне (`planDiff`), ближайшее ставится первым.
- Пояс берётся при каждом пересчёте, частые пересчёты схлопываются, без звука и без точных будильников.

## Слои

| Файл | Что делает |
|---|---|
| `lib/src/plan.dart` | расчёт, чистый Dart: когда, сколько, что изменить |
| `lib/src/phone.dart` | отправка в iPhone и Android |
| `lib/src/reminders.dart` | связывает расчёт, телефон и приложение |

Экран настроек и тексты на 18 языках — в приложении.

## Как подключить

1. `pubspec.yaml`: `reminders_kit` по пути или из Git.
2. Написать `ReminderSource`: сделано ли сегодня, слова ежедневного напоминания, куда позвать после перерыва, чтение и запись памяти.
3. При запуске, только если `SystemReminderPhone.supported`:
   ```dart
   final reminders = Reminders(source, SystemReminderPhone(
     androidIcon: 'ic_reminder', channelName: () => 'Напоминания'));
   unawaited(reminders.start());
   ```
4. Слушать `reminders.opened`, открыть адрес и поставить `null`.
5. Человек вернулся из игры или урока и уже что-то прошёл: `reminders.askOnce()`. Не поверх «Что нового» и не посреди партии.
6. В настройках: при открытии раздела `askOnce()`, переключатель — `reminders.save(prefs.copyWith(daily: true))`. Вернулось `false` — человек не разрешил, показать, где разрешить.
7. Сменили язык в приложении — `reminders.refresh()`.

**iPhone**, `AppDelegate.swift`, первой строкой запуска (нужен `import UserNotifications`):
```swift
UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
```

**Android**
- `build.gradle.kts`: `compileSdk = 37`, `isCoreLibraryDesugaringEnabled = true` и `coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")`.
- `AndroidManifest.xml`: разрешение `RECEIVE_BOOT_COMPLETED` и два приёмника `ScheduledNotificationReceiver`, `ScheduledNotificationBootReceiver`. Без второго план пропадёт после перезагрузки.
- `res/drawable/ic_reminder.xml`: одноцветный значок, цветную иконку Android покажет белым квадратом.
- `res/raw/keep.xml` с `tools:keep="@drawable/ic_reminder"`. Значок зовут только по имени из Dart, и релизная сборка выбрасывает его как лишний: системный вопрос не появляется, `save()` возвращает `false`. В отладочной сборке и в тестах этого не видно.
- Android Gradle Plugin не ниже 9.1.0.
- Проверка готового пакета: `python3 scripts/check_android_reminder_icon.py app-release.aab` или `aapt2 dump resources app.apk | grep ic_reminder`.
