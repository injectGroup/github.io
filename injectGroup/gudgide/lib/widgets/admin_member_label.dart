import 'package:flutter/material.dart';
import 'package:gudgide/services/admin_member_directory.dart';

/// Resolves a uid into name · email for Admin list rows (never show raw UIDs).
class AdminMemberLabel extends StatefulWidget {
  const AdminMemberLabel({
    super.key,
    required this.userId,
    this.directory,
    this.style,
    this.fallback = 'Unknown member',
  });

  final String userId;
  final AdminMemberDirectory? directory;
  final TextStyle? style;
  final String fallback;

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
        if (identity != null) {
          return Text(identity.listLine, style: widget.style);
        }
        if (snap.connectionState == ConnectionState.waiting) {
          return Text('Looking up member…', style: widget.style);
        }
        // Why: never fall back to printing the machine uid to staff.
        return Text(widget.fallback, style: widget.style);
      },
    );
  }
}
