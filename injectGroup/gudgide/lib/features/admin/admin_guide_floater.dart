import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/admin/staff_guide_conversation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kGuideOpen = 'admin_guide_floater_open';
const _kGuideMinimized = 'admin_guide_floater_minimized';
const _kGuideDx = 'admin_guide_floater_dx';
const _kGuideDy = 'admin_guide_floater_dy';

/// Draggable Staff Guide overlay for every Admin tab.
class AdminGuideFloaterController extends ChangeNotifier {
  AdminGuideFloaterController();

  bool open = false;
  bool minimized = false;
  Offset offset = const Offset(16, 80);
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    open = prefs.getBool(_kGuideOpen) ?? false;
    minimized = prefs.getBool(_kGuideMinimized) ?? false;
    final dx = prefs.getDouble(_kGuideDx);
    final dy = prefs.getDouble(_kGuideDy);
    if (dx != null && dy != null) {
      offset = Offset(dx, dy);
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kGuideOpen, open);
    await prefs.setBool(_kGuideMinimized, minimized);
    await prefs.setDouble(_kGuideDx, offset.dx);
    await prefs.setDouble(_kGuideDy, offset.dy);
  }

  Future<void> setOpen(bool value) async {
    open = value;
    if (value) minimized = false;
    notifyListeners();
    await _persist();
  }

  Future<void> toggle() => setOpen(!open);

  Future<void> setMinimized(bool value) async {
    minimized = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setOffset(Offset next, Size viewport, Size panel) async {
    final maxX = (viewport.width - panel.width).clamp(0.0, double.infinity);
    final maxY = (viewport.height - panel.height).clamp(0.0, double.infinity);
    offset = Offset(
      next.dx.clamp(0.0, maxX),
      next.dy.clamp(0.0, maxY),
    );
    notifyListeners();
    await _persist();
  }
}

class AdminGuideFloater extends StatelessWidget {
  const AdminGuideFloater({
    super.key,
    required this.session,
    required this.controller,
  });

  final SessionState session;
  final AdminGuideFloaterController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.open) return const SizedBox.shrink();
        final media = MediaQuery.sizeOf(context);
        final reduceMotion =
            MediaQuery.maybeOf(context)?.disableAnimations == true;
        final panelW = (media.width * 0.92).clamp(280.0, 380.0);
        final panelH = controller.minimized ? 56.0 : 360.0;
        final scheme = Theme.of(context).colorScheme;

        Widget panel = Material(
          elevation: 8,
          borderRadius: BorderRadius.circular(16),
          color: scheme.surfaceContainerHigh,
          child: SizedBox(
            width: panelW,
            height: panelH,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GestureDetector(
                  onPanUpdate: (d) {
                    controller.setOffset(
                      controller.offset + d.delta,
                      media,
                      Size(panelW, panelH),
                    );
                  },
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.drag_indicator, color: scheme.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Staff Guide',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        IconButton(
                          tooltip: controller.minimized ? 'Expand' : 'Minimize',
                          onPressed: () =>
                              controller.setMinimized(!controller.minimized),
                          icon: Icon(
                            controller.minimized
                                ? Icons.open_in_full
                                : Icons.minimize,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => controller.setOpen(false),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                ),
                if (!controller.minimized)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                      child: StaffGuideConversation(
                        session: session,
                        compact: true,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );

        if (!reduceMotion) {
          panel = AnimatedOpacity(
            opacity: 1,
            duration: const Duration(milliseconds: 180),
            child: panel,
          );
        }

        return Positioned(
          left: controller.offset.dx.clamp(0.0, media.width - panelW),
          top: controller.offset.dy.clamp(0.0, media.height - panelH),
          child: panel,
        );
      },
    );
  }
}
