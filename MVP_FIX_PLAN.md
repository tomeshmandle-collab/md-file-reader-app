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
| **Phase 4** | File Picker (SAF), UTF-8 Reading & Save-as-Copy Overhaul | `[x] Done` |
| **Phase 5** | UI/UX, Markdown Rendering, State Safety & Code Quality | `[x] Done` |
| **Phase 6** | Automated Tests, CI/CD Workflow & Documentation | `[x] Done` |
| **Phase 7** | End-to-End Verification, APK Build & Device Smoke Test | `[~] Verified Locally & CI (Pending Device Smoke Test)` |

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
| GitHub Actions Flutter version (`.github/workflows/build-apk.yml`) | Aligned to Flutter `3.50.0` + Java `21` (Temurin) | Includes Flutter/pub & Gradle caching, `flutter analyze`, and `flutter test` before `flutter build apk --release` | **Phase 6 (Done)** |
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
- [x] **4.2 Fix `.md` file selection on Android (`lib/screens/home_screen.dart`)**
  - **Root cause:** `FileType.custom` with `allowedExtensions: ['md']` fails on Android devices lacking a registered MIME type for `.md`, hiding Markdown files in the picker.
  - **Fix applied:** Switched `FilePicker.pickFile` to `FileType.any`, validated extensions case-insensitively (`.md`, `.markdown`) via `isMarkdownFileName()` in `lib/core/markdown_file_utils.dart`, and added a clear SnackBar when a non-Markdown file is selected (plus `initialBytes` fallback if `path` is unavailable).
- [x] **4.3 Safe UTF-8 file reading & empty/large file handling (`lib/screens/reader_screen.dart`)**
  - **Root cause:** `file.readAsString()` throws `FormatException` on non-UTF-8 / Windows-1252 / malformed files. Also support reading from `bytes` returned by `file_picker` if `path` is unavailable.
  - **Fix applied:** Updated `ReaderScreen` to read `readAsBytes()` (or `initialBytes`) and decode via `decodeMarkdownBytes()` (`utf8.decode(bytes, allowMalformed: true)`).
- [x] **4.4 Overhaul `_saveAsCopy()` (`lib/screens/reader_screen.dart`)**
  - **Fix applied:**
    - Extracted `buildCopyFileName`, `findUniqueCopyPath` (bounded `maxAttempts = 1000`), and `isAppCachePath` into `lib/core/markdown_file_utils.dart` using `package:path`.
    - Primary save writes directly with auto-increment (`_copy.md`, `_copy_1.md`, ...) only when the original file is in a non-cache directory; otherwise (or on direct-write failure), invokes `FilePicker.saveFile(...)` for Android's native SAF Save dialog, with fallback to Downloads/Documents directory and clear SnackBar feedback.
    - Added `_isSaving` double-tap guard and disabled the Save button while saving.

**Phase 4 Verification Gate:**
- [x] `rg -n "Permission\.storage|_permissionDenied|_buildPermissionBanner" lib/` returns **0 matches**.
- [x] Unit tests (`test/markdown_file_utils_test.dart`) pass for:
  - Extension validation (`.md`, `.MD`, `.markdown` accepted; `.txt`, `.pdf`, no-extension rejected).
  - Copy naming helper (`notes.md` -> `notes_copy.md` -> `notes_copy_1.md`, bounded loop cap).
  - UTF-8 decoding with malformed byte sequences (`utf8.decode(..., allowMalformed: true)` does not throw).
- [x] `flutter analyze` passes with no new errors/warnings in `home_screen.dart` or `reader_screen.dart`.

---

### Phase 5 — UI/UX, Markdown Rendering, State Safety & Code Quality
*Goal: Polish all interactions, prevent widget lifecycle crashes, and bring `flutter analyze` to 0 issues.*

