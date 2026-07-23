import 'package:flutter_test/flutter_test.dart';
import 'package:local_chat_app/setup/data/username.dart';

void main() {
  group('validateUsername', () {
    test('accepts a valid username', () {
      expect(validateUsername('usman'), isNull);
      expect(validateUsername('a.b_c9'), isNull);
    });

    test('rejects too short / too long', () {
      expect(validateUsername('ab'), isNotNull);
      expect(validateUsername('a' * 21), isNotNull);
    });

    test('rejects illegal characters', () {
      expect(validateUsername('Usman'), isNotNull); // uppercase
      expect(validateUsername('has space'), isNotNull);
      expect(validateUsername('emoji😀'), isNotNull);
    });
  });
}
