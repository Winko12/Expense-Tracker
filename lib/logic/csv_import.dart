import 'csv_parse.dart';
import 'money.dart';

class CsvImportRow {
  final DateTime date;
  final String title;
  final String category;
  final String wallet;
  final bool isExpense;
  final double amount;
  final String note;
  const CsvImportRow({
    required this.date,
    required this.title,
    required this.category,
    required this.wallet,
    required this.isExpense,
    required this.amount,
    this.note = '',
  });
}

class CsvImportResult {
  final List<CsvImportRow> rows;
  final int invalidRows;
  const CsvImportResult(this.rows, this.invalidRows);
}

DateTime? _parseDate(String raw) {
  final text = raw.trim();
  final iso = DateTime.tryParse(text);
  if (iso != null) return DateTime(iso.year, iso.month, iso.day);
  final m = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(text);
  if (m != null) {
    final d = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final y = int.parse(m.group(3)!);
    if (mo >= 1 && mo <= 12 && d >= 1 && d <= 31) return DateTime(y, mo, d);
  }
  return null;
}

/// Reads the CSV produced by this app's "Export Data (CSV)":
/// Date,Title,Category,Wallet,Type,Amount.
/// Column order does not matter; Date, Title, Type and Amount are required.
/// Throws [FormatException] if the header is not recognised.
CsvImportResult parseTransactionsCsv(String text) {
  final table = parseCsv(text);
  if (table.isEmpty) throw const FormatException('Empty file');
  final header = table.first.map((h) => h.trim().toLowerCase()).toList();
  int col(String name) => header.indexOf(name);
  final iDate = col('date');
  final iTitle = col('title');
  final iType = col('type');
  final iAmount = col('amount');
  final iCategory = col('category');
  final iWallet = col('wallet');
  final iNote = col('note');
  if (iDate < 0 || iTitle < 0 || iType < 0 || iAmount < 0) {
    throw const FormatException('Missing columns');
  }

  String cell(List<String> row, int i) =>
      (i >= 0 && i < row.length) ? row[i].trim() : '';

  final rows = <CsvImportRow>[];
  var invalid = 0;
  for (final row in table.skip(1)) {
    final date = _parseDate(cell(row, iDate));
    final title = cell(row, iTitle);
    final type = cell(row, iType).toLowerCase();
    final amount = parseAmount(cell(row, iAmount));
    final isExpense = type == 'expense';
    final isIncome = type == 'income';
    if (date == null ||
        title.isEmpty ||
        amount == null ||
        amount <= 0 ||
        (!isExpense && !isIncome)) {
      invalid++;
      continue;
    }
    final category = cell(row, iCategory);
    final wallet = cell(row, iWallet);
    rows.add(
      CsvImportRow(
        date: date,
        title: title,
        category: category.isEmpty ? 'Other' : category,
        wallet: wallet.isEmpty ? 'Cash' : wallet,
        isExpense: isExpense,
        amount: amount,
        note: cell(row, iNote),
      ),
    );
  }
  return CsvImportResult(rows, invalid);
}
