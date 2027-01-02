import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:rs_video_engine/rs_video_engine.dart';

import '../../domain/clip.dart';
import '../../domain/movie.dart';
import '../../domain/movie_rules.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../render/movie_renderer.dart';
import '../common/buttons.dart';
import '../common/clip_tile.dart';
import '../common/formats.dart';
import '../library_scope.dart';
import '../theme.dart';

/* *****************************************
 *
 * Renders the movie, showing how far along it is, with its clips passing
 * along the bottom as a train of thumbnails, then saves it to the camera
 * roll and offers the share sheet.
 *
 */
class RenderScreen extends StatefulWidget {
  ///
  /// Creates the screen for the movie with [movieId], or only of the
  /// clips in [only].
  ///
  const RenderScreen({
    super.key,
    required this.movieId,
    this.only,
    this.quality,
  });

  final String movieId;

  /// The quality asked for just before rendering, used in place of the
  /// movie's own without changing it; null for the movie's.
  final MovieQuality? quality;

  /// Only these clips, in the movie's order; null for all of them.
  final Set<String>? only;

  ///
  /// Creates the state that runs the render.
  ///
  @override
  State<RenderScreen> createState() => _RenderScreenState();
}

/* *****************************************
 *
 * The stages of a render, as the screen shows them.
 *
 */
enum _Stage { rendering, saved, notSaved, failed }

/* *****************************************
 *
 * Starts the render, asks the iPhone side for progress a few times a
 * second, and keeps the finished file's path for sharing.
 *
 */
class _RenderScreenState extends State<RenderScreen> {
  _Stage _stage = _Stage.rendering;
  double _progress = 0;

  /// What went wrong when the render failed, in the engine's words, shown
  /// small under the message so a screenshot says why.
  String? _failure;
  String? _output;
  Timer? _poll;

  /// The clips being rendered, in the movie's order.
  late final List<Clip> _clips;

  ///
  /// Starts rendering as soon as the screen opens.
  ///
  @override
  void initState() {
    super.initState();
    final controller = LibraryScope.read(context);
    final movie = controller.movieById(widget.movieId);
    _clips = movie == null
        ? const []
        : controller.clipsOf(movie, only: widget.only);
    unawaited(_render());
  }

  ///
  /// Stops asking for progress.
  ///
  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  ///
  /// Renders, then saves to Photos. A stopped render closes the screen.
  ///
  Future<void> _render() async {
    final controller = LibraryScope.read(context);
    var movie = controller.movieById(widget.movieId)!;
    if (widget.quality case final quality?) {
      movie = movie.copyWith(style: movie.style.copyWith(quality: quality));
    }
    final renderer = MovieRenderer(
      engine: controller.engine,
      folders: controller.folders,
      localeName: controller.localeName,
    );
    _poll = Timer.periodic(const Duration(milliseconds: 250), (_) async {
      final p = await controller.engine.renderProgress();
      if (mounted && _stage == _Stage.rendering) setState(() => _progress = p);
    });
    try {
      final output = await renderer.render(
        movie: movie,
        clips: controller.clipsOf(movie, only: widget.only),
        videoPath: controller.videoPath,
      );
      _poll?.cancel();
      final saved = await controller.engine.saveToPhotos(output);
      if (!mounted) return;
      setState(() {
        _output = output;
        _stage = saved ? _Stage.saved : _Stage.notSaved;
      });
    } on RenderCancelled {
      _poll?.cancel();
      if (mounted) Navigator.of(context).pop();
    } on Object catch (error) {
      _poll?.cancel();
      if (!mounted) return;
      setState(() {
        _stage = _Stage.failed;
        _failure = error is PlatformException
            ? (error.message ?? error.code)
            : '$error';
      });
    }
  }

