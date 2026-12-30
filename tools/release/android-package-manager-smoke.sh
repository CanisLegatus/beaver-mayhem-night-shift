#!/usr/bin/env bash
# Real emulator PackageManager install/launch gate. Requires Linux KVM on CI.
# No user device is modified, and no secret signing key is needed.
set -euo pipefail
apk="$(realpath "${1:?signed APK}")"
out="$(mkdir -p "${2:?evidence directory}" && realpath "${2}")"
api="${3:-35}"
[[ "$api" == 35 || "$api" == 36 ]]
pkg=org.canislegatus.beavermayhem.nightshift
export JAVA_HOME="${JAVA_HOME_17_X64:-${JAVA_HOME:?}}"
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"
test -e /dev/kvm
sudo chmod 666 /dev/kvm
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$ANDROID_HOME" --install 'emulator' 'platform-tools' "system-images;android-$api;google_apis;x86_64"
unset ANDROID_SDK_HOME
export ANDROID_USER_HOME="$RUNNER_TEMP/ns-android"
export ANDROID_AVD_HOME="$RUNNER_TEMP/ns-avds"
mkdir -p "$ANDROID_USER_HOME" "$ANDROID_AVD_HOME"
name="ns_api$api"
avd="$ANDROID_AVD_HOME/$name.avd"
echo no | "$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager" create avd --force --name "$name" --package "system-images;android-$api;google_apis;x86_64" --path "$avd"
test -s "$avd/config.ini"
if ! test -s "$ANDROID_AVD_HOME/$name.ini"; then
 printf 'avd.ini.encoding=UTF-8\npath=%s\ntarget=android-%s\n' "$avd" "$api" > "$ANDROID_AVD_HOME/$name.ini"
fi
"$ANDROID_HOME/emulator/emulator" -list-avds | grep -Fx "$name"
"$ANDROID_HOME/emulator/emulator" -accel-check
nohup "$ANDROID_HOME/emulator/emulator" -avd "$name" -no-window -no-audio -no-snapshot -no-boot-anim -gpu swiftshader_indirect -memory 4096 >"$out/emulator.log" 2>&1 &
emu=$!
trap 'adb logcat -d -s PackageManager PackageInstaller PackageInstallerSession AndroidRuntime installd NativeLibraryHelper godot >"$out/final-logcat.log" 2>/dev/null || true; adb emu kill >/dev/null 2>&1 || true; kill "$emu" 2>/dev/null || true' EXIT
for i in $(seq 1 60); do
 if adb devices | grep -q '^emulator-'; then break; fi
 if ! kill -0 "$emu" 2>/dev/null; then cat "$out/emulator.log"; exit 1; fi
 sleep 2
done
timeout 180 adb wait-for-device
for i in $(seq 1 120); do
 if [[ "$(adb shell getprop sys.boot_completed | tr -d '\r')" == 1 ]]; then break; fi
 sleep 2
done
test "$(adb shell getprop sys.boot_completed | tr -d '\r')" = 1
adb shell getprop ro.product.cpu.abilist | tr -d '\r' | tee "$out/abi.log"
grep -Eq '(^|,)arm64-v8a(,|$)' "$out/abi.log"
adb shell getprop ro.build.version.release | tee "$out/android-version.log"
adb logcat -c
sha256sum "$apk" | tee "$out/tested-sha256.txt"
adb install --no-streaming "$apk" 2>&1 | tee "$out/install.log"
grep -Fxq Success "$out/install.log"
adb shell am start -W -n "$pkg/com.godot.game.GodotAppLauncher" | tee "$out/start.log"
grep -q '^Status: ok' "$out/start.log"
sleep 25
adb shell pidof "$pkg" | tee "$out/pid.log" | grep -Eq '[0-9]+'
adb logcat -d -s AndroidRuntime godot > "$out/runtime.log"
if grep -Eq 'FATAL EXCEPTION|Fatal signal' "$out/runtime.log"; then exit 1; fi
adb shell screencap -p /sdcard/ns.png
adb pull /sdcard/ns.png "$out/ns.png"
# Software emulator may have different GL uniform limits; report explicitly,
# do not substitute the installation smoke for visual quality or physical FPS.
if grep -q 'ShaderGLES3: Program linking failed' "$out/runtime.log"; then
 echo 'GLES_EMULATOR_SHADER_LIMIT' | tee "$out/render-warning.txt"
fi
echo 'NIGHTSHIFT_ANDROID_INSTALL_LAUNCH_OK' | tee "$out/ANDROID_INSTALL.txt"
