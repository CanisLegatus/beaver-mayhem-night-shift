#!/usr/bin/env bash
# Build the independent Night Shift Android package; no world packs, world bake or prior APK.
set -euo pipefail
out="$(mkdir -p "${1:-dist}" && realpath "${1:-dist}")"
repo="$(git rev-parse --show-toplevel)"
commit="$(git -C "$repo" rev-parse HEAD)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
umask 077
package='org.canislegatus.beavermayhem.nightshift'
apk='beaver-mayhem-night-shift-arm64.apk'
stockfish_source='stockfish-19-source.tar.gz'
strategy_source='strategy-native-source.zip'
license_source='other-native-sources.zip'
for name in "$apk" "$stockfish_source" "$strategy_source" "$license_source"; do
  [[ ! -e "$out/$name" ]] || { echo "Use a fresh output directory: $out/$name already exists" >&2; exit 1; }
done
: "${ANDROID_HOME:?}" "${JAVA_HOME:?}" "${GODOT_TEMPLATES_HOME:?}" "${BEAVER_FOOLFISH_BIN_DIR:?provide locked FoolFish native binaries}"
tool="$ANDROID_HOME/build-tools/35.0.1"
ndk="${ANDROID_NDK_HOME:-$ANDROID_HOME/ndk/28.2.13676358}"
test -x "$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/clang" || { echo "Missing NDK r28c: $ndk" >&2; exit 1; }
release_required="${BEAVER_NIGHT_SHIFT_REQUIRE_REGISTERED:-0}"
[[ "$release_required" == 0 || "$release_required" == 1 ]]
sign_mode="${BEAVER_NIGHT_SHIFT_SIGN_MODE:-auto}"
[[ "$sign_mode" == auto || "$sign_mode" == unsigned ]]
if [[ "$release_required" == 1 ]]; then
  test -s "$repo/tools/release/night-shift-signer.sha256" || { echo 'Publication requires the public signing-certificate pin.' >&2; exit 1; }
  # Missing registered secret means a verified signing handoff, NOT an
  # ephemeral release. CI has no access to the permanent private key.
  if [[ -z "${BEAVER_NIGHT_SHIFT_SIGNING_BUNDLE:-}" ]]; then sign_mode=unsigned; fi
fi
if [[ "$sign_mode" == unsigned ]]; then
  apk="beaver-mayhem-night-shift-arm64-unsigned.apk"
  [[ ! -e "$out/$apk" ]]
  printf '%s\n' unsigned-pending-local > "$out/SIGNING.txt"
elif [[ -n "${BEAVER_NIGHT_SHIFT_SIGNING_BUNDLE:-}" ]]; then
  printf '%s' "$BEAVER_NIGHT_SHIFT_SIGNING_BUNDLE" | env -u BEAVER_NIGHT_SHIFT_SIGNING_BUNDLE python3 -c '
import base64, json, pathlib, sys
target = pathlib.Path(sys.argv[1]); data = json.load(sys.stdin)
target.joinpath("key.p12").write_bytes(base64.b64decode(data["keystore"], validate=True))
for key, value in (("password", data["password"]), ("key_password", data.get("key_password", data["password"])), ("alias", data["alias"])):
    if not value or "\n" in value or "\r" in value: raise SystemExit("Invalid signing bundle field")
    target.joinpath(key).write_text(value + "\n")
' "$tmp"
  printf '%s\n' registered > "$out/SIGNING.txt"
else
  openssl rand -hex 32 > "$tmp/password"; cp "$tmp/password" "$tmp/key_password"
  printf '%s\n' beaver-night-shift > "$tmp/alias"
  keytool -genkeypair -storetype PKCS12 -keystore "$tmp/key.p12" -storepass:file "$tmp/password" \
    -keypass:file "$tmp/key_password" -alias beaver-night-shift -keyalg RSA -keysize 2048 -validity 3650 \
    -dname 'CN=Beaver Mayhem Night Shift'
  printf '%s\n' ephemeral-test-key > "$out/SIGNING.txt"
