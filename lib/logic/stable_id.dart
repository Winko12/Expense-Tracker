/// Dart's String.hashCode changes between runs, so it cannot be used for
/// notification ids that must be found again later. FNV-1a is stable.
int stableHash(String text) {
  var hash = 0x811c9dc5;
  for (final unit in text.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash;
}

/// A notification id in [base, base + 100,000,000).
int notificationIdFor(String key, {int base = 100000000}) =>
    base + stableHash(key) % 100000000;
