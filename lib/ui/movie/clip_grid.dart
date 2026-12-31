import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Clip;

import '../../domain/clip.dart';
import '../common/clip_tile.dart';
import '../theme.dart';
import 'clip_menu.dart';

/* *****************************************
 *
 * A movie's clips as a grid of tiles, like the camera roll, that
 * can be put in a new order by touching and holding a tile and dragging
 * it. The other tiles move aside while it's dragged, and the grid scrolls
 * when the finger nears its top or bottom edge. Touching and holding a
 * tile and letting go without moving opens its menu instead.
 *
 * In select mode, as in Photos, tapping a tile ticks it, and swiping
 * sideways from a tile ticks (or unticks) every tile from there to the
 * finger. Nothing moves and there's no menu then.
 *
 */
class ReorderableClipGrid extends StatefulWidget {
  ///
  /// Creates the grid. [onReorder] gets the clip's old and new position
  /// once it is dropped. [onMenu] gets a held clip and where its tile is
  /// on screen, as soon as the hold is felt; it finishes once the menu
  /// and whatever was chosen in it are done. [addTile] is shown after the last clip. A non-null
  /// [selected] turns on select mode; [onSelect] gets each new choice.
  ///
  const ReorderableClipGrid({
    super.key,
    required this.clips,
    required this.onReorder,
    required this.onTap,
    required this.onMenu,
    required this.addTile,
    this.header,
    this.selected,
    this.onSelect,
    this.insets = EdgeInsets.zero,
  });

  final List<Clip> clips;
  final void Function(int from, int to) onReorder;
  final void Function(Clip clip) onTap;
  final Future<void> Function(Clip clip, Rect tile) onMenu;
  final Widget addTile;
  final Widget? header;
  final Set<String>? selected;
  final ValueChanged<Set<String>>? onSelect;

  /// How much of the grid's top and bottom is covered by bars floating
  /// over it. The tiles run underneath them, the header starts below the
  /// top one, and the last row can scroll clear of the bottom one.
  final EdgeInsets insets;

  ///
  /// Creates the state that holds the order while a tile is dragged.
  ///
  @override
  State<ReorderableClipGrid> createState() => _ReorderableClipGridState();
}

/* *****************************************
 *
 * Moves tiles around live during a drag and reports the final move once.
 *
 */
class _ReorderableClipGridState extends State<ReorderableClipGrid> {
  static const _columns = 3;
  // Like Photos: thin gaps, tiles running to the screen's edges.
  static const _spacing = 2.0;
  static const _padding = 0.0;

  final _scroll = ScrollController();

  /// Whether the grid has been scrolled to its end once, on opening.
  bool _openedAtEnd = false;

