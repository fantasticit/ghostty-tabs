#!/bin/zsh
# Keep this identity outside the checkout: TCC recognizes the signer across builds.
set -euo pipefail
umask 077
app=${1:?Usage: sign-local.sh app-path}
signing=${GHOSTTY_SIGNING_DIR:-"$HOME/Library/Application Support/Ghostty Tabs/signing"}
keychain=$signing/local.keychain-db
mkdir -p "$signing"
chmod 700 "$signing"

if [[ ! -f $keychain ]]; then
  # Never silently replace a lost identity: that would invalidate existing grants.
  if [[ -e $signing/password || -e $signing/certificate.pem ]]; then
    print -u2 'Signing keychain is missing. Restore the signing directory from backup.'
    exit 1
  fi
  openssl rand -hex 32 > "$signing/password"
  scratch=$(mktemp -d "$signing/setup.XXXXXX")
  trap 'rm -rf "$scratch"' EXIT
  cat > "$scratch/openssl.cnf" <<'EOF'
[req]
distinguished_name = name
x509_extensions = signing
prompt = no
[name]
CN = Ghostty Tabs Local Code Signing
[signing]
basicConstraints = critical,CA:FALSE
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF
  openssl req -new -newkey rsa:2048 -nodes -x509 -sha256 -days 3650 \
    -config "$scratch/openssl.cnf" -keyout "$scratch/key.pem" \
    -out "$signing/certificate.pem" 2>/dev/null
  openssl pkcs12 -export -inkey "$scratch/key.pem" -in "$signing/certificate.pem" \
    -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1 \
    -out "$scratch/identity.p12" -passout "file:$signing/password"
  security create-keychain -p "$(<"$signing/password")" "$keychain"
  security unlock-keychain -p "$(<"$signing/password")" "$keychain"
  security import "$scratch/identity.p12" -k "$keychain" \
    -P "$(<"$signing/password")" -T /usr/bin/codesign >/dev/null
  security set-key-partition-list -S apple-tool:,apple: -s \
    -k "$(<"$signing/password")" "$keychain" >/dev/null
fi

security unlock-keychain -p "$(<"$signing/password")" "$keychain"
identity=$(openssl x509 -in "$signing/certificate.pem" -noout -fingerprint -sha1 | cut -d= -f2 | tr -d ':')
# Pin both the bundle identifier and certificate, never just the identifier.
codesign --force --sign "$identity" --keychain "$keychain" --timestamp=none \
  --requirements "=designated => identifier \"com.custw.ghostty-tabs\" and certificate leaf = H\"$identity\"" \
  --entitlements "${0:A:h}/Ghostty.entitlements" "$app"
codesign --verify --strict "$app"
