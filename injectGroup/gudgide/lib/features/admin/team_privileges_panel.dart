import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/admin_privileges.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/staff_profile_screen.dart';
import 'package:gudgide/services/admin_access_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Super-admin editor: assign packs + toggles (compact, not tall walls).
class TeamPrivilegesPanel extends StatelessWidget {
  const TeamPrivilegesPanel({
    super.key,
    required this.session,
    this.adminAccess,
  });

  final SessionState session;
  final AdminAccessClient? adminAccess;

  @override
  Widget build(BuildContext context) {
    final isSuper = session.roles.contains('superAdmin');
    final admin = adminAccess ?? AdminAccessService();
    if (!isSuper) {
      return AppSectionCard(
        title: 'Staff privileges',
        child: Text(
          'Only the super admin can assign Admin module access.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionIntro(
          title: 'Staff privileges',
          child: Text(
            'Default deny — staff see nothing until a pack is assigned. '
            'Contact and identity PII are separate. Ops, reinstate, and '
            'invite/revoke stay super-admin only.',
            style: GudGideChromeText.description(context),
          ),
        ),
        AppSectionCard(
          title: 'Staff accounts',
          child: StreamBuilder<List<StaffPrivilegeRow>>(
            stream: admin.watchStaffMembers(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(
                  'Could not load staff: ${snapshot.error}',
                  style: Theme.of(context).textTheme.bodyMedium,
                );
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final rows = snapshot.data!;
              if (rows.isEmpty) {
                return const Text(
                  'No staff accounts yet. Invite someone, then assign a pack.',
                );
              }
              return Column(
                children: [
                  for (final row in rows)
                    _StaffPrivilegeTile(
                      row: row,
                      session: session,
                      adminAccess: admin,
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _StaffPrivilegeTile extends StatefulWidget {
  const _StaffPrivilegeTile({
    required this.row,
    required this.session,
    required this.adminAccess,
  });

  final StaffPrivilegeRow row;
  final SessionState session;
  final AdminAccessClient adminAccess;

  @override
  State<_StaffPrivilegeTile> createState() => _StaffPrivilegeTileState();
}

class _StaffPrivilegeTileState extends State<_StaffPrivilegeTile> {
  late Set<String> _selected;
  final Map<String, int?> _expiryDays = {};
  bool _busy = false;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.row.privileges.toSet();
  }

  @override
  void didUpdateWidget(covariant _StaffPrivilegeTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.row.uid != widget.row.uid ||
        oldWidget.row.privileges.join() != widget.row.privileges.join()) {
      _selected = widget.row.privileges.toSet();
    }
  }

  void _applyPack(AdminPrivilegePack pack) {
    setState(() {
      _selected
        ..clear()
        ..addAll(pack.privileges);
      _expiryDays.clear();
      if (pack.defaultExpiryDays != null) {
        for (final p in pack.privileges) {
          _expiryDays[p] = pack.defaultExpiryDays;
        }
      }
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final meta = <String, Map<String, dynamic>>{};
    final now = DateTime.now();
    for (final e in _expiryDays.entries) {
      final days = e.value;
      if (days == null || days <= 0) continue;
      if (!_selected.contains(e.key)) continue;
      meta[e.key] = {
        'expiresAtMs':
            now.add(Duration(days: days)).millisecondsSinceEpoch,
      };
    }
    final result = await widget.adminAccess.setStaffPrivileges(
      widget.session,
      userId: widget.row.uid,
      privileges: _selected.toList(),
      privilegeMeta: meta.isEmpty ? null : meta,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'Updated privileges for ${widget.row.displayName}'
              : (result.message ?? 'Update failed'),
        ),
      ),
    );
  }

  void _toggle(String id, bool on) {
    setState(() {
      if (on) {
        _selected.add(id);
      } else {
        _selected.remove(id);
        _expiryDays.remove(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final granted = _selected.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(widget.row.displayName),
          subtitle: Text(
            [
              if (widget.row.email.isNotEmpty) widget.row.email,
              if (widget.row.departmentLabel.isNotEmpty)
                widget.row.departmentLabel,
              if (widget.row.teamLabel.isNotEmpty) widget.row.teamLabel,
              '$granted privilege${granted == 1 ? '' : 's'}',
            ].join(' · '),
          ),
          trailing: Wrap(
            spacing: 4,
            children: [
              TextButton(
                onPressed: () => StaffProfileScreen.open(
                  context,
                  session: widget.session,
                  subjectUid: widget.row.uid,
                ),
                child: const Text('Staff ID'),
              ),
              TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(_expanded ? 'Hide' : 'Edit'),
              ),
            ],
          ),
        ),
        if (_expanded) ...[
          Text('Packs', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final pack in AdminPrivilegePacks.all)
                FilterChip(
                  label: Text(pack.label),
                  selected: false,
                  onSelected: _busy ? null : (_) => _applyPack(pack),
                  visualDensity: VisualDensity.compact,
                  side: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final id in AdminPrivilege.assignable)
                FilterChip(
                  label: Text(AdminPrivilege.label(id)),
                  selected: _selected.contains(id),
                  onSelected:
                      _busy ? null : (v) => _toggle(id, v),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Saving…' : 'Save privileges'),
            ),
          ),
          const Divider(height: 24),
        ],
      ],
    );
  }
}
