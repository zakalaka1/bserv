import 'package:bserv/data/appointments/appointment_repository.dart';
import 'package:bserv/data/blocked_phones/blocked_phone_repository.dart';
import 'package:bserv/services/phone_dialer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('phoneDigits', () {
    test('keeps only the digits, whatever the punctuation', () {
      for (final input in [
        '416-555-0182',
        '416 555 0182',
        '4165550182',
        '(416) 555-0182',
      ]) {
        expect(phoneDigits(input), '4165550182');
      }
    });

    test('is empty when the value holds no digits', () {
      expect(phoneDigits(''), '');
      expect(phoneDigits('   '), '');
      expect(phoneDigits('--'), '');
    });
  });

  group('isBlockablePhone', () {
    test('accepts the saved ten-digit form', () {
      expect(isBlockablePhone('416-555-0182'), isTrue);
      expect(isBlockablePhone('4165550182'), isTrue);
    });

    test('refuses values that cannot key a ten-digit document', () {
      expect(isBlockablePhone(''), isFalse);
      expect(isBlockablePhone('41655'), isFalse);
      expect(isBlockablePhone('1-416-555-0182'), isFalse);
    });
  });

  group('phoneDialUri', () {
    test('hands the dialer the digits of a stored NA number', () {
      for (final input in [
        '416-555-0182',
        '416 555 0182',
        '4165550182',
        '(416) 555-0182',
      ]) {
        expect(phoneDialUri(input), Uri.parse('tel:4165550182'));
      }
    });

    test('has nothing to dial when the value holds no digits', () {
      expect(phoneDialUri(''), isNull);
      expect(phoneDialUri('   '), isNull);
      expect(phoneDialUri('--'), isNull);
    });
  });

  group('formatPhoneNumber', () {
    test('saves every accepted input form as 999-999-9999', () {
      const accepted = ['4165550182', '416-555-0182', '416-5550182'];
      for (final input in accepted) {
        expect(formatPhoneNumber(input), '416-555-0182');
      }
    });

    test('trims surrounding whitespace', () {
      expect(formatPhoneNumber('  416-555-0182  '), '416-555-0182');
    });

    test('is idempotent', () {
      final once = formatPhoneNumber('4165550182');
      expect(formatPhoneNumber(once), once);
    });

    test('leaves input without ten digits trimmed but otherwise untouched', () {
      expect(formatPhoneNumber(''), '');
      expect(formatPhoneNumber('  41655  '), '41655');
    });
  });

  group('formatPostalCode', () {
    test('saves every accepted input form as A9A 9A9', () {
      const accepted = ['M5V2T6', 'm5v2t6', 'M5V 2T6', 'm5v 2t6'];
      for (final input in accepted) {
        expect(formatPostalCode(input), 'M5V 2T6');
      }
    });

    test('drops separators and uppercases', () {
      expect(formatPostalCode('  m5v-2t6 '), 'M5V 2T6');
    });

    test('is idempotent', () {
      final once = formatPostalCode('m5v2t6');
      expect(formatPostalCode(once), once);
    });

    test('leaves input without six characters trimmed and uppercased', () {
      expect(formatPostalCode(''), '');
      expect(formatPostalCode('  m5v '), 'M5V');
    });
  });
}
