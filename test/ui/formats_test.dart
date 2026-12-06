import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:rs_videodiary/ui/common/formats.dart';

///
/// How lengths are written on tiles and the cutting screen.
///
void main() {
  setUpAll(() async {
    await initializeDateFormatting();
  });

  test('a clip length is written to the nearest half second', () {
    expect(formatSeconds(const Duration(milliseconds: 1500), 'en_US'), '1.5');
    expect(formatSeconds(const Duration(milliseconds: 1533), 'en_US'), '1.5');
    expect(formatSeconds(const Duration(seconds: 12), 'en_US'), '12');
    expect(formatSeconds(const Duration(milliseconds: 100), 'en_US'), '0.5');
  });

  test('German writes a comma', () {
    expect(formatSeconds(const Duration(milliseconds: 2500), 'de_DE'), '2,5');
  });
}
