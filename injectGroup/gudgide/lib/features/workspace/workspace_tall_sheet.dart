import 'package:material_ui/material_ui.dart';
import 'package:gudgide/widgets/app_tall_sheet.dart';

/// Near-full-height modal bottom sheet used by Documents “Add other” (and peers).
///
/// Delegates to [showAppTallSheet] — shared with Settings security confirmations.
Future<T?> showWorkspaceTallSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showAppTallSheet<T>(context: context, builder: builder);
}
