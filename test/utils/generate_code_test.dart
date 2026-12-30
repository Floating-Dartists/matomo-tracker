import 'package:flutter_test/flutter_test.dart';
import 'package:matomo_tracker/utils/generate_code.dart';

void main() {
  test('should generate a stable code of 6 characters', () {
    final codes = <String>{};
    for (var i = 0; i < 1000; i++) {
      final code = generateCode('content-$i');
      expect(code, matches(RegExp(r'^[0-9A-Z]{6}$')));
      expect(generateCode('content-$i'), code);
      codes.add(code);
    }
    expect(codes, hasLength(greaterThan(990)));
    expect(generateCode(''), hasLength(6));
  });
}
