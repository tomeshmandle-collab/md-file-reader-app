# Offline MD Editor (`md_editor`)

A minimal, 100% offline Android Markdown viewer and editor built with Flutter. Open local `.md` and `.markdown` files from device storage, read formatted Markdown with syntax-highlighted code blocks, edit raw Markdown source, and save edits as a copy — without internet access, accounts, or cloud sync.

## Features

- **Home Screen & Recent Files**
  - Displays up to 30 recently opened Markdown files (`SharedPreferences`) with filename, path, and last-opened timestamp.
  - Tap a recent entry to reopen it directly; missing files show `"File no longer available"` and prune cleanly.
  - Long-press an entry to remove it from Recents without deleting the file on disk.
  - Empty state prompt: `"No files opened yet. Tap + to open a Markdown file."`
- **Android SAF File Picker & Safe Decoding**
  - Opens Android's native Storage Access Framework (SAF) file picker without requesting legacy `READ_EXTERNAL_STORAGE`, `WRITE_EXTERNAL_STORAGE`, or `MANAGE_EXTERNAL_STORAGE` permissions.
  - Validates `.md` / `.markdown` extensions case-insensitively across devices regardless of MIME registration.
  - Reads raw bytes and decodes with `utf8.decode(..., allowMalformed: true)` so non-UTF-8 or malformed files open safely instead of crashing.
- **Reader Screen (Preview | Edit)**
  - Top bar with truncated file name, back navigation, and persistent Light / Dark theme toggle.
  - Pill toggle switching cleanly between **Preview** and **Edit** while preserving scroll positions and dismissing the soft keyboard when returning to **Preview**.
  - Renders headings, bold/italic, blockquotes, lists, tables, horizontal rules, wrapping inline code, and syntax-highlighted fenced code blocks (`flutter_markdown_plus` + `flutter_highlight`, `atom-one-light` / `atom-one-dark`).
  - Tapping a Markdown link copies the URL offline and shows a confirmation `SnackBar`.
- **Save Edits as Copy**
  - One-tap **Save Edits as Copy** with a double-tap guard (`_isSaving`).
  - Direct non-cache files save alongside the original with bounded auto-increment (`<name>_copy.md`, `<name>_copy_1.md`, ...); SAF/cache-backed files open Android's native SAF Save dialog (`FilePicker.saveFile`), falling back to app Downloads/Documents if needed.

## Offline Architecture

- **No `INTERNET` permission** in release builds ([`AndroidManifest.xml`](android/app/src/main/AndroidManifest.xml)).
- **Bundled `JetBrainsMono` fonts** (`assets/fonts/JetBrainsMono-Regular.ttf`, `assets/fonts/JetBrainsMono-Bold.ttf`, licensed under `OFL.txt`) — no runtime font fetching via `google_fonts`.
- **Zero-flash theme startup** — `ThemeManager().init()` awaits `SharedPreferences` in `main()` before `runApp()`.

## Project Structure

```text
lib/
├── main.dart                     # App entry point & unified light/dark ThemeData
├── core/
│   ├── constants.dart            # AppColors palette & AppStyles tokens
│   ├── markdown_file_utils.dart  # Extension checks, UTF-8 byte decoding, copy naming
│   └── theme_manager.dart        # ThemeMode persistence & ChangeNotifier
├── models/
│   └── recent_file.dart          # RecentFile model & JSON serialization
└── screens/
    ├── home_screen.dart          # Recent files list & SAF picker flow
    └── reader_screen.dart        # Markdown preview, monospace editor & Save-as-Copy
```

## Local Development & Build

### Prerequisites

- Flutter `3.50.0` (Dart `3.14.0`)
- Java `21` (or `17`)
- Android SDK (`minSdk 24`, `targetSdk 36`)

### Commands

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The compiled release APK is written to:

```text
build/app/outputs/flutter-apk/app-release.apk
```

## CI/CD & Downloading the APK

Every push or pull request to `main` (and manual runs via **Run workflow**) triggers [`.github/workflows/build-apk.yml`](.github/workflows/build-apk.yml), which runs:

1. `flutter pub get`
2. `flutter analyze`
3. `flutter test`
4. `flutter build apk --release`

To download the APK from GitHub Actions:

1. Open the repository on GitHub and click the **Actions** tab.
2. Select the latest successful **Build Flutter APK** workflow run.
3. Scroll to **Artifacts** and download **`md-file-reader-apk`**.
4. Extract `app-release.apk` and install it on your Android device (Android 7.0+ / API 24+, tested for Android 10–16).
