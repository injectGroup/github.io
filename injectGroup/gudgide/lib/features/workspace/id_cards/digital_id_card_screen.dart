import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/app_haptics.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/document_immersive.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_flip.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_models.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_sample.dart';
import 'package:gudgide/features/workspace/id_cards/digital_licence_models.dart';
import 'package:gudgide/features/workspace/id_cards/digital_national_id_models.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_assign.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_flow.dart';
import 'package:gudgide/features/workspace/workspace_document_viewer_screen.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

enum _IdCardViewMode { pages, flip }

/// Detail screen for a digital driving licence.
class DigitalLicenceScreen extends StatefulWidget {
  const DigitalLicenceScreen({
    super.key,
    required this.service,
    required this.licenceId,
  });

  final WorkspaceService service;
  final String licenceId;

  static Future<void> open(
    BuildContext context, {
    required WorkspaceService service,
    required String licenceId,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DigitalLicenceScreen(
          service: service,
          licenceId: licenceId,
        ),
      ),
    );
  }

  @override
  State<DigitalLicenceScreen> createState() => _DigitalLicenceScreenState();
}

class _DigitalLicenceScreenState extends State<DigitalLicenceScreen> {
  _IdCardViewMode _mode = _IdCardViewMode.pages;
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
      flipMode: _mode == _IdCardViewMode.flip,
    );
    if (want == _immersiveApplied) return;
    _immersiveApplied = want;
    DocumentImmersive.apply(want);
  }

  Future<void> _upload(DigitalLicenceBook book, int pageIndex) async {
    if (_uploading) return;
    final start = book.pages.indexWhere((p) => p.index == pageIndex);
    final assignments = await _captureAssign(
      context,
      editTitle: 'Assign licence scans',
      targets: [
        for (final p in book.pages)
          WorkspaceScanTargetSlot(
            id: 'licence_${book.id}_${p.index}',
            label: p.title,
            pageIndex: p.index,
          ),
      ],
      startTargetIndex: start < 0 ? 0 : start,
    );
    if (assignments == null || assignments.isEmpty || !mounted) return;
    setState(() => _uploading = true);
    final messenger = TopNoticeMessenger.of(context);
    try {
      for (final a in assignments) {
        final idx = a.slot.pageIndex;
        if (idx == null) continue;
        await widget.service.uploadLicencePage(
          licenceId: book.id,
          pageIndex: idx,
          bytes: a.bytes,
          fileName: 'licence_page_$idx.jpg',
          contentType: 'image/jpeg',
        );
      }
      await AppHaptics.success();
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            assignments.length == 1
                ? 'Face saved to your digital licence.'
                : '${assignments.length} faces saved to your digital licence.',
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

  Future<void> _delete(DigitalLicenceBook book) async {
    await AppHaptics.hold();
    if (!mounted) return;
    final messenger = TopNoticeMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete licence?'),
        content: Text('Remove ${book.displayTitle} from your digital cards?'),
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
      await widget.service.deleteLicence(book.id);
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
          SnackBar(content: Text('Could not delete licence: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DigitalLicenceBook?>(
      stream: widget.service.watchLicence(widget.licenceId),
      builder: (context, snap) {
        final book = snap.data;
        if (book == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Driving licence')),
            body: Center(
              child: snap.connectionState == ConnectionState.waiting
                  ? const CircularProgressIndicator()
                  : const Text('Licence not found.'),
            ),
          );
        }
        final immersive = DocumentImmersive.shouldHideChrome(
          context,
          flipMode: _mode == _IdCardViewMode.flip,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _syncImmersiveChrome();
        });
        return _IdCardScaffold(
          title: book.displayTitle,
          mode: _mode,
          immersive: immersive,
          uploading: _uploading,
          onModeChanged: (m) {
            setState(() => _mode = m);
            _syncImmersiveChrome();
          },
          onDelete: () => _delete(book),
          pagesBody: _PagesBody(
            country: book.country,
            pages: book.pages,
            uploadedCount: book.uploadedPageCount,
            introTitle: 'Your digital licence',
            introBody:
                'This starts as a ${book.country.countryName} sample card. '
                'Upload front and back so you can use it like your physical licence. '
                'This is your member-owned backup — gudgide does not verify authenticity.',
            headline: 'DRIVING LICENCE',
            onOpen: (page) async {
              if (page.hasNetworkImage) {
                await WorkspaceDocumentViewerScreen.open(
                  context,
                  title: page.title,
                  imageUrl: page.downloadUrl!,
                  subtitle: book.displayTitle,
                  onReplace: () => _upload(book, page.index),
                  onRename: (current) => widget.service.renameLicencePage(
                    licenceId: book.id,
                    pageIndex: page.index,
                    title: current,
                  ),
                );
              } else {
                await _upload(book, page.index);
              }
            },
            onUpload: (page) async {
              await AppHaptics.hold();
              await _upload(book, page.index);
            },
          ),
          flipBody: DigitalIdCardFlip(
            country: book.country,
            pages: book.pages,
            headline: 'DRIVING LICENCE',
            initialIndex: _focusIndex,
            immersive: immersive,
            onPageChanged: (i) => _focusIndex = i,
          ),
        );
      },
    );
  }
}

