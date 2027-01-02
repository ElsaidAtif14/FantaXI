import 'package:fantasy/core/error/error_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ErrorModel.fromJson', () {
    test('parses detail and status from a map', () {
      final model = ErrorModel.fromJson(<String, dynamic>{
        'detail': 'Something went wrong',
        'status': 500,
      });

      expect(model.errorMessage, 'Something went wrong');
      expect(model.status, 500);
    });

    test('throws when fields are missing', () {
      expect(
        () => ErrorModel.fromJson(<String, dynamic>{}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => ErrorModel.fromJson(<String, dynamic>{'detail': 'only detail'}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => ErrorModel.fromJson(<String, dynamic>{'status': 500}),
        throwsA(isA<TypeError>()),
      );
    });

    test('throws when field types are wrong or null', () {
      expect(
        () => ErrorModel.fromJson(<String, dynamic>{
          'detail': null,
          'status': 500,
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => ErrorModel.fromJson(<String, dynamic>{
          'detail': 'message',
          'status': null,
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => ErrorModel.fromJson(<String, dynamic>{
          'detail': 123,
          'status': '500',
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });
}
