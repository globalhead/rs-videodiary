import 'dart:async';

import 'package:flutter/material.dart' hide Clip;

import '../../domain/caption_font.dart';
import '../../domain/clip.dart';
import '../../domain/local_date.dart';
import '../../domain/movie.dart';
import '../../domain/movie_rules.dart';
import '../../l10n/generated/app_localizations.dart';
import '../common/choice_segments.dart';
import '../common/clip_tile.dart';
import '../common/formats.dart';
import '../library_scope.dart';
import '../overlay/caption_layout.dart';
import '../theme.dart';
import 'beat_playback.dart';

///
/// Opens the movie's settings as a tall sheet. Every change is saved
/// straight away.
///
Future<void> showStyleSheet(BuildContext context, String movieId) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) =>
          _StyleSheet(movieId: movieId, scroll: scroll),
    ),
  );
}

/* *****************************************
 *
 * The movie's settings: a small preview of the first clip with its text,
 * the switches for dates and captions, their place, size, orientation,
 * playback speed, quality and font, and last the cover.
 *
 */
class _StyleSheet extends StatelessWidget {
  ///
  /// Creates the sheet for the movie with [movieId].
  ///
  const _StyleSheet({required this.movieId, required this.scroll});

  final String movieId;
  final ScrollController scroll;

