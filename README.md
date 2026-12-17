# SMROD / VSCU-100

AI-powered vehicle security. A VSCU-100 unit in the car reports telemetry to a
Django backend. Owners use the Flutter app and SMROD staff use the admin console.
**Django is the only backend.** It handles auth (JWT), data, commands, geofences
and the AI engine. There is no Supabase.

| Directory | What it is | Typical host |
|---|---|---|
| `backend1/` | Django 5 + DRF REST API, JWT auth, AI engine, Celery | Render |
| `frontend1/` | Admin console – React 19, Vite, Tailwind v4, **shadcn/ui** | Vercel |
| `mobile_v2/` | Owner app – Flutter, talks to the Django API | Android / iOS / Web |
| `mobile/` | Legacy Flutter app (still on Supabase, not maintained) | – |

```
phone app (mobile_v2) ─┐                      ┌─ VSCU-100 device (X-Device-Key)
                       ├─ /api/v1 ─ Django ───┤
admin (frontend1) ─────┘      JWT             └─ PostgreSQL · Redis/Celery · AI
```

---

## Quick start (local, no Docker)

```bash
cd backend1
python -m venv .venv && source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env                                # SQLite is used when DATABASE_URL is unset
python manage.py migrate
python manage.py ensure_admin       # staff login (ADMIN_EMAIL / ADMIN_PASSWORD)
python manage.py seed_smrod         # demo owner, vehicle, devices, geofence
DEBUG=True python manage.py runserver 0.0.0.0:8000
```

In a second terminal, start a fake VSCU-100 that drives a loop, sends telemetry and
executes commands from the app and the console:

```bash
python manage.py simulate_device --interval 3
```

Seeded demo owner: `tewodros@smrod.app` / `Smrod2026!` (or phone `0911 234 567`),
vehicle `AA 3-B45821`, device `VSCU-100-0001`. Unpaired devices
`VSCU-100-0002` … `0006` can be paired from the app.

Tests: `python manage.py test apps.api`

### With Docker

```bash
cp .env.example .env
docker compose up --build                 # Postgres, Redis, Django, Celery
docker compose --profile demo up          # …plus the device simulator
```

---

## backend1 – Django API

Base URL: `/api/v1`

| Area | Endpoints | Who |
|---|---|---|
| Auth | `auth/register/`, `auth/login/` (email **or phone**), `auth/refresh/`, `auth/logout/`, `auth/me/`, `auth/change-password/`, `auth/password-reset/`, `auth/password-reset/confirm/` | everyone |
| Owner | `me/live/` (one poll for the app), `me/vehicle/`, `me/vehicle/pair/`, `me/devices/lookup/`, `me/events/`, `me/commands/`, `me/geofences/`, `me/risk/`, `me/sos/`, `me/start-auth/pending|…/approve|…/deny` | signed-in owner, scoped to their vehicle |
| Admin | `admin/dashboard/`, `admin/vehicles/`, `admin/devices/`, `admin/incidents/`, `admin/commands/`, `admin/geofences/`, `admin/users/`, `admin/audit/` | staff roles (writes need operations+) |
| AI | `ai/…` risk scores, predictions, incident analysis | staff |
| Device | `device/telemetry/`, `device/events/`, `device/commands/`, `device/commands/<id>/ack/`, `device/start-auth/` (+ poll by id) | VSCU-100, `X-Device-Key` header |

Roles: `owner`, `viewer`, `support`, `operations`, `admin`, `super_admin`.

Commands: `lock_doors`, `unlock_doors`, `start_engine`, `trigger_alarm` (horn &
lights), `immobilize`, `mobilize`, `diagnostics_ping`, `reboot_device` (staff only).
They go `queued → dispatched → executed | failed`. Immobilize is refused above
5 km/h. Start engine is refused while the immobilizer is engaged.

### Remote biometric start authorization

When someone turns the key, the VSCU reports the key-holder / fob ID to
`POST /device/start-auth/`. Unrecognized keys are denied and logged as
`unauthorized_start`. Authorized keys open a pending challenge that the owner
app surfaces from `me/live/` (`start_auth_pending`). The owner approves with
device biometrics (`local_auth`) or denies; approve re-checks key + expiry and
queues `start_engine` (same immobilizer rules). Deny / fail logs
`biometric_start_denied`. The device polls `GET /device/start-auth/<id>/`.
Requests expire after `BIOMETRIC_START_TTL_SECONDS` (default 90). Seeded demo
keys: `KEY-FOB-0001` and the owner email. Simulator:
`python manage.py simulate_device --key-start`.

