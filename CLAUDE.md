# Gym Tracker – CLAUDE.md

Offline-first gym tracking app. **One Flutter codebase**, developed/tested on
**Windows desktop**, shipped later as **Android** app (`de.alexander.gym_tracker`).
Will be distributed to other people → treat data migrations and backups as critical.

- UI language: **German**. Code, identifiers, comments: **English**.
- No backend, no login. All data local (SQLite via drift).
- Work in phases (see bottom). After each phase: analyze + tests + build,
  summarize, **wait for the user's OK** before the next phase.

## Commands

Flutter SDK lives in `C:\Users\Alexa\flutter` (on user PATH). In Git Bash, if
`flutter` is not found: `export PATH="/c/Users/Alexa/flutter/bin:$PATH"`.

```bash
flutter pub get
dart run build_runner build          # after changing @riverpod/@freezed/drift code
dart run build_runner watch          # during development
flutter analyze                      # must report "No issues found!"
flutter test                         # unit + widget tests
flutter test integration_test -d windows --concurrency=1   # never in parallel!
flutter run -d windows               # debug
flutter run -d windows --profile     # performance check
flutter build windows
```

Generated files (`*.g.dart`, `*.freezed.dart`) are git-ignored → always run
`build_runner` after a fresh checkout.

Windows requires **Developer Mode** (symlink support for plugins).

## Toolchain notes (Flutter 3.50 / Dart 3.14)

- Material lives in the **`material_ui`** package: import
  `package:material_ui/material_ui.dart` (not `package:flutter/material.dart`).
  `GlobalMaterialLocalizations` also comes from `material_ui`.
- `sqlite3` 3.x bundles native SQLite through build hooks.
  **Do not add `sqlite3_flutter_libs`** (obsolete, EOL).
- Riverpod 3 + `riverpod_generator`: providers are written with `@riverpod` /
  `@Riverpod(keepAlive: true)`, `Ref` comes from `riverpod_annotation`.

## Architecture (feature-first, layered)

```
lib/
  app.dart       # MaterialApp.router (theme, German locale)
  main.dart      # bootstrap: Intl de_DE, ProviderScope
  core/
    constants/   # breakpoints, sizes, tunable constants
    platform/    # interfaces for platform-specific stuff (window, files, share, notifications)
    router/      # go_router config (app_router.dart) + route paths/destinations (app_routes.dart)
    theme/       # Material 3 light/dark
    utils/
  data/          # drift database, tables, DAOs, repositories, seed loading
  domain/        # PURE Dart (no Flutter import): models, calculations
  features/<name>/presentation/   # pages + feature widgets
             (exercises, plans, calendar, workout, progress, today)
  widgets/       # shared widgets (AppShell, MuscleMap, ...)
assets/muscles/  # front.svg, back.svg (own stylised artwork, one <path id> per muscle)
assets/seed/     # exercises.json
test/            # mirrors lib/ (domain/, data/, widgets/, features/)
integration_test/
```

### Rules

1. **Platform code only behind interfaces in `core/platform/`.** No
   `Platform.isWindows` / `defaultTargetPlatform` checks in feature code; the
   provider in `core/platform` picks the implementation.
2. **UI reads data only via repositories/providers**, never directly from drift.
3. **All calculations** (heatmap intensity, 1RM, volume, weekly aggregation,
   progression) are **pure functions in `domain/`** with full unit tests.
4. **Responsive layout**: width < `Breakpoints.compact` (600) → `NavigationBar`
   (phone), otherwise `NavigationRail`. Handled centrally in `widgets/app_shell.dart`.
   Debug builds on Windows: **Ctrl+Alt+M** or the phone icon in the rail toggles
   the window to 400×850 (native channel `gym_tracker/window` in
   `windows/runner/flutter_window.cpp`).
5. Navigation: 5 shell tabs (Heute, Übungen, Pläne, Kalender, Fortschritt) as
   `StatefulShellRoute.indexedStack`; the active workout (`/workout`) is a
   full-screen route outside the shell. Use `AppRoutes` constants, no string paths.
6. **Every new package must support Windows AND Android** – check before adding.
7. **drift schema**: bump `schemaVersion` and write a migration for every
   schema change. Never drop user data. Keep schema dumps (`drift_schemas/`)
   and migration tests.
8. Models: `freezed` + `json_serializable` (backup = JSON export/import).
9. Lints are strict (`analysis_options.yaml`): fix warnings, don't suppress them.

## Data layer conventions

