import 'package:flutter/material.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/features/workspace/workspace_document_catalog.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:image_picker/image_picker.dart';

/// Documents vault body: focus band, KPIs, actions, segments, full-bleed rows.
class WorkspaceDocumentsSection extends StatefulWidget {
  const WorkspaceDocumentsSection({
    super.key,
    required this.session,
    required this.service,
  });

  final SessionState session;
  final WorkspaceService service;

  @override
  State<WorkspaceDocumentsSection> createState() =>
      _WorkspaceDocumentsSectionState();
}

class _WorkspaceDocumentsSectionState extends State<WorkspaceDocumentsSection> {
  WorkspaceDocSection _segment = WorkspaceDocSection.all;
  WorkspaceChecklistStatus? _statusFilter;
  Map<String, dynamic>? _checkResult;
  bool _checking = false;
  bool _uploading = false;
  final _needsAttentionKey = GlobalKey();

  SessionState get session => widget.session;
  WorkspaceService get service => widget.service;

  @override
  void initState() {
    super.initState();
    _segment = defaultSegmentForPathway(session.pathway);
  }

  bool _profileSatisfies(WorkspaceDocCatalogItem item, UserProfile? profile) {
    if (profile == null || item.profileLink == null) return false;
    switch (item.profileLink!) {
      case WorkspaceDocProfileLink.passport:
        return profile.passportImageUrl.trim().isNotEmpty;
      case WorkspaceDocProfileLink.nin:
        return profile.ninImageUrl.trim().isNotEmpty;
      case WorkspaceDocProfileLink.ukId:
        return profile.ukIdImageUrl.trim().isNotEmpty;
    }
  }

  List<WorkspaceChecklistRow> _rows(List<WorkspaceDocument> docs) {
    final catalog = WorkspaceDocumentCatalog.forMember(
      pathway: session.pathway,
      corridor: session.corridor,
    );
    final byChecklist = <String, WorkspaceDocument>{};
    for (final d in docs) {
      if (d.checklistItemId.isEmpty) continue;
      final prev = byChecklist[d.checklistItemId];
      if (prev == null ||
          (d.updatedAt ?? DateTime(0)).isAfter(prev.updatedAt ?? DateTime(0))) {
        byChecklist[d.checklistItemId] = d;
      }
    }
    return catalog.map((item) {
      final doc = byChecklist[item.id];
      final viaProfile = _profileSatisfies(item, session.profile);
      if (doc != null) {
        final status = doc.status == WorkspaceDocumentStatus.needsRecheck
            ? WorkspaceChecklistStatus.needsRecheck
            : WorkspaceChecklistStatus.uploaded;
        return WorkspaceChecklistRow(
          item: item,
          status: status,
          document: doc,
        );
      }
      if (viaProfile) {
        return WorkspaceChecklistRow(
          item: item,
          status: WorkspaceChecklistStatus.uploaded,
          satisfiedByProfile: true,
        );
      }
      return WorkspaceChecklistRow(
        item: item,
        status: WorkspaceChecklistStatus.missing,
      );
    }).toList();
  }

  List<WorkspaceChecklistRow> _filtered(List<WorkspaceChecklistRow> rows) {
    var out = rows;
    if (_segment != WorkspaceDocSection.all) {
      out = out
          .where((r) => r.item.sectionTags.contains(_segment))
          .toList();
    }
    if (_statusFilter != null) {
      out = out.where((r) => r.status == _statusFilter).toList();
    }
    return out;
  }

