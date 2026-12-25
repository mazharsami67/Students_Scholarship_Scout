# Scholarship Scout | One-day MVP

Budget 9.5 hours. This plan supersedes the historical three-day estimate. Decisions D1–D12 are approved with the revised D5 in AGENTS.md.

| Phase | Deliverable and completion check | Budget | Status |
|---|---|---:|---|
| 1 | Initialize Git, scaffold Android/Web and Python, resolve packages, run Chrome and GET /health, check Android build | 1 h | Complete |
| 2 | Material 3 shell, Firebase email/password authentication, protected routes and persistent student profile | 1.5 h | Complete |
| 3 | Validate and seed 40–50 sourced scholarships. Verify catalog filters, weighted matching, coverage and three-state eligibility | 2.5 h | Implemented; live Firebase seed pending credentials |
| 4 | Test four quick actions, bounded Gemini intent routing, personalized checklist and consent-based editable SOP | 1.5 h | Implemented; live Firebase integration pending |
| 5 | Persist tracker updates and verify approved reminders on Android and in-app reminders on Chrome | 1 h | Implemented; physical device verification in Phase 6 |
| 6 | Verify ownership, authentication and complete student journey. Install demo APK and record setup and test evidence | 2 h | Pending |

Reuse nine screens for authentication, profile, home, explorer/matches, scholarship detail, helper/checklist, SOP editor, tracker and application detail. Keep backend logic in small modules with simple functions.

## Phase 1 verification

- Flutter launched the scaffold on Chrome (port 7357, exit 0). Flutter reported a Chromium cleanup warning on exit.
- Uvicorn served GET /health over loopback with HTTP 200 and {"status":"ok"}. The Windows Python 3.11 environment passed pip check.
- The Android debug APK built with compile SDK 37, core library desugaring and Kotlin incremental compilation disabled for the cross-drive project/cache setup. Artifact: mobile/build/app/outputs/flutter-apk/app-debug.apk. Device installation is scheduled for Phase 6.
- FlutterFire CLI 1.5.0 and the Firebase packages are installed. Live Firebase configuration and authentication verification belong to Phase 2.

## Phase 2 verification

- Registered Web and Android on `scholarship-scout-mazhar`, generated the client configuration, and deployed ownership rules to the existing default Firestore database.
- Dart formatting completed, Flutter analysis reported zero issues, and all three Flutter tests passed. Coverage includes route guards, auth form validation and visibility, and switching a populated profile into edit mode at 360 px.
- Chrome release mode ran on port 7357 after a Windows Dart compiler crash in debug mode. Live browser SDK checks verified registration, profile creation and update, persistence of sign-in and profile data across reload, logout and subsequent password login. The running Flutter app routed to login, profile setup and home as the account state changed. The browser probe used SDK calls for data entry.
- Live Firestore checks confirmed denials for anonymous and cross-user profile reads, a cross-user application read, and a client catalog write. An authenticated missing catalog document returned a normal missing-document response.
- Physical Android testing remains scheduled for Phase 6. Explore, AI Helper and Tracker display their pending module states.

## Phase 3 verification

- Curated 45 distinct catalog records with official source URLs and explicit unknowns. The seed validator passed; current-cycle requirements remain partially verified. Application Default Credentials were unavailable, so Firestore seeding and live endpoint verification are pending.
- Added authenticated catalog, detail and match endpoints, weighted matching with coverage and three-state eligibility, Explore filters, and dashboard recommendations.
- Six backend tests passed, covering matching, comparable grades, unknowns, mandatory failures, catalog search, missing authentication and verified-UID profile lookup. Authentication and Firestore ownership lookup were tested using mocks, without live Firebase.
- Flutter analysis completed with zero issues after correcting two lints. Live Chrome and Android verification remain dependent on the seeded Firebase catalog and authenticated backend.

## Phase 4 verification

- Implemented four registered tools, strict server-side arguments, approved student context, and Gemini natural-language routing with at most three validated steps and one SOP generation. Failed steps preserve completed results.
- Apply Helper supports quick actions, structured results, tool summaries, editable SOP drafts with explicit saving, saved-draft opening and per-student checklist progress using the existing application schema.
- 17 backend tests passed (including 11 agent tests). Flutter analysis passed with zero issues. Firebase ownership and tool routing are covered by mocked local tests; Firebase Admin credentials and a seeded catalog are still required for live end-to-end verification.
- Live Gemini Flash-Lite verified synthetic single-tool routing, a two-tool eligibility/checklist sequence and SOP generation. The initial Flash model returned a generation timeout despite successful model metadata lookup; Flash-Lite is now the configurable default. The key is stored in the ignored backend environment file, and no real student data was sent during tests.

## Phase 5 verification

- Saved scholarships, status, notes, completed document IDs and explicitly saved SOP drafts use the existing per-user Firestore application schema. Dashboard counts and upcoming deadlines derive from the authenticated student's application stream and catalog. Security rules remain unchanged.
- Android reminders require student approval and notification permission, use approximate scheduling and cancel on removal, status completion, sign-out or cancellation. Chrome uses device-local in-app reminders. Source-backed future deadlines are rechecked before scheduling; date-only deadlines require an independent approved reminder time.
- A live Firebase client REST check created a temporary synthetic account and application, updated status, notes, checklist IDs and SOP, verified read/list/delete, and deleted the temporary account. This verified Firestore persistence without a seeded scholarship catalog or Admin credentials.
- All 10 Flutter tests passed, including seven Phase 5 checks for deadline parsing, timezone and date-only handling, upcoming results, per-user reminder storage, mocked Android permission grant/denial and cancellation, and mobile dashboard due-alert display. Flutter analysis reported zero issues. Android notification delivery and live Chrome reminder display remain scheduled for Phase 6; no Android build or installation was performed.
