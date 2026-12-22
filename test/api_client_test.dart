import 'package:flutter_test/flutter_test.dart';
import 'package:thooba_gold/core/api_client.dart';

void main() {
  group('ApiClient.normalizeBaseUrl', () {
    test('adds the scheme and the /api/v1 suffix', () {
      expect(
        ApiClient.normalizeBaseUrl('192.168.1.5:8081/schemeerp'),
        'http://192.168.1.5:8081/schemeerp/api/v1',
      );
    });

    test('keeps an https scheme the user typed', () {
      expect(
        ApiClient.normalizeBaseUrl('https://erp.example.com'),
        'https://erp.example.com/api/v1',
      );
    });

    test('does not double up an existing /api/v1', () {
      const url = 'http://localhost:8081/schemeerp/api/v1';
      expect(ApiClient.normalizeBaseUrl(url), url);
    });

    test('strips trailing slashes', () {
      expect(
        ApiClient.normalizeBaseUrl('http://localhost:8081/schemeerp///'),
        'http://localhost:8081/schemeerp/api/v1',
      );
    });

    test('trims surrounding whitespace', () {
      expect(
        ApiClient.normalizeBaseUrl('  localhost:8081/schemeerp  '),
        'http://localhost:8081/schemeerp/api/v1',
      );
    });

    test('falls back to the default when given an empty string', () {
      expect(ApiClient.normalizeBaseUrl('   '), ApiClient.defaultBaseUrl);
    });
  });

  group('ApiClient.rootOf', () {
    test('drops the /api/v1 suffix', () {
      expect(
        ApiClient.rootOf('http://localhost:8081/schemeerp/api/v1'),
        'http://localhost:8081/schemeerp',
      );
    });
  });

  group('ApiException', () {
    test('exposes the first message for a field', () {
      final e = ApiException(
        'The given data was invalid.',
        statusCode: 422,
        errors: {
          'phone': ['The phone has already been taken.', 'Second message.'],
        },
      );

      expect(e.isValidation, isTrue);
      expect(e.isUnauthorized, isFalse);
      expect(e.fieldError('phone'), 'The phone has already been taken.');
      expect(e.fieldError('name'), isNull);
    });

    test('flags a 401 as unauthorized', () {
      expect(ApiException('nope', statusCode: 401).isUnauthorized, isTrue);
    });
  });
}
