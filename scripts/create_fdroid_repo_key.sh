#!/usr/bin/env bash
# Erzeugt einmalig den Schlüssel, mit dem die F-Droid-Paketquelle (der Katalog)
# signiert wird, und lädt ihn als GitHub-Secrets hoch.
#
#   scripts/create_fdroid_repo_key.sh
#
# Der Schlüssel landet außerhalb des Repos (Standard: ~/.duosporto/).
# WICHTIG: sichern! Ohne ihn erkennt F-Droid die Quelle nach einem neuen
# Schlüssel nicht mehr als dieselbe und man muss sie neu hinzufügen.
set -euo pipefail

DIR="${DUOSPORTO_KEY_DIR:-$HOME/.duosporto}"
STORE="$DIR/fdroid-repo.jks"
PROPS="$DIR/fdroid-repo.properties"
ALIAS="fdroidrepo"

if [[ -e "$STORE" ]]; then
  echo "Es gibt bereits einen Schlüssel: $STORE (wird nicht überschrieben)."
  [[ -f "$PROPS" ]] || { echo "Passwortdatei $PROPS fehlt."; exit 1; }
  PASS="$(grep '^password=' "$PROPS" | cut -d= -f2-)"
else
  command -v keytool >/dev/null || { echo "keytool nicht gefunden (Java/JDK installieren)."; exit 1; }
  mkdir -p "$DIR"
  chmod 700 "$DIR"
  PASS="$(openssl rand -base64 30 | tr -d '/+=' | cut -c1-32)"
  keytool -genkeypair -v \
    -keystore "$STORE" -storetype PKCS12 \
    -alias "$ALIAS" -keyalg RSA -keysize 4096 -validity 10000 \
    -storepass "$PASS" -keypass "$PASS" \
    -dname "CN=DuoSporto F-Droid Repo" >/dev/null
  chmod 600 "$STORE"
  (umask 177; printf 'storeFile=%s\nalias=%s\npassword=%s\n' "$STORE" "$ALIAS" "$PASS" > "$PROPS")
  echo "Schlüssel erstellt: $STORE"
fi

command -v gh >/dev/null || { echo "gh (GitHub CLI) nicht gefunden."; exit 1; }
base64 -w0 "$STORE" | gh secret set FDROID_KEYSTORE_BASE64
printf '%s' "$PASS" | gh secret set FDROID_KEYSTORE_PASSWORD
echo "GitHub-Secrets gesetzt: FDROID_KEYSTORE_BASE64, FDROID_KEYSTORE_PASSWORD"

FP="$(keytool -list -v -keystore "$STORE" -storepass "$PASS" -alias "$ALIAS" \
  | grep -m1 'SHA256:' | sed 's/.*SHA256: *//; s/://g')"
echo
echo "Fingerabdruck der Paketquelle: $FP"
echo "Adresse für F-Droid:"
echo "  https://mahe4.github.io/DuoSporto/fdroid/repo?fingerprint=$FP"
echo
echo "Jetzt sichern: $STORE und $PROPS (enthält das Passwort)."
