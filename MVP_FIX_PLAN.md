# MVP Fix, Cleanup & Production Readiness Plan (`md_editor`)

**Repository:** `tomeshmandle-collab/md-file-reader-app`  
**Baseline Commit:** `8df25ab` (`Remove unsupported Kotlin compiler block`)  
**Created:** 2026-12-25  
**Purpose:** Single source of truth tracking every bug, launch blocker, architectural flaw, dead code item, dependency change, tool requirement, and verification step across conversations until the Android MVP is 100% working and verified.

---

## 0. Current Baseline & Environment Audit

### Progress Overview
| Phase | Scope | Status |
|---|---|---|
| **Phase 1** | Build, Gradle, Kotlin & Android Launch Fixes | `[x] Done` |
| **Phase 2** | App Identity, Manifest, Permissions & Startup Lifecycle | `[x] Done` |
| **Phase 3** | Offline Font Assets & `pubspec.yaml` Dependency Cleanup | `[x] Done` |
| **Phase 4** | File Picker (SAF), UTF-8 Reading & Save-as-Copy Overhaul | `[ ] Not Started` |
| **Phase 5** | UI/UX, Markdown Rendering, State Safety & Code Quality | `[ ] Not Started` |
| **Phase 6** | Automated Tests, CI/CD Workflow & Documentation | `[ ] Not Started` |
| **Phase 7** | End-to-End Verification, APK Build & Device Smoke Test | `[ ] Not Started` |

### Baseline Tooling & Check Results
- **Cloud VM Environment (verified):**
  - Flutter: `3.50.0` (stable) / Dart `3.14.0` (`/opt/flutter/bin/flutter`)
  - Java: `OpenJDK 21.0.13` (`/usr/bin/java`)
  - Android SDK: `/opt/android-sdk` — platforms `android-34`, `android-35`, `android-36`; build-tools `33.0.2`, `34.0.0`, `35.0.0`; `adb` installed
- **GitHub Actions CI (`.github/workflows/build-apk.yml`):**
  - Java `17` (Temurin) + Flutter `3.24.5` (stable)
  - Currently runs `flutter pub get` -> `flutter build apk --release` (no `analyze`, no `test`).
- **Baseline `flutter analyze`:** **10 issues** (`1` warning: `unused_field`, `9` infos: `depend_on_referenced_packages`, `withOpacity` deprecated, Flutter 3.50 `material_ui` deprecation notice).
- **Baseline `flutter test`:** **FAILS** (`test/widget_test.dart` is still the default Flutter counter smoke test).
- **Local PC Requirements:** **None required** to edit, test, or compile APKs (all processing happens in this cloud VM and GitHub Actions). You only download and install the resulting `.apk` on your Android phone. *(Optional: `adb` locally only if pulling live USB crash logs via `adb logcat`.)*

---

## 1. Tools, Assets & Dependencies Plan (Install / Update / Remove & When)

### A. Cloud VM / Build Toolchain Changes
| Item | Current State | Required Action | When |
|---|---|---|---|
| Flutter SDK (`3.50.0`), Dart (`3.14.0`), Android SDK (`34`–`36`), `adb` | Installed on VM | Keep; no manual install needed | Already ready |
| Gradle Wrapper (`android/gradle/wrapper/gradle-wrapper.properties`) | `gradle-9.5.0-all.zip` (updated from `8.4`) | Supports **both** VM OpenJDK 21 and CI Java 17+, and meets Flutter 3.50 minimum (`>= 9.3.1`) | **Phase 1 (Done)** |
| Android Gradle Plugin & Kotlin (`android/settings.gradle.kts`) | AGP `9.3.1`, Kotlin `2.4.20` (updated from `8.3.2` / `1.9.24`) | Matches Gradle `9.5.0` and Flutter 3.50 minimums (`AGP >= 9.1.1`, `KGP >= 2.4.10`) | **Phase 1 (Done)** |
| JetBrains Mono `.ttf` font files | Bundled (`JetBrainsMono-Regular.ttf`, `JetBrainsMono-Bold.ttf`, `OFL.txt`) in `assets/fonts/` | Declared under `flutter: fonts:` as `'JetBrainsMono'`; `google_fonts` removed | **Phase 3 (Done)** |
| GitHub Actions Flutter version (`.github/workflows/build-apk.yml`) | Pinned to `3.24.5` | Align to `3.50.0` (or latest stable) and Java `17` or `21` consistently with Gradle/AGP | **Phase 6** |
| Release Keystore (`android/key.properties` + `.jks`) | Debug signing used for release | Optional for personal sideloading; required before Play Store / public distribution (store via GitHub Secrets, never commit) | **Phase 6/7 (optional)** |

