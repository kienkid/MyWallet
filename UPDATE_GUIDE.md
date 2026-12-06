# My Wallet 1.1.0 (build 2): update guide

## What changed

| File | Change |
|---|---|
| `lib/core/calc.dart` | **New.** Calculator engine: × ÷ before + −, exact maths, rounds to the nearest đồng, ignores a trailing operator. |
| `lib/app/widgets.dart` | `AmountField` now opens a **calculator keypad** instead of the phone keyboard. It has 0–9, 000, + − × ÷, ⌫ (long-press clears), C, = and Done, and shows a live `= result` line. An unfinished sum is calculated automatically when the keypad closes. |
| `lib/features/transactions_screens.dart`, `transfer_screen.dart`, `debt_screens.dart` | Save reads the amount with `amountFromInput()`, so a sum such as `50.000 + 25.000` is never rejected. One line per form. |
| `lib/features/reports_screen.dart` | Every category row in **Báo cáo** can now be tapped. In a parent's breakdown sheet, each sub-category row and the **(Chung)** row opens a new **transaction list screen**. A parent with no sub-categories opens its list directly. The list uses the same period and wallet as the report, shows the total and number of transactions, and opens the editor when you tap a row. It refreshes after you save. |
| `lib/data/repositories.dart` | New `ReportRepository.transactions()` uses the **same filters as the report totals**, so the list always adds up to the row. The shared SELECT is now public (`selectSql`, `viewOf`). |
| `lib/app/providers.dart` | New `categoryTransactionsProvider`. |
| `lib/data/app_database.dart` | `schemaVersion = 3`. New **data-only** migration `_v3` adds Family, Donations, Relationship and Sale **only if they are missing** (INSERT OR IGNORE). `_v1` and `_v2` behave exactly as before; the default list was only moved into a shared constant. |
| `lib/core/util.dart` | Added the `point_of_sale` icon. This fixes the "?" icon on **Bán đồ** and the CSV import error "unknown icon_key". |
| `lib/app/strings.dart` | `Donation` → `Donations`. New keys `total` and `calculator` (EN + VI). |
| `pubspec.yaml` | `version: 1.1.0+2` |
| `test/calc_test.dart` | **New.** Calculator tests. |
| `test/repository_test.dart` | Category counts are now 17 / 29, plus checks that every default icon exists. New drill-down test. |
| `test/migration_test.dart` | New v2 → v3 tests. Custom, renamed and same-name categories are left unchanged. |

**Your data:** v3 never deletes or edits rows. Because your phone already has the four defaults, the upgrade only changes the version number.

## Steps

1. **Back up first.** On the phone, go to **Cài đặt → Xuất bản sao lưu CSV** and copy the 4 CSV files to your PC or Google Drive.
2. **Copy the files.** Copy the files from this zip into your project, keeping the folder paths, and replace the existing ones.
3. **Check the code:**
   ```
   flutter pub get
   flutter analyze
   flutter test
   ```
4. **Build:** `flutter build apk --release`
5. **Install over the old app. Do NOT uninstall it first.** Use either method:
   - `adb install -r build\app\outputs\flutter-apk\app-release.apk`
   - Copy the APK to the phone and open it.
6. **Check:** your wallets, balances and custom categories are still there, the amount field opens the keypad, and tapping a sub-category in Báo cáo opens its transactions.

## If step 5 says "App not installed" / `INSTALL_FAILED_UPDATE_INCOMPATIBLE`

This means the new APK was signed with a different debug key than the installed one (a different PC or user account). Android blocks the install, and **nothing on the phone has changed**. You have two options:

- **A (best):** build on the original PC and user account. The key is in `%USERPROFILE%\.android\debug.keystore`.
- **B:** uninstall the old app, install the new APK, then go to **Cài đặt → Nhập CSV**, select the 4 backup files and choose **Bỏ qua**. Wallets, people, categories and transactions are all restored.

**Tip:** keep a copy of `debug.keystore` somewhere safe so future updates always install over the old app.