- [x] **5.1 Dismiss keyboard when switching Edit -> Preview (`lib/screens/reader_screen.dart`)**
  - Called `_editFocusNode.unfocus()` and `FocusScope.of(context).unfocus()` on Preview pill tap, added `HitTestBehavior.opaque` to both pills, and guarded `addPostFrameCallback` focus request with `if (mounted && !_isPreviewMode)`.
- [x] **5.2 Fix `CodeBlockBuilder` & `InlineCodeBuilder` (`lib/screens/reader_screen.dart`)**
  - Overrode `visitElementAfterWithContext`, normalized language tags (`trim`, first whitespace token, lowercase), trimmed trailing code whitespace, and overrode `codeTheme['root']` `backgroundColor` with `AppColors.lightCodeBg` / `AppColors.darkCodeBg` to prevent two-tone inner rectangles.
  - Replaced `InlineCodeBuilder`'s block-like `Container(child: Text(...))` with `MarkdownStyleSheet.code` styling (using `AppStyles.monospaceFontFamily`) so inline code wraps cleanly across multi-line paragraphs.
- [x] **5.3 Handle Markdown links safely (`lib/screens/reader_screen.dart`)**
  - Added `onTapLink` (`_handleLinkTap`) to `Markdown(...)` which copies the URL to `Clipboard` offline and shows a clear `SnackBar` (`hideCurrentSnackBar` before showing).
- [x] **5.4 Fix `mounted` guards after all `await` boundaries**
  - Audited and guarded every post-`await` `setState()`, `ScaffoldMessenger`, and `Navigator` call in `lib/screens/home_screen.dart` and `lib/screens/reader_screen.dart` (also updated `_saveAsCopy` / `_saveToFallbackDirectory` to hide active SnackBars before displaying the next one).
- [x] **5.5 Harden Recent Files persistence (`lib/screens/home_screen.dart`)**
  - Decoded each `SharedPreferences` `'recent_files'` JSON item inside an individual `try/catch`, skipped invalid/empty items without wiping valid entries, deduplicated by `filePath`, and capped recent files at `_maxRecentFiles = 30`. Missing files continue to show `"File no longer available"` and prune cleanly.
- [x] **5.6 Clean up deprecated APIs & dead code**
  - Replaced `.withOpacity(0.6)` with `.withValues(alpha: 0.6)`.
  - Removed unused `_originalText` field from `ReaderScreen`.
  - Unified light/dark `ThemeData` in `lib/main.dart` with `AppColors` (`scaffoldBackgroundColor`, `cardColor`, `dividerColor`, `colorScheme`, `appBarTheme`).
  - Switched `lib/core/constants.dart` to `import 'dart:ui';` (no `material.dart` needed). Verified `package:material_ui/material_ui.dart` defines its own `ThemeData` incompatible with `flutter_markdown_plus 1.1.0`, so `package:flutter/material.dart` is intentionally kept with `// ignore: deprecated_member_use` to keep `flutter analyze` clean across all Flutter versions.

**Phase 5 Verification Gate:**
- [x] `flutter analyze` returns **0 errors and 0 warnings** across `lib/` and all Phase 2–5 tests (`test/widget_test.dart` is the sole remaining info item, slated for Phase 6).
- [x] `rg -n "withOpacity\(|_originalText" lib/` returns **0 matches**.
- [x] Widget tests (`test/home_screen_test.dart` & `test/reader_screen_test.dart`) verify:
  - Corrupt JSON entries in `SharedPreferences` `'recent_files'` do not crash `HomeScreen` and valid entries still render (plus 30-entry cap & missing-file cleanup).
  - `ReaderScreen` switches Preview <-> Edit cleanly with keyboard focus dismissal, renders empty state `"This file is empty."`, renders inline code and fenced code blocks with/without language tags without throwing, copies links offline, and saves incremented copies in non-cache directories (20/20 tests passing).

---

### Phase 6 — Automated Tests, CI/CD Workflow & Documentation
*Goal: Prevent regressions automatically on every push and document setup/usage accurately.*

