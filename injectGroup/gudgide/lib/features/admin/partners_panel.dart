import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/partner_pipeline.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/partner_detail_screen.dart';
import 'package:gudgide/features/admin/partner_editor_screen.dart';
import 'package:gudgide/services/partner_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Admin: every organisation we work with or are courting, by pipeline stage.
///
/// Staff can add, edit, note and negotiate; only a super admin can activate,
/// pause or end a partner (the server enforces this — the buttons just follow).
/// Tap a row to open the full partner screen (not a modal sheet).
class PartnersPanel extends StatefulWidget {
  const PartnersPanel({super.key, required this.isSuperAdmin, this.client});

  final bool isSuperAdmin;
  final PartnerClient? client;

  @override
  State<PartnersPanel> createState() => _PartnersPanelState();
}

class _PartnersPanelState extends State<PartnersPanel> {
  late final PartnerClient _client = widget.client ?? PartnerService();
  late final Stream<List<Partner>> _partners = _client.watchPartners();
  String? _filter;

  static String _date(DateTime? d) =>
      d == null ? 'n/a' : ProfileChangePolicy.formatDate(d);

  Future<void> _add() => PartnerEditorScreen.open(
        context,
        client: _client,
        isSuperAdmin: widget.isSuperAdmin,
      );

  Future<void> _open(Partner partner) => PartnerDetailScreen.open(
        context,
        client: _client,
        partnerId: partner.id,
        isSuperAdmin: widget.isSuperAdmin,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionIntro(
          title: 'Partner CRM',
          hideAfterFirstOpen: false,
          child: Text(
            'Organisations we partner with or are talking to. Open a record '
            'to move the pipeline, keep notes and links, send requests and '
            'connect APIs. Only a super admin can make a partner live.',
            style: GudGideChromeText.description(context),
          ),
        ),
        AppSectionCard(
          title: 'Partners',
          trailing: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.tonalIcon(
              onPressed: _add,
              icon: const AppIcon(GudgideIcon.add, size: 18),
              label: const Text('Add partner'),
            ),
          ),
          child: StreamBuilder<List<Partner>>(
            stream: _partners,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(
                  'Could not load partners: ${snapshot.error}',
                  style: theme.textTheme.bodyMedium,
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final all = snapshot.data ?? const <Partner>[];
              if (all.isEmpty) {
                return const Text(
                  'No partners yet. Add one, or load the researched prospects '
                  'with the seed script (see docs/design/partners.md).',
                );
              }
              return _list(context, all);
            },
          ),
        ),
      ],
    );
  }

  Widget _list(BuildContext context, List<Partner> all) {
    final now = DateTime.now();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final counts = <String, int>{};
    for (final p in all) {
      counts[p.status] = (counts[p.status] ?? 0) + 1;
    }
    final shown = [
      for (final p in all)
        if (_filter == null || p.status == _filter) p,
    ]..sort((a, b) {
        final overdue = (b.nextActionOverdue(now) ? 1 : 0) -
            (a.nextActionOverdue(now) ? 1 : 0);
        return overdue != 0 ? overdue : a.name.compareTo(b.name);
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ChoiceChip(
              label: Text('All (${all.length})'),
              selected: _filter == null,
              onSelected: (_) => setState(() => _filter = null),
            ),
            for (final status in PartnerPipeline.statuses)
              if ((counts[status] ?? 0) > 0 || _filter == status)
                ChoiceChip(
                  label: Text(
                    '${PartnerPipeline.label(PartnerPipeline.statusLabels, status)} '
                    '(${counts[status] ?? 0})',
                  ),
                  selected: _filter == status,
                  onSelected: (_) => setState(() => _filter = status),
                ),
          ],
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty) const Text('Nothing in this stage.'),
        for (final p in shown) ...[
          Material(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _open(p),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: AppIcon(
                        GudgideIcon.handshake,
                        size: 20,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              PartnerPipeline.label(
                                PartnerPipeline.categoryLabels,
                                p.category,
                              ),
                              PartnerPipeline.label(
                                PartnerPipeline.relationshipLabels,
                                p.relationship,
                              ),
                              if (p.nextAction.isNotEmpty)
                                'Next: ${p.nextAction}'
                                    '${p.nextActionAt == null ? '' : ' (${_date(p.nextActionAt)})'}',
                              if (p.lastContactedAt != null)
                                'Last contact ${_date(p.lastContactedAt)}',
                            ].join(' · '),
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 8),
                          PartnerStatusChip(
                            status: p.status,
                            warn: p.nextActionOverdue(now),
                          ),
                        ],
                      ),
                    ),
                    AppIcon(
                      GudgideIcon.chevronRight,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

/// Status pill shared by the list and the detail screen.
class PartnerStatusChip extends StatelessWidget {
  const PartnerStatusChip({super.key, required this.status, this.warn = false});

  final String status;

  /// Marks a follow-up that is overdue.
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final live = status == 'active';
    final muted =
        status == 'declined' || status == 'ended' || status == 'paused';
    final background = warn
        ? scheme.errorContainer
        : live
            ? scheme.primaryContainer
            : muted
                ? scheme.surfaceContainerHighest
                : scheme.secondaryContainer;
    return Chip(
      visualDensity: VisualDensity.compact,
      backgroundColor: background,
      label: Text(
        '${PartnerPipeline.label(PartnerPipeline.statusLabels, status)}'
        '${warn ? ' · follow up' : ''}',
      ),
    );
  }
}
