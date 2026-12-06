import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/admin/customer_profile_screen.dart';
import 'package:gudgide/services/admin_member_directory.dart';

/// Resolves a uid into a staff-safe label for Admin list rows.
///
/// Super admin sees name · email. Staff see opaque member code only (App Store
/// privacy). Optional [onOpenProfile] / default deep-link opens Customers CRM.
class AdminMemberLabel extends StatefulWidget {
  const AdminMemberLabel({
    super.key,
    required this.userId,
    this.directory,
    this.style,
    this.fallback = 'Unknown member',
    this.canViewPersonalDetails = false,
    this.openProfileOnTap = true,
    this.auditReason,
  });

  final String userId;
  final AdminMemberDirectory? directory;
  final TextStyle? style;
  final String fallback;

  /// When false (staff), never render email / legal name.
  final bool canViewPersonalDetails;

  /// When true, tapping opens the customer ops/profile screen.
  final bool openProfileOnTap;

  /// Passed to `getCustomerSafe` audit log when opening the dossier.
  final String? auditReason;

  @override
  State<AdminMemberLabel> createState() => _AdminMemberLabelState();
}

class _AdminMemberLabelState extends State<AdminMemberLabel> {
  late final AdminMemberDirectory _directory =
      widget.directory ?? AdminMemberDirectory();
  late Future<AdminMemberIdentity?> _future;

  @override
  void initState() {
    super.initState();
    _future = _directory.byUid(widget.userId);
  }

  @override
  void didUpdateWidget(covariant AdminMemberLabel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _future = _directory.byUid(widget.userId);
    }
  }

  void _open() {
    final id = widget.userId.trim();
    if (id.isEmpty) return;
    if (widget.openProfileOnTap) {
      CustomerProfileScreen.open(
        context,
        uid: id,
        canViewPersonalDetails: widget.canViewPersonalDetails,
        auditReason: widget.auditReason,
      );
      return;
    }
    AdminFocus.requestCustomers(uid: id);
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.userId.trim();
    if (id.isEmpty) {
      return Text(widget.fallback, style: widget.style);
    }
    return FutureBuilder<AdminMemberIdentity?>(
      future: _future,
      builder: (context, snap) {
        final identity = snap.data;
        final String label;
        if (identity != null) {
          label = CustomerDisplay.title(
            canViewPersonalDetails: widget.canViewPersonalDetails,
            uid: identity.uid,
            fullLegalName: identity.fullLegalName,
            email: identity.email,
          );
        } else if (snap.connectionState == ConnectionState.waiting) {
          label = 'Looking up member…';
        } else {
          // Why: never fall back to printing the machine uid to staff.
          label = widget.canViewPersonalDetails
              ? widget.fallback
              : 'Customer ${customerOpaqueCode(id)}';
        }

        if (!widget.openProfileOnTap) {
          return Text(label, style: widget.style);
        }

        return InkWell(
          onTap: _open,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(label, style: widget.style)),
              const SizedBox(width: 4),
              AppIcon(GudgideIcon.chevronRight,
                size: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        );
      },
    );
  }
}
