import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_catalog.dart';
import 'package:gudgide/features/workspace/workspace_document_purpose.dart';
import 'package:gudgide/features/workspace/workspace_tall_sheet.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:uuid/uuid.dart';

/// Shared Documents destination + capture prompts (Documents tab + Journey chat).
///
/// Why: one vault, one picker language — chat must not invent a different sheet.
abstract final class WorkspaceDocumentPickers {
  /// Checklist category or typed “Add other” name — before scan/photo/gallery.
  ///
  /// [suggestedItemId] (e.g. Journey-mapped slot) is shown first as a hint;
  /// the member still taps to confirm.
  static Future<WorkspaceDocCatalogItem?> promptDestination(
    BuildContext context, {
    required SessionState session,
    String? suggestedItemId,
    WorkspaceDocSection initialCustomCategory = WorkspaceDocSection.shared,
  }) {
    final catalog = WorkspaceDocumentCatalog.forMember(
      pathway: session.pathway,
      corridor: session.corridor,
      destinationCountry: session.destinationCountry,
    );
    WorkspaceDocCatalogItem? suggested;
    final rest = <WorkspaceDocCatalogItem>[];
    for (final item in catalog) {
      if (suggestedItemId != null &&
          suggestedItemId.isNotEmpty &&
          item.id == suggestedItemId) {
        suggested = item;
      } else {
        rest.add(item);
      }
    }

    return showWorkspaceTallSheet<WorkspaceDocCatalogItem>(
      context: context,
      builder: (ctx) => _DestinationSheet(
        suggested: suggested,
        items: rest,
        initialCustomCategory: initialCustomCategory == WorkspaceDocSection.all
            ? WorkspaceDocSection.shared
            : initialCustomCategory,
      ),
    );
  }

  /// Same capture-kind sheet as Documents (“Upload document”).
  ///
  /// [allowVideo] / [allowFiles] hide rows for photo-only surfaces (chat,
  /// profile tiles, feedback) so members never hit a dead-end Bad state.
  static Future<String?> promptCaptureKind(
    BuildContext context, {
    bool allowVideo = true,
    bool allowFiles = true,
  }) {
    return showWorkspaceTallSheet<String>(
      context: context,
      builder: (ctx) {
        final intro = StringBuffer(
          'Scan finds the page and auto-captures; photo is separate',
        );
        if (allowVideo) {
          intro.write(
            '; record a short video for inventory or evidence',
          );
        }
        intro.write('; gallery is photos or videos');
        if (allowFiles) {
          intro.write('; Choose a file is for PDF paperwork');
        }
        intro.write('.');

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(
              'Upload document',
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              intro.toString(),
              style: GudGideChromeText.description(ctx),
            ),
            const SizedBox(height: 16),
            _CaptureKindTile(
              icon: GudgideIcon.layers,
              title: 'Scan document',
              subtitle: WorkspaceDocumentCapture.supportsNativeScan
                  ? 'Live edge detect, auto-capture, multi-page — then edit'
                  : 'Camera then crop, colour, and edges',
              onTap: () => Navigator.pop(ctx, 'scan'),
            ),
            const SizedBox(height: 10),
            _CaptureKindTile(
              icon: GudgideIcon.camera,
              title: 'Take photo',
              subtitle: 'Single shot, then crop and filters',
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            if (allowVideo) ...[
              const SizedBox(height: 10),
              _CaptureKindTile(
                icon: GudgideIcon.play,
                title: 'Record video',
                subtitle:
                    'Short clip up to ${kWorkspaceDocMaxVideoDuration.inSeconds} '
                    'seconds (keep under ~9 MB)',
                onTap: () => Navigator.pop(ctx, 'video'),
              ),
            ],
            const SizedBox(height: 10),
            _CaptureKindTile(
              icon: GudgideIcon.folder,
              title: 'Choose from gallery',
              subtitle: 'Photos or videos from your library',
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            if (allowFiles) ...[
              const SizedBox(height: 10),
              _CaptureKindTile(
                icon: GudgideIcon.document,
                title: 'Choose a file',
                subtitle: 'PDF from Files or Downloads',
                onTap: () => Navigator.pop(ctx, 'files'),
              ),
            ],
          ],
        );
      },
    );
  }

  /// Documents “Add other” — type a name + Shared/Student/Work/Travel.
  static Future<WorkspaceDocCatalogItem?> promptCustomDocument(
    BuildContext context, {
    WorkspaceDocSection initialCategory = WorkspaceDocSection.shared,
  }) {
    return showWorkspaceTallSheet<WorkspaceDocCatalogItem>(
      context: context,
      builder: (ctx) => WorkspaceCustomDocumentSheet(
        initialCategory: initialCategory == WorkspaceDocSection.all
            ? WorkspaceDocSection.shared
            : initialCategory,
      ),
    );
  }
}

class _DestinationSheet extends StatelessWidget {
  const _DestinationSheet({
    required this.suggested,
    required this.items,
    required this.initialCustomCategory,
  });