fi
unset BEAVER_NIGHT_SHIFT_SIGNING_BUNDLE
mkdir -p "$tmp/project" "$tmp/config/godot" "$tmp/cache" "$tmp/data/godot"
ln -s "$(realpath "$GODOT_TEMPLATES_HOME")" "$tmp/data/godot/export_templates"
export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
(cd "$repo" && git archive "$commit") | tar -xf - -C "$tmp/project"
project="$tmp/project"
grep -Fxq 'name="Android Night Shift"' "$project/export_presets.cfg"
grep -Fxq "package/unique_name=\"$package\"" "$project/export_presets.cfg"
grep -Fxq 'custom_features=""' "$project/export_presets.cfg"
grep -Fxq 'permissions/vibrate=true' "$project/export_presets.cfg"
grep -Fxq 'permissions/internet=false' "$project/export_presets.cfg"
python3 - "$project" "$commit" "$out/RELEASE.json" <<'PY'
import json,re,sys
from pathlib import Path
p=Path(sys.argv[1]); project=(p/'project.godot').read_text(); preset=(p/'export_presets.cfg').read_text()
version=re.search(r'^config/version="([0-9]+\.[0-9]+\.[0-9]+)"$',project,re.M)[1]
code=int(re.search(r'^version/code=([0-9]+)$',preset,re.M)[1])
assert 'Beaver Mayhem: Night Shift' in project
assert code>=1
if __import__('os').environ.get('BEAVER_NIGHT_SHIFT_REQUIRE_REGISTERED') == '1':
    icon=re.search(r'^config/icon="res://([^"]+)"$',project,re.M)[1]
    android_icon=re.search(r'^launcher_icons/main_192x192="res://([^"]+)"$',preset,re.M)[1]
    for path in (icon,android_icon):
        candidate=(p/path).resolve()
        assert p.resolve() in candidate.parents and candidate.is_file() and candidate.stat().st_size>0, path
        assert path not in ('assets/player.png','assets/ui/front_menu/canis-legatus-splash.png'), 'Use the approved independent Night Shift launcher icon'
    if (p/'assets/player.png').is_file():
        assert all((p/x).read_bytes() != (p/'assets/player.png').read_bytes() for x in (icon,android_icon)), 'Original icon is not the independent launcher icon'
json.dump({'title':'Beaver Mayhem: Night Shift','version':version,'version_code':code,'package':'org.canislegatus.beavermayhem.nightshift','tag':'v'+version,'commit':sys.argv[2],'qa':'smoke','publication':'not published by build'},open(sys.argv[3],'w'),indent=2)
PY
release_version="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$out/RELEASE.json")"
release_code="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version_code"])' "$out/RELEASE.json")"
sed -i 's|^package/signed=.*|package/signed=false|' "$project/export_presets.cfg"
cat > "$tmp/config/godot/editor_settings-4.7.tres" <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME"
SETTINGS
export STOCKFISH_ARCHIVE_CACHE="$tmp/stockfish-cache"
export KATAGO_DOWNLOADS="$tmp/katago-cache"
export KATAGO_DIR="$tmp/katago"
# Stage native model weights before import; all source recipes are retained from v0.40.
bash "$project/tools/go/prepare-katago.sh" "$KATAGO_DIR"
bash "$project/tools/go/prepare-katago-models.sh" "$KATAGO_DIR"
bash "$project/tools/chess/stockfish-source.sh" "$out/$stockfish_source"
# Native chess counterpart for the smoke runtime (editor); Android engine builds below.
bash "$project/tools/chess/prepare-stockfish.sh" linux "$tmp/stockfish-linux"
export STOCKFISH_BIN="$tmp/stockfish-linux/stockfish"
export BEAVER_TEST_FOOLFISH_WORKER="$BEAVER_FOOLFISH_BIN_DIR/linux-x86_64/durak-worker"
mkdir -p "$project/assets/go-katago"
cp "$KATAGO_DIR"/{main.txt.gz,human.bin.gz,MODELS.txt,LICENSE-KataGo-Networks.html} "$project/assets/go-katago/"
godot --headless --path "$project" -e --import >"$tmp/import.log" 2>&1 || { cat "$tmp/import.log"; exit 1; }
if grep -Eq 'SCRIPT ERROR|Parse Error' "$tmp/import.log"; then cat "$tmp/import.log"; exit 1; fi
# Public entry-point smoke in clean local user storage; no standalone lab mode.
timeout 300 godot --headless --fixed-fps 60 --path "$project" -s tests/nightshift/smoke.gd 2>&1 | tee "$out/SMOKE.txt"
if grep -Eq '^FAIL( |:)|SCRIPT ERROR|Parse Error' "$out/SMOKE.txt"; then exit 1; fi
grep -Eq '^NIGHTSHIFT_SMOKE ([0-9]+)/\1$' "$out/SMOKE.txt"
# Separate pack boot from source smoke. Tests are excluded from export, script runner
# only sees an external copy of the exact standalone test.
godot --headless --path "$project" --export-pack 'Android Night Shift' "$tmp/content.zip"
mkdir -p "$tmp/packed-data" "$tmp/packed-cache" "$tmp/packed-config" "$tmp/packed-run"
(cd "$tmp/packed-run" && XDG_DATA_HOME="$tmp/packed-data" XDG_CONFIG_HOME="$tmp/packed-config" XDG_CACHE_HOME="$tmp/packed-cache" \
  timeout 300 godot --headless --max-fps 30 --main-pack "$tmp/content.zip" -s "$project/tools/release/night-shift-packed-boot.gd" -- --nightshift-test) 2>&1 | tee "$out/PACKED_BOOT.txt"
