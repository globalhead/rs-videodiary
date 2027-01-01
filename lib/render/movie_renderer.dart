import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:rs_video_engine/rs_video_engine.dart';

import '../data/folders.dart';
import '../domain/clip.dart';
import '../domain/movie.dart';
import '../domain/movie_rules.dart';
import '../ui/overlay/caption_layout.dart';

/* *****************************************
 *
 * Turns a movie into one video file.
 *
 * The dates and captions are drawn here, with the same layout the preview
 * uses, into small transparent pictures. The iPhone side then lays the
 * clips end to end, fits each into the 16:9 frame with black bars, and puts
 * each clip's picture on top while that clip plays.
 *
 */
class MovieRenderer {
  ///
  /// Creates the renderer.
  ///
  MovieRenderer({
    required this.engine,
    required this.folders,
    required this.localeName,
  });

  final VideoEngine engine;
  final Folders folders;
  final String localeName;

  ///
  /// Renders [movie] made of [clips] and returns the finished file's path.
  /// [videoPath] says where each clip's file is.
  ///
  Future<String> render({
    required Movie movie,
    required List<Clip> clips,
    required String Function(Clip) videoPath,
  }) async {
    final dir = await folders.freshTemp('render');
    final size = movie.style
        .copyWith(quality: effectiveQuality(movie.style, clips))
        .frameSize;
    final frame = Size(size.width.toDouble(), size.height.toDouble());
    final entries = <RenderClip>[];
    for (var i = 0; i < clips.length; i++) {
      final overlay = await _drawOverlay(
        clips[i],
        movie.style,
        frame,
        '${dir.path}/overlay-$i.rgba',
      );
      entries.add(
        RenderClip(
          path: videoPath(clips[i]),
          sound: clips[i].sound,
          overlayPath: overlay?.path,
          overlayRect: overlay?.rect,
        ),
      );
    }
    final output = '${dir.path}/${fileNameFor(movie.name)}.mov';
    await engine.render(
      _job(movie.style, entries, size.width, size.height, output),
    );
    return output;
  }

  ///
  /// The job the preview plays for [movie] made of [clips]: the render's,
  /// at a smaller size of the same shape and without the captions, which
  /// the preview draws itself. The clips, their sound, the speed and the
  /// beat are laid out exactly as in the render. Nothing is written; the
  /// iPhone side keeps the beat's sound in the preview folder of [Folders.temp].
  ///
  RenderJob previewJob({
    required Movie movie,
    required List<Clip> clips,
    required String Function(Clip) videoPath,
  }) {
    final landscape = movie.style.orientation == MovieOrientation.landscape;
    return _job(
      movie.style,
      [for (final c in clips) RenderClip(path: videoPath(c), sound: c.sound)],
      landscape ? 1280 : 720,
      landscape ? 720 : 1280,
      '${folders.temp.path}/preview/preview.mov',
    );
  }

  ///
  /// A job for [clips] with [style]'s speed and beat, [width] × [height]
  /// pixels, written to [output].
  ///
  static RenderJob _job(
    MovieStyle style,
    List<RenderClip> clips,
    int width,
    int height,
    String output,
  ) => RenderJob(
    clips: clips,
    width: width,
    height: height,
    outputPath: output,
    speed: style.speed,
    beatHits: style.beat == MovieBeat.none
        ? const []
        : style.beatSound.hitsIn(style.beat.seconds),
    beatEvery: style.beat.seconds,
  );

  ///
  /// A file name made from the movie's name: letters, digits, spaces and
  /// dashes only, so it works everywhere the movie is shared to.
  ///
  static String fileNameFor(String name) {
    final clean = name
        .replaceAll(RegExp(r'[^\p{L}\p{N} _-]', unicode: true), '')
        .trim();
    return clean.isEmpty ? 'Movie' : clean;
  }

  ///
  /// Draws [clip]'s date and caption into raw 8-bit RGBA pixels at [path],
  /// cropped to the text on whole pixels, and returns where in the frame
  /// they go. Null when there's no text to show.
  ///
  Future<({String path, Rect rect})?> _drawOverlay(
    Clip clip,
    MovieStyle style,
    Size frame,
    String path,
  ) async {
    final layout = CaptionLayout(
      frame: frame,
      style: style,
      clip: clip,
      localeName: localeName,
    );
    try {
      if (layout.isEmpty) return null;
      final bounds = layout.paintBounds.intersect(Offset.zero & frame);
      if (bounds.isEmpty) return null;
      // Whole pixels, so the picture's size is exactly the rect's.
      final rect = Rect.fromLTRB(
        bounds.left.floorToDouble(),
        bounds.top.floorToDouble(),
        bounds.right.ceilToDouble(),
        bounds.bottom.ceilToDouble(),
      );
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..translate(-rect.left, -rect.top);
      layout.paint(canvas);
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        rect.width.toInt(),
        rect.height.toInt(),
      );
      picture.dispose();
      final pixels = await image.toByteData();
      image.dispose();
      await File(path).writeAsBytes(pixels!.buffer.asUint8List(), flush: true);
      return (path: path, rect: rect);
    } finally {
      layout.dispose();
    }
  }
}
