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
    final quality = effectiveQuality(movie.style, clips);
    final frame = Size(quality.width.toDouble(), quality.height.toDouble());
    final entries = <RenderClip>[];
    for (var i = 0; i < clips.length; i++) {
      final overlay = await _drawOverlay(
        clips[i],
        movie.style,
        frame,
        '${dir.path}/overlay-$i.png',
      );
      entries.add(
        RenderClip(
          path: videoPath(clips[i]),
          overlayPath: overlay?.path,
          overlayRect: overlay?.rect,
        ),
      );
    }
    final output = '${dir.path}/${fileNameFor(movie.name)}.mov';
    await engine.render(
      RenderJob(
        clips: entries,
        width: quality.width,
        height: quality.height,
        sound: movie.style.sound,
        outputPath: output,
      ),
    );
    return output;
  }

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
  /// Draws [clip]'s date and caption into a PNG at [path], cropped to the
  /// text, and returns where in the frame it goes. Null when there's no
  /// text to show.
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
      final rect = layout.paintBounds.intersect(Offset.zero & frame);
      if (rect.isEmpty) return null;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..translate(-rect.left, -rect.top);
      layout.paint(canvas);
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        rect.width.round(),
        rect.height.round(),
      );
      picture.dispose();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await File(path).writeAsBytes(png!.buffer.asUint8List(), flush: true);
      return (path: path, rect: rect);
    } finally {
      layout.dispose();
    }
  }
}
