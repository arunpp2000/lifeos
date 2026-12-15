# LifeOS

A personal life operating system built with Flutter: tasks, focus, habits, health, medicine, money and personal analytics in one offline-first app, with optional Firebase sync and an AI assistant behind a secure backend.

> **Build status:** this project was written without access to the Flutter SDK or pub.dev, so it has **not been compiled yet**. The Cloud Function was type-checked with `tsc`. Expect to fix a small number of compile errors on the first `flutter analyze`, mostly where a package's API changed between versions. Package constraints are pinned to major versions whose APIs the code targets.

---

## Quick start

Requirements: Flutter 3.29+ (Dart 3.7+), Android Studio / Android SDK, JDK 17.

```bash
cd lifeos

# 1. Generate the platform folders. Existing files (AndroidManifest.xml,
#    MainActivity.kt, app/build.gradle.kts, lib/, test/) are kept.
flutter create --org com.lifeos --project-name lifeos --platforms=android,ios .

# 2. Install packages
flutter pub get

# 3. Generate the Drift database code (lib/core/database/app_database.g.dart)
dart run build_runner build --delete-conflicting-outputs

# 4. Run
flutter analyze
flutter test
flutter run
```
Platform  Firebase App Id
android   1:469091434439:android:5a545e73216fe76585e3e2
ios       1:469091434439:ios:cb663f458f49c38885e3e2
The app runs fully offline in **local-only mode** until you set up Firebase.

### If `flutter pub get` complains about versions

Constraints target: Riverpod 3, go_router 16, Drift 2.26+, FlutterFire (core 4 / auth 6 / firestore 6), flutter_local_notifications 19, fl_chart 1.x, workmanager 0.9. If a newer major is out, `flutter pub upgrade --major-versions` will move to it, but review the package changelogs (especially flutter_local_notifications' `zonedSchedule` signature and workmanager's `initialize`).

---

## What's in Phase 1

| Area | Status | Highlights |
|---|---|---|
| Design system | ✅ | Dark-first premium theme + light/system, `AppPalette` theme extension, 14 reusable components (buttons, cards, charts, selectors, dialogs, states) |
| Navigation | ✅ | GoRouter `StatefulShellRoute.indexedStack`: 5 tabs that keep their state; full-screen module routes; notification deep links |
| Home dashboard | ✅ | Greeting, date, productivity score, daily goals, priorities, focus, health, money, habits, upcoming reminders, weekly chart. Reorderable/hideable sections. Quick add for all 7 entry types |
| Tasks | ✅ | CRUD, categories, priorities, due date, start/end time, recurrence (daily/weekdays/weekly/monthly), subtasks, notes, reminders, estimates, search, filters, swipe to complete/delete with undo |
| Focus | ✅ | Pomodoro / deep work / custom timer that survives backgrounding, breaks + long breaks, link to a task, session history, optional Do Not Disturb, screen time (Android) |
| Habits | ✅ | Good and bad habits, weekday schedules, multi-count targets, streaks, 30-day rate, 16-week heatmap, reminders, archive |
| Health | ✅ | Water log with goal + weekly chart, workout log with goal |
| Medicine | ✅ | Multiple daily times, course dates, take/skip/undo, missed detection, stock tracking + low-stock alerts, daily reminders |
| Finance | ✅ | Expenses and income in integer minor units, categories, payment method, monthly budget, category breakdown, month browser |
| Insights | ✅ | 7/30-day productivity trend, tasks, focus, habit streaks, spending, health |
| Profile | ✅ | Goals, currency, focus durations, theme, notifications, PIN app lock, account + sync, assistant endpoint, erase data |
| Sync | ✅ | Firebase Auth (email) + Firestore last-write-wins sync with soft deletes; auto-sync on sign-in, resume and hourly in the background |
| AI assistant | ✅ | Chat screen sending a compact snapshot of your day to a Firebase Function that calls OpenAI. The key never ships in the app |
| Background | ✅ | WorkManager hourly job: evening review notification, end-of-course cleanup, cloud sync |
| Native Android | ✅ | Kotlin MethodChannel for UsageStatsManager (screen time) and Do Not Disturb |
| Diet, Learning | 🧩 Scaffolded | Routes, entry points and placeholder screens describing the planned scope |

> The original spec file was cut off partway through section 5 (Task Management). Sections for the remaining modules were inferred from the module list at the top of the spec.

---

## Architecture

Clean Architecture per feature, with Riverpod as both state management and dependency injection.

