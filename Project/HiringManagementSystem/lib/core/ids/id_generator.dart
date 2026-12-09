import 'dart:math';

/// Generates opaque entity and idempotency request identifiers.
abstract interface class IdGenerator {
  String nextId(String prefix);
  String nextRequestId();
}

/// Cryptographically random opaque ID generator using Dart's [Random.secure].
class SecureIdGenerator implements IdGenerator {
  SecureIdGenerator() : _random = Random.secure();

  final Random _random;

  String _hex(int byteCount) {
    final buffer = StringBuffer();
    for (var i = 0; i < byteCount; i++) {
      buffer.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  @override
  String nextId(String prefix) => '${prefix}_${_hex(8)}';

  @override
  String nextRequestId() => 'req_${_hex(12)}';
}

/// Sequential deterministic ID generator for tests and repeatable fixtures.
class DeterministicIdGenerator implements IdGenerator {
  DeterministicIdGenerator({int startAt = 1}) : _counter = startAt;

  int _counter;

  @override
  String nextId(String prefix) {
    final value = _counter++;
    return '${prefix}_${value.toString().padLeft(4, '0')}';
  }

  @override
  String nextRequestId() => nextId('req');
}
