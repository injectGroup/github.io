import 'package:material_ui/material_ui.dart';

/// Near-full-height modal bottom sheet used by Documents “Add other” (and peers).
///
/// Slides up from the bottom at ~92% of screen height with a drag handle,
/// safe area, and keyboard inset padding — same options as the Documents
/// `_showTallSheet` that shipped first.
///
/// Why maxWidth: Material 3 defaults modal sheets to `maxWidth: 640` on wide
/// viewports; Workspace create forms need edge-to-edge width for field space
/// and visual consistency with the rest of the shell.
Future<T?> showWorkspaceTallSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final size = MediaQuery.sizeOf(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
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