  ///
  /// Draws the progress while rendering, then the result and its buttons.
  /// Going back is blocked while rendering; Stop is the way out.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.read(context);
    final rendering = _stage == _Stage.rendering;
    // A movie that isn't at normal speed says so, with its length.
    final movie = controller.movieById(widget.movieId);
    final speedNote = movie == null || movie.style.speed == 1
        ? null
        : t.renderSpeed(
            formatSpeed(movie.style.speed, controller.localeName),
            formatLength(
              movieLength(
                movie.style,
                controller.clipsOf(movie, only: widget.only),
              ),
            ),
          );
    final (icon, title) = switch (_stage) {
      _Stage.rendering => (Icons.movie_creation_outlined, t.rendering),
      _Stage.saved => (Icons.check_circle, t.renderDone),
      _Stage.notSaved => (Icons.info_outline, t.renderNotSaved),
      _Stage.failed => (Icons.error_outline, t.renderFailed),
    };
    return PopScope(
      canPop: !rendering,
      child: Scaffold(
        body: SafeArea(
          minimum: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              if (rendering)
                SizedBox.square(
                  dimension: 160,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: _progress,
                        strokeWidth: 12,
                        color: AppColors.violet,
                        backgroundColor: AppColors.violetTrack,
                      ),
                      Center(
                        child: Text(
                          '${(_progress * 100).round()}%',
                          style: AppText.bigNumber(40, AppColors.ink),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Icon(
                  icon,
                  size: 96,
                  color: _stage == _Stage.failed
                      ? AppColors.danger
                      : AppColors.violet,
                ),
              const SizedBox(height: 28),
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppText.heading.copyWith(fontSize: 26),
              ),
              if (speedNote != null) ...[
                const SizedBox(height: 10),
                Text(
                  speedNote,
                  textAlign: TextAlign.center,
                  style: AppText.body.copyWith(color: AppColors.violet),
                ),
              ],
              if (_stage == _Stage.failed && _failure != null) ...[
                const SizedBox(height: 16),
                SelectableText(
                  t.renderErrorCode(_failure!),
                  textAlign: TextAlign.center,
                  style: AppText.small,
                ),
              ],
              if (rendering) ...[
                const SizedBox(height: 24),
                // Leaving the app stops the render, so this stands out.
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  decoration: BoxDecoration(
                    color: AppColors.lavender,
                    border: Border.all(color: AppColors.violet, width: 2),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.violet,
                        size: 30,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          t.keepOpen,
                          style: AppText.body.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const Spacer(),
              if (rendering) ...[
                ClipTrain(
                  clips: _clips,
                  ready: (_progress * _clips.length).floor(),
                ),
                const SizedBox(height: 20),
              ],
              if (rendering)
                PrimaryButton(
                  label: t.stop,
                  dark: true,
                  onPressed: () => controller.engine.cancelRender(),
                )
              else ...[
                if (_output != null) ...[
                  PrimaryButton(
                    label: t.share,
                    icon: Icons.ios_share,
                    dark: true,
                    onPressed: () => controller.engine.share(_output!),
                  ),
                  const SizedBox(height: 12),
                ],
                PrimaryButton(
                  label: t.done,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/* *****************************************
 *
 * The movie's clips as a train of thumbnails that runs from right to left
 * as the render goes on: the clips done so far lined up against the right
 * edge, with a grey slot after them for the one being worked on. Each
 * time a clip is done, the whole train slides one place to the left and
 * the clip's thumbnail fades into its slot; the first clips leave off the
 * left edge once the row is full.
 *
 */
class ClipTrain extends StatelessWidget {
  ///
  /// Creates the train for [clips], of which the first [ready] are done.
  ///
  const ClipTrain({super.key, required this.clips, required this.ready});

  final List<Clip> clips;
  final int ready;

  static const double _size = 56;
  static const double _gap = 6;
  static const _slide = Duration(milliseconds: 450);

  ///
  /// Draws the train, slid so its newest slot sits at the right edge.
  ///
  @override
  Widget build(BuildContext context) {
    final done = ready.clamp(0, clips.length);
    // The grey slot counts as a car while a clip is still being worked on.
    final cars = done < clips.length ? done + 1 : done;
    const step = _size + _gap;
    return SizedBox(
      height: _size,
      child: LayoutBuilder(
        builder: (context, box) {
          final shift = box.maxWidth - cars * step + _gap;
          return ClipRect(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: shift),
              duration: _slide,
              curve: Curves.easeOutCubic,
              builder: (context, x, _) => Stack(
                children: [
                  for (var i = 0; i < cars; i++)
                    Positioned(
                      left: x + i * step,
                      top: 0,
                      width: _size,
                      height: _size,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: AnimatedSwitcher(
                          duration: _slide,
                          // Both fill the car while one fades into the
                          // other.
                          layoutBuilder: (current, previous) => Stack(
                            fit: StackFit.expand,
                            children: [...previous, ?current],
                          ),
                          child: i < done
                              ? ClipThumbnail(
                                  key: ValueKey('train-$i'),
                                  clip: clips[i],
                                )
                              : const ColoredBox(
                                  key: ValueKey('train-waiting'),
                                  color: AppColors.panel,
                                ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
