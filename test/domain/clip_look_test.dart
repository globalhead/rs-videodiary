import 'package:flutter_test/flutter_test.dart';
import 'package:rs_videodiary/domain/clip_look.dart';

void main() {
  group('filling the frame', () {
    test('a picture shown whole has no crop', () {
      expect(const ClipLook().cropFor(9 / 16), isNull);
    });

    test('a tall picture keeps its full width and a 16:9 band', () {
      final crop = const ClipLook(fill: true).cropFor(9 / 16)!;
      expect(crop.width, 1);
      expect(crop.height, closeTo((9 / 16) / (16 / 9), 1e-9));
      // Centred top to bottom.
      expect(crop.top, closeTo((1 - crop.height) / 2, 1e-9));
      expect(crop.left, 0);
    });

    test('in a portrait frame, a wide picture keeps a tall band', () {
      final crop = const ClipLook(fill: true).cropFor(16 / 9, frame: 9 / 16)!;
      expect(crop.height, 1);
      expect(crop.width, closeTo((9 / 16) / (16 / 9), 1e-9));
      // A portrait picture already fits a portrait frame.
      final tall = const ClipLook(fill: true).cropFor(9 / 16, frame: 9 / 16)!;
      expect(tall.width, closeTo(1, 1e-9));
      expect(tall.height, closeTo(1, 1e-9));
    });

    test('a wide picture keeps its full height and loses its sides', () {
      final crop = const ClipLook(fill: true).cropFor(2)!;
      expect(crop.height, 1);
      expect(crop.width, closeTo((16 / 9) / 2, 1e-9));
    });

    test('enlarging shows less, and moving reaches the edges', () {
      const look = ClipLook(fill: true, zoom: 2, panX: -1, panY: 1);
      final crop = look.cropFor(16 / 9)!;
      expect(crop.width, 0.5);
      expect(crop.height, 0.5);
      expect(crop.left, 0); // Its left edge.
      expect(crop.top, 0.5); // Its bottom.
    });

    test('zoom and position stay within range', () {
      final look = const ClipLook().copyWith(zoom: 9, panX: -3, panY: 3);
      expect(look.zoom, ClipLook.maxZoom);
      expect(look.panX, -1);
      expect(look.panY, 1);
    });

    test('a filled picture is not plain, and survives saving', () {
      const look = ClipLook(fill: true, zoom: 1.5, panX: 0.25, panY: -0.5);
      expect(look.isPlain, isFalse);
      expect(ClipLook.fromJson(look.toJson()), look);
      // Looks saved before filling existed show the picture whole.
      expect(ClipLook.fromJson(const {'quarterTurns': 1}).fill, isFalse);
    });
  });
}
