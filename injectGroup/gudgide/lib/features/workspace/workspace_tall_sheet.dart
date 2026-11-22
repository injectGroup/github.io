import 'package:flutter/material.dart';

/// Near-full-height modal bottom sheet used by Documents “Add other” (and peers).
///
/// Slides up from the bottom at ~92% of screen height with a drag handle,
/// safe area, and keyboard inset padding — same options as the Documents
/// `_showTallSheet` that shipped first.
Future<T?> showWorkspaceTallSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) {
      final height = MediaQuery.sizeOf(ctx).height;
      final inset = MediaQuery.viewInsetsOf(ctx).bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: inset),
        child: SizedBox(
          height: height * 0.92,
          child: builder(ctx),
        ),
      );
    },
  );
}
