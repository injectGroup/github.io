import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/coach_marks/coach_spotlight.dart';
import 'package:gudgide/features/coach_marks/coach_tooltip_card.dart';
import 'package:gudgide/features/coach_marks/coach_tour_steps.dart';
import 'package:gudgide/services/auth_service.dart';

/// GlobalKeys for spotlight targets — owned once, used by shell + tab bodies.
abstract final class CoachTourTargets {
  /// Bottom nav geometry — Material bar or Liquid Glass placeholder strip;
  /// destination holes are sliced by index.
  static final navBar = GlobalKey(debugLabel: 'coach-nav-bar');
  static final chatComposer = GlobalKey(debugLabel: 'coach-chat-composer');
  static final profileHelp = GlobalKey(debugLabel: 'coach-profile-help');

  /// Tab index for nav spotlight steps (Chat…Profile); null for in-body targets.
  static int? navIndexFor(CoachTourStepId id) {
    switch (id) {
      case CoachTourStepId.navChat:
        return 0;
      case CoachTourStepId.navDiscover:
        return 1;
      case CoachTourStepId.navJourney:
        return 2;
      case CoachTourStepId.navWorkspace:
        return 3;
      case CoachTourStepId.navProfile:
        return 4;
      case CoachTourStepId.welcome:
      case CoachTourStepId.chatComposer:
      case CoachTourStepId.profileHelp:
        return null;
    }
  }

  static GlobalKey? bodyKeyFor(CoachTourStepId id) {
    switch (id) {
      case CoachTourStepId.chatComposer:
        return chatComposer;
      case CoachTourStepId.profileHelp:
        return profileHelp;
      default:
        return null;
    }
  }
}

/// Drives the shell spotlight tour and exposes start/next/skip to the overlay.
class CoachTourController extends ChangeNotifier {
  CoachTourController({
    required this.session,
    required this.onSelectTab,
    required this.navDestinationCount,
    this.auth,
    this.persistOnComplete = true,
  }) {
    // Why: Help is a pushed route above the shell — Scope is not an ancestor.
    active = this;
  }

  /// Shell-owned controller for routes that cannot see [CoachTourScope].
  static CoachTourController? active;

  final SessionState session;
  final ValueChanged<int> onSelectTab;

  /// Live destination count (5, or 6 when Admin is visible).
  final ValueGetter<int> navDestinationCount;
  final AuthService? auth;

  /// When false (widget tests), skip Firestore persist after Skip/Done.
  final bool persistOnComplete;

  final List<CoachTourStep> steps = coachTourSteps();

  bool _active = false;
  int _index = 0;
  Rect? _hole;
  bool _autoAttempted = false;

  bool get isActive => _active;
  int get stepIndex => _index;
  CoachTourStep get currentStep => steps[_index.clamp(0, steps.length - 1)];
  Rect? get hole => _hole;
  int get stepCount => steps.length;

  /// Auto-start once per shell lifetime when the tour was never completed.
  void maybeAutoStart() {
    if (_autoAttempted || _active) return;
    _autoAttempted = true;
    if (session.shellTourComplete) return;
    start();
  }

  void start({bool force = false}) {
    if (_active) return;
    if (!force && session.shellTourComplete) return;
    _active = true;
    _index = 0;
    _prepareStep();
    notifyListeners();
  }

  void next() {
    if (!_active) return;
    if (_index >= steps.length - 1) {
      finish();
      return;
    }
    _index += 1;
    _prepareStep();
    notifyListeners();
  }

  void back() {
    if (!_active || _index <= 0) return;
    _index -= 1;
    _prepareStep();
    notifyListeners();
  }

  void skip() => finish();

  Future<void> finish() async {
    if (!_active) return;
    _active = false;
    _hole = null;
    session.markShellTourComplete();
    notifyListeners();
    if (!persistOnComplete) return;
    try {
      await (auth ?? AuthService()).persistProfile(session);
    } catch (e, st) {
      debugPrint('coach_tour_persist_failed: $e\n$st');
    }
  }

  void _prepareStep() {
    final step = currentStep;
    if (step.tabIndex != null) {
      onSelectTab(step.tabIndex!);
    }
    // Measure after the tab switch paints.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _measureHole());
    });
  }

  void _measureHole() {
    if (!_active) return;
    final step = currentStep;
    final targetId = step.targetId;
    if (targetId == null) {
      _hole = null;
      notifyListeners();
      return;
    }

    final navIndex = CoachTourTargets.navIndexFor(targetId);
    if (navIndex != null) {
      _hole = _navDestinationRect(navIndex)?.inflate(step.holePadding);
      notifyListeners();
      return;
    }

    final key = CoachTourTargets.bodyKeyFor(targetId);
    final box = key?.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) {
      _hole = null;
      notifyListeners();
      return;
    }
    final origin = box.localToGlobal(Offset.zero);
    _hole = (origin & box.size).inflate(step.holePadding);
    notifyListeners();
  }

  /// Equal-width slice of the bottom [NavigationBar] for destination [index].
  Rect? _navDestinationRect(int index) {
    final box =
        CoachTourTargets.navBar.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return null;
    final count = navDestinationCount().clamp(5, 12);
    final origin = box.localToGlobal(Offset.zero);
    final slotW = box.size.width / count;
    final safeIndex = index.clamp(0, count - 1);
    // Inset so the gold ring hugs the icon/label cluster, not the full slot.
    const insetX = 8.0;
    const insetY = 6.0;
    return Rect.fromLTWH(
      origin.dx + safeIndex * slotW + insetX,
      origin.dy + insetY,
      slotW - insetX * 2,
      box.size.height - insetY * 2,
    );
  }

  /// Re-measure after orientation / layout changes while active.
  void remasure() {
    if (_active) _measureHole();
  }

  @override
  void dispose() {
    if (identical(active, this)) active = null;
    super.dispose();
  }
}

