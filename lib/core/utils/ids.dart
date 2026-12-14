import 'package:uuid/uuid.dart';

abstract final class Ids {
  static const _uuid = Uuid();

  static String newId() => _uuid.v4();

  /// Stable 31-bit positive integer derived from [key] (FNV-1a).
  /// Used for notification ids, which must be ints and stable across launches.
  static int notificationId(String key) {
    var hash = 0x811c9dc5;
    for (final unit in key.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash & 0x7FFFFFFF;
  }
}