grep -Fxq 'NIGHT_SHIFT_PACKED_BOOT_OK' "$out/PACKED_BOOT.txt"
if grep -Eq '^ERROR:|^SCRIPT ERROR|Parse Error' "$out/PACKED_BOOT.txt"; then exit 1; fi
godot --headless --path "$project" --export-release "Android Night Shift" "$tmp/unsigned.apk"
python3 "$project/tools/release/repair-android-export.py" "$tmp/unsigned.apk" "$tmp/unsigned-repaired.apk"
mv "$tmp/unsigned-repaired.apk" "$tmp/unsigned.apk"
bash "$project/tools/chess/build-stockfish-android.sh" "$out/$stockfish_source" "$tmp/stockfish-android" "$ndk"
python3 "$project/tools/chess/package-android-engine.py" "$tmp/unsigned.apk" "$tmp/chess.apk" "$tmp/stockfish-android"
bash "$project/tools/go/build-katago-android.sh" "$tmp/katago-android" "$ndk"
python3 "$project/tools/go/package-katago-android.py" "$tmp/chess.apk" "$tmp/engines.apk" "$tmp/katago-android"
python3 "$project/tools/release/package-foolfish.py" "$tmp/engines.apk" "$tmp/durak.apk" "$BEAVER_FOOLFISH_BIN_DIR/arm64-v8a/libdurak_foolfish.so" "$project/native/foolfish/LICENSE-Foolfish"
strategy_android="$tmp/strategy-android"
cached_strategy="${BEAVER_STRATEGY_NATIVE_ANDROID_ARTIFACT:-}"
if [[ -n "$cached_strategy" && -f "$cached_strategy/SHA256SUMS" ]] &&
  [[ "$(sha256sum "$cached_strategy/SHA256SUMS" | cut -d' ' -f1)" == 2f00b73bd8b149a588f735a2683d5f4999837ffbab0bd04247de706e1e1764f0 ]] &&
  cmp -s "$cached_strategy/reproduce-build.sh" "$project/docs/intellectual/strategy_native_build.sh" &&
  (cd "$cached_strategy" && sha256sum -c SHA256SUMS); then
  strategy_android="$cached_strategy"
else
  ANDROID_NDK_ROOT="$ndk" bash "$project/docs/intellectual/strategy_native_build.sh" android "$strategy_android"
fi
python3 "$project/tools/strategy/package-strategy-android.py" "$tmp/durak.apk" "$tmp/strategy.apk" "$strategy_android" --source-output "$out/$strategy_source"
test -s "$out/$strategy_source"
# All gameplay content is already stored by the Godot exporter. No world30 repacking.
"$tool/zipalign" -P 16 -f 4 "$tmp/strategy.apk" "$tmp/aligned.apk"
if [[ "$sign_mode" == unsigned ]]; then
  cp "$tmp/aligned.apk" "$out/$apk"
  certificate=""
  printf 'UNSIGNED ALIGNED APK — private signing handoff; do not install or publish.\n' > "$out/SIGNATURE.txt"
  if "$tool/apksigner" verify "$out/$apk" >/dev/null 2>&1; then
    echo 'Unexpected signature on unsigned handoff APK.' >&2; exit 1
  fi
