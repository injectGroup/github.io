import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/features/workspace/workspace_document_catalog.dart';
import 'package:gudgide/features/workspace/workspace_document_expiry.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';

/// Full-screen document viewer with share, replace, and optional rename.
class WorkspaceDocumentViewerScreen extends StatefulWidget {
  const WorkspaceDocumentViewerScreen({
    super.key,
    required this.title,
    required this.imageUrl,
    this.onReplace,
    this.onRename,
    this.onSetExpiresAt,
    this.expiresAt,
    this.subtitle,
  });

  final String title;
  final String imageUrl;
  final String? subtitle;
  final DateTime? expiresAt;
  final VoidCallback? onReplace;

  /// Persist a new display title; return the saved string or null if cancelled.
  final Future<String?> Function(String currentTitle)? onRename;

  /// Persist expiry (null clears); caller mirrors Calendar + reminders.
  final Future<void> Function(DateTime? expiresAt)? onSetExpiresAt;

  static Future<void> open(
    BuildContext context, {
    required String title,
    required String imageUrl,
    String? subtitle,
    DateTime? expiresAt,
    VoidCallback? onReplace,
    Future<String?> Function(String currentTitle)? onRename,
    Future<void> Function(DateTime? expiresAt)? onSetExpiresAt,
  }) {
    // Why: not fullscreenDialog so the leading back affordance is a chevron
    // and iOS edge-swipe can pop (InteractiveViewer still handles pinch-zoom).
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => WorkspaceDocumentViewerScreen(
          title: title,
          imageUrl: imageUrl,
          subtitle: subtitle,
          expiresAt: expiresAt,
          onReplace: onReplace,
          onRename: onRename,
          onSetExpiresAt: onSetExpiresAt,
        ),
      ),
    );
  }

  /// Resolve a viewable URL from a checklist row (vault file or Profile identity).
  static String? previewUrlFor({
    required WorkspaceChecklistRow row,
    required String? Function(WorkspaceDocProfileLink link) profileUrl,
  }) {
    final docUrl = row.document?.downloadUrl?.trim();
    if (docUrl != null &&
        docUrl.isNotEmpty &&
        !docUrl.startsWith('local://')) {
      return docUrl;
    }
    if (row.satisfiedByProfile && row.item.profileLink != null) {
      final u = profileUrl(row.item.profileLink!)?.trim();
      if (u != null && u.isNotEmpty) return u;
    }
    return null;
  }

  @override
  State<WorkspaceDocumentViewerScreen> createState() =>
      _WorkspaceDocumentViewerScreenState();
}

class _WorkspaceDocumentViewerScreenState
    extends State<WorkspaceDocumentViewerScreen> {
  bool _sharing = false;
  late String _title;
  DateTime? _expiresAt;

  @override
  void initState() {
    super.initState();
    _title = widget.title;
    _expiresAt = widget.expiresAt;
  }

  Future<void> _editExpiry() async {
    final onSet = widget.onSetExpiresAt;
    if (onSet == null) return;
    final now = DateTime.now();
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.event),
              title: Text(
                _expiresAt == null
                    ? 'Set expiry date'
                    : 'Change expiry (${WorkspaceDocumentExpiry.chipLabel(_expiresAt!)})',
              ),
              onTap: () => Navigator.pop(ctx, 'set'),
            ),
            if (_expiresAt != null)
              ListTile(
                leading: const Icon(Icons.event_busy),
                title: const Text('Clear expiry date'),
                onTap: () => Navigator.pop(ctx, 'clear'),
              ),
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text('Cancel'),
              onTap: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'clear') {
      await onSet(null);
      if (mounted) setState(() => _expiresAt = null);
      return;
    }
    if (choice != 'set') return;
    final initial = _expiresAt ?? now.add(const Duration(days: 365));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 40),
      helpText: 'Document expiry date',
    );
    if (picked == null || !mounted) return;
    final next = DateTime(picked.year, picked.month, picked.day);
    await onSet(next);
    if (mounted) setState(() => _expiresAt = next);
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    final messenger = TopNoticeMessenger.of(context);
    try {
      final url = widget.imageUrl;
      if (kIsWeb) {
        await SharePlus.instance.share(
          ShareParams(
            uri: Uri.tryParse(url),
            text: '$_title\n$url',
            subject: _title,
          ),
        );
      } else {
        final res = await http.get(Uri.parse(url));
        if (res.statusCode < 200 || res.statusCode >= 300) {
          throw StateError('download_failed');
        }
        final safe = _title.replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_');
        final name =
            'gudgide_${safe.length > 40 ? safe.substring(0, 40) : safe}.jpg';
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                res.bodyBytes,
                mimeType: 'image/jpeg',
                name: name,
              ),
            ],
            subject: _title,
            text: _title,
          ),
        );
      }
    } catch (e) {
      debugPrint('workspace_doc_share: $e');
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Could not share this document. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _rename() async {
    final onRename = widget.onRename;
    if (onRename == null) return;
    final controller = TextEditingController(text: _title);
    final next = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Document name',
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (next == null || next.isEmpty || !mounted) return;
    final saved = await onRename(next);
    if (saved != null && mounted) {
      setState(() => _title = saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        // Why: black scaffold made the default leading icon disappear; force white.
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back, color: Colors.white, size: 24),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_title, style: const TextStyle(color: Colors.white)),
            if (widget.subtitle != null || _expiresAt != null)
              Text(
                [
                  if (widget.subtitle != null) widget.subtitle!,
                  if (_expiresAt != null)
                    WorkspaceDocumentExpiry.chipLabel(_expiresAt!),
                ].join(' · '),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 12,
                ),
              ),
          ],
        ),
        actions: [
          if (widget.onSetExpiresAt != null)
            IconButton(
              tooltip: 'Expiry date',
              onPressed: _editExpiry,
              icon: const Icon(Icons.event_outlined, color: Colors.white),
            ),
          if (widget.onRename != null)
            IconButton(
              tooltip: 'Rename',
              onPressed: _rename,
              icon: const Icon(Icons.edit_outlined, color: Colors.white),
            ),
          IconButton(
            tooltip: 'Share',
            onPressed: _sharing ? null : _share,
            icon: _sharing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const AppIcon(GudgideIcon.share, color: Colors.white),
          ),
          if (widget.onReplace != null)
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                widget.onReplace!();
              },
              child: const Text(
                'Replace',
                style: TextStyle(color: Colors.white),
              ),
            ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 5,
          // Why: keep pan off at 1× so iOS edge-swipe / Android back aren't stolen.
          panEnabled: true,
          scaleEnabled: true,
          child: Image.network(
            widget.imageUrl,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              return const SizedBox(
                width: 48,
                height: 48,
                child: CircularProgressIndicator(color: Colors.white),
              );
            },
            errorBuilder: (_, _, _) => Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load this image.',
                style: TextStyle(color: scheme.onInverseSurface),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
