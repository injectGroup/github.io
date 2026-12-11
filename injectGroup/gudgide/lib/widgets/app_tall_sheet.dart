import 'package:material_ui/material_ui.dart';

/// Near-full-height modal bottom sheet (safe area, keyboard inset).
///
/// Why: Settings / security confirmations and Workspace creates need the same
/// tall sheet — AlertDialogs are too small for forms, QR, and helper copy.
/// Material 3 defaults modal sheets to `maxWidth: 640` on wide viewports; we
/// force full width for shell consistency.
///
/// Why no drag handle: Back/Close already dismiss; [enableDrag] still lets
/// members swipe the sheet closed — the grabber only wasted space above the
/// header (Thread, Workspace tall sheets, etc.).
Future<T?> showAppTallSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
}) {
  final size = MediaQuery.sizeOf(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    useSafeArea: true,
    isDismissible: isDismissible,
    enableDrag: isDismissible,
    constraints: BoxConstraints(
      maxWidth: size.width,
      maxHeight: size.height,
    ),
    builder: (ctx) {
      final height = MediaQuery.sizeOf(ctx).height;
      final inset = MediaQuery.viewInsetsOf(ctx).bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: inset),
        child: SizedBox(
          width: double.infinity,
          height: height * 0.92,
          child: builder(ctx),
        ),
      );
    },
  );
}