### B. `pubspec.yaml` Dependency Changes
| Package | Current | Action | Phase | Reason |
|---|---|---|---|---|
| `flutter_markdown` | `^0.7.3+1` | **Remove & replace** with `flutter_markdown_plus` | **Phase 3** | `flutter_markdown` is officially discontinued (`flutter pub` warning) |
| `markdown` | Implicit transitive import | **Add explicitly** (`^7.3.0`) | **Phase 3** | Imported directly in `lib/screens/reader_screen.dart:8` (`depend_on_referenced_packages`) |
| `path` | Not declared | **Add explicitly** (`^1.9.0`) | **Phase 3** | Replace fragile manual `lastIndexOf('/')` string slicing |
| `url_launcher` *(optional)* | Not declared | **Add** (`^6.3.0`) *or* show SnackBar/copy URL | **Phase 3 / 5** | Needed if Markdown links in Preview should open in browser |
| `google_fonts` | `^6.2.1` | **Remove** | **Phase 3** | Fails offline / in release APK without `INTERNET` permission |
| `permission_handler` | `^11.3.0` | **Remove** | **Phase 3** | `Permission.storage` breaks Android 13+; unneeded when using SAF |
| `cupertino_icons` | `^1.0.6` | **Remove** | **Phase 3** | Unused; app is Android-only Material Design |
| `file_picker` | `^8.0.0` | **Upgrade** (to compatible version supporting `saveFile` cleanly) | **Phase 3** | Needed for SAF `pickFiles` and `saveFile` |
| `flutter_highlight` | `^0.7.0` | **Keep** | — | Code block syntax highlighting |
| `highlight` | `^0.7.0` | **Keep** | — | Language grammars |
| `path_provider` | `^2.1.3` | **Keep** | — | Fallback directory when SAF `saveFile` isn't used or fails |
| `shared_preferences` | `^2.2.3` | **Keep** | — | Theme & recent files persistence |
| `flutter_lints` | `^3.0.0` | **Upgrade** (`^5.0.0` or keep compatible) | **Phase 3** | Clean lint checks on modern Flutter |

---

## 2. Complete Dead Code, Unused Files & Bloat Removal List

Every item below must be removed or replaced during the listed phase:

| # | Item / Symbol | Location | Why Remove / Delete | Phase |
|---|---|---|---|---|
| 1 | `android/app/build.gradle.bak` | `android/app/build.gradle.bak` | Leftover Groovy backup file committed to git | **Phase 1** |
| 2 | `MANAGE_EXTERNAL_STORAGE` permission | `android/app/src/main/AndroidManifest.xml:4` | Unneeded with SAF; causes Play Store policy rejection | **Phase 2** |
| 3 | Broad `READ_EXTERNAL_STORAGE` / `WRITE_EXTERNAL_STORAGE` | `android/app/src/main/AndroidManifest.xml:2-3` | Broken on Android 13+; unneeded with SAF (or cap at `maxSdkVersion="32"` only if legacy direct paths are kept) | **Phase 2** |
| 4 | `cupertino_icons` dependency | `pubspec.yaml:13` | Never imported; iOS-only icon pack | **Phase 3** |
| 5 | `google_fonts` dependency + all `GoogleFonts.getFont(...)` calls | `pubspec.yaml:21`, `lib/screens/reader_screen.dart:364,526,553` | Requires network unless cached/bundled; fails offline release builds | **Phase 3** |
| 6 | `permission_handler` dependency | `pubspec.yaml:18`, `home_screen.dart:4`, `reader_screen.dart:10` | Replaced completely by SAF via `file_picker` | **Phase 3** |
| 7 | `flutter_markdown` dependency | `pubspec.yaml:14` | Discontinued package; replaced by `flutter_markdown_plus` | **Phase 3** |
| 8 | `_permissionDenied` state & `_buildPermissionBanner()` | `lib/screens/home_screen.dart:22,84-112,228-292,386` | Dead flow once `Permission.storage` gate is removed | **Phase 4** |
| 9 | `_originalText` unused field | `lib/screens/reader_screen.dart:35,66` | Assigned in `_loadFile()`, never read (`unused_field` warning) — remove unless repurposed for dirty indicator | **Phase 5** |
| 10 | Unused `AppStyles.monospaceFontFamily` mismatch | `lib/core/constants.dart:32` | Defined as `'JetBrains Mono'`, never used anywhere; update to bundled font family name and actually use it | **Phase 3/5** |
| 11 | Default counter test | `test/widget_test.dart:1-31` | Template test expecting `'0'` and `'1'`; fails on real app | **Phase 6** |

