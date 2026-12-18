# Releases

Releases werden in GitHub Actions gebaut und immer mit demselben Schlüssel
signiert. So lässt sich jede neue Version über die installierte App
installieren – egal, von welchem PC das Release angestoßen wurde.

## Einmalig: Signierschlüssel anlegen

```bash
scripts/create_signing_key.sh --github
```

- legt `~/.duosporto/upload-keystore.jks` und `android/key.properties` an
  (beides **nicht** im Repo),
- lädt Schlüssel und Passwort als GitHub-Secrets hoch
  (`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`).

**Schlüsseldatei und `key.properties` sicher aufbewahren** (z.B. im
Passwortmanager). Geht der Schlüssel verloren, können keine Updates mehr
über die installierte App gespielt werden – nur Deinstallieren hilft, und
die Trainingsdaten sind dann weg.

## Einmalig: Schlüssel für die F-Droid-Paketquelle

```bash
scripts/create_fdroid_repo_key.sh
```

Legt `~/.duosporto/fdroid-repo.jks` an (signiert den F-Droid-Katalog, nicht
die APK) und lädt ihn als Secrets `FDROID_KEYSTORE_BASE64` und
`FDROID_KEYSTORE_PASSWORD` hoch. Ebenfalls sichern – ein neuer Schlüssel
bedeutet, dass die Quelle in F-Droid neu hinzugefügt werden muss.

## Release erstellen

Von jedem Rechner mit Zugriff auf das Repo:

```bash
git tag v1.2.0
git push origin v1.2.0
```

Oder ganz ohne Git/Flutter im Browser: **Actions → Release → Run workflow**,
Version eingeben (z.B. `1.2.0`).

Der Workflow prüft (`analyze`, Tests), baut je eine signierte APK pro
Prozessortyp (`arm64-v8a`, `armeabi-v7a`, `x86_64`), hängt sie samt
`SHA256SUMS` an das Release und aktualisiert danach die F-Droid-Paketquelle
auf GitHub Pages: <https://mahe4.github.io/DuoSporto/>.

Die Paketquelle enthält immer nur die neueste Version.

Die Versionsnummer muss steigen: Aus `1.2.3` wird der Android-`versionCode`
`10203`; Flutter addiert je Prozessortyp noch 1000, 2000 bzw. 4000.

## Lokal signiert bauen

Mit vorhandener `android/key.properties`:

```bash
flutter build apk --release
```

Ohne `key.properties` wird lokal mit dem Debug-Schlüssel signiert (nur zum
Testen; in der CI bricht der Build dann ab).
