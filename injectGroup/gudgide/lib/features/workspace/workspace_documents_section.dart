import 'package:flutter/material.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/admin/knowledge_hub_chrome.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/features/workspace/id_cards/digital_licence_strip.dart';
import 'package:gudgide/features/workspace/id_cards/digital_national_id_strip.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_strip.dart';
import 'package:gudgide/features/workspace/workspace_document_analysis.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_catalog.dart';
import 'package:gudgide/features/workspace/workspace_document_expiry.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_assign.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_flow.dart';
import 'package:gudgide/features/workspace/workspace_document_viewer_screen.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/features/workspace/workspace_tall_sheet.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

/// Why: keep “How this vault works” dismissed until the member asks again.
const _kVaultHelpOpen = 'workspace_documents_vault_help_open';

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
  bool _expiringFilter = false;
  Map<String, dynamic>? _checkResult;
  WorkspaceDocLeaseReview? _leaseReview;
  bool _checking = false;
  bool _analysing = false;
  bool _uploading = false;
  bool _readyGrid = true;
  bool _vaultHelpOpen = true;
  final _needsAttentionKey = GlobalKey();
  List<WorkspaceDocument>? _lastDocs;

  SessionState get session => widget.session;
  WorkspaceService get service => widget.service;

  @override
  void initState() {
    super.initState();
    // Why: All shows Profile + vault papers together; pathway tabs still filter.
    _segment = WorkspaceDocSection.all;
    _loadVaultHelpPref();
  }

  Future<void> _loadVaultHelpPref() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _vaultHelpOpen = prefs.getBool(_kVaultHelpOpen) ?? true;
    });
  }

  Future<void> _setVaultHelpOpen(bool open) async {
    setState(() => _vaultHelpOpen = open);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kVaultHelpOpen, open);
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
      destinationCountry: session.destinationCountry,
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
    final rows = catalog.map((item) {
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

    // Why: Journey / other uploads may land with unknown checklist ids — still
    // show them in Ready so one vault connects every upload origin.
    final known = rows.map((r) => r.item.id).toSet();
    for (final d in docs) {
      if (d.checklistItemId.isNotEmpty && known.contains(d.checklistItemId)) {
        continue;
      }
      if (!d.hasFile) continue;
      rows.add(
        WorkspaceChecklistRow(
          item: WorkspaceDocCatalogItem(
            id: d.checklistItemId.isEmpty ? d.id : d.checklistItemId,
            title: d.title.isEmpty ? 'Uploaded document' : d.title,
            sectionTags: d.sectionTags
                .map(
                  (t) => WorkspaceDocSection.values.firstWhere(
                    (s) => s.tag == t,
                    orElse: () => WorkspaceDocSection.shared,
                  ),
                )
                .toList(),
            hint: 'Saved from another part of the app into this vault.',
          ),
          status: d.status == WorkspaceDocumentStatus.needsRecheck
              ? WorkspaceChecklistStatus.needsRecheck
              : WorkspaceChecklistStatus.uploaded,
          document: d,
        ),
      );
    }
    return rows;
  }

  String? _profileUrl(WorkspaceDocProfileLink link) {
    final p = session.profile;
    return switch (link) {
      WorkspaceDocProfileLink.passport => p.passportImageUrl,
      WorkspaceDocProfileLink.nin => p.ninImageUrl,
      WorkspaceDocProfileLink.ukId => p.ukIdImageUrl,
    };
  }

  String? _previewUrl(WorkspaceChecklistRow row) =>
      WorkspaceDocumentViewerScreen.previewUrlFor(
        row: row,
        profileUrl: _profileUrl,
      );

  Future<void> _openReady(WorkspaceChecklistRow row) async {
    final url = _previewUrl(row);
    if (url == null) {
      await _addDocument(preferred: row.item);
      return;
    }
    if (!mounted) return;
    final doc = row.document;
    final title = doc?.title.trim().isNotEmpty == true
        ? doc!.title
        : row.item.title;
    await WorkspaceDocumentViewerScreen.open(
      context,
      title: title,
      imageUrl: url,
      subtitle: row.item.sectionTags.map((e) => e.label).join(' · '),
      expiresAt: doc?.expiresAt,
      onReplace: () => _addDocument(preferred: row.item),
      onRename: doc == null
          ? null
          : (current) async {
              await service.renameWorkspaceDocument(
                docId: doc.id,
                title: current,
              );
              return current.trim();
            },
      onSetExpiresAt: doc == null
          ? null
          : (next) async {
              await service.setDocumentExpiresAt(
                session: session,
                docId: doc.id,
                title: title,
                expiresAt: next,
              );
            },
    );
  }

  /// Segment-only filter (KPI counts must match what the list can show).
  List<WorkspaceChecklistRow> _rowsInSegment(List<WorkspaceChecklistRow> rows) {
    if (_segment == WorkspaceDocSection.all) return rows;
    return rows
        .where((r) => r.item.sectionTags.contains(_segment))
        .toList(growable: false);
  }

  List<WorkspaceChecklistRow> _filtered(List<WorkspaceChecklistRow> rows) {
    var out = _rowsInSegment(rows);
    if (_statusFilter != null) {
      out = out.where((r) => r.status == _statusFilter).toList();
    }
    if (_expiringFilter) {
      out = out.where((r) {
        final exp = r.document?.expiresAt;
        if (exp == null) return false;
        return WorkspaceDocumentExpiry.isExpiringSoon(exp);
      }).toList();
    }
    return out;
  }

  int _expiringSoonCount(List<WorkspaceDocument> docs) {
    var n = 0;
    for (final d in docs) {
      final exp = d.expiresAt;
      if (exp != null && WorkspaceDocumentExpiry.isExpiringSoon(exp)) n += 1;
    }
    return n;
  }

  void _toggleStatusFilter(WorkspaceChecklistStatus status) {
    setState(() {
      _expiringFilter = false;
      if (_statusFilter == status) {
        _statusFilter = null;
        return;
      }
      // Why: Ready/Missing KPIs used to count every segment while the list
      // stayed on Travel — Profile UK ID (Shared) looked "missing". Jump to All.
      _segment = WorkspaceDocSection.all;
      _statusFilter = status;
    });
  }

  void _toggleExpiringFilter() {
    setState(() {
      _statusFilter = null;
      _segment = WorkspaceDocSection.all;
      _expiringFilter = !_expiringFilter;
    });
  }

  Future<DateTime?> _promptExpiresAt({DateTime? current}) async {
    final now = DateTime.now();
    final initial = current ?? now.add(const Duration(days: 365));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 40),
      helpText: 'Document expiry date',
    );
    if (picked == null) return null;
    return DateTime(picked.year, picked.month, picked.day);
  }

  /// After upload: OCR suggest fields/expiry → confirm → optional lease review.
  Future<void> _offerAnalysisAfterUpload(WorkspaceDocument doc) async {
    if (!mounted) return;
    if (!isPlusMember(session.profile)) {
      await _offerExpiryAfterUploadManual(doc);
      return;
    }
    setState(() => _analysing = true);
    try {
      final raw = await service.analyseWorkspaceDocument(
        docId: doc.id,
        mode: 'read_fields',
      );
      if (!mounted) return;
      setState(() => _analysing = false);
      final fields = WorkspaceDocReadFields.fromMap(raw);
      if (!fields.ok || !fields.hasAnySuggestion) {
        await _offerExpiryAfterUploadManual(doc);
      } else {
        await _confirmExtractedDetails(doc, fields);
      }
    } catch (e) {
      debugPrint('workspace_doc_read_fields: $e');
      if (mounted) {
        setState(() => _analysing = false);
        await _offerExpiryAfterUploadManual(doc);
      }
    }
    if (!mounted) return;
    if (doc.checklistItemId == 'housing_lease') {
      await _runLeaseReview(doc);
    }
  }

  Future<void> _offerExpiryAfterUploadManual(WorkspaceDocument doc) async {
    if (!mounted) return;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Expiry date?'),
        content: const Text(
          'Add when this paper expires so gudgide can remind you daily '
          'in the last 30 days — and once about 90 days out.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'skip'),
            child: const Text('Skip'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'set'),
            child: const Text('Set date'),
          ),
        ],
      ),
    );
    if (choice != 'set' || !mounted) return;
    final picked = await _promptExpiresAt(current: doc.expiresAt);
    if (picked == null || !mounted) return;
    await service.setDocumentExpiresAt(
      session: session,
      docId: doc.id,
      title: doc.title,
      expiresAt: picked,
    );
  }

  Future<void> _confirmExtractedDetails(
    WorkspaceDocument doc,
    WorkspaceDocReadFields suggested,
  ) async {
    if (!mounted) return;
    final result = await _showTallSheet<_ExtractConfirmResult>(
      builder: (ctx) => _ExtractConfirmSheet(
        title: doc.title,
        suggested: suggested,
      ),
    );
    if (result == null || result.skipped || !mounted) return;
    await service.updateDocumentExtractedFields(
      docId: doc.id,
      holderName: result.holderName,
      dateOfBirth: result.dateOfBirth,
      documentNumber: result.documentNumber,
    );
    if (result.expiresAt != null) {
      await service.setDocumentExpiresAt(
        session: session,
        docId: doc.id,
        title: doc.title,
        expiresAt: result.expiresAt,
      );
    }
  }

  Future<void> _runLeaseReview(WorkspaceDocument doc) async {
    if (!mounted) return;
    if (!isPlusMember(session.profile)) {
      await PlanScreen.open(context, session);
      return;
    }
    setState(() {
      _analysing = true;
      _leaseReview = null;
    });
    try {
      final raw = await service.analyseWorkspaceDocument(
        docId: doc.id,
        mode: 'lease_review',
      );
      if (!mounted) return;
      final review = WorkspaceDocLeaseReview.fromMap(raw);
      setState(() {
        _analysing = false;
        _leaseReview = review.ok ? review : null;
      });
      if (!review.ok && mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              review.error == 'lease_review_only_housing_lease'
                  ? 'Lease review is only for Housing lease / tenancy.'
                  : 'Could not review this lease. Try again later.',
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('workspace_doc_lease_review: $e');
      if (!mounted) return;
      setState(() => _analysing = false);
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().contains('resource-exhausted')
                ? 'AI allowance used up. See plans for more checks.'
                : 'Could not review this lease. Try again later.',
          ),
        ),
      );
    }
  }

  Future<void> _reviewHousingLeaseFromStrip(List<WorkspaceDocument> docs) async {
    WorkspaceDocument? lease;
    for (final d in docs) {
      if (d.checklistItemId == 'housing_lease' && d.hasFile) {
        lease = d;
        break;
      }
    }
    if (lease == null) {
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Upload your full Housing lease / tenancy first, then tap Review lease.',
          ),
        ),
      );
      return;
    }
    await _runLeaseReview(lease);
  }

  /// Near-full-height sheet so lists and forms are usable without half-modal scroll.
  Future<T?> _showTallSheet<T>({required WidgetBuilder builder}) {
    return showWorkspaceTallSheet<T>(context: context, builder: builder);
  }

  WorkspaceDocSection _defaultCustomCategory() {
    if (_segment == WorkspaceDocSection.all) return WorkspaceDocSection.shared;
    return _segment;
  }

  Future<WorkspaceDocCatalogItem?> _promptCustomDocument() {
    return _showTallSheet<WorkspaceDocCatalogItem>(
      builder: (ctx) => _CustomDocumentSheet(
        initialCategory: _defaultCustomCategory(),
      ),
    );
  }

  Future<String?> _promptCaptureKind() {
    return _showTallSheet<String>(
      builder: (ctx) => ListView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
        children: [
          const ListTile(
            title: Text('Upload document'),
            subtitle: Text(
              'Scan finds the page and auto-captures; photo and gallery are separate.',
            ),
          ),
          ListTile(
            leading: const AppIcon(GudgideIcon.camera, size: 22),
            title: const Text('Scan document'),
            subtitle: Text(
              WorkspaceDocumentCapture.supportsNativeScan
                  ? 'Live edge detect, auto-capture, multi-page — then edit'
                  : 'Camera then crop, colour, and edges',
            ),
            onTap: () => Navigator.pop(ctx, 'scan'),
          ),
          ListTile(
            leading: const AppIcon(GudgideIcon.camera, size: 22),
            title: const Text('Take photo'),
            subtitle: const Text('Single shot, then crop and filters'),
            onTap: () => Navigator.pop(ctx, 'camera'),
          ),
          ListTile(
            leading: const AppIcon(GudgideIcon.image, size: 22),
            title: const Text('Choose from gallery'),
            subtitle: const Text('Pick an image, then crop and filters'),
            onTap: () => Navigator.pop(ctx, 'gallery'),
          ),
        ],
      ),
    );
  }

  Future<void> _addDocument({WorkspaceDocCatalogItem? preferred}) async {
    // Why: checklist rows already have Add — top button is for other labelled papers.
    final item = preferred ?? await _promptCustomDocument();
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

    final captureKind = await _promptCaptureKind();
    if (captureKind == null || !mounted) return;

    final messenger = TopNoticeMessenger.of(context);
    try {
      final kind = switch (captureKind) {
        'scan' => WorkspaceDocCaptureKind.scan,
        'camera' => WorkspaceDocCaptureKind.camera,
        _ => WorkspaceDocCaptureKind.gallery,
      };
      // Why: multi-page Scan from one checklist row fills that row then the
      // next catalog slots in the same segment; member can rematch manually.
      final catalog = WorkspaceDocumentCatalog.forMember(
        pathway: session.pathway,
        corridor: session.corridor,
        destinationCountry: session.destinationCountry,
      );
      final segmentPeers = catalog.where((c) {
        if (c.id == item.id) return false;
        if (_segment == WorkspaceDocSection.all) return true;
        return c.sectionTags.contains(_segment) ||
            c.sectionTags.contains(WorkspaceDocSection.shared);
      });
      final ordered = <WorkspaceDocCatalogItem>[item, ...segmentPeers];
      final targets = [
        for (final it in ordered)
          WorkspaceScanTargetSlot(
            id: 'vault_${it.id}',
            label: it.title,
            checklistItemId: it.id,
          ),
      ];
      const start = 0;
      final assignments = await WorkspaceDocumentScanFlow.captureAssignAndEdit(
        context,
        kind: kind,
        targets: targets,
        startTargetIndex: start,
        editTitle: 'Assign ${item.title} scans',
      );
      if (assignments == null || assignments.isEmpty || !mounted) return;
      setState(() => _uploading = true);

      WorkspaceDocument? lastUploaded;
      for (final a in assignments) {
        final checklistId = a.slot.checklistItemId;
        if (checklistId == null) continue;
        final catalog = WorkspaceDocumentCatalog.byId(checklistId) ??
            (checklistId == item.id ? item : null);
        if (catalog == null) continue;
        final fileName = '${catalog.id}_refined.png';
        lastUploaded = await service.uploadDocument(
          item: catalog,
          bytes: a.bytes,
          fileName: fileName,
          contentType: 'image/png',
          session: session,
        );
      }
      if (!mounted) return;
      setState(() => _uploading = false);
      if (lastUploaded != null) {
        await _offerAnalysisAfterUpload(lastUploaded);
      }
      if (!mounted) return;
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
        // Why: refresh local daily/90d schedules whenever vault expiry data changes.
        if (!identical(docs, _lastDocs)) {
          _lastDocs = docs;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            service.syncDocumentExpiryReminders(
              session: session,
              documents: docs,
            );
          });
        }
        final rows = _rows(docs);
        final segmentRows = _rowsInSegment(rows);
        // Why: KPI numbers must match the active segment (Travel ≠ Shared Profile ID).
        final readiness = computeDocReadiness(segmentRows);
        final globalReadiness = computeDocReadiness(rows);
        final expiringSoon = _expiringSoonCount(docs);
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
            RefreshIndicator(
              onRefresh: service.refreshDocuments,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 28),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AppSectionIntro(
                      title: 'Your documents',
                      child: const Text(
                        'You know how frustrating it is when you need a document '
                        'and you forgot it? That won’t happen again — keep the '
                        'papers you need here.',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: KnowledgeFocusCard(
                    title: 'Vault readiness',
                    detail: globalReadiness.needsRecheck > 0
                        ? '${globalReadiness.needsRecheck} need a name/date re-check'
                        : globalReadiness.missing > 0
                            ? 'Add the papers you will need on the road'
                            : 'High-value papers are ready in one place',
                    progress: globalReadiness.progress,
                    progressLabel:
                        '${globalReadiness.ready} of ${globalReadiness.total} ready'
                        '${_segment == WorkspaceDocSection.all ? '' : ' · this tab ${readiness.ready}/${readiness.total}'}',
                    urgent: globalReadiness.needsRecheck > 0,
                    onTap: () {
                      _toggleStatusFilter(
                        globalReadiness.needsRecheck > 0
                            ? WorkspaceChecklistStatus.needsRecheck
                            : WorkspaceChecklistStatus.missing,
                      );
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        final ctx = _needsAttentionKey.currentContext;
                        if (ctx != null && mounted) {
                          Scrollable.ensureVisible(
                            ctx,
                            duration: const Duration(milliseconds: 280),
                          );
                        }
                      });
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
                        detail: _segment == WorkspaceDocSection.all
                            ? 'Still to add'
                            : '${_segment.label} only',
                        accent: scheme.error,
                        onTap: () => _toggleStatusFilter(
                          WorkspaceChecklistStatus.missing,
                        ),
                      ),
                      KnowledgeKpiTile(
                        width: tileW.clamp(96, 160),
                        icon: GudgideIcon.checkCircle,
                        label: 'Ready',
                        value: '${readiness.ready}',
                        detail: _segment == WorkspaceDocSection.all
                            ? 'Vault / Profile'
                            : '${_segment.label} only',
                        accent: scheme.tertiary,
                        onTap: () => _toggleStatusFilter(
                          WorkspaceChecklistStatus.uploaded,
                        ),
                      ),
                      KnowledgeKpiTile(
                        width: tileW.clamp(96, 160),
                        icon: GudgideIcon.alarm,
                        label: 'Re-check',
                        value: '${readiness.needsRecheck}',
                        detail: 'Names / dates',
                        accent: GudGideColors.goldBright,
                        onTap: () => _toggleStatusFilter(
                          WorkspaceChecklistStatus.needsRecheck,
                        ),
                      ),
                    ],
                  ),
                ),
                if (expiringSoon > 0) ...[
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FilterChip(
                        selected: _expiringFilter,
                        avatar: AppIcon(
                          GudgideIcon.alarm,
                          size: 16,
                          color: _expiringFilter
                              ? scheme.onSecondaryContainer
                              : scheme.error,
                        ),
                        label: Text(
                          _expiringFilter
                              ? 'Expiring soon · $expiringSoon'
                              : 'Expiring soon ($expiringSoon)',
                        ),
                        onSelected: (_) => _toggleExpiringFilter(),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed:
                                  _uploading ? null : () => _addDocument(),
                              icon: const AppIcon(GudgideIcon.upload, size: 18),
                              label: const Text('Add other'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed:
                                  _checking ? null : _runConsistencyCheck,
                              icon: const AppIcon(
                                GudgideIcon.description,
                                size: 18,
                              ),
                              label: Text(
                                isPlusMember(session.profile)
                                    ? 'Check names and dates'
                                    : 'Check (Plus)',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: (_analysing || _uploading)
                              ? null
                              : () => _reviewHousingLeaseFromStrip(docs),
                          icon: const AppIcon(GudgideIcon.home, size: 18),
                          label: Text(
                            _analysing
                                ? 'Reading document…'
                                : isPlusMember(session.profile)
                                    ? 'Review lease'
                                    : 'Review lease (Plus)',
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
                          _expiringFilter = false;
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
                if (_segment == WorkspaceDocSection.all ||
                    _segment == WorkspaceDocSection.travel) ...[
                  const SizedBox(height: 8),
                  DigitalPassportStrip(service: service),
                ],
                if (_segment == WorkspaceDocSection.all ||
                    _segment == WorkspaceDocSection.travel ||
                    _segment == WorkspaceDocSection.shared) ...[
                  const SizedBox(height: 4),
                  DigitalLicenceStrip(service: service),
                ],
                if (_segment == WorkspaceDocSection.all ||
                    _segment == WorkspaceDocSection.shared) ...[
                  const SizedBox(height: 4),
                  DigitalNationalIdStrip(service: service),
                ],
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
                if (_leaseReview != null) ...[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AppSectionCard(
                      title: 'Lease review',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _leaseReview!.summary,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _leaseReview!.disclaimer,
                            style: GudGideChromeText.description(context),
                          ),
                          if (_leaseReview!.flags.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            for (final flag in _leaseReview!.flags)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(
                                  '• [${flag.severity}] ${flag.title}: ${flag.detail}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                          ],
                          if (_leaseReview!.citations.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            for (final c in _leaseReview!.citations)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  onPressed: () async {
                                    final uri = Uri.tryParse(c.url);
                                    if (uri == null) return;
                                    await launchUrl(
                                      uri,
                                      mode: LaunchMode.externalApplication,
                                    );
                                  },
                                  child: Text(c.title),
                                ),
                              ),
                          ],
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () =>
                                  setState(() => _leaseReview = null),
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
                      onOpen: row.status == WorkspaceChecklistStatus.missing
                          ? () => _addDocument(preferred: row.item)
                          : () => _openReady(row),
                      onAdd: () => _addDocument(preferred: row.item),
                    ),
                ],
                if (ready.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Ready',
                            style: GudGideChromeText.sectionTitle(context),
                          ),
                        ),
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment<bool>(
                              value: true,
                              icon: Icon(Icons.grid_view_rounded, size: 18),
                              tooltip: 'Grid',
                            ),
                            ButtonSegment<bool>(
                              value: false,
                              icon: Icon(Icons.view_list_rounded, size: 18),
                              tooltip: 'List',
                            ),
                          ],
                          selected: {_readyGrid},
                          onSelectionChanged: (s) =>
                              setState(() => _readyGrid = s.first),
                          style: const ButtonStyle(
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_readyGrid)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: ready.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.78,
                        ),
                        itemBuilder: (context, i) {
                          final row = ready[i];
                          return _ReadyGridTile(
                            row: row,
                            previewUrl: _previewUrl(row),
                            onOpen: () => _openReady(row),
                            onReplace: () =>
                                _addDocument(preferred: row.item),
                          );
                        },
                      ),
                    )
                  else
                    for (final row in ready)
                      _DocumentRow(
                        row: row,
                        onOpen: () => _openReady(row),
                        onAdd: () => _addDocument(preferred: row.item),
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
                  child: _vaultHelpOpen
                      ? AppSectionCard(
                          title: 'How this vault works',
                          trailing: IconButton(
                            tooltip: 'Dismiss',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _setVaultHelpOpen(false),
                            icon: const AppIcon(GudgideIcon.close, size: 20),
                          ),
                          child: Text(
                            'Your papers live in one vault. All, Shared, Student, '
                            'Work and Travel only filter that same list — they are '
                            'not separate folders.\n\n'
                            'Anything you add in Journey, Profile or here shows up '
                            'in this list. Open a Ready item full screen to view or '
                            'share it.\n\n'
                            'If we check names and dates, that is only a tip. It '
                            'does not mean a government office has accepted the '
                            'document.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        )
                      : Align(
                          alignment: Alignment.centerRight,
                          child: IconButton(
                            tooltip: 'How this vault works',
                            onPressed: () => _setVaultHelpOpen(true),
                            icon: AppIcon(
                              GudgideIcon.info,
                              size: 22,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                ),
              ],
              ),
            ),
            if (_uploading || _checking || _analysing)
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

class _ReadyGridTile extends StatelessWidget {
  const _ReadyGridTile({
    required this.row,
    required this.previewUrl,
    required this.onOpen,
    required this.onReplace,
  });

  final WorkspaceChecklistRow row;
  final String? previewUrl;
  final VoidCallback onOpen;
  final VoidCallback onReplace;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: previewUrl == null
                  ? ColoredBox(
                      color: scheme.surfaceContainerHighest,
                      child: const Center(
                        child: AppIcon(GudgideIcon.document, size: 36),
                      ),
                    )
                  : Image.network(
                      previewUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => ColoredBox(
                        color: scheme.surfaceContainerHighest,
                        child: const Center(
                          child: AppIcon(GudgideIcon.document, size: 36),
                        ),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 4, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      row.item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Replace',
                    visualDensity: VisualDensity.compact,
                    onPressed: onReplace,
                    icon: const AppIcon(GudgideIcon.upload, size: 18),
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

class _DocumentRow extends StatelessWidget {
  const _DocumentRow({
    required this.row,
    required this.onAdd,
    required this.onOpen,
  });

  final WorkspaceChecklistRow row;
  final VoidCallback onAdd;
  final VoidCallback onOpen;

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
    final expiresAt = row.document?.expiresAt;
    final expiryLabel =
        expiresAt == null ? null : WorkspaceDocumentExpiry.chipLabel(expiresAt);
    final expiryUrgent = expiresAt != null &&
        WorkspaceDocumentExpiry.isExpiringSoon(expiresAt);
    final expiryColor = expiryUrgent ? scheme.error : scheme.onSurfaceVariant;
    return Material(
      color: scheme.surfaceContainerLowest,
      child: InkWell(
        onTap: onOpen,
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
                      row.item.sectionTags.map((e) => e.label).join(' · '),
                      style: GudGideChromeText.description(context),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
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
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: statusColor,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        if (expiryLabel != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: expiryColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              expiryLabel,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: expiryColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                      ],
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

/// Tall sheet: label a custom vault paper and choose Shared/Student/Work/Travel.
class _CustomDocumentSheet extends StatefulWidget {
  const _CustomDocumentSheet({required this.initialCategory});

  final WorkspaceDocSection initialCategory;

  @override
  State<_CustomDocumentSheet> createState() => _CustomDocumentSheetState();
}

class _CustomDocumentSheetState extends State<_CustomDocumentSheet> {
  late final TextEditingController _title;
  late WorkspaceDocSection _category;
  String? _error;

  static const _categories = [
    WorkspaceDocSection.shared,
    WorkspaceDocSection.student,
    WorkspaceDocSection.work,
    WorkspaceDocSection.travel,
  ];

  @override
  void initState() {
    super.initState();
    _title = TextEditingController();
    _category = widget.initialCategory == WorkspaceDocSection.all
        ? WorkspaceDocSection.shared
        : widget.initialCategory;
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _submit() {
    final label = _title.text.trim();
    if (label.isEmpty) {
      setState(() => _error = 'Enter a name for this document.');
      return;
    }
    final id = 'custom_${const Uuid().v4()}';
    Navigator.pop(
      context,
      WorkspaceDocCatalogItem(
        id: id,
        title: label,
        sectionTags: [_category],
        hint: 'Custom document you labelled',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'Add other document',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(
                'Checklist papers already have Add on each row. Use this for '
                'anything else — give it a label and choose where it should appear.',
                style: GudGideChromeText.description(context),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Document name',
                  hintText: 'e.g. Landlord reference letter',
                  errorText: _error,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 20),
              Text(
                'Save under',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final cat in _categories)
                    ChoiceChip(
                      label: Text(cat.label),
                      selected: _category == cat,
                      onSelected: (_) => setState(() => _category = cat),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'It will show in All and in the ${_category.label} segment.',
                style: GudGideChromeText.description(context),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(
              onPressed: _submit,
              child: const Text('Continue to upload'),
            ),
          ),
        ),
      ],
    );
  }
}

class _ExtractConfirmResult {
  const _ExtractConfirmResult({
    required this.skipped,
    this.holderName,
    this.dateOfBirth,
    this.documentNumber,
    this.expiresAt,
  });

  final bool skipped;
  final String? holderName;
  final String? dateOfBirth;
  final String? documentNumber;
  final DateTime? expiresAt;
}

/// Confirm-before-write sheet for OCR suggestions after upload.
class _ExtractConfirmSheet extends StatefulWidget {
  const _ExtractConfirmSheet({
    required this.title,
    required this.suggested,
  });

  final String title;
  final WorkspaceDocReadFields suggested;

  @override
  State<_ExtractConfirmSheet> createState() => _ExtractConfirmSheetState();
}

class _ExtractConfirmSheetState extends State<_ExtractConfirmSheet> {
  late final TextEditingController _name;
  late final TextEditingController _dob;
  late final TextEditingController _number;
  DateTime? _expiresAt;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.suggested.holderName ?? '');
    _dob = TextEditingController(text: widget.suggested.dateOfBirth ?? '');
    _number =
        TextEditingController(text: widget.suggested.documentNumber ?? '');
    _expiresAt = widget.suggested.expiresAt;
  }

  @override
  void dispose() {
    _name.dispose();
    _dob.dispose();
    _number.dispose();
    super.dispose();
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final initial = _expiresAt ?? now.add(const Duration(days: 365));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 40),
      helpText: 'Document expiry date',
    );
    if (picked == null) return;
    setState(() {
      _expiresAt = DateTime(picked.year, picked.month, picked.day);
    });
  }

  void _accept() {
    Navigator.pop(
      context,
      _ExtractConfirmResult(
        skipped: false,
        holderName: _name.text.trim(),
        dateOfBirth: _dob.text.trim(),
        documentNumber: _number.text.trim(),
        expiresAt: _expiresAt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final expiryLabel = _expiresAt == null
        ? 'Not set — tap to add'
        : '${_expiresAt!.year}-'
            '${_expiresAt!.month.toString().padLeft(2, '0')}-'
            '${_expiresAt!.day.toString().padLeft(2, '0')}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'Confirm extracted details',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(
                'We read “${widget.title}” and suggested these fields. '
                'Check them before saving — nothing is written until you Accept.',
                style: GudGideChromeText.description(context),
              ),
              const SizedBox(height: 8),
              Text(
                widget.suggested.disclaimer,
                style: GudGideChromeText.description(context),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Holder name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _dob,
                decoration: const InputDecoration(
                  labelText: 'Date of birth',
                  hintText: 'As printed on the paper',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _number,
                decoration: const InputDecoration(
                  labelText: 'Document number',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Expiry date'),
                subtitle: Text(expiryLabel),
                trailing: const Icon(Icons.event),
                onTap: _pickExpiry,
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(
                      context,
                      const _ExtractConfirmResult(skipped: true),
                    ),
                    child: const Text('Skip'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: _accept,
                    child: const Text('Accept'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
