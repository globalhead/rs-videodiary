import 'package:flutter_test/flutter_test.dart';
import 'package:rs_videodiary/domain/clip_look.dart';
import 'package:rs_videodiary/domain/tone.dart';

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

  group('light and colour', () {
    test('the settings survive saving and are kept in range', () {
      const look = ClipLook(
        brilliance: 0.3,
        contrast: -0.2,
        saturation: 0.5,
        vibrance: -0.4,
        vignette: 0.6,
      );
      expect(look.isPlain, isFalse);
      expect(look.hasTone, isTrue);
      expect(ClipLook.fromJson(look.toJson()), look);
      final wild = ClipLook.fromJson(const {'contrast': 5, 'vignette': -2});
      expect(wild.contrast, 1);
      expect(wild.vignette, 0);
      // A vignette alone is not a colour change, but still a change.
      const shaded = ClipLook(vignette: 0.5);
      expect(shaded.hasTone, isFalse);
      expect(shaded.isPlain, isFalse);
      // Looks saved before these existed change nothing.
      expect(ClipLook.fromJson(const {'quarterTurns': 1}).hasTone, isFalse);
    });

    test('a plain look leaves every colour alone', () {
      final (r, g, b) = Tone.apply(const ClipLook(), 0.2, 0.5, 0.9);
      expect(r, closeTo(0.2, 1e-9));
      expect(g, closeTo(0.5, 1e-9));
      expect(b, closeTo(0.9, 1e-9));
    });

    test('no saturation turns a colour grey', () {
      final (r, g, b) = Tone.apply(
        const ClipLook(saturation: -1),
        0.8,
        0.2,
        0.1,
      );
      expect(g, closeTo(r, 1e-9));
      expect(b, closeTo(r, 1e-9));
    });

    test('contrast pushes light and dark apart around the middle', () {
      const look = ClipLook(contrast: 0.5);
      expect(Tone.apply(look, 0.5, 0.5, 0.5).$1, closeTo(0.5, 1e-9));
      expect(Tone.apply(look, 0.7, 0.7, 0.7).$1, greaterThan(0.7));
      expect(Tone.apply(look, 0.3, 0.3, 0.3).$1, lessThan(0.3));
    });

    test('brilliance lifts the dark half and leaves white alone', () {
      const look = ClipLook(brilliance: 1);
      expect(Tone.apply(look, 0.25, 0.25, 0.25).$1, greaterThan(0.25));
      expect(Tone.apply(look, 1, 1, 1).$1, closeTo(1, 1e-9));
    });

    test('vibrance strengthens muted colours more than strong ones', () {
      const look = ClipLook(vibrance: 1);
      double spread((double, double, double) c) => c.$1 - c.$3;
      final muted = spread(Tone.apply(look, 0.55, 0.5, 0.45)) / 0.1;
      final strong = spread(Tone.apply(look, 0.9, 0.5, 0.1)) / 0.8;
      expect(muted, greaterThan(strong));
    });

    test('the vignette starts away from the middle and is darkest at '
        'the corners', () {
      expect(Tone.vignetteAt(1, 0.2), 0);
      expect(Tone.vignetteAt(1, 0.7), closeTo(0.375, 1e-9));
      expect(Tone.vignetteAt(1, 1), Tone.vignetteDarkest);
      expect(Tone.vignetteAt(0.5, 1), Tone.vignetteDarkest / 2);
    });
  });
}
