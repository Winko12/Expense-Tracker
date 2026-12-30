# Expense Tracker

Offline expense, budget and debt tracker for Android / iOS (English + Burmese).
Built with Flutter, Provider and SQLite (SQLCipher). All data stays on the phone.

## Features
- Income / expense ledger with categories and wallets, search, month and day filters
- Budget cycle with safe daily limit, savings lock and per-category limits
- Debts (lent / borrowed) linked to the ledger: partial repayments with history, due dates with reminders, a by-person view, "Settle all", polite reminder messages, and splitting a bill between friends
- Transfers between wallets (not counted as income or expense)
- Recurring transactions (daily / weekly / monthly / yearly, every N days / weeks / months / years)
- Savings goals with progress and a monthly target
- Smart entry: title -> category / wallet / usual amount are filled from your history; templates (favourites) with one-tap add; repeat a transaction
- Advanced filter (type, categories, wallets, amount range, date range) on top of search
- Insights: spending pace and projection, month-over-month changes, unusual expenses, savings rate, net worth
- Envelope budgets: category limits, optional carry-over of unused money, allocated vs unallocated
- Privacy mode (hides amounts), screenshot block (Android), configurable auto-lock
- Notes and receipt photos on transactions
- Category limit alerts at 80% and 100% (local notification)
- First-run tour, long-press app icon shortcuts (Add expense / Add income)
- Statistics with a 6-month income vs expense trend and a per-wallet balance chart
- Weekly / monthly / yearly reports (totals, change vs the previous period, charts, categories, biggest expenses, wallets), shared as text (Burmese) or PDF, with an optional "report is ready" reminder
- In-app user guide: 15 chapters, page by page, bilingual, with search, progress, "Try it now" buttons and ? help buttons on the main screens
- Daily reminder notification, optional app lock (biometrics / device PIN)
- Encrypted local SQLite database (SQLCipher AES-256, key kept in the Android Keystore / iOS Keychain)
- Backup & restore (JSON), CSV export and CSV import, PDF budget report
- Opening balance for each wallet, and "balance now" to correct a wallet to the real money
- Backup reminder on Home (after 10 entries, every 30 days, "Later" asks again in 7 days)
- Light and dark theme, short animated splash, press feedback on main buttons

## Project layout
```
lib/
  logic/       pure Dart (money, budget math, recurring schedule, CSV) - unit tested
  data/        SQLite layer: AppDatabase, tables, schema versions, one-time Hive import
  models/      model classes (the @HiveType parts are only used by the Hive import)
  providers/   ExpenseProvider: expense_provider.dart holds the state (fields,
               settings, filters, transactions); each feature is a part file
               `expense_provider_<feature>.dart` (debts, savings, wallets,
               stats, ...). They are one library, so they share private members
  services/    backup, encryption, notifications, receipts, PDF, AppLog
  theme/       app_colors.dart: every colour of the app (see "Design")
  screens/ widgets/ l10n/ guide/
test/          unit tests, provider + SQLite tests (real SQLite via sqflite_common_ffi), translation coverage
```

## Run
```
flutter pub get
flutter run                 # debug (start-up is much slower than release)
flutter run --release       # judge speed here
flutter test
```
CI (`.github/workflows/ci.yml`) runs `dart format --set-exit-if-changed lib test`,
`flutter analyze --no-fatal-infos` and `flutter test`. Run the same three
commands before pushing.

## Release build and signing
- The package name is `com.winko.expensetracker` (Android `applicationId`,
  iOS bundle id). Changing it later makes phones treat the app as a new one, so
  the data would have to be moved with a backup.
- Release builds are signed with the key in `android/key.properties`
  (`storePassword`, `keyPassword`, `keyAlias`, `storeFile`). That file and the
  `.jks` keystore are ignored by git and must never be committed. **Keep two
  copies of the keystore and its passwords**: without the same key an update
  cannot be installed over an existing install, and the person would have to
  uninstall and lose the data. Without `key.properties` the release build falls
  back to the debug key, so `flutter run --release` and CI still work.
- Launcher icons (adaptive + themed on Android 13+, light / dark / tinted on
  iOS 18) come from `lib/assets/icons/` and are generated with
  `dart run flutter_launcher_icons`. The native splash screen is generated with
  `dart run flutter_native_splash:create`. Run both after changing the icons or
  the splash colours in `pubspec.yaml`.
- **Never uninstall the app to update it.** Install over it
  (`flutter run`, or install the new APK). The encrypted database and its key
  are removed with the app, and the phone's own backup is switched off
  (`allowBackup=false`), so a JSON backup (Settings > Data) is the only way back.

## Money rules (read before changing any total)
These are the accounting decisions behind the numbers. Tests in
`test/provider_test.dart` cover each one.
- **Income and expense mean the person got richer or poorer.** Wallet
  transfers, lending, borrowing and paying a debt back only move money, so they
  are stored with `isTransfer = true` and every income / expense / report / stats
  total skips them. Debt rows are recognised by their ids (`debt_`, `dpay_`,
  `settle_`); `ExpenseProvider.repairDebtRows()` marks rows written by older
  versions, once at start-up.
- **Money that was lent can not be spent; borrowed money can.** The net of those
  rows in the cycle (`realCurrentMonthOther`) is added to the available funds.
- **Savings are reserved.** Once savings are confirmed, the confirmed amount (not
  the plan) is set aside this cycle, and savings confirmed in earlier cycles are
  taken out of the money carried over (`reservedSavingsBefore`). Confirmed
  savings never come back as spendable money.