  final WorkspaceDocCatalogItem? suggested;
  final List<WorkspaceDocCatalogItem> items;
  final WorkspaceDocSection initialCustomCategory;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'Save to Documents',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                child: Text(
                  'Pick a checklist category first, or add another document '
                  'with your own name — then you will upload.',
                  style: GudGideChromeText.description(context),
                ),
              ),
              if (suggested != null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Text(
                    'Suggested for this step',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                _CatalogTile(
                  item: suggested!,
                  suggested: true,
                  onTap: () => Navigator.pop(context, suggested),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Text(
                    'All checklist categories',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
              for (final item in items)
                _CatalogTile(
                  item: item,
                  onTap: () => Navigator.pop(context, item),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: OutlinedButton.icon(
              onPressed: () async {
                final custom = await WorkspaceDocumentPickers.promptCustomDocument(
                  context,
                  initialCategory: initialCustomCategory,
                );
                if (!context.mounted || custom == null) return;
                Navigator.pop(context, custom);
              },
              icon: const AppIcon(GudgideIcon.upload, size: 18),
              label: const Text('Add other'),
            ),
          ),
        ),
      ],
    );
  }
}

class _CatalogTile extends StatelessWidget {
  const _CatalogTile({
    required this.item,
    required this.onTap,
    this.suggested = false,
  });

  final WorkspaceDocCatalogItem item;
  final VoidCallback onTap;
  final bool suggested;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: AppIcon(
        GudgideIcon.document,
        size: 22,
        color: suggested ? scheme.primary : null,
      ),
      title: Text(item.title),
      subtitle: Text(
        item.hint,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: suggested
          ? Chip(
              label: const Text('Suggested'),
              visualDensity: VisualDensity.compact,
              backgroundColor: scheme.primaryContainer,
              labelStyle: TextStyle(color: scheme.onPrimaryContainer),
            )
          : null,
      onTap: onTap,
    );
  }
}

/// Sectioned capture-mode row for the Upload document sheet.
///
/// Why: flat ListTiles reused the camera glyph and bled together on cream;
/// bordered tiles + distinct icons make Scan / Photo / Video / Gallery scannable.
class _CaptureKindTile extends StatelessWidget {
  const _CaptureKindTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final GudgideIcon icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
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
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, 10, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: AppIcon(
                  icon,
                  size: 22,
                  color: scheme.onPrimaryContainer,
                  semanticLabel: title,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GudGideChromeText.description(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              AppIcon(
                GudgideIcon.chevronRight,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tall sheet: label a custom vault paper and choose Shared/Student/Work/Travel.
///
/// Shared by Documents “Add other” and Journey chat attach.
class WorkspaceCustomDocumentSheet extends StatefulWidget {
  const WorkspaceCustomDocumentSheet({
    super.key,
    required this.initialCategory,
  });

  final WorkspaceDocSection initialCategory;

  @override
  State<WorkspaceCustomDocumentSheet> createState() =>
      _WorkspaceCustomDocumentSheetState();
}

class _WorkspaceCustomDocumentSheetState
    extends State<WorkspaceCustomDocumentSheet> {
  late final TextEditingController _title;
  late final TextEditingController _purposeNote;
  late WorkspaceDocSection _category;
  WorkspaceDocMemberPurpose? _purpose;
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
    _purposeNote = TextEditingController();
    _category = widget.initialCategory == WorkspaceDocSection.all
        ? WorkspaceDocSection.shared
        : widget.initialCategory;
  }

  @override
  void dispose() {
    _title.dispose();
    _purposeNote.dispose();
    super.dispose();
  }

  void _submit() {
    final label = _title.text.trim();
    if (label.isEmpty) {
      setState(() => _error = 'Enter a name for this document.');
      return;
    }
    if (_purpose == null) {
      setState(() => _error = 'Choose what this is for.');
      return;
    }
    final note = _purposeNote.text.trim();
    final purposeHint = _purpose!.label;
    final id = 'custom_${const Uuid().v4()}';
    Navigator.pop(
      context,
      WorkspaceDocCatalogItem(
        id: id,
        title: label,
        sectionTags: [_category],
        hint: note.isEmpty
            ? 'Custom · $purposeHint · ${_category.label}'
            : 'Custom · $purposeHint · ${_category.label}: $note',
        memberPurpose: _purpose!.id,
        memberPurposeNote: note.isEmpty ? null : note,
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
                'Checklist papers are listed on the previous screen. Use this '
                'for anything else — name it, pick the section it belongs in, '
                'and say what it is for so Documents and the guide know where '
                'it goes.',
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
              ),
              const SizedBox(height: 20),
              Text(
                'Save under (section)',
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
              const SizedBox(height: 8),
              Text(
                'It will show in All and in the ${_category.label} segment.',
                style: GudGideChromeText.description(context),
              ),
              const SizedBox(height: 20),
              Text(
                'What is this for?',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in WorkspaceDocMemberPurpose.values)
                    ChoiceChip(
                      label: Text(p.label),
                      selected: _purpose == p,
                      onSelected: (_) => setState(() {
                        _purpose = p;
                        if (_error != null) _error = null;
                      }),
                    ),
                ],
              ),
              if (_purpose != null) ...[
                const SizedBox(height: 8),
                Text(
                  _purpose!.hint,
                  style: GudGideChromeText.description(context),
                ),
              ],
              const SizedBox(height: 20),
              TextField(
                controller: _purposeNote,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'What should we remember about it? (optional)',
                  hintText:
                      'e.g. Move-in inventory for flat 2B — gas meter reading',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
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
