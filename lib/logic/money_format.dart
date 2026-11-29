/// Formats money like "Ks 1,234" (no decimals) and can hide the amount for
/// privacy mode ("Ks ••••"). Pure Dart so it can be unit tested.
class MoneyFormat {
  final String symbol; // e.g. 'Ks'
  final bool masked;

  const MoneyFormat(this.symbol, {this.masked = false});

  static const String maskText = '••••';

  String format(num value) {
    if (masked) return '$symbol $maskText';
    final rounded = value.isNaN || value.isInfinite ? 0 : value.round();
    final negative = rounded < 0;
    final digits = rounded.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return '${negative ? '-' : ''}$symbol $buffer';
  }
}
