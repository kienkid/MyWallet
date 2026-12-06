# My Wallet

A personal income and expense tracker for Android, built with Flutter. It works fully offline: all data stays in a local SQLite database on the phone.

**Version:** 1.1.0 (build 2) Â· **Package:** `pocket_ledger` Â· **Database schema:** 3

## Features

- Wallets with live balances (cash, bank, e-wallet)
- Income and expense with two-level categories
- **Calculator keypad** on the amount field (+ âˆ’ Ã— Ã·) *(new in 1.1)*
- Transfers between wallets
- People, loans (lend / borrow) and repayments
- Transaction search (ignores Vietnamese accents) and filters
- Reports by category, month and wallet. **Tap any category or sub-category to see its transactions** *(new in 1.1)*
- English / Tiáº¿ng Viá»‡t, light / dark theme
- CSV backup and restore

The full behaviour is described in `My_Wallet_FSD_v1.1.docx`.

---

## 1. Prerequisites

### PC (build machine)

| Tool | Tested version | Notes |
|---|---|---|
| Windows | 10 / 11 (64-bit) | |
| Flutter SDK | 3.47.6 (stable) | Add `flutter\bin` to `PATH` |
| Dart SDK | 3.13.5 | Comes with Flutter |
| Android Studio | Latest | Provides the Android SDK and Java (JDK) |
| Java (JDK) | Bundled with Android Studio (`jbr` folder) | Flutter finds it automatically |
| Android SDK Platform | 36 | Android Studio â†’ SDK Manager â†’ SDK Platforms |
| Android SDK Build-Tools | 36.0.0 | SDK Manager â†’ SDK Tools |
| Android SDK Command-line Tools | Latest | SDK Manager â†’ SDK Tools |
| **Android NDK (Side by side)** | **28.2.13676358** | **Required.** SDK Manager â†’ SDK Tools â†’ tick *Show Package Details* |
| CMake | Latest | SDK Manager â†’ SDK Tools |

Visual Studio is **not** needed. `flutter doctor` reports it as missing, but it is only used for Windows desktop apps.

### Phone

- Android phone (tested on a Redmi 12)
- Permission to install apps from your file manager, Google Drive or Zalo (the phone asks the first time)

### Project dependencies (`pubspec.yaml`)

| Package | Purpose |
|---|---|
| `flutter_riverpod` ^3.4.3 | State management |
| `sqflite` ^2.4.4+1 | Local SQLite database |
| `shared_preferences` ^2.5.6 | Language and theme settings |
| `fl_chart` ^1.2.0 | Report charts |
| `intl`, `flutter_localizations` | Number and date formats (en / vi) |
| `uuid` ^4.6.0 | Record IDs |
| `package_info_plus` ^10.2.2 | Version on the About screen |
| `path` ^1.9.1 | Database file path |
| `sqflite_common_ffi` ^2.4.3 *(dev)* | Runs database tests on the PC |
| `flutter_lints` ^6.0.0 *(dev)* | Code checks |

These are downloaded automatically by `flutter pub get`.

---

## 2. Build the APK

Open **PowerShell** in the project folder (the one that contains `pubspec.yaml`).

### Step 1: Check the setup

```powershell
flutter doctor -v
```

**Flutter** and **Android toolchain** must show `[âˆš]`, and "All Android licenses accepted" must appear. If the licences aren't accepted, run `flutter doctor --android-licenses` and answer `y`.

Check that the NDK is installed:

```powershell
Test-Path "$env:LOCALAPPDATA\Android\sdk\ndk\28.2.13676358\source.properties"
```

This must return `True`. If it returns `False`, install the NDK first (see Troubleshooting).

### Step 2: Get the packages

```powershell
flutter clean
flutter pub get
```

### Step 3: Check the code and run the tests

```powershell
flutter analyze
flutter test
```

- `flutter analyze`: no lines marked **error**. Lines marked *info* are fine.
- `flutter test`: must end with **All tests passed!**

### Step 4: Build the release APK

```powershell
flutter build apk --release
```

The first build on a PC can take 5â€“15 minutes while Gradle downloads its tools. On success you'll see:

```
âˆš Built build\app\outputs\flutter-apk\app-release.apk
```

Open the output folder:

```powershell
explorer build\app\outputs\flutter-apk
```

### Step 5: Install on the phone