  Future<void> _addDocument({WorkspaceDocCatalogItem? preferred}) async {
    final catalog = WorkspaceDocumentCatalog.forMember(
      pathway: session.pathway,
      corridor: session.corridor,
    );
    final item = preferred ??
        await showModalBottomSheet<WorkspaceDocCatalogItem>(
          context: context,
          showDragHandle: true,
          builder: (ctx) {
            return SafeArea(
              child: ListView(
                shrinkWrap: true,
                children: [
                  const ListTile(
                    title: Text('Add document'),
                    subtitle: Text('Choose which paper to photograph or upload.'),
                  ),
                  for (final c in catalog)
                    ListTile(
                      leading: const AppIcon(GudgideIcon.document, size: 22),
                      title: Text(c.title),
                      subtitle: Text(c.hint, maxLines: 2),
                      onTap: () => Navigator.pop(ctx, c),
                    ),
                ],
              ),
            );
          },
        );
    if (item == null || !mounted) return;

    if (item.profileLink != null) {
      final goProfile = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Identity document'),
          content: Text(
            '${item.title} is also managed on Profile for identity checks. '
            'Open Profile to upload there, or save a backup copy in this vault.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vault backup'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Open Profile'),
            ),
          ],
        ),
      );
      if (goProfile == true) {
        if (!mounted) return;
        AppNavController.active?.open(context, 'profile.home');
        return;
      }
    }
    if (!mounted) return;

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const AppIcon(GudgideIcon.upload, size: 22),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const AppIcon(GudgideIcon.uploadFile, size: 22),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    setState(() => _uploading = true);
    final messenger = TopNoticeMessenger.of(context);
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2000,
        imageQuality: 85,
      );
      if (picked == null) {
        if (mounted) setState(() => _uploading = false);
        return;
      }
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) throw StateError('empty_file');
      final existing = await _findExistingDoc(item.id);
      await service.uploadDocument(
        item: item,
        bytes: bytes,
        fileName: picked.name,
        contentType: 'image/jpeg',
        replaceDocId: existing?.id,
      );
      if (!mounted) return;
      setState(() => _uploading = false);
      final check = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Saved'),
          content: const Text(
            'Your document is in the vault. Optionally check names and dates '
            'across your papers — this never blocks saving.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Later'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Check names and dates'),
            ),
          ],
        ),
      );
      if (check == true && mounted) await _runConsistencyCheck();
    } catch (e) {
      debugPrint('workspace_doc_upload: $e');
      if (mounted) {
        setState(() => _uploading = false);
        messenger.showSnackBar(
          const SnackBar(content: Text('Upload failed. Try again.')),
        );
      }
    }
  }

  Future<WorkspaceDocument?> _findExistingDoc(String checklistItemId) async {
    // Best-effort from latest stream snapshot via a one-shot watch is heavy;
    // upload callable merges by checklist when replaceDocId is set from UI.
    return null;
  }

  Future<void> _runConsistencyCheck() async {
    if (!isPlusMember(session.profile)) {
      if (!mounted) return;
      await PlanScreen.open(context, session);
      return;
    }
    setState(() {
      _checking = true;
      _checkResult = null;
    });
    try {
      final result = await service.checkDocumentConsistency();
      if (!mounted) return;
      setState(() {
        _checking = false;
        _checkResult = result;
      });
    } catch (e) {
      debugPrint('workspace_doc_check: $e');
      if (!mounted) return;
      setState(() => _checking = false);
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().contains('resource-exhausted')
                ? 'AI allowance used up. See plans for more checks.'
                : 'Could not run the consistency check. Try again later.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final segments = visibleSegmentsForPathway(session.pathway);
    return StreamBuilder<List<WorkspaceDocument>>(
      stream: service.watchDocuments(),
      builder: (context, snap) {
        final docs = snap.data ?? const <WorkspaceDocument>[];
        final rows = _rows(docs);
        final readiness = computeDocReadiness(rows);
        final filtered = _filtered(rows);
        final needsAttention = filtered
            .where(
              (r) =>
                  r.status == WorkspaceChecklistStatus.needsRecheck ||
                  r.status == WorkspaceChecklistStatus.missing,
            )
            .toList();
        final ready = filtered
            .where((r) => r.status == WorkspaceChecklistStatus.uploaded)
            .toList();
        final scheme = Theme.of(context).colorScheme;
        final width = MediaQuery.sizeOf(context).width;
        final tileW = (width - 32 - 24) / 3;

        return Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 28),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: AppSectionIntro(
                    title: 'Your documents',
                    child: const Text(
                      'Member-owned backup for journey papers. Used for your '
                      'checklist and checks you request. Removable with account erasure.',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: KnowledgeFocusCard(
                    title: 'Vault readiness',
                    detail: readiness.needsRecheck > 0
                        ? '${readiness.needsRecheck} need a name/date re-check'
                        : readiness.missing > 0
                            ? 'Add the papers you will need on the road'
                            : 'High-value papers are ready in one place',
                    progress: readiness.progress,
                    progressLabel:
                        '${readiness.ready} of ${readiness.total} ready',
                    urgent: readiness.needsRecheck > 0,
                    onTap: () {
                      setState(() {
                        _statusFilter = readiness.needsRecheck > 0
                            ? WorkspaceChecklistStatus.needsRecheck
                            : WorkspaceChecklistStatus.missing;
                      });
                      final ctx = _needsAttentionKey.currentContext;
                      if (ctx != null) {
                        Scrollable.ensureVisible(
                          ctx,
                          duration: const Duration(milliseconds: 280),
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      KnowledgeKpiTile(
                        width: tileW.clamp(96, 160),
                        icon: GudgideIcon.error,
                        label: 'Missing',
                        value: '${readiness.missing}',
                        detail: 'Still to add',
                        accent: scheme.error,
                        onTap: () => setState(
                          () => _statusFilter =
                              _statusFilter == WorkspaceChecklistStatus.missing
                                  ? null
                                  : WorkspaceChecklistStatus.missing,
                        ),
                      ),
                      KnowledgeKpiTile(
                        width: tileW.clamp(96, 160),
                        icon: GudgideIcon.checkCircle,
                        label: 'Ready',
                        value: '${readiness.ready}',
                        detail: 'In the vault',
                        accent: scheme.tertiary,
                        onTap: () => setState(
                          () => _statusFilter =
                              _statusFilter == WorkspaceChecklistStatus.uploaded
                                  ? null
                                  : WorkspaceChecklistStatus.uploaded,
                        ),
                      ),
                      KnowledgeKpiTile(
                        width: tileW.clamp(96, 160),
                        icon: GudgideIcon.alarm,
                        label: 'Re-check',
                        value: '${readiness.needsRecheck}',
                        detail: 'Names / dates',
                        accent: GudGideColors.goldBright,
                        onTap: () => setState(
                          () => _statusFilter = _statusFilter ==
                                  WorkspaceChecklistStatus.needsRecheck
                              ? null
                              : WorkspaceChecklistStatus.needsRecheck,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _uploading ? null : () => _addDocument(),
                          icon: const AppIcon(GudgideIcon.upload, size: 18),
                          label: const Text('Add document'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _checking ? null : _runConsistencyCheck,
                          icon: const AppIcon(GudgideIcon.description, size: 18),
                          label: Text(
                            isPlusMember(session.profile)
                                ? 'Check names and dates'
                                : 'Check (Plus)',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 64,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: segments.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 4),
                    itemBuilder: (context, i) {
                      final seg = segments[i];
                      final selected = seg == _segment;
                      return InkWell(
                        onTap: () => setState(() {
                          _segment = seg;
                          _statusFilter = null;
                        }),
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 76,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? scheme.primary.withValues(alpha: 0.18)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: AppIcon(
                                  switch (seg) {
                                    WorkspaceDocSection.all =>
                                      GudgideIcon.folder,
                                    WorkspaceDocSection.shared =>
                                      GudgideIcon.document,
                                    WorkspaceDocSection.student =>
                                      GudgideIcon.description,
                                    WorkspaceDocSection.work =>
                                      GudgideIcon.uploadFile,
                                    WorkspaceDocSection.travel =>
                                      GudgideIcon.event,
                                  },
                                  size: 22,
                                  color: selected
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                seg.label,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: selected
                                          ? scheme.primary
                                          : scheme.onSurfaceVariant,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (_checkResult != null) ...[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AppSectionCard(
                      title: 'Consistency check',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${_checkResult!['summary'] ?? 'Compared names and dates across your papers.'}',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'This does not confirm authenticity or replace official checks.',
                            style: GudGideChromeText.description(context),
                          ),
                          if (_checkResult!['diffs'] is List) ...[
                            const SizedBox(height: 10),
                            for (final raw in _checkResult!['diffs'] as List)
                              if (raw is Map)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Text(
                                    '• ${raw['field'] ?? 'Field'}: ${raw['detail'] ?? raw}',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ),
                          ],
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () =>
                                  setState(() => _checkResult = null),
                              child: const Text('Dismiss'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (needsAttention.isNotEmpty) ...[
                  Padding(
                    key: _needsAttentionKey,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Text(
                      'Needs attention',
                      style: GudGideChromeText.sectionTitle(context),
                    ),
                  ),
                  for (final row in needsAttention)
                    _DocumentRow(
                      row: row,
                      onAdd: () => _addDocument(preferred: row.item),
                      onOpenProfile: row.satisfiedByProfile
                          ? () => AppNavController.active
                              ?.open(context, 'profile.home')
                          : null,
                    ),
                ],
                if (ready.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Text(
                      'Ready',
                      style: GudGideChromeText.sectionTitle(context),
                    ),
                  ),
                  for (final row in ready)
                    _DocumentRow(
                      row: row,
                      onAdd: () => _addDocument(preferred: row.item),
                      onOpenProfile: row.satisfiedByProfile
                          ? () => AppNavController.active
                              ?.open(context, 'profile.home')
                          : null,
                    ),
                ],
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                    child: Text(
                      _statusFilter != null
                          ? 'Nothing in this filter. Tap a KPI again to clear.'
                          : 'No checklist items for this segment yet.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: AppSectionCard(
                    title: 'How this vault works',
                    child: Text(
                      'One store for your papers — Shared, Student, Work, and Travel '
                      'are views, not separate folders. Journey file steps save into '
                      'the same vault. Consistency checks compare names and dates you '
                      'record; they never approve a government document.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ),
              ],
            ),
            if (_uploading || _checking)
              const Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: LinearProgressIndicator(minHeight: 2),
              ),
          ],
        );
      },
    );
  }
}

class _DocumentRow extends StatelessWidget {
  const _DocumentRow({
    required this.row,
    required this.onAdd,
    this.onOpenProfile,
  });

  final WorkspaceChecklistRow row;
  final VoidCallback onAdd;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final statusLabel = switch (row.status) {
      WorkspaceChecklistStatus.missing => 'Missing',
      WorkspaceChecklistStatus.uploaded =>
        row.satisfiedByProfile ? 'On Profile' : 'Uploaded',
      WorkspaceChecklistStatus.needsRecheck => 'Needs re-check',
    };
    final statusColor = switch (row.status) {
      WorkspaceChecklistStatus.missing => scheme.error,
      WorkspaceChecklistStatus.uploaded => scheme.tertiary,
      WorkspaceChecklistStatus.needsRecheck => GudGideColors.goldBright,
    };
    return Material(
      color: scheme.surfaceContainerLowest,
      child: InkWell(
        onTap: row.status == WorkspaceChecklistStatus.missing
            ? onAdd
            : (onOpenProfile ?? onAdd),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: AppIcon(
                  GudgideIcon.document,
                  size: 22,
                  color: statusColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.item.title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      row.item.sectionTags
                          .map((e) => e.label)
                          .join(' · '),
                      style: GudGideChromeText.description(context),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        statusLabel,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onAdd,
                child: Text(
                  row.status == WorkspaceChecklistStatus.missing
                      ? 'Add'
                      : 'Replace',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