  ///
  /// Draws every setting; each change saves at once.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.of(context);
    final movie = controller.movieById(movieId);
    if (movie == null) return const SizedBox.shrink();
    final style = movie.style;
    final clips = controller.clipsOf(movie);
    final sample = _sampleClip(clips, controller.today, t.sampleCaption);

    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        Text(t.movieSettings, style: AppText.title.copyWith(fontSize: 18)),
        const SizedBox(height: 12),
        // A portrait preview is kept short, so the settings stay in view.
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: AspectRatio(
              aspectRatio: style.orientation.aspect,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: ColoredBox(
                  color: AppColors.screen,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (clips.isNotEmpty) _FittedThumbnail(clip: clips.first),
                      CaptionOverlay(
                        clip: sample,
                        style: style,
                        localeName: controller.localeName,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        for (final option in MovieOption.values) ...[
          if (option != MovieOption.text) _heading(option.title(t)),
          MovieOptionControls(movieId: movieId, option: option),
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  ///
  /// The clip the preview shows text for: the first clip, with a sample
  /// caption when it has none, so the caption settings can be seen.
  ///
  static Clip _sampleClip(List<Clip> clips, LocalDate today, String caption) {
    if (clips.isNotEmpty) {
      final first = clips.first;
      return first.caption.isEmpty ? first.copyWith(caption: caption) : first;
    }
    return Clip(
      id: 'sample',
      fileName: '',
      thumbnailName: '',
      date: today,
      duration: const Duration(seconds: 1),
      width: 1920,
      height: 1080,
      hasAudio: false,
      source: ClipSource.video,
      addedAt: DateTime(2000),
      caption: caption,
    );
  }

  ///
  /// A setting's name above its choices.
  ///
  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: AppText.title),
  );
}

/* *****************************************
 *
 * The movie's settings, each of which the movie settings sheet lists in
 * turn and the preview opens one at a time from a row of tools.
 *
 */
enum MovieOption {
  text,
  position,
  size,
  orientation,
  speed,
  beat,
  quality,
  font,
  cover;

  ///
  /// The setting's full name, as a heading or a card's title.
  ///
  String title(AppLocalizations t) => switch (this) {
    text => t.toolText,
    position => t.position,
    size => t.size,
    orientation => t.orientation,
    speed => t.playbackSpeed,
    beat => t.beat,
    quality => t.quality,
    font => t.font,
    cover => t.cover,
  };

  ///
  /// The setting's short name, under its tool.
  ///
  String label(AppLocalizations t) => switch (this) {
    speed => t.speedShort,
    quality => t.qualityShort,
    _ => title(t),
  };

  ///
  /// The setting's icon on its tool.
  ///
  IconData get icon => switch (this) {
    text => Icons.short_text,
    position => Icons.vertical_align_bottom,
    size => Icons.format_size,
    orientation => Icons.screen_rotation_alt,
    speed => Icons.speed,
    beat => Icons.graphic_eq,
    quality => Icons.high_quality_outlined,
    font => Icons.font_download_outlined,
    cover => Icons.image_outlined,
  };

  ///
  /// Whether [style] has this setting other than a new movie's.
  ///
  bool changedIn(MovieStyle style) {
    const fresh = MovieStyle();
    return switch (this) {
      text =>
        style.showDates != fresh.showDates ||
            style.showCaptions != fresh.showCaptions ||
            style.datePill != fresh.datePill ||
            style.captionPill != fresh.captionPill,
      position =>
        style.position != fresh.position || style.align != fresh.align,
      size => style.size != fresh.size,
      orientation => style.orientation != fresh.orientation,
      speed => style.speed != fresh.speed,
      beat => style.beat != fresh.beat || style.beatSound != fresh.beatSound,
      quality => style.quality != fresh.quality,
      font => style.font != fresh.font,
      cover => false,
    };
  }
}

/* *****************************************
 *
 * The controls for one of the movie's settings. Every change is saved
 * straight away.
 *
 */
class MovieOptionControls extends StatelessWidget {
  ///
  /// Creates the controls for [option] of the movie with [movieId].
  ///
  const MovieOptionControls({
    super.key,
    required this.movieId,
    required this.option,
  });

  final String movieId;
  final MovieOption option;

  ///
  /// Draws the switches, choices, slider, fonts or cover.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.of(context);
    final movie = controller.movieById(movieId);
    if (movie == null) return const SizedBox.shrink();
    final style = movie.style;
    final clips = controller.clipsOf(movie);
    void set(MovieStyle s) => controller.setStyle(movieId, s);
    return switch (option) {
      MovieOption.text => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _switch(t.showDates, style.showDates, (v) {
            set(style.copyWith(showDates: v));
          }),
          _switch(t.showCaptions, style.showCaptions, (v) {
            set(style.copyWith(showCaptions: v));
          }),
          const SizedBox(height: 8),
          Text(t.datePill, style: AppText.body),
          const SizedBox(height: 8),
          // Greyed out while dates are hidden.
          ChoiceSegments<TextPill>(
            value: style.datePill,
            options: {
              TextPill.none: t.pillNone,
              TextPill.light: t.pillLight,
              TextPill.medium: t.pillMedium,
              TextPill.strong: t.pillStrong,
            },
            enabled: style.showDates ? null : {style.datePill},
            onChanged: (v) => set(style.copyWith(datePill: v)),
          ),
          const SizedBox(height: 12),
          Text(t.captionPill, style: AppText.body),
          const SizedBox(height: 8),
          // Greyed out while captions are hidden.
          ChoiceSegments<TextPill>(
            value: style.captionPill,
            options: {
              TextPill.none: t.pillNone,
              TextPill.light: t.pillLight,
              TextPill.medium: t.pillMedium,
              TextPill.strong: t.pillStrong,
            },
            enabled: style.showCaptions ? null : {style.captionPill},
            onChanged: (v) => set(style.copyWith(captionPill: v)),
          ),
        ],
      ),
      MovieOption.position => Column(
        children: [
          ChoiceSegments<CaptionPosition>(
            value: style.position,
            options: {
              CaptionPosition.top: t.positionTop,
              CaptionPosition.middle: t.positionMiddle,
              CaptionPosition.bottom: t.positionBottom,
            },
            onChanged: (v) => set(style.copyWith(position: v)),
          ),
          const SizedBox(height: 8),
          ChoiceSegments<CaptionAlign>(
            value: style.align,
            options: {
              CaptionAlign.left: t.alignLeft,
              CaptionAlign.center: t.alignCenter,
              CaptionAlign.right: t.alignRight,
            },
            onChanged: (v) => set(style.copyWith(align: v)),
          ),
        ],
      ),
      MovieOption.size => ChoiceSegments<CaptionSize>(
        value: style.size,
        options: {
          CaptionSize.small: t.sizeSmall,
          CaptionSize.medium: t.sizeMedium,
          CaptionSize.large: t.sizeLarge,
        },
        onChanged: (v) => set(style.copyWith(size: v)),
      ),
      MovieOption.orientation => ChoiceSegments<MovieOrientation>(
        value: style.orientation,
        options: {
          MovieOrientation.landscape: t.landscape,
          MovieOrientation.portrait: t.portrait,
        },
        onChanged: (v) => set(style.copyWith(orientation: v)),
      ),
      MovieOption.speed => _SpeedSlider(
        style: style,
        clips: clips,
        onChanged: (v) => set(style.copyWith(speed: v)),
      ),
      MovieOption.beat => _beatControls(context, t, style, clips, set),
      MovieOption.quality => _qualityControls(t, style, clips, set),
      MovieOption.font => Column(
        children: [
          for (final font in CaptionFont.values)
            _FontRow(
              font: font,
              sample: t.sampleCaption,
              selected: font == style.font,
              onTap: () => set(style.copyWith(font: font)),
            ),
        ],
      ),
      MovieOption.cover => _CoverRow(movie: movie, clips: clips),
    };
  }

  ///
  /// The beat choices, and how many clips don't fit the chosen beat: a
  /// clip fits when it plays for the beat's length or a multiple of it.
  ///
  Widget _beatControls(
    BuildContext context,
    AppLocalizations t,
    MovieStyle style,
    List<Clip> clips,
    ValueChanged<MovieStyle> set,
  ) {
    final every = style.beat.seconds;
    final misfits = every == 0
        ? 0
        : clips.where((c) {
            final played = c.duration.inMilliseconds / 1000 / style.speed;
            final hits = played / every;
            return hits < 0.95 || (hits - hits.round()).abs() > 0.05;
          }).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChoiceSegments<MovieBeat>(
          value: style.beat,
          options: {
            for (final beat in MovieBeat.values)
              beat: beat == MovieBeat.none ? t.beatOff : beat.short,
          },
          onChanged: (v) => set(style.copyWith(beat: v)),
        ),
        const SizedBox(height: 12),
        // What the beat sounds like; choosing one plays a beat of it.
        // Greyed out while the beat is off.
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final sound in BeatSound.values)
              ChoiceChip(
                label: Text(_beatSoundName(t, sound)),
                selected: style.beatSound == sound,
                onSelected: every == 0
                    ? null
                    : (_) {
                        set(style.copyWith(beatSound: sound));
                        playBeatOnce(
                          LibraryScope.read(context).engine,
                          sound,
                          every,
                        );
                      },
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(t.beatHint, style: AppText.small),
        if (misfits > 0) ...[
          const SizedBox(height: 4),
          Text(
            t.beatMisfits(misfits),
            style: AppText.small.copyWith(color: AppColors.violet),
          ),
        ],
      ],
    );
  }

  ///
  /// The name shown for the beat's [sound].
  ///
  static String _beatSoundName(AppLocalizations t, BeatSound sound) =>
      switch (sound) {
        BeatSound.heartbeat => t.beatHeartbeat,
        BeatSound.techno => t.beatTechno,
      };

  ///
  /// The quality choices, greyed out above what the clips allow, and why.
  ///
  Widget _qualityControls(
    AppLocalizations t,
    MovieStyle style,
    List<Clip> clips,
    ValueChanged<MovieStyle> set,
  ) {
    final qualities = availableQualities(clips);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChoiceSegments<MovieQuality>(
          value: effectiveQuality(style, clips),
          options: {
            MovieQuality.hd720: '720p',
            MovieQuality.hd1080: '1080p',
            MovieQuality.uhd4K: '4K',
          },
          enabled: qualities.toSet(),
          onChanged: (v) => set(style.copyWith(quality: v)),
        ),
        if (!qualities.contains(MovieQuality.uhd4K))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(t.only4K, style: AppText.small),
          ),
      ],
    );
  }

  ///
  /// A row with a label and a switch.
  ///
  Widget _switch(String label, bool value, ValueChanged<bool> onChanged) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: AppText.body),
        value: value,
        onChanged: onChanged,
      );
}

