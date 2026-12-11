import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:url_launcher/url_launcher.dart';

/// Native postcode field that opens the official OISC adviser finder.
class OiscSearchSheet extends StatefulWidget {
  const OiscSearchSheet({super.key, required this.session});

  final SessionState session;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(ctx).bottom,
        ),
        child: OiscSearchSheet(session: session),
      ),
    );
  }

  @override
  State<OiscSearchSheet> createState() => _OiscSearchSheetState();
}

class _OiscSearchSheetState extends State<OiscSearchSheet> {
  late final TextEditingController _postal;

  static final _url = Uri.parse(
    'https://www.gov.uk/find-an-immigration-adviser',
  );

  @override
  void initState() {
    super.initState();
    _postal = TextEditingController(
      text: widget.session.profile.addressPostalCode,
    );
  }

  @override
  void dispose() {
    _postal.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    await launchUrl(_url, mode: LaunchMode.externalApplication);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Find an immigration adviser',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Opens the official GOV.UK OISC register. Enter a postcode to copy '
              'into the search on the next page. gudgide does not give immigration advice.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _postal,
              decoration: const InputDecoration(
                labelText: 'UK postcode',
                hintText: 'e.g. SW1A 1AA',
              ),
              textCapitalization: TextCapitalization.characters,
              autofillHints: const [AutofillHints.postalCode],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _open,
              child: const Text('Open OISC register'),
            ),
            const SizedBox(height: 8),
            Text(
              'Your postcode stays on this device until you paste it on GOV.UK.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
