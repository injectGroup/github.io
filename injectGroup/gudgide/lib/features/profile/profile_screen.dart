import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/services/payments.dart';
import 'package:gudgide/features/legal/legal_document_screen.dart';
import 'package:gudgide/widgets/feedback_sheet.dart';
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.session,
    required this.themeController,
  });

  final SessionState session;
  final ThemeController themeController;

  @override
  Widget build(BuildContext context) {
    final gateway =
        PaymentsService.gatewayForRegion(session.paymentRegion);
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Profile',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                onPressed: () => showMenuFeedback(context, session, 'Profile'),
                icon: const Icon(Icons.rate_review_outlined),
              ),
            ],
          ),
        ),
        ListenableBuilder(
          listenable: themeController,
          builder: (context, _) {
            return ListTile(
              leading: Icon(themeController.icon),
              title: const Text('Appearance'),
              subtitle: Text(
                'Theme: ${themeController.label} (tap to cycle system → light → dark)',
              ),
              trailing: FilledButton.tonal(
                onPressed: themeController.cycle,
                child: Text(themeController.label),
              ),
            );
          },
        ),
        ListTile(
          title: const Text('Corridor'),
          subtitle: Text(
            session.corridor == Corridor.nigeria ? 'Nigeria' : 'United Kingdom',
          ),
          trailing: Text(
            session.corridor == Corridor.nigeria ? 'NG' : 'UK',
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
        ListTile(
          title: const Text('Identity level'),
          subtitle: Text('${session.identityLevel}% confirmed'),
          trailing: FilledButton.tonal(
            onPressed: () => session.setIdentityLevel(100),
            child: const Text('Verify (demo)'),
          ),
        ),
        ListTile(
          title: const Text('Payments'),
          subtitle: Text(PaymentsService.label(gateway)),
        ),
        SwitchListTile(
          title: const Text('Simulate VPN lock'),
          value: session.vpnLocked,
          onChanged: session.setVpnLocked,
        ),
        SwitchListTile(
          title: const Text('Staff / admin dashboard'),
          value: session.isAdmin,
          onChanged: (_) => session.toggleAdmin(),
        ),
        ListTile(
          title: const Text('Ban strikes'),
          subtitle: Text('${session.banStrikes}/2 · banned=${session.banned}'),
        ),
        const Divider(height: 24),
        ListTile(
          title: const Text('Terms and Conditions'),
          subtitle: const Text(
            'One Recapture company · registered UK & Nigeria',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => LegalDocumentScreen.open(context, LegalDocKind.terms),
        ),
        ListTile(
          title: const Text('Customer Protection'),
          subtitle: const Text('Who is liable and how we protect you'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => LegalDocumentScreen.open(
            context,
            LegalDocKind.customerProtection,
          ),
        ),
        ListTile(
          title: Text(
            session.corridor == Corridor.nigeria
                ? 'Nigeria registration'
                : 'United Kingdom registration',
          ),
          subtitle: Text(
            session.corridor == Corridor.nigeria
                ? '${GudGideLegal.ngCompanyName} · RC ${GudGideLegal.ngRcNumber}\n${GudGideLegal.ngRegisteredAddress}\nSame company as UK Recapture Me Ltd'
                : '${GudGideLegal.ukCompanyName} · No. ${GudGideLegal.ukCompanyNumber}\n${GudGideLegal.ukAddress}\nSame company as Nigeria RECAPTURE LTD',
          ),
          isThreeLine: true,
        ),
      ],
    );
  }
}
