import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';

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
    this.shape = BoxShape.circle,
    this.borderRadius,
  });

  final String photoUrl;
  final Uint8List? photoBytes;
  final double radius;

  /// Circle for chat bubbles; square (with [borderRadius]) for Profile hero.
  final BoxShape shape;
  final BorderRadius? borderRadius;

  static String? httpUrl(String raw) {
    final url = raw.trim();
    if (url.isEmpty) return null;
    if (url.startsWith('https://') || url.startsWith('http://')) return url;
    return null;
  }

  double get _size => radius * 2;

  BorderRadius get _resolvedRadius {
    if (shape == BoxShape.circle) return BorderRadius.circular(radius);
    return borderRadius ?? BorderRadius.circular(12);
  }

  Widget _defaultUserIcon(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Why: clay 3D is menubar + chat send only; empty photos use tintable user glyph.
    return SizedBox(
      width: _size,
      height: _size,
      child: Center(
        child: AppIcon(
          GudgideIcon.user,
          filled: true,
          size: radius,
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bytes = photoBytes;
    final hasBytes = bytes != null && bytes.isNotEmpty;
    final network = httpUrl(photoUrl);

    Widget image;
    if (hasBytes) {
      image = Image.memory(
        bytes,
        width: _size,
        height: _size,
        fit: BoxFit.cover,
      );
    } else if (network == null) {
      image = _defaultUserIcon(context);
    } else {
      // Why: errorBuilder avoids a blank tile when CORS/CDN fails after reload.
      image = Image.network(
        network,
        width: _size,
        height: _size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            _defaultUserIcon(context),
      );
    }

    return ClipRRect(
      borderRadius: _resolvedRadius,
      child: ColoredBox(
        color: scheme.primaryContainer,
        child: SizedBox(
          width: _size,
          height: _size,
          child: image,
        ),
      ),
    );
  }
}
