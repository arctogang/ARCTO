import 'package:flutter_test/flutter_test.dart';

import 'package:arcto_reader_app/models/secret_code.dart';

void main() {
  test('секретная фраза открывает казино в разных написаниях', () {
    expect(isCasinoCode('Казино ТрадиционалЪ'), isTrue);
    expect(isCasinoCode('казино ТрадицоналЪ'), isTrue);
    expect(isCasinoCode('  казино традиционал '), isTrue);
    expect(isCasinoCode('казино  ТРАДИЦИОНАЛЬ'), isTrue);
    expect(isCasinoCode('казино'), isFalse);
    expect(isCasinoCode('дугин'), isFalse);
  });
}
