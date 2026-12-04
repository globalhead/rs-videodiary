import 'package:flutter/widgets.dart';

import '../state/library_controller.dart';

/* *****************************************
 *
 * Makes the [LibraryController] available to every screen and rebuilds
 * them when it changes.
 *
 */
class LibraryScope extends InheritedNotifier<LibraryController> {
  ///
  /// Wraps [child] so every screen below it can reach [controller].
  ///
  const LibraryScope({
    super.key,
    required LibraryController controller,
    required super.child,
  }) : super(notifier: controller);

  ///
  /// The controller, for use in build methods. The calling widget rebuilds
  /// whenever the library changes.
  ///
  static LibraryController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LibraryScope>()!.notifier!;

  ///
  /// The controller, for callbacks, where the screen shouldn't rebuild on
  /// changes.
  ///
  static LibraryController read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<LibraryScope>()!.notifier!;
}
