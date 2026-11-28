# Expense Tracker

Offline expense, budget and debt tracker for Android / iOS (English + Burmese).
Built with Flutter, Provider and Hive. All data stays on the phone.

## Features
- Income / expense ledger with categories and wallets, search, month and day filters
- Budget cycle with safe daily limit, savings lock and per-category limits
- Debts (lent / borrowed) linked to the ledger
- Transfers between wallets (not counted as income or expense)
- Recurring transactions (weekly / monthly)
- Savings goals with progress and a monthly target
- Notes and receipt photos on transactions
- Category limit alerts at 80% and 100% (local notification)
- First-run tour, long-press app icon shortcuts (Add expense / Add income)
- Statistics with a 6-month income vs expense trend and a per-wallet balance chart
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