---

## 3. Detailed Phased Fix & Improvement Sequence

### Phase 1 — Build, Gradle, Kotlin & Android Launch Fixes
*Goal: Eliminate every Android build/startup crash vector so the APK installs and launches cleanly on Android 10–16.*

- [x] **1.1 Re-enable Kotlin Android plugin in `android/app/build.gradle.kts`**
  - **Root cause:** `MainActivity.kt` is Kotlin, `android.builtInKotlin=false` is set in `android/gradle.properties:6`, and commit `8df25ab` removed Kotlin config without applying `id("org.jetbrains.kotlin.android")` in `android/app/build.gradle.kts:1-5`. This risks `ClassNotFoundException: MainActivity` on app launch.
  - **Fix applied:** Applied `id("org.jetbrains.kotlin.android")` in `android/app/build.gradle.kts` `plugins {}` block and configured `kotlin { compilerOptions { jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17 } }`.
- [x] **1.2 Align Gradle Wrapper, AGP, Kotlin & Java versions**
  - **Root cause:** `android/gradle/wrapper/gradle-wrapper.properties:5` uses `gradle-8.4-all.zip`, which fails under OpenJDK 21 (installed on VM) and lags Flutter 3.50 requirements (minimum Gradle `9.3.1`, AGP `9.1.1`, Kotlin `2.4.10`).
  - **Fix applied:** Updated Gradle wrapper to `9.5.0` (supports both Java 17 and Java 21), updated `com.android.application` in `android/settings.gradle.kts` to `9.3.1` and `org.jetbrains.kotlin.android` to `2.4.20`, and restored `+x` executable mode on `android/gradlew`.
- [x] **1.3 Lower Gradle JVM heap in `android/gradle.properties`**
  - **Root cause:** `org.gradle.jvmargs=-Xmx8G -XX:MaxMetaspaceSize=4G` (`android/gradle.properties:1`) can cause container OOM kills on CI or smaller machines.
  - **Fix applied:** Set `-Xmx3G -XX:MaxMetaspaceSize=1G`.
- [x] **1.4 Configure `minSdk` explicitly**
  - **Root cause:** `android/app/build.gradle.kts:22` used `flutter.minSdkVersion`; PRD requires Android 10+ (API 29+) or standard Flutter minimum (API 21/23+). Flutter 3.50 warns below API 24.
  - **Fix applied:** Set `minSdk = 24` explicitly in `android/app/build.gradle.kts` (`targetSdk = flutter.targetSdkVersion` resolves to `36 >= 34/35`).
- [x] **1.5 Delete `android/app/build.gradle.bak`**
  - Removed leftover Groovy build backup file.

**Phase 1 Verification Gate:**
- [x] `test ! -f android/app/build.gradle.bak` (backup file deleted).
- [x] `cd android && ./gradlew tasks` succeeds with exit code 0 under VM OpenJDK 21.
- [x] `flutter build apk --debug` succeeds cleanly and compiles `MainActivity.kt` into the APK (`classes*.dex` verified via `dexdump`: `Lcom/example/md_editor/MainActivity;`).

