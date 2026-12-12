# Expense Tracker

Offline expense, budget and debt tracker for Android / iOS (English + Burmese).
Built with Flutter, Provider and SQLite (SQLCipher). All data stays on the phone.

## Features
- Income / expense ledger with categories and wallets, search, month and day filters
- Budget cycle with safe daily limit, savings lock and per-category limits
- Debts (lent / borrowed) linked to the ledger: partial repayments with history, due dates with reminders, a by-person view, "Settle all", polite reminder messages, and splitting a bill between friends
- Transfers between wallets (not counted as income or expense)
- Recurring transactions (weekly / monthly)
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

## Project layout
```
lib/
  logic/       pure Dart (money, budget math, recurring schedule, CSV) - unit tested
  data/        SQLite layer: AppDatabase, tables, schema versions, one-time Hive import
  models/      model classes (the @HiveType parts are only used by the Hive import)
  providers/   ExpenseProvider (state + database access)
  services/    backup, encryption, notifications, receipts, PDF
  screens/ widgets/ l10n/
test/          unit tests, provider + SQLite tests (real SQLite via sqflite_common_ffi), translation coverage
```

## Run
```
flutter pub get
flutter run
flutter test
```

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
- Requires a recent Flutter (3.44+): `local_auth`, `image_picker` and
  `quick_actions` need it.

## Database
SQLite (SQLCipher, AES-256). The file is `expense_tracker.db` in the app folder.
Tables are read into memory at start so screens stay synchronous; every change
is written to SQLite immediately (write-through) and multi-step changes use one
transaction. Large lists are never re-sorted or fully scanned per frame.

### Upgrading from the Hive version
On the first start the old Hive boxes are copied into SQLite once, inside one
transaction (row counts and the money total are verified, then the flag
`legacy_hive_import` is saved in the `meta` table). The Hive files are only
read, never deleted, so they remain a fallback copy. After a few releases remove
Hive: the `hive` / `hive_flutter` / `hive_generator` / `build_runner`
dependencies, `lib/data/legacy_hive_import.dart`, the `@HiveType` / `@HiveField`
annotations and the `*.g.dart` adapters, and delete the old `*.hive` files.

### Next steps (not done yet)
- Move heavy totals (month sums, category sums, reports) into SQL queries.
- Reference categories and wallets by id instead of by name.
- Add a UNIQUE constraint on `id` after auditing the data for duplicates.
- Recurring items with a custom interval: a schema version 2 migration.

## User guide
The manual lives in `lib/guide/guide_content.dart` (pure data, every text in
English and Burmese) and is shown by `GuideScreen` / `GuideChapterScreen`.
To add a chapter, append a `GuideChapter`; to link a screen to it, put a
`HelpButton(chapter: 'id')` in its app bar. `test/guide_test.dart` checks that
every text exists in both languages, that button names match the app's own
translations, and that every `HelpButton` points at a real chapter.
