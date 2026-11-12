import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/payments.dart';
import 'package:gudgide/widgets/feedback_sheet.dart';
import 'package:gudgide/widgets/legal_footer.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.session});

  final SessionState session;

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
        const LegalFooter(),
      ],
    );
  }
}