---

### Phase 2 — App Identity, Manifest, Permissions & Startup Lifecycle
*Goal: Clean app metadata, safe Android permissions, and race-free app initialization.*

- [x] **2.1 Fix `ThemeManager` async startup race (`lib/core/theme_manager.dart` & `lib/main.dart`)**
  - **Root cause:** `ThemeManager._internal()` triggered unawaited `_loadThemePreference()` during widget tree creation (`main.dart:16`). Theme could flash or behave inconsistently on cold start.
  - **Fix applied:** Converted to explicit `Future<void> init()` on `ThemeManager` and awaited `await ThemeManager().init();` in `Future<void> main()` before `runApp()`.
- [x] **2.2 Fix `AndroidManifest.xml` label & permissions (`android/app/src/main/AndroidManifest.xml`)**
  - Changed `android:label="md_editor"` to `"Offline MD Editor"`.
  - Removed `MANAGE_EXTERNAL_STORAGE`, `READ_EXTERNAL_STORAGE`, and `WRITE_EXTERNAL_STORAGE` (SAF is used exclusively via `file_picker`).
- [x] **2.3 Replace placeholder `applicationId` & `namespace` (`android/app/build.gradle.kts`, `MainActivity.kt`)**
  - Changed `com.example.md_editor` to `com.tomeshmandle.md_editor` in `android/app/build.gradle.kts` (`namespace` and `applicationId`) and moved `MainActivity.kt` to `kotlin/com/tomeshmandle/md_editor/MainActivity.kt`.
- [-] **2.4 (Optional / Recommended) Add "Open With" `.md` Intent Filter in `AndroidManifest.xml`**
  - Intentionally skipped for MVP: declaring `ACTION_VIEW` without `MainActivity` / Dart intent-URI forwarding would launch `HomeScreen` without opening the tapped file (not in PRD).

**Phase 2 Verification Gate:**
- [x] `flutter analyze` has no new errors in `main.dart` or `theme_manager.dart` (0 errors, 0 warnings).
- [x] Unit test (`test/theme_manager_test.dart`): `ThemeManager.init()` loads saved `'dark'` / `'light'` / `'system'` preference before first `build()` without throwing (4/4 tests passed).
- [x] `flutter build apk --debug` succeeds; merged manifest (`build/app/intermediates/merged_manifests/debug/processDebugManifest/AndroidManifest.xml`) confirms `MANAGE_EXTERNAL_STORAGE`/`READ_EXTERNAL_STORAGE`/`WRITE_EXTERNAL_STORAGE` are absent, `android:label="Offline MD Editor"`, `package="com.tomeshmandle.md_editor"`, and `classes*.dex` contains `Lcom/tomeshmandle/md_editor/MainActivity;`.

---

### Phase 3 — Offline Font Assets & `pubspec.yaml` Dependency Cleanup
*Goal: Make the app 100% functional offline (no runtime font downloads) and eliminate discontinued/unused packages.*

- [x] **3.1 Bundle `JetBrains Mono` font locally**
  - **Root cause:** `GoogleFonts.getFont('JetBrains Mono')` in `reader_screen.dart` fails in release APKs because `main/AndroidManifest.xml` has no `INTERNET` permission and no `.ttf` files are bundled.
  - **Fix applied:** Downloaded `assets/fonts/JetBrainsMono-Regular.ttf`, `assets/fonts/JetBrainsMono-Bold.ttf`, and `assets/fonts/OFL.txt`, and declared font family `'JetBrainsMono'` in `pubspec.yaml`.
  - Updated `AppStyles.monospaceFontFamily` in `lib/core/constants.dart:32` to `'JetBrainsMono'` and replaced all `GoogleFonts.getFont(...)` calls in `lib/screens/reader_screen.dart`.
