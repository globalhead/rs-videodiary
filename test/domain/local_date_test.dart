import 'package:flutter_test/flutter_test.dart';
import 'package:rs_videodiary/domain/local_date.dart';

///
/// Calendar-day arithmetic, parsing and ordering, including daylight-saving
/// changes.
///
void main() {
  group('LocalDate', () {
    test('counts days across month and year ends', () {
      expect(
        const LocalDate(2026, 10, 17).daysUntil(const LocalDate(2026, 11, 7)),
        21,
      );
      expect(
        const LocalDate(2026, 12, 31).daysUntil(const LocalDate(2027, 1, 1)),
        1,
      );
      expect(
        const LocalDate(2026, 11, 7).daysUntil(const LocalDate(2026, 10, 17)),
        -21,
      );
    });

    test('knows leap years', () {
      expect(
        const LocalDate(2028, 2, 28).daysUntil(const LocalDate(2028, 3, 1)),
        2,
      );
      expect(
        const LocalDate(2027, 2, 28).daysUntil(const LocalDate(2027, 3, 1)),
        1,
      );
    });

    test('ignores daylight-saving changes', () {
      // Europe and the US change their clocks around these dates.
      expect(
        const LocalDate(2026, 3, 28).daysUntil(const LocalDate(2026, 3, 30)),
        2,
      );
      expect(
        const LocalDate(2026, 10, 24).daysUntil(const LocalDate(2026, 10, 26)),
        2,
      );
      expect(
        const LocalDate(2026, 10, 31).addDays(2),
        const LocalDate(2026, 11, 2),
      );
    });

    test('adds days', () {
      expect(
        const LocalDate(2026, 10, 31).addDays(1),
        const LocalDate(2026, 11, 1),
      );
      expect(
        const LocalDate(2026, 1, 1).addDays(-1),
        const LocalDate(2025, 12, 31),
      );
    });

    test('round-trips ISO text', () {
      expect(LocalDate.parse('2026-11-07'), const LocalDate(2026, 11, 7));
      expect(const LocalDate(2026, 1, 5).toIso(), '2026-01-05');
    });

    test('rejects days that do not exist', () {
      expect(() => LocalDate.parse('2026-02-30'), throwsFormatException);
      expect(() => LocalDate.parse('2026-13-01'), throwsFormatException);
      expect(() => LocalDate.parse('7.11.2026'), throwsFormatException);
    });

    test('compares', () {
      const a = LocalDate(2026, 10, 24);
      const b = LocalDate(2026, 11, 7);
      expect(a.isBefore(b), isTrue);
      expect(b.isAfter(a), isTrue);
      expect(a == const LocalDate(2026, 10, 24), isTrue);
    });

    test('takes the local calendar day of a time', () {
      expect(
        LocalDate.fromDateTime(DateTime(2026, 10, 24, 23, 59)),
        const LocalDate(2026, 10, 24),
      );
    });
  });
}