  ///
  /// Scrolls to the end once, after the frame in which the floating bars
  /// were first measured, so the grid opens on its newest clips.
  ///
  void _openAtEnd() {
    if (_openedAtEnd || widget.insets.top == 0) return;
    _openedAtEnd = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  final _gridKey = GlobalKey();
  Timer? _autoScroll;

  /// The order shown while dragging; null when nothing is being dragged.
  List<Clip>? _dragOrder;
  int? _dragFrom;
  String? _draggedId;

  /// How far the finger has moved since the hold began.
  double _moved = 0;

  /// Moving less than this between holding and letting go opens the menu.
  static const _stillDistance = 12.0;

  /// Whether the menu a hold opened is still showing.
  bool _menuOpen = false;

  /// In select mode, each tile's key, to find the tile under a finger.
  final _tileKeys = <String, GlobalKey>{};

  /// A swipe across tiles in select mode: the tile it started on, the
  /// choice before it, whether it ticks or unticks, and where the finger
  /// is.
  int? _swipeFrom;
  Set<String> _swipeBase = const {};
  bool _swipeTicks = true;
  Offset? _swipeAt;

  List<Clip> get _shown => _dragOrder ?? widget.clips;

  ///
  /// Stops scrolling and frees the scroll controller.
  ///
  @override
  void dispose() {
    _autoScroll?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  ///
  /// Starts a drag of [clip]: remembers where it started.
  ///
  void _start(Clip clip, BuildContext tileContext) {
    setState(() {
      _dragOrder = [...widget.clips];
      _dragFrom = widget.clips.indexWhere((c) => c.id == clip.id);
      _draggedId = clip.id;
      _moved = 0;
    });
    // The menu opens while the finger is still down, as in Photos. Moving
    // the finger then closes it and carries on as a drag.
    final box = tileContext.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    _menuOpen = true;
    unawaited(
      widget
          .onMenu(clip, box.localToGlobal(Offset.zero) & box.size)
          .whenComplete(() => _menuOpen = false),
    );
  }

  ///
  /// Counts how far the finger has moved since the hold began, and once
  /// it's more than a nudge, closes the menu the hold opened so the drag
  /// shows.
  ///
  void _drag(DragUpdateDetails details) {
    _moved += details.delta.distance;
    if (_menuOpen && _moved >= _stillDistance) {
      _menuOpen = false;
      closeClipMenu();
    }
    _edgeScroll(details.globalPosition);
  }

  ///
  /// Moves the dragged tile to the place of the tile at [index].
  ///
  void _hover(int index) {
    final order = _dragOrder;
    if (order == null) return;
    final from = order.indexWhere((c) => c.id == _draggedId);
    if (from == index || from < 0) return;
    setState(() {
      final clip = order.removeAt(from);
      order.insert(index, clip);
    });
  }

  ///
  /// Ends the drag and reports the move, if the tile ended up elsewhere.
  ///
  void _end() {
    _autoScroll?.cancel();
    final order = _dragOrder;
    final from = _dragFrom;
    setState(() {
      _dragOrder = null;
      _dragFrom = null;
      _draggedId = null;
    });
    if (order == null || from == null) return;
    final to = order.indexWhere((c) => c.id == widget.clips[from].id);
    if (to >= 0 && to != from) widget.onReorder(from, to);
  }

  ///
  /// Scrolls the grid while the finger is near its top or bottom edge.
  ///
  void _edgeScroll(Offset global) {
    final box = _gridKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = box.globalToLocal(global);
    // The edges are where the floating bars end, not the screen's.
    const edge = 72.0;
    final top = widget.insets.top + edge;
    final bottom = box.size.height - widget.insets.bottom - edge;
    double speed = 0;
    if (local.dy < top) speed = -(top - local.dy) / 3;
    if (local.dy > bottom) speed = (local.dy - bottom) / 3;
    _autoScroll?.cancel();
    if (speed == 0) return;
    _autoScroll = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!_scroll.hasClients) return;
      final p = _scroll.position;
      _scroll.jumpTo(
        (p.pixels + speed).clamp(p.minScrollExtent, p.maxScrollExtent),
      );
      // The tiles move under a still finger while swiping to select.
      final at = _swipeAt;
      if (_swipeFrom != null && at != null) _swipeTo(at);
    });
  }

  ///
  /// Ticks [clip], or unticks it when it was ticked.
  ///
  void _toggle(Clip clip) {
    final next = Set.of(widget.selected ?? const <String>{});
    if (!next.remove(clip.id)) next.add(clip.id);
    widget.onSelect?.call(next);
  }

  ///
  /// The index of the tile under the global point [at], or null. The gaps
  /// between tiles count as the nearest tile.
  ///
  int? _indexAt(Offset at) {
    final clips = widget.clips;
    for (var i = 0; i < clips.length; i++) {
      final box =
          _tileKeys[clips[i].id]?.currentContext?.findRenderObject()
              as RenderBox?;
      if (box == null || !box.attached || !box.hasSize) continue;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      if (rect.inflate(_spacing / 2 + 0.5).contains(at)) return i;
    }
    return null;
  }

  ///
  /// Starts a swipe across tiles: it ticks when the first tile wasn't
  /// ticked, and unticks when it was.
  ///
  void _swipeStart(DragStartDetails details) {
    final i = _indexAt(details.globalPosition);
    if (i == null) return;
    _swipeFrom = i;
    _swipeBase = Set.of(widget.selected ?? const <String>{});
    _swipeTicks = !_swipeBase.contains(widget.clips[i].id);
    _swipeAt = details.globalPosition;
    _swipeTo(details.globalPosition);
  }

  ///
  /// Applies the swipe to every tile from where it started to [at].
  ///
  void _swipeTo(Offset at) {
    final from = _swipeFrom;
    final to = _indexAt(at);
    if (from == null || to == null) return;
    final ids = [
      for (var i = from < to ? from : to; i <= (from < to ? to : from); i++)
        widget.clips[i].id,
    ];
    final next = Set.of(_swipeBase);
    _swipeTicks ? next.addAll(ids) : next.removeAll(ids);
    if (!setEquals(next, widget.selected)) widget.onSelect?.call(next);
  }

  ///
  /// Ends a swipe.
  ///
  void _swipeEnd() {
    _autoScroll?.cancel();
    _swipeFrom = null;
    _swipeAt = null;
  }

  ///
  /// Draws the header, the tiles and the add tile.
  ///
  @override
  Widget build(BuildContext context) {
    final clips = _shown;
    final selected = widget.selected;
    final grid = LayoutBuilder(
      builder: (context, box) {
        final tile =
            (box.maxWidth - 2 * _padding - (_columns - 1) * _spacing) /
            _columns;
        final count = clips.length + (selected == null ? 1 : 0);
        // Like Photos: the tiles start below the top bar, so none is
        // covered, and slide up under it as the grid scrolls. A grid too
        // long for the screen opens scrolled to its end, the newest clips,
        // so its tiles fill the screen up to the top edge.
        final top = widget.header != null ? 4.0 : widget.insets.top;
        _openAtEnd();
        return CustomScrollView(
          key: _gridKey,
          controller: _scroll,
          slivers: [
            if (widget.header case final header?)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: widget.insets.top),
                  child: header,
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                _padding,
                top,
                _padding,
                24 + widget.insets.bottom,
              ),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: _columns,
                  mainAxisSpacing: _spacing,
                  crossAxisSpacing: _spacing,
                ),
                itemCount: count,
                // Lets a tile keep its state while it moves, so the drag that
                // started on it isn't lost.
                findChildIndexCallback: (key) {
                  final i = clips.indexWhere((c) => ValueKey(c.id) == key);
                  return i < 0 ? null : i;
                },
                itemBuilder: (context, i) => i == clips.length
                    ? widget.addTile
                    : selected != null
                    ? KeyedSubtree(
                        key: ValueKey(clips[i].id),
                        child: ClipTile(
                          key: _tileKeys.putIfAbsent(
                            clips[i].id,
                            GlobalKey.new,
                          ),
                          clip: clips[i],
                          number: i + 1,
                          selected: selected.contains(clips[i].id),
                          onTap: () => _toggle(clips[i]),
                        ),
                      )
                    : _draggableTile(clips[i], i, tile),
              ),
            ),
          ],
        );
      },
    );
    if (selected == null) return grid;
    return GestureDetector(
      onHorizontalDragStart: _swipeStart,
      onHorizontalDragUpdate: (d) {
        _swipeAt = d.globalPosition;
        _swipeTo(d.globalPosition);
        _edgeScroll(d.globalPosition);
      },
      onHorizontalDragEnd: (_) => _swipeEnd(),
      onHorizontalDragCancel: _swipeEnd,
      child: grid,
    );
  }

  ///
  /// One tile that can be dragged, and that makes room when another tile
  /// is dragged over it.
  ///
  Widget _draggableTile(Clip clip, int index, double size) {
    final tile = ClipTile(
      clip: clip,
      number: index + 1,
      onTap: () => widget.onTap(clip),
    );
    return DragTarget<String>(
      key: ValueKey(clip.id),
      onWillAcceptWithDetails: (_) {
        _hover(index);
        return true;
      },
      builder: (context, _, _) => LongPressDraggable<String>(
        data: clip.id,
        onDragStarted: () => _start(clip, context),
        onDragUpdate: _drag,
        onDragEnd: (_) => _end(),
        feedback: SizedBox.square(
          dimension: size * 1.08,
          child: Material(
            color: AppColors.screen,
            elevation: 8,
            borderRadius: BorderRadius.circular(8),
            child: ClipTile(clip: clip, number: index + 1),
          ),
        ),
        childWhenDragging: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.lavender,
            border: Border.all(color: AppColors.violet, width: 2),
          ),
        ),
        child: Semantics(
          onLongPress: () {
            final box = context.findRenderObject() as RenderBox?;
            if (box == null || !box.hasSize) return;
            unawaited(
              widget.onMenu(clip, box.localToGlobal(Offset.zero) & box.size),
            );
          },
          child: tile,
        ),
      ),
    );
  }
}