- [x] **3.2 Clean up `pubspec.yaml` dependencies**
  - Removed `google_fonts`, `permission_handler`, `cupertino_icons` (and removed `Permission.storage`, `_permissionDenied`, `_buildPermissionBanner()` from `home_screen.dart` and `reader_screen.dart` so the app compiles cleanly without `permission_handler`).
  - Replaced `flutter_markdown` with `flutter_markdown_plus: ^1.1.0` (updated import in `reader_screen.dart`).
  - Added `markdown: ^7.3.1` and `path: ^1.9.1` explicitly.
  - Upgraded `file_picker` to `^13.6.3` (uses `FilePicker.pickFile` / `FilePicker.saveFile` and `android_file_picker 2.4.1`) and `flutter_lints` to `^5.0.0`.
  - Ran `flutter pub get` cleanly.

**Phase 3 Verification Gate:**
- [x] `flutter pub get` completes with exit code 0 and **0 discontinued package warnings**.
- [x] `rg -n "google_fonts|permission_handler|cupertino_icons|package:flutter_markdown/" lib/` returns **0 matches**.
- [x] `assets/fonts/JetBrainsMono-Regular.ttf` and `JetBrainsMono-Bold.ttf` exist and are bundled in `flutter build apk --debug` (`assets/flutter_assets/assets/fonts/JetBrainsMono-Regular.ttf` & `JetBrainsMono-Bold.ttf`).
- [x] `flutter analyze` has 0 `depend_on_referenced_packages` issues.

---

### Phase 4 — File Picker (SAF), UTF-8 Reading & Save-as-Copy Overhaul
*Goal: Make opening, reading, and saving `.md` copies work reliably on Android 10, 11, 12, 13, 14, 15, and 16.*

- [x] **4.1 Remove `Permission.storage` deadlock in `HomeScreen._openFilePicker()` (`lib/screens/home_screen.dart`)** *(completed in Phase 3 when removing `permission_handler`)*
  - **Root cause:** Android 13+ permanently denies `Permission.storage`, locking out all file access.
  - **Fix applied:** Removed `Permission.storage` checks, `_permissionDenied`, and `_buildPermissionBanner()`, invoking `FilePicker.pickFile` directly via SAF.
- [ ] **4.2 Fix `.md` file selection on Android (`lib/screens/home_screen.dart:115-118`)**
  - **Root cause:** `FileType.custom` with `allowedExtensions: ['md']` fails on Android devices lacking a registered MIME type for `.md`, hiding Markdown files in the picker.
  - **Fix:** Use `FileType.any`, check the chosen file's extension case-insensitively (`.md`, `.markdown`), and show a clear SnackBar if a non-Markdown file is selected.
- [ ] **4.3 Safe UTF-8 file reading & empty/large file handling (`lib/screens/reader_screen.dart:57-87`)**
  - **Root cause:** `file.readAsString()` throws `FormatException` on non-UTF-8 / Windows-1252 / malformed files. Also support reading from `bytes` returned by `file_picker` if `path` is unavailable.
  - **Fix:** Read bytes (`readAsBytes()`) and decode with `utf8.decode(bytes, allowMalformed: true)`.