/// Detail screen for a digital national ID / NIN / NINO.
class DigitalNationalIdScreen extends StatefulWidget {
  const DigitalNationalIdScreen({
    super.key,
    required this.service,
    required this.nationalIdId,
  });

  final WorkspaceService service;
  final String nationalIdId;

  static Future<void> open(
    BuildContext context, {
    required WorkspaceService service,
    required String nationalIdId,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DigitalNationalIdScreen(
          service: service,
          nationalIdId: nationalIdId,
        ),
      ),
    );
  }

  @override
  State<DigitalNationalIdScreen> createState() =>
      _DigitalNationalIdScreenState();
}

class _DigitalNationalIdScreenState extends State<DigitalNationalIdScreen> {
  _IdCardViewMode _mode = _IdCardViewMode.pages;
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
      flipMode: _mode == _IdCardViewMode.flip,
    );
    if (want == _immersiveApplied) return;
    _immersiveApplied = want;
    DocumentImmersive.apply(want);
  }

  Future<void> _upload(DigitalNationalIdBook book, int pageIndex) async {
    if (_uploading) return;
    final start = book.pages.indexWhere((p) => p.index == pageIndex);
    final assignments = await _captureAssign(
      context,
      editTitle: 'Assign ID scans',
      targets: [
        for (final p in book.pages)
          WorkspaceScanTargetSlot(
            id: 'nid_${book.id}_${p.index}',
            label: p.title,
            pageIndex: p.index,
          ),
      ],
      startTargetIndex: start < 0 ? 0 : start,
    );
    if (assignments == null || assignments.isEmpty || !mounted) return;
    setState(() => _uploading = true);
    final messenger = TopNoticeMessenger.of(context);
    try {
      for (final a in assignments) {
        final idx = a.slot.pageIndex;
        if (idx == null) continue;
        await widget.service.uploadNationalIdPage(
          nationalIdId: book.id,
          pageIndex: idx,
          bytes: a.bytes,
          fileName: 'national_id_page_$idx.jpg',
          contentType: 'image/jpeg',
        );
      }
      await AppHaptics.success();
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            assignments.length == 1
                ? 'Page saved to your digital ID.'
                : '${assignments.length} pages saved to your digital ID.',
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

  Future<void> _delete(DigitalNationalIdBook book) async {
    await AppHaptics.hold();
    if (!mounted) return;
    final messenger = TopNoticeMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete national ID?'),
        content: Text('Remove ${book.displayTitle} from your digital cards?'),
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
      await widget.service.deleteNationalId(book.id);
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
          SnackBar(content: Text('Could not delete ID: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DigitalNationalIdBook?>(
      stream: widget.service.watchNationalId(widget.nationalIdId),
      builder: (context, snap) {
        final book = snap.data;
        if (book == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('National ID')),
            body: Center(
              child: snap.connectionState == ConnectionState.waiting
                  ? const CircularProgressIndicator()
                  : const Text('National ID not found.'),
            ),
          );
        }
        final immersive = DocumentImmersive.shouldHideChrome(
          context,
          flipMode: _mode == _IdCardViewMode.flip,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _syncImmersiveChrome();
        });
        return _IdCardScaffold(
          title: book.displayTitle,
          mode: _mode,
          immersive: immersive,
          uploading: _uploading,
          onModeChanged: (m) {
            setState(() => _mode = m);
            _syncImmersiveChrome();
          },
          onDelete: () => _delete(book),
          pagesBody: _PagesBody(
            country: book.country,
            pages: book.pages,
            uploadedCount: book.uploadedPageCount,
            introTitle: 'Your digital ${book.kind.label}',
            introBody:
                'Upload a clear copy of your ${book.kind.label.toLowerCase()}. '
                'This is your member-owned backup — gudgide does not verify authenticity.',
            headline: book.kind.label.toUpperCase(),
            nationalKind: book.kind,
            onOpen: (page) async {
              if (page.hasNetworkImage) {
                await WorkspaceDocumentViewerScreen.open(
                  context,
                  title: page.title,
                  imageUrl: page.downloadUrl!,
                  subtitle: book.displayTitle,
                  onReplace: () => _upload(book, page.index),
                  onRename: (current) => widget.service.renameNationalIdPage(
                    nationalIdId: book.id,
                    pageIndex: page.index,
                    title: current,
                  ),
                );
              } else {
                await _upload(book, page.index);
              }
            },
            onUpload: (page) async {
              await AppHaptics.hold();
              await _upload(book, page.index);
            },
          ),
          flipBody: DigitalIdCardFlip(
            country: book.country,
            pages: book.pages,
            headline: book.kind.label.toUpperCase(),
            nationalKind: book.kind,
            initialIndex: _focusIndex,
            immersive: immersive,
            onPageChanged: (i) => _focusIndex = i,
          ),
        );
      },
    );
  }
}

