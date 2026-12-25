# Scholarship Scout development constraints

Deliver the approved four-module semester MVP in one focused 8–10 hour day. Follow the six phases in PLAN.md and the user's phase boundaries. D1–D4 and D6–D12 are approved. D5 includes natural-language routing.

- Use Flutter, Dart, Riverpod, go_router, Firebase email/password Auth, Firestore and a local FastAPI backend. Initialize the backend with Windows `py -3.11`. Use the virtual environment executable thereafter.
- Keep Flutter flat under screens, models, services, providers and reusable widgets. Aim for nine screens using tabs, dialogs and bottom sheets. Use English, navy and teal Material 3, readable mobile-first constraints and loading, empty and error states.
- Use simple Python functions for search, matching, eligibility, checklist generation, Gemini calls and agent routing. Keep four quick actions. Let Gemini propose one tool or a bounded sequence from the same registry for natural-language requests. Validate actions, parameters and sequence length on the server. Require consent to send student information and explicit approval to generate and save SOPs.
- Preserve the approved user, scholarship and per-user application schema and versioned API contracts. Verify Firebase ID tokens on protected endpoints. Derive ownership from the verified UID. Enforce Firestore ownership rules. Keep Gemini keys and Admin credentials server-side, outside Git.
- Curate 40–50 distinct scholarships, targeting 45 for Pakistani students across bachelor's, master's and PhD programs. Record official sources, cycle and actual review date. Explicitly mark unknown facts. Never infer dates or convert incomparable grades.
- Match weights are degree 30, field 25, nationality 20, academics 15, destination 5 and funding 5. Show earned/assessable score and evidence coverage. Use meets known requirements, needs review and does not meet requirements. Explain mandatory failures.
- Track applications and checklists per student. Require permission for device-local reminders. Use in-app reminders on Chrome.
- Develop primarily on Chrome. Use Android ID com.mazharsami.scholarshipscout and USB ADB reverse or a trusted private LAN for the demonstration. Scope any HTTP exception to the development build and demo host. Avoid hosting and custom certificates.
- Prioritize the student journey, critical rules, authentication, ownership and agent routing tests. Record actual results and distinguish mocks from live integrations.
- Maintain README.md, PLAN.md and AGENTS.md. Keep the original proposal and historical planning file. Use local Git milestone commits. Exclude scraping, semantic search, automatic submission or emails, referee tracking, remote push, payments and complex administration.
