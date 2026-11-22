import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/features/workspace/workspace_document_catalog.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';

/// Full-screen document viewer with share and replace.
class WorkspaceDocumentViewerScreen extends StatefulWidget {
  const WorkspaceDocumentViewerScreen({
    super.key,
    required this.title,
    required this.imageUrl,
    this.onReplace,
    this.subtitle,
  });

  final String title;
  final String imageUrl;
  final String? subtitle;
  final VoidCallback? onReplace;

  static Future<void> open(
    BuildContext context, {
    required String title,
    required String imageUrl,
    String? subtitle,
    VoidCallback? onReplace,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => WorkspaceDocumentViewerScreen(
          title: title,
          imageUrl: imageUrl,
          subtitle: subtitle,
          onReplace: onReplace,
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
            text: '${widget.title}\n$url',
            subject: widget.title,
          ),
        );
      } else {
        final res = await http.get(Uri.parse(url));
        if (res.statusCode < 200 || res.statusCode >= 300) {
          throw StateError('download_failed');
        }
        final safe = widget.title
            .replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_');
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
            subject: widget.title,
            text: widget.title,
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: const TextStyle(color: Colors.white)),
            if (widget.subtitle != null)
              Text(
                widget.subtitle!,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 12,
                ),
              ),
          ],
        ),
        actions: [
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
              child: const Text('Replace', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 5,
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
