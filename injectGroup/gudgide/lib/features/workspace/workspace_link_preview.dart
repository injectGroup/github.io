import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:url_launcher/url_launcher.dart';

/// Rich preview card for a URL stored on a Workspace note.
class WorkspaceLinkPreview extends StatelessWidget {
  const WorkspaceLinkPreview({super.key, required this.link});

  final WorkspaceNoteLink link;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final uri = Uri.tryParse(link.url);
    final host = uri?.host.isNotEmpty == true ? uri!.host : link.url;
    final path = (uri?.path.isNotEmpty == true && uri!.path != '/')
        ? uri.path
        : '';
    final title = link.title?.trim().isNotEmpty == true ? link.title!.trim() : host;
    final letter = host.isNotEmpty ? host[0].toUpperCase() : '?';

    return Material(
      color: scheme.surfaceContainerLowest,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          if (uri == null) return;
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        },
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      GudGideColors.accentCream.withValues(alpha: 0.9),
                      scheme.primaryContainer.withValues(alpha: 0.75),
                    ],
                  ),
                ),
                child: _FaviconOrLetter(host: host, letter: letter),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        path.isEmpty ? host : '$host$path',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: AppIcon(GudgideIcon.openInNew, size: 18, color: scheme.primary.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FaviconOrLetter extends StatelessWidget {
  const _FaviconOrLetter({required this.host, required this.letter});

  final String host;
  final String letter;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (host.isEmpty || host.contains(' ')) {
      return _letter(scheme);
    }
    return Image.network(
      'https://www.google.com/s2/favicons?domain=$host&sz=64',
      width: 28,
      height: 28,
      fit: BoxFit.contain,
      errorBuilder: (_, error, stack) => _letter(scheme),
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return _letter(scheme);
      },
    );
  }

  Widget _letter(ColorScheme scheme) {
    return Text(
      letter,
      style: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: scheme.primary,
      ),
    );
  }
}
