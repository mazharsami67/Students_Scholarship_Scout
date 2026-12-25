> Historical three-day proposal. The approved one-day scope, six phases and current status are in [PLAN.md](../PLAN.md) and [AGENTS.md](../AGENTS.md).

# Scholarship Scout — Three-day MVP implementation plan

**Course** | Software Construction and Development  
**Status** | Proposed for approval, implementation pending  
**Platforms** | Chrome for primary development and testing, Android for the final APK  
**Estimated effort** | 28 hours 45 minutes across three days  
**Deliverables** | Installable Android APK, source repository, curated catalog, setup guide, test evidence and demo instructions

The goal is to demonstrate one complete student journey. A student creates a profile, discovers scholarships, understands their eligibility, prepares documents and an SOP, then tracks an application and approves a deadline reminder. Students apply through official program websites.

[Workspace](#1-workspace-assessment) · [Architecture](#3-system-architecture) · [Schema](#6-firestore-database-schema) · [API](#10-fastapi-contracts) · [Milestones](#16-three-day-implementation-roadmap) · [Acceptance](#20-final-acceptance-criteria) · [Decisions](#21-decisions-requiring-approval)

## 1. Workspace assessment

The planning inspection covered `H:\Semester 6th\SCD\SCD_Final` and the original proposal, `SCD_FINAL_IDEA_SP24-BSE-023.docx`. The proposal specifies a local FastAPI demo, a curated JSON dataset seeded into Firestore and the four functional modules below.

| Component | Observation at planning time |
|---|---|
| Flutter | 3.47.3, stable, from local SDK metadata |
| Dart | 3.13.3 |
| Windows Python | 3.11.3 through `py -3.11` |
| Git | 2.45.2, repository not yet initialized |
| Google Chrome | Installation located |
| Android SDK | Located at `C:\Android\Sdk` |
| Android ADB | Executable located under `platform-tools` |
| Firebase CLI | Executable located |
| FlutterFire CLI | Not detected in PATH |
| Firebase project and Gemini API access | Unverified |
| Android build and device readiness | Unverified |
| Application source | No Flutter or backend scaffold at inspection |

```text
SCD_Final/
├── .github/
│   └── modernize/
│       └── .runtime/
│           └── agent-hooks/
└── SCD_FINAL_IDEA_SP24-BSE-023.docx
```

Preserve the proposal and existing development tooling locally. Exclude generated runtime artifacts from Git. This inventory predates creation of this planning document. No application tests or live service checks were performed during planning.

## 2. MVP scope and priorities

All four modules are required for the demonstration.

| Module | Required capabilities |
|---|---|
| Authentication and profile | Registration, sign-in, sign-out, persistent session, academic profile and preferences |
| Catalog and matching | 40–50 curated scholarships, search, filtering, ranking, personalized explanations and official links |
| AI Apply Helper | Search, rule-based eligibility, personalized document checklists and Gemini-powered editable SOP drafts |
| Tracking and reminders | Saved scholarships, application progress, notes and student-approved local reminders |

All screens need responsive layouts, loading states, empty states and safe error recovery. The release includes setup instructions and testing evidence.

**Excluded scope** includes live scraping, semantic search, automatic application submission, referee tracking, automatic emails, remote push notifications, payments and complex administration dashboards.

## 3. System architecture

```text
Flutter client · Material 3 · Riverpod · go_router
├── Firebase Authentication
│   └── Identity, sessions and ID tokens
├── Cloud Firestore through client SDK and ownership rules
│   ├── Student profiles
│   ├── Read-only catalog access
│   └── Student applications
├── Device-local reminder service
└── FastAPI over authenticated HTTPS
    ├── Firebase Admin token verification
    ├── Firestore reads scoped to the verified user and catalog
    ├── Matching service
    └── Custom Python agent router
        ├── Scholarship search and ranking
        ├── Eligibility checks
        ├── Document checklist generation
        └── SOP drafting → Gemini API

Curated JSON → Python validator → Maintainer seed script → Firestore
```

| Responsibility | Implementation |
|---|---|
| Views and responsive layout | Flutter Material 3 |
| State and asynchronous operations | Riverpod |
| Navigation and session redirects | go_router |
| Identity | Firebase Authentication |
| Profile and application CRUD | Flutter Firestore SDK |
| Catalog storage | Cloud Firestore |
| Filtering, ranking and eligibility | Shared Python services |
| Agent orchestration | Explicit Python tool registry and router |
| SOP drafting | Gemini through FastAPI |
| Protected API identity | Firebase Admin SDK |
| Local reminders | Device-specific Flutter services |

Use one repository, one database and one modular backend. Flutter handles straightforward student-owned data operations. Python owns decision logic so the catalog, match results and agent share the same rules. Avoid microservices, orchestration frameworks, vector databases and extra deployment infrastructure.

## 4. Proposed repository structure

```text
SCD_Final/
├── mobile/
│   ├── android/
│   ├── web/
│   ├── assets/
│   │   ├── images/
│   │   └── icons/
│   ├── lib/
│   │   ├── main.dart
│   │   ├── app.dart
│   │   ├── firebase_options.dart
│   │   ├── core/
│   │   │   ├── config/
│   │   │   ├── constants/
│   │   │   ├── routing/
│   │   │   ├── theme/
│   │   │   ├── network/
│   │   │   ├── errors/
│   │   │   └── utils/
│   │   ├── shared/
│   │   │   ├── models/
│   │   │   └── widgets/
│   │   └── features/
│   │       ├── auth/
│   │       ├── profile/
│   │       ├── home/
│   │       ├── scholarships/
│   │       ├── apply_helper/
│   │       ├── applications/
│   │       └── reminders/
│   ├── test/
│   ├── integration_test/
│   └── pubspec.yaml
├── backend/
│   ├── app/
│   │   ├── main.py
│   │   ├── config.py
│   │   ├── dependencies.py
│   │   ├── api/
│   │   │   ├── health.py
│   │   │   ├── scholarships.py
│   │   │   └── agent.py
│   │   ├── models/
│   │   │   ├── student.py
│   │   │   ├── scholarship.py
│   │   │   └── agent.py
│   │   ├── services/
│   │   │   ├── firebase_service.py
│   │   │   ├── matching_service.py
│   │   │   └── gemini_service.py
│   │   └── agent/
│   │       ├── router.py
│   │       └── tools/
│   │           ├── search.py
│   │           ├── eligibility.py
│   │           ├── checklist.py
│   │           └── sop.py
│   ├── scripts/
│   │   ├── validate_catalog.py
│   │   └── seed_firestore.py
│   ├── tests/
│   ├── .env.example
│   ├── requirements.txt
│   └── requirements-dev.txt
├── data/
│   ├── scholarships.json
│   └── README.md
├── docs/
│   ├── implementation-plan.md
│   ├── architecture.md
│   ├── database-schema.md
│   ├── api-contract.md
│   ├── setup.md
│   ├── testing.md
│   ├── data-sources.md
│   └── demo-guide.md
├── firestore.rules
├── firestore.indexes.json
├── firebase.json
├── .gitignore
├── README.md
└── SCD_FINAL_IDEA_SP24-BSE-023.docx
```

Organize substantial Flutter features by responsibility. Smaller features may omit unused layers.

```text
scholarships/
├── data/
│   └── scholarship_repository.dart
├── providers/
│   └── scholarship_providers.dart
└── presentation/
    ├── screens/
    └── widgets/
```

## 5. Dependencies

Resolve compatible versions against the installed SDKs during setup and record the resolved versions for reproducible builds.

### Flutter and Dart

| Package | Purpose |
|---|---|
| `flutter_riverpod` | State management |
| `go_router` | Navigation and authentication redirects |
| `firebase_core` | Firebase initialization |
| `firebase_auth` | Authentication and session management |
| `cloud_firestore` | Profiles, catalog reads and applications |
| `http` | FastAPI requests |
| `url_launcher` | Official scholarship links |
| `intl` | Date and number formatting |
| `flutter_local_notifications` | Android reminders |
| `timezone` | Timezone-aware scheduling |
| `flutter_timezone` | Device timezone detection |
| `shared_preferences` | Local reminder preferences |
| `flutter_test`, `integration_test`, `flutter_lints` | Development checks |

Use Material icons and built-in Flutter layout and animation capabilities.

### Python

| Package | Purpose |
|---|---|
| `fastapi` | REST endpoints |
| `uvicorn` | Development server |
| `pydantic` | Request, response and dataset validation |
| `pydantic-settings` | Environment configuration |
| `firebase-admin` | ID token verification and Firestore access |
| `google-genai` | [Gemini Python SDK](https://ai.google.dev/gemini-api/docs/libraries) |
| `pytest`, `httpx` | Unit and API tests |

**Windows Python requirement.** Initialize the backend virtual environment exclusively through `py -3.11`. Use `backend\.venv\Scripts\python.exe` for subsequent package installation, test and server commands. The default `python` command resolves to MSYS2 and must never initialize this backend.

## 6. Firestore database schema

```text
Firestore
├── users/{uid}
│   └── applications/{scholarshipId}
└── scholarships/{scholarshipId}
```

Use the scholarship ID as the application document ID to prevent duplicate tracking records for one student.

### 6.1 Student profile

**Document path** — `users/{uid}`

| Field | Type | Required |
|---|---|---|
| `fullName` | String | Yes |
| `nationality` | String | Yes |
| `countryOfResidence` | String | No |
| `currentEducationLevel` | String | Yes |
| `targetDegree` | String | Yes |
| `fieldOfStudy` | String | Yes |
| `cgpa` | Number or null | No |
| `cgpaScale` | Number or null | When CGPA is present |
| `preferredCountries` | String array | No |
| `fundingPreference` | String | No |
| `englishTest` | String or null | No |
| `englishScore` | Number or null | No |
| `achievements` | String | No |
| `careerGoals` | String | No |
| `profileCompleted` | Boolean | Yes |
| `createdAt`, `updatedAt` | Timestamps | Yes |

Firebase Authentication supplies the UID and email. Never store passwords in Firestore.

### 6.2 Scholarship catalog

**Document path** — `scholarships/{scholarshipId}`

| Field | Type | Description |
|---|---|---|
| `title` | String | Official program name |
| `provider` | String | Funding organization |
| `hostCountries` | Array | Destinations |
| `degreeLevels` | Array | Supported degree levels |
| `fieldsOfStudy` | Array | Supported disciplines |
| `fundingType` | String | Full, partial, other or unknown |
| `fundingDescription` | String | Verified funding details or explicit unknown |
| `description` | String | Curated summary |
| `eligibility` | Map | Structured rules with individual source and verification state |
| `requiredDocuments` | Array | Official document requirements and stable item IDs |
| `deadline` | Map | Status, date, time, timezone, precision and source when known |
| `applicationCycle` | String or null | Applicable intake or year |
| `officialUrl` | String | Primary official source |
| `sourceUrls` | Array | Additional official references |
| `lastReviewedAt` | Timestamp | Actual review date |
| `verificationStatus` | String | Verified, partial or unverified |
| `reviewNotes` | String | Unresolved requirements |
| `isActive` | Boolean | Catalog visibility |

Eligibility rules cover nationality restrictions, degree levels, disciplines, minimum scores and scales, language tests, work experience and other official conditions. Keep a source reference and verification status for each rule. An absent restriction remains unknown unless the provider confirms unrestricted eligibility.

| Deadline status | Meaning |
|---|---|
| `confirmed` | Provider published a deadline for this cycle |
| `rolling` | Provider confirms rolling applications |
| `not_announced` | Provider confirms dates are pending |
| `unknown` | Reliable deadline unavailable |
| `closed` | Application cycle has ended |

Preserve date-only deadlines as dates. Store an exact time and timezone only when published. Never infer future deadlines from previous cycles.

### 6.3 Application tracker

**Document path** — `users/{uid}/applications/{scholarshipId}`

| Field | Type | Description |
|---|---|---|
| `scholarshipId` | String | Matches document ID |
| `status` | String | Saved, Preparing, Submitted, Accepted or Rejected |
| `completedDocumentIds` | Array | Checked items |
| `notes` | String | Student notes |
| `sopDraft` | String or null | Explicitly saved SOP |
| `createdAt`, `updatedAt` | Timestamps | Creation and last change |

Normal progress is **Saved → Preparing → Submitted → Accepted or Rejected**. Students can correct the status or remove the record. Store reminder preferences and notification IDs locally per device and user.

## 7. Scholarship dataset strategy

Target **45 distinct scholarship programs**, with 40–50 required for acceptance. The following targets depend on official-source review.

| Region | Target |
|---|---:|
| United Kingdom | 7 |
| Europe excluding the UK | 10 |
| United States and Canada | 6 |
| Australia and New Zealand | 5 |
| East and Southeast Asia | 9 |
| Türkiye and Middle East | 5 |
| Other international programs | 3 |
| **Total** | **45** |

Research candidates include Chevening, Commonwealth Scholarships, Erasmus Mundus Joint Masters, DAAD scholarships, Fulbright, Australia Awards, Türkiye Scholarships, Chinese Government Scholarship, MEXT, Global Korea Scholarship and Stipendium Hungaricum. Their current cycles, deadlines and eligibility have not been verified in this plan.

### Curation and validation

1. Review official university, government or provider pages manually.
2. Record the primary URL, supporting sources, applicable cycle and actual review date.
3. Distinguish published requirements from preparation advice. Mark unknown and unverified details explicitly.
4. Avoid duplicate programs. Label historical cycles and closed listings clearly.
5. Validate required fields, unique IDs, duplicate names, HTTPS URL format, enums, dates, grading scales and unknown states.
6. Require 40–50 entries for the final seed. Allow smaller development batches.
7. Preview changes, seed Firestore with stable IDs and verify record counts. Repeated runs must preserve unrelated documents.

Schema validation checks structure. Manual source review establishes factual accuracy.

## 8. Personalized matching engine

Use deterministic, explainable Python rules. The following weights are proposed for approval.

| Factor | Weight |
|---|---:|
| Target degree | 30 |
| Field of study | 25 |
| Nationality | 20 |
| Academic requirements | 15 |
| Preferred destination | 5 |
| Funding preference | 5 |
| **Total** | **100** |

A verified match earns the assigned points. A verified mismatch earns zero. Exclude unknown factors from the assessable weight. Show both the match percentage and evidence coverage.

- **Assessed match** equals earned points divided by assessable points, expressed as a percentage.
- **Evidence coverage** equals assessable points divided by 100, expressed as a percentage.
- **Example** — 70 earned points from 80 assessable points gives an 88% rounded match with 80% coverage.
- With no assessable points, return a null score and display **Needs review**.
- Rank confirmed mandatory failures below suitable results. Flag thin evidence prominently and explain matched, failed and unresolved conditions.

| Eligibility result | Decision rule |
|---|---|
| Does not meet requirements | At least one verified mandatory rule fails |
| Needs review | No confirmed failure, but missing, unverified or incomparable information prevents a decision |
| Meets known requirements | Sufficient evidence is available and every applicable verified mandatory rule passes |

Do not convert between grading scales without an authoritative conversion rule. A score indicates alignment with known criteria and carries no guarantee of selection.

## 9. Custom AI Apply Helper

The student selects one of four actions. FastAPI verifies identity, validates parameters, loads the authenticated profile and invokes the registered Python tool. Reject unknown actions and return structured results with warnings and sources.

| Student action | Tool | Input | Output | Gemini |
|---|---|---|---|---|
| Find scholarships | `search_scholarships` | Query, filters, profile | Ranked listings | No |
| Check my eligibility | `check_eligibility` | Scholarship ID, profile | Rule-level assessment | No |
| Prepare my documents | `generate_checklist` | Scholarship ID, profile | Personalized items | No |
| Draft my SOP | `draft_sop` | Scholarship ID, approved student context | Editable draft | Yes |

### Checklist behavior

Group items under **Officially required**, **Recommended preparation** and **Verify with provider**. Save completed item IDs in the student's application record.

### SOP safeguards

- Request explicit student consent before sending information to Gemini.
- Use only relevant student-provided achievements, goals and verified scholarship details.
- Preserve placeholders for missing personal facts. Never invent achievements, qualifications or grades.
- Respect the requested word limit. Allow review, editing and copying.
- Save to Firestore only when requested by the student.
- Preserve student input on timeout, missing credentials or quota failure. Keep the three deterministic tools available.

## 10. FastAPI contracts

Use the prefix `/api/v1` for protected endpoints. Send a Firebase ID token as `Authorization: Bearer <ID_TOKEN>`. Derive the student UID from the verified token. Never accept an arbitrary student UID in the request.

| Method | Endpoint | Authentication | Result |
|---|---|---|---|
| GET | `/health` | Public | Backend availability |
| GET | `/api/v1/scholarships` | Required | Filtered summaries and total count |
| GET | `/api/v1/scholarships/{id}` | Required | Scholarship details and official sources |
| GET | `/api/v1/matches` | Required | Ranked matches with reasons |
| POST | `/api/v1/agent/run` | Required | Registered tool result |

Firebase SDKs handle authentication, profile edits and application CRUD. Reuse Python services across routes and agent tools.

### Search and recommendations

Search accepts optional string parameters `q`, `country`, `degree`, `field`, `funding`, `deadline_status` and `sort`. Python can filter this small curated catalog directly.

Each personalized result contains the following fields.

| Field | Type |
|---|---|
| `scholarship` | Object |
| `match_score` | Number or null |
| `evidence_coverage` | Number |
| `eligibility_status` | String |
| `matched_reasons`, `failed_reasons`, `unknown_reasons` | String arrays |

### Agent request and response

| Request field | Type | Use |
|---|---|---|
| `action` | Enum | One of the four registered tools |
| `scholarship_id` | String | Required for scholarship-specific actions |
| `query` | String | Optional search text |
| `filters` | Object | Optional search filters |
| `additional_context` | String | Optional student-provided SOP context |
| `word_limit` | Integer | Optional SOP length |
| `consent_to_generate` | Boolean | Must be true before Gemini generation |

Return `action` as a string, `result` as a tool-specific object and `warnings` and `source_urls` as string arrays.

### Error handling

| HTTP status | Meaning | Flutter behavior |
|---|---|---|
| 400 | Invalid action or parameters | Explain input problem |
| 401 | Missing, invalid or expired token | Refresh token or return to login |
| 403 | Access denied | Display authorization error |
| 404 | Missing scholarship or profile | Recover through catalog or profile setup |
| 422 | Validation failure | Highlight invalid fields |
| 429 | Quota or rate limit reached | Explain availability and retry later |
| 500 | Unexpected server failure | Show safe error message |
| 503 | External service unavailable | Preserve input and offer retry |

## 11. UI and design system

Use a mobile-first Material 3 light theme with navy and teal accents.

| Token | Hex value |
|---|---|
| Primary navy | `#0B1F3A` |
| Secondary navy | `#163556` |
| Primary teal | `#007F79` |
| Light teal | `#DDF5F1` |
| Background | `#F5F8FC` |
| Surface | `#FFFFFF` |
| Primary text | `#132238` |
| Secondary text | `#52647A` |
| Success | `#16794B` |
| Warning | `#995B00` |
| Error | `#B42318` |

Use 16–20 px card corners, an 8 px spacing grid, minimum 48 px interactive targets, readable headings, subtle borders and restrained shadows. Pair status colors with text and icons. Check contrast, text scaling and overflow. Include loading indicators, descriptive empty states and retry controls.

| Width | Layout |
|---|---|
| Below 600 px | Single column and bottom navigation |
| 600–999 px | Expanded cards and adaptive navigation |
| 1000 px and above | Navigation rail, constrained content and multi-column catalog |

### Dashboard sketch

```text
┌──────────────────────────────────────────┐
│ Scholarship Scout                Profile │
│ Welcome back, [student name]             │
│                                          │
│ Matches       Saved        Submitted     │
│ [count]       [count]      [count]       │
│                                          │
│ Upcoming deadlines                       │
│ [Scholarship] · [confirmed deadline]     │
│                                          │
│ Recommended for you             View all │
│ [Scholarship] · [match and coverage]     │
│ [Degree] · [funding]        View details │
├──────────────────────────────────────────┤
│ Home  Explore  AI Helper  Tracker  Me    │
└──────────────────────────────────────────┘
```

## 12. Screen inventory

| # | Screen | Route | Main action |
|---:|---|---|---|
| 1 | Startup | `/` | Initialize Firebase and resolve session |
| 2 | Sign in | `/login` | Authenticate by email and password |
| 3 | Registration | `/register` | Create account |
| 4 | Profile setup | `/onboarding` | Enter academic details and preferences |
| 5 | Dashboard | `/home` | Review summary, matches and deadlines |
| 6 | Scholarship explorer | `/explore` | Search and filter |
| 7 | Scholarship details | `/scholarships/:id` | Review requirements, funding and official link |
| 8 | Personalized matches | `/matches` | Inspect ranked results and explanations |
| 9 | AI Apply Helper | `/helper` | Choose a tool |
| 10 | Eligibility | `/helper/eligibility/:id` | Review rule-level results |
| 11 | Document checklist | `/helper/checklist/:id` | Check completed items |
| 12 | SOP editor | `/helper/sop/:id` | Generate, edit, copy and save |
| 13 | Application tracker | `/applications` | Review progress by status |
| 14 | Application details | `/applications/:id` | Edit notes, status, documents and reminders |
| 15 | Profile | `/profile` | View account and sign out |
| 16 | Edit profile | `/profile/edit` | Update matching information |

Use reusable bottom sheets or dialogs for filters, reminders and confirmation prompts.

## 13. Local deadline reminders

| Capability | Android | Chrome |
|---|---|---|
| Upcoming deadline cards | Yes | Yes |
| Student approval and cancellation | Yes | Yes |
| In-app alerts | Yes | Yes |
| Scheduled local OS notification | Yes, subject to permission and OS behavior | No |
| Reminder with browser closed | N/A | No |
| Remote push | Excluded | Excluded |

The [notification package's web limitations](https://pub.dev/packages/flutter_local_notifications#web-limitations) inform the proposed Chrome fallback. Android 13 and later require [runtime notification permission](https://developer.android.com/develop/ui/compose/notifications/notification-permission) for ordinary notifications.

1. Student tracks a scholarship and selects **Set reminder**.
2. Check for a verified future deadline. Disable scheduling when no reliable date exists.
3. Offer 1, 3 or 7 days before the deadline. Exclude past reminder dates.
4. Preview the reminder date, local time and timezone. For date-only deadlines, let the student confirm the reminder time independently of the official cutoff.
5. Request student confirmation and Android notification permission when needed.
6. Use approximate Android scheduling where appropriate. Chrome shows an in-app reminder on an active or reopened page.
7. Handle denial without claiming a notification was scheduled. Cancel local schedules on sign-out, removal or student cancellation.

## 14. Security architecture

### Credential handling

| Credential | Location |
|---|---|
| Gemini API key | Backend environment only |
| Firebase Admin credentials | Protected local location outside the repository |
| Firebase ID token | Firebase-managed client session and authenticated HTTPS requests |
| Firebase client configuration | Flutter initialization |
| Android signing key | Protected location outside the repository |

[Firebase Flutter configuration](https://firebase.google.com/docs/flutter/setup) contains client identifiers. Keep privileged Admin credentials and Gemini keys exclusively on the server. Exclude real environment files, service account JSON, virtual environments, signing properties, keystores, builds and runtime artifacts from Git. Use safe placeholders in `.env.example`.

### Protected backend requests

Read the Bearer token, verify it through Firebase Admin, derive the UID and scope every student operation to that UID. Validate parameters, reject expired or invalid tokens and return sanitized errors. Follow [Firebase ID token verification guidance](https://firebase.google.com/docs/auth/admin/verify-id-tokens).

### Firestore access matrix

| Resource | Anonymous | Student owner | Other signed-in student | Authorized backend |
|---|---|---|---|---|
| Student profile | Deny | Read, create, update | Deny | Required operations only |
| Student applications | Deny | CRUD | Deny | Required operations only |
| Catalog | Deny | Read | Read | Read, with writes reserved for seeding |
| Other paths | Deny | Deny | Deny | Restricted by IAM |

Enforce UID ownership on both the user document and application subcollection. Validate field names, types, application status and scholarship ID consistency. Reject unexpected privileged fields and client catalog writes. Deny unspecified paths.

Server libraries bypass Firestore Security Rules. Apply backend ownership checks and least-privilege service-account permissions independently, following [Firestore security guidance](https://firebase.google.com/docs/firestore/security/get-started).

### API safeguards

- Allow only designated Chrome development origins through CORS.
- Enforce input length limits, Gemini timeouts and basic per-user generation cooldowns.
- Keep sensitive request bodies, tokens and secrets out of logs.
- Restrict agent execution to registered tools.
- Keep secrets out of Flutter assets and build configuration. Preserve TLS verification.

## 15. Development environment and APK connectivity

Run Flutter on a fixed Chrome development port and FastAPI locally on port 8000. Supply the backend URL through environment-specific Flutter configuration. Verify authenticated HTTPS connectivity early, including a trusted certificate configuration for the demo.

Android can reach the development machine over USB through [ADB reverse port forwarding](https://developer.android.com/develop/ui/views/layout/webapps/access-local-server). Verify the connection from the actual APK.

| Option | Local demonstration | Independent use | Recommendation |
|---|---|---|---|
| Local FastAPI with USB | Yes | No | Proposed semester demo |
| Local FastAPI on a secured network | Yes | Limited | Alternative |
| Hosted FastAPI with HTTPS | Yes | Yes | Only if required |

**Deployment constraint.** With a local backend, the APK needs access to the development computer for backend-dependent operations. Confirm whether the instructor expects independent use before finalizing deployment.

## 16. Three-day implementation roadmap

Each milestone has an observable completion check. Record results as work proceeds. All estimates are planning assumptions.

### Day 1 — Foundation, authentication and data

| ID | Milestone | Estimate | Acceptance check |
|---|---|---:|---|
| M01 | Repository initialization | 30 min | Git initialized, directories prepared, proposal preserved and exclusions configured |
| M02 | Flutter setup | 45 min | Starter app runs in Chrome and Android build configuration is checked |
| M03 | FastAPI setup | 45 min | Windows Python 3.11 environment created and health endpoint responds |
| M04 | Firebase integration | 60 min | Firebase initializes on Chrome and Android, authentication and Firestore connectivity checked |
| M05 | Theme and navigation | 60 min | Navy and teal Material 3 theme and protected routes work |
| M06 | Authentication | 75 min | Registration, login, logout and session restoration work |
| M07 | Student profile | 75 min | Profile validates, saves, reloads and remains editable |
| M08 | Firestore and API security | 45 min | Cross-user access rejected in rules tests and a verified protected API request succeeds |
| M09 | Catalog foundation | 120 min | Schema, validator, seed workflow and first 10–15 reviewed entries prepared |

**Day 1 gate — 9 hours 15 minutes.** A student can register, complete a profile, reload, view authenticated scholarship data and sign out. Verify a protected backend call with Firebase identity and check Android connectivity.

### Day 2 — Catalog, matching and AI tools

| ID | Milestone | Estimate | Acceptance check |
|---|---|---:|---|
| M10 | Expand curated dataset | 180 min | 40–50 reviewed records with official URLs and explicit uncertainty |
| M11 | Catalog explorer | 60 min | Search, filters, detail pages and official links work |
| M12 | Matching engine | 75 min | Deterministic rankings and explanations pass unit tests |
| M13 | Eligibility engine | 60 min | Passing, failing and unresolved cases handled correctly |
| M14 | Agent router | 45 min | Four registered tools route correctly and invalid actions fail safely |
| M15 | Checklist generator | 45 min | Official, recommended and unresolved items distinguished |
| M16 | Gemini SOP integration | 75 min | Authorized generation, editing, privacy controls and failure handling implemented |
| M17 | Apply Helper interface | 60 min | All four tools accessible from Flutter with meaningful states |

**Day 2 gate — 10 hours.** A student can discover a program, understand a match, assess eligibility, prepare a checklist and generate an editable SOP when Gemini is available. Report live Gemini verification separately from mocked tests.

### Day 3 — Tracking, reminders, testing and delivery

| ID | Milestone | Estimate | Acceptance check |
|---|---|---:|---|
| M18 | Application tracker | 75 min | Saving, updating and removing applications work |
| M19 | Dashboard integration | 45 min | Student statistics, matches and deadlines reflect real records |
| M20 | Local reminders | 75 min | Android scheduling, cancellation, permission denial and Chrome fallback tested |
| M21 | Responsive UI polish | 60 min | Mobile and desktop layouts, empty states and errors reviewed |
| M22 | Automated testing | 75 min | Backend, Flutter and ownership tests executed with recorded results |
| M23 | End-to-end testing | 60 min | Full journey checked on Chrome and Android |
| M24 | Release APK | 60 min | Release artifact built, installed and smoke-tested |
| M25 | Documentation | 60 min | README, architecture, setup, API, testing and demo guide completed |
| M26 | Contingency | 60 min | Resolve priority build, integration or data-quality issues and record outstanding limitations |

**Day 3 gate — 9 hours 30 minutes.** Demonstrate the complete workflow, install the APK and provide reproducible instructions and test evidence.

| Day | Estimated hours |
|---|---:|
| Day 1 | 9.25 |
| Day 2 | 10.00 |
| Day 3 | 9.50 |
| **Total** | **28.75** |

The schedule is aggressive. Start official-source review and Android checks on Day 1. Protect the final testing window by simplifying optional visual details first.

## 17. Testing strategy

### Backend unit and API tests

| Test area | Expected result |
|---|---|
| Title and provider search | Matching records returned |
| Combined filters | All selected conditions respected |
| Verified eligibility pass | All mandatory conditions satisfied |
| Mandatory failure | Failed requirement explained |
| Unknown requirements or missing GPA | Manual review returned |
| Incompatible grading scales | No unsupported conversion |
| Rankings | Stable order, explainable scores and correct coverage |
| Missing scholarship | Controlled 404 |
| Checklist | Official and recommended items separated |
| Agent routing | Each action invokes only its registered tool |
| Invalid action | Rejected without executing a tool |
| Missing, invalid or expired token | 401 response |
| Missing SOP consent | Gemini never called |
| Gemini timeout or quota error | Controlled response with recoverable student input |
| Dataset validation | Invalid records, duplicates and inconsistent dates rejected |

### Flutter tests

Cover form validation, authentication redirects, scholarship cards, filtering, empty states, API errors, match explanations, checklist persistence, tracker status changes and responsive layouts.

### Firebase security tests

Use the [Firebase Emulator Suite for rules tests](https://firebase.google.com/docs/rules/unit-tests) where available.

| Scenario | Expected |
|---|---|
| User A reads or edits their own profile | Allow |
| User A updates their own application | Allow |
| User A reads User B's profile | Deny |
| User A modifies User B's application | Deny |
| Anonymous user reads student data | Deny |
| Student modifies the catalog | Deny |
| Student submits unsupported fields | Deny |

### Manual end-to-end checks

1. Register a student and complete the profile.
2. Browse, search and filter the catalog. Check official links.
3. Inspect recommendations and rule-level eligibility.
4. Generate a checklist and mark items complete.
5. Generate, edit and explicitly save an SOP.
6. Save an application and change its status.
7. Schedule, observe and cancel an Android reminder. Repeat with permission denied.
8. Confirm Chrome in-app reminder behavior.
9. Reload and verify persistence.
10. Sign out, sign in with another account and check data isolation.
11. Simulate backend connectivity loss and verify recovery.
12. Install the release APK and repeat the core journey.

### Evidence policy

Record environment, expected behavior, actual behavior and available evidence in `docs/testing.md`.

| Status | Meaning |
|---|---|
| Passed | Executed successfully |
| Failed | Executed with an unexpected result |
| Blocked | A specific dependency or configuration issue prevented execution |
| Not run | Execution has not occurred |

Identify mocks and emulator results explicitly. Only report live Firebase, Gemini and device behavior after observing it directly.

## 18. Git and development workflow

Use a single local Git repository with `main` as the primary branch. Review staged files for credentials and create small commits after working milestones. Remote creation and publishing require separate approval.

### Suggested commit sequence

```text
chore: initialize Scholarship Scout repository
chore: configure Flutter and FastAPI foundations
feat: configure Firebase authentication
feat: implement student profile management
feat: add scholarship catalog and data validation
feat: implement personalized scholarship matching
feat: implement eligibility and checklist tools
feat: add custom agent routing and Gemini SOP generation
feat: implement application tracking
feat: add local deadline reminders
test: verify application workflows and security rules
docs: document setup architecture and demonstration
build: prepare Android release APK
```

## 19. Risks and mitigation

| Risk | Severity | Mitigation |
|---|---|---|
| Catalog verification takes longer than expected | High | Start early, target 45, retain at least 40 and flag unresolved details |
| Firebase configuration unavailable | High | Verify on Day 1 and isolate test fixtures while blocked |
| Gemini quota or credentials unavailable | High | Isolate generation, use mocks for failure paths and report live status |
| Android build incompatibility | High | Perform early Android build checks |
| Local backend unreachable from APK | High | Verify physical-device connectivity on Day 1 |
| Unknown eligibility | Medium | Apply the three-state eligibility model |
| Notification permission denied | Medium | Retain in-app deadline visibility |
| Browser scheduling limitations | Medium | Use in-app Chrome reminders |
| Scope expansion | High | Freeze the feature list after approval |
| Accidentally committed credentials | High | Configure exclusions early and review staged files |
| Final-day defects | High | Test each milestone independently |

Preserve the four functional modules, security controls and catalog accuracy if the schedule tightens.

## 20. Final acceptance criteria

### Functional

- [ ] Registration, login and logout work.
- [ ] Student profiles persist in Firestore.
- [ ] The catalog contains 40–50 distinct curated scholarship entries.
- [ ] Every listing includes an official source URL.
- [ ] Unknown or unverified requirements and deadlines are explicitly identified.
- [ ] Search and combined filtering work.
- [ ] Personalized matches include reasons and evidence coverage.
- [ ] Eligibility assessment handles uncertainty correctly.
- [ ] Personalized checklists persist.
- [ ] Gemini generates editable SOP drafts with valid credentials and student consent.
- [ ] Application tracking persists across sessions.
- [ ] Android reminders require student approval and can be cancelled.
- [ ] Chrome provides the agreed reminder fallback.

### Technical

- [ ] Flutter runs in Chrome.
- [ ] The Android release APK builds, installs and launches.
- [ ] The backend uses Windows Python 3.11.
- [ ] Protected endpoints verify Firebase ID tokens.
- [ ] Firestore ownership rules have been tested.
- [ ] Credentials remain outside the repository.
- [ ] Flutter static analysis completes without errors.
- [ ] Backend and Flutter test results are recorded.
- [ ] External service verification and any blocked tests are documented accurately.

### Presentation and delivery

- [ ] Navy and teal Material 3 styling is consistent.
- [ ] Mobile and desktop layouts are readable and responsive.
- [ ] Loading, empty and error states are present.
- [ ] Architecture, schema and API documentation are included.
- [ ] Setup instructions are reproducible.
- [ ] A demonstration guide is included.
- [ ] The installable APK and known limitations are documented.

## 21. Decisions requiring approval

All recommendations below remain pending. They are planning assumptions until approved.

| ID | Decision | Recommendation |
|---|---|---|
| D1 | Authentication method | Email and password only |
| D2 | Target audience | Pakistani students seeking international scholarships |
| D3 | Catalog coverage | 45 programs covering bachelor's, master's and PhD opportunities |
| D4 | Matching algorithm | Weighted, explainable scoring with evidence coverage |
| D5 | AI interaction | Four explicit actions with Gemini exclusively for SOP drafting |
| D6 | Deployment | Local FastAPI for the semester demonstration |
| D7 | Chrome reminders | In-app reminders on Chrome and scheduled local notifications on Android |
| D8 | SOP storage | Save editable drafts only with student approval |
| D9 | Firebase project | Dedicated Scholarship Scout Firebase project |
| D10 | Android application ID | `com.mazharsami.scholarshipscout` |
| D11 | Git workflow | Local Git repository with milestone commits |
| D12 | Interface | English and a light theme |

Prioritize D6 and D7 because they determine whether the APK needs independent backend access and what reminder behavior can be demonstrated on Chrome.

### External dependencies to establish during implementation

- Firebase project access, email/password provider and Cloud Firestore database.
- Firebase Admin credentials and Gemini API access configured securely on the backend.
- Android device or emulator for build, notification and release tests.

Keep sensitive credentials in protected local files or environment variables. Never paste credentials into chat or commit them to Git.

## 22. First implementation step after approval

Begin with M01–M03. Preserve the proposal, initialize local Git and credential exclusions, create the agreed directories, scaffold Flutter for Chrome and Android, prepare the Windows Python 3.11 environment and establish the FastAPI health endpoint. Verify both environments and report actual results before continuing.

**Planning status** — No implementation, live integration verification or application testing is claimed by this document.
