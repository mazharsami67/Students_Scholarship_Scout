# Scholarship Scout

Scholarship Scout is the four-module semester MVP for Pakistani students exploring international bachelor's, master's and PhD scholarships. The Flutter app supports Chrome and Android, with a local Python FastAPI backend, Firebase email/password authentication and Firestore.

## Architecture

| Layer | Responsibility |
|---|---|
| Flutter, Riverpod, go_router | Authenticated student profile, dashboard, explorer, Apply Helper and tracker |
| Firebase Authentication | Email/password sessions and Firebase ID tokens |
| Cloud Firestore | Catalog, student profiles and owned application records |
| FastAPI | Authenticated catalog/search, weighted matching, eligibility and registered agent tools |
| Gemini | Bounded natural-language routing and consent-based SOP drafts |
| Device-local reminders | Approximate Android notifications and Chrome in-app alerts |

The catalog contains 45 curated records with official sources and explicit unknowns. Firestore paths are `scholarships/{sid}`, `users/{uid}` and `users/{uid}/applications/{sid}`. The backend verifies Firebase ID tokens against Google's signing certificates and derives the UID from the token. With Admin ADC configured, it reads Firestore through the Admin SDK. Without ADC, its read-only fallback forwards the verified student's token to Firestore, so the existing ownership rules still apply. Firestore rules restrict student application/profile access to their own UID and deny client catalog writes. Gemini credentials never enter the Flutter app.

## Windows setup

From the repository root, restore the existing Python 3.11 environment if needed.

```powershell
py -3.11 -m venv backend/.venv
backend/.venv/Scripts/python.exe -m pip install -r backend/requirements.lock.txt
```

Create `backend/.env` using `backend/.env.example` as a template. Set `GEMINI_API_KEY` to your server-side key and optionally `GEMINI_MODEL` (default `gemini-3.5-flash-lite`). Keep the real file and any Admin credential JSON outside Git. The existing Firebase project is `scholarship-scout-mazhar`, with Web and Android client configuration already generated for `com.mazharsami.scholarshipscout`.

The 45-record catalog has been seeded in the existing default Firestore database. Validate the local catalog or reseed it using authorized Admin credentials when needed.

```powershell
backend/.venv/Scripts/python.exe backend/seed.py
$env:GOOGLE_APPLICATION_CREDENTIALS = 'C:\path\to\private-admin-credentials.json'
backend/.venv/Scripts/python.exe backend/seed.py --apply
```

Start the local API from the repository root. Keep the server running during the demo.

```powershell
backend/.venv/Scripts/python.exe -m uvicorn app.main:app --app-dir backend --host 127.0.0.1 --port 8000
```

In another terminal, `Invoke-RestMethod http://127.0.0.1:8000/health` should return `status: ok`. The backend checks for Admin credentials once during startup; allow a moment for this check to finish. Restart the backend after changing its credential configuration.

## Chrome demo

```powershell
Set-Location mobile
flutter pub get
flutter run -d chrome --web-port=7358
```

If the Flutter development server cannot bind its port, use the compiled web build instead. From `mobile/`, run `flutter build web --release --no-pub`. From the repository root, serve it at the verified local port.

```powershell
backend/.venv/Scripts/python.exe -m http.server 7358 --bind 127.0.0.1 --directory mobile/build/web
```

Open `http://127.0.0.1:7358/`. The API defaults to `http://127.0.0.1:8000` and permits loopback browser origins.

## Android USB demo

The final installable debug APK is `mobile/build/app/outputs/flutter-apk/app-debug.apk`. The development HTTP exception is limited to the debug build and the loopback host. No public backend hosting or broad cleartext permission is required.

Connect the phone with USB debugging enabled, unlock it and accept the computer authorization prompt. From the repository root, with FastAPI running, use the configured Android SDK (adjust its path if your installation differs).

```powershell
$adb = 'C:\Android\Sdk\platform-tools\adb.exe'
& $adb devices -l
& $adb reverse tcp:8000 tcp:8000
& $adb install -r 'mobile/build/app/outputs/flutter-apk/app-debug.apk'
& $adb shell am start -n com.mazharsami.scholarshipscout/.MainActivity
```

USB reverse forwarding must be restored after a USB reconnection. To rebuild the debug demo APK when source changes, run this from `mobile/`.

```powershell
flutter build apk --debug --no-pub --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

## API

All `/api/v1` requests require `Authorization: Bearer <Firebase ID token>`. Start the API and open `http://127.0.0.1:8000/docs` for the interactive FastAPI contract.

| Method | Path | Purpose |
|---|---|---|
| GET | `/health` | Local backend health |
| GET | `/api/v1/scholarships` | Search/filter by `q`, country, degree, field, funding and deadline status |
| GET | `/api/v1/scholarships/{id}` | Catalog details and official sources |
| GET | `/api/v1/matches` | Personalized ranked matches, earned/assessable score, coverage and eligibility |
| POST | `/api/v1/agent/run` | Registered tool or bounded natural-language sequence |

The four actions are `search_scholarships`, `check_eligibility`, `generate_checklist` and `draft_sop`. `natural_language` accepts a `message` and `consent_to_route: true`. A scholarship-specific tool requires `scholarship_id`. SOP generation requires `consent_to_generate: true`, and saving an edited SOP is a separate explicit student action. The router validates all actions and arguments, permits at most three steps and one SOP generation, and returns structured results and execution summaries.

## Student journey

1. Register or sign in, complete the student profile, and view recommended matches.
2. Explore scholarships, filter results, inspect eligibility/evidence and follow official provider URLs. Matching weights are degree 30, field 25, nationality 20, academics 15, destination 5 and funding 5.
3. Save a scholarship from its detail page. In Apply Helper, execute quick tools or approve natural-language routing, review the document checklist and approve a generated SOP. Edit and explicitly save the draft.
4. Open Tracker, edit status and notes, check completed documents, reopen the saved SOP and review dashboard counts.
5. For a saved or preparing application with a verified future deadline, approve a 1-, 3- or 7-day reminder and its local time. Android asks for notification permission when required; delivery is approximate. Chrome displays due reminders while the page is open or reopened. Cancel the reminder in application details. Removal, completion or sign-out cancels the associated schedule.

Unknown, closed and past deadlines are excluded from scheduling. Eligibility is a three-state assessment of known requirements, with unresolved or incomparable criteria marked for review. Apply through the provider's official website.

## Verification commands

```powershell
Set-Location backend
.venv/Scripts/python.exe -m pytest -q
Set-Location ../mobile
flutter analyze --no-pub
flutter test --no-pub
```

See [PLAN.md](PLAN.md) for actual live, mocked and device verification results and any remaining limitations. The original proposal and historical planning file remain in the repository.
