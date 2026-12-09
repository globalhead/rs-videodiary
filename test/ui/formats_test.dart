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

  test('a clip length is written to the nearest tenth of a second', () {
    expect(formatSeconds(const Duration(milliseconds: 1500), 'en_US'), '1.5');
    expect(formatSeconds(const Duration(milliseconds: 1533), 'en_US'), '1.5');
    expect(formatSeconds(const Duration(milliseconds: 2270), 'en_US'), '2.3');
    expect(formatSeconds(const Duration(seconds: 12), 'en_US'), '12');
    expect(formatSeconds(const Duration(milliseconds: 40), 'en_US'), '0.1');
  });

  test('storage is written in the largest fitting unit', () {
    expect(formatBytes(512, 'en_US'), '512 B');
    expect(formatBytes(4200000000, 'en_US'), '4.2 GB');
    expect(formatBytes(4200000000, 'de_DE'), '4,2 GB');
    expect(formatBytes(128000000000, 'en_US'), '128 GB');
  });

  test('German writes a comma', () {
    expect(formatSeconds(const Duration(milliseconds: 2500), 'de_DE'), '2,5');
  });
}