1. **Back up your data first:** in the app, go to **CÃ i Ä‘áº·t â†’ Xuáº¥t báº£n sao lÆ°u CSV** and copy the CSV files off the phone.
2. Copy `app-release.apk` to the phone (USB cable in *File transfer* mode, Google Drive or Zalo).
3. On the phone, tap the APK file and allow installs from that source if asked.
4. Tap **Install**. If Xiaomi security or Google Play Protect warns you, choose **Install anyway** (normal for self-built apps).
5. **Do not uninstall the old app first.** Installing over it keeps your data, as long as the signing key is the same (see section 3).

---

## 3. Updating without losing data

Android only installs an update over the existing app when both APKs are signed with the **same key**. This project signs release builds with the **debug key of the PC that builds it**:

```
%USERPROFILE%\.android\debug.keystore
```

**Back up this file now** (for example, to Google Drive):

```powershell
Copy-Item "$env:USERPROFILE\.android\debug.keystore" "$env:USERPROFILE\Desktop\my_wallet_debug.keystore"
```

On a new PC, copy it back to `%USERPROFILE%\.android\debug.keystore` **before** building.

For every new release:

1. Raise the version in `pubspec.yaml`, for example `version: 1.1.0+2` â†’ `1.2.0+3`. The number after `+` must always go up.
2. Build with the same keystore.
3. Install over the existing app.

**If the key is different** ("App not installed" or `INSTALL_FAILED_UPDATE_INCOMPATIBLE`): export a CSV backup, uninstall the old app, install the new APK, then restore with **CÃ i Ä‘áº·t â†’ Nháº­p CSV**, selecting all four files and choosing **Bá» qua (Skip)**.

---

## 4. Backup and restore (CSV)

| Action | Where | Result |
|---|---|---|
| Export | Settings â†’ Export CSV backup | Writes `wallets.csv`, `people.csv`, `categories.csv` and `transactions.csv` to a folder you choose |
| Import | Settings â†’ Import CSV | Select the files, review the preview, choose **Skip**, **Replace** or **Report only** |

Import checks every row first and writes everything in one database transaction. If anything fails, nothing changes. Backups from older versions still import.

---

## 5. Troubleshooting

| Problem | Fix |
|---|---|
| `Android sdkmanager did not install NDK 28.2.13676358` | Android Studio â†’ **SDK Manager** â†’ **SDK Tools** â†’ tick **Show Package Details** â†’ under **NDK (Side by side)** tick **28.2.13676358** â†’ **Apply**. If a broken `ndk\28.2.13676358` folder already exists, delete it first. Then run `flutter clean` and build again. |
| `JAVA_HOME is not set and no 'java' command could be found` (when running `gradlew` yourself) | Flutter doesn't need this. For the current window only: `$env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"` then `$env:Path = "$env:JAVA_HOME\bin;$env:Path"`. To make it permanent, add a `JAVA_HOME` user environment variable with that path and add `%JAVA_HOME%\bin` to `Path`. |
| `Gradle build daemon disappeared unexpectedly` | Usually follows another error, so fix that first. Otherwise close heavy apps (low memory), restart the PC and build again. |
| `WARNING: A restricted method in java.lang.System has been called` | Harmless. Ignore it. |
| `Visual Studio not installed` in `flutter doctor` | Ignore. It's only for Windows desktop apps. |
| Phone says **App not installed** | The APK was signed with a different key. See section 3. |
| `flutter test` fails | Don't install. Fix the failing test or code first. |

---

## 6. Command reference

```powershell
flutter doctor -v                    # check the setup
flutter clean                        # remove old build files
flutter pub get                      # download packages
flutter analyze                      # static code checks
flutter test                         # run all tests
flutter build apk --release          # build the APK
explorer build\app\outputs\flutter-apk   # open the APK folder
```

---

## 7. Project structure

```
lib/
  main.dart           App start: database, preferences, startup error screen
  app/                Theme, tabs, providers, EN/VI strings, shared widgets
  core/               Models, money formatting, calculator, utilities, CSV codec
  data/               Database and migrations, repositories, backup, file pickers
  features/           Screens: home, transactions, transfer, debts, reports, settings, wallets, categories
test/                 Repository, migration, CSV, calculator and widget tests
android/              Android project (MainActivity.kt holds the file-picker bridge)
```

**Rule for database changes:** never edit a released migration in `lib/data/app_database.dart`. Add a new numbered migration, raise `schemaVersion` and add an upgrade test.