- **Opening balance** is an entry dated before everything else, flagged
  `isTransfer`, id `opening_<walletId>`: it is money carried over, not income.
  "Balance now" records the difference as an ordinary income or expense named
  "Balance adjustment" (id `adjust_...`), because a correction is a real gain or
  loss.
- **Net worth** = money in wallets + owed to me - I owe.
- The "previous period" in Statistics covers the same number of days as the
  selected one (`statsPreviousExpense`).

## Where the provider code lives
`ExpenseProvider` is one class, but its methods are spread over part files
(`part of 'expense_provider.dart'`) as extensions: `expense_provider_debts.dart`,
`_savings`, `_savings_plan`, `_wallets`, `_categories`, `_templates`,
`_recurring`, `_stats`, `_reports`, `_envelopes`, `_ledger`, `_suggestions`,
`_guide`. Callers still write `provider.addDebt(...)`; nothing else changed.
Rules when adding code:
- **Fields stay in `expense_provider.dart`** (an extension can not hold state).
- An extension can not call `notifyListeners()` (it is protected). Call
  `_notify()` instead.
- A static helper of the class (e.g. `_flow`) must be written
  `ExpenseProvider._flow(...)` inside an extension.
- Call extension members only on a variable typed `ExpenseProvider` (never
  `dynamic`), otherwise they are not found at run time.

## Design
- All colours are in `lib/theme/app_colors.dart`: neutral page / card / hairline /
  text, one blue (Ink `#1E3A8A`, a lighter blue in dark mode), one green for money
  in, one red for money out and limits. Rule of thumb: about 90% neutral, 9%
  hairlines, 1% accent; no gradients, no shadows.
- Text uses two weights (regular and `w600`) and tabular figures so amounts line
  up. Corners: 10 for buttons / inputs / chips, 16 for cards and sheets.
- Messages use `AppToast` (not `SnackBar`): since Flutter 3.29 a SnackBar with an
  action stays until it is closed, `AppToast` always closes itself.
- Tappable areas use `Pressable` (scale 0.97 while pressed); both it and the
  splash respect the phone's "reduce motion" setting.

## Start-up
`main()` calls `runApp(AppBootstrap)` at once. The splash (`BootSplashApp`,
the same wallet icon as the native splash screen) plays while the encrypted
database opens, then fades into the app. Do not wrap `AppLockGate` in a widget
that changes shape when the splash ends: the gate would be rebuilt and ask for
the unlock a second time. Debug builds print `startup/db: ...` timings.

## Errors
Problems that are handled quietly go through `AppLog.error(where, error)`; the
last 100 lines can be copied from Settings > Help > "Copy diagnostic info". The
log keeps the kind of error and a short message only (never amounts or titles).
Do not write `catch (_) {}`.

## Notes for contributors
- Money is stored as `double` for compatibility with existing data; every sum
  and every saved amount goes through `roundMoney` (2 decimals).
- Database changes: raise `AppDatabase.schemaVersion`, add a step to
  `AppDatabase.upgradeSchema` (for example `ALTER TABLE ... ADD COLUMN`), add the
  column to the `TableSpec` in `lib/data/table_specs.dart`. Existing data is kept.
- Several changes that belong together (restore, import, transfers, wipe) go in
  `AppDatabase.instance.batch(() async { ... })`: one SQLite transaction, all or nothing.
- Debt and transfer titles are stored in English and translated when shown
  (`ExpenseProvider.displayTitle`).
- The PDF report is English only: the `pdf` package cannot shape Burmese text.
- Receipt photos live in the app's private folder next to the encrypted
  database. They are not encrypted and not included in JSON backups.
- `test/strings_test.dart` fails if a `t('...')` string has no Burmese
  translation, so new UI text cannot silently stay English.
- The minimum Flutter / Dart version is the `sdk:` line in `pubspec.yaml`.
- The `pdf` package has its own `pw.FontWeight` (only `normal` and `bold`); do
  not bulk-replace `FontWeight` in `services/pdf_service.dart`.

## Database
SQLite (SQLCipher, AES-256). The file is `expense_tracker.db` in the app folder.
Tables are read into memory at start so screens stay synchronous; every change
is written to SQLite immediately (write-through) and multi-step changes use one
transaction. Large lists are never re-sorted or fully scanned per frame.

### Upgrading from the Hive version
On the first start the old Hive boxes are copied into SQLite once, inside one
transaction (row counts and the money total are verified, then the flag
`legacy_hive_import` is saved in the `meta` table). The Hive files are only
read, never deleted, so they remain a fallback copy. Planned: remove
Hive about a month after the SQLite version was installed everywhere: the `hive` / `hive_flutter` / `hive_generator` / `build_runner`
dependencies, `lib/data/legacy_hive_import.dart`, the `@HiveType` / `@HiveField`
annotations and the `*.g.dart` adapters, and delete the old `*.hive` files.

### Next steps (not done yet)
- Move heavy totals (month sums, category sums, reports) into SQL queries.
- Reference categories and wallets by id instead of by name.
- Add a UNIQUE constraint on `id` after auditing the data for duplicates.
- Group the code by feature (`lib/features/...`) instead of by file type.

## User guide
The manual lives in `lib/guide/guide_content.dart` (pure data, every text in
English and Burmese) and is shown by `GuideScreen` / `GuideChapterScreen`.
To add a chapter, append a `GuideChapter`; to link a screen to it, put a
`HelpButton(chapter: 'id')` in its app bar. `test/guide_test.dart` checks that
every text exists in both languages, that button names match the app's own
translations, and that every `HelpButton` points at a real chapter.
