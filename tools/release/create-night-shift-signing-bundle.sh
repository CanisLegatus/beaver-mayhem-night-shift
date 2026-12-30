#!/usr/bin/env bash
# One-time creation of the distinct package's permanent Android signing key.
# Outputs are PRIVATE; never put the returned directory in git, artifacts, or chat.
set -euo pipefail
umask 077
out="${1:?Pass a new private output directory OUTSIDE the game repository}"
[[ ! -e "$out" ]] || { echo 'Refusing to overwrite an existing signing key directory.' >&2; exit 1; }
out="$(realpath -m "$out")"
if repo="$(git rev-parse --show-toplevel 2>/dev/null)"; then
  [[ "$out" != "$repo" && "$out" != "$repo/"* ]] || { echo 'Signing files cannot be stored inside the repository.' >&2; exit 1; }
fi
mkdir -m 700 -p "$out"
openssl rand -hex 32 > "$out/password"
alias=beaver-night-shift
keytool -genkeypair -storetype PKCS12 -keystore "$out/nightshift-signing.p12" -storepass:file "$out/password" \
  -keypass:file "$out/password" -alias "$alias" -keyalg RSA -keysize 3072 -validity 12000 \
  -dname 'CN=Beaver Mayhem Night Shift' > "$out/keytool.log" 2>&1
keytool -exportcert -storetype PKCS12 -keystore "$out/nightshift-signing.p12" -storepass:file "$out/password" -alias "$alias" -file "$out/signing-cert.der" >/dev/null 2>&1
sha256sum "$out/signing-cert.der" | cut -d' ' -f1 > "$out/night-shift-signer.sha256"
python3 - "$out" "$alias" <<'PY'
import base64,json,sys
from pathlib import Path
p=Path(sys.argv[1]); pw=(p/'password').read_text().strip()
(p/'bundle.json').write_text(json.dumps({'keystore':base64.b64encode((p/'nightshift-signing.p12').read_bytes()).decode(),
 'alias':sys.argv[2],'password':pw,'key_password':pw},separators=(',',':')))
PY
chmod 600 "$out"/*
printf 'Private signing bundle created (never inspect or send its contents).\nPublic certificate SHA-256: '
cat "$out/night-shift-signer.sha256"
printf '\nUse an authenticated GitHub CLI to store the private bundle without printing it:\n'
printf 'gh secret set BEAVER_NIGHT_SHIFT_SIGNING_BUNDLE --repo CanisLegatus/beaver-mayhem-night-shift < /path/to/private/bundle.json\n'
printf 'Commit ONLY the public fingerprint file as tools/release/night-shift-signer.sha256. Securely back up the PKCS12 and password before publishing.\n'