- [x] **6.1 Replace broken `test/widget_test.dart`**
  - Deleted default counter smoke test and replaced `test/widget_test.dart` with `RecentFile` serialization tests (`toMap`/`fromMap`/`toJson`/`fromJson` + error cases) and `MyApp` launch/theme-toggle smoke test, alongside `test/markdown_file_utils_test.dart`, `test/theme_manager_test.dart`, `test/home_screen_test.dart` (including long-press `Remove from Recents?` removal test), and `test/reader_screen_test.dart`.
- [x] **6.2 Harden `.github/workflows/build-apk.yml`**
  - Aligned `flutter-version` to `'3.50.0'` (`channel: stable`, `cache: true`) and Java to `'21'` (Temurin), added `pull_request` on `main`, added `actions/cache@v4` for `~/.gradle/caches` and `~/.gradle/wrapper`, added `flutter analyze` and `flutter test` before `flutter build apk --release`, and set `if-no-files-found: error` on `upload-artifact`.
- [x] **6.3 Update `README.md`**
  - Replaced default Flutter template with complete Offline MD Editor overview, feature summary, offline architecture notes, project structure, local build/test commands, and GitHub Actions APK download instructions.

**Phase 6 Verification Gate:**
- [x] `flutter test` runs the full unit + widget test suite and passes **100%** (25/25 passed, 0 failures, 0 skipped).
- [x] `flutter analyze` passes with **0 issues**.
- [x] `.github/workflows/build-apk.yml` syntax is valid (`YAML_OK` via `package:yaml`) and includes `flutter analyze` and `flutter test` before `flutter build apk --release`.

---

### Phase 7 — Final Verification & Release Checklist
*Goal: Prove everything builds, passes all checks, and launches cleanly on Android.*

- [x] **7.1 Run `flutter pub get`** — 0 resolution errors and 0 discontinued dependency warnings.
- [x] **7.2 Run `flutter analyze`** — **0 issues found** (0 errors, 0 warnings, 0 infos).
- [x] **7.3 Run `flutter test`** — **25/25 tests passed** (100%, 0 failures, 0 skipped).
- [x] **7.4 Run `flutter build apk --release`** — built `build/app/outputs/flutter-apk/app-release.apk` (`55.9MB` / 54M on disk) cleanly in 178.2s with 0 OOM/Gradle/Kotlin errors.
- [x] **7.5 Inspect generated APK** — verified in `app-release.apk`:
  - Merged `AndroidManifest.xml` / `aapt2 dump badging`: `package="com.tomeshmandle.md_editor"`, `android:label="Offline MD Editor"`, `minSdkVersion="24"`, `targetSdkVersion="36"`, SAF `<queries>` present, and **0** `INTERNET` or `READ`/`WRITE`/`MANAGE_EXTERNAL_STORAGE` permissions.
  - Bundled offline fonts: `assets/flutter_assets/assets/fonts/JetBrainsMono-Regular.ttf` and `JetBrainsMono-Bold.ttf`.
  - Release DEX (`dexdump`): `Class descriptor : 'Lcom/tomeshmandle/md_editor/MainActivity;'` present.
- [x] **7.6 Commit & push to `main` (CI verification)** — GitHub Actions run `51826111426` on commit `e9c2e7a` passed end-to-end (`5m52s`) and uploaded artifact **`md-file-reader-apk`** *(commit/push this Phase 7 checklist update if desired)*.
- [ ] **7.7 User device smoke test** — install APK on Android phone and verify:
  1. App launches cleanly (light & dark system themes).
  2. Tapping `+` opens picker and loads `.md` file without storage permission errors.
  3. Preview renders headings, lists, tables, inline code, and syntax-highlighted code blocks offline with JetBrains Mono.
  4. Switching Preview <-> Edit preserves scroll position and dismisses/opens keyboard properly.
  5. Tapping `Save Edits as Copy` saves `<name>_copy.md` in user-accessible storage and shows confirmation snackbar.
  6. Recent files list persists across app restarts and long-press removes an entry cleanly.
  7. Theme toggle persists across app restarts.
