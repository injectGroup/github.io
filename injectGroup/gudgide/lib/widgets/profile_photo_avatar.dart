import 'dart:typed_data';

import 'package:flutter/material.dart';

/// Profile / chat avatar that prefers in-memory bytes, then http(s) URL.
///
/// Why: Flutter web NetworkImage needs Storage CORS for the exact localhost
/// port — after upload we keep [photoBytes] so the photo shows immediately.
class ProfilePhotoAvatar extends StatelessWidget {
  const ProfilePhotoAvatar({
    super.key,
    required this.photoUrl,
    this.photoBytes,
    this.radius = 20,
  });

  final String photoUrl;
  final Uint8List? photoBytes;
  final double radius;

  static String? httpUrl(String raw) {
    final url = raw.trim();
    if (url.isEmpty) return null;
    if (url.startsWith('https://') || url.startsWith('http://')) return url;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bytes = photoBytes;
    final hasBytes = bytes != null && bytes.isNotEmpty;
    final network = httpUrl(photoUrl);

    if (hasBytes) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: scheme.primaryContainer,
        backgroundImage: MemoryImage(bytes),
      );
    }

    if (network == null) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: scheme.primaryContainer,
        child: Icon(
          Icons.person,
          size: radius,
          color: scheme.onPrimaryContainer,
        ),
      );
    }

    // Why: Image.network errorBuilder avoids a blank circle when CORS/CDN fails.
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primaryContainer,
      child: ClipOval(
        child: Image.network(
          network,
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return SizedBox(
              width: radius * 2,
              height: radius * 2,
              child: Icon(
                Icons.person,
                size: radius,
                color: scheme.onPrimaryContainer,
              ),
            );
          },
        ),
      ),
    );
  }
}
