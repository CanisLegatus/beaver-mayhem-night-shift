#!/usr/bin/env bash
# Sign a CI-aligned, content-verified unsigned artifact with the permanent
# Night Shift key kept offline. Never display or upload the private bundle.
set -euo pipefail
umask 077
private_temp="$(mktemp -d)"
trap 'rm -rf -- "$private_temp"' EXIT
in="$(realpath "${1:?unsigned artifact directory}")"
private="$(realpath "${2:?private key directory from create-night-shift-signing-bundle.sh}")"
pin_file="$(realpath "${3:?public signer pin from the exact release commit}")"
expected_commit="${4:?exact 40-hex commit SHA of successful CI}"
out="${5:?new signed release output directory}"
tool="${6:-${ANDROID_HOME:?provide Android SDK or build-tools directory}/build-tools/35.0.1}"
[[ "$expected_commit" =~ ^[0-9a-f]{40}$ ]]
[[ ! -e "$out" ]] || { echo 'Refusing to overwrite an existing signed release directory.' >&2; exit 1; }
[[ -x "$tool/apksigner" && -x "$tool/zipalign" && -x "$tool/aapt2" ]]
mkdir -p "$out"; out="$(realpath "$out")"
pin="$(tr -d '[:space:]' < "$pin_file" | tr '[:upper:]' '[:lower:]')"
[[ "$pin" =~ ^[0-9a-f]{64}$ ]]
[[ "$(tr -d '[:space:]' < "$private/night-shift-signer.sha256")" == "$pin" ]]
# CI metadata/checksums are tied to the checked artifact, not user-supplied filenames.
(cd "$in" && sha256sum -c SHA256SUMS)
[[ "$(cat "$in/SIGNING.txt")" == unsigned-pending-local ]]
grep -Eq '^NIGHTSHIFT_SMOKE ([0-9]+)/\1$' "$in/SMOKE.txt"
grep -Fxq 'NIGHT_SHIFT_PACKED_BOOT_OK' "$in/PACKED_BOOT.txt"
python3 - "$in" "$expected_commit" <<'PYMETA'
import json,re,sys
from pathlib import Path
p=Path(sys.argv[1]); d=json.loads((p/'RELEASE.json').read_text()); checks=json.loads((p/'APK_CONTENTS.json').read_text())
assert d['commit']==sys.argv[2] and d['package']=='org.canislegatus.beavermayhem.nightshift'
assert d['tag']=='v'+d['version'] and re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+',d['version'])
assert d['signing']=='unsigned-pending-local' and d['signing_certificate_sha256'] is None
assert len(checks['books'])==21 and checks['providers']==21 and checks['card_games']==17 and checks['card_books']==18
assert checks['companion_complete'] and checks['extractNativeLibs']
PYMETA
apk='beaver-mayhem-night-shift-arm64.apk'
unsigned="$in/beaver-mayhem-night-shift-arm64-unsigned.apk"
if "$tool/apksigner" verify "$unsigned" >/dev/null 2>&1; then echo 'Expected unsigned APK.' >&2; exit 1; fi
"$tool/zipalign" -c -P 16 4 "$unsigned"
# apksigner caches file readers by name and expects distinct files/lines.
# Copy without ever reading, displaying, or exporting the password.
cp "$private/password" "$private_temp/key-password"
"$tool/apksigner" sign --ks "$private/nightshift-signing.p12" --ks-key-alias beaver-night-shift \
 --ks-pass "file:$private/password" --key-pass "file:$private_temp/key-password" --v4-signing-enabled false --out "$out/$apk" "$unsigned"
"$tool/apksigner" verify --print-certs "$out/$apk" > "$out/SIGNATURE.txt"
certificate="$(awk '/Signer #1 certificate SHA-256 digest:/{print $NF}' "$out/SIGNATURE.txt" | tr '[:upper:]' '[:lower:]')"
[[ "$certificate" == "$pin" ]] || { echo 'Signature mismatches pinned permanent certificate.' >&2; exit 1; }
"$tool/zipalign" -c -P 16 4 "$out/$apk"
unzip -tq "$out/$apk"
badging="$("$tool/aapt2" dump badging "$out/$apk")"
grep -Fq "package: name='org.canislegatus.beavermayhem.nightshift'" <<< "$badging"
version="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$in/RELEASE.json")"
code="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version_code"])' "$in/RELEASE.json")"
grep -Fq "versionCode='$code' versionName='$version'" <<< "$badging"
grep -Fq "application-label:'Beaver Mayhem: Night Shift'" <<< "$badging"
grep -Eq "^native-code: 'arm64-v8a'[[:space:]]*$" <<< "$badging"
grep -Fq 'android.permission.VIBRATE' <<< "$badging"
! grep -Fq 'android.permission.INTERNET' <<< "$badging"
# Prove signing did not mutate a single preexisting runtime ZIP entry.
python3 - "$unsigned" "$out/$apk" <<'PYCHECK'
from zipfile import ZipFile
from hashlib import file_digest
import sys,re
def entries(z):
 return [n for n in z.namelist() if not re.fullmatch(r'META-INF/(?:[^/]+\.(?:RSA|DSA|EC|SF)|MANIFEST\.MF)',n,re.IGNORECASE)]
with ZipFile(sys.argv[1]) as before, ZipFile(sys.argv[2]) as after:
 names=entries(before); other=entries(after)
 assert len(names)==len(set(names)) and len(other)==len(set(other)) and set(names)==set(other)
 for name in names:
  with before.open(name) as a,after.open(name) as b: assert file_digest(a,'sha256').digest()==file_digest(b,'sha256').digest(),name
 print(f'Local signing preserved all {len(names)} runtime entries.')
PYCHECK
for f in stockfish-19-source.tar.gz strategy-native-source.zip other-native-sources.zip SMOKE.txt PACKED_BOOT.txt; do cp "$in/$f" "$out/"; done
printf 'registered\n' > "$out/SIGNING.txt"
python3 - "$in" "$out" "$certificate" "$apk" <<'PYMETA'
import json,sys
from pathlib import Path
inp,out=map(Path,sys.argv[1:3])
d=json.loads((inp/'RELEASE.json').read_text()); d['signing']='registered'; d['signing_certificate_sha256']=sys.argv[3]; d['publication']='ready for publication'
(out/'RELEASE.json').write_text(json.dumps(d,indent=2)+'\n')
checks=json.loads((inp/'APK_CONTENTS.json').read_text()); checks['apk_size_bytes']=(out/sys.argv[4]).stat().st_size
checks['scope']='signed locally; all verified CI ZIP entries byte-exact, certificate/alignment/package checked'
(out/'APK_CONTENTS.json').write_text(json.dumps(checks,indent=2)+'\n')
PYMETA
(cd "$out" && sha256sum "$apk" stockfish-19-source.tar.gz strategy-native-source.zip other-native-sources.zip RELEASE.json SMOKE.txt PACKED_BOOT.txt SIGNING.txt SIGNATURE.txt APK_CONTENTS.json > SHA256SUMS && sha256sum -c SHA256SUMS)
echo 'Permanent signer verified; output ready for publication from the exact matching main commit.'
