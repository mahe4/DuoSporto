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

## Release erstellen

Von jedem Rechner mit Zugriff auf das Repo:

```bash
git tag v1.2.0
git push origin v1.2.0
```

Oder ganz ohne Git/Flutter im Browser: **Actions → Release → Run workflow**,
Version eingeben (z.B. `1.2.0`).

Der Workflow prüft (`analyze`, Tests), baut die APK, signiert sie und hängt
`DuoSporto-v1.2.0.apk` samt SHA-256-Prüfsumme an das Release.

Die Versionsnummer muss steigen: Aus `1.2.3` wird der Android-`versionCode`
`10203`.

## Lokal signiert bauen

Mit vorhandener `android/key.properties`:

```bash
flutter build apk --release
```

Ohne `key.properties` wird lokal mit dem Debug-Schlüssel signiert (nur zum
Testen; in der CI bricht der Build dann ab).