- DB file: `<appSupportDir>/gym_tracker.sqlite` (Windows:
  `%APPDATA%\de.alexander\gym_tracker\`), opened via `openAppDatabaseConnection`
  (background isolate). Providers in `lib/data/providers.dart`.
- DateTimes are stored as unix timestamps (local time). Day boundaries are
  computed in Dart (`domain/core/date_utils.dart`: `dateOnly`, `nextDay`,
  `startOfWeek`) – never with SQL date functions.
- `workout_sessions.date` / `scheduled_workouts.date` = local midnight of the day.
- A set counts for stats/heatmap/records only as a **working set**:
  `completed_at IS NOT NULL AND is_warmup = 0`. Prefilled sets have
  `completed_at = NULL`.
- Enum columns store `Enum.name` → **never rename** `MuscleId`/`Equipment`
  values; only add (with migration).
- Seed: `assets/seed/exercises.json`, keyed by stable `key` (`exercises.seed_key`).
  `AppDatabase.seedExercises()` is idempotent (inserts missing keys only) and
  can be called from migrations to ship new built-in exercises.
- Schema change workflow: edit `tables.dart` → bump `schemaVersion` → add
  migration step → `dart run build_runner build` →
  `dart run drift_dev make-migrations` (writes `drift_schemas/` + migration
  tests in `test/data/migrations/`) → run tests.
- Tests: `test/data/test_database.dart` → `createTestDatabase()` (in-memory,
  seeded from the real asset). Repositories take an optional `clock` for
  deterministic times.

## MuscleMap (lib/widgets/muscle_map/)

- Artwork is GENERATED: edit control points in `tool/generate_muscle_svgs.dart`,
  then `dart run tool/generate_muscle_svgs.dart`. Never hand-edit the SVGs.
  Path ids = `MuscleId.name`; `body` = neutral silhouette. A test checks that
  each view contains exactly the muscles of its `BodySide`.
- Head & neck differ per view (user decision 2026-12-17, design "A3"):
  front = face (brows, eye dots, nose, mouth), hairline, neck muscles;
  back = hair, neck groove. Hands with thumb + finger lines, feet with toes
  (front) / heel + Achilles (back), knee caps, collar bones, ankles, elbows
  (design "D2"). Optional SVG layers: `shade` (darker fill, painter mixes
  body/outline colour), `detail` (strokes under the muscles) and `overlay`
  (muscle separations ON TOP: six-pack, quads, hamstrings, calves,
  triceps). Defined in the generator (`frontExtras`, `frontDetail`,
  `frontOverlay`, …); design drafts were compared as images and removed.
- `muscleMapGeometryProvider` parses both SVGs once (keepAlive);
  `MuscleMap(intensities: …, onMuscleTap: …)` only recolours.
- Colours: `muscleIntensityColor` – white (0) → light red (1/3) → strong red (1).
  Exercise display: `roleIntensities` (primary 1.0, secondary 1/3).
- Picker: `toggleMuscle` (1× primary, 2× secondary, 3× off).

## Widget tests

- Use `test/helpers/test_app.dart`: `createTestEnv()` in `setUp` (real async:
  seeds an in-memory DB, loads SVG geometry), `pumpTestApp()` in the test.
- Never do DB work inside `testWidgets` (fake async → hangs); prepare data in
  `setUp`. `pumpTestApp` auto-unmounts the app on teardown.
- Scroll lists with `scrollable: pageScrollable()` + `ensureVisible`. On
  full-screen pages (settings) or detail pages, restrict the scrollable to the
  page (`find.descendant(of: find.byType(Page), matching: Scrollable)`) –
  the shell tabs underneath stay alive.
- Animations that never stop (progress indicators) make `pumpAndSettle`
  time out – don't show them while a dialog waits for the user.
- Always run with a timeout: `flutter test --timeout 60s`.

## Active workout (lib/features/workout/)

- Only ONE running session (`ended_at IS NULL`); "Heute" shows
  "Training fortsetzen" → crash recovery. `WorkoutActions` (keepAlive!) holds
  all actions; every edit is written to the DB immediately.
- Adding an exercise prefills last time's working sets as OPEN sets
  (`completed_at = NULL`); ticking a set completes it and starts the rest timer
  (`RestTimer`, defined by its end time; default `kDefaultRestSeconds` = 90).
- Finishing discards open sets; a session without completed sets is deleted.
- PR celebration: completing a working set calls
  `ProgressRepository.bestBefore` (same Epley SQL rule) and
  `newRecords` (`domain/calculations/records.dart`: weight / e1RM records,
  never for the first ever set). New records go to
  `recordCelebrationProvider`; `RecordCelebrationOverlay` on the workout
  page shows banner + confetti (own painter, no package) for
  `kCelebrationDuration`, tap dismisses, haptic feedback.
- Rest notifications (phase 9): `RestNotificationSync` (wraps the router in
  `app.dart`) hands a running rest to the system while the app is hidden
  (`AppLifecycleListener` onHide/onShow, `restNotificationTime` in
  `workout_logic.dart`): `RestNotifications` (`core/platform`, Android
  channel `gym_tracker/rest_timer`, no-op on Windows). Android
  (`RestTimerNotifications.kt`): silent countdown notification (system
  chronometer) + exact alarm → `RestAlarmReceiver` posts "Pause vorbei"
  (sound + vibration); both removed when the app is visible again.
  `USE_EXACT_ALARM` is fine because the app is not on Google Play.
  Permission (Android 13+) is requested at the first rest of an app run;
  setting `UserPreferences.restNotifications` (default on).
- `UserPreferences.restTimerEnabled` (default on): off = ticking a set
  starts no rest timer at all (user times rests themselves), so also no
  notifications; the settings then hide rest time + notification switch.
- Time: `clockProvider` / `clockTickProvider` (1 s ticks). Tests override both
  (`TestEnv.clock`, finite tick stream) – never use `DateTime.now()` in
  features.

## Plans (lib/features/plans/)

- `PlanRepository`: plans → days (ordered by `position`) → plan exercises
  (ordered, with targets: sets, optional reps/weight, rest seconds).
  Deleting a plan cascades; sessions keep their sets (`plan_day_id` → NULL).
- Reorder via `ReorderableListView` + drag handle, `onReorderItem` (final
  index) + `reorderList` from `domain/plans/plan_logic.dart`.
- Starting a day (`startPlanDayWorkout`): prefill with `planPrefill`
  (target ?? last time ?? default); rest timer uses the plan's rest seconds.
  If a workout is already running, the user is offered to resume it instead.
- Workout page shows "Training – <Tag>" and a "Ziel: …" line per exercise.

## Calendar (lib/features/calendar/)

- `ScheduleRepository` (scheduled_workouts: day, optional time in minutes,
  optional plan day, note). `WorkoutRepository.watchSessionOverviewsBetween`
  aggregates working sets/volume per session in SQL.
- `calendarEventsProvider(from, to)` loads one month grid
  (`calendarGridRange`, 6 weeks from Monday) and groups by day;
  markers via `dayMarkers` (completed / planned / missed). A plan counts as
  done if a finished session exists that day (same plan day if linked).
- **table_calendar is used without its header** (`headerVisible: false`):
  its header uses the legacy `flutter/material` widgets, which don't see the
  `material_ui` theme. Header, markers and colours are our own. It works with
  UTC dates → convert with `DateTime(y, m, d)` before using them.
- Performed sessions open `AppRoutes.session(id)` (read-only, deletable).
- Two-pane layout from `Breakpoints.expanded` (840).
- Counts in UI text: `formatCount` / `formatSetCount` / `formatExerciseCount`
  (singular for 1).

## Today (lib/features/today/)

- `todayProvider` = local midnight derived from `clockTickProvider` (switches
  at midnight, notifies only on day change). Heatmap input:
  `ProgressRepository.watchTrainedMusclesOn(today)` →
  `muscleHeatmapIntensity` (counts the running workout live).
- Day totals via `summarizeDay` (running session counts until now), muscle
  chips via `rankMuscleLoad`, legend `MuscleIntensityLegend`.
- Planned trainings start via `startScheduledWorkout` (shared with the
  calendar).

## UI gotchas

- Shared helpers in `lib/widgets/`: `showConfirmDialog` (yes/no dialogs),
  `asyncDetailPage` (loading / error / "nicht gefunden" for detail pages),
  `showTextPrompt`, chart look `chart_style.dart` (`chartGrid`,
  `chartTitles`, `chartTouch`, `chartTooltip`), `MuscleColorBar`.

- **Every `FloatingActionButton` needs `heroTag: null`**: all shell tabs stay
  alive in one route and Flutter also collects heroes of nested navigators
  → "multiple heroes that share the same tag" when pushing a page.
  Regression test in `test/widgets/app_shell_test.dart`.
- Tests tap navigation tabs with `tapTab(tester, label)` (labels like
  "Übungen" also appear in page content).
- Windows builds share `windows/flutter/ephemeral` and `build/`: never run
  two builds at once (integration tests only with `--concurrency=1`, no
  `flutter build`/`run` while another one is running). The debug
  `gym_tracker.exe` must not be running while integration tests build
  (LNK1168).
- "C1083 ... cpp_client_wrapper/*.cc: No such file" = `windows/flutter/
  ephemeral/cpp_client_wrapper` was emptied (parallel/interrupted builds or
  outside tools) while Flutter still considers it up to date → delete
  `windows/flutter/ephemeral` and `.dart_tool/flutter_build`, then build
  again (`flutter clean && flutter pub get` also works, but is slower).

## Exercise guides & video links

- Guides are static app content in `assets/seed/exercise_guides.json`
  (`{"version":1,"guides":{<seed_key>:{steps,tips,mistakes}}}`), NOT in the
  DB → better texts ship with app updates, no migration. Parsed by
  `parseExerciseGuides` (`domain/exercises/exercise_guide.dart`), loaded once
  by `exerciseGuidesProvider` (keepAlive). A test checks that every seed key
  has a complete guide; new seed exercises need a guide.
- `ExerciseGuideSection` on the detail page: steps, tips, common mistakes,
  "Videos auf YouTube suchen" (`youtubeSearchUri`: search, never fixed video
  ids) and, for custom exercises, "Eigenes Video" (`exercises.video_url`,
  schema v2). Links open via `UrlOpener` (`core/platform/url_opener.dart`,
  url_launcher, external app). Android needs the `<queries>` VIEW/https entry
  in the manifest.
- `normalizeVideoUrl`: empty → null, adds `https://`, only http(s) with a
  host; used by the repository, the edit form and the backup import.

## Settings & backup (lib/features/settings/)

- `SettingsPage` at `AppRoutes.settings` (full-screen, gear icon on
  "Heute"): theme, default rest time, heatmap threshold, backup, licences.
- `UserPreferences` (`domain/settings/preferences.dart`) stored as key/value
  text in `app_settings` (schema v2) via `SettingsRepository`;
  `preferencesProvider` (keepAlive stream). Invalid stored values fall back
  to defaults. Enum `AppThemeMode` is stored by name (labels may change).
- Backup file = JSON, `domain/backup/backup_models.dart` (freezed + json):
  `format: gym_tracker_backup`, `version` (FILE format, `kBackupFormatVersion`;
  bump on structural changes and keep reading old versions), `schemaVersion`,
  local ISO dates. Ids in the file only link records and are remapped on
  import. `decodeBackup` validates (format, newer version, references) and
  throws `BackupFormatException` with a German message.
- `BackupRepository.importAll` replaces ALL user data in one transaction
  (all or nothing): built-ins matched by `seedKey` and updated, custom
  exercises/plans/schedule/sessions/settings replaced.
- `BackupService`: file dialogs via `BackupFiles` (`core/platform`,
  file_picker), import blocked while a workout runs, automatic safety copy
  `<appData>/backups/vor-import_<timestamp>.json` before every import (newest
  `kSafetyBackupsToKeep` = 5 kept).
- New tables/columns must be added to the backup models, export, import and
  `test/data/backup_sample.dart` (round-trip test compares everything).
- Tests: `TestEnv` provides `backupFiles` (fake dialogs), `urlOpener`
  (records links), `dataDir` (temp dir). Real file IO inside `testWidgets`
  needs `tester.runAsync` (see `settings_test.dart`).

## App icons (lib/widgets/app_icon/, phase 9)

- Designs are code: `AppIconPainter` draws each `AppIconStyle`
  (`domain/settings/app_icon_style.dart`) on the 108 × 108 adaptive-icon
  grid (foreground inside the central safe zone). The same painter renders
  the in-app previews (`AppIconPreview`).
- Launcher files are GENERATED: `flutter test tool/generate_app_icons_test.dart`
  writes `res/mipmap-*/ic_launcher_<style>[_foreground|_background].png`,
  `mipmap-anydpi-v26/ic_launcher_<style>.xml` (adaptive + monochrome) and
  `windows/runner/resources/app_icon.ico` (default style). Never edit them by
  hand.
- Switching (Android only): one `<activity-alias android:name=".Icon<Name>">`
  per style; `MainActivity` has NO launcher intent filter. The channel
  `gym_tracker/app_icon` (`MainActivity.setLauncherIcon`) enables the wanted
  alias and disables the others (DONT_KILL_APP). `AppIconSwitcher`
  (`core/platform`) is a no-op on Windows. The setting is
  `UserPreferences.appIcon`; `GymTrackerApp` applies it whenever it changes
  (also after a backup restore).
- Default = `AppIconStyle.defaultStyle` (progress): must match the enabled
  alias in the manifest and `DEFAULT_ICON` in Kotlin
  (`test/widgets/app_icon_test.dart` checks this). Never rename styles.
  `AppIconStyle.selectable` = icons offered in the settings (in order).
  The muscle-map icon was dropped (user decision 2026-12-17); a stored
  unknown icon name falls back to the default.

## Progress (lib/features/progress/)

- Per exercise: weekly chart (`ProgressChart`, fl_chart `LineChart` – only
  the line chart; fl_chart's candlestick chart uses legacy material `Theme`).
  Metrics `ProgressMetric` (e1RM / max weight / volume), ranges
  `ProgressRange`. `chartPoints` puts x on a real week scale (gaps stay
  visible) and flags new records (`newRecordFlags`, amber dots).
- `ProgressSelection` (keepAlive) holds exercise/range/metric; the exercise
  detail page preselects its exercise and jumps to the tab.
- `domain/calculations/strength_estimate.dart`: personal 1RM estimate
  (`estimatePersonalOneRepMax`: last 8 weeks, prefer ≤ 10 reps, best Epley
  value), inverse Epley `weightForReps` (12 reps ≈ 71 % 1RM), rounding to
  2,5 kg (`roundToStep`). Shown with formula explanation in
  `StrengthEstimateCard` (also on the exercise detail page).
- The tab has two views (`ProgressView`, in `ProgressSelection`):
  "Übersicht" (default, `DashboardView`) and "Pro Übung" (charts).
  `selectExercise` switches to "Pro Übung". Dashboard: range
  (`dashboardRangeProvider`), week streak (`weekStreak`: running week does
  not break it), totals of finished sessions (`summarizeTrainings`),
  trainings per week (`sessionsPerWeek`, own bars, no fl_chart), sets per
  muscle (`setsPerMuscle`: primary 1, secondary 0.5) from
  `ProgressRepository.watchExerciseUsage` (SQL), `topExercises`. Pure
  functions in `domain/stats/dashboard.dart`.
- Widget-test screenshots draw elevation shadows as black outlines
  (`debugDisableShadows`) – not a bug in the app.
- History shows every set plainly ("1.  10 × 60 kg", warm-ups "A").
- Avoid glyphs like "→" in UI text (missing in the bundled fonts).

## "Enjoyer" titles (phase 10)

- Card `enjoyerCard` in the "Übersicht" view (below the streak), period =
  dashboard range. `analyzeEnjoyer` (`domain/stats/enjoyer.dart`) takes the
  finished sessions in range, `setsPerMuscle` and the exercise usage:
  favourite muscle = most weighted sets ("Bizeps Enjoyer", share in %),
  favourite exercise = `topExercises` order (sessions, then sets);
  tapping it opens its chart.
- No title below `kEnjoyerMinSessions` (3) finished trainings in the period
  ("Noch N Trainings …", `enjoyerPending`). Exact ties share the title
  ("Brust & Bizeps Enjoyer", max `kEnjoyerMaxTied` = 2).
- Short names: `enjoyerMuscleName` (e.g. Trapez, Schulter),
  `enjoyerExerciseName` drops a trailing "(…)".

## Planned for phase 9: distribution to friends (user decision 2026-12-17)

Plan only, and the signing key comes LAST: only when the app is complete
or the user says so (user decision 2026-12-17). No Google Play; friends install from GitHub without the user
touching their phones. The repo will be made PUBLIC.
- Release signing key (own keystore, NOT in the repo; `key.properties`
  git-ignored). All versions must use the same key, otherwise updates fail
  (uninstall = data loss without backup). User must back the key up.
- Release APK for arm64 only (`--split-per-abi` / `--target-platform
  android-arm64`, ~20–25 MB instead of 64 MB); version in `pubspec.yaml`.
- GitHub Releases: tag `vX.Y.Z` → GitHub Actions workflow builds the
  signed APK (keystore as encrypted secrets) and attaches it to the release.
- Updates for friends via **Obtainium** (open-source app that watches the
  GitHub releases and offers updates).
- No in-app update check for now (app stays offline).
- Google developer verification (checked 2026-12-17): rolls out from
  30.09.2026 in select regions, globally in 2027. Free "limited
  distribution" account for hobbyists = up to 20 devices, no ID/fee
  (friends accept an invitation). Revisit before 2027.
- DONE 2026-12-17: release keystore `C:\Users\Alexa\GymTracker-Schluessel\
  gym-tracker-release.jks` (alias `gymtracker`, password in LIESMICH.txt
  there, user backs it up; cert SHA-256 b145e37b…825a). `android/
  key.properties` (git-ignored) points to it; `build.gradle.kts` signs
  release builds with it, falls back to the debug key without it.
  `.github/workflows/release.yml`: tag `vX.Y.Z` (must match pubspec
  version) -> analyze, test, signed arm64 APK `gym-tracker-vX.Y.Z.apk`
  attached to the GitHub release; refuses debug-signed APKs. Secrets:
  ANDROID_KEYSTORE_BASE64, ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS.
  Release = bump `version:` in pubspec AND `kAppVersion`
  (`core/constants/app_info.dart`, shown in settings "Version …" with a
  link to the GitHub releases; `test/core/app_info_test.dart` fails if
  they differ, which blocks the release workflow), commit, tag, push tag.
- When the time comes, give the user a DETAILED step-by-step guide (German):
  creating/backing up the keystore, GitHub secrets, making the repo public,
  publishing a release, and a short guide for friends (download APK, allow
  unknown sources, Play Protect, Obtainium setup).

## Share training as image (phase 11, lib/features/share/)

- `summarizeTrainingForShare` (`domain/share/training_share.dart`): title
  (plan day or "Training"), duration, working sets, volume, exercises with
  `bestSetOf` (highest e1RM; bodyweight: most reps), records of the session
  (`sessionRecords`, same rules as `newRecords`, compared with
  `ProgressRepository.bestBeforeSession` = sessions that STARTED EARLIER),
  `recordLines` (one line per exercise, max `kShareMaxRecordLines`),
  max `kShareMaxExercises` exercises ("+ N").
- `TrainingShareCard`: fixed 360 logical px, always light theme, rendered
  with `kSharePixelRatio` 3 → 1080 px PNG via `RepaintBoundary.toImage` on
  `ShareTrainingPage` (`AppRoutes.shareSession(id)`, full-screen preview +
  "Teilen"). Muscle map is laid out at 300 px (front + back side by side,
  needs ≥ `kMuscleMapSideBySideMinWidth`) and scaled down with FittedBox.
- `ImageSharer` (`core/platform`): Android `ImageShare.kt` (channel
  `gym_tracker/share`) writes `cache/shared/<file>` (only the latest kept)
  and opens the system share sheet via FileProvider
  (`${applicationId}.share`, `res/xml/share_paths.xml`, androidx.core);
  Windows: "Bild speichern" dialog (file_picker). No new pub package.
- Entry points: dialog "Training gespeichert" after finishing (shown on
  "Heute" via the root navigator – the workout page switches to "Kein
  laufendes Training"), button `shareToday` on "Heute" (latest finished
  training), share icon `shareSession` on the session detail page.
- Tests: `TestEnv.imageSharer` (`FakeImageSharer`, records PNGs); rendering
  needs `tester.runAsync` polling (see `test/features/share/share_test.dart`).
- Phone testing (privacy, user requirement): only check that the Android
  share sheet opens (adb `dumpsys activity`, no screenshots while the sheet
  or a messenger is visible), close it with Back; never send anything,
  never read contacts/chats. The user does the real WhatsApp test.
- Statistics image: share icon `shareStats` in the progress app bar (only
  in "Übersicht") → `ShareStatsPage` (`AppRoutes.shareStats`, own range
  selector = `dashboardRangeProvider`) with `StatsShareCard` (totals,
  streak, badges, Enjoyer, muscle map from `muscleIntensities`, top
  exercises, trainings per week). Data: `computeDashboardStats`
  (`domain/stats/dashboard_stats.dart`, also used by `DashboardView`) via
  `dashboardStatsProvider` (no family: keeps the old values while a new
  range loads).
- Shared pieces: `SharePreview` (preview, PNG rendering, "Teilen" button,
  `kShareCardWidth`/`kSharePixelRatio`) and `share_card_parts.dart`
  (`ShareCardFrame`, `ShareCardHeader`, `ShareStat`). New share images
  reuse them. README shows `teilen_bild.png` and `statistik_bild.png`.

## Onboarding & plan templates (phase 12)

- `OnboardingGate` (wraps the router in `app.dart`, outside
  `RestNotificationSync`) checks once per app run, when the preferences are
  loaded: `UserPreferences.onboardingDone` false → `router.go(AppRoutes.
  welcome)`, unless `SettingsRepository.hasUserData()` (plans or sessions:
  update from an older version, restored backup) → flag set silently.
- `WelcomePage` (full-screen): 3 pages (features, privacy + backup hint,
  start choice: template / own plan / "Ohne Plan loslegen"); "Überspringen"
  and every choice set the flag (`SettingsRepository.update`). Reopened via
  settings "Einführung ansehen".
- Templates are static app content: `kPlanTemplates`
  (`domain/plans/plan_templates.dart`, exercises by seed key; a test checks
  the keys). `PlanRepository.createPlanFromTemplate` copies days/exercises/
  targets (no weights) in one transaction, skips missing exercises.
  `PlanTemplatesPage` at `AppRoutes.planTemplates` (`/plans/templates`,
  before `:planId`); entry points: plans app bar icon, empty plans page,
  welcome page.
- Tests: `createTestEnv` stores `onboarding_done = true`; onboarding tests
  delete that row in `setUp` (`test/features/onboarding/`).

## Training aids (phase 13)

- Pure logic in `domain/training/training_aids.dart`: `weightStepFor`
  (barbell/EZ/cable 2,5 kg, dumbbell 2, machine 5, kettlebell 4),
  `suggestProgression` (double progression on last time's top weight: all
  reps done → +1 step, otherwise same weight + 1 rep; bodyweight → +1 rep),
  `warmupSets` (bar: bar×10, 50 %×8, 70 %×5, 85 %×3; others 50 %×10,
  75 %×5; rounded down, duplicates/≥ working weight dropped),
  `plateBreakdown` (greedy per side, `kStandardPlates`), `kRpeOptions`.
- Workout card: line "Vorschlag: …" + "Übernehmen" (`applySuggestion`,
  changes only OPEN working sets), exercise menu (`exerciseMenu_<id>`):
  "Aufwärmsätze" (inserted as open warm-ups BEFORE the sets,
  `WorkoutRepository.insertWarmupSets` renumbers), "Scheibenrechner"
  (barbell/EZ only). Long-press on the set number → RPE sheet (`sets.rpe`,
  shown as "@8"; also in session detail and history). Training note via
  the page menu (`workout_sessions.note`). No schema change was needed.

## Body data (phase 14, lib/features/body/)

- Table `body_measurements` (schema v3): one value per day and metric
  (unique `date, metric`), `metric` = `BodyMetric.name` (never rename).
  `BodyRepository.saveDay(day, {metric: value or null})`: value = upsert,
  null = delete, missing = untouched.
- Pure logic in `domain/body/body_metrics.dart`: `BodyMetric` (label, unit,
  plausible range), `parseBodyValue` (comma/dot, 1 decimal, range check),
  `bodySeries`, `latestPerMetric`, `bodyChange` (vs. last value 30 days
  before the latest), `movingAverage` (7 days, drawn for weight from 5
  entries), `bodyEntriesByDay`.
- UI: third view "Körper" in the progress tab (`ProgressView.body`;
  segment icons only from `Breakpoints.compact`, otherwise "Pro Übung"
  wraps): latest value + change, metric chips (weight + metrics with
  data), range (`ProgressRange`, `BodySelection` keepAlive), `BodyChart`
  (fl_chart line, x = days), history by day (tap = edit).
  `showMeasurementSheet` edits all metrics of one day (weight, body fat,
  circumferences in an expansion tile, "Tag löschen").
- Backup format v2 (`bodyMeasurements`, v1 files still readable); import
  replaces them. Progress photos were dropped (user decision 2026-12-17).
- Widget tests: unfocus text fields before `ensureVisible` on sheet
  buttons (a focused field scrolls itself back into view).

## Achievements (phase 15, lib/features/achievements/)

- DERIVED, never stored: `evaluateAchievements`
  (`domain/achievements/achievements.dart`, pure) replays all finished
  sessions chronologically → no table, no migration, backup-safe, old
  trainings count. Unlock date = `startedAt` of the session that reached
  the tier. Input via `AchievementRepository.load/watchInput` (working sets,
  seed keys, primary muscles, body weight, scheduled workouts);
  `achievementsProvider` (keepAlive).
- `kAchievements`: 25 definitions / 57 tiers in 5 categories (keys are
  stable, never rename). User decisions: Frühaufsteher = started before
  10:00, Nachteule (secret) = started from 19:00, Bankdrücker 50/75/100 kg
  (seed `bench_press`). Secret badges show "???" until unlocked.
- Badge art is code: `AchievementBadgePainter`
  (`widgets/achievement_badge/`, hexagon + ribbon, tier metal rim, stars);
  per-key accent/emblems in `kAchievementLooks`.
- UI: `AchievementsCard` in "Übersicht" (latest 4, "N / M"),
  `AchievementsPage` at `AppRoutes.achievements` (`/progress/achievements`),
  detail sheet per badge. Finishing a workout shows new badges
  (`unlocksAt(statuses, session.startedAt)`) in the "Training gespeichert"
  dialog (`NewBadgesList`).

## Recovery, weekly goals, reminders (phase 15, rest)

- Recovery (`domain/recovery/recovery.dart`): per (session, exercise)
  `ExerciseLoad` (`ProgressRepository.watchExerciseLoadsSince`, SQL);
  initial fatigue = min(sets × (primary 1 / secondary 0.5) / 6, 1), fades
  linearly over 72 h (large muscles `kLargeMuscles`) or 48 h; sum capped
  at 1. Ready below 0.25 (`readyAt` in 15-min steps), tired from 0.6.
  `groupRecovery` per `kMuscleGroups` (`domain/muscles/muscle_groups.dart`,
  shared with the Allrounder badge). `recoveryProvider` uses
  `quarterHourProvider` (no per-second rebuilds).
- "Heute": the heatmap card has a segment "Heute trainiert" / "Erholung"
  (`todayMapSelectionProvider`, null = auto: recovery while nothing was
  trained today). Times via `formatReadyAt` ("morgen 18 Uhr").
- Weekly goals (`domain/goals/weekly_goals.dart`): settings
  `weeklyTrainingGoal` (default 3, 0 = off) and `weeklySetGoal` (default
  off) per muscle group (`setsPerMuscleGroup`: an exercise counts once per
  group, 1 if a group muscle is primary, 0.5 if only secondary).
  `_WeeklyGoalCard` on "Heute" (week days, bars, "Wochenziel geschafft!").
- Reminders (`domain/reminders/training_reminders.dart`): pending list =
  planned trainings of the next 14 days that are not done and lie in the
  future (time − `reminderLeadMinutes`, days without time at
  `reminderHour`), max 20. `ReminderSync` (wraps the router in `app.dart`)
  hands every change of `pendingRemindersProvider` to `ReminderScheduler`
  (`core/platform`, channel `gym_tracker/reminders`, no-op on Windows).
  Android `TrainingReminders.kt`: stores the list in SharedPreferences,
  exact alarms, `TrainingReminderReceiver` posts the notification
  (channel "Trainingserinnerungen"), `TrainingReminderBootReceiver`
  restores alarms after reboot / app update. Tests: `TestEnv.reminders`.
- Gotcha: a top-level function with the same name as a freezed field
  (`trainingReminders`) shadows the field inside the class – import with
  `show` in `preferences.dart`.

## Timed exercises (phase 16, time/cardio only)

- `ExerciseTracking` (`domain/exercises/tracking.dart`, stored by name in
  `exercises.tracking`, schema v4, never rename): `weightReps` (default),
  `duration` (plank, wall sit, dead hang …) and `cardio` (running, cycling,
  rowing, elliptical, stepper: duration + optional km). Seed field
  `"tracking"`; custom exercises choose it at creation only (fixed
  afterwards, logged sets depend on it).
- Timed sets: `set_entries.duration_seconds` / `distance_meters`, reps
  and weight are 0 (no volume/1RM). A timed set ALWAYS has a duration
  (`SetValues` prefill: last time ?? plan `targetDurationSeconds` ??
  `defaultDurationSeconds`: 30 s hold, 20 min cardio).
  `formatSetEntry` / `formatSetDuration` / `formatDistance` for display,
  `parseDurationInput` ("1:30", "1:05:00", plain number = s for holds,
  min for cardio), `parseDistanceInput` (km).
- Before v4 plank/side plank were logged as "reps = seconds":
  migration (and import of backup files < v3) runs
  `AppDatabase.syncSeedTracking` + `convertLegacyTimedSets` (reps and plan
  target reps move into the duration). Data steps run after ALL schema
  steps (`from < 4 && to >= 4`).
- Workout: `TimedSetRow` (duration field + stopwatch, km for cardio);
  `SetStopwatchController` (keepAlive, one stopwatch, defined by its
  start time). Start ends a running rest; stop saves the duration and
  ticks the set (records, rest timer). No progression suggestion, warm-up
  or plate calculator for timed exercises.
- Records: `newTimedRecords` (longest duration, farthest distance; same
  rules as `newRecords`). Progress metrics per tracking
  (`ProgressMetric.forTracking`), chart axis/tooltip via
  `formatProgressValue`. Backup format v3.

## Training extras (phase 17)

- Settings section "Extras im Training" (`UserPreferences`): `setEffort`,
  `trainingAdvice`, `oppositeExercise` (default on), `oneSided` (default
  OFF). Off = controls hidden, stored data stays.
- Search: `searchExercises` (`domain/exercises/exercise_search.dart`): every
  word must match name, muscle, equipment or `kExerciseAliases` (by seed
  key); typo tolerance only if nothing matches exactly. Used by the library
  and the picker sheet (workout + plans): filter chips, recent exercises,
  "als eigene Übung anlegen" (`ExerciseEditPage.popWithId`).
- Two-direction machines are two exercises: `kOppositeExercises`; card
  button "Gegenrichtung" inserts the partner directly below.
- One-sided: `set_entries.side` (`TrainedSide`, stored by name, null = both;
  schema v5, backup format v4). A one-sided set counts half in statistics,
  recovery and goals; records compare only one-sided with one-sided sets.
  `MuscleMap.oneSided` colours one half (front view is mirrored). Charts and
  the recovery map do not split by side.
- Smileys: `SetEffort` (`domain/training/effort.dart`) is stored as RPE
  7 / 8.5 / 10. `suggestProgression(useEffort:)` is the single rule for the
  next suggestion and the advice in "Training gespeichert"
  (`adviceAfterTraining`): less weight only from `kMissedRepsForLessWeight`
  (2) missing reps with a hard set.
- **Debug builds on Android are a separate app** "Gym Tracker Test"
  (`applicationIdSuffix ".dev"`): phone tests never touch the released app
  or its data. Class names use the namespace, not `packageName`.
- `.vscode/settings.json` turns off the Java extension's Gradle import (it
  fails on Flutter's `integration_test` plugin project; builds are fine).

## README & screenshots

- `README.md` (German) shows `docs/screenshots/*.png`. They are GENERATED
  from the real app with demo data (never personal data):
  `flutter test tool/generate_screenshots_test.dart` (390 × 844, 2.5×,
  Roboto from the Flutter SDK, real shadows). Rerun after visible UI
  changes; adjust the demo data in `_seedDemo`.

## Performance rules (target: mid-range phone, 60 fps)

- `const` constructors wherever possible; lists only via `ListView.builder`/slivers.
- Open the DB in a background isolate (`NativeDatabase.createInBackground`);
  indexes on `session_id`, `exercise_id`, `date`.
- MuscleMap: parse SVG paths **once** and cache; only recolor on change;
  wrap in `RepaintBoundary`.
- Charts: aggregate in SQL (per week); never hand thousands of points to fl_chart.
- No heavy work in `build()`. Verify with `flutter run --profile`.

## Domain constants

- Today heatmap: per muscle, each distinct exercise today: primary = 1 pt,
  secondary = 0.5 pt; intensity = `min(points / threshold, 1.0)`. Threshold
  default 3, user setting (`heatmapSaturation`, 2–5).
- 1RM (Epley): `w * (1 + reps / 30)`, but **1 rep → 1RM = weight** (user
  decision). Volume: Σ reps × weight.
- Units: kg (lbs later), durations in seconds, distances in metres.

## Phases

Done ✅: 0. Setup · 1. Data model + drift + seed + domain logic ·
2. MuscleMap + SVG + exercise library · 3. Active workout + rest timer ·
4. Plans · 5. Calendar · 6. Progress charts · 7. Today overview + heatmap ·
8. Settings, backup, exercise guides · 10. "Enjoyer" analysis ·
11. Share training as image · 12. Onboarding & templates ·
13. Training aids · 14. Body data · 15. Recovery & motivation
(achievements, recovery map, weekly goals, reminders) · 16. Timed and
cardio exercises (stopwatch, duration, distance) · 17. Training extras
(search, two-direction machines, one-sided sets, smileys + advice).
Also done (between phases): PR celebration, statistics dashboard,
selectable app icons, rest notifications, rest timer switch, statistics
share image, app version in settings, README with
generated screenshots, MIT license.

9. Android build, icon, notifications – IN PROGRESS. Still open:
   - Phone test of rest notifications (user taps "Zulassen"). The rest
     timer switch was tested by the user; performance is fine (user,
     2026-12-17, no profiling needed); the muscle-map icon was dropped.
   - Distribution (see "Planned for phase 9: distribution"): signing key,
     arm64 APK, GitHub Actions release, Obtainium – LAST, only when the app
     is complete or the user says so.

Proposed next phases (suggestions 2026-12-17, NOT confirmed – agree on
scope/order with the user before starting):

Later (agreed 2026-12-17): supersets/circuits; lbs as a GLOBAL switch
(storage stays kg, display/input converted, 45-lb bar, 5-lb steps).
18. Data & integration – CSV export, home-screen widget (today/streak),
    Health Connect, optional English UI for international friends.