/// Inherited access so Help can force-start the tour after popping.
class CoachTourScope extends InheritedNotifier<CoachTourController> {
  const CoachTourScope({
    super.key,
    required CoachTourController controller,
    required super.child,
  }) : super(notifier: controller);

  static CoachTourController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<CoachTourScope>()
        ?.notifier;
  }

  static CoachTourController of(BuildContext context) {
    final c = maybeOf(context);
    assert(c != null, 'CoachTourScope not found');
    return c!;
  }
}

/// Full-screen overlay: spotlight + positioned coach card.
///
/// Why: rendered through [OverlayPortal] so Impeller liquid-nav compositor
/// layers (full-screen `withImpeller` stack) cannot sit above the tooltip
/// and leave a stuck scrim with no Skip/Next.
class CoachTourOverlay extends StatefulWidget {
  const CoachTourOverlay({super.key, required this.controller});

  final CoachTourController controller;

  @override
  State<CoachTourOverlay> createState() => _CoachTourOverlayState();
}

class _CoachTourOverlayState extends State<CoachTourOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  final OverlayPortalController _portal = OverlayPortalController();

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    widget.controller.addListener(_onTour);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncPortal());
  }

  @override
  void didUpdateWidget(covariant CoachTourOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTour);
      widget.controller.addListener(_onTour);
      _syncPortal();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTour);
    if (_portal.isShowing) _portal.hide();
    _pulse.dispose();
    super.dispose();
  }

  void _onTour() {
    _syncPortal();
    _syncPulse();
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  void _syncPortal() {
    final active = widget.controller.isActive;
    if (active && !_portal.isShowing) {
      _portal.show();
    } else if (!active && _portal.isShowing) {
      _portal.hide();
    }
  }

  void _syncPulse() {
    final reduce =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (!widget.controller.isActive || reduce) {
      _pulse.stop();
      _pulse.value = 0;
      return;
    }
    if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Why: host stays in the shell tree for InheritedTheme/MediaQuery; the
    // visible tour paints in the root Overlay above Impeller nav layers.
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: (context) => _buildTourLayer(context),
      child: const SizedBox.shrink(),
    );
  }

  Widget _buildTourLayer(BuildContext context) {
    final tour = widget.controller;
    if (!tour.isActive) return const SizedBox.shrink();

    final reduce = MediaQuery.disableAnimationsOf(context);
    final media = MediaQuery.of(context);
    final size = media.size;
    final pad = media.padding;
    final hole = tour.hole;
    // Why: do not clamp to a min wider than the viewport (narrow / test sizes).
    final cardWidth = (size.width - 32).clamp(0.0, 420.0);

    // Prefer card below the hole; flip above when near the bottom (nav bar).
    // Fallback: vertically centered so Skip/Next stay reachable if geometry
    // is wrong (e.g. full-screen Impeller key before the measure fix).
    double cardTop;
    if (hole == null) {
      cardTop = size.height * 0.28;
    } else {
      final below = hole.bottom + 16;
      const cardH = 168.0;
      if (below + cardH > size.height - pad.bottom - 12) {
        final above = hole.top - cardH - 16;
        cardTop = above < pad.top + 12 ? size.height * 0.28 : above;
      } else {
        cardTop = below;
      }
    }
    final maxTop = (size.height - 200).clamp(0.0, size.height).toDouble();
    cardTop = cardTop.clamp(pad.top + 8.0, maxTop).toDouble();
    final rawLeft = (size.width - cardWidth) / 2;
    final maxLeft = math.max(8.0, size.width - cardWidth - 8);
    final cardLeft = rawLeft.isFinite
        ? rawLeft.clamp(8.0, maxLeft).toDouble()
        : 8.0;

    return SizedBox.expand(
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            // Why: spotlight already dims; AbsorbPointer blocks the shell
            // without a second black54 ModalBarrier wash.
            const AbsorbPointer(absorbing: true, child: SizedBox.expand()),
            AnimatedBuilder(
              animation: _pulse,
              builder: (context, _) {
                return CoachSpotlightLayer(
                  hole: hole,
                  pulse: reduce ? 0 : _pulse.value,
                );
              },
            ),
            Positioned(
              left: cardLeft,
              top: cardTop,
              width: cardWidth,
              child: CoachTooltipCard(
                key: ValueKey(tour.currentStep.id),
                step: tour.currentStep,
                stepIndex: tour.stepIndex,
                stepCount: tour.stepCount,
                onBack: tour.stepIndex > 0 ? tour.back : null,
                onNext: tour.next,
                onSkip: tour.skip,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Starts (or force-replays) the tour after the current route is popped.
void startCoachTourFromHelp(BuildContext context) {
  final tour = CoachTourController.active ?? CoachTourScope.maybeOf(context);
  Navigator.of(context).pop();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    tour?.start(force: true);
  });
}
