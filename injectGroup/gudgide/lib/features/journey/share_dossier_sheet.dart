import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/journey/dossier_viewer_screen.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';

/// Share-first Relocation dossier: invite on-platform, then optional Markdown export.
class ShareDossierSheet extends StatefulWidget {
  const ShareDossierSheet({
    super.key,
    required this.session,
    required this.progress,
  });

  final SessionState session;
  final JourneyProgress progress;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    required JourneyProgress progress,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (ctx) => ShareDossierSheet(session: session, progress: progress),
    );
  }

  @override
  State<ShareDossierSheet> createState() => _ShareDossierSheetState();
}

class _ShareDossierSheetState extends State<ShareDossierSheet> {
  final _journey = JourneyService();
  final _email = TextEditingController();
  // Why: advisor sharing is hidden in v1 (FeatureFlags.advisors).
  DossierShareRole _role = FeatureFlags.advisors
      ? DossierShareRole.advisor
      : DossierShareRole.family;
  List<DossierShare> _outgoing = const [];
  List<DossierShare> _incoming = const [];
  bool _loading = true;
  bool _inviting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final out = await _journey.listOutgoingShares(widget.session);
      final incoming = await _journey.listIncomingShares(widget.session);
      if (!mounted) return;
      setState(() {
        _outgoing = out;
        _incoming = incoming;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load shares. Try again.';
      });
      debugPrint('share_dossier_refresh_failed: $e');
    }
  }

  bool get _emailValid => InputValidators.email(_email.text).isOk;

  Future<void> _invite() async {
    if (_inviting || !_emailValid) return;
    setState(() {
      _inviting = true;
      _error = null;
    });
    final messenger = TopNoticeMessenger.of(context);
    try {
      final share = await _journey.inviteDossierViewer(
        session: widget.session,
        email: _email.text,
        role: _role,
      );
      final link = JourneyService.dossierShareLink(share.id);
      await Clipboard.setData(ClipboardData(text: link));
      _email.clear();
      await _refresh();
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Invite saved for ${share.inviteeEmail}. Share link copied — '
            'they sign in with that email to view the live dossier.',
          ),
        ),
      );
    } on StateError catch (e) {
      setState(() {
        _error = switch (e.message) {
          'invalid_email' => 'Enter a valid email address.',
          'cannot_invite_self' => 'You already own this dossier.',
          _ => 'Invite failed.',
        };
      });
    } catch (e) {
      debugPrint('share_dossier_invite_failed: $e');
      setState(() => _error = 'Invite failed. Check connection and try again.');
    } finally {
      if (mounted) setState(() => _inviting = false);
    }
  }

  Future<void> _copyLink(DossierShare share) async {
    final link = JourneyService.dossierShareLink(share.id);
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    TopNoticeMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Share link copied.')));
  }

  Future<void> _exportMarkdown() async {
    final md = _journey.buildDossierMarkdown(widget.progress);
    await Clipboard.setData(ClipboardData(text: md));
    if (!mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Markdown export copied. Prefer inviting people on Gudgide when you can.',
        ),
      ),
    );
  }

  void _close() => Navigator.of(context).maybePop();

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(8, 0, 8, keyboardAwareGap(context) + bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSheetHeader(
              title: 'Share Relocation dossier',
              subtitle: 'Invite viewers · optional export',
              onBack: _close,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    FeatureFlags.advisors
                        ? 'Invite advisors, family, or partners to view your live progress on Gudgide. '
                              'Export is for people who will not join the platform.'
                        : 'Invite family or partners to view your live progress on Gudgide. '
                              'Export is for people who will not join the platform.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  Text('Invite to Gudgide', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  ValidatedTextField(
                    controller: _email,
                    label: 'Email',
                    hint: FeatureFlags.advisors
                        ? 'advisor@example.com'
                        : 'family@example.com',
                    validator: InputValidators.email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.send,
                    // Why: the invite button sits below the role chips and can
                    // fall under the keyboard; this one stays beside the field.
                    suffixIcon: IconButton(
                      tooltip: 'Send invite',
                      onPressed: _inviting || !_emailValid ? null : _invite,
                      icon: const AppIcon(
                        GudgideIcon.send,
                        filled: true,
                        forceSvg: true,
                      ),
                    ),
                    onChanged: (_) => setState(() => _error = null),
                    onSubmitted: (_) => _invite(),
                  ),
                  const SizedBox(height: 8),
                  Text('Role', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    children: DossierShareRole.values
                        .where(
                          (role) =>
                              FeatureFlags.advisors ||
                              role != DossierShareRole.advisor,
                        )
                        .map((role) {
                          return ChoiceChip(
                            label: Text(role.label),
                            selected: _role == role,
                            onSelected: (_) => setState(() => _role = role),
                          );
                        })
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _inviting || !_emailValid ? null : _invite,
                    icon: _inviting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const AppIcon(GudgideIcon.personAdd),
                    label: Text(
                      _inviting ? 'Inviting…' : 'Send invite & copy link',
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text('People with access', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_outgoing.isEmpty)
                    Text(
                      'No invites yet. Add someone above.',
                      style: theme.textTheme.bodySmall,
                    )
                  else
                    ..._outgoing.map((share) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(share.inviteeEmail),
                        subtitle: Text('${share.role.label} · ${share.status}'),
                        trailing: Wrap(
                          spacing: 4,
                          children: [
                            IconButton(
                              tooltip: 'Copy link',
                              onPressed: () => _copyLink(share),
                              icon: const AppIcon(GudgideIcon.link),
                            ),
                            IconButton(
                              tooltip: 'Revoke',
                              onPressed: () async {
                                await _journey.revokeDossierShare(
                                  session: widget.session,
                                  share: share,
                                );
                                await _refresh();
                              },
                              icon: const AppIcon(GudgideIcon.remove),
                            ),
                          ],
                        ),
                      );
                    }),
                  if (_incoming.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text('Shared with you', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    ..._incoming.map((share) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(share.ownerLabel ?? 'Relocation dossier'),
                        subtitle: Text('Your role: ${share.role.label}'),
                        trailing: const AppIcon(GudgideIcon.chevronRight),
                        onTap: () {
                          Navigator.of(context).pop();
                          DossierViewerScreen.open(
                            context,
                            session: widget.session,
                            share: share,
                          );
                        },
                      );
                    }),
                  ],
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 8),
                  Text(
                    'Offline / email export',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Use only when the other person cannot join Gudgide. The file goes stale as you complete tasks.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _exportMarkdown,
                    icon: const AppIcon(GudgideIcon.copy),
                    label: const Text('Export Markdown'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
