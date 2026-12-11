import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/features/legal/legal_document_screen.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// One "Legal" link that lists every legal document.
///
/// Why: four separate links filled the footer. Launch and onboarding pass a
/// compact Log in TextButton in [links] so Log in and Legal share one centered
/// row under the primary CTA. Company identity lives in the docs — not here.
class LegalFooter extends StatelessWidget {
  const LegalFooter({
    super.key,
    this.showDocLinks = true,
    this.links = const [],
  });

  final bool showDocLinks;

  /// Extra links shown before Legal on the same row (e.g. Log in).
  final List<Widget> links;

  @override
  Widget build(BuildContext context) {
    if (!showDocLinks) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        children: [
          ...links,
          TextButton(
            onPressed: () => _showLegalSheet(context),
            child: const Text('Legal'),
          ),
        ],
      ),
    );
  }
}

Future<void> _showLegalSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: false,
    builder: (sheetContext) {
      // Why: close the sheet first so the document opens on the page the user
      // came from and Back returns there, not to an open sheet.
      void openDoc(LegalDocKind kind) {
        Navigator.of(sheetContext).pop();
        LegalDocumentScreen.open(context, kind);
      }

      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const AppIcon(GudgideIcon.description),
              title: const Text('Terms and Conditions'),
              trailing: const AppIcon(GudgideIcon.chevronRight),
              onTap: () => openDoc(LegalDocKind.terms),
            ),
            ListTile(
              leading: const AppIcon(GudgideIcon.verifiedUser),
              title: const Text('Customer Protection'),
              trailing: const AppIcon(GudgideIcon.chevronRight),
              onTap: () => openDoc(LegalDocKind.customerProtection),
            ),
            ListTile(
              leading: const AppIcon(GudgideIcon.lock),
              title: const Text('Privacy Policy'),
              trailing: const AppIcon(GudgideIcon.chevronRight),
              onTap: () => openDoc(LegalDocKind.privacy),
            ),
            ListTile(
              leading: const AppIcon(GudgideIcon.forum),
              title: const Text('Community Rules'),
              trailing: const AppIcon(GudgideIcon.chevronRight),
              onTap: () => openDoc(LegalDocKind.communityRules),
            ),
          ],
        ),
      );
    },
  );
}
