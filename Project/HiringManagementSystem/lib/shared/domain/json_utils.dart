/// Small pure-Dart helpers for value equality and strict JSON parsing.
bool listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool mapEquals<K, V>(Map<K, V> a, Map<K, V> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

DateTime parseUtc(Object? raw) {
  if (raw is! String) {
    throw FormatException('Expected ISO-8601 UTC timestamp string, got $raw');
  }
  return DateTime.parse(raw).toUtc();
}

DateTime? parseNullableUtc(Object? raw) {
  if (raw == null) return null;
  return parseUtc(raw);
}

List<String> parseStringList(Object? raw) {
  if (raw is! List<Object?>) return const <String>[];
  return List<String>.unmodifiable(raw.whereType<String>());
}

Map<String, String> parseStringMap(Object? raw) {
  if (raw is! Map<Object?, Object?>) return const <String, String>{};
  final result = <String, String>{};
  for (final entry in raw.entries) {
    if (entry.key is String && entry.value is String) {
      result[entry.key! as String] = entry.value! as String;
    }
  }
  return Map<String, String>.unmodifiable(result);
}

Map<String, Object?> expectJsonMap(Object? raw) {
  if (raw is Map<String, Object?>) return raw;
  if (raw is Map<Object?, Object?>) {
    return raw.map((k, v) => MapEntry(k.toString(), v));
  }
  throw FormatException('Expected JSON object, got $raw');
}

T parseEnum<T extends Enum>(List<T> values, Object? raw, {T? fallback}) {
  if (raw is String) {
    for (final v in values) {
      if (v.name == raw) return v;
    }
  }
  if (fallback != null) return fallback;
  throw FormatException('Unknown enum value "$raw" for $T');
}
