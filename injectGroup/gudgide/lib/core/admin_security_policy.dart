/// Concurrent Admin device policy for staff vs super admin.
///
/// ## Decision
/// - **Super admin:** 1 active Admin device. Highest privilege — no dual-device
///   approval path (avoids a second compromised laptop approving itself).
/// - **Staff:** up to 2 trusted Admin devices. A third (or new untrusted)
///   device needs approval from an already-trusted device when passkey fails
///   or the slot is full.
library;

abstract final class AdminSecurityPolicy {
  static const superAdminMaxDevices = 1;
  static const staffMaxDevices = 2;

  static int maxActiveDevices({required bool isSuperAdmin}) =>
      isSuperAdmin ? superAdminMaxDevices : staffMaxDevices;

  static String limitLabel({required bool isSuperAdmin}) => isSuperAdmin
      ? 'Super admin: 1 Admin device at a time'
      : 'Staff: up to 2 Admin devices';

  static String limitBlurb({required bool isSuperAdmin}) => isSuperAdmin
      ? 'Only one trusted device may use Admin. Signing in elsewhere replaces '
          'this session after you confirm — there is no dual-device approval.'
      : 'Keep one primary and one backup device. A new device needs approval '
          'from a trusted device when passkey fails or both slots are full.';

  /// Whether [activeCount] already at/over the role cap before adding another.
  static bool needsTrustedDeviceApproval({
    required bool isSuperAdmin,
    required int activeTrustedDevices,
  }) {
    if (isSuperAdmin) return false;
    return activeTrustedDevices >= staffMaxDevices;
  }

  /// Whether opening a new session should revoke older ones immediately.
  static bool revokeOldestOnOverflow({required bool isSuperAdmin}) =>
      isSuperAdmin;
}
