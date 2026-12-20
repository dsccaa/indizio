# INDIZIO

INDIZIO hält Dinge rund um Immobilien aktuell: Hausaushänge, Schlüssel, Parkplätze,
Ansprechpartner und mehr. Jedes **Indizio** hat eine eindeutige ID und einen kurzen
Scan-Code, der als QR-Code aufgehängt wird. Wer ihn scannt, sieht sofort alle
Informationen.

## Rollen

| Rolle   | Darf |
|---------|------|
| Autor   | alles: Inhalte bearbeiten, Mitglieder mit jeder Rolle verwalten, löschen. Wer ein Indizio anlegt, wird automatisch Autor. Es bleibt immer mindestens ein Autor. |
| Manager | Inhalte bearbeiten, veröffentlichen, User hinzufügen und entfernen |
| User    | lesen, auch Indizios, die nur für Mitglieder sichtbar sind |
| Jeder (ohne Konto) | ein veröffentlichtes, öffentliches Indizio per Code/QR ansehen |

Globale Rollen `admin` und `owner` aus `public.user_roles` dürfen weiterhin alles.

## Aufbau

```
supabase/migrations/   Datenmodell + Row Level Security (Supabase/Postgres)
app/                   Flutter-App (Android, iOS, Web)
```

### Datenmodell (`supabase/migrations/20261220154948_indizio_core.sql`)

- `indizios`: `id` (uuid), `code` (8 Zeichen, eindeutig, unveränderlich), `type`,
  `title`, `summary`, `content` (Blöcke als JSON: Text, Kontakt, Link),
  optional `location_id` → bestehende `locations`, `visibility` (`public`/`members`),
  `is_published`.
- `indizio_members`: Rolle (`author`/`manager`/`user`) je Nutzer und Indizio.
- `get_indizio_by_code(code)`: Scan-Funktion, auch für nicht angemeldete Nutzer.
  Die Tabelle selbst ist für anonyme Nutzer gesperrt, damit niemand alle Indizios
  auflisten kann.
- `add_indizio_member(id, email, role)` und `list_indizio_members(id)` für die
  Mitgliederverwaltung per E-Mail.

Die bestehenden Tabellen des früheren Prototyps (`locations`, `signage_items`,
`signs`, `profiles`, `user_roles`) bleiben unverändert.

**Stand:** Alle drei Migrationen sind auf dem Supabase-Projekt angewendet (20.12.2026). Neue Migrationen:

```bash
supabase link --project-ref hxuawajebapduxwmgbjh
supabase db push
```

### Flutter-App (`app/`)

Bildschirme:

- `/` Start: QR-Code scannen oder Code eingeben
- `/scan` Kamera-Scanner
- `/i/<CODE>` Scan-Ansicht (öffentlich)
- `/login` Anmelden / Registrieren (E-Mail + Passwort)
- `/my` Meine Indizios
- `/new`, `/edit/<id>` Bearbeitung mit QR-Code, Inhaltsblöcken, Sichtbarkeit und Mitgliedern

Starten:

```bash
cd app
flutter pub get
flutter run                     # Gerät/Emulator
flutter run -d chrome           # Web
```

Konfiguration per `--dart-define` (Standard: das INDIZIO-Supabase-Projekt):

| Variable | Zweck |
|----------|-------|
| `SUPABASE_URL` | Supabase-Projekt-URL |
| `SUPABASE_ANON_KEY` | Publishable Key (öffentlich, Zugriff regelt RLS) |
| `PUBLIC_BASE_URL` | Wenn gesetzt, enthält der QR-Code `<URL>/i/<CODE>`, sodass jede Handy-Kamera die Web-Version öffnet. Sonst `INDIZIO:<CODE>` (nur mit der App lesbar). |

Tests: `flutter test`, Analyse: `flutter analyze`.
