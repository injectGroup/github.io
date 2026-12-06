import 'package:material_ui/material_ui.dart';
import 'package:ios_liquid_glass/ios_liquid_glass.dart';

import '../core/icons/gudgide_icons.dart';
import 'app_icon.dart';

/// Chat composer send control: liquid-glass circle + 3D clay send PNG.
///
/// Why: clay 3D is menubar-only except this send control — the one chrome
/// exception that does not use the tintable font/SVG pack.
class ChatSendButton extends StatelessWidget {
  const ChatSendButton({
    super.key,
    required this.onPressed,
    this.busy = false,
    this.size = 48,
    this.iconSize = 22,
    this.tooltip = 'Send',
  });

  final VoidCallback? onPressed;
  final bool busy;
  final double size;
  final double iconSize;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Tooltip(
      message: tooltip,
      child: LiquidGlassIconButton(
        size: size,
        iconSize: iconSize,
        iconColor: onSurface,
        style: const LiquidGlassStyle(
          nativeInterfaceStyle: LiquidGlassInterfaceStyle.theme,
        ),
        semanticLabel: tooltip,
        onPressed: busy ? null : onPressed,
        icon: busy
            ? SizedBox(
                width: iconSize,
                height: iconSize,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: onSurface,
                ),
              )
            : AppIcon(GudgideIcon.send, size: iconSize),
      ),
    );
  }
}
