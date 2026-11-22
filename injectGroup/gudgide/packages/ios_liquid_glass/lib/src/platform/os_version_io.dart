import 'dart:io' show Platform;

/// Major version of the host OS, e.g. `26` for iOS `"Version 26.2 (Build …)"`.
///
/// Prefers the `Version N` token so a build number like `23C5031` is never
/// mistaken for the OS major version. Returns `0` when parsing fails.
int osMajorVersion() {
  final String version = Platform.operatingSystemVersion;
  final Match? match = RegExp(r'Version\s+(\d+)').firstMatch(version) ??
      RegExp(r'^(\d+)').firstMatch(version.trim()) ??
      RegExp(r'(\d+)').firstMatch(version);
  if (match == null) return 0;
  return int.tryParse(match.group(1)!) ?? 0;
}
