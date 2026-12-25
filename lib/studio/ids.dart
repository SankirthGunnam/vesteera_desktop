import 'dart:math';

final Random _random = Random.secure();

/// A new customer id: 128 random bits as 32 hex characters. Generated once,
/// automatically, when a customer is first saved, and never shown to the tailor.
String newCustomerId() {
  final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}