class _IdCardScaffold extends StatelessWidget {
  const _IdCardScaffold({
    required this.title,
    required this.mode,
    required this.uploading,
    required this.onModeChanged,
    required this.onDelete,
    required this.pagesBody,
    required this.flipBody,
    this.immersive = false,
  });

  final String title;
  final _IdCardViewMode mode;
  final bool uploading;
  final bool immersive;
  final ValueChanged<_IdCardViewMode> onModeChanged;
  final VoidCallback onDelete;
  final Widget pagesBody;
  final Widget flipBody;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: immersive
          ? null
          : AppBar(
              title: Text(title),
              actions: [
                if (uploading)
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
                    tooltip: 'Delete',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: onDelete,
                  ),
              ],
            ),
      body: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!immersive)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: SegmentedButton<_IdCardViewMode>(
                    segments: const [
                      ButtonSegment(
                        value: _IdCardViewMode.pages,
                        label: Text('Pages'),
                        icon: Icon(Icons.view_agenda_outlined, size: 18),
                      ),
                      ButtonSegment(
                        value: _IdCardViewMode.flip,
                        label: Text('Flip'),
                        icon: Icon(Icons.flip_outlined, size: 18),
                      ),
                    ],
                    selected: {mode},
                    onSelectionChanged: (s) async {
                      await AppHaptics.selection();
                      onModeChanged(s.first);
                    },
                  ),
                ),
              Expanded(
                child: mode == _IdCardViewMode.pages ? pagesBody : flipBody,
              ),
            ],
          ),
          if (immersive)
            DocumentImmersiveCloseControl(
              // Why: leave immersive flip chrome, keep this ID screen.
              onPressed: () => onModeChanged(_IdCardViewMode.pages),
            ),
        ],
      ),
    );
  }
}

class _PagesBody extends StatelessWidget {
  const _PagesBody({
    required this.country,
    required this.pages,
    required this.uploadedCount,
    required this.introTitle,
    required this.introBody,
    required this.headline,
    required this.onOpen,
    required this.onUpload,
    this.nationalKind,
  });

  final DigitalIdCountry country;
  final List<DigitalIdPage> pages;
  final int uploadedCount;
  final String introTitle;
  final String introBody;
  final String headline;
  final DigitalNationalIdKind? nationalKind;
  final ValueChanged<DigitalIdPage> onOpen;
  final ValueChanged<DigitalIdPage> onUpload;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 28),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AppSectionIntro(
            title: introTitle,
            child: Text(
              introBody,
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
                  '$uploadedCount of ${pages.length} faces uploaded',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: pages.isEmpty ? 0 : uploadedCount / pages.length,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(4),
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
            itemCount: pages.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: pages.length == 1 ? 1 : 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.35,
            ),
            itemBuilder: (context, i) {
              final page = pages[i];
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
                  onTap: () => onOpen(page),
                  onLongPress: () => onUpload(page),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: DigitalIdCardPageFace(
                            country: country,
                            page: page,
                            headline: headline,
                            nationalKind: nationalKind,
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
                              onPressed: () => onUpload(page),
                              child: Text(
                                page.hasUpload ? 'Replace' : 'Upload',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

Future<List<WorkspaceScanAssignment>?> _captureAssign(
  BuildContext context, {
  required String editTitle,
  required List<WorkspaceScanTargetSlot> targets,
  required int startTargetIndex,
}) async {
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
              onTap: () => Navigator.pop(ctx, WorkspaceDocCaptureKind.gallery),
            ),
          ],
        ),
      );
    },
  );
  if (choice == null || !context.mounted) return null;

  try {
    return await WorkspaceDocumentScanFlow.captureAssignAndEdit(
      context,
      kind: choice,
      targets: targets,
      startTargetIndex: startTargetIndex,
      editTitle: editTitle,
    );
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Could not capture: $e')));
    return null;
  }
}
