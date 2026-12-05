#!/usr/bin/env bash
set -euo pipefail

apk=${1:?signed APK required}
code=${EXPECTED_VERSION_CODE:?version code required}
[[ "$code" =~ ^[0-9]+$ ]]
pkg=com.psygames.app
image='system-images;android-35;google_apis;x86_64'
sdk=${ANDROID_HOME:?Android SDK required}
serial=emulator-5554
adb="$sdk/platform-tools/adb"
emulator="$sdk/emulator/emulator"
export ANDROID_AVD_HOME
ANDROID_AVD_HOME=$(mktemp -d)
test -f "$apk"
test -c /dev/kvm
sudo chmod 0666 /dev/kvm
"$sdk/cmdline-tools/latest/bin/sdkmanager" "$image"
printf 'no\n' | "$sdk/cmdline-tools/latest/bin/avdmanager" create avd \
  --name release-smoke --package "$image"
"$emulator" -avd release-smoke -port 5554 -no-window -no-audio \
  -no-snapshot -no-boot-anim -gpu swiftshader_indirect >"$RUNNER_TEMP/release-emulator.log" 2>&1 &
emu_pid=$!
trap 'kill "$emu_pid" 2>/dev/null || true' EXIT

timeout 240 "$adb" -s "$serial" wait-for-device
for ((i=0; i<60; i++)); do
  [[ $("$adb" -s "$serial" shell getprop sys.boot_completed | tr -d '\r') == 1 ]] && break
  sleep 3
done
[[ $("$adb" -s "$serial" shell getprop sys.boot_completed | tr -d '\r') == 1 ]]
"$adb" -s "$serial" shell input keyevent KEYCODE_WAKEUP
"$adb" -s "$serial" shell wm dismiss-keyguard
"$adb" -s "$serial" install "$apk"
installed=$("$adb" -s "$serial" shell dumpsys package "$pkg")
grep -Eq "versionCode=$code([^0-9]|$)" <<<"$installed"
activity=$("$adb" -s "$serial" shell cmd package resolve-activity --brief \
  -a android.intent.action.MAIN -c android.intent.category.LAUNCHER "$pkg" | tail -n 1 | tr -d '\r')
[[ "$activity" == "$pkg/"* ]]
"$adb" -s "$serial" shell am start -W -n "$activity"
for ((i=0; i<10; i++)); do
  "$adb" -s "$serial" shell uiautomator dump /sdcard/psygames-smoke.xml >/dev/null 2>&1 || true
  layout=$("$adb" -s "$serial" exec-out cat /sdcard/psygames-smoke.xml 2>/dev/null || true)
  if grep -Fq "package=\"$pkg\"" <<<"$layout" &&
     grep -Eq '(content-desc|text)="[^"]*(PsyGames|Choose a profile|Games|Workouts|Выберите профиль|Профили|Игры)' <<<"$layout"; then
    "$adb" -s "$serial" shell pidof "$pkg"
    echo "PsyGames versionCode $code: signed APK installed; app screen visible."
    exit 0
  fi
  sleep 3
done
echo "::error title=Android smoke::Signed APK installed but no visible PsyGames screen was confirmed."
exit 1