/* *****************************************
 *
 * The movie's cover on the home screen: a small picture of it and a
 * button that opens the movie's clips to choose from. Without clips, a
 * note that the home screen shows the movie's name.
 *
 */
class _CoverRow extends StatelessWidget {
  ///
  /// Creates the row for [movie] and its [clips] in order.
  ///
  const _CoverRow({required this.movie, required this.clips});

  final Movie movie;
  final List<Clip> clips;

  ///
  /// Draws the cover and the button, or the note.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cover = coverClip(movie, clips);
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 96,
            height: 54,
            child: cover == null
                ? const ColoredBox(color: AppColors.lavender)
                : ClipThumbnail(clip: cover),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: cover == null
              ? Text(t.coverEmpty, style: AppText.small)
              : const SizedBox.shrink(),
        ),
        const SizedBox(width: 8),
        // Greyed out until the movie has clips to choose from.
        OutlinedButton(
          onPressed: cover == null
              ? null
              : () async {
                  final chosen = await showCoverPicker(
                    context,
                    clips: clips,
                    current: cover.id,
                  );
                  if (chosen != null && context.mounted) {
                    await LibraryScope.read(context).setCover(movie.id, chosen);
                  }
                },
          child: Text(t.chooseCover),
        ),
      ],
    );
  }
}