Telemetry fields: location, speed, heading, battery voltage, fuel, odometer,
cabin and engine temperature, lowest tyre pressure, engine running, plus device
health (LTE RSSI, GNSS, firmware…). Leaving a geofence or a low battery raises
an incident automatically.

### AI incident analysis

"Analyze with AI" in the app and the admin console sends the incident to the
backend. The backend adds what it knows: the incident, the vehicle's current
speed, engine, immobilizer and battery, and how often this has happened in the
last 7 days.

- With `GEMINI_API_KEY` set, **Gemini** (`gemini-2.5-flash` by default; the model
  can be changed in AI provider settings) writes the summary, likely cause and
  next steps.
- Without a key, or if the call fails, the analysis is built by rules from the
  same facts. It is labelled "SMROD rule-based analysis" in the app, so it is
  never presented as model output.
- The risk score, theft and crash checks are deterministic rules.
- OpenAI and Anthropic appear in the provider settings but are not connected yet.

### Deploy on Render

`render.yaml` sets this up. The steps are:

1. Create a Web Service from this repo with root directory `backend1`.
2. Use build `./build.sh` and start `gunicorn config.wsgi:application --bind 0.0.0.0:$PORT`.
3. Attach Render PostgreSQL (`DATABASE_URL`).
4. Set `SECRET_KEY`, `DEBUG=False`, `CORS_ALLOWED_ORIGINS`, `ADMIN_EMAIL`,
   `ADMIN_PASSWORD`, `PASSWORD_RESET_URL`, and optionally `GEMINI_API_KEY` and
   the `EMAIL_*` settings.
5. Run `python manage.py ensure_admin` once from the Render shell.

---

## frontend1 – Admin console (shadcn/ui)

```bash
cd frontend1
npm install
cp .env.example .env        # VITE_API_BASE_URL=http://localhost:8000/api/v1
npm run dev                 # http://localhost:5173
```

Pages: Dashboard (fleet map, trends), Vehicles, Devices (provisioning and key
rotation), Incidents, Commands, Geofences, AI, Users and roles, Audit log, and
password reset. The UI is built from shadcn/ui components in `src/components/ui`,
with React Query for data and light/dark themes.

**Vercel:** the root `vercel.json` builds `frontend1`. Set `VITE_API_BASE_URL` to
your Render URL, e.g. `https://smrod-backend.onrender.com/api/v1`.

---

## mobile_v2 – Owner app (Flutter)

```bash
cd mobile_v2
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1   # Android emulator
```

| Define | Default | Meaning |
|---|---|---|
| `API_BASE_URL` | `http://localhost:8000/api/v1` | Django API |
| `POLL_SECONDS` | `5` | how often `me/live/` is polled |

Screens:
- Brand / welcome page
- Onboarding
- Login (email or phone), Sign up
- Device pairing
- Home
- Track (map)
- Security center and alerts
- Remote control: lock, unlock, start engine, locate, plus immobilize and more
- Vehicle health with a diagnostics report
- AI insights
- Geofences
- Command history
- Profile and settings

Tokens are kept in secure storage and refreshed automatically. "Explore demo"
runs the app offline with sample data.

Release APK: `flutter build apk --release --dart-define=API_BASE_URL=https://<your-api>/api/v1`

---

## Environment overview

| Variable | Used by |
|---|---|
| `SECRET_KEY`, `DEBUG`, `ALLOWED_HOSTS`, `CORS_ALLOWED_ORIGINS` | backend1 |
| `DATABASE_URL` (or `DB_*`) | backend1 |
| `ADMIN_EMAIL`, `ADMIN_PASSWORD` | backend1 `ensure_admin` |
| `JWT_ACCESS_MINUTES`, `JWT_REFRESH_DAYS` | backend1 |
| `PASSWORD_RESET_URL`, `EMAIL_*` | backend1 password reset emails |
| `GEMINI_API_KEY`, `OPENAI_API_KEY` | backend1 AI engine (optional) |
| `VITE_API_BASE_URL` | frontend1 |
| `API_BASE_URL`, `POLL_SECONDS` (dart-define) | mobile_v2 |

See `.env.example`, `backend1/.env.example` and `frontend1/.env.example`.
