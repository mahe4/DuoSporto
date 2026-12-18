#!/usr/bin/env bash
# Erzeugt einmalig den Signierschlüssel für DuoSporto-Releases.
#
#   scripts/create_signing_key.sh            # Schlüssel + android/key.properties anlegen
#   scripts/create_signing_key.sh --github   # zusätzlich als GitHub-Secrets hochladen (braucht `gh`)
#
# Der Schlüssel landet außerhalb des Repos (Standard: ~/.duosporto/).
# WICHTIG: Schlüsseldatei und Passwort sicher aufbewahren (z.B. Passwortmanager).
# Ohne diesen Schlüssel lassen sich keine Updates mehr über die installierte App spielen.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIR="${DUOSPORTO_KEY_DIR:-$HOME/.duosporto}"
STORE="$DIR/upload-keystore.jks"
ALIAS="duosporto"
PROPS="$ROOT/android/key.properties"
UPLOAD=false
[[ "${1:-}" == "--github" ]] && UPLOAD=true

if [[ -e "$STORE" ]]; then
  echo "Es gibt bereits einen Schlüssel: $STORE"
  echo "Aus Sicherheitsgründen wird er nicht überschrieben."
  if $UPLOAD && [[ -f "$PROPS" ]]; then
    echo "Lade vorhandenen Schlüssel als GitHub-Secrets hoch …"
  else
    exit 1
  fi
else
  command -v keytool >/dev/null || { echo "keytool nicht gefunden (Java/JDK installieren)."; exit 1; }
  mkdir -p "$DIR"
  chmod 700 "$DIR"
  # PKCS12: Store- und Key-Passwort sind gleich.
  PASS="$(openssl rand -base64 30 | tr -d '/+=' | cut -c1-32)"
  keytool -genkeypair -v \
    -keystore "$STORE" -storetype PKCS12 \
    -alias "$ALIAS" -keyalg RSA -keysize 4096 -validity 10000 \
    -storepass "$PASS" -keypass "$PASS" \
    -dname "CN=DuoSporto" >/dev/null
  chmod 600 "$STORE"
  umask 177
  cat > "$PROPS" <<EOF
storeFile=$STORE
storePassword=$PASS
keyAlias=$ALIAS
keyPassword=$PASS
EOF
  echo "Schlüssel erstellt:   $STORE"
  echo "Lokale Konfiguration: $PROPS (nicht im Repo)"
fi

# Werte aus key.properties lesen (auch für bereits vorhandene Schlüssel).
prop() { grep "^$1=" "$PROPS" | cut -d= -f2-; }

if $UPLOAD; then
  command -v gh >/dev/null || { echo "gh (GitHub CLI) nicht gefunden."; exit 1; }
  base64 -w0 "$(prop storeFile)" | gh secret set KEYSTORE_BASE64
  prop storePassword | gh secret set KEYSTORE_PASSWORD
  prop keyAlias | gh secret set KEY_ALIAS
  prop keyPassword | gh secret set KEY_PASSWORD
  echo "GitHub-Secrets gesetzt: KEYSTORE_BASE64, KEYSTORE_PASSWORD, KEY_ALIAS, KEY_PASSWORD"
fi

echo
echo "Fingerabdruck des Zertifikats:"
keytool -list -v -keystore "$(prop storeFile)" -storepass "$(prop storePassword)" -alias "$(prop keyAlias)" \
  | grep -E "SHA256:" | head -1
echo
echo "Jetzt sichern: $(prop storeFile) und $PROPS (enthält das Passwort)."