- [ ] **4.4 Overhaul `_saveAsCopy()` (`lib/screens/reader_screen.dart:148-219`)**
  - **Root causes:**
    1. Blocked by `Permission.storage` check (returned early before `_saveToFallbackDirectory()` could even run).
    2. `file_picker` often returns a private app cache path (`.../cache/file_picker/...`), so saving to `parentDir` writes the copy into hidden app cache instead of user-accessible storage.
    3. Manual `/` vs `\` parsing instead of `package:path` (`p.dirname`, `p.basenameWithoutExtension`, `p.extension`, `p.join`).
    4. Unbounded `while (true)` loop in `_getUniqueCopyPath()`.
    5. No double-tap guard (`_isSaving`), allowing duplicate files on rapid taps.
  - **Fix:**
    - Compute suggested copy name cleanly using `package:path`: `<name>_copy.md` (with bounded auto-increment if saving to a real directory).
    - Primary save path: If the original file is in a real writable non-cache directory (not `/cache/`), try saving there with auto-increment (`_copy.md`, `_copy_1.md`, ...). Otherwise (or on `FileSystemException` / Scoped Storage restriction), invoke `FilePicker.platform.saveFile(dialogTitle: 'Save Markdown Copy', fileName: suggestedName, bytes: utf8.encode(textToSave))` so the user picks where to save via Android's native SAF Save dialog, with a fallback to app documents/downloads directory and clear feedback showing where it was saved.
    - Add `_isSaving` state + disable button while saving to prevent duplicate taps.
    - Ensure `Permission.storage` is completely gone from `_saveAsCopy()`.

**Phase 4 Verification Gate:**
- [ ] `rg -n "Permission\.storage|_permissionDenied|_buildPermissionBanner" lib/` returns **0 matches**.
- [ ] Unit tests pass for:
  - Extension validation (`.md`, `.MD`, `.markdown` accepted; `.txt`, `.pdf`, no-extension rejected).
  - Copy naming helper (`notes.md` -> `notes_copy.md` -> `notes_copy_1.md`, bounded loop cap).
  - UTF-8 decoding with malformed byte sequences (`utf8.decode(..., allowMalformed: true)` does not throw).
- [ ] `flutter analyze` passes with no new errors/warnings in `home_screen.dart` or `reader_screen.dart`.

---

### Phase 5 — UI/UX, Markdown Rendering, State Safety & Code Quality
*Goal: Polish all interactions, prevent widget lifecycle crashes, and bring `flutter analyze` to 0 issues.*

- [ ] **5.1 Dismiss keyboard when switching Edit -> Preview (`lib/screens/reader_screen.dart:241-245`)**
  - Call `_editFocusNode.unfocus()` (and `FocusScope.of(context).unfocus()`) when tapping the **Preview** pill.
- [ ] **5.2 Fix `CodeBlockBuilder` & `InlineCodeBuilder` (`lib/screens/reader_screen.dart:475-562`)**
  - Align `HighlightView` background with `AppColors.lightCodeBg` / `AppColors.darkCodeBg` (override `root` key in theme map) so code blocks don't show a mismatched two-tone inner rectangle.
  - Replace `InlineCodeBuilder`'s block-like `Container(child: Text(...))` with proper `MarkdownStyleSheet.code` styling so inline code wraps naturally inside multi-line paragraphs without layout overflow.
  - Ensure `CodeBlockBuilder` handles fenced code blocks with no language tag and trailing whitespace cleanly.
- [ ] **5.3 Handle Markdown links safely (`lib/screens/reader_screen.dart:318-347`)**
  - Add `onTapLink` to `Markdown(...)` — e.g., show a SnackBar / copy URL or open with `url_launcher` (while keeping offline-first behavior clean and crash-free).
- [ ] **5.4 Fix `mounted` guards after all `await` boundaries**
  - `lib/screens/home_screen.dart`: lines `46`, `143`, `275` (before `setState()` in `finally` / post-await).
  - `lib/screens/reader_screen.dart`: line `83` (before `setState()` in `finally`).
- [ ] **5.5 Harden Recent Files persistence (`lib/screens/home_screen.dart:30-81`)**
  - Decode each JSON item individually inside a `try/catch` so one malformed entry doesn't wipe the entire list.
  - Cap recent files at a sensible limit (e.g., 30 entries).
  - Note on Android cache paths in Recents: when a file is opened via `file_picker` SAF cache, either persist cleanly or handle missing cache files gracefully with the `"File no longer available"` message and list cleanup.
- [ ] **5.6 Clean up deprecated APIs & dead code**
  - Replace `.withOpacity(0.6)` at `reader_screen.dart:258,286` with `.withValues(alpha: 0.6)`.
  - Remove unused `_originalText` field (`reader_screen.dart:35`) — or wire it to a subtle `"Edited"` indicator if helpful without violating PRD simplicity.
  - Unify `ThemeData` in `main.dart` with `AppColors` (`scaffoldBackgroundColor`, `colorScheme`, `appBarTheme`) instead of relying solely on generic `ColorScheme.fromSeed`.
  - Address Flutter 3.50 `material.dart` -> `material_ui.dart` deprecation note *only* if compatible with CI Flutter version (check compatibility with `flutter_markdown_plus` and CI Flutter version; keep `flutter analyze` clean).

**Phase 5 Verification Gate:**
- [ ] `flutter analyze` returns **0 errors and 0 warnings** (no `unused_field`, no `withOpacity` deprecation, no missing `mounted` checks).
- [ ] `rg -n "withOpacity\(|_originalText" lib/` returns **0 matches**.
- [ ] Widget/unit tests verify:
  - Corrupt JSON entry in `SharedPreferences` `'recent_files'` does not crash `HomeScreen` loading and valid entries still render.
  - `ReaderScreen` switches Preview <-> Edit cleanly, renders empty state `"This file is empty."`, and renders code blocks with/without language tags without throwing.

---

### Phase 6 — Automated Tests, CI/CD Workflow & Documentation
*Goal: Prevent regressions automatically on every push and document setup/usage accurately.*

- [ ] **6.1 Replace broken `test/widget_test.dart`**
  - Delete counter test and write real unit + widget tests:
    - `RecentFile` `toMap`/`fromMap`/`toJson`/`fromJson` serialization tests.
    - Copy filename generation helper tests (`foo.md` -> `foo_copy.md` -> `foo_copy_1.md`, non-`.md`, no extension, bounded increment).
    - Extension validation helper tests (`.md`, `.MD`, `.markdown`, `.txt` rejected).
    - `HomeScreen` empty state & recent file rendering widget tests (mocking `SharedPreferences.setMockInitialValues`).
    - `ReaderScreen` Preview/Edit toggle & empty file state widget tests.
- [ ] **6.2 Harden `.github/workflows/build-apk.yml`**
  - Align `flutter-version` with repo target (`3.50.0` or `channel: stable`) and Java version (`17` or `21`).
  - Add Gradle/pub caching for faster CI builds.
  - Add `flutter analyze` and `flutter test` steps **before** `flutter build apk --release`.
- [ ] **6.3 Update `README.md`**
  - Replace default Flutter template with real app overview, feature summary, offline architecture notes, build instructions (`flutter pub get`, `flutter test`, `flutter build apk --release`), and CI artifact download instructions.

**Phase 6 Verification Gate:**
- [ ] `flutter test` runs the full unit + widget test suite and passes **100%** (0 failures, 0 skipped).
- [ ] `flutter analyze` passes with **0 issues**.
- [ ] `.github/workflows/build-apk.yml` syntax is valid and includes `flutter analyze` and `flutter test` before `flutter build apk --release`.

---

### Phase 7 — Final Verification & Release Checklist
*Goal: Prove everything builds, passes all checks, and launches cleanly on Android.*

- [ ] **7.1 Run `flutter pub get`** — ensure 0 resolution errors and no discontinued dependency warnings.
- [ ] **7.2 Run `flutter analyze`** — ensure **0 errors, 0 warnings, 0 infos**.
- [ ] **7.3 Run `flutter test`** — ensure **100% tests pass**.
- [ ] **7.4 Run `flutter build apk --release`** — verify release APK builds cleanly in this VM without OOM or Gradle/Kotlin errors.
- [ ] **7.5 Inspect generated APK** — verify `AndroidManifest.xml` merged permissions, bundled `JetBrainsMono` font assets, and `MainActivity` class presence inside `app-release.apk`.
- [ ] **7.6 Commit & push to `main`** — verify GitHub Actions workflow passes end-to-end and produces `md-file-reader-apk`.
- [ ] **7.7 User device smoke test** — install APK on Android phone and verify:
  1. App launches cleanly (light & dark system themes).
  2. Tapping `+` opens picker and loads `.md` file without storage permission errors.
  3. Preview renders headings, lists, tables, inline code, and syntax-highlighted code blocks offline with JetBrains Mono.
  4. Switching Preview <-> Edit preserves scroll position and dismisses/opens keyboard properly.
  5. Tapping `Save Edits as Copy` saves `<name>_copy.md` in user-accessible storage and shows confirmation snackbar.
  6. Recent files list persists across app restarts and long-press removes an entry cleanly.
  7. Theme toggle persists across app restarts.
