import 'dart:math';

/// Rounds a money value to 2 decimals so repeated additions of doubles
/// (e.g. 0.1 + 0.2) never leave visible floating point noise behind.
double roundMoney(double value) {
  if (value.isNaN || value.isInfinite) return 0.0;
  return (value * 100).roundToDouble() / 100;
}

/// Sums amounts and rounds the final result once.
double sumMoney(Iterable<double> values) {
  double total = 0.0;
  for (final v in values) {
    total += v;
  }
  return roundMoney(total);
}

const _burmeseDigits = {
  '၀': '0',
  '၁': '1',
  '၂': '2',
  '၃': '3',
  '၄': '4',
  '၅': '5',
  '၆': '6',
  '၇': '7',
  '၈': '8',
  '၉': '9',
};

/// Parses a user typed amount. Accepts thousands separators ("1,000"),
/// spaces, and Burmese digits ("၁၂၀၀"). Returns null if it is not a number.
double? parseAmount(String? input) {
  if (input == null) return null;
  var text = input.trim();
  if (text.isEmpty) return null;
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    final ch = String.fromCharCode(rune);
    buffer.write(_burmeseDigits[ch] ?? ch);
  }
  text = buffer.toString().replaceAll(',', '').replaceAll(RegExp(r'\s'), '');
  final value = double.tryParse(text);
  if (value == null || value.isNaN || value.isInfinite) return null;
  return roundMoney(value);
}

/// Collision-resistant id without extra packages.
String newId() {
  final micros = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final rand = Random.secure().nextInt(0x7fffffff).toRadixString(36);
  return '$micros-$rand';
}