```
lib/
├── main.dart / bootstrap.dart / app.dart
├── firebase_options.dart          # placeholder, replaced by `flutterfire configure`
├── core/
│   ├── database/                  # Drift tables + AppDatabase (source of truth)
│   ├── domain/                    # ReminderScheduler interface
│   ├── providers/                 # db, services, current day
│   ├── router/                    # GoRouter + AppShell
│   ├── services/                  # notifications, WorkManager, native bridge, secure storage
│   ├── theme/                     # colors, palette extension, spacing, ThemeData
│   ├── utils/                     # dates, formatters, ids, icon registry
│   └── widgets/                   # design system
└── features/<feature>/
    ├── domain/                    # entities, repository interfaces, pure logic, use cases
    ├── data/                      # Drift / Firebase / Dio implementations
    └── presentation/              # providers, screens, widgets
```

Key decisions:

- **Offline-first:** every write goes to SQLite first. Screens watch Drift streams, so the UI updates instantly and sync is a background concern.
- **Sync-ready schema:** all synced tables use UUID text keys, `createdAt` / `updatedAt`, and soft deletes (`isDeleted`). Habit and dose logs use deterministic ids (`habitId_yyyymmdd`) so the same day can't be duplicated across devices.
- **Pure domain logic:** streaks, recurrence, dose schedules and the productivity score are plain Dart and unit-tested.
- **Productivity score:** tasks 40%, focus vs goal 30%, habits 30%. Components with nothing scheduled are left out instead of counting as zero.
- **Money:** stored as integer minor units (paise/cents) to avoid floating-point drift.
- **Notifications:** feature use cases depend on the `ReminderScheduler` interface, never on the plugin. Ids are stable FNV hashes of entity ids.

---

## Firebase setup (optional: accounts, sync, assistant)

```bash
dart pub global activate flutterfire_cli
flutterfire configure          # creates lib/firebase_options.dart + google-services.json
```

In the Firebase console:

1. **Authentication → Sign-in method:** enable *Email/Password*.
2. **Firestore:** create a database, then deploy the rules:
   ```bash
   firebase deploy --only firestore:rules
   ```
   Data lives at `users/{uid}/{collection}/{id}`. Users can only access their own documents.

## AI assistant backend

```bash
cd functions
npm install
firebase functions:secrets:set OPENAI_API_KEY      # paste your key
# optional: choose a model / daily limit (read from functions/.env)
printf "OPENAI_MODEL=gpt-4o-mini\nASSISTANT_DAILY_LIMIT=100\n" > .env
firebase deploy --only functions
```

Copy the deployed `assistant` URL into **Profile → AI assistant → Backend endpoint** in the app. The function:

- verifies the Firebase ID token,
- limits each user to `ASSISTANT_DAILY_LIMIT` requests per day (default 100),
- trims history to 12 messages and the context snapshot to 6 KB,
- keeps the OpenAI key server-side as a Secret Manager secret.

Set `OPENAI_MODEL` to whichever current model you want to use.

---

## Android notes

- **Notifications:** Android 13+ asks for permission when you first set a reminder (or during onboarding).
- **Screen time:** the Focus tab links to *Usage access* settings. Without it, the wellbeing card shows a "Grant usage access" button.
- **Do Not Disturb:** enabling "Silence notifications" opens *Do Not Disturb access* settings the first time.
- **Reminders** use inexact alarms, so they can arrive a few minutes late on battery-optimized devices. Switching to exact alarms needs the `SCHEDULE_EXACT_ALARM` permission and a Play Store declaration.
- **Release signing:** `android/app/build.gradle.kts` uses the debug key for release builds. Add your own signing config before publishing.

iOS builds work for everything except the Android-only native features (screen time, DND), which hide themselves. Current FlutterFire releases need iOS 15+, so set `platform :ios, '15.0'` in `ios/Podfile`.

If your Flutter version generates a different `android/app/build.gradle.kts` template, keep yours and copy over the three LifeOS-specific lines: `isCoreLibraryDesugaringEnabled = true`, the `coreLibraryDesugaring(...)` dependency, and `minSdk = maxOf(23, flutter.minSdkVersion)`.

---

## Tests

```bash
flutter test
```

- `test/domain_test.dart`: recurrence, task queries, streaks, productivity score, dose schedule, settings, money parsing.
- `test/repository_test.dart`: Drift repositories on in-memory SQLite (needs the sqlite3 library on the host; on Debian/Ubuntu run `sudo apt install libsqlite3-dev`).
- `test/widget_test.dart`: design-system widgets.

---

## Phase 2 backlog

- Diet & nutrition module (meal log, macros, meal plans)
- Learning & career module (courses, books, study sessions, goals)
- Task attachments (file_picker + storage upload)
- Calendar import for upcoming events
- Data export (JSON/CSV) and import
- Biometric unlock (local_auth) alongside the PIN
- Home-screen widgets and a persistent focus-timer notification
- Crashlytics + analytics
