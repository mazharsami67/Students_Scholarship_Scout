# Scholarship Scout | One-day MVP

Budget 9.5 hours. This plan supersedes the historical three-day estimate. Decisions D1–D12 are approved with the revised D5 in AGENTS.md.

| Phase | Deliverable and completion check | Budget | Status |
|---|---|---:|---|
| 1 | Initialize Git, scaffold Android/Web and Python, resolve packages, run Chrome and GET /health, check Android build | 1 h | Complete |
| 2 | Material 3 shell, Firebase email/password authentication, protected routes and persistent student profile | 1.5 h | Complete |
| 3 | Validate and seed 40–50 sourced scholarships. Verify catalog filters, weighted matching, coverage and three-state eligibility | 2.5 h | Complete; 45 live records seeded |
| 4 | Test four quick actions, bounded Gemini intent routing, personalized checklist and consent-based editable SOP | 1.5 h | Complete; live tools and Gemini verified |
| 5 | Persist tracker updates and verify approved reminders on Android and in-app reminders on Chrome | 1 h | Complete; live persistence and reminder checks |
| 6 | Verify ownership, authentication and complete student journey. Install demo APK and record setup and test evidence | 2 h | Complete; future scheduled dispatch not observed |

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

## Phase 6 verification

- The existing authorized Firebase CLI session seeded all 45 validated catalog records in the default Firestore database (previously empty). Verified catalog count was 45. No ownership rules were changed. Admin ADC was unavailable, so read-only API access now falls back to the verified student's Firebase ID token, using the existing Firestore rules. Firebase Admin still verifies token signatures and claims; the Admin seed script remains available.
- Live authenticated FastAPI requests verified health, missing/invalid token rejection, 45 catalog results, search/filter, scholarship detail, and 45 ranked matches with assessable evidence. A synthetic Firebase profile was created and updated. Live quick search, eligibility, checklist and Gemini SOP generation succeeded; SOP generation without consent was denied. A routing response added an unrequested SOP step and the server rejected it. The corrected prompt then passed a live two-tool Gemini check using synthetic input; no real student data was sent to Gemini.
- A separate live ownership check confirmed owner application read/write, cross-user read/write denial, anonymous catalog-read denial and client catalog-write denial. Temporary accounts, profiles and applications from the integration checks were cleaned up.
- Flutter web release compiled successfully and ran in Chrome at port 7358 (port 7357 could not bind). The login button and persisted profile reached home. Live Chrome UI saved an application, approved a future reminder, displayed a due alert after reopening with a simulated local due instant, and cancelled it. The published deadline was unchanged. Temporary browser data and synthetic Firebase records were cleaned up.
- The Infinix X6836 (Android 13) installed and ran the debug APK. USB reverse tcp:8000 was restored after reconnection; a direct phone request to /health returned HTTP 200. The existing authenticated student session was preserved. Live Android catalog access returned 45 records, the UI filtered to one Chinese Government Scholarship Type A record, opened the official confirmed deadline and saved a temporary owned application. Initial match/catalog loading was slow following USB reconnection; successful authenticated HTTP 200 responses and the displayed catalog confirmed backend connectivity.
- On the phone, the approved seven-day reminder for 2026-12-29 09:00 Asia/Karachi appeared as scheduled and the Android OS registered an RTC_WAKEUP alarm for the plugin receiver. Cancellation removed the pending alarm and the OS recorded alarm_cancelled. The temporary application was removed. An immediate, clearly labeled diagnostic notification was posted through the app's existing plugin and scholarship-deadline channel, observed in the Android notification service, and cancelled. The actual scheduled future deadline dispatch could not be observed at the current date; no deadline or device clock was changed.
- Backend tests passed (18 tests). Flutter analysis and 10 Flutter tests passed before the physical removal check. The physical removal exposed a navigation race when the deleted Firestore document disposed its editor; the fix retains the router for successful navigation to Tracker. Reverification after the navigation fix passed Flutter analysis with zero issues and all 10 Flutter tests. The final incremental APK build and device installation are recorded below.
- The final incremental Android debug APK built successfully in 96.7 seconds and was installed and launched again on the Infinix with USB reverse confirmed. Artifact: mobile/build/app/outputs/flutter-apk/app-debug.apk (206,404,325 bytes). The final build includes the removal navigation fix. The Chrome reminder check was performed before that unrelated navigation fix.
- Physical startup exposed repeated ADC discovery taking approximately 12 seconds per read in the absence of credentials. Since matching loads both profile and catalog, this could exceed the app's request timeout. ADC availability is now checked and cached once at backend startup; the verified-student fallback continues to evaluate Firestore rules. All 18 backend tests passed again, including the single-discovery regression check. This backend-only fix required no APK rebuild.
- After restarting the backend with the one-time ADC check, the final installed APK reopened the physical phone's existing authenticated dashboard and rendered personalized scholarship cards with scores, earned/assessable points, evidence coverage and eligibility. The temporary application had been removed (0 total). A new password sign-in was performed in Chrome; the phone's existing authenticated session was intentionally preserved.
