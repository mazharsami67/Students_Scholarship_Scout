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

## Firebase preparation

At Phase 2, use the dedicated Firebase project, register Web and Android with Android ID `com.mazharsami.scholarshipscout`, and run `dart pub global run flutterfire_cli:flutterfire configure --platforms=android,web` in mobile. Enable email/password and provision Firestore with owner-only student access before storing profiles. Supply backend credentials through process environment variables listed in backend/.env.example. Keep the Admin JSON outside the repository.

For a USB demo, connect the authorized phone and run `adb reverse tcp:8000 tcp:8000`. Use the device loopback endpoint with a narrowly scoped debug network policy if needed.
