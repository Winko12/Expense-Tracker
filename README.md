# Expense Tracker

Offline expense, budget and debt tracker for Android / iOS (English + Burmese).
Built with Flutter, Provider and Hive. All data stays on the phone.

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
- Encrypted local database (AES-256, key kept in the Android Keystore / iOS Keychain)
- Backup & restore (JSON), CSV export and CSV import, PDF budget report

## Project layout
```
lib/
  logic/       pure Dart (money, budget math, recurring schedule, CSV) - unit tested
  models/      Hive models and adapters
  providers/   ExpenseProvider (state + database access)
  services/    backup, encryption, notifications, receipts, PDF
  screens/ widgets/ l10n/
test/          unit tests, provider tests (real Hive), translation coverage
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
- Adding a Hive field: give it a new `@HiveField` number with a `defaultValue`
  and update the `.g.dart` (or run `dart run build_runner build`).
- Debt and transfer titles are stored in English and translated when shown
  (`ExpenseProvider.displayTitle`).
- The PDF report is English only: the `pdf` package cannot shape Burmese text.
- Receipt photos live in the app's private folder next to the encrypted
  database. They are not encrypted and not included in JSON backups.
- `test/strings_test.dart` fails if a `t('...')` string has no Burmese
  translation, so new UI text cannot silently stay English.
- Requires a recent Flutter (3.44+): `local_auth`, `image_picker` and
  `quick_actions` need it.

## Performance
Measured with real Hive on a desktop VM (a phone is typically 2-4x slower):

| rows | screen getters | add a transaction | rename a category | open (encrypted) |
|------|----------------|-------------------|-------------------|------------------|
| 10,000 | 1-15 ms | ~4 ms | ~50 ms | ~55 ms |
| 50,000 | 1-60 ms | ~5 ms | ~240 ms | ~230 ms |

Hive keeps everything in memory, so a ledger of this size needs no SQLite /
Drift. `test/performance_test.dart` guards against slow-downs (10,000 rows).
Large lists are never re-sorted or fully scanned per frame: the month is found
by binary search, balances use prefix sums, and expensive results are memoised
until the next change.

Switch to Drift only if you expect hundreds of thousands of rows or need
server-side style queries.

## User guide
The manual lives in `lib/guide/guide_content.dart` (pure data, every text in
English and Burmese) and is shown by `GuideScreen` / `GuideChapterScreen`.
To add a chapter, append a `GuideChapter`; to link a screen to it, put a
`HelpButton(chapter: 'id')` in its app bar. `test/guide_test.dart` checks that
every text exists in both languages, that button names match the app's own
translations, and that every `HelpButton` points at a real chapter.
