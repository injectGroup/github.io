import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_catalog.dart';
import 'package:gudgide/features/workspace/workspace_document_purpose.dart';
import 'package:gudgide/features/workspace/workspace_tall_sheet.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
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
  /// Always offers Scan · Photo · Video · Gallery · Choose a file, grouped
  /// under Capture / From library / Files. Callers that need an image-only
  /// result (profile photo) validate after capture; vault uploads accept every
  /// kind.
  static Future<String?> promptCaptureKind(BuildContext context) {
    return showWorkspaceTallSheet<String>(
      context: context,
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppSheetHeader(
            title: 'Upload document',
            subtitle: 'Everything lands in Documents',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(
                  'Scan finds the page and auto-captures; photo is separate; '
                  'record a short video for inventory or evidence; gallery is '
                  'photos or videos; Choose a file is for PDF paperwork.',
                  style: GudGideChromeText.description(ctx),
                ),
                const SizedBox(height: 16),
                const _SheetSectionTitle('Capture'),
                const SizedBox(height: 8),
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
                const SizedBox(height: 10),
                _CaptureKindTile(
                  icon: GudgideIcon.play,
                  title: 'Record video',
                  subtitle:
                      'Short clip up to ${kWorkspaceDocMaxVideoDuration.inSeconds} '
                      'seconds (keep under ~9 MB)',
                  onTap: () => Navigator.pop(ctx, 'video'),
                ),
                const SizedBox(height: 20),
                const _SheetSectionTitle('From library'),
                const SizedBox(height: 8),
                _CaptureKindTile(
                  icon: GudgideIcon.folder,
                  title: 'Choose from gallery',
                  subtitle: 'Photos or videos from your library',
                  onTap: () => Navigator.pop(ctx, 'gallery'),
                ),
                const SizedBox(height: 20),
                const _SheetSectionTitle('Files'),
                const SizedBox(height: 8),
                _CaptureKindTile(
                  icon: GudgideIcon.document,
                  title: 'Choose a file',
                  subtitle: 'PDF from Files or Downloads',
                  onTap: () => Navigator.pop(ctx, 'files'),
                ),
              ],
            ),
          ),
        ],
      ),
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

  static const _sectionOrder = <WorkspaceDocSection>[
    WorkspaceDocSection.shared,
    WorkspaceDocSection.student,
    WorkspaceDocSection.work,
    WorkspaceDocSection.travel,
  ];

  /// Primary Documents segment for grouping (matches vault filter language).
  WorkspaceDocSection _primarySection(WorkspaceDocCatalogItem item) {
    for (final section in _sectionOrder) {
      if (item.sectionTags.contains(section)) return section;
    }
    return WorkspaceDocSection.shared;
  }

  @override
  Widget build(BuildContext context) {
    final bySection = <WorkspaceDocSection, List<WorkspaceDocCatalogItem>>{
      for (final section in _sectionOrder) section: <WorkspaceDocCatalogItem>[],
    };
    for (final item in items) {
      bySection[_primarySection(item)]!.add(item);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppSheetHeader(
          title: 'Save to Documents',
          subtitle: 'Pick a checklist category, then upload',
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            children: [
              Text(
                'Pick a checklist category first, or add another document '
                'with your own name — then you will upload.',
                style: GudGideChromeText.description(context),
              ),
              if (suggested != null) ...[
                const SizedBox(height: 16),
                const _SheetSectionTitle('Suggested for this step'),
                const SizedBox(height: 8),
                _CatalogTile(
                  item: suggested!,
                  suggested: true,
                  onTap: () => Navigator.pop(context, suggested),
                ),
              ],
              for (final section in _sectionOrder) ...[
                if (bySection[section]!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _SheetSectionTitle(section.label),
                  const SizedBox(height: 8),
                  for (final item in bySection[section]!)
                    _CatalogTile(
                      item: item,
                      onTap: () => Navigator.pop(context, item),
                    ),
                ],
              ],
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: OutlinedButton.icon(
              onPressed: () async {
                final custom =
                    await WorkspaceDocumentPickers.promptCustomDocument(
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

/// Bold section label used inside Documents attach tall sheets.
class _SheetSectionTitle extends StatelessWidget {
  const _SheetSectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _AttachOptionCard(
        icon: GudgideIcon.document,
        title: item.title,
        subtitle: item.hint,
        onTap: onTap,
        trailing: suggested
            ? Builder(
                builder: (context) {
                  final scheme = Theme.of(context).colorScheme;
                  return Chip(
                    label: const Text('Suggested'),
                    visualDensity: VisualDensity.compact,
                    backgroundColor: scheme.primaryContainer,
                    labelStyle: TextStyle(color: scheme.onPrimaryContainer),
                  );
                },
              )
            : null,
      ),
    );
  }
}

/// Sectioned capture-mode row for the Upload document sheet.
///
/// Why: flat ListTiles bled together on cream; each option must be its own
/// bordered card (icon well + title + subtitle + chevron).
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
    return _AttachOptionCard(
      icon: icon,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
    );
  }
}

/// Shared attach-option card chrome (destination rows + capture kinds).
///
/// Matches the Documents Upload design: cream sheet, white rounded card,
/// peach icon well, bold title, muted subtitle, trailing chevron.
class _AttachOptionCard extends StatelessWidget {
  const _AttachOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final GudgideIcon icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      elevation: 0,
      shadowColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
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
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GudGideChromeText.description(context),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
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
        const AppSheetHeader(
          title: 'Add other document',
          subtitle: 'Name it, pick a section, say what it is for',
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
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
              const _SheetSectionTitle('Save under (section)'),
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
              const _SheetSectionTitle('What is this for?'),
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