///
/// Shows the movie's [clips] as a grid to choose the cover from, with
/// [current] ticked. Returns the chosen clip's id, or null when closed.
///
Future<String?> showCoverPicker(
  BuildContext context, {
  required List<Clip> clips,
  required String current,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  builder: (context) {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, scroll) => CustomScrollView(
        controller: scroll,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            sliver: SliverToBoxAdapter(
              child: Text(
                t.chooseCoverTitle,
                style: AppText.title.copyWith(fontSize: 18),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
              ),
              itemCount: clips.length,
              itemBuilder: (context, i) {
                final clip = clips[i];
                final chosen = clip.id == current;
                return Semantics(
                  button: true,
                  selected: chosen,
                  label: [
                    formatDay(clip.date, controller.localeName),
                    if (clip.caption.isNotEmpty) clip.caption,
                  ].join(', '),
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(clip.id),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipThumbnail(clip: clip),
                        if (chosen) ...[
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border.fromBorderSide(
                                BorderSide(color: AppColors.violet, width: 3),
                              ),
                            ),
                          ),
                          const Positioned(
                            right: 6,
                            bottom: 6,
                            child: Icon(
                              Icons.check_circle,
                              color: AppColors.violet,
                              shadows: [Shadow(blurRadius: 3)],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  },
);

/* *****************************************
 *
 * A clip's thumbnail shown whole inside the 16:9 frame, with black bars,
 * the way the movie shows it.
 *
 */
class _FittedThumbnail extends StatelessWidget {
  ///
  /// Creates the picture for [clip].
  ///
  const _FittedThumbnail({required this.clip});

  final Clip clip;

  ///
  /// Draws the thumbnail at the clip's own shape, centred.
  ///
  @override
  Widget build(BuildContext context) {
    return Center(
      child: AspectRatio(
        aspectRatio: clip.width / clip.height,
        child: ClipThumbnail(clip: clip),
      ),
    );
  }
}

/* *****************************************
 *
 * One font in the list, its name written in that font.
 *
 */
class _FontRow extends StatelessWidget {
  ///
  /// Creates the row for [font].
  ///
  const _FontRow({
    required this.font,
    required this.sample,
    required this.selected,
    required this.onTap,
  });

  final CaptionFont font;
  final String sample;
  final bool selected;
  final VoidCallback onTap;

  ///
  /// Draws the font's name in the font and a tick when it's the chosen one.
  ///
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? AppColors.lavender : AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? AppColors.violet : AppColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        font.displayName,
                        style: TextStyle(
                          fontFamily: font.family,
                          fontWeight: font.weight == null
                              ? null
                              : FontWeight.values[font.weight! ~/ 100 - 1],
                          fontSize: 20,
                          color: AppColors.ink,
                        ),
                      ),
                      Text(
                        sample,
                        style: TextStyle(
                          fontFamily: font.family,
                          fontSize: 14,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(Icons.check_circle, color: AppColors.violet),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/* *****************************************
 *
 * The playback speed from normal to three times as fast, in quarter
 * steps, with how long the finished movie will be at that speed. The
 * slider shows each step as it's dragged and saves when let go.
 *
 */
class _SpeedSlider extends StatefulWidget {
  ///
  /// Creates the slider for [style]'s speed over the movie's [clips].
  ///
  const _SpeedSlider({
    required this.style,
    required this.clips,
    required this.onChanged,
  });

  final MovieStyle style;
  final List<Clip> clips;
  final ValueChanged<double> onChanged;

  ///
  /// Creates the state that holds the speed while dragging.
  ///
  @override
  State<_SpeedSlider> createState() => _SpeedSliderState();
}

/* *****************************************
 *
 * The speed being dragged, until it's let go.
 *
 */
class _SpeedSliderState extends State<_SpeedSlider> {
  double? _dragging;

  ///
  /// Draws the slider, the speed and the movie's length at that speed.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final locale = LibraryScope.of(context).localeName;
    final speed = _dragging ?? widget.style.speed;
    final length = movieLength(
      widget.style.copyWith(speed: speed),
      widget.clips,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Slider(
                value: speed,
                min: 1,
                max: MovieStyle.maxSpeed,
                divisions: ((MovieStyle.maxSpeed - 1) * 4).round(),
                label: formatSpeed(speed, locale),
                activeColor: AppColors.violet,
                inactiveColor: AppColors.violetTrack,
                onChanged: (v) => setState(() => _dragging = v),
                onChangeEnd: (v) {
                  setState(() => _dragging = null);
                  widget.onChanged(v);
                },
              ),
            ),
            SizedBox(
              width: 56,
              child: Text(
                formatSpeed(speed, locale),
                textAlign: TextAlign.end,
                style: AppText.smallStrong,
              ),
            ),
          ],
        ),
        Text(
          speed == 1
              ? t.movieLengthNormal(formatLength(length))
              : t.movieLengthAtSpeed(formatLength(length)),
          style: AppText.small,
        ),
      ],
    );
  }
}
