import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_opening_script.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Read-only live Relocation dossier for an invited advisor / family / partner.
class DossierViewerScreen extends StatefulWidget {
  const DossierViewerScreen({
    super.key,
    required this.session,
    required this.share,
  });

  final SessionState session;
  final DossierShare share;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    required DossierShare share,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DossierViewerScreen(session: session, share: share),
      ),
    );
  }

  /// Resolve `?dossier=` deep link after the user is signed in.
  static Future<void> openFromShareId(
    BuildContext context, {
    required SessionState session,
    required String shareId,
  }) async {
    final journey = JourneyService();
    final share = await journey.resolveDossierShare(shareId);
    if (!context.mounted) return;
    if (share == null) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This dossier invite was not found or was revoked.')),
      );
      return;
    }
    final myEmail = JourneyService.normalizeInviteEmail(session.profile.email);
    final isOwner = share.ownerUid == (session.profile.uid ?? '');
    final isInvitee = myEmail.isNotEmpty && myEmail == share.inviteeEmail;
    if (!isOwner && !isInvitee) {
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sign in with ${share.inviteeEmail} to view this Relocation dossier.',
          ),
        ),
      );
      return;
    }
    await open(context, session: session, share: share);
  }

  @override
  State<DossierViewerScreen> createState() => _DossierViewerScreenState();
}

class _DossierViewerScreenState extends State<DossierViewerScreen> {
  final _journey = JourneyService();
  JourneyProgress? _progress;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final progress = await _journey.loadSharedProgress(widget.share.ownerUid);
      if (!mounted) return;
      setState(() {
        _progress = progress;
        _loading = false;
      });
    } catch (e) {
      debugPrint('dossier_viewer_load_failed: $e');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is StateError && e.message == 'shared_dossier_unavailable_offline'
            ? 'Shared dossier needs a signed-in owner journey on Gudgide.'
            : 'Could not load this dossier. Ask the owner to re-invite you.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Relocation dossier'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!, textAlign: TextAlign.center),
                  ),
                )
              : _buildBody(theme, _progress!),
    );
  }

  Widget _buildBody(ThemeData theme, JourneyProgress progress) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text(
          'Read-only · your role: ${widget.share.role.label}',
          style: theme.textTheme.labelLarge,
        ),
        const SizedBox(height: 4),
        Text(
          widget.share.ownerLabel ?? 'gudgide member',
          style: theme.textTheme.titleMedium,
        ),
        Text(
          'Pathway: ${progress.pathway?.label ?? '—'} · '
          'Corridor: ${progress.corridor == Corridor.uk ? 'United Kingdom' : 'Nigeria'}',
          style: theme.textTheme.bodySmall,
        ),
        if (progress.targetRelocationLabel != null &&
            progress.targetRelocationLabel!.isNotEmpty)
          Text(
            'Target: ${progress.targetRelocationLabel}',
            style: theme.textTheme.bodySmall,
          ),
        const SizedBox(height: 16),
        ...JourneyCatalog.stages.map((stage) {
          final tasks = progress.tasksForStage(stage.id);
          final status = progress.statusFor(stage.id);
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ExpansionTile(
              title: Text('Stage ${stage.number}: ${stage.title}'),
              subtitle: Text(status.name),
              children: [
                if (tasks.isEmpty)
                  const ListTile(title: Text('No tasks for this pathway.')),
                ...tasks.map((t) {
                  return ListTile(
                    title: Text(t.def.title),
                    subtitle: Text(
                      [
                        'Status: ${t.status.name}',
                        if (t.submissionText.isNotEmpty) t.submissionText,
                        if (scrubJourneyAiAuditFeedback(t.aiAuditFeedback)
                            .isNotEmpty)
                          'AI: ${scrubJourneyAiAuditFeedback(t.aiAuditFeedback)}',
                      ].join('\n'),
                    ),
                    isThreeLine: t.submissionText.isNotEmpty ||
                        scrubJourneyAiAuditFeedback(t.aiAuditFeedback)
                            .isNotEmpty,
                  );
                }),
              ],
            ),
          );
        }),
        if (progress.badges.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Badges', style: theme.textTheme.labelLarge),
          Wrap(
            spacing: 8,
            children: progress.badges.map((b) => Chip(label: Text(b))).toList(),
          ),
        ],
      ],
    );
  }
}
