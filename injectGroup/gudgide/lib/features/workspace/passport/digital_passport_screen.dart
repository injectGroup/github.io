import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/app_haptics.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/document_immersive.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_flip_book.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_models.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_sample.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_assign.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_flow.dart';
import 'package:gudgide/features/workspace/workspace_document_viewer_screen.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

enum _PassportViewMode { pages, flipBook }

/// Dedicated passport page: Pages (document) + Flip book experiences.
class DigitalPassportScreen extends StatefulWidget {
  const DigitalPassportScreen({
    super.key,
    required this.service,
    required this.passportId,
  });

  final WorkspaceService service;
  final String passportId;

  static Future<void> open(
    BuildContext context, {
    required WorkspaceService service,
    required String passportId,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DigitalPassportScreen(
          service: service,
          passportId: passportId,
        ),
      ),
    );
  }

  @override
  State<DigitalPassportScreen> createState() => _DigitalPassportScreenState();
}

class _DigitalPassportScreenState extends State<DigitalPassportScreen> {
  _PassportViewMode _mode = _PassportViewMode.pages;
  bool _uploading = false;
  int _focusIndex = 0;
  bool _immersiveApplied = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncImmersiveChrome();
  }

  @override
  void dispose() {
    if (_immersiveApplied) {
      DocumentImmersive.restore();
    }
    super.dispose();
  }

  void _syncImmersiveChrome() {
    final want = DocumentImmersive.shouldHideChrome(
      context,
      flipMode: _mode == _PassportViewMode.flipBook,
    );
    if (want == _immersiveApplied) return;
    _immersiveApplied = want;
    DocumentImmersive.apply(want);
  }

  Future<void> _uploadPage(DigitalPassportBook book, int pageIndex) async {
    if (_uploading) return;
    final messenger = TopNoticeMessenger.of(context);
    final choice = await showModalBottomSheet<WorkspaceDocCaptureKind>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.document_scanner_outlined),
                title: const Text('Scan document'),
                subtitle: Text(
                  WorkspaceDocumentCapture.supportsNativeScan
                      ? 'Live edge detect, auto-capture, multi-page — then assign'
                      : 'Camera then crop, colour, and edges',
                ),
                onTap: () => Navigator.pop(ctx, WorkspaceDocCaptureKind.scan),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take photo'),
                subtitle: const Text('Single shot, then crop and filters'),
                onTap: () => Navigator.pop(ctx, WorkspaceDocCaptureKind.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                subtitle: const Text(
                  'Images or PDF — pick a media type, then continue',
                ),
                onTap: () =>
                    Navigator.pop(ctx, WorkspaceDocCaptureKind.gallery),
              ),
            ],
          ),
        );
      },
    );
    if (choice == null || !mounted) return;

    final start = book.pages.indexWhere((p) => p.index == pageIndex);
    late final List<WorkspaceScanAssignment> assignments;
    try {
      final result = await WorkspaceDocumentScanFlow.captureAssignAndEdit(
        context,
        kind: choice,
        targets: [
          for (final p in book.pages)
            WorkspaceScanTargetSlot(
              id: 'passport_${book.id}_${p.index}',
              label: p.title,
              pageIndex: p.index,
            ),
        ],
        startTargetIndex: start < 0 ? 0 : start,
        editTitle: 'Assign passport pages',
      );
      if (result == null || result.isEmpty || !mounted) return;
      assignments = result;
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not capture page: $e')),
      );
      return;
    }

    setState(() => _uploading = true);
    try {
      for (final a in assignments) {
        final idx = a.slot.pageIndex;
        if (idx == null) continue;
        await widget.service.uploadPassportPage(
          passportId: book.id,
          pageIndex: idx,
          bytes: a.bytes,
          fileName: 'passport_page_$idx.jpg',
          contentType: 'image/jpeg',
        );
      }
      await AppHaptics.success();
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            assignments.length == 1
                ? 'Page saved. Update it again whenever you get a new stamp.'
                : '${assignments.length} pages saved from this Scan.',
          ),
        ),
      );
    } catch (e) {
      await AppHaptics.warning();
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text('Upload failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _openPage(DigitalPassportBook book, DigitalPassportPage page) {
    if (page.hasNetworkImage) {
      return WorkspaceDocumentViewerScreen.open(
        context,
        title: page.title,
        imageUrl: page.downloadUrl!,
        subtitle: book.displayTitle,
        onReplace: () => _uploadPage(book, page.index),
        onRename: (current) => widget.service.renamePassportPage(
          passportId: book.id,
          pageIndex: page.index,
          title: current,
        ),
      );
    }
    return _uploadPage(book, page.index);
  }

  Future<void> _deleteBook(DigitalPassportBook book) async {
    final messenger = TopNoticeMessenger.of(context);
    await AppHaptics.hold();
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete passport?'),
        content: Text(
          'Remove ${book.displayTitle} from your digital books?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.service.deletePassport(book.id);
      await AppHaptics.heavy();
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(content: Text('${book.displayTitle} deleted')),
      );
    } catch (e) {
      await AppHaptics.warning();
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Could not delete passport: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DigitalPassportBook?>(
      stream: widget.service.watchPassport(widget.passportId),
      builder: (context, snap) {
        final book = snap.data;
        if (book == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Passport')),
            body: Center(
              child: snap.connectionState == ConnectionState.waiting
                  ? const CircularProgressIndicator()
                  : const Text('Passport not found.'),
            ),
          );
        }

        // Landscape / foldable flip: remove all headers/menus; document fills screen.
        final immersiveFlip = DocumentImmersive.shouldHideChrome(
          context,
          flipMode: _mode == _PassportViewMode.flipBook,
        );
        // Why: sync after orientation/mode settle so System UI matches chrome.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _syncImmersiveChrome();
        });

        return Scaffold(
          appBar: immersiveFlip
              ? null
              : AppBar(
                  title: Text(book.displayTitle),
                  actions: [
                    if (_uploading)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Center(
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      )
                    else
                      IconButton(
                        tooltip: 'Delete passport',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _deleteBook(book),
                      ),
                  ],
                ),
          body: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!immersiveFlip)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: SegmentedButton<_PassportViewMode>(
                        segments: const [
                          ButtonSegment(
                            value: _PassportViewMode.pages,
                            label: Text('Pages'),
                            icon: Icon(Icons.view_agenda_outlined, size: 18),
                          ),
                          ButtonSegment(
                            value: _PassportViewMode.flipBook,
                            label: Text('Flip book'),
                            icon: Icon(Icons.menu_book_outlined, size: 18),
                          ),
                        ],
                        selected: {_mode},
                        onSelectionChanged: (s) async {
                          await AppHaptics.selection();
                          if (!mounted) return;
                          setState(() => _mode = s.first);
                          _syncImmersiveChrome();
                        },
                      ),
                    ),
                  Expanded(
                    child: _mode == _PassportViewMode.pages
                        ? _PagesMode(
                            book: book,
                            onOpen: (p) => _openPage(book, p),
                            onUpload: (p) async {
                              await AppHaptics.hold();
                              await _uploadPage(book, p.index);
                            },
                          )
                        : DigitalPassportFlipBook(
                            book: book,
                            initialIndex: _focusIndex,
                            immersive: immersiveFlip,
                            onPageChanged: (i) => _focusIndex = i,
                          ),
                  ),
                ],
              ),
              if (immersiveFlip)
                DocumentImmersiveCloseControl(
                  // Why: leave immersive flip chrome, keep this passport screen.
                  onPressed: () {
                    setState(() => _mode = _PassportViewMode.pages);
                    _syncImmersiveChrome();
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

class _PagesMode extends StatelessWidget {
  const _PagesMode({
    required this.book,
    required this.onOpen,
    required this.onUpload,
  });

  final DigitalPassportBook book;
  final ValueChanged<DigitalPassportPage> onOpen;
  final ValueChanged<DigitalPassportPage> onUpload;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 28),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AppSectionIntro(
            title: 'Your digital passport',
            child: Text(
              'This starts as a ${book.nationality.sectionTitle} sample framework. '
              'Upload the full copy so you can use it like your physical passport. '
              'You can upload any page you choose — update a page whenever you get a stamp.',
              style: GudGideChromeText.description(context),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AppSectionCard(
            title: 'Upload progress',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${book.uploadedPageCount} of ${book.pages.length} pages uploaded',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: book.pages.isEmpty
                      ? 0
                      : book.uploadedPageCount / book.pages.length,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 8),
                Text(
                  'Encouraged: upload every page, then replace stamp pages as you travel. '
                  'This is your member-owned backup — gudgide does not verify authenticity.',
                  style: GudGideChromeText.description(context),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: book.pages.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.72,
            ),
            itemBuilder: (context, i) {
              final page = book.pages[i];
              return _PageTile(
                book: book,
                page: page,
                onOpen: () => onOpen(page),
                onUpload: () => onUpload(page),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _PageTile extends StatelessWidget {
  const _PageTile({
    required this.book,
    required this.page,
    required this.onOpen,
    required this.onUpload,
  });

  final DigitalPassportBook book;
  final DigitalPassportPage page;
  final VoidCallback onOpen;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        onLongPress: onUpload,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: DigitalPassportPageFace(
                  nationality: book.nationality,
                  page: page,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      page.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: onUpload,
                    child: Text(page.hasUpload ? 'Replace' : 'Upload'),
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
