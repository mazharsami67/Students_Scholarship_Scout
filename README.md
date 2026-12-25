# Scholarship Scout

A Flutter Web and Android student app with a local FastAPI backend. Firebase supplies authentication and Firestore. Python handles matching and agent tools. Gemini handles intent recognition and SOP drafting. See PLAN.md for progress and AGENTS.md for development constraints.

## Run locally in Windows PowerShell

From the repository root, initialize or restore the backend and start it.

```powershell
py -3.11 -m venv backend/.venv
backend/.venv/Scripts/python.exe -m pip install -r backend/requirements.lock.txt
backend/.venv/Scripts/python.exe -m uvicorn app.main:app --app-dir backend --host 127.0.0.1 --port 8000
```

In another terminal, run `Invoke-RestMethod http://127.0.0.1:8000/health`. Expect a status value of `ok`. The public health endpoint needs no Firebase or Gemini credentials.

```powershell
Set-Location mobile
flutter pub get
flutter run -d chrome --web-port=7357
flutter build apk --debug
```

## Firebase configuration

Web and Android use the generated client configuration for `scholarship-scout-mazhar`. Email/password sign-in is enabled and the default Firestore database stores each profile at `users/{uid}`. The Flutter app uses the Firebase client SDK session on both platforms.

To regenerate the client configuration from `mobile/`, run `dart pub global run flutterfire_cli:flutterfire configure --project=scholarship-scout-mazhar --platforms=android,web --android-package-name=com.mazharsami.scholarshipscout`. To deploy rule changes from the repository root, run `firebase deploy --only firestore:rules --project scholarship-scout-mazhar`.

Backend-only credentials use the environment variables in `backend/.env.example`. Keep the Admin JSON outside the repository.

For a USB demo, connect the authorized phone and run `adb reverse tcp:8000 tcp:8000`. Use the device loopback endpoint with a narrowly scoped debug network policy if needed.

## Scholarship catalog

Run `backend/.venv/Scripts/python.exe backend/seed.py` to validate the catalog. Set `GOOGLE_APPLICATION_CREDENTIALS` to the Admin credential file and run `backend/.venv/Scripts/python.exe backend/seed.py --apply` to seed and verify Firestore. The authenticated API uses the same credentials. Flutter defaults to the local backend at port 8000; use USB ADB reverse for the Android debug demo.

## Apply Helper

The backend loads `backend/.env` for `GEMINI_API_KEY` and optional `GEMINI_MODEL`. Keep this file private and outside Git. The three local tools work without Gemini; natural-language routing and SOP drafting require the server-side key and student consent.

## Tracker and reminders

Save a scholarship from its detail screen and manage status, notes, documents and drafts in Tracker. Reminders require a verified future deadline and student approval. Android uses approximate local notifications after permission; Chrome displays in-app reminders while open or reopened. Reminder preferences are local to the device and student, and signing out cancels that student's schedules.