else
  "$tool/apksigner" sign --ks "$tmp/key.p12" --ks-key-alias "$(cat "$tmp/alias")" \
    --ks-pass "file:$tmp/password" --key-pass "file:$tmp/key_password" --v4-signing-enabled false --out "$out/$apk" "$tmp/aligned.apk"
  "$tool/apksigner" verify --print-certs "$out/$apk" > "$out/SIGNATURE.txt"
  certificate="$(awk '/Signer #1 certificate SHA-256 digest:/{print $NF}' "$out/SIGNATURE.txt" | tr '[:upper:]' '[:lower:]')"
  [[ "$certificate" =~ ^[0-9a-f]{64}$ ]]
  if [[ -f "$project/tools/release/night-shift-signer.sha256" && "$(cat "$out/SIGNING.txt")" == registered ]]; then
    pin="$(tr -d '[:space:]' < "$project/tools/release/night-shift-signer.sha256" | tr '[:upper:]' '[:lower:]')"
    [[ "$pin" =~ ^[0-9a-f]{64}$ && "$certificate" == "$pin" ]] || { echo 'Registered signing certificate differs from pinned Night Shift identity.' >&2; exit 1; }
  fi
  if [[ "$release_required" == 1 && "$(cat "$out/SIGNING.txt")" != registered ]]; then
    echo 'Refusing to publish an ephemeral signer.' >&2; exit 1
  fi
fi
unzip -tq "$out/$apk"
"$tool/zipalign" -c -P 16 4 "$out/$apk"
python3 - "$out/RELEASE.json" "$out/SIGNING.txt" "$certificate" <<'PYMETA'
import json,sys
from pathlib import Path
p=Path(sys.argv[1]); d=json.loads(p.read_text()); d['signing']=Path(sys.argv[2]).read_text().strip();d['signing_certificate_sha256']=sys.argv[3] or None
p.write_text(json.dumps(d,indent=2)+'\n')
PYMETA
badging="$("$tool/aapt2" dump badging "$out/$apk")"
grep -Fq "package: name='$package'" <<< "$badging"
grep -Fq "versionCode='$release_code' versionName='$release_version'" <<< "$badging"
grep -Fq "application-label:'Beaver Mayhem: Night Shift'" <<< "$badging"
grep -Eq "^native-code: 'arm64-v8a'[[:space:]]*$" <<< "$badging"
grep -Fq 'android.permission.VIBRATE' <<< "$badging"
if grep -Fq 'android.permission.INTERNET' <<< "$badging"; then echo 'Unexpected Android network permission.' >&2; exit 1; fi
unzip -p "$out/$apk" lib/arm64-v8a/libdurak_foolfish.so > "$tmp/foolfish-from-apk.so"
cmp "$tmp/foolfish-from-apk.so" "$BEAVER_FOOLFISH_BIN_DIR/arm64-v8a/libdurak_foolfish.so"
for engine in chess_stockfish go_katago; do
  unzip -p "$out/$apk" "lib/arm64-v8a/lib$engine.so" > "$tmp/$engine.from-apk.so"
  case "$engine" in chess_stockfish) original="$tmp/stockfish-android/lib$engine.so";; go_katago) original="$tmp/katago-android/lib$engine.so";; esac
  cmp "$tmp/$engine.from-apk.so" "$original"
done
python3 "$project/tools/release/verify-night-shift-apk.py" "$out/$apk" "$project" "$strategy_android" "$out/$strategy_source" > "$out/APK_CONTENTS.json"
# Publish only the source companions and licensing notices as artifact outputs (not git commits).
python3 "$project/tools/release/night-shift-other-native-source.py" "$project" "$KATAGO_DOWNLOADS" "$tmp/katago-android" "$out/$license_source"
(cd "$out" && sha256sum "$apk" "$stockfish_source" "$strategy_source" "$license_source" RELEASE.json SMOKE.txt PACKED_BOOT.txt SIGNING.txt SIGNATURE.txt APK_CONTENTS.json > SHA256SUMS && sha256sum -c SHA256SUMS)
